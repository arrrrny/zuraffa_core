import 'dart:collection';

import 'package:meta/meta.dart';

import '../context/zfa_context.dart';
import '../failure/app_failure.dart';
import '../failure/result.dart';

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
/// - **Cycle detection** — a reaction that has already fired for this run is
///   not fired again; the bus halts with `code: 'reaction.cycle'` naming it.
///   The reaction graph is static, so one firing per reaction per run means a
///   reaction may appear at most once in a chain.
/// - **Depth guard** — the chain may not exceed [maxCascadeDepth] hops; the bus
///   halts with `code: 'reaction.cycleDepth'`. This bounds a chain that is
///   acyclic but longer than the caller allows.
///
/// Cancellation, deadline and budget are enforced at every hop through
/// [ZfaContext.throwIfDone]: a hop that would run through a done context is not
/// dispatched, and the matching typed failure is returned.
class ZfaReactionBus {
  /// Creates a bus with the given depth guard (default `8` hops).
  ZfaReactionBus({this.maxCascadeDepth = 8});

  /// The maximum number of reaction hops (reactions fired) per run.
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
    final fired = <({ZfaReaction<Object, Object> reaction, Object? intent})>[];
    var current = intent;
    var currentContext = context;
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
      final hop = (reaction: reaction, intent: current);
      if (fired.any((previous) => _sameHop(previous, hop))) {
        return Result<Object?, AppFailure>.err(
          AppFailure.policyDenied(
            message: 'Reaction cycle halted at ${reaction.reactionId}',
            code: 'reaction.cycle',
          ),
        );
      }
      if (fired.length >= maxCascadeDepth) {
        return Result<Object?, AppFailure>.err(
          AppFailure.policyDenied(
            message: 'Reaction chain exceeded maxCascadeDepth $maxCascadeDepth',
            code: 'reaction.cycleDepth',
          ),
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
  /// failure [ZfaContext.throwIfDone] produces.
  Future<Result<Object?, AppFailure>> _dispatch(
    ZfaReactionRunner handler,
    Object? intent,
    ZfaContext context,
  ) async {
    try {
      context.throwIfDone();
      return await handler(intent, context);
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

  /// Whether two recorded hops are the same state re-entered.
  ///
  /// A cycle is a reaction firing for an intent it has already consumed: the
  /// chain has provably returned to a state it occupied, so it would repeat
  /// forever. A reaction that fires again for a *different* intent is not a
  /// cycle — a recursion that terminates (paging, tree walks) is legitimate —
  /// and is bounded by [maxCascadeDepth] instead.
  static bool _sameHop(
    ({ZfaReaction<Object, Object> reaction, Object? intent}) a,
    ({ZfaReaction<Object, Object> reaction, Object? intent}) b,
  ) => identical(a.reaction, b.reaction) && a.intent == b.intent;

  static ZfaContext _childContext(ZfaContext parent, String reactionId) =>
      parent.child(metadata: <String, Object>{'reactionId': reactionId});
}
