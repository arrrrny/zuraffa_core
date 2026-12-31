part of 'zfa_task_runner.dart';

/// Lease acquisition, renewal and fencing for [ZfaTaskRunner].
///
/// A private extension in the runner's own library: the concern lives in its
/// own file while the runner's state stays library-private and the public
/// surface is untouched.
extension _ZfaTaskLeaseManager on ZfaTaskRunner {
  /// Wins the task's lease, or reports the contention.
  ///
  /// The `ok` value is the record the run resumed **from** — its status is the
  /// resumption status (`running`, `aborting` or `compensationFailed`), which
  /// is what decides whether phases run or a reverse sweep resumes.
  Future<Result<ZfaTaskRecord?, AppFailure>> _acquireOrContend<I, O>(
    ZfaTask<I, O> task,
    ZfaTaskRecord? existingTask,
    Map<String, Object?> initialWire,
    ZfaContext context,
  ) async {
    final nowMillis = context.clock.nowMillis;
    final resumedFrom = existingTask?.status;
    final candidate = ZfaTaskRecord.fromTrusted(
      taskId: task.taskId,
      taskName: task.name,
      taskVersion: task.version,
      // A task resumed from a reverse sweep keeps unwinding; every other
      // resumption runs phases.
      status:
          resumedFrom == ZfaTaskStatus.aborting ||
              resumedFrom == ZfaTaskStatus.compensationFailed
          ? ZfaTaskStatus.aborting
          : ZfaTaskStatus.running,
      initialWireInput: initialWire,
      ownerId: ownerId,
      leaseExpiresAtMillis: nowMillis + leaseDuration.inMilliseconds,
      parentId: task.parentId,
      childKey: task.childKey,
      attemptCount: 0,
      createdAtMillis: nowMillis,
      updatedAtMillis: nowMillis,
    );

    if (await storage.tryAcquire(candidate, nowMillis: nowMillis)) {
      // Return the pre-acquire record rather than reloading: a reload would add
      // a loadTask to the acquire path and break the existing load-sequence
      // pin in zfa_task_lease_test.dart (outside this change's edit scope),
      // and the acquire preserves attemptCount while the status decisions use
      // the initial `resumedFrom`, so the stale fields are benign (issue #680).
      return Result<ZfaTaskRecord?, AppFailure>.ok(existingTask ?? candidate);
    }

    // Lost the race: the winner may have finished the task in the meantime,
    // in which case its answer is replayable rather than a contention.
    final settled = await storage.loadTask(task.taskId);
    if (settled?.status == ZfaTaskStatus.completed) {
      return Result<ZfaTaskRecord?, AppFailure>.ok(settled);
    }
    return Result<ZfaTaskRecord?, AppFailure>.err(
      ConflictFailure.fromTrusted(
        code: 'task_lease_contention',
        isRetryable: true,
        traceId: context.traceId,
        message:
            'Task "${task.taskId}" is leased to owner '
            '"${settled?.ownerId ?? 'unknown'}" until '
            '${settled?.leaseExpiresAtMillis ?? 0} millis '
            '--> fix: retry once the lease lapses, or let the owning '
            'runner finish.',
      ),
    );
  }

  /// Extends this runner's lease on [taskId] by one [leaseDuration].
  Future<bool> _renewLease(String taskId, ZfaContext context) => _renewLeaseAt(
    taskId,
  )(context.clock.nowMillis + leaseDuration.inMilliseconds);

  /// The same renewal, as the absolute expiry [ZfaPhaseRuntime.renewLease]
  /// passes in.
  Future<bool> Function(int newLeaseExpiresAtMillis) _renewLeaseAt(
    String taskId,
  ) =>
      (int newLeaseExpiresAtMillis) => storage.renewLease(
        taskId: taskId,
        ownerId: ownerId,
        newLeaseExpiresAtMillis: newLeaseExpiresAtMillis,
      );

  ConflictFailure _leaseSuperseded(String taskId, ZfaContext context) =>
      ConflictFailure.fromTrusted(
        code: 'task_lease_superseded',
        isRetryable: false,
        traceId: context.traceId,
        message:
            'Task "$taskId" is no longer leased to owner "$ownerId": a new '
            'owner took over, so this write was fenced off instead of '
            'overwriting its progress.',
      );
}
