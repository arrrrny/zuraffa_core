import 'package:meta/meta.dart';

import '../zfa_task_retry_policy.dart';

/// Layer 1's architectural decorator declaring a durable task (issue #216).
///
/// A consumer library annotates one declaration with this decorator and the
/// `zuraffa_codegen` durable-task emitter reads it through the analyzer to emit
/// the `ZfaTask` construction: [name] and [version] seed the task record,
/// [identity] names the domain fields `extractIdentity` derives from the input.
///
/// Declaring identity as fields is the point: a generated `extractIdentity`
/// can only read the fields it was given, so the `ZFA009` rule (identity must
/// not read the wall clock, randomness or the context) holds **by
/// construction** instead of by audit.
///
/// Like [ZfaRoute] this is hand-written rather than a `@ZorphyValue`: a Dart
/// annotation must be a const-constructible invocation, and a zorphy-generated
/// concrete class ships a non-const constructor because it normalizes its
/// collection fields.
@immutable
final class ZfaDurableTask {
  /// The task's stable name; it is persisted as `ZfaTaskRecord.taskName`.
  final String name;

  /// The task's schema version; a persisted record at another version is not
  /// resumed under this declaration (`task_version_mismatch`).
  final int version;

  /// The input fields `extractIdentity` reads, as symbol literals
  /// (`#sellerId`). An empty list declares no identity fields.
  final List<Symbol> identity;

  /// The retry schedule the emitted task declares, or `null` to run under the
  /// runner registration's default.
  final ZfaTaskRetryPolicy? retryPolicy;

  /// The public generic function the `zuraffa_codegen` DDA emitter wraps each
  /// phase `execute` closure in (`zuraffa_codegen#1763`), or `null` for no
  /// wrapper.
  final String? phaseWrapper;

  /// Custom wire codecs for this task, or `null` for the default generated
  /// `<Type>.fromWire(...).getOrThrow()` / `value.toWire()` shape.
  ///
  /// Each takes a top-level function name (`'decodeIntent'`) or a declaration
  /// method (`#decodeInitialInput`); the `zuraffa_codegen` durable-task emitter
  /// reads them and calls the codec with the task input and wire, replacing the
  /// hardcoded wire conversion. `decodeInitialInput` / `encodeInitialInput`
  /// take the initial wire / value; `decodeFinalOutput` takes the task input
  /// and the final wire.
  final Object? decodeInitialInput;

  /// The codec encoding the task's initial input, or `null` for the default.
  final Object? encodeInitialInput;

  /// The codec decoding the task's final output, given the task input and the
  /// final wire; `null` for the default.
  final Object? decodeFinalOutput;

  /// A durable-task declaration named [name] at [version].
  const ZfaDurableTask({
    required this.name,
    required this.version,
    this.identity = const <Symbol>[],
    this.retryPolicy,
    this.phaseWrapper,
    this.decodeInitialInput,
    this.encodeInitialInput,
    this.decodeFinalOutput,
  });
}
