import 'dart:async';
import 'dart:collection';

import 'package:meta/meta.dart';

import 'package:zuraffa_core/runtime.dart';

/// Executes one intent under a [ZfaContext] (ZFC-005).
///
/// The bus is decoupled from concrete use cases: the caller supplies a runner
/// that dispatches any intent to the use case that handles it. One runner call
/// is one reaction hop.
typedef ZfaReactionRunner = Future<Result<Object?, AppFailure>> Function(
  Object? intent,
  ZfaContext context,
);

/// The zero wait of a policy that schedules no backoff.
Duration _noBackoff(int attempt) => Duration.zero;

/// How often a failing reaction hop is retried, and how long it waits between
/// attempts (zuraffa_core#241).
///
/// It is applied only to a retryable [AppFailure] ([AppFailure.isRetryable]),
/// and the wait is spent on [ZfaContext.clock] so a [ZfaVirtualClock] drives
/// the schedule with no real sleep. It carries no clock: [delayFor] answers the
/// wait, and the bus advances the context's clock by it.
@immutable
final class ZfaReactionRetryPolicy {
  const ZfaReactionRetryPolicy({
    required this.maxAttempts,
    this.backoff = _noBackoff,
  });

  /// The most dispatches a hop may make, counting the first.
  ///
  /// Must be at least `1`; [ZfaReactionBus.onSuccess] rejects a policy below
  /// that, the way it rejects a `maxDepth` below one.
  final int maxAttempts;

  /// The wait before the next attempt, as a pure function of the 1-based
  /// attempt that just failed.
  final Duration Function(int attempt) backoff;

  /// The wait after failed attempt [attempt]; nothing before the first one.
  Duration delayFor(int attempt) =>
      attempt < 1 ? Duration.zero : backoff(attempt);
}

/// A typed reaction: when a hop consumes an [I] and produces an [O], map the
/// pair to the next intent (ZFC-005).
///
/// Reactions are stored type-erased by [ZfaReactionBus] and matched against a
/// hop's runtime `(intent, output)` types through [matches], so a reaction only
/// ever fires for the pair it was registered for.
@immutable
class ZfaReaction<I extends Object, O extends Object> {
  /// Creates a reaction named [reactionId] that maps `(input, output)` to the
  /// next intent.
  ///
  /// [maxDepth] bounds how many times THIS reaction may fire in one run
  /// (`null` inherits [ZfaReactionBus.maxCascadeDepth]), [retryKey] names
  /// the field that makes each attempt of a legitimately recursive reaction
  /// distinct (zuraffa_core#155), and [retryPolicy] schedules the retries of a
  /// retryable failure of the hop this reaction resolved (zuraffa_core#241).
  const ZfaReaction({
    required this.reactionId,
    required this.toIntent,
    this.maxDepth,
    this.retryKey,
    this.retryPolicy,
  });

  /// The causal name of this hop; it is stamped on the child context and
  /// reported when a cycle is halted.
  final String reactionId;

  /// Maps a matched `(input, output)` pair to the next intent.
  final Object? Function(I input, O output) toIntent;

  /// The most hops this reaction may fire in one [ZfaReactionBus.run], or
  /// `null` to use the bus's [ZfaReactionBus.maxCascadeDepth].
  final int? maxDepth;

  /// Names what makes each attempt distinct, or `null` when a value-equal
  /// intent means the chain re-entered a state it already occupied.
  ///
  /// A refresh-style reaction maps `(run, outcome)` to the next refresh intent,
  /// which is *value-equal* to the one it just consumed whenever the intent is
  /// a plain request — the bus would halt it as a cycle on the second firing.
  /// With a `retryKey` the bus tracks the `(reaction, retryKey)` pair instead
  /// of the intent, so each attempt is distinct as long as the key is.
  final Object? Function(I input, O output)? retryKey;

  /// The retry schedule for a hop this reaction resolved, or `null` for one
  /// attempt and no retry.
  final ZfaReactionRetryPolicy? retryPolicy;

  /// Whether this reaction handles the given runtime `(intent, output)` pair.
  bool matches(Object? intent, Object? output) => intent is I && output is O;

  /// Computes the next intent for a matched pair.
  Object? resolve(Object? intent, Object? output) =>
      toIntent(intent! as I, output! as O);

  /// The identity this hop re-enters on: the declared [retryKey] when there is
  /// one, otherwise the consumed intent itself (compared by value, as before).
  Object? cycleKey(Object? intent, Object? output) =>
      retryKey == null ? intent : retryKey!(intent! as I, output! as O);
}

/// One dispatched hop of a reaction chain (zuraffa_core#241).
///
/// [reactionId] names the reaction that resolved [intent] (`null` for the root
/// dispatch), [attempts] counts every dispatch the hop made, and exactly one of
/// [output] / [failure] is set.
@immutable
final class ZfaReactionHop {
  const ZfaReactionHop({
    required this.intent,
    required this.attempts,
    this.reactionId,
    this.output,
    this.failure,
  });

  /// The reaction that resolved [intent], or `null` for the root dispatch.
  final String? reactionId;

  /// The intent this hop dispatched.
  final Object? intent;

  /// The hop's answer when it succeeded.
  final Object? output;

  /// The hop's failure when it did not.
  final AppFailure? failure;

  /// Every dispatch this hop made, retries included.
  final int attempts;
}

/// The report of one [ZfaReactionBus.run] (zuraffa_core#241).
///
/// [fired] is every hop the chain dispatched, in order and including the failed
/// one; [failedHop] / [failedIntent] / [failure] describe the ending when it was
/// a failure, and [output] carries the terminal output when it was not. Both
/// guard halts (`reaction.cycle`, `reaction.cycleDepth`) are reported this way:
/// a caller reads the code from [failure] and the progress from [fired].
@immutable
final class ZfaReactionRun {
  ZfaReactionRun({
    required List<ZfaReactionHop> fired,
    this.failedHop,
    this.failedIntent,
    this.failure,
    this.output,
  }) : fired = List<ZfaReactionHop>.unmodifiable(fired);

  /// Every hop the chain dispatched, in order, including the failed one.
  final List<ZfaReactionHop> fired;

  /// The hop that ended the chain in failure, or `null`.
  final ZfaReactionHop? failedHop;

  /// The intent [failedHop] dispatched.
  final Object? failedIntent;

  /// Why the chain ended in failure, or `null` on success.
  final AppFailure? failure;

  /// The chain's terminal output on success.
  final Object? output;

  /// Whether the chain ended in failure.
  ///
  /// [ZfaReactionBus.run] answers `Ok` whenever it produced a report, even for
  /// a failed chain: the report carries the failure. A caller written as
  /// `if (result.isErr)` must therefore also check this getter.
  bool get hasFailure => failure != null;
}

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
  ZfaReactionBus({this.maxCascadeDepth = 8, this.maxBufferedRuns = 1024}) {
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

  final List<ZfaReaction<Object, Object>> _reactions =
      <ZfaReaction<Object, Object>>[];

  bool _paused = false;
  bool _draining = false;
  bool _closed = false;
  Completer<void>? _drainDone;
  final DoubleLinkedQueue<_BufferedReaction> _buffer =
      DoubleLinkedQueue<_BufferedReaction>();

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
      // queue) stops the drain between dispatches, never mid-run.
      while (_buffer.isNotEmpty && !_paused) {
        await _buffer.removeFirst().flush();
      }
    } finally {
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
    final outcome = await zfaAwaitDrain(_drainDone?.future, timeout);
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
    final pending = List<_BufferedReaction>.of(_buffer);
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
      return _runNow(
        intent,
        context,
        handler: handler,
        deadLetter: deadLetter,
        intentCodec: intentCodec,
      );
    }
    final buffered = _BufferedReaction(
      () => _runNow(
        intent,
        context,
        handler: handler,
        deadLetter: deadLetter,
        intentCodec: intentCodec,
      ),
    );
    if (_buffer.length >= maxBufferedRuns) {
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
  /// `reaction-<registration index>`, so the ids of a fixed registration
  /// sequence are deterministic. [maxDepth] bounds this reaction's own hops
  /// (`null` inherits [maxCascadeDepth]) and [retryKey] declares which field
  /// makes each attempt of a recursive reaction distinct — a refresh-style
  /// reaction passes `retryKey: (run, out) => out.attempt` and is then no
  /// longer halted as a cycle (zuraffa_core#155).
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
      reactionId: reactionId ?? 'reaction-${_reactions.length}',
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
  /// on [ZfaContext.clock] between attempts (zuraffa_core#241). When [deadLetter]
  /// is given, a hop that fails for good is written to it once, encoded through
  /// [intentCodec]; the entry can be replayed after a restart.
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
        await currentContext.clock.sleep(policy.delayFor(attempts));
      }
      if (result case Err<Object?, AppFailure>(:final failure)) {
        final hop = ZfaReactionHop(
          reactionId: activeReaction?.reactionId,
          intent: current,
          failure: failure,
          attempts: attempts,
        );
        hops.add(hop);
        if (deadLetter != null) {
          await deadLetter.write(
            ZfaReactionDeadLetterEntry(
              intentName: intentCodec!.intentName(current),
              intent: current,
              failure: failure,
              reactionId: activeReaction?.reactionId,
              attempts: attempts,
            ),
          );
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

/// One [ZfaReactionBus.run] held while the bus is paused.
///
/// The caller received [future] at call time, so the run's outcome is delivered
/// through [_completer] when the bus flushes it ([flush]) or discards it
/// ([discard]).
final class _BufferedReaction {
  _BufferedReaction(this._dispatch);

  final Future<Result<ZfaReactionRun, AppFailure>> Function() _dispatch;
  final Completer<Result<ZfaReactionRun, AppFailure>> _completer =
      Completer<Result<ZfaReactionRun, AppFailure>>();

  Future<Result<ZfaReactionRun, AppFailure>> get future => _completer.future;

  /// Dispatches the held run and delivers its result (or error) to the caller.
  Future<void> flush() async {
    try {
      _completer.complete(await _dispatch());
    } on Object catch (error, stackTrace) {
      _completer.completeError(error, stackTrace);
    }
  }

  /// Drops the held run, completing its caller with a typed policy failure.
  ///
  /// [code] and [message] distinguish why it was dropped: the default is an
  /// explicit teardown ([clearBuffer]), while an overflow discard passes its
  /// own code so a flood is not reported as a teardown.
  void discard({
    String code = 'reaction.bufferCleared',
    String message = 'Buffered reaction discarded before dispatch',
  }) {
    _completer.complete(
      Result<ZfaReactionRun, AppFailure>.err(
        AppFailure.policyDenied(message: message, code: code),
      ),
    );
  }
}
