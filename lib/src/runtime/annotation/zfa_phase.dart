import 'package:meta/meta.dart';

/// Layer 1's architectural decorator declaring one phase of a durable task
/// (issue #216).
///
/// The `zuraffa_codegen` durable-task emitter reads it through the analyzer and
/// emits the matching `ZfaTaskPhase`: [name] is the checkpoint phase name,
/// [memoized] wraps the phase body in `ZfaPhaseRuntime.memoize`, [compensate]
/// names the method wired to the phase's compensation, and [children] names
/// the declarations a fan-out phase runs as child tasks.
///
/// Like [ZfaRoute] this is hand-written rather than a `@ZorphyValue`: a Dart
/// annotation must be a const-constructible invocation, and a zorphy-generated
/// concrete class ships a non-const constructor because it normalizes its
/// collection fields.
@immutable
final class ZfaPhase {
  /// The phase's stable name, persisted as `ZfaTaskCheckpoint.phaseName` and
  /// part of every idempotency key the phase derives.
  final String name;

  /// Whether the phase's result is memoized through the task's [ZfaMemo], so a
  /// resumed task reads the committed value instead of recomputing it.
  final bool memoized;

  /// The compensation method for this phase, as a symbol literal
  /// (`#undoPublish`); null means the phase declares none.
  final Symbol? compensate;

  /// The child-task declarations a fan-out phase runs through
  /// `ZfaPhaseRuntime.childTask`, as symbol literals (`#childTasks`); an empty
  /// list means the phase fans out to nothing.
  final List<Symbol> children;

  /// A phase declaration named [name].
  const ZfaPhase({
    required this.name,
    this.memoized = false,
    this.compensate,
    this.children = const <Symbol>[],
  });
}
