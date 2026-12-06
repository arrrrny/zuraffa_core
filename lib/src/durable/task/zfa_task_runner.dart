import 'dart:convert';

import 'package:zorphy_annotation/zorphy_annotation.dart';

import 'package:zuraffa_core/runtime.dart';

import 'zfa_memo.dart';
import 'zfa_task_checkpoint.dart';
import 'zfa_task_storage.dart';

abstract interface class ZfaPhaseRuntime {
  ZfaContext get context;
  String get taskId;
  String get phaseName;

  String idempotencyKey([String? suffix]);

  Future<T> memoize<T>({
    required String key,
    required Map<String, Object?> Function(T value) toWire,
    required T Function(Map<String, Object?> wire) fromWire,
    required Future<T> Function() compute,
  });
}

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

  /// [phases] may hold typed phases (`ZfaTaskPhase<Map<String, Object?>, …>`):
  /// each one is erased once here, so the runner only ever invokes callbacks
  /// whose argument types match the values they receive.
  ZfaTask({
    required this.name,
    required this.version,
    required this.input,
    required this.extractIdentity,
    required this.encodeInitialInput,
    required this.decodeFinalOutput,
    required List<ZfaTaskPhase<Object?, Object?>> phases,
  }) : phases = List<ZfaTaskPhase<Object?, Object?>>.unmodifiable(
         phases.map((phase) => phase.erased),
       );

  String get taskId =>
      '$name@v$version#${_canonicalJson(extractIdentity(input))}';

  static String _canonicalJson(Object? value) {
    if (value is Map) {
      final entries =
          value.entries
              .map(
                (entry) => MapEntry<String, String>(
                  jsonEncode(entry.key.toString()),
                  _canonicalJson(entry.value),
                ),
              )
              .toList()
            ..sort((a, b) => a.key.compareTo(b.key));
      return '{${entries.map((entry) => '${entry.key}:${entry.value}').join(',')}}';
    }
    if (value is List) {
      return '[${value.map(_canonicalJson).join(',')}]';
    }
    return jsonEncode(value);
  }
}

final class ZfaTaskRegistry {
  final Map<
    String,
    Future<Result<Object?, AppFailure>> Function(
      ZfaTaskRecord record,
      ZfaTaskRunner runner,
      ZfaContext context,
    )
  >
  _hydrators =
      <
        String,
        Future<Result<Object?, AppFailure>> Function(
          ZfaTaskRecord record,
          ZfaTaskRunner runner,
          ZfaContext context,
        )
      >{};

  void register<I, O>({
    required String taskName,
    required I Function(Map<String, Object?> wire) decodeInitialInput,
    required ZfaTask<I, O> Function(I input) buildTask,
  }) {
    _hydrators[taskName] = (record, runner, context) {
      final input = decodeInitialInput(record.initialWireInput);
      return runner.runOrResume(buildTask(input), context);
    };
  }

  Future<Result<Object?, AppFailure>> resumeRecord(
    ZfaTaskRecord record,
    ZfaTaskRunner runner,
    ZfaContext context,
  ) {
    final hydrator = _hydrators[record.taskName];
    if (hydrator == null) {
      return Future<Result<Object?, AppFailure>>.value(
        Result<Object?, AppFailure>.err(
          NotFoundFailure.fromTrusted(
            code: 'unregistered_durable_task',
            isRetryable: false,
            message:
                'No task hydrator registered for "${record.taskName}" '
                '--> fix: register "${record.taskName}" in ZfaTaskRegistry during ZuraffaBootstrap.',
          ),
        ),
      );
    }
    return hydrator(record, runner, context);
  }
}

final class ZfaTaskRunner {
  final ZfaTaskStorage storage;
  final ZfaTaskRegistry? registry;
  late final ZfaMemo memo = ZfaMemo(storage);

  ZfaTaskRunner({required this.storage, this.registry});

  Future<Map<String, Result<Object?, AppFailure>>> resumeAll(
    ZfaContext context,
  ) async {
    final activeRegistry = registry;
    if (activeRegistry == null) {
      throw StateError(
        'ZfaTaskRunner.resumeAll requires a configured ZfaTaskRegistry '
        '--> fix: pass registry: ZfaTaskRegistry() to ZfaTaskRunner.',
      );
    }
    final incomplete = List<ZfaTaskRecord>.of(
      await storage.listIncompleteTasks(),
    )..sort((a, b) => a.taskId.compareTo(b.taskId));

    final outcomes = <String, Result<Object?, AppFailure>>{};
    for (final record in incomplete) {
      try {
        outcomes[record.taskId] = await activeRegistry.resumeRecord(
          record,
          this,
          context,
        );
      } catch (error) {
        outcomes[record.taskId] = Result<Object?, AppFailure>.err(
          UnexpectedFailure.fromTrusted(
            message: 'Recovery sweep failed for "${record.taskId}": $error',
            traceId: context.traceId,
            code: 'durable_recovery_threw',
            isRetryable: true,
          ),
        );
      }
    }
    return outcomes;
  }

  Future<Result<O, AppFailure>> runOrResume<I, O>(
    ZfaTask<I, O> task,
    ZfaContext context,
  ) async {
    final initialWire = task.encodeInitialInput(task.input);
    final existingTask = await storage.loadTask(task.taskId);

    if (existingTask != null && existingTask.taskVersion != task.version) {
      return Result<O, AppFailure>.err(
        ConflictFailure.fromTrusted(
          code: 'task_version_mismatch',
          isRetryable: false,
          message:
              'Task "${task.taskId}" persisted at v${existingTask.taskVersion} '
              'cannot resume under v${task.version}.',
        ),
      );
    }

    final existingCheckpoints = await storage.loadCheckpoints(task.taskId);
    final byIndex = <int, ZfaTaskCheckpoint>{};
    for (final checkpoint in existingCheckpoints) {
      if (checkpoint.phaseIndex < 0) continue;
      byIndex[checkpoint.phaseIndex] = checkpoint;
    }

    if (existingTask?.status == ZfaTaskStatus.completed) {
      final lastIndex = task.phases.length - 1;
      if (lastIndex < 0) {
        return Result<O, AppFailure>.ok(task.decodeFinalOutput(initialWire));
      }
      final last = byIndex[lastIndex];
      if (last != null &&
          last.status == ZfaCheckpointStatus.committed &&
          last.wireOutput != null) {
        return Result<O, AppFailure>.ok(
          task.decodeFinalOutput(last.wireOutput!),
        );
      }
      // A completed task must have a committed final checkpoint carrying its
      // output (the save-then-complete ordering guarantees it). Its absence is
      // storage corruption: surface it instead of silently re-running every
      // phase.
      return Result<O, AppFailure>.err(
        StorageFailure.fromTrusted(
          code: 'task_completed_missing_checkpoint',
          isRetryable: false,
          message:
              'Task "${task.taskId}" is marked completed but its final '
              'checkpoint (phase $lastIndex) is missing or uncommitted.',
        ),
      );
    }

    if (existingTask == null) {
      await storage.upsertTask(
        ZfaTaskRecord.fromTrusted(
          taskId: task.taskId,
          taskName: task.name,
          taskVersion: task.version,
          status: ZfaTaskStatus.running,
          initialWireInput: initialWire,
        ),
      );
    }

    if (existingTask?.status == ZfaTaskStatus.aborting) {
      final abortOutcome = await _compensateReverse(
        task: task,
        checkpointsByIndex: byIndex,
        startFromIndex: task.phases.length - 1,
        context: context,
        reason: 'resumed_abort_sweep',
        terminalStatus: ZfaTaskStatus.aborted,
      );
      return abortOutcome.fold(
        (_) => Result<O, AppFailure>.err(
          InterruptedFailure.fromTrusted(
            message: 'Task aborted during recovery sweep',
            traceId: context.traceId,
            isRetryable: false,
            code: 'interrupted_unsafe_in_flight',
          ),
        ),
        (failure) => Result<O, AppFailure>.err(failure),
      );
    }

    var currentWire = initialWire;

    for (var index = 0; index < task.phases.length; index++) {
      final phase = task.phases[index];
      final prior = byIndex[index];
      if (prior != null &&
          prior.status == ZfaCheckpointStatus.committed &&
          prior.wireOutput != null) {
        currentWire = prior.wireOutput!;
        continue;
      }

      try {
        context.throwIfCancelled();
      } on ZfaContextAbortedException catch (aborted) {
        final failure = aborted.failure;
        final abortOutcome = await _compensateReverse(
          task: task,
          checkpointsByIndex: byIndex,
          startFromIndex: index - 1,
          context: context,
          reason: failure.message,
          terminalStatus: ZfaTaskStatus.aborted,
        );
        return abortOutcome.fold(
          (_) => Result<O, AppFailure>.err(failure),
          (compensationFailure) =>
              Result<O, AppFailure>.err(compensationFailure),
        );
      }

      final pending = ZfaTaskCheckpoint.fromTrusted(
        taskId: task.taskId,
        taskName: task.name,
        taskVersion: task.version,
        phaseName: phase.name,
        phaseIndex: index,
        status: ZfaCheckpointStatus.pending,
        wireInput: currentWire,
        traceId: context.traceId,
      );
      await storage.saveCheckpoint(pending);
      byIndex[index] = pending;

      final runtime = _BoundPhaseRuntime(
        context: context,
        taskId: task.taskId,
        taskName: task.name,
        taskVersion: task.version,
        phaseName: phase.name,
        memo: memo,
      );

      late Result<Object?, AppFailure> stepResult;
      try {
        final typedInput = phase.decodeInput(currentWire);
        stepResult = await phase.execute(typedInput, runtime);
      } on AppFailure catch (failure) {
        stepResult = Result<Object?, AppFailure>.err(failure);
      } catch (error) {
        stepResult = Result<Object?, AppFailure>.err(
          UnexpectedFailure.fromTrusted(
            message: 'Phase "${phase.name}" threw: $error',
            traceId: context.traceId,
            isRetryable: false,
          ),
        );
      }

      if (stepResult.isErr) {
        final failure = stepResult.errorOrNull!;
        final abortOutcome = await _compensateReverse(
          task: task,
          checkpointsByIndex: byIndex,
          startFromIndex: index,
          context: context,
          reason: failure.message,
          terminalStatus: ZfaTaskStatus.failed,
        );
        return abortOutcome.fold(
          (_) => Result<O, AppFailure>.err(failure),
          (compensationFailure) =>
              Result<O, AppFailure>.err(compensationFailure),
        );
      }

      final nextWire = phase.encodeOutput(stepResult.valueOrNull);
      final committed = ZfaTaskCheckpoint.fromTrusted(
        taskId: pending.taskId,
        taskName: pending.taskName,
        taskVersion: pending.taskVersion,
        phaseName: pending.phaseName,
        phaseIndex: pending.phaseIndex,
        status: ZfaCheckpointStatus.committed,
        wireInput: pending.wireInput,
        wireOutput: Map<String, Object?>.unmodifiable(nextWire),
        traceId: pending.traceId,
      );
      await storage.saveCheckpoint(committed);
      byIndex[index] = committed;
      currentWire = nextWire;
    }

    await storage.updateTaskStatus(task.taskId, ZfaTaskStatus.completed);
    return Result<O, AppFailure>.ok(task.decodeFinalOutput(currentWire));
  }

  Future<Result<void, AppFailure>> _compensateReverse<I, O>({
    required ZfaTask<I, O> task,
    required Map<int, ZfaTaskCheckpoint> checkpointsByIndex,
    required int startFromIndex,
    required ZfaContext context,
    required String reason,
    required ZfaTaskStatus terminalStatus,
  }) async {
    await storage.updateTaskStatus(task.taskId, ZfaTaskStatus.aborting);
    final cleanupContext = context.withoutCancellation();
    final failures = <AppFailure>[];
    var attempted = 0;

    for (var index = startFromIndex; index >= 0; index--) {
      final phase = task.phases[index];
      final checkpoint = checkpointsByIndex[index];
      if (checkpoint == null) continue;

      final runtime = _BoundPhaseRuntime(
        context: cleanupContext,
        taskId: task.taskId,
        taskName: task.name,
        taskVersion: task.version,
        phaseName: '${phase.name}:compensate',
        memo: memo,
      );

      Result<void, AppFailure>? compensation;
      if (checkpoint.status == ZfaCheckpointStatus.committed &&
          checkpoint.wireOutput != null &&
          phase.compensate != null) {
        attempted++;
        try {
          final output = phase.decodeOutput(checkpoint.wireOutput!);
          compensation = await phase.compensate!(output, runtime);
        } on AppFailure catch (failure) {
          compensation = Result<void, AppFailure>.err(failure);
        } catch (error) {
          compensation = Result<void, AppFailure>.err(
            UnexpectedFailure.fromTrusted(
              message: 'Compensation for "${phase.name}" threw: $error',
              traceId: cleanupContext.traceId,
              isRetryable: false,
            ),
          );
        }
      } else if (checkpoint.status == ZfaCheckpointStatus.pending &&
          phase.compensatePending != null) {
        attempted++;
        try {
          final input = phase.decodeInput(checkpoint.wireInput);
          compensation = await phase.compensatePending!(input, runtime);
        } on AppFailure catch (failure) {
          compensation = Result<void, AppFailure>.err(failure);
        } catch (error) {
          compensation = Result<void, AppFailure>.err(
            UnexpectedFailure.fromTrusted(
              message: 'Pending compensation for "${phase.name}" threw: $error',
              traceId: cleanupContext.traceId,
              isRetryable: false,
            ),
          );
        }
      }

      if (compensation != null && compensation.isErr) {
        failures.add(compensation.errorOrNull!);
      }
    }

    await storage.updateTaskStatus(task.taskId, terminalStatus);

    if (failures.isNotEmpty) {
      return Result<void, AppFailure>.err(
        CompositeAbortFailure.fromTrusted(
          message: reason,
          traceId: cleanupContext.traceId,
          isRetryable: false,
          code: 'composite_abort_failure',
          failures: List<AppFailure>.unmodifiable(failures),
          attemptedCompensations: attempted,
        ),
      );
    }
    return const Result<void, AppFailure>.ok(null);
  }
}

final class _BoundPhaseRuntime implements ZfaPhaseRuntime {
  @override
  final ZfaContext context;
  @override
  final String taskId;
  final String taskName;
  final int taskVersion;
  @override
  final String phaseName;
  final ZfaMemo memo;

  const _BoundPhaseRuntime({
    required this.context,
    required this.taskId,
    required this.taskName,
    required this.taskVersion,
    required this.phaseName,
    required this.memo,
  });

  @override
  String idempotencyKey([String? suffix]) =>
      suffix == null ? '$taskId:$phaseName' : '$taskId:$phaseName:$suffix';

  @override
  Future<T> memoize<T>({
    required String key,
    required Map<String, Object?> Function(T value) toWire,
    required T Function(Map<String, Object?> wire) fromWire,
    required Future<T> Function() compute,
  }) => memo.getOrCompute<T>(
    taskId: taskId,
    taskName: taskName,
    taskVersion: taskVersion,
    memoKey: '$phaseName:$key',
    toWire: toWire,
    fromWire: fromWire,
    compute: compute,
  );
}

/// Standalone declarative durable workflow base class.
abstract base class ZfaDurableUseCase<I extends ZorphyIntentBase, O> {
  final ZfaTaskRunner runner;

  const ZfaDurableUseCase(this.runner);

  ZfaTask<I, O> buildTask(I input);

  Future<Result<O, AppFailure>> call(I input, ZfaContext context) =>
      runner.runOrResume(buildTask(input), context);

  ZfaUseCase<I, O> toUseCase() => _DurableUseCaseAdapter<I, O>(this);
}

final class _DurableUseCaseAdapter<I extends ZorphyIntentBase, O>
    extends ZfaUseCase<I, O> {
  final ZfaDurableUseCase<I, O> durable;

  _DurableUseCaseAdapter(this.durable);

  @override
  Future<O> execute(I intent, ZfaContext context) async {
    final result = await durable.call(intent, context);
    return result.fold((value) => value, (failure) => throw failure);
  }
}
