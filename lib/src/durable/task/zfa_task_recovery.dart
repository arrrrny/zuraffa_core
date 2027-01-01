part of 'zfa_task_runner.dart';

/// Startup recovery, checkpoint restoration and terminal settlement for
/// [ZfaTaskRunner].
///
/// A private extension in the runner's own library: the concern lives in its
/// own file while the runner's state stays library-private and the public
/// surface is untouched.
extension _ZfaTaskRecovery on ZfaTaskRunner {
  /// Re-drives every incomplete task, one [ZfaTaskResumeOutcome] per task,
  /// sorted by `taskId`.
  ///
  /// The fan-out is deliberately NOT here: the generated bootstrap owns the
  /// bounded/concurrent sweep and drives [resumeOne] through `ZfaPool`, so the
  /// kernel exposes the per-task entry point only.
  Future<List<ZfaTaskResumeOutcome>> _resumeAll(ZfaContext context) async {
    // A closed runner accepts no work: answer without parking or touching
    // the store (issue #691).
    if (_closed) return const <ZfaTaskResumeOutcome>[];
    if (_pauseForOffline(
      key: _PausedSweep.all,
      context: context,
      flush: () async {
        await resumeAll(context);
      },
    )) {
      return const <ZfaTaskResumeOutcome>[];
    }
    // Fail fast on a misconfigured runner: an empty store would otherwise
    // report a clean sweep while every future task silently finds no hydrator.
    _requireRegistry();
    final incomplete = List<ZfaTaskRecord>.of(
      await storage.listIncompleteTasks(),
    )..sort((a, b) => a.taskId.compareTo(b.taskId));

    final nowMillis = context.clock.nowMillis;
    final outcomes = <ZfaTaskResumeOutcome>[];
    for (final record in incomplete) {
      // A parked retry is resumed by its due instant, not by the sweep: the
      // sweep would otherwise retry it immediately and defeat the backoff.
      // Every other incomplete status is resumed regardless of any stale
      // attempt stamp.
      if (record.status == ZfaTaskStatus.waiting &&
          (record.nextAttemptAtMillis ?? 0) > nowMillis) {
        continue;
      }
      outcomes.add(await resumeOne(record, context));
    }
    return outcomes;
  }

  /// Resumes every waiting task whose next attempt is due, one
  /// [ZfaTaskResumeOutcome] per task, in [ZfaTaskStorage.listDueTasks] order.
  ///
  /// The scheduled half of the retry loop: [resumeAll] skips a waiting task
  /// that is not due yet, and this reads exactly the due ones. [pool] bounds
  /// how many resume at once; without one they resume one at a time. A closed
  /// pool resumes nothing and answers an empty list.
  Future<List<ZfaTaskResumeOutcome>> _resumeDue(
    ZfaContext context, {
    ZfaPool? pool,
  }) async {
    // A closed runner accepts no work: answer without parking or touching
    // the store (issue #691).
    if (_closed) return const <ZfaTaskResumeOutcome>[];
    if (_pauseForOffline(
      key: _PausedSweep.due,
      context: context,
      flush: () async {
        await resumeDue(context, pool: pool);
      },
    )) {
      return const <ZfaTaskResumeOutcome>[];
    }
    _requireRegistry();
    final due = await storage.listDueTasks(context.clock.nowMillis);
    if (pool == null) {
      final outcomes = <ZfaTaskResumeOutcome>[];
      for (final record in due) {
        outcomes.add(await resumeOne(record, context));
      }
      return outcomes;
    }
    final pooled = await pool.withResources<ZfaTaskResumeOutcome>(
      due.map(
        (record) =>
            () => resumeOne(record, context),
      ),
      cancellationToken: context.cancellation,
    );
    return pooled.valueOrNull ?? const <ZfaTaskResumeOutcome>[];
  }

  ZfaTaskRegistry _requireRegistry() {
    final activeRegistry = registry;
    if (activeRegistry == null) {
      throw StateError(
        'ZfaTaskRunner.resumeAll requires a configured ZfaTaskRegistry '
        '--> fix: pass registry: ZfaTaskRegistry() to ZfaTaskRunner.',
      );
    }
    return activeRegistry;
  }

  /// The typed refusal a closed runner answers, or `null` while it is open.
  ///
  /// A `Result` boundary never throws (the same contract [ZfaSupervisor] and
  /// [ZfaSyncWorker] keep), so [drainAndClose]'s closed lifecycle is a
  /// [PolicyDeniedFailure] the caller receives, not a `StateError`.
  PolicyDeniedFailure? _closedFailure() {
    if (!_closed) return null;
    return PolicyDeniedFailure.fromTrusted(
      code: 'task.runner.closed',
      isRetryable: false,
      message:
          'ZfaTaskRunner is closed by drainAndClose and accepts no new work',
    );
  }

  /// Re-drives ONE persisted task and reports its [ZfaTaskResumeOutcome].
  ///
  /// A hydrator that throws is reported as a retryable `err`, never rethrown.
  Future<ZfaTaskResumeOutcome> _resumeOne(
    ZfaTaskRecord record,
    ZfaContext context,
  ) async {
    final closed = _closedFailure();
    if (closed != null) {
      return ZfaTaskResumeOutcome(
        taskId: record.taskId,
        taskName: record.taskName,
        status: record.status,
        result: Result<Object?, AppFailure>.err(closed),
      );
    }
    final activeRegistry = _requireRegistry();
    Result<Object?, AppFailure> result;
    try {
      result = await activeRegistry.resumeRecord(record, this, context);
    } on Object catch (error) {
      result = Result<Object?, AppFailure>.err(
        UnexpectedFailure.fromTrusted(
          message: 'Recovery sweep failed for "${record.taskId}": $error',
          traceId: context.traceId,
          code: 'durable_recovery_threw',
          isRetryable: true,
        ),
      );
    }

    // The sweep is the startup recovery path: one storage error (a transient
    // backend failure, one corrupt row) must degrade this task's report, not
    // abort every task after it. The pre-attempt status is the fallback.
    ZfaTaskRecord? settled;
    try {
      settled = await storage.loadTask(record.taskId);
    } on Object {
      settled = null;
    }
    return ZfaTaskResumeOutcome(
      taskId: record.taskId,
      taskName: record.taskName,
      status: settled?.status ?? record.status,
      result: result,
    );
  }

  /// The persisted checkpoints of [taskId], keyed by phase index.
  ///
  /// A checkpoint with a negative phase index is not a phase checkpoint and
  /// is skipped.
  Future<Map<int, ZfaTaskCheckpoint>> _checkpointsByIndex(String taskId) async {
    final existingCheckpoints = await storage.loadCheckpoints(taskId);
    final byIndex = <int, ZfaTaskCheckpoint>{};
    for (final checkpoint in existingCheckpoints) {
      if (checkpoint.phaseIndex < 0) continue;
      byIndex[checkpoint.phaseIndex] = checkpoint;
    }
    return byIndex;
  }

  /// The replayable answer of a completed task, read from its final
  /// checkpoint.
  ///
  /// A completed task must have a committed final checkpoint carrying its
  /// output (the save-then-complete ordering guarantees it). Its absence is
  /// storage corruption: surface it instead of silently re-running every
  /// phase.
  Result<O, AppFailure> _replayCompleted<I, O>(
    ZfaTask<I, O> task,
    Map<int, ZfaTaskCheckpoint> byIndex,
    Map<String, Object?> initialWire,
  ) {
    final lastIndex = task.phases.length - 1;
    if (lastIndex < 0) {
      return _decodeFinalOutput(task, initialWire);
    }
    final last = byIndex[lastIndex];
    if (last != null &&
        last.status == ZfaCheckpointStatus.committed &&
        last.wireOutput != null) {
      return _decodeFinalOutput(task, last.wireOutput!);
    }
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

  /// The task's final output decoded from [wire].
  ///
  /// The caller's output codec is a boundary: a payload it rejects is a
  /// corrupt task record, which fails closed as an [AppFailure] rather than
  /// escaping as a raw exception across the `Result`.
  Result<O, AppFailure> _decodeFinalOutput<I, O>(
    ZfaTask<I, O> task,
    Map<String, Object?> wire,
  ) {
    try {
      return Result<O, AppFailure>.ok(task.decodeFinalOutput(wire));
    } on Object catch (error) {
      return Result<O, AppFailure>.err(
        StorageFailure.fromTrusted(
          message:
              'Task "${task.taskId}" final output could not be decoded: $error',
          isRetryable: false,
          code: 'corrupt_task_output',
        ),
      );
    }
  }

  /// The highest phase index whose compensation has NOT succeeded yet, or `-1`.
  int _highestUncompensatedIndex<I, O>(
    ZfaTask<I, O> task,
    Map<int, ZfaTaskCheckpoint> checkpointsByIndex,
  ) {
    for (var index = task.phases.length - 1; index >= 0; index--) {
      final checkpoint = checkpointsByIndex[index];
      if (checkpoint == null) continue;
      if (_needsCompensation(task.phases[index], checkpoint)) return index;
    }
    return -1;
  }

  Future<Result<void, AppFailure>> _compensateReverse<I, O>({
    required ZfaTask<I, O> task,
    required Map<int, ZfaTaskCheckpoint> checkpointsByIndex,
    required int startFromIndex,
    required ZfaContext context,
    required String reason,
    required int attempt,
    required ZfaTaskStatus terminalStatus,
  }) async {
    if (!await storage.updateTaskStatus(
      task.taskId,
      ZfaTaskStatus.aborting,
      ownerId: ownerId,
    )) {
      return Result<void, AppFailure>.err(
        _leaseSuperseded(task.taskId, context),
      );
    }
    final cleanupContext = context.withoutCancellation();
    final failures = <AppFailure>[];
    var attempted = 0;

    for (var index = startFromIndex; index >= 0; index--) {
      final phase = task.phases[index];
      final checkpoint = checkpointsByIndex[index];
      if (checkpoint == null) continue;
      if (!_needsCompensation(phase, checkpoint)) continue;

      // Renewed before every compensation, mirroring the phase loop: a sweep
      // that outlives the lease would otherwise let another owner take over
      // after this compensation's side effect, and the retry would run that
      // non-idempotent compensation again from the still-unmarked checkpoint.
      if (!await _renewLease(task.taskId, cleanupContext)) {
        return Result<void, AppFailure>.err(
          _leaseSuperseded(task.taskId, cleanupContext),
        );
      }

      final runtime = _BoundPhaseRuntime(
        context: cleanupContext,
        taskId: task.taskId,
        taskName: task.name,
        taskVersion: task.version,
        phaseName: '${phase.name}:compensate',
        memo: memo,
        leaseDuration: leaseDuration,
        renewLeaseAt: _renewLeaseAt(task.taskId),
        runner: this,
        attempt: attempt,
      );

      attempted++;
      Result<void, AppFailure> compensation;
      try {
        if (checkpoint.status == ZfaCheckpointStatus.committed) {
          final output = phase.decodeOutput(checkpoint.wireOutput!);
          compensation = await phase.compensate!(output, runtime);
        } else {
          final input = phase.decodeInput(checkpoint.wireInput);
          compensation = await phase.compensatePending!(input, runtime);
        }
      } on AppFailure catch (failure) {
        compensation = Result<void, AppFailure>.err(failure);
      } on Object catch (error) {
        compensation = Result<void, AppFailure>.err(
          UnexpectedFailure.fromTrusted(
            message: 'Compensation for "${phase.name}" threw: $error',
            traceId: cleanupContext.traceId,
            isRetryable: false,
          ),
        );
      }

      if (compensation.isErr) {
        failures.add(compensation.errorOrNull!);
        continue;
      }

      // Record the progress: a compensation that already succeeded must never
      // be run again by the retry, because its side effect is not idempotent.
      if (!await storage.saveCheckpoint(
        checkpoint.copyWith(status: ZfaCheckpointStatus.compensated),
        ownerId: ownerId,
      )) {
        return Result<void, AppFailure>.err(
          _leaseSuperseded(task.taskId, context),
        );
      }
    }

    // The settle write is fenced too, but renewing first keeps the verdict
    // honest: a lease that lapsed during a long sweep is reported as lost
    // instead of being blamed on a storage failure.
    if (!await _renewLease(task.taskId, cleanupContext)) {
      return Result<void, AppFailure>.err(
        _leaseSuperseded(task.taskId, cleanupContext),
      );
    }

    // A half-undone task is NOT terminal: it parks in `compensationFailed` so
    // `listIncompleteTasks` returns it and the next sweep retries exactly the
    // compensations that failed.
    final settledStatus = failures.isEmpty
        ? terminalStatus
        : ZfaTaskStatus.compensationFailed;
    if (!await storage.updateTaskStatus(
      task.taskId,
      settledStatus,
      ownerId: ownerId,
    )) {
      return Result<void, AppFailure>.err(
        _leaseSuperseded(task.taskId, context),
      );
    }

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

/// Whether [checkpoint] still awaits a compensation this phase declares.
bool _needsCompensation(
  ZfaTaskPhase<Object?, Object?> phase,
  ZfaTaskCheckpoint checkpoint,
) {
  if (checkpoint.status == ZfaCheckpointStatus.compensated) return false;
  if (checkpoint.status == ZfaCheckpointStatus.committed) {
    return checkpoint.wireOutput != null && phase.compensate != null;
  }
  return phase.compensatePending != null;
}
