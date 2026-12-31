import 'dart:async';
import 'dart:collection';

import 'package:zuraffa_core/runtime.dart'
    show
        AppFailure,
        CancelledFailure,
        Err,
        Ok,
        PolicyDeniedFailure,
        Result,
        TelemetryInstrumentation,
        TelemetryStatus,
        ZfaContext,
        ZfaContextAbortedException,
        zfaContextSpanRecord;

import '../lifecycle/zfa_drain.dart';
import 'zfa_reaction_dead_letter.dart';

import 'zfa_reaction.dart';
import 'zfa_reaction_buffer.dart';
import 'zfa_reaction_retry_policy.dart';

export 'zfa_reaction.dart';
export 'zfa_reaction_retry_policy.dart';

part 'zfa_reaction_bus_buffer.dart';
part 'zfa_reaction_bus_cascade.dart';

/// Event-driven choreography over a set of typed reactions (ZFC-005).
///
/// [run] executes an intent, and whenever a hop's runtime `(intent, output)`
/// types match a registered reaction, the bus maps to the next intent, derives
/// a child [ZfaContext] (carrying the reaction id as metadata and a fresh span)
/// and dispatches it. The chain ends at the first hop no reaction matches — or
/// at the hop that fails, whose [Err] is returned.
///
/// ## Cycle protection
///
/// Choreography is a graph, so a badly wired set of reactions can loop. Two
/// independent guards turn that into a typed [AppFailure.policyDenied] instead
/// of an endless cascade:
///
/// - **Cycle detection** — a reaction that fires again for an identity it has
///   already consumed has returned the chain to a state it occupied, so it
///   would repeat forever: the bus halts with `code: 'reaction.cycle'`. The
///   identity is the reaction's [ZfaReaction.cycleKey] — the consumed intent,
///   unless the reaction declared a [ZfaReaction.retryKey].
/// - **Depth guard** — the chain may not exceed [maxCascadeDepth] reaction
///   hops, and no single reaction may fire more than its own
///   [ZfaReaction.maxDepth] (which defaults to [maxCascadeDepth]); when a
///   further hop would exceed either bound the bus halts with
///   `code: 'reaction.cycleDepth'`, naming the reaction for the per-reaction
///   bound. Both guards count *fired hops*, so the handler always gets its
///   first run: `maxCascadeDepth: 1` lets one reaction fire, and the hop that
///   would be the second is refused instead of dispatched.
///
/// A reaction that fires again for a *different* identity is not a cycle: a
/// recursion that terminates (paging, tree walks) is legitimate, and the depth
/// guard bounds it.
///
/// ## Value equality and retry-style reactions
///
/// Cycle identity is compared by **value** (`==`), not by identity — the
/// intent type decides what "the same intent" means. Two consequences:
///
/// - A retry-style reaction that maps an intent back to a *value-equal* one
///   (poll-until-ready, backoff, re-fetch — the redesign's
///   `ScrapeRunCompleted -> ScheduleNextRefresh` loop) would be halted as a
///   cycle on its second firing even though each attempt is legitimate. It
///   declares `retryKey: (intent, output) => output.attempt` — which field
///   makes each attempt distinct — and the bus tracks `(reaction, retryKey)`
///   instead, so the loop recurses to the reaction's own
///   [ZfaReaction.maxDepth] and stops there (`zuraffa_core#155`). Without a
///   `retryKey` the same reaction is halted on the second value-equal firing,
///   exactly as before.
/// - A reaction emitting a new-but-equal intent without a `retryKey` is caught
///   as a cycle; one emitting a new instance of a type *without* `==` compares
///   as always-different and is bounded by the depth guard alone.
///
/// Cancellation, deadline and budget are enforced at every hop through
/// [ZfaContext.throwIfCancelled]: a hop that would run through a done context is not
/// dispatched, and the matching typed failure is returned.
class ZfaReactionBus {
  /// Creates a bus with the given depth guard (default `8` reaction hops).
  ///
  /// [maxCascadeDepth] must allow at least one hop: a guard below `1` would
  /// refuse every cascade, which is a wiring mistake, so it is rejected here
  /// rather than silently mis-bounding the choreography.
  ZfaReactionBus({
    this.maxCascadeDepth = 8,
    this.maxBufferedRuns = 1024,
    this.telemetry,
  }) {
    if (maxCascadeDepth < 1) {
      throw ArgumentError.value(
        maxCascadeDepth,
        'maxCascadeDepth',
        'must allow at least one reaction hop',
      );
    }
    if (maxBufferedRuns < 1) {
      throw ArgumentError.value(
        maxBufferedRuns,
        'maxBufferedRuns',
        'must allow at least one buffered run',
      );
    }
  }

  /// The maximum number of reaction hops the bus will fire in one [run].
  final int maxCascadeDepth;

  /// The maximum number of paused runs held in [_buffer].
  ///
  /// On overflow the OLDEST buffered run is discarded with a typed failure (its
  /// caller is completed, never left hanging), so a paused bus under a flood
  /// cannot grow without bound.
  final int maxBufferedRuns;

  /// Receives one OTel span record per dispatched hop, or `null` for none
  /// (zuraffa_core#346).
  ///
  /// The span is the hop's own context identity, its reaction id, its attempt
  /// count and its measured duration, so a sink can reconstruct the chain
  /// without parsing the bus's report.
  final TelemetryInstrumentation? telemetry;

  final List<ZfaReaction<Object, Object>> _reactions =
      <ZfaReaction<Object, Object>>[];

  /// The next default reaction id. Monotonic and never reset by [unregister],
  /// so a retired id is never reissued.
  int _nextReactionId = 0;

  bool _paused = false;
  bool _draining = false;
  bool _closed = false;
  Completer<void>? _drainDone;

  /// The in-flight `drainAndClose` future, so concurrent callers share one
  /// drain instead of each owning a budget and a completer (#692).
  Future<ZfaDrainOutcome>? _drainCloseFuture;
  final DoubleLinkedQueue<ZfaReactionBufferEntry> _buffer =
      DoubleLinkedQueue<ZfaReactionBufferEntry>();

  /// The direct dispatches [run] started outside the buffer, so
  /// [drainAndClose] waits for them too: a run that bypassed `_drain` is
  /// tracked by neither `_draining` nor [_drainDone].
  final Set<Future<void>> _inFlight = <Future<void>>{};

  /// Whether [run] buffers instead of dispatching.
  ///
  /// Set by [pause], cleared by [resume] once its drain is done. It is a state
  /// read, never a method parameter: the bus's mode is the bus's, so a caller
  /// cannot accidentally dispatch one run "unpaused" around the bootstrap's
  /// gate. It stays `true` while a resumed buffer is draining, because a run
  /// arriving then is buffered behind the pending ones rather than overtaking
  /// them.
  bool get isPaused => _paused || _draining;

  /// Stops dispatching: every [run] from now buffers in FIFO order and invokes
  /// no handler until [resume].
  ///
  /// Called during a drain it stops the drain after the run in flight, leaving
  /// the remainder buffered for the next [resume].
  void pause() {
    _paused = true;
  }

  /// Resumes dispatching and flushes the buffer in FIFO order.
  ///
  /// Buffered runs are dispatched one after the other, so the handler sees
  /// them in the order they were buffered even though each run awaits its
  /// handler. The drain re-reads the buffer after every run, so a [run]
  /// issued while it is in progress joins the back of the queue instead of
  /// overtaking it, and the bus is only unpaused once the buffer is empty.
  void resume() {
    _paused = false;
    if (_draining || _buffer.isEmpty) return;
    _draining = true;
    unawaited(_drain());
  }

  /// Stops accepting reactions and drains the buffer within [timeout]
  /// (issue #345).
  ///
  /// New [run]s are refused from now on, the buffer is flushed in FIFO order,
  /// and the bus waits for the drain. When the budget expires the runs still
  /// buffered are discarded (each caller completes with
  /// `reaction.bufferCleared`) and the bus answers [ZfaDrainOutcome.timedOut];
  /// a handler already executing is never torn down mid-hop.
  /// Stops accepting reactions and drains the buffer within [timeout]
  /// (issue #345).
  ///
  /// Concurrent calls share one drain: the first call owns the drain future and
  /// an overlapping call joins it instead of starting a second drain or
  /// applying its own budget to a drain another caller owns
  /// (zuraffa_core#692). The memo clears once the drain settles, so a later
  /// call on the closed bus answers immediately rather than awaiting a
  /// finished drain.
  Future<ZfaDrainOutcome> drainAndClose(Duration timeout) {
    final active = _drainCloseFuture;
    if (active != null) return active;
    final future = _drainAndClose(timeout);
    _drainCloseFuture = future;
    unawaited(
      future.whenComplete(() {
        if (identical(_drainCloseFuture, future)) _drainCloseFuture = null;
      }),
    );
    return future;
  }

  Future<ZfaDrainOutcome> _drainAndClose(Duration timeout) async {
    _closed = true;
    _paused = false;
    if (_draining) {
      // A drain started by resume() has no completer yet; mint the one its
      // finally will complete. No await sits between the check and the mint,
      // so the drain cannot finish in between.
      _drainDone ??= Completer<void>();
    } else if (_buffer.isNotEmpty) {
      _draining = true;
      _drainDone = Completer<void>();
      unawaited(_drain());
    }
    // The in-flight set is snapshotted now, while still synchronous: a closed
    // bus starts no new direct run, so this is every one that can outlive the
    // buffer drain.
    final pending = <Future<void>>[..._inFlight];
    final drainDone = _drainDone;
    if (drainDone != null) pending.add(drainDone.future);
    final outcome = await zfaAwaitDrain(
      pending.isEmpty ? null : Future.wait(pending),
      timeout,
    );
    if (outcome == ZfaDrainOutcome.timedOut) clearBuffer();
    return outcome;
  }

  /// Discards every buffered run without invoking its handler.
  ///
  /// Each discarded caller completes with an [AppFailure] carrying
  /// `code: 'reaction.bufferCleared'` instead of hanging: the bootstrap's
  /// Phase 3 rollback tears modules down and must not leave a caller waiting on
  /// a reaction it will never dispatch.
  void clearBuffer() {
    final pending = List<ZfaReactionBufferEntry>.of(_buffer);
    _buffer.clear();
    for (final reaction in pending) {
      reaction.discard();
    }
  }

  /// Executes [intent] and follows the reaction chain to its terminal report,
  /// or buffers it FIFO while the bus [isPaused].
  ///
  /// While paused no handler is invoked: the returned future completes when
  /// [resume] flushes the buffer, or with a `reaction.bufferCleared` failure
  /// when [clearBuffer] discards it.
  Future<Result<ZfaReactionRun, AppFailure>> run(
    Object? intent,
    ZfaContext context, {
    required ZfaReactionRunner handler,
    ZfaReactionDeadLetter? deadLetter,
    ZfaReactionIntentCodec? intentCodec,
  }) {
    if (_closed) {
      return Future<Result<ZfaReactionRun, AppFailure>>.value(
        Result<ZfaReactionRun, AppFailure>.err(
          PolicyDeniedFailure.fromTrusted(
            code: 'reaction.bus.closed',
            isRetryable: false,
            message:
                'ZfaReactionBus is closed by drainAndClose and accepts no '
                'reaction',
          ),
        ),
      );
    }
    if (!_paused && !_draining) {
      final running = _runNow(
        intent,
        context,
        handler: handler,
        deadLetter: deadLetter,
        intentCodec: intentCodec,
      );
      // Mirror the run into the in-flight set without altering what the caller
      // receives: the tracked future never carries the run's error.
      late final Future<void> tracked;
      tracked = running
          .then<void>((_) {}, onError: (Object _) {})
          .whenComplete(() => _inFlight.remove(tracked));
      _inFlight.add(tracked);
      return running;
    }
    // An already-aborted context must not be buffered: buffering it would hang
    // its caller until a resume/clear that may never come (zuraffa_core#692).
    final aborted = context.abortFailure;
    if (aborted != null) {
      return Future<Result<ZfaReactionRun, AppFailure>>.value(
        Result<ZfaReactionRun, AppFailure>.err(aborted),
      );
    }
    final buffered = ZfaReactionBufferEntry(
      () => _runNow(
        intent,
        context,
        handler: handler,
        deadLetter: deadLetter,
        intentCodec: intentCodec,
      ),
    );
    if (_buffer.length + 1 > maxBufferedRuns) {
      // An overflow discard is a flood, not a teardown: it carries its own
      // code so a caller can tell the two apart.
      _buffer.removeFirst().discard(
        code: 'reaction.bufferOverflow',
        message: 'Buffered reaction discarded by overflow',
      );
    }
    _buffer.add(buffered);
    // Drop the entry if its context is cancelled while it waits in the buffer,
    // so a cancelled run is not flushed on a later resume (zuraffa_core#692).
    // The entry is removed from the buffer before it flushes, so an in-flight
    // run is never discarded here; the detach keeps a completed run's listener
    // from lingering on the context.
    final detach = context.cancellation.addCancelListener(() {
      if (_buffer.remove(buffered)) {
        buffered.discard(
          code: 'reaction.cancelled',
          message: 'Buffered reaction discarded: its context was cancelled',
        );
      }
    });
    unawaited(
      buffered.future.then((_) => detach(), onError: (Object _) => detach()),
    );
    return buffered.future;
  }

  /// The registered reactions, in registration order (the choreography graph).
  ///
  /// The view is unmodifiable: a caller reads the graph, it never rewires the
  /// bus through it.
  List<ZfaReaction<Object, Object>> get reactions =>
      UnmodifiableListView<ZfaReaction<Object, Object>>(_reactions);

  /// Registers a reaction for the `(I, O)` type pair and returns it.
  ///
  /// [reactionId] names the hop; when omitted it defaults to
  /// `reaction-<sequence>`, a per-bus monotonically increasing id, so an id is
  /// never reused after [unregister] (a reused id would collide in telemetry
  /// spans, dead-letter entries and cycle-halt messages). [maxDepth] bounds
  /// this reaction's own hops (`null` inherits [maxCascadeDepth]) and
  /// [retryKey] declares which field makes each attempt of a recursive
  /// reaction distinct — a refresh-style reaction passes
  /// `retryKey: (run, out) => out.attempt` and is then no longer halted as a
  /// cycle (zuraffa_core#155).
  ///
  /// [maxDepth] must allow at least one hop, for the same reason the bus
  /// refuses a guard below `1`: it would refuse every firing of this reaction,
  /// which is a wiring mistake rather than a bound. A [retryPolicy] must allow
  /// at least one attempt for the same reason.
  ZfaReaction<I, O> onSuccess<I extends Object, O extends Object>(
    Object? Function(I input, O output) toIntent, {
    String? reactionId,
    int? maxDepth,
    Object? Function(I input, O output)? retryKey,
    ZfaReactionRetryPolicy? retryPolicy,
  }) {
    if (maxDepth != null && maxDepth < 1) {
      throw ArgumentError.value(
        maxDepth,
        'maxDepth',
        'must allow at least one reaction hop',
      );
    }
    if (retryPolicy != null && retryPolicy.maxAttempts < 1) {
      throw ArgumentError.value(
        retryPolicy.maxAttempts,
        'retryPolicy.maxAttempts',
        'must allow at least one attempt',
      );
    }
    final reaction = ZfaReaction<I, O>(
      reactionId: reactionId ?? 'reaction-${_nextReactionId++}',
      toIntent: toIntent,
      maxDepth: maxDepth,
      retryKey: retryKey,
      retryPolicy: retryPolicy,
    );
    _reactions.add(reaction);
    return reaction;
  }

  /// Removes [reaction] from the bus, so a long-lived bus does not accumulate
  /// reactions a caller has finished with. Removing an unregistered reaction is
  /// a no-op.
  void unregister(ZfaReaction<Object, Object> reaction) {
    _reactions.remove(reaction);
  }
}
