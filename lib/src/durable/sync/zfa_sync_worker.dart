import 'dart:async';

import 'package:zorphy_annotation/zorphy_annotation.dart';
import 'package:zuraffa_core/runtime.dart';

import 'zfa_sync_drain_policy.dart';
import 'zfa_sync_outbox.dart';
import 'zfa_sync_transport.dart';

/// The driver a [ZfaSyncOutbox] was missing (ZFC-013, issue #110).
///
/// An outbox accumulates: [ZfaSyncOutbox.enqueue] queues a patch and
/// [ZfaSyncOutbox.flush] drains the queue, but nothing in the kernel called the
/// flush, so [ZfaSyncOutbox.pendingCount] could only grow unless every consumer
/// hand-rolled its own drain loop — and no single place decided *when* a drain
/// is due. This worker is that place. It owns three decisions the outbox does
/// not:
///
/// - **When** to drain, as a [ZfaSyncDrainPolicy] value: [tick] drains now,
///   [scheduledTick] waits out the policy's `tickDelay` first, and a policy
///   that [ZfaSyncDrainPolicy.drainsOnEnqueue] subscribes this worker to the
///   outbox, so the queue drains as soon as an entry is queued — no timer and
///   no poll in between. Waking [scheduledTick] on an interval is the host's
///   timer; the worker implements the wait, not the schedule.
/// - **What the remote side holds and how a patch reaches it**, through the
///   [ZfaSyncTransport] port: [tick] reads the remote patches, merges them into
///   the queue and pushes the merged batch, so one tick is the whole loop
///   (ZFC-C1, #153). The port has no implementation here — a transport that
///   speaks HTTP belongs to a layer that may import an HTTP client.
/// - **What a failed drain costs**, in durable retry state: a transient failure
///   — a merge conflict, a rejected push or a transport that threw — stamps
///   every still-pending entry with its next attempt, the instant it becomes
///   due again (the clock's now plus the policy's backoff) and the failure
///   message, so the queue survives a process restart with its backoff intact
///   instead of retrying in a tight loop. A non-retryable failure is left due
///   immediately: it will not get better with time, and a growing wait would
///   gate every healthy entry queued behind it.
///
/// Every outcome is a `Result`: [tick] answers a [ZfaSyncTick] carrying the
/// delivered patches and every conflict the drain reported, and converts a
/// throwing backend or transport through `AppFailure.from`, so a caller
/// branches on the failure instead of catching (AGENTS.md rule 4). A conflict
/// is not a failure of the drain: it is an `Ok` that carries conflicts beside
/// the clean keys that moved. An `Err` means nothing moved — the transport or
/// the outbox failed and every entry is still queued. A cursor-commit failure
/// AFTER a successful push and retire is different: the delivery already
/// happened, so the tick is still returned carrying the pushed count (the
/// failure is surfaced on the telemetry span), and `Err` then strictly means
/// nothing moved. A failed drain never clears the queue — a lost patch is
/// silent data loss — and the entries are retired only after the transport
/// accepted their patches.
///
/// [tick] is safe to call concurrently: a second call while one is in flight
/// returns that same drain instead of starting a parallel one, so two ticks
/// cannot interleave their stamp operations. A coordinator that composes
/// several workers (one per entity type) over one transport relies on it.
///
/// Time comes from the `ClockService` the worker is given and never from
/// `DateTime.now`, so a `ZfaVirtualClock` (through the host's `ClockService`
/// adapter) both advances the retry instant and answers [scheduledTick]'s wait
/// with no real sleep. The outbox stamps its entries' `createdAtMillis` from
/// its own `createdAtMillis:` seam and orders the queue by it, so a host that
/// drives both on a virtual clock passes the virtual instant there too —
/// otherwise the drain order comes from one clock and the retry schedule from
/// the other.
final class ZfaSyncWorker<T extends ZorphyEntityBase<K>, K> {
  /// Creates a worker draining [_outbox] on [_policy], talking to the remote
  /// side through [_transport] and reading time from [_clock].
  ///
  /// [pageSize] caps how many entries one drain resolves, so a queue of
  /// thousands drains in bounded pages instead of one unbounded decode; `null`
  /// drains everything due in the tick.
  ///
  /// A policy that [ZfaSyncDrainPolicy.drainsOnEnqueue] subscribes the worker
  /// to the outbox here, so an [ZfaSyncOutbox.enqueue] drains without an
  /// explicit [tick]; [dispose] drops that subscription.
  ZfaSyncWorker({
    required this._outbox,
    required this._clock,
    required this._transport,
    this._policy = const ZfaSyncDrainPolicy.manual(),
    this.pageSize,
    this.telemetry,
    ZfaConnectivityService? connectivity,
  }) : _connectivity = connectivity {
    if (_policy.drainsOnEnqueue) {
      _stopDrainingOnEnqueue = _outbox.onEnqueued(_requestDrain);
    }
    final link = connectivity;
    if (link != null) {
      // A drain skipped while offline would otherwise wait for the next
      // scheduled tick: the reconnect is exactly when the queue is due again.
      _stopWatchingConnectivity = link.onConnectivityChange((previous, next) {
        if (!previous.isOnline && next.isOnline) _requestDrain();
      });
    }
  }

  final ZfaSyncOutbox<T, K> _outbox;
  final ClockService _clock;
  final ZfaSyncTransport<T, K> _transport;
  final ZfaSyncDrainPolicy _policy;

  /// The link state the worker obeys, when a host supplies one.
  ///
  /// Offline (or behind a captive portal) no drain touches the transport or
  /// the retry stamping: the work is paused, not failed. A drain requested
  /// while paused resumes as soon as the link reports online.
  final ZfaConnectivityService? _connectivity;

  void Function()? _stopWatchingConnectivity;

  /// How many entries one drain resolves, or `null` for every due entry.
  ///
  /// A page bounds the decode a tick pays for, so a queue of thousands drains
  /// in bounded passes instead of one unbounded read.
  final int? pageSize;

  /// Receives one OTel span record per drain, or `null` for none
  /// (zuraffa_core#346).
  ///
  /// A worker has no ambient [ZfaContext], so the record correlates by the
  /// stable `zfa.sync` trace id and carries the pushed/conflict counts as
  /// attributes; the timestamp and duration come from [_clock], so a virtual
  /// clock keeps them deterministic.
  final TelemetryInstrumentation? telemetry;

  void Function()? _stopDrainingOnEnqueue;

  /// Whether an enqueue arrived while a drain was in flight.
  ///
  /// A second [tick] during a drain hands back the in-flight future instead of
  /// starting another, so the enqueue's notification would be lost; the flag
  /// remembers it and [_drainOnce] drains once more when the current drain
  /// ends. A burst of enqueues coalesces into that one extra drain.
  bool _drainRequested = false;

  /// The drain this worker has in flight, or `null` when it is idle.
  ///
  /// A second [tick] during a drain answers from this field instead of starting
  /// another, so a worker's stamp operations are never interleaved with its
  /// own.
  Future<Result<ZfaSyncTick<T, K>, AppFailure>>? _inFlight;

  /// The conflicts the latest drain reported, in resolve order.
  final List<ZfaSyncConflict<T, K>> _conflicts = <ZfaSyncConflict<T, K>>[];

  /// The registered conflict listeners.
  final List<void Function(ZfaSyncConflict<T, K>)> _conflictListeners =
      <void Function(ZfaSyncConflict<T, K>)>[];

  /// The cadence this worker drains on.
  ZfaSyncDrainPolicy get policy => _policy;

  /// The outbox this worker drains, exposed so coordinators can verify
  /// worker/outbox pairing without duplicating a private reference.
  ZfaSyncOutbox<T, K> get outbox => _outbox;

  /// The conflicts the latest drain reported, as an unmodifiable snapshot.
  ///
  /// A `failOnConflict` key that diverged is left queued and reported here
  /// with its key and both patches, so a coordinator can publish a typed
  /// conflict reaction without parsing the failure message. A drain without a
  /// conflict clears it.
  List<ZfaSyncConflict<T, K>> get lastConflicts =>
      List<ZfaSyncConflict<T, K>>.unmodifiable(_conflicts);

  /// Registers [listener] to be called once per conflict the next drain
  /// reports, and returns the function that removes it.
  ///
  /// Notifications fire in resolve order, before [tick] answers, so a listener
  /// sees the conflict with the same typed key and patches [lastConflicts]
  /// exposes afterwards.
  void Function() onConflict(void Function(ZfaSyncConflict<T, K>) listener) {
    _conflictListeners.add(listener);
    return () => _conflictListeners.remove(listener);
  }

  /// Drops the [ZfaSyncDrainPolicy.drainsOnEnqueue] subscription, so a worker
  /// that is discarded stops draining the outbox it was built for.
  ///
  /// A worker on any other policy holds no subscription, so this is a no-op
  /// for it.
  void dispose() {
    _stopDrainingOnEnqueue?.call();
    _stopDrainingOnEnqueue = null;
    _stopWatchingConnectivity?.call();
    _stopWatchingConnectivity = null;
    _drainRequested = false;
    _disposed = true;
    // Drop the registered listeners: a discarded worker must not retain the
    // closures (and through them, their owners) for the life of the object.
    _conflictListeners.clear();
  }

  /// Whether [dispose] has released this worker.
  bool _disposed = false;

  /// Whether [drainAndClose] has stopped this worker from draining again.
  bool _closed = false;

  /// Stops draining and waits up to [timeout] for the drain in flight
  /// (issue #345).
  ///
  /// [dispose] runs first so no new drain starts: it drops the enqueue
  /// subscription and clears a queued re-drain. The captured drain still
  /// finishes its push and retires the batch; when the budget expires the
  /// worker answers [ZfaDrainOutcome.timedOut] and that drain keeps running to
  /// its own end, its result stamped on the outbox as usual.
  Future<ZfaDrainOutcome> drainAndClose(Duration timeout) {
    _closed = true;
    final inFlight = _inFlight;
    dispose();
    return zfaAwaitDrain(inFlight, timeout);
  }

  /// Drains the queue once, now: read the remote patches, merge the due queue,
  /// push the merged batch, then retire it.
  ///
  /// Entries whose persisted retry instant is still in the future are left
  /// pending by the outbox (they are not due yet), so a tick after a failure
  /// costs nothing until the backoff has elapsed on the clock. An empty queue
  /// costs nothing either: the transport is not called at all.
  ///
  /// Concurrent calls share the in-flight drain: the second caller awaits the
  /// drain already running instead of starting a parallel one.
  ///
  /// Never throws: a typed outbox or transport failure is returned as an `Err`,
  /// and a throwing backend is normalized through [AppFailure.from] into an
  /// `Err` carrying an `UnexpectedFailure`. Either way the patches stay queued
  /// and their retry state is stamped, so the next due tick retries them.
  Future<Result<ZfaSyncTick<T, K>, AppFailure>> tick() {
    if (_closed) {
      // A closed worker refuses new work with a typed failure: a drain started
      // after shutdown would outlive the lifecycle that closed it.
      return Future<Result<ZfaSyncTick<T, K>, AppFailure>>.value(
        Result<ZfaSyncTick<T, K>, AppFailure>.err(
          PolicyDeniedFailure.fromTrusted(
            code: 'sync.worker.closed',
            isRetryable: false,
            message:
                'ZfaSyncWorker is closed by drainAndClose and drains no more',
          ),
        ),
      );
    }
    final inFlight = _inFlight;
    if (inFlight != null) return inFlight;
    final paused = _pausedFailure();
    if (paused != null) {
      return Future<Result<ZfaSyncTick<T, K>, AppFailure>>.value(
        Result<ZfaSyncTick<T, K>, AppFailure>.err(paused),
      );
    }
    final startedAt = _clock.now();
    final started = _drainOnce().then((result) {
      final endedAt = _clock.now();
      telemetry?.record(
        zfaSpanRecord(
          name: 'zfa.sync.tick',
          timestamp: endedAt,
          traceId: 'zfa.sync',
          elapsed: endedAt.difference(startedAt),
          status: result is Ok<ZfaSyncTick<T, K>, AppFailure>
              ? TelemetryStatus.ok
              : TelemetryStatus.error,
          attributes: <String, Object?>{
            'pushed': result.valueOrNull?.pushed.length ?? 0,
            'conflicts': result.valueOrNull?.conflicts.length ?? 0,
          },
        ),
      );
      return result;
    });
    _inFlight = started;
    return started;
  }

  /// The typed pause a drain returns while the link is unusable, or `null`.
  ///
  /// Nothing is stamped on the queue: an offline link is not a failed attempt,
  /// so it must not spend the entries' retry budget. The returned failure is
  /// retryable, so a caller that retries does so for free once online.
  AppFailure? _pausedFailure() {
    final link = _connectivity;
    if (link == null || link.isOnline) return null;
    return AppFailure.network(
      message: 'Sync paused: connectivity is ${link.current.name}.',
      code: 'sync_paused_offline',
    );
  }

  /// Waits out the policy's `tickDelay` on `ClockService`, then [tick]s once.
  ///
  /// The wait is the only difference from [tick]: a virtual clock answers it by
  /// advancing simulated time, so a scheduling test proves the cadence without
  /// sleeping for real.
  Future<Result<ZfaSyncTick<T, K>, AppFailure>> scheduledTick() async {
    await _clock.sleep(_policy.tickDelay);
    return tick();
  }

  /// Drains once because an entry was queued (under
  /// [ZfaSyncDrainPolicy.drainsOnEnqueue]) or the link returned.
  ///
  /// Fire and forget by design: the caller is an [ZfaSyncOutbox.enqueue] or a
  /// connectivity transition, not the caller of the drain, so there is no
  /// `Future` to return to it. Nothing escapes unobserved — [tick] never
  /// throws, it reports through the `Err` branch — and a failure that needs
  /// acting on is still readable from the queue's stamped retry state.
  void _requestDrain() {
    if (_disposed) return;
    if (_inFlight != null) {
      // tick() would answer with the in-flight future and this enqueue would
      // never drain; remember it and drain again when the current one ends.
      _drainRequested = true;
      return;
    }
    unawaited(tick());
  }

  /// Runs one drain and clears [_inFlight] however it ends, so a worker whose
  /// drain failed is idle again for the next tick.
  ///
  /// A drain an enqueue requested while this one was running starts here, once
  /// this one has ended: the enqueue saw the in-flight drain and could not
  /// start it itself.
  Future<Result<ZfaSyncTick<T, K>, AppFailure>> _drainOnce() async {
    try {
      var result = await _runTick();
      // An enqueue that landed while this drain ran asked for another one: it
      // runs HERE, in a loop the flag bounds, rather than by re-entering
      // `tick()` from a `finally`. The re-entrant call made "drain on request"
      // unbounded — the gate's `if (!(_drainRequested))` mutant then spun
      // forever and reported a timeout instead of a survivor, which is a
      // source shape the gate cannot judge (#230 sweep, shard 2).
      while (_drainRequested && !_disposed) {
        _drainRequested = false;
        // A drop between the request and this pass leaves the work to the
        // reconnect listener; running it now would spend the retry budget.
        if (_pausedFailure() != null) break;
        result = await _runTick();
      }
      return result;
    } finally {
      _inFlight = null;
    }
  }

  /// The drain itself: merge, push, retire — stamping retry state on whichever
  /// step failed.
  Future<Result<ZfaSyncTick<T, K>, AppFailure>> _runTick() async {
    _conflicts.clear();
    try {
      if (await _outbox.isEmpty) {
        // Nothing queued, so nothing to merge and nothing to ask the remote
        // side about: a scheduled tick on an idle outbox is a local read.
        return Result<ZfaSyncTick<T, K>, AppFailure>.ok(
          ZfaSyncTick<T, K>(pushed: <K, ZorphyPatch<T>>{}),
        );
      }
      // NOTE: the fetch is intentionally NOT skipped for a non-empty queue
      // whose entries are all in backoff. The fetch is needed because an entry
      // can fall due during the fetch (the clock advances or remote state
      // changes), so a non-empty queue must still be fetched. The empty
      // short-circuit above is the only skip.
      // The base a previous pull committed, if any: a delta pull when it is
      // set, a full pull when it is not.
      final cursor = await _outbox.loadCursor();
      // The base the batch's idempotency key is derived from. A rejected base
      // is kept here (and stays committed) until the batch it covered retired:
      // clearing it first would re-key a replay after a crash as `K(null)` and
      // let the server apply patches it already stored the result of.
      final keyBase = cursor;
      var remote = await _transport.remotePatches(cursor: cursor);
      if (cursor != null) {
        if (remote case Err<ZfaSyncPull<T, K>, AppFailure>(
          failure: SyncCursorRejectedFailure(),
        )) {
          // The server no longer holds that base, so retrying the delta can
          // never resolve: do exactly one full pull instead. The rejected base
          // remains the key base for this batch.
          remote = await _transport.remotePatches();
        }
      }
      // Read the clock AFTER the load: the flush's due instant and the stamped
      // retry both start at the moment the drain decides, so an entry that fell
      // due while the load ran is drained now instead of waiting a whole
      // further interval, and the stamped backoff is not short by the load.
      final nowMillis = _clock.now().millisecondsSinceEpoch;
      switch (remote) {
        case Err<ZfaSyncPull<T, K>, AppFailure>(:final failure):
          // A transport that cannot say what the server holds is the same
          // failure class as a rejected push: nothing may be retired, and the
          // queue waits out a backoff instead of retrying in a tight loop.
          await _stampRetry(failure, nowMillis);
          return Result<ZfaSyncTick<T, K>, AppFailure>.err(failure);
        case Ok<ZfaSyncPull<T, K>, AppFailure>(:final value):
          return await _pushResolved(value, keyBase, nowMillis);
      }
    } on Object catch (error, stackTrace) {
      // A backend or transport that throws is a boundary, not an escape hatch:
      // convert it, and hand the caller the same typed `AppFailure` every other
      // failure path reports.
      final failure = AppFailure.from(error, stackTrace);
      await _stampRetry(failure, _clock.now().millisecondsSinceEpoch);
      return Result<ZfaSyncTick<T, K>, AppFailure>.err(failure);
    }
  }

  /// Merges the queue against [pull], pushes the merged batch and retires it
  /// only once the push was accepted.
  ///
  /// [keyBase] is the base the pull attempt was made from (the rejected base
  /// when the delta was refused, never null merely because the cursor was
  /// dropped): it is half of the batch's idempotency key, so a retry of the
  /// same batch against the same base re-sends the same key. The pull's new
  /// cursor is committed only after every drained entry retired, so a crash
  /// between the push and the retire replays the batch from the old base under
  /// the same key. If that cursor commit itself fails after the push and retire
  /// succeeded, the batch was delivered anyway: the tick is still returned with
  /// the pushed count (the failure is surfaced on the telemetry span) instead
  /// of an `Err` that would drop the count.
  Future<Result<ZfaSyncTick<T, K>, AppFailure>> _pushResolved(
    ZfaSyncPull<T, K> pull,
    String? keyBase,
    int nowMillis,
  ) async {
    final resolution = await _outbox.resolve(
      pull.patches,
      dueAtMillis: nowMillis,
      limit: pageSize,
    );
    switch (resolution) {
      case Err<ZfaOutboxDrain<T, K>, AppFailure>(:final failure):
        await _stampRetry(failure, nowMillis);
        return Result<ZfaSyncTick<T, K>, AppFailure>.err(failure);
      case Ok<ZfaOutboxDrain<T, K>, AppFailure>(:final value):
        _recordConflicts(value.conflicts);
        // A drain that resolved only conflicts has nothing to push: the
        // conflicting entries stayed queued, so the transport is not called.
        if (value.patches.isNotEmpty) {
          final pushed = await _transport.push(
            value.patches,
            idempotencyKey: zfaSyncIdempotencyKey(<String>[
              for (final entry in value.entries) entry.requestId,
            ], keyBase),
          );
          switch (pushed) {
            case Err<void, AppFailure>(:final failure):
              await _stampRetry(failure, nowMillis);
              return Result<ZfaSyncTick<T, K>, AppFailure>.err(failure);
            case Ok<void, AppFailure>():
              // Retire only what the transport accepted: a rejected push above
              // leaves every patch queued, which is the difference between a
              // retry and silent data loss.
              final retired = await _outbox.retire(value);
              // Commit the new base in the same step as the retire, AFTER it,
              // and only when every drained entry retired AND nothing is left
              // queued: an entry an enqueue changed mid-push, a conflicting
              // entry left queued by `failOnConflict`, and entries the page or
              // the due filter left behind are all still pending, and each
              // one's remote delta must be offered again for the next three-way
              // merge — advancing past them would drop those patches silently.
              // A crash in between leaves the old cursor beside the pending
              // entries, so the replay re-pushes the same key.
              if (retired && value.conflicts.isEmpty && await _outbox.isEmpty) {
                final next = pull.cursor;
                try {
                  if (next != null) {
                    await _outbox.saveCursor(next);
                  } else {
                    // A cursorless answer is a full one the server cannot resume
                    // from: keeping the old base would ask for a delta it cannot
                    // serve. Drop it so the next pull is full too.
                    await _outbox.clearCursor();
                  }
                } on Object catch (error) {
                  // The batch was pushed and retired BEFORE this commit, so the
                  // delivery already happened and the tick must carry its count
                  // (issue #909): returning an Err here dropped the tick and the
                  // coordinator reported `delivered: 0` for patches that were
                  // delivered. A failed cursor commit leaves the old base; the
                  // next pull re-offers the batch under the same idempotency key
                  // and the server dedupes it, exactly as a crash between the
                  // push and the retire does. Surface the failure on the
                  // telemetry span rather than swallow it silently.
                  telemetry?.record(
                    zfaSpanRecord(
                      name: 'zfa.sync.cursor_commit_failed',
                      timestamp: _clock.now(),
                      traceId: 'zfa.sync',
                      elapsed: Duration.zero,
                      status: TelemetryStatus.error,
                      attributes: <String, Object?>{
                        'error': '$error',
                        'pushed': value.patches.length,
                      },
                    ),
                  );
                  return Result<ZfaSyncTick<T, K>, AppFailure>.ok(
                    ZfaSyncTick<T, K>(
                      pushed: value.patches,
                      conflicts: value.conflicts,
                    ),
                  );
                }
              }
          }
        }
        // Any clean keys were pushed and retired; every conflict is the
        // outcome the caller gets beside them, not a failure of the drain.
        return Result<ZfaSyncTick<T, K>, AppFailure>.ok(
          ZfaSyncTick<T, K>(pushed: value.patches, conflicts: value.conflicts),
        );
    }
  }

  /// Records [conflicts] on the worker and notifies every listener, in resolve
  /// order.
  ///
  /// A copy of the listener list is iterated, so a listener that unsubscribes
  /// inside the callback cannot mutate the list being walked.
  ///
  /// A listener that throws is contained here: it observes the drain, so its
  /// failure must not abort the push and retire of the clean patches resolved
  /// beside the conflict it was told about (nor hide them behind an `Err` that
  /// has nothing to do with the sync).
  void _recordConflicts(List<ZfaSyncConflict<T, K>> conflicts) {
    _conflicts.addAll(conflicts);
    for (final conflict in conflicts) {
      for (final listener in List<void Function(ZfaSyncConflict<T, K>)>.of(
        _conflictListeners,
      )) {
        try {
          listener(conflict);
        } on Object {
          // Contained by design: see the method doc.
        }
      }
    }
  }

  /// Stamps the queue's durable retry state after [failure], best effort.
  ///
  /// A non-retryable failure is not stamped at all: it needs a local decision,
  /// not a longer wait, and `flush` is batch-atomic, so a growing
  /// `nextRetryAtMillis` on a permanently-failing entry would gate every
  /// healthy entry queued behind it. The caller still receives the typed
  /// failure to act on.
  ///
  /// The queue has already failed here, so a backend that also rejects the
  /// stamp must not turn a typed failure into an escaping exception: the
  /// caller's `Err` is the outcome that matters, and the patches are still
  /// queued either way.
  Future<void> _stampRetry(AppFailure failure, int nowMillis) async {
    if (!failure.isRetryable) return;
    try {
      final attempt = await _outbox.nextAttempt;
      await _outbox.recordAttempt(
        failure: failure,
        nextRetryAtMillis:
            nowMillis + _policy.retryDelay(attempt).inMilliseconds,
      );
    } on Object {
      // Best effort by design: see the method doc.
    }
  }
}
