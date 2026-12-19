import 'dart:async';

import 'package:zorphy_annotation/zorphy_annotation.dart';

import 'package:zuraffa_core/runtime.dart';

import '../canonical_json.dart';
import 'zfa_memo.dart';
import 'zfa_task_checkpoint.dart';
import 'zfa_task_storage.dart';

part 'zfa_task_phase_runtime.dart';
part 'zfa_task_model.dart';
part 'zfa_task_registry.dart';
part 'zfa_durable_use_case.dart';

final class ZfaTaskRunner {
  final ZfaTaskStorage storage;
  final ZfaTaskRegistry? registry;

  /// Identifies this runner as the task's owner. The host supplies it (a
  /// process/replica id) — never `traceId`, which is per-operation.
  final String ownerId;

  /// How long one lease lasts. Renewed between phases and, through
  /// [ZfaPhaseRuntime.renewLease], by a phase that runs long.
  final Duration leaseDuration;

  /// The retry schedule a task that declares none runs under: the runner
  /// registration's default, overridden per task by [ZfaTask.retryPolicy].
  final ZfaTaskRetryPolicy retryPolicy;

  late final ZfaMemo memo = ZfaMemo(storage, ownerId: ownerId);

  /// One tail future per taskId, so concurrent [runOrResume] calls on THIS
  /// runner are serialized. The lease alone cannot exclude them: [tryAcquire]
  /// is re-entrant for the same owner, and the same runner is one owner.
  final Map<String, Future<void>> _inFlight = <String, Future<void>>{};

  /// Whether [drainAndClose] has stopped this runner from accepting work.
  bool _closed = false;

  /// Stops accepting new work and waits up to [timeout] for the runs this
  /// runner already owns to finish (issue #345).
  ///
  /// The runner is closed FIRST, so a run started after this call is refused:
  /// a shutdown that kept accepting work could never drain. A task already
  /// executing is never torn down mid-phase (its side effects would be left
  /// half-applied); when the budget expires the runner answers
  /// [ZfaDrainOutcome.timedOut] and the remaining tasks keep running to their
  /// own settle. The tail futures never complete with an error, so a failed
  /// task still counts as drained.
  Future<ZfaDrainOutcome> drainAndClose(Duration timeout) {
    _closed = true;
    final pending = _inFlight.values.toList(growable: false);
    return zfaAwaitDrain(
      pending.isEmpty ? null : Future.wait<void>(pending).then<void>((_) {}),
      timeout,
    );
  }

  /// How many `taskId`s this runner is running or has a call queued behind.
  ///
  /// The coalescing queue in [runOrResume] is invisible from outside, and its
  /// correctness has two halves worth pinning: the entry must be released when
  /// the run it belongs to finishes, and a run must release ONLY its own entry
  /// while another call still holds one.
  @visibleForTesting
  int get inFlightTaskCount => _inFlight.length;

  /// Receives one OTel span record per [runOrResume] run, or `null` for none
  /// (zuraffa_core#346).
  ///
  /// The span carries the task id and name, the outcome as status and the run's
  /// measured duration; a queued call's wait for the previous run is not
  /// counted, only the run it then performs.
  final TelemetryInstrumentation? telemetry;

  ZfaTaskRunner({
    required this.storage,
    required this.ownerId,
    this.registry,
    this.leaseDuration = const Duration(seconds: 30),
    this.retryPolicy = const ZfaTaskRetryPolicy.noRetry(),
    this.telemetry,
    ZfaConnectivityService? connectivity,
  }) : _connectivity = connectivity {
    final link = connectivity;
    if (link != null) {
      // Reconnected: re-drive whatever the offline pause skipped, once.
      _stopWatchingConnectivity = link.onConnectivityChange((previous, next) {
        if (!previous.isOnline && next.isOnline) _flushPausedWork();
      });
    }
  }

  /// The link state the runner obeys, when a host supplies one.
  ///
  /// While offline (or behind a captive portal) the runner pauses instead of
  /// driving tasks: [resumeAll] and [resumeDue] answer no outcomes and
  /// [runOrResume] answers a retryable pause failure. Nothing is leased,
  /// attempted or compensated, so the pause spends no retry budget. The work
  /// that was skipped is remembered in [_pausedFlushes] and re-driven once when
  /// the link returns.
  final ZfaConnectivityService? _connectivity;

  void Function()? _stopWatchingConnectivity;

  /// The drives an offline pause skipped, re-run in order on reconnection.
  ///
  /// A queue, never a single slot: every paused drive addresses its own task,
  /// so a later pause must not supersede an earlier one.
  List<Future<void> Function()> _pausedFlushes = <Future<void> Function()>[];

  /// Releases the connectivity subscription, if a host supplied a service.
  ///
  /// Idempotent. The runner itself stays usable; it only stops re-driving
  /// paused work on reconnection.
  void dispose() {
    _stopWatchingConnectivity?.call();
    _stopWatchingConnectivity = null;
    _pausedFlushes = <Future<void> Function()>[];
  }

  /// Re-drives every incomplete task, one [ZfaTaskResumeOutcome] per task,
  /// sorted by `taskId`.
  ///
  /// The fan-out is deliberately NOT here: the generated bootstrap owns the
  /// bounded/concurrent sweep and drives [resumeOne] through `ZfaPool`, so the
  /// kernel exposes the per-task entry point only.
  Future<List<ZfaTaskResumeOutcome>> resumeAll(ZfaContext context) async {
    if (_pauseForOffline(() async {
      await resumeAll(context);
    })) {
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
  Future<List<ZfaTaskResumeOutcome>> resumeDue(
    ZfaContext context, {
    ZfaPool? pool,
  }) async {
    if (_pauseForOffline(() async {
      await resumeDue(context, pool: pool);
    })) {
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
    );
    return pooled.valueOrNull ?? const <ZfaTaskResumeOutcome>[];
  }

  /// Whether an offline link pauses this drive, remembering [flush] for the
  /// reconnection.
  ///
  /// When it answers `true` the drive must return without touching the store.
  bool _pauseForOffline(Future<void> Function() flush) {
    if (_offlineFailure() == null) return false;
    _pausedFlushes.add(flush);
    return true;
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
  /// unobserved error never escapes the listener.
  void _flushPausedWork() {
    final flushes = _pausedFlushes;
    _pausedFlushes = <Future<void> Function()>[];
    for (final flush in flushes) {
      unawaited(_contained(flush));
    }
  }

  Future<void> _contained(Future<void> Function() flush) async {
    try {
      await flush();
    } on Object {
      // Contained by design: see _flushPausedWork.
    }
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
  Future<ZfaTaskResumeOutcome> resumeOne(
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

  /// Runs (or resumes) [task], one run at a time per `taskId`.
  ///
  /// Two concurrent calls on one runner share [ownerId], and the lease is
  /// deliberately re-entrant for its holder, so without this queue both would
  /// acquire and both would execute phase 0. The second call waits for the
  /// first and then sees its outcome (a completed task replays its answer).
  Future<Result<O, AppFailure>> runOrResume<I, O>(
    ZfaTask<I, O> task,
    ZfaContext context,
  ) {
    final closed = _closedFailure();
    if (closed != null) {
      return Future<Result<O, AppFailure>>.value(
        Result<O, AppFailure>.err(closed),
      );
    }
    final paused = _offlineFailure();
    if (paused != null) {
      _pausedFlushes.add(() async {
        await runOrResume(task, context);
      });
      return Future<Result<O, AppFailure>>.value(
        Result<O, AppFailure>.err(paused),
      );
    }
    final previous = _inFlight[task.taskId];
    final settled = Completer<void>();
    _inFlight[task.taskId] = settled.future;
    Future<Result<O, AppFailure>> run() async {
      if (previous != null) await previous;
      final started = context.clock.now;
      final result = await _runOrResume(task, context);
      telemetry?.record(
        zfaContextSpanRecord(
          name: 'zfa.task.run',
          context: context,
          elapsed: context.clock.now.difference(started),
          status: result is Ok<O, AppFailure>
              ? TelemetryStatus.ok
              : TelemetryStatus.error,
          attributes: <String, Object?>{
            'taskName': task.name,
            'taskId': task.taskId,
          },
        ),
      );
      return result;
    }

    return run().whenComplete(() {
      settled.complete();
      if (identical(_inFlight[task.taskId], settled.future)) {
        _inFlight.remove(task.taskId);
      }
    });
  }

  Future<Result<O, AppFailure>> _runOrResume<I, O>(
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

    // A parked retry is resumed by its due instant, never by an early caller:
    // acquiring it clears `nextAttemptAtMillis` and would defeat the backoff.
    // `resumeAll` skips it and `resumeDue` reads only due ones, but a parent
    // re-entering its child calls straight in here.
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

    // A completed task carries its answer in its final checkpoint: reading it
    // needs no ownership, so the replay runs before the lease is touched.
    // Every other status must win the lease first — that is what stops two
    // runners from both executing phase 0.
    final resumedFrom = existingTask?.status;
    final acquisition = resumedFrom == ZfaTaskStatus.completed
        ? Result<ZfaTaskRecord?, AppFailure>.ok(existingTask)
        : await _acquireOrContend(task, existingTask, initialWire, context);
    if (acquisition.isErr) {
      return Result<O, AppFailure>.err(acquisition.errorOrNull!);
    }
    final owned = acquisition.valueOrNull;

    final existingCheckpoints = await storage.loadCheckpoints(task.taskId);
    final byIndex = <int, ZfaTaskCheckpoint>{};
    for (final checkpoint in existingCheckpoints) {
      if (checkpoint.phaseIndex < 0) continue;
      byIndex[checkpoint.phaseIndex] = checkpoint;
    }

    if (owned?.status == ZfaTaskStatus.completed) {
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

    if (resumedFrom == ZfaTaskStatus.aborting) {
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

    if (resumedFrom == ZfaTaskStatus.compensationFailed) {
      // Only the compensation is retried — never the phases — and only from
      // the highest checkpoint still awaiting one, so a compensation that
      // already succeeded is not run a second time.
      final retryOutcome = await _compensateReverse(
        task: task,
        checkpointsByIndex: byIndex,
        startFromIndex: _highestUncompensatedIndex(task, byIndex),
        context: context,
        reason: 'resumed_compensation_retry',
        terminalStatus: ZfaTaskStatus.aborted,
      );
      return retryOutcome.fold(
        (_) => Result<O, AppFailure>.err(
          InterruptedFailure.fromTrusted(
            message:
                'Task "${task.taskId}" was compensated after a failed '
                'compensation round; it is aborted.',
            traceId: context.traceId,
            isRetryable: false,
            code: 'interrupted_compensated',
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

      // Renewed between phases: a phase that ran long enough to lapse the
      // lease would otherwise let another owner acquire the task mid-run.
      if (!await _renewLease(task.taskId, context)) {
        return Result<O, AppFailure>.err(
          _leaseSuperseded(task.taskId, context),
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
      if (!await storage.saveCheckpoint(pending, ownerId: ownerId)) {
        return Result<O, AppFailure>.err(
          _leaseSuperseded(task.taskId, context),
        );
      }
      byIndex[index] = pending;

      final runtime = _BoundPhaseRuntime(
        context: context,
        taskId: task.taskId,
        taskName: task.name,
        taskVersion: task.version,
        phaseName: phase.name,
        memo: memo,
        leaseDuration: leaseDuration,
        renewLeaseAt: _renewLeaseAt(task.taskId),
        runner: this,
      );

      late Result<Object?, AppFailure> stepResult;
      try {
        final typedInput = phase.decodeInput(currentWire);
        stepResult = await phase.execute(typedInput, runtime);
      } on AppFailure catch (failure) {
        stepResult = Result<Object?, AppFailure>.err(failure);
      } on Object catch (error) {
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
        final nowMillis = context.clock.nowMillis;
        final parkedChildDueMillis = runtime.parkedChildDueMillis;
        if (parkedChildDueMillis != null) {
          // A parked child is not this task's failure: the child owns its
          // retry budget, so this task parks until the child's next attempt
          // is due and does not spend one of its own attempts. Compensating
          // here would roll back a parent whose child is still scheduled to
          // run, and the child's side effects would land after the rollback.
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
          return Result<O, AppFailure>.err(failure);
        }
        final policy = task.retryPolicy ?? retryPolicy;
        final attempt = (owned?.attemptCount ?? 0) + 1;
        final canRetry = failure.isRetryable && attempt < policy.maxAttempts;
        final recorded = await storage.recordAttempt(
          taskId: task.taskId,
          ownerId: ownerId,
          attemptCount: attempt,
          nextAttemptAtMillis: canRetry
              ? nowMillis +
                    policy
                        .delayFor(attempt: attempt, taskId: task.taskId)
                        .inMilliseconds
              : null,
          lastFailure: failure.toWire(),
          updatedAtMillis: nowMillis,
        );
        if (!recorded) {
          return Result<O, AppFailure>.err(
            _leaseSuperseded(task.taskId, context),
          );
        }
        // A retry is scheduled, not rolled back: the committed checkpoints
        // (the memo) stay intact, nothing is compensated, and the caller
        // receives the failure the next attempt will re-enter from.
        if (canRetry) return Result<O, AppFailure>.err(failure);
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
      if (!await storage.saveCheckpoint(committed, ownerId: ownerId)) {
        return Result<O, AppFailure>.err(
          _leaseSuperseded(task.taskId, context),
        );
      }
      byIndex[index] = committed;
      currentWire = nextWire;
    }

    if (!await storage.updateTaskStatus(
      task.taskId,
      ZfaTaskStatus.completed,
      ownerId: ownerId,
    )) {
      return Result<O, AppFailure>.err(_leaseSuperseded(task.taskId, context));
    }
    return Result<O, AppFailure>.ok(task.decodeFinalOutput(currentWire));
  }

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

  /// The cadence at which a parent's lease is renewed while one of its
  /// children runs: a third of [leaseDuration], so at least two renewals land
  /// inside every lease window.
  @visibleForTesting
  static Duration childLeaseRenewalInterval(Duration leaseDuration) =>
      Duration(microseconds: leaseDuration.inMicroseconds ~/ 3);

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

  /// Whether [checkpoint] still awaits a compensation this phase declares.
  static bool _needsCompensation(
    ZfaTaskPhase<Object?, Object?> phase,
    ZfaTaskCheckpoint checkpoint,
  ) {
    if (checkpoint.status == ZfaCheckpointStatus.compensated) return false;
    if (checkpoint.status == ZfaCheckpointStatus.committed) {
      return checkpoint.wireOutput != null && phase.compensate != null;
    }
    return phase.compensatePending != null;
  }

  Future<Result<void, AppFailure>> _compensateReverse<I, O>({
    required ZfaTask<I, O> task,
    required Map<int, ZfaTaskCheckpoint> checkpointsByIndex,
    required int startFromIndex,
    required ZfaContext context,
    required String reason,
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
