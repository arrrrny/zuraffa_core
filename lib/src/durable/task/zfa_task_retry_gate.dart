part of 'zfa_task_runner.dart';

/// Connectivity pause/resume and retry policy evaluation for
/// [ZfaTaskRunner].
///
/// A private extension in the runner's own library: the concern lives in its
/// own file while the runner's state stays library-private and the public
/// surface is untouched.
extension _ZfaTaskRetryGate on ZfaTaskRunner {
  /// Subscribes to [link], when a host supplied a connectivity service.
  void _watchConnectivity(ZfaConnectivityService? link) {
    if (link == null) return;
    // Reconnected: re-drive whatever the offline pause skipped, once.
    _stopWatchingConnectivity = link.onConnectivityChange((previous, next) {
      if (!previous.isOnline && next.isOnline) _flushPausedWork();
    });
  }

  /// Releases the connectivity subscription, if a host supplied a service.
  void _disposeConnectivity() {
    _stopWatchingConnectivity?.call();
    _stopWatchingConnectivity = null;
    _pausedFlushes.clear();
  }

  /// Whether an offline link pauses this drive, remembering [flush] for the
  /// reconnection under [key].
  ///
  /// When it answers `true` the drive must return without touching the store.
  bool _pauseForOffline({
    required Object key,
    required ZfaContext context,
    required Future<void> Function() flush,
  }) {
    if (_offlineFailure() == null) return false;
    _rememberPaused(key, _PausedDrive(context: context, flush: flush));
    return true;
  }

  /// Retains one paused drive under [key], bounded by [maxPausedFlushes].
  ///
  /// A re-paused drive replaces its entry (latest context wins) instead of
  /// adding a second one; past the bound the oldest insertion is evicted.
  void _rememberPaused(Object key, _PausedDrive drive) {
    _pausedFlushes[key] = drive;
    while (_pausedFlushes.length > maxPausedFlushes) {
      _pausedFlushes.remove(_pausedFlushes.keys.first);
    }
  }

  /// The typed pause an unusable link produces, or `null` when it is online.
  AppFailure? _offlineFailure() {
    final link = _connectivity;
    if (link == null || link.isOnline) return null;
    return AppFailure.network(
      message: 'Task runner paused: connectivity is ${link.current.name}.',
      code: 'task_runner_paused_offline',
    );
  }

  /// Re-drives the work an offline pause skipped, once, on reconnection.
  ///
  /// Fire and forget: the caller is a connectivity transition, not the caller
  /// of the drive, so there is no `Future` to return to it. The drive's own
  /// typed failures are its outcome; a throwing sweep is contained here so an
  /// unobserved error never escapes the listener. A drive whose context was
  /// cancelled while offline is dropped rather than re-run.
  void _flushPausedWork() {
    final paused = List<_PausedDrive>.of(_pausedFlushes.values);
    _pausedFlushes.clear();
    for (final drive in paused) {
      if (drive.context.cancellation.isCancelled) continue;
      unawaited(_contained(drive.flush));
    }
  }

  Future<void> _contained(Future<void> Function() flush) async {
    try {
      await flush();
    } on Object {
      // Contained by design: see _flushPausedWork.
    }
  }

  /// The refusal a parked retry answers to an early caller, or `null` when the
  /// task is not parked or is due.
  ///
  /// A parked retry is resumed by its due instant, never by an early caller:
  /// acquiring it clears `nextAttemptAtMillis` and would defeat the backoff.
  /// `resumeAll` skips it and `resumeDue` reads only due ones, but a parent
  /// re-entering its child calls straight in here.
  Result<O, AppFailure>? _waitingNotDue<I, O>(
    ZfaTask<I, O> task,
    ZfaTaskRecord? existingTask,
    ZfaContext context,
  ) {
    if (existingTask != null &&
        existingTask.status == ZfaTaskStatus.waiting &&
        (existingTask.nextAttemptAtMillis ?? 0) > context.clock.nowMillis) {
      return Result<O, AppFailure>.err(
        ConflictFailure.fromTrusted(
          code: 'task_waiting_not_due',
          isRetryable: true,
          traceId: context.traceId,
          message:
              'Task "${task.taskId}" is parked for a retry at '
              '${existingTask.nextAttemptAtMillis} and is not due at '
              '${context.clock.nowMillis} '
              '--> fix: resume it through ZfaTaskRunner.resumeDue once it is '
              'due, or leave it to the recovery sweep.',
        ),
      );
    }
    return null;
  }

  /// The next attempt instant a retry schedules, or `null` when it will not
  /// retry ([canRetry] false) and the task is about to settle.
  int? _nextAttemptAtMillis({
    required ZfaTaskRetryPolicy policy,
    required int attempt,
    required String taskId,
    required bool canRetry,
    required int nowMillis,
    required AppFailure failure,
  }) => canRetry
      ? nowMillis +
            policy
                .delayFor(
                  attempt: attempt,
                  taskId: taskId,
                  retryAfter: _retryAfterOf(failure),
                )
                .inMilliseconds
      : null;

  /// The wait a failure's answer asked for, when it carries one.
  ///
  /// Only [NetworkFailure] and [RateLimitFailure] carry a `Retry-After`; any
  /// other failure has no server hint and keeps the plain backoff.
  Duration? _retryAfterOf(AppFailure failure) => switch (failure) {
    NetworkFailure network => network.retryAfter,
    RateLimitFailure rateLimit => rateLimit.retryAfter,
    _ => null,
  };

  /// Classifies a failed phase, records the attempt and either schedules the
  /// retry or settles the task.
  ///
  /// A parked child is not this task's failure: the child owns its retry
  /// budget, so this task parks until the child's next attempt is due and
  /// does not spend one of its own attempts. Compensating here would roll back
  /// a parent whose child is still scheduled to run, and the child's side
  /// effects would land after the rollback.
  Future<Result<O, AppFailure>> _settlePhaseFailure<I, O>({
    required ZfaTask<I, O> task,
    required ZfaTaskRecord? owned,
    required Map<int, ZfaTaskCheckpoint> checkpointsByIndex,
    required int phaseIndex,
    required _BoundPhaseRuntime runtime,
    required AppFailure failure,
    required ZfaContext context,
  }) async {
    final nowMillis = context.clock.nowMillis;
    // A lease this runner no longer holds is a fencing event, not a task
    // failure (issue #691): retrying would re-lose the lease and compensating
    // would roll back committed work a live owner is still driving, so
    // neither happens — the record stays and the new owner resumes it from
    // the last checkpoint.
    if (failure.code == 'task_lease_superseded') {
      return Result<O, AppFailure>.err(failure);
    }
    // A parked child suspends this task until the child's own retry is due.
    // Only the failure this runtime produced for that park parks the task; an
    // earlier parked child must not mask a later fatal or unrelated failure
    // (issue #691).
    final parkedChildDueMillis = runtime.parkedChildDueMillis;
    if (parkedChildDueMillis != null &&
        (identical(failure, runtime.parkedChildError) ||
            (failure.isRetryable && failure.code == 'child_task_waiting'))) {
      final recorded = await storage.recordAttempt(
        taskId: task.taskId,
        ownerId: ownerId,
        attemptCount: owned?.attemptCount ?? 0,
        nextAttemptAtMillis: parkedChildDueMillis,
        lastFailure: failure.toWire(),
        updatedAtMillis: nowMillis,
      );
      if (!recorded) {
        return Result<O, AppFailure>.err(
          _leaseSuperseded(task.taskId, context),
        );
      }
      try {
        onTaskParked?.call(runtime.attempt, parkedChildDueMillis);
      } on Object {
        // The row is already patched with the due instant; a throwing hook
        // must not change the settle or masquerade as the task outcome.
      }
      return Result<O, AppFailure>.err(failure);
    }
    final policy = task.retryPolicy ?? retryPolicy;
    final attempt = (owned?.attemptCount ?? 0) + 1;
    final canRetry = failure.isRetryable && attempt < policy.maxAttempts;
    final dueMillis = _nextAttemptAtMillis(
      policy: policy,
      attempt: attempt,
      taskId: task.taskId,
      canRetry: canRetry,
      nowMillis: nowMillis,
      failure: failure,
    );
    final recorded = await storage.recordAttempt(
      taskId: task.taskId,
      ownerId: ownerId,
      attemptCount: attempt,
      nextAttemptAtMillis: dueMillis,
      lastFailure: failure.toWire(),
      updatedAtMillis: nowMillis,
    );
    if (!recorded) {
      return Result<O, AppFailure>.err(_leaseSuperseded(task.taskId, context));
    }
    // A retry is scheduled, not rolled back: the committed checkpoints
    // (the memo) stay intact, nothing is compensated, and the caller
    // receives the failure the next attempt will re-enter from.
    if (canRetry) {
      try {
        onTaskParked?.call(attempt, dueMillis!);
      } on Object {
        // The row is already patched with the due instant; a throwing hook
        // must not change the settle or masquerade as the task outcome.
      }
      return Result<O, AppFailure>.err(failure);
    }
    final abortOutcome = await _compensateReverse(
      task: task,
      checkpointsByIndex: checkpointsByIndex,
      startFromIndex: phaseIndex,
      context: context,
      reason: failure.message,
      terminalStatus: ZfaTaskStatus.failed,
      attempt: attempt,
    );
    return abortOutcome.fold(
      (_) => Result<O, AppFailure>.err(failure),
      (compensationFailure) => Result<O, AppFailure>.err(compensationFailure),
    );
  }
}
