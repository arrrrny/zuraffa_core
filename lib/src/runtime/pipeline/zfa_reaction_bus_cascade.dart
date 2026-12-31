part of 'zfa_reaction_bus.dart';

/// A reaction that fired, together with the identity it re-enters on.
typedef _Hop = ({ZfaReaction<Object, Object> reaction, Object? key});

/// Chain execution for [ZfaReactionBus].
///
/// A part of the bus's own library: the cascade reads the private guard
/// and report state while the public class keeps only its documented
/// surface.
extension _ZfaReactionBusCascade on ZfaReactionBus {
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
    // The seen hops, indexed per reaction: O(1) lookup per hop instead of a
    // linear rescan (issue #716). Identity-keyed on the reaction — one
    // registration is one node — and value-keyed on the hop's cycle key, so
    // `identical(reaction)` + `==` key semantics are preserved exactly.
    final seen = Map<ZfaReaction<Object, Object>, Set<Object?>>.identity();
    var firedCount = 0;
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
        // The backoff is guarded and clamped: a throwing `delayFor` ends the hop
        // with that failure instead of escaping as an uncaught error, and the
        // wait never oversteps the context deadline (zuraffa_core#692).
        final guarded = _guard<Duration>(() => policy.delayFor(attempts));
        if (guarded is Err<Duration, AppFailure>) {
          result = Err<Object?, AppFailure>(guarded.errorOrNull!);
          break;
        }
        final deadline = currentContext.deadline;
        final remaining = deadline?.difference(currentContext.clock.now);
        if (remaining != null && remaining <= Duration.zero) {
          // The deadline already passed: end the hop with the typed abort
          // failure rather than scheduling a wait the context cannot honour.
          result = Err<Object?, AppFailure>(currentContext.abortFailure!);
          break;
        }
        final backoff = (guarded as Ok<Duration, AppFailure>).value;
        final delay = remaining == null
            ? backoff
            : (backoff < remaining ? backoff : remaining);
        await _sleepUnlessCancelled(currentContext, delay);
        // A cancellation or a passed deadline that lands during the backoff
        // must end the hop now: wrapping the loop would record a second attempt
        // and dispatch a spurious retry for work the caller already cancelled
        // (zuraffa_core#638).
        final abort = currentContext.abortFailure;
        if (abort != null) {
          result = Err<Object?, AppFailure>(abort);
          break;
        }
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
        if (deadLetter != null && failure is! CancelledFailure) {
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
      if (firedCount + 1 > maxCascadeDepth) {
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
      if (_isCycle(seen, hop)) {
        return _halt(
          hops,
          'Reaction cycle halted at ${reaction.reactionId}',
          'reaction.cycle',
        );
      }
      seen.update(
        hop.reaction,
        (keys) => keys..add(hop.key),
        ifAbsent: () => <Object?>{hop.key},
      );
      firedByReaction.update(reaction, (count) => count + 1, ifAbsent: () => 1);
      firedCount++;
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
  bool _depthExhausted(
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
  Result<T, AppFailure> _guard<T>(T Function() body) {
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
  ///
  /// [seen] is the per-cascade index from [run]: identity-keyed on the reaction
  /// to the set of its keys. The check is one map lookup plus a set membership,
  /// O(1) amortized per hop, instead of the linear rescan over every prior hop
  /// that made the cascade O(H^2).
  bool _isCycle(
    Map<ZfaReaction<Object, Object>, Set<Object?>> seen,
    _Hop hop,
  ) => seen[hop.reaction]?.contains(hop.key) ?? false;

  /// The report of a chain that ended with [failure] while resolving [intent].
  Result<ZfaReactionRun, AppFailure> _failure(
    List<ZfaReactionHop> hops,
    Object? intent,
    AppFailure failure,
  ) => _report(
    ZfaReactionRun(fired: hops, failedIntent: intent, failure: failure),
  );

  /// The report of a guard halt: the chain's progress plus the typed policy
  /// failure the guard raises.
  Result<ZfaReactionRun, AppFailure> _halt(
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
  Result<ZfaReactionRun, AppFailure> _report(ZfaReactionRun run) =>
      Result<ZfaReactionRun, AppFailure>.ok(run);

  /// The child context for a hop.
  ///
  /// [ZfaContext.child] registers the hop's [CancellationToken] on the parent
  /// (so cancellation reaches it) and that registration lives as long as the
  /// parent: over a long-lived root context, each hop retains one child token.
  /// Keep the root per operation, not per process, on a hot path.
  ZfaContext _childContext(ZfaContext parent, String reactionId) =>
      parent.child(metadata: <String, Object>{'reactionId': reactionId});

  /// Waits [delay] on the context's clock, ending early when the context is
  /// cancelled or its deadline passes.
  ///
  /// The wait is a cancellable [ZfaClock.createTimer] — unlike
  /// [ZfaClock.sleep], which cannot be withdrawn, the returned timer is
  /// cancelled in `finally` so a backoff cut short leaves nothing pending. The
  /// same cancel listener completes the wait early, so a cancelled context does
  /// not sit out a long backoff before the next hop observes it
  /// (zuraffa_core#638).
  static Future<void> _sleepUnlessCancelled(
    ZfaContext context,
    Duration delay,
  ) async {
    if (delay <= Duration.zero) return;
    final abort = Completer<void>();
    final detach = context.cancellation.addCancelListener(abort.complete);
    Timer? timer;
    try {
      timer = context.clock.createTimer(delay, abort.complete);
      await abort.future;
    } finally {
      timer?.cancel();
      detach();
    }
  }
}
