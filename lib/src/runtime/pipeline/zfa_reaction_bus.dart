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
  /// (`null` inherits [ZfaReactionBus.maxCascadeDepth]), and [retryKey] names
  /// the field that makes each attempt of a legitimately recursive reaction
  /// distinct (zuraffa_core#155).
  const ZfaReaction({
    required this.reactionId,
    required this.toIntent,
    this.maxDepth,
    this.retryKey,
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
  ZfaReactionBus({this.maxCascadeDepth = 8}) {
    if (maxCascadeDepth < 1) {
      throw ArgumentError.value(
        maxCascadeDepth,
        'maxCascadeDepth',
        'must allow at least one reaction hop',
      );
    }
  }

  /// The maximum number of reaction hops the bus will fire in one [run].
  final int maxCascadeDepth;

  final List<ZfaReaction<Object, Object>> _reactions =
      <ZfaReaction<Object, Object>>[];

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
  /// which is a wiring mistake rather than a bound.
  ZfaReaction<I, O> onSuccess<I extends Object, O extends Object>(
    Object? Function(I input, O output) toIntent, {
    String? reactionId,
    int? maxDepth,
    Object? Function(I input, O output)? retryKey,
  }) {
    if (maxDepth != null && maxDepth < 1) {
      throw ArgumentError.value(
        maxDepth,
        'maxDepth',
        'must allow at least one reaction hop',
      );
    }
    final reaction = ZfaReaction<I, O>(
      reactionId: reactionId ?? 'reaction-${_reactions.length}',
      toIntent: toIntent,
      maxDepth: maxDepth,
      retryKey: retryKey,
    );
    _reactions.add(reaction);
    return reaction;
  }

  /// Executes [intent] and follows the reaction chain to its terminal result.
  ///
  /// The returned result is the last hop's result, or the typed policy failure
  /// produced by a cycle guard. A context that is already done before a hop is
  /// dispatched ends the chain with its typed failure rather than running it.
  Future<Result<Object?, AppFailure>> run(
    Object? intent,
    ZfaContext context, {
    required ZfaReactionRunner handler,
  }) async {
    final fired = <_Hop>[];
    final firedByReaction = <ZfaReaction<Object, Object>, int>{};
    var current = intent;
    var currentContext = context;
    // The loop is bounded by the depth guard, never by the reaction graph:
    // every iteration either returns or records one fired hop, and no hop is
    // fired past [maxCascadeDepth], so a mis-wired (or adversarial) graph
    // cannot spin it forever.
    while (true) {
      final result = await _dispatch(handler, current, currentContext);
      if (result case Err<Object?, AppFailure>(:final failure)) {
        return Err<Object?, AppFailure>(failure);
      }
      final output = (result as Ok<Object?, AppFailure>).value;
      final reaction = _firstMatch(current, output);
      if (reaction == null) {
        return Ok<Object?, AppFailure>(output);
      }
      // Count fired hops, not dispatches: the guards refuse the hop that would
      // exceed them, so the handler's first run is never refused.
      if (fired.length >= maxCascadeDepth) {
        return _halt(
          'Reaction chain exceeded maxCascadeDepth $maxCascadeDepth',
          'reaction.cycleDepth',
        );
      }
      // A reaction may declare a tighter bound than the chain it sits in; the
      // halt names the reaction so a mis-wired refresh is locatable.
      final reactionDepth = reaction.maxDepth ?? maxCascadeDepth;
      if (_depthExhausted(firedByReaction, reaction, reactionDepth)) {
        return _halt(
          'Reaction ${reaction.reactionId} exceeded its maxDepth '
              '$reactionDepth',
          'reaction.cycleDepth',
        );
      }
      final key = _guard(() => reaction.cycleKey(current, output));
      if (key case Err<Object?, AppFailure>(:final failure)) {
        return Err<Object?, AppFailure>(failure);
      }
      final hop = (
        reaction: reaction,
        key: (key as Ok<Object?, AppFailure>).value,
      );
      if (_isCycle(fired, hop)) {
        return _halt(
          'Reaction cycle halted at ${reaction.reactionId}',
          'reaction.cycle',
        );
      }
      fired.add(hop);
      firedByReaction.update(reaction, (count) => count + 1, ifAbsent: () => 1);
      final next = _guard(() => reaction.resolve(current, output));
      if (next case Err<Object?, AppFailure>(:final failure)) {
        return Err<Object?, AppFailure>(failure);
      }
      current = (next as Ok<Object?, AppFailure>).value;
      currentContext = _childContext(currentContext, reaction.reactionId);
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

  /// The typed policy failure both guards terminate the chain with.
  static Result<Object?, AppFailure> _halt(String message, String code) =>
      Err<Object?, AppFailure>(
        AppFailure.policyDenied(message: message, code: code),
      );

  /// The child context for a hop.
  ///
  /// [ZfaContext.child] registers the hop's [CancellationToken] on the parent
  /// (so cancellation reaches it) and that registration lives as long as the
  /// parent: over a long-lived root context, each hop retains one child token.
  /// Keep the root per operation, not per process, on a hot path.
  static ZfaContext _childContext(ZfaContext parent, String reactionId) =>
      parent.child(metadata: <String, Object>{'reactionId': reactionId});
}
