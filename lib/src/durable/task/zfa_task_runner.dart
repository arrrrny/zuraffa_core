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
part 'zfa_task_lease_manager.dart';
part 'zfa_task_retry_gate.dart';
part 'zfa_task_recovery.dart';

final class ZfaTaskRunner {
  final ZfaTaskStorage storage;
  final ZfaTaskRegistry? registry;

  /// Identifies this runner as the task's owner. The host supplies it (a
  /// process/replica id) — never `traceId`, which is per-operation.
  final String ownerId;

  /// How long one lease lasts. Renewed between phases and, through
  /// [ZfaPhaseRuntime.renewLease], by a phase that runs long.
  final Duration leaseDuration;

  /// The upper bound on paused drives retained while offline. Past it the
  /// oldest drive is evicted, so a long outage cannot grow memory without
  /// bound; a re-paused task replaces its entry instead of adding one.
  final int maxPausedFlushes;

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
    // Release the connectivity subscription and drop the paused drives, so a
    // closed runner never re-drives queued work on a later reconnect and
    // retains no listener on the link (issue #691).
    _disposeConnectivity();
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

  /// How many paused drives this runner retains for the next reconnection.
  @visibleForTesting
  int get pausedFlushCount => _pausedFlushes.length;

  /// Receives one OTel span record per [runOrResume] run, or `null` for none
  /// (zuraffa_core#346).
  ///
  /// The span carries the task id and name, the outcome as status and the run's
  /// measured duration; a queued call's wait for the previous run is not
  /// counted, only the run it then performs.
  final TelemetryInstrumentation? telemetry;

  // TODO(876): invoked after a park in the green commit.
  final void Function(int attempt, int nextAttemptAtMillis)? onTaskParked;

  ZfaTaskRunner({
    required this.storage,
    required this.ownerId,
    this.registry,
    this.leaseDuration = const Duration(seconds: 30),
    this.retryPolicy = const ZfaTaskRetryPolicy.noRetry(),
    this.maxPausedFlushes = 1024,
    this.telemetry,
    this.onTaskParked,
    ZfaConnectivityService? connectivity,
  }) : assert(maxPausedFlushes > 0, 'maxPausedFlushes must be positive'),
       _connectivity = connectivity {
    _watchConnectivity(connectivity);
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
  /// Keyed by task id for a [runOrResume] drive and by [_PausedSweep] for a
  /// coalesced recovery sweep, so repeated pauses of the same work collapse
  /// into one re-drive instead of accumulating closures. Insertion-ordered:
  /// overflow evicts the oldest entry.
  final Map<Object, _PausedDrive> _pausedFlushes = <Object, _PausedDrive>{};

  /// Releases the connectivity subscription, if a host supplied a service.
  ///
  /// Idempotent. The runner itself stays usable; it only stops re-driving
  /// paused work on reconnection.
  void dispose() => _disposeConnectivity();

  /// Re-drives every incomplete task, one [ZfaTaskResumeOutcome] per task,
  /// sorted by `taskId`.
  ///
  /// The fan-out is deliberately NOT here: the generated bootstrap owns the
  /// bounded/concurrent sweep and drives [resumeOne] through `ZfaPool`, so the
  /// kernel exposes the per-task entry point only.
  Future<List<ZfaTaskResumeOutcome>> resumeAll(ZfaContext context) =>
      _resumeAll(context);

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
  }) => _resumeDue(context, pool: pool);

  /// Re-drives ONE persisted task and reports its [ZfaTaskResumeOutcome].
  ///
  /// A hydrator that throws is reported as a retryable `err`, never rethrown.
  Future<ZfaTaskResumeOutcome> resumeOne(
    ZfaTaskRecord record,
    ZfaContext context,
  ) => _resumeOne(record, context);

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
      _rememberPaused(
        task.taskId,
        _PausedDrive(
          context: context,
          flush: () async {
            await runOrResume(task, context);
          },
        ),
      );
      return Future<Result<O, AppFailure>>.value(
        Result<O, AppFailure>.err(paused),
      );
    }
    final previous = _inFlight[task.taskId];
    final settled = Completer<void>();
    _inFlight[task.taskId] = settled.future;
    Future<Result<O, AppFailure>> run() async {
      if (previous != null) await previous;
      try {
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
      } on Object catch (error, stackTrace) {
        // A boundary throw (an input encoder, the storage, a hydrator) is a
        // failure of the run, not an exception across the Result: convert it.
        return Result<O, AppFailure>.err(AppFailure.from(error, stackTrace));
      }
    }

    return run().whenComplete(() {
      settled.complete();
      if (identical(_inFlight[task.taskId], settled.future)) {
        // Dropping the bookkeeping entry is the whole point: the settled
        // future is never awaited again, so its value is deliberately
        // discarded.
        unawaited(_inFlight.remove(task.taskId));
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

    final waiting = _waitingNotDue(task, existingTask, context);
    if (waiting != null) return waiting;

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

    final byIndex = await _checkpointsByIndex(task.taskId);

    if (owned?.status == ZfaTaskStatus.completed) {
      return _replayCompleted(task, byIndex, initialWire);
    }

    if (resumedFrom == ZfaTaskStatus.aborting) {
      final abortOutcome = await _compensateReverse(
        task: task,
        checkpointsByIndex: byIndex,
        startFromIndex: task.phases.length - 1,
        context: context,
        reason: 'resumed_abort_sweep',
        terminalStatus: ZfaTaskStatus.aborted,
        attempt: (owned?.attemptCount ?? 0) + 1,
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
        attempt: (owned?.attemptCount ?? 0) + 1,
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

    // Set once any phase re-executes: its output changes the wire for every
    // later phase, so a committed checkpoint downstream is stale and must not
    // be replayed. Without this a resurrected phase 0 skips phase 1 on its
    // stale checkpoint and completes with the old output (issue #680).
    var phaseReran = false;

    for (var index = 0; index < task.phases.length; index++) {
      final phase = task.phases[index];
      final prior = byIndex[index];
      final replayableCommitted =
          !phaseReran &&
          prior != null &&
          prior.status == ZfaCheckpointStatus.committed &&
          prior.wireOutput != null;
      if (replayableCommitted) {
        currentWire = prior.wireOutput!;
        continue;
      }
      // This phase re-executes: every downstream committed checkpoint is now
      // stale and must be re-run, not replayed.
      phaseReran = true;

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
          attempt: (owned?.attemptCount ?? 0) + 1,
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
        attempt: (owned?.attemptCount ?? 0) + 1,
      );

      late Result<Object?, AppFailure> stepResult;
      try {
        final typedInput = phase.decodeInput(currentWire);
        stepResult = await phase.execute(typedInput, runtime);
      } on ZfaContextAbortedException catch (aborted) {
        // The context was cancelled INSIDE the phase execution, past the
        // phase boundary, so the pre-phase guard has already passed. Compensate
        // this pending phase and the committed ones before it, and settle the
        // task aborted with the wrapped failure instead of failing it.
        final abortOutcome = await _compensateReverse(
          task: task,
          checkpointsByIndex: byIndex,
          startFromIndex: index,
          context: context,
          reason: aborted.failure.message,
          terminalStatus: ZfaTaskStatus.aborted,
          attempt: (owned?.attemptCount ?? 0) + 1,
        );
        return abortOutcome.fold(
          (_) => Result<O, AppFailure>.err(aborted.failure),
          (compensationFailure) =>
              Result<O, AppFailure>.err(compensationFailure),
        );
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
        return _settlePhaseFailure(
          task: task,
          owned: owned,
          checkpointsByIndex: byIndex,
          phaseIndex: index,
          runtime: runtime,
          failure: stepResult.errorOrNull!,
          context: context,
        );
      }

      // The output codec is a boundary too: a throw from it settles the phase
      // through the same retry/compensation path as a throwing execute.
      Result<Map<String, Object?>, AppFailure> encoded;
      try {
        encoded = Result<Map<String, Object?>, AppFailure>.ok(
          phase.encodeOutput(stepResult.valueOrNull),
        );
      } on ZfaContextAbortedException catch (aborted) {
        // The codec aborted mid-phase: the phase checkpoint is still pending,
        // so compensate it and the committed phases before it and settle
        // aborted with the wrapped failure (see the execute path above).
        final abortOutcome = await _compensateReverse(
          task: task,
          checkpointsByIndex: byIndex,
          startFromIndex: index,
          context: context,
          reason: aborted.failure.message,
          terminalStatus: ZfaTaskStatus.aborted,
          attempt: (owned?.attemptCount ?? 0) + 1,
        );
        return abortOutcome.fold(
          (_) => Result<O, AppFailure>.err(aborted.failure),
          (compensationFailure) =>
              Result<O, AppFailure>.err(compensationFailure),
        );
      } on AppFailure catch (failure) {
        encoded = Result<Map<String, Object?>, AppFailure>.err(failure);
      } on Object catch (error) {
        encoded = Result<Map<String, Object?>, AppFailure>.err(
          UnexpectedFailure.fromTrusted(
            message: 'Phase "${phase.name}" encodeOutput threw: $error',
            traceId: context.traceId,
            isRetryable: false,
          ),
        );
      }
      if (encoded.isErr) {
        return _settlePhaseFailure(
          task: task,
          owned: owned,
          checkpointsByIndex: byIndex,
          phaseIndex: index,
          runtime: runtime,
          failure: encoded.errorOrNull!,
          context: context,
        );
      }
      final nextWire = encoded.valueOrNull!;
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
    return _decodeFinalOutput(task, currentWire);
  }

  /// The cadence at which a parent's lease is renewed while one of its
  /// children runs: a third of [leaseDuration], so at least two renewals land
  /// inside every lease window, clamped to [minLeaseRenewalInterval].
  @visibleForTesting
  static Duration childLeaseRenewalInterval(Duration leaseDuration) {
    final third = Duration(microseconds: leaseDuration.inMicroseconds ~/ 3);
    return third < minLeaseRenewalInterval ? minLeaseRenewalInterval : third;
  }

  /// The floor of every lease-renewal cadence: a degenerate (zero or tiny)
  /// lease must not turn the renewal loop into a busy timer.
  @visibleForTesting
  static const Duration minLeaseRenewalInterval = Duration(milliseconds: 10);

  /// The cadence [ZfaPhaseRuntime.withLeaseRenewal] renews at by default: half
  /// of [leaseDuration], so a renewal lands inside every lease window, clamped
  /// to [minLeaseRenewalInterval].
  @visibleForTesting
  static Duration phaseLeaseRenewalInterval(Duration leaseDuration) {
    final half = Duration(microseconds: leaseDuration.inMicroseconds ~/ 2);
    return half < minLeaseRenewalInterval ? minLeaseRenewalInterval : half;
  }
}

/// The coalescing key of a paused recovery sweep in [ZfaTaskRunner].
enum _PausedSweep { all, due }

/// One drive an offline pause skipped, re-run when the link returns.
final class _PausedDrive {
  const _PausedDrive({required this.context, required this.flush});

  /// The context the skipped drive ran under: a drive whose context was
  /// cancelled while offline is dropped on reconnection.
  final ZfaContext context;

  final Future<void> Function() flush;
}
