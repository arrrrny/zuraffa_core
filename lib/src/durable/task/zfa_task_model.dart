part of 'zfa_task_runner.dart';

final class ZfaTaskPhase<I, O> {
  final String name;
  final I Function(Map<String, Object?> wire) decodeInput;
  final Map<String, Object?> Function(I input) encodeInput;
  final O Function(Map<String, Object?> wire) decodeOutput;
  final Map<String, Object?> Function(O output) encodeOutput;
  final Future<Result<O, AppFailure>> Function(I input, ZfaPhaseRuntime runtime)
  execute;
  final Future<Result<void, AppFailure>> Function(
    O committedOutput,
    ZfaPhaseRuntime runtime,
  )?
  compensate;
  final Future<Result<void, AppFailure>> Function(
    I pendingInput,
    ZfaPhaseRuntime runtime,
  )?
  compensatePending;

  const ZfaTaskPhase({
    required this.name,
    required this.decodeInput,
    required this.encodeInput,
    required this.decodeOutput,
    required this.encodeOutput,
    required this.execute,
    this.compensate,
    this.compensatePending,
  });

  /// A phase whose input and output are the same archetype [T], with its wire
  /// plumbing derived from ONE codec pair instead of hand-written.
  ///
  /// [decodeInput] and [encodeOutput] describe [T]'s single wire shape: a
  /// zorphy archetype's `fromWire` inverts its `toWire`, so the same decoder
  /// serves the committed output a compensation reads and the same encoder
  /// serves the pending input one records. A [T] whose input and output wire
  /// shapes differ cannot use this factory.
  static ZfaTaskPhase<T, T> typed<T>({
    required String name,
    required T Function(Map<String, Object?> wire) decodeInput,
    required Map<String, Object?> Function(T output) encodeOutput,
    required Future<Result<T, AppFailure>> Function(
      T input,
      ZfaPhaseRuntime runtime,
    )
    execute,
    Future<Result<void, AppFailure>> Function(
      T committedOutput,
      ZfaPhaseRuntime runtime,
    )?
    compensate,
    Future<Result<void, AppFailure>> Function(
      T pendingInput,
      ZfaPhaseRuntime runtime,
    )?
    compensatePending,
  }) => ZfaTaskPhase<T, T>(
    name: name,
    decodeInput: decodeInput,
    encodeInput: (input) => encodeOutput(input),
    decodeOutput: (wire) => decodeInput(wire),
    encodeOutput: encodeOutput,
    execute: execute,
    compensate: compensate,
    compensatePending: compensatePending,
  );

  /// This phase with its callbacks erased to the wire-level `Object?` shape
  /// [ZfaTask.phases] stores, WITHOUT a runtime downcast.
  ///
  /// A `ZfaTaskPhase<int, int>` assigned to a `List<ZfaTaskPhase<Object?, Object?>>`
  /// is accepted at compile time (covariant generics) but its field reads then
  /// carry the erased static type, so invoking `phase.execute` on the stored
  /// element throws a `TypeError` on the first call. Each erased callback here
  /// CLOSES OVER the typed one instead, so the only casts are the explicit
  /// `as I` / `as O` on values the phase itself produced or validated.
  ZfaTaskPhase<Object?, Object?> get erased {
    final typedDecodeInput = decodeInput;
    final typedEncodeInput = encodeInput;
    final typedDecodeOutput = decodeOutput;
    final typedEncodeOutput = encodeOutput;
    final typedExecute = execute;
    final typedCompensate = compensate;
    final typedCompensatePending = compensatePending;
    return ZfaTaskPhase<Object?, Object?>(
      name: name,
      decodeInput: (Map<String, Object?> wire) => typedDecodeInput(wire),
      encodeInput: (Object? input) => typedEncodeInput(input as I),
      decodeOutput: (Map<String, Object?> wire) => typedDecodeOutput(wire),
      encodeOutput: (Object? output) => typedEncodeOutput(output as O),
      execute: (Object? input, ZfaPhaseRuntime runtime) =>
          typedExecute(input as I, runtime),
      compensate: typedCompensate == null
          ? null
          : (Object? output, ZfaPhaseRuntime runtime) =>
                typedCompensate(output as O, runtime),
      compensatePending: typedCompensatePending == null
          ? null
          : (Object? input, ZfaPhaseRuntime runtime) =>
                typedCompensatePending(input as I, runtime),
    );
  }
}

final class ZfaTask<I, O> {
  final String name;
  final int version;
  final I input;
  final Map<String, Object?> Function(I input) extractIdentity;
  final Map<String, Object?> Function(I input) encodeInitialInput;
  final O Function(Map<String, Object?> wire) decodeFinalOutput;
  final List<ZfaTaskPhase<Object?, Object?>> phases;

  /// The task that spawned this one through [ZfaPhaseRuntime.childTask], or
  /// `null` for a root task.
  final String? parentId;

  /// This task's stable key within [parentId], or `null` for a root task.
  final String? childKey;

  /// The retry schedule this task declares, or `null` to run under the
  /// runner's registered default ([ZfaTaskRunner.retryPolicy]).
  ///
  /// Codegen emits it from the `@ZfaDurableTask` decorator, so a task's
  /// declaration is the one place its retry shape is decided.
  final ZfaTaskRetryPolicy? retryPolicy;

  /// [phases] may hold typed phases (`ZfaTaskPhase<Map<String, Object?>, …>`):
  /// each one is erased once here, so the runner only ever invokes callbacks
  /// whose argument types match the values they receive.
  ///
  /// The lineage rules are checked at RUNTIME, not with asserts: a release
  /// build persists task ids too, so a half lineage or an ambiguous child key
  /// must be refused there as well.
  ZfaTask({
    required this.name,
    required this.version,
    required this.input,
    required this.extractIdentity,
    required this.encodeInitialInput,
    required this.decodeFinalOutput,
    required List<ZfaTaskPhase<Object?, Object?>> phases,
    this.parentId,
    this.childKey,
    this.retryPolicy,
  }) : phases = List<ZfaTaskPhase<Object?, Object?>>.unmodifiable(
         phases.map((phase) => phase.erased),
       ) {
    if ((parentId == null) != (childKey == null)) {
      throw ArgumentError(
        'parentId and childKey are declared together: a task is either a '
        'root or one child of a named parent',
      );
    }
    final key = childKey;
    if (key == null) return;
    if (key.isEmpty) {
      throw ArgumentError('a child task needs a non-empty childKey');
    }
    // The key is one segment of the persisted id: '/' would make 'P/a' + 'b'
    // and 'P' + 'a/b' the same durable record, and a resume would replay the
    // wrong task's committed checkpoint.
    if (key.contains('/')) {
      throw ArgumentError.value(
        key,
        'childKey',
        'must not contain "/": the child id is "<parentId>/<childKey>" and a '
            'slash makes it ambiguous with a nested child',
      );
    }
  }

  /// The persisted task key.
  ///
  /// A root task is keyed by name, version, and the canonical encoding of the
  /// identity map [extractIdentity] derives from [input]. A child task is keyed
  /// by its lineage alone: `'$parentId/$childKey'` is deterministic, so every
  /// retry of a fan-out phase addresses the same child record and resumes it
  /// instead of running its work again.
  ///
  /// The encoding is shared with the WAL intent digest
  /// ([zfaCanonicalJson], zuraffa_core#152): the two used to carry private
  /// copies, and a fix that landed in one forked replay identity.
  String get taskId {
    final parent = parentId;
    if (parent != null) return '$parent/$childKey';
    return '$name@v$version#${zfaCanonicalJson(extractIdentity(input))}';
  }
}

/// The outcome of ONE resume attempt — what [ZfaTaskRunner.resumeOne] reports
/// about the task it just re-drove.
///
/// It is not the wire row a bootstrap publishes: that is the Zorphy
/// [ZfaTaskResumeOutcome] archetype, whose `failureWire` replaces the live
/// [Result] here. This one carries the attempt's own [result] because the
/// caller is the process that ran it.
///
/// [status] is the task's status **after** the attempt, read back from storage,
/// so a report never has to guess whether the attempt landed. [result] is the
/// attempt's own result: `ok` only for a task that completed, `err` for an
/// aborted/compensated/failed one.
final class ZfaTaskResumeOutcome {
  final String taskId;
  final String taskName;
  final ZfaTaskStatus status;
  final Result<Object?, AppFailure> result;

  const ZfaTaskResumeOutcome({
    required this.taskId,
    required this.taskName,
    required this.status,
    required this.result,
  });
}
