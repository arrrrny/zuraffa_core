import 'package:meta/meta.dart';

import 'zfa_reaction_retry_policy.dart';
import '../context/zfa_context.dart';
import '../failure/app_failure.dart';
import '../failure/result.dart';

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
