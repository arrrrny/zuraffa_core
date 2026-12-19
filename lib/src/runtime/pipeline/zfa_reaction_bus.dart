import 'dart:async';
import 'dart:collection';

import 'package:zuraffa_core/runtime.dart'
    show
        AppFailure,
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

/// A reaction that fired, together with the identity it re-enters on.
typedef _Hop = ({ZfaReaction<Object, Object> reaction, Object? key});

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

  Future<void> _drain() async {
    try {
      // Re-checked per item: a pause() (or a clearBuffer() that empties the
      // queue) stops the drain between dispatches, never mid-run. A closed bus
      // ignores the pause: a handler pausing mid-teardown must not strand the
      // callers still buffered behind it.
      while (_buffer.isNotEmpty && (!_paused || _closed)) {
        await _buffer.removeFirst().flush();
      }
    } finally {
      // A closed bus is never reported drained with callers still buffered:
      // discard them (each completes with `reaction.bufferCleared`) instead of
      // completing [_drainDone] under them.
      if (_closed && _buffer.isNotEmpty) clearBuffer();
      _draining = false;
      _drainDone?.complete();
      _drainDone = null;
    }
  }

  /// Stops accepting reactions and drains the buffer within [timeout]
  /// (issue #345).
  ///
  /// New [run]s are refused from now on, the buffer is flushed in FIFO order,
  /// and the bus waits for the drain. When the budget expires the runs still
  /// buffered are discarded (each caller completes with
  /// `reaction.bufferCleared`) and the bus answers [ZfaDrainOutcome.timedOut];
  /// a handler already executing is never torn down mid-hop.
  Future<ZfaDrainOutcome> drainAndClose(Duration timeout) async {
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

  /// Executes [intent] and follows the reaction chain to its terminal report.
  ///
  /// The returned report names every hop the chain dispatched, and carries the
  /// failure (with the failed hop and its intent) when the chain ended badly:
  /// a hop failure, a callback failure, or a cycle-guard halt. The outer
  /// result is `Ok` whenever a report was produced, even for a failed chain —
  /// read [ZfaReactionRun.hasFailure] (or the report's [ZfaReactionRun.failure])
  /// rather than the result's `isErr`. A context that is already done before a
  /// hop is dispatched ends the chain with its typed failure rather than
  /// running it.
  ///
  /// A hop whose dispatch fails with a retryable failure is retried under the
  /// [ZfaReaction.retryPolicy] of the reaction that resolved its intent, waiting
  /// on [ZfaContext.clock] between attempts and aborting that wait when the
  /// context is cancelled (zuraffa_core#241). When [deadLetter] is given, a hop
  /// that fails for good is written to it once, encoded through [intentCodec];
  /// the entry can be replayed after a restart. A write that itself fails is
  /// answered as `Err` (the one case the outer result is not a report): its
  /// storage failure never escapes as an uncaught exception.
  Future<Result<ZfaReactionRun, AppFailure>> _runNow(
    Object? intent,
    ZfaContext context, {
    required ZfaReactionRunner handler,
    ZfaReactionDeadLetter? deadLetter,
    ZfaReactionIntentCodec? intentCodec,
  }) async {
    if (deadLetter != null && intentCodec == null) {
      throw ArgumentError.value(
        intentCodec,
        'intentCodec',
        'is required when a dead letter is configured',
      );
    }
    final hops = <ZfaReactionHop>[];
    final fired = <_Hop>[];
    final firedByReaction = <ZfaReaction<Object, Object>, int>{};
    var current = intent;
    var currentContext = context;
    ZfaReaction<Object, Object>? activeReaction;
    // The loop is bounded by the depth guard, never by the reaction graph:
    // every iteration either returns or records one fired hop, and no hop is
    // fired past [maxCascadeDepth], so a mis-wired (or adversarial) graph
    // cannot spin it forever.
    while (true) {
      final hopStarted = currentContext.clock.now;
      var attempts = 0;
      Result<Object?, AppFailure> result;
      while (true) {
        attempts++;
        result = await _dispatch(handler, current, currentContext);
        if (result is Ok<Object?, AppFailure>) break;
        final failure = result.errorOrNull!;
        final policy = activeReaction?.retryPolicy;
        if (policy == null ||
            !failure.isRetryable ||
            attempts >= policy.maxAttempts) {
          break;
        }
        await _sleepUnlessCancelled(currentContext, policy.delayFor(attempts));
      }
      telemetry?.record(
        zfaContextSpanRecord(
          name: 'zfa.reaction.hop',
          context: currentContext,
          elapsed: currentContext.clock.now.difference(hopStarted),
          status: result is Ok<Object?, AppFailure>
              ? TelemetryStatus.ok
              : TelemetryStatus.error,
          attributes: <String, Object?>{
            'reactionId': activeReaction?.reactionId,
            'attempts': attempts,
          },
        ),
      );
      if (result case Err<Object?, AppFailure>(:final failure)) {
        final hop = ZfaReactionHop(
          reactionId: activeReaction?.reactionId,
          intent: current,
          failure: failure,
          attempts: attempts,
        );
        hops.add(hop);
        if (deadLetter != null) {
          try {
            await deadLetter.write(
              ZfaReactionDeadLetterEntry(
                intentName: intentCodec!.intentName(current),
                intent: current,
                failure: failure,
                reactionId: activeReaction?.reactionId,
                attempts: attempts,
              ),
            );
          } on Object catch (error, stackTrace) {
            // A storage failure while dead-lettering is a failure of the
            // durability side channel, not an escape hatch: the bus promises
            // every hop lands on the typed result channel.
            return Err<ZfaReactionRun, AppFailure>(
              AppFailure.from(error, stackTrace),
            );
          }
        }
        return _report(
          ZfaReactionRun(
            fired: hops,
            failedHop: hop,
            failedIntent: current,
            failure: failure,
          ),
        );
      }
      final output = (result as Ok<Object?, AppFailure>).value;
      final reaction = _firstMatch(current, output);
      hops.add(
        ZfaReactionHop(
          reactionId: activeReaction?.reactionId,
          intent: current,
          output: output,
          attempts: attempts,
        ),
      );
      if (reaction == null) {
        return _report(ZfaReactionRun(fired: hops, output: output));
      }
      // Count fired hops, not dispatches: the guards refuse the hop that would
      // exceed them, so the handler's first run is never refused.
      //
      // Spelled `count + 1 > bound`, not `count >= bound`: the verdict is the
      // same, but the plain comparison's `==` mutant is equivalent (the count
      // can never pass the bound, so it is always exactly equal when checked)
      // and unkillable, while every mutant of the arithmetic form changes the
      // verdict a test observes.
      if (fired.length + 1 > maxCascadeDepth) {
        return _halt(
          hops,
          'Reaction chain exceeded maxCascadeDepth $maxCascadeDepth',
          'reaction.cycleDepth',
        );
      }
      // A reaction may declare a tighter bound than the chain it sits in; the
      // halt names the reaction so a mis-wired refresh is locatable.
      final reactionDepth = reaction.maxDepth ?? maxCascadeDepth;
      if (_depthExhausted(firedByReaction, reaction, reactionDepth)) {
        return _halt(
          hops,
          'Reaction ${reaction.reactionId} exceeded its maxDepth '
              '$reactionDepth',
          'reaction.cycleDepth',
        );
      }
      final key = _guard(() => reaction.cycleKey(current, output));
      if (key case Err<Object?, AppFailure>(:final failure)) {
        return _failure(hops, current, failure);
      }
      final hop = (
        reaction: reaction,
        key: (key as Ok<Object?, AppFailure>).value,
      );
      if (_isCycle(fired, hop)) {
        return _halt(
          hops,
          'Reaction cycle halted at ${reaction.reactionId}',
          'reaction.cycle',
        );
      }
      fired.add(hop);
      firedByReaction.update(reaction, (count) => count + 1, ifAbsent: () => 1);
      final next = _guard(() => reaction.resolve(current, output));
      if (next case Err<Object?, AppFailure>(:final failure)) {
        return _failure(hops, current, failure);
      }
      current = (next as Ok<Object?, AppFailure>).value;
      currentContext = _childContext(currentContext, reaction.reactionId);
      activeReaction = reaction;
    }
  }

  /// Runs one hop, mapping a thrown typed failure onto the result channel.
  ///
  /// A hop is never dispatched through a done context: cancellation, an
  /// expired deadline or an exhausted budget ends the chain with the typed
  /// failure [ZfaContext.throwIfCancelled] produces.
  Future<Result<Object?, AppFailure>> _dispatch(
    ZfaReactionRunner handler,
    Object? intent,
    ZfaContext context,
  ) async {
    try {
      context.throwIfCancelled();
      return await handler(intent, context);
    } on ZfaContextAbortedException catch (aborted) {
      return Err<Object?, AppFailure>(aborted.failure);
    } on AppFailure catch (failure) {
      return Err<Object?, AppFailure>(failure);
    } on Object catch (error, stackTrace) {
      // A handler that throws a raw error must not escape as an uncaught async
      // error: the bus promises every hop lands on the typed result channel.
      return Err<Object?, AppFailure>(AppFailure.from(error, stackTrace));
    }
  }

  /// Waits [delay] on the context's clock, ending early when the context is
  /// cancelled.
  ///
  /// A retry backoff is a wait the caller can abort: the sleep is raced
  /// against a detachable cancellation listener, so a cancelled context does
  /// not sit out a long delay before the next hop observes it. The listener is
  /// detached once the race settles, so a completed backoff retains nothing on
  /// the token. The sleep itself still cannot be cancelled through
  /// [ZfaClock.sleep] — its timer elapses on its own, which costs nothing under
  /// a [ZfaVirtualClock] (the sleep returns at once) and is a bounded pending
  /// timer under the wall clock.
  static Future<void> _sleepUnlessCancelled(
    ZfaContext context,
    Duration delay,
  ) async {
    final abort = Completer<void>();
    final detach = context.cancellation.addCancelListener(abort.complete);
    try {
      await Future.any<void>(<Future<void>>[
        context.clock.sleep(delay),
        abort.future,
      ]);
    } finally {
      detach();
    }
  }

  /// The first registered reaction matching the hop.
  ZfaReaction<Object, Object>? _firstMatch(Object? intent, Object? output) {
    for (final reaction in _reactions) {
      if (reaction.matches(intent, output)) return reaction;
    }
    return null;
  }

  /// Whether [reaction] has already fired its last permitted hop.
  ///
  /// `count + 1 > depth` rather than `count >= depth`: the same verdict for
  /// every count (the count grows by exactly one per firing), but the
  /// comparison's own mutants stay distinguishable — `==` on the plain count
  /// is equivalent and unkillable, while `==` here halts a hop early.
  static bool _depthExhausted(
    Map<ZfaReaction<Object, Object>, int> firedBy,
    ZfaReaction<Object, Object> reaction,
    int depth,
  ) => (firedBy[reaction] ?? 0) + 1 > depth;

  /// Runs a caller-supplied callback, normalizing a throw onto the result
  /// channel.
  ///
  /// [ZfaReaction.retryKey] and [ZfaReaction.toIntent] are invoked outside
  /// [_dispatch], the other normalizer in [run]; without this guard a throw
  /// would complete [run]'s future with an error instead of the [Err] the
  /// module promises.
  static Result<T, AppFailure> _guard<T>(T Function() body) {
    try {
      return Ok<T, AppFailure>(body());
    } on AppFailure catch (failure) {
      return Err<T, AppFailure>(failure);
    } on Object catch (error, stackTrace) {
      return Err<T, AppFailure>(AppFailure.from(error, stackTrace));
    }
  }

  /// Whether [hop] re-enters a state the chain has already occupied.
  ///
  /// The reaction compares by identity — one registration is one node — and the
  /// hop by its cycle key: the consumed intent by value (`==`) unless the
  /// reaction declared a [ZfaReaction.retryKey], in which case that field
  /// decides what "the same attempt" means. The value-equality note on [run]
  /// spells out both consequences.
  static bool _isCycle(List<_Hop> fired, _Hop hop) {
    for (final previous in fired) {
      if (!identical(previous.reaction, hop.reaction)) continue;
      if (previous.key != hop.key) continue;
      return true;
    }
    return false;
  }

  /// The report of a chain that ended with [failure] while resolving [intent].
  static Result<ZfaReactionRun, AppFailure> _failure(
    List<ZfaReactionHop> hops,
    Object? intent,
    AppFailure failure,
  ) => _report(
    ZfaReactionRun(fired: hops, failedIntent: intent, failure: failure),
  );

  /// The report of a guard halt: the chain's progress plus the typed policy
  /// failure the guard raises.
  static Result<ZfaReactionRun, AppFailure> _halt(
    List<ZfaReactionHop> hops,
    String message,
    String code,
  ) => _report(
    ZfaReactionRun(
      fired: hops,
      failure: AppFailure.policyDenied(message: message, code: code),
    ),
  );

  /// Wraps a terminal report in the success channel: the report itself carries
  /// the failure, so a caller always sees how far the chain got. This is why
  /// [ZfaReactionRun.hasFailure] exists: `Ok` here means "the chain reported",
  /// not "the chain succeeded".
  static Result<ZfaReactionRun, AppFailure> _report(ZfaReactionRun run) =>
      Result<ZfaReactionRun, AppFailure>.ok(run);

  /// The child context for a hop.
  ///
  /// [ZfaContext.child] registers the hop's [CancellationToken] on the parent
  /// (so cancellation reaches it) and that registration lives as long as the
  /// parent: over a long-lived root context, each hop retains one child token.
  /// Keep the root per operation, not per process, on a hot path.
  static ZfaContext _childContext(ZfaContext parent, String reactionId) =>
      parent.child(metadata: <String, Object>{'reactionId': reactionId});
}
