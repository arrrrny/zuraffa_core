import 'dart:collection';

import 'package:meta/meta.dart';

import 'package:zuraffa_core/runtime.dart';

/// Executes one intent under a [ZfaContext] (ZFC-005).
///
/// The bus is decoupled from concrete use cases: the caller supplies a runner
/// that dispatches any intent to the use case that handles it. One runner call
/// is one reaction hop.
typedef ZfaReactionRunner =
    Future<Result<Object?, AppFailure>> Function(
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
  const ZfaReaction({required this.reactionId, required this.toIntent});

  /// The causal name of this hop; it is stamped on the child context and
  /// reported when a cycle is halted.
  final String reactionId;

  /// Maps a matched `(input, output)` pair to the next intent.
  final Object? Function(I input, O output) toIntent;

  /// Whether this reaction handles the given runtime `(intent, output)` pair.
  bool matches(Object? intent, Object? output) => intent is I && output is O;

  /// Computes the next intent for a matched pair.
  Object? resolve(Object? intent, Object? output) =>
      toIntent(intent! as I, output! as O);
}

/// A reaction that fired, together with the intent it consumed.
typedef _Hop = ({ZfaReaction<Object, Object> reaction, Object? intent});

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
/// - **Cycle detection** — a reaction that fires again for an intent it has
///   already consumed has returned the chain to a state it occupied, so it
///   would repeat forever: the bus halts with `code: 'reaction.cycle'`.
/// - **Depth guard** — the chain may not exceed [maxCascadeDepth] reaction
///   hops; when a further hop would exceed it, the bus halts with
///   `code: 'reaction.cycleDepth'`. The guard counts *fired hops*, so the
///   handler always gets its first run: `maxCascadeDepth: 1` lets one reaction
///   fire, and the hop that would be the second is refused instead of
///   dispatched.
///
/// A reaction that fires again for a *different* intent is not a cycle: a
/// recursion that terminates (paging, tree walks) is legitimate, and the depth
/// guard bounds it.
///
/// ## Value equality
///
/// Both guards identify intents by **value** (`==`), not by identity — the
/// intent type decides what "the same intent" means. Two consequences:
///
/// - A retry-style reaction that maps an intent back to a *value-equal* one
///   (poll-until-ready, backoff, re-fetch) is halted as a cycle on its second
///   firing even though each attempt is legitimate. A reaction that needs
///   retries must make each attempt's intent distinct — carry the attempt
///   count in the intent — so the chain is a recursion, not a cycle.
/// - A reaction emitting a new-but-equal intent is caught as a cycle; one
///   emitting a new instance of a type *without* `==` compares as
///   always-different and is bounded by the depth guard alone.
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
  /// sequence are deterministic.
  ZfaReaction<I, O> onSuccess<I extends Object, O extends Object>(
    Object? Function(I input, O output) toIntent, {
    String? reactionId,
  }) {
    final reaction = ZfaReaction<I, O>(
      reactionId: reactionId ?? 'reaction-${_reactions.length}',
      toIntent: toIntent,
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
      // Count fired hops, not dispatches: the guard refuses the hop that would
      // exceed it, so the handler's first run is never refused.
      if (fired.length >= maxCascadeDepth) {
        return _halt(
          'Reaction chain exceeded maxCascadeDepth $maxCascadeDepth',
          'reaction.cycleDepth',
        );
      }
      final hop = (reaction: reaction, intent: current);
      if (_isCycle(fired, hop)) {
        return _halt(
          'Reaction cycle halted at ${reaction.reactionId}',
          'reaction.cycle',
        );
      }
      fired.add(hop);
      current = reaction.resolve(current, output);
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

  /// Whether [hop] re-enters a state the chain has already occupied.
  ///
  /// The reaction compares by identity — one registration is one node — and the
  /// consumed intent by value (`==`), so the verdict depends on the intent
  /// type's equality; the value-equality note on [run] spells out both
  /// consequences.
  static bool _isCycle(List<_Hop> fired, _Hop hop) {
    for (final previous in fired) {
      if (!identical(previous.reaction, hop.reaction)) continue;
      if (previous.intent != hop.intent) continue;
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
