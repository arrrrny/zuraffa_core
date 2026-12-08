import 'dart:async';

import 'package:zorphy_annotation/zorphy_annotation.dart';
import 'package:zuraffa_core/runtime.dart';

import 'zfa_sync_drain_policy.dart';
import 'zfa_sync_outbox.dart';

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
/// - **What the remote side holds**, through the `remotePatches` loader: the
///   patches the server applied since the shared base, which
///   [ZfaSyncOutbox.flush] three-way merges against the queue.
/// - **What a failed drain costs**, in durable retry state: a transient failure
///   stamps every still-pending entry with its next attempt, the instant it
///   becomes due again (the clock's now plus the policy's backoff) and the
///   failure message, so the queue survives a process restart with its backoff
///   intact instead of retrying in a tight loop. A non-retryable failure is
///   left due immediately: it will not get better with time, and a growing
///   wait would gate every healthy entry queued behind it.
///
/// Every outcome is a `Result`: [tick] returns the outbox's own typed failure
/// and converts a throwing storage backend through `AppFailure.from`, so a
/// caller branches on the failure instead of catching (AGENTS.md rule 4). A
/// failed drain never clears the queue — a lost patch is silent data loss.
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
  /// Creates a worker draining [_outbox] on [_policy], reading the remote side
  /// through [_remotePatches] and time from [_clock].
  ///
  /// A policy that [ZfaSyncDrainPolicy.drainsOnEnqueue] subscribes the worker
  /// to the outbox here, so an [ZfaSyncOutbox.enqueue] drains without an
  /// explicit [tick]; [dispose] drops that subscription.
  ZfaSyncWorker({
    required this._outbox,
    required this._clock,
    required this._remotePatches,
    this._policy = const ZfaSyncDrainPolicy.manual(),
  }) {
    if (_policy.drainsOnEnqueue) {
      _stopDrainingOnEnqueue = _outbox.onEnqueued(_drainOnEnqueued);
    }
  }

  final ZfaSyncOutbox<T, K> _outbox;
  final ClockService _clock;
  final Future<Map<K, ZorphyPatch<T>>> Function() _remotePatches;
  final ZfaSyncDrainPolicy _policy;

  void Function()? _stopDrainingOnEnqueue;

  /// The cadence this worker drains on.
  ZfaSyncDrainPolicy get policy => _policy;

  /// Drops the [ZfaSyncDrainPolicy.drainsOnEnqueue] subscription, so a worker
  /// that is discarded stops draining the outbox it was built for.
  ///
  /// A worker on any other policy holds no subscription, so this is a no-op
  /// for it.
  void dispose() {
    _stopDrainingOnEnqueue?.call();
    _stopDrainingOnEnqueue = null;
  }

  /// Drains the queue once, now.
  ///
  /// Entries whose persisted retry instant is still in the future are left
  /// pending by the outbox (they are not due yet), so a tick after a failure
  /// costs nothing until the backoff has elapsed on the clock. An empty queue
  /// costs nothing either: the remote loader is not called at all.
  ///
  /// Never throws: a typed outbox failure is returned as an `Err`, and a
  /// throwing backend is normalized through [AppFailure.from] into an `Err`
  /// carrying an `UnexpectedFailure`. Either way the queue is kept and its
  /// retry state is stamped, so the next due tick retries the same patches.
  Future<Result<Map<K, ZorphyPatch<T>>, AppFailure>> tick() async {
    try {
      if (await _outbox.isEmpty) {
        // Nothing queued, so nothing to merge and nothing to ask the remote
        // side about: a scheduled tick on an idle outbox is a local read.
        return Result<Map<K, ZorphyPatch<T>>, AppFailure>.ok(
          <K, ZorphyPatch<T>>{},
        );
      }
      final remote = await _remotePatches();
      // Read the clock AFTER the load: the flush's due instant and the stamped
      // retry both start at the moment the drain decides, so an entry that fell
      // due while the load ran is drained now instead of waiting a whole
      // further interval, and the stamped backoff is not short by the load.
      final nowMillis = _clock.now().millisecondsSinceEpoch;
      final outcome = await _outbox.flush(remote, dueAtMillis: nowMillis);
      if (outcome is Err<Map<K, ZorphyPatch<T>>, AppFailure>) {
        await _stampRetry(outcome.failure, nowMillis);
      }
      return outcome;
    } on Object catch (error, stackTrace) {
      // A backend that throws is a boundary, not an escape hatch: convert it,
      // and hand the caller the same typed `AppFailure` every other failure
      // path reports.
      final failure = AppFailure.from(error, stackTrace);
      await _stampRetry(failure, _clock.now().millisecondsSinceEpoch);
      return Result<Map<K, ZorphyPatch<T>>, AppFailure>.err(failure);
    }
  }

  /// Waits out the policy's `tickDelay` on `ClockService`, then [tick]s once.
  ///
  /// The wait is the only difference from [tick]: a virtual clock answers it by
  /// advancing simulated time, so a scheduling test proves the cadence without
  /// sleeping for real.
  Future<Result<Map<K, ZorphyPatch<T>>, AppFailure>> scheduledTick() async {
    await _clock.sleep(_policy.tickDelay);
    return tick();
  }

  /// Drains once because an entry was queued, under
  /// [ZfaSyncDrainPolicy.drainsOnEnqueue].
  ///
  /// Fire and forget by design: the caller is an [ZfaSyncOutbox.enqueue], not
  /// the caller of the drain, so there is no `Future` to return to it. Nothing
  /// escapes unobserved — [tick] never throws, it reports through the `Err`
  /// branch — and a failure that needs acting on is still readable from the
  /// queue's stamped retry state.
  void _drainOnEnqueued() {
    unawaited(tick());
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
