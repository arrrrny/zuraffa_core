import 'package:meta/meta.dart';

/// Layer 1's architectural decorator declaring one phase of a durable task
/// (issue #216).
///
/// The `zuraffa_codegen` durable-task emitter reads it through the analyzer and
/// emits the matching `ZfaTaskPhase`: [name] is the checkpoint phase name,
/// [memoized] wraps the phase body in `ZfaPhaseRuntime.memoize`, [compensate]
/// names the method wired to the phase's compensation, [children] names the
/// declarations a fan-out phase runs as child tasks, [concurrency] bounds how
/// many of those children run in flight, and [partialFailures] hands the phase
/// the committed outputs together with the failed map instead of failing fast.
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

  /// The maximum number of child tasks the fan-out phase runs in flight,
  /// threaded into `ZfaPool(concurrency)`; `1` runs the children one at a
  /// time.
  final int concurrency;

  /// Whether the phase tolerates partial failures: when true it receives both
  /// the committed child outputs and the failed map, instead of failing fast
  /// on the first child failure.
  final bool partialFailures;

  /// Custom wire codecs for this phase, or `null` for the default generated
  /// `<Type>.fromWire(...).getOrThrow()` / `value.toWire()` shape.
  ///
  /// Each takes a top-level function name (`'decodeIntent'`) or a declaration
  /// method (`#decodeProjectInput`); the `zuraffa_codegen` durable-task emitter
  /// reads them and calls the codec with the phase's task input and wire/value,
  /// replacing the hardcoded wire conversion. `decodeInput` / `decodeOutput`
  /// take the task input and the wire; `encodeInput` / `encodeOutput` take the
  /// task input and the value.
  final Object? decodeInput;

  /// The codec encoding this phase's input (task input and value), or `null`
  /// for the default.
  final Object? encodeInput;

  /// The codec decoding this phase's output (task input and wire), or `null`
  /// for the default.
  final Object? decodeOutput;

  /// The codec encoding this phase's output (task input and value), or `null`
  /// for the default.
  final Object? encodeOutput;

  /// A phase declaration named [name].
  const ZfaPhase({
    required this.name,
    this.memoized = false,
    this.compensate,
    this.children = const <Symbol>[],
    this.concurrency = 1,
    this.partialFailures = false,
    this.decodeInput,
    this.encodeInput,
    this.decodeOutput,
    this.encodeOutput,
  });
}
