part of 'zfa_task_runner.dart';

abstract interface class ZfaPhaseRuntime {
  ZfaContext get context;
  String get taskId;
  String get phaseName;

  String idempotencyKey([String? suffix]);

  /// Extends this task's lease, so a phase that outlives
  /// [ZfaTaskRunner.leaseDuration] keeps its ownership instead of letting the
  /// next runner acquire the task mid-phase.
  ///
  /// Returns `false` when the lease is already lost (the task is terminal or
  /// another owner holds it): the phase's side effects are then unrecordable
  /// and the runner stops instead of writing a fenced checkpoint.
  Future<bool> renewLease();

  Future<T> memoize<T>({
    required String key,
    required Map<String, Object?> Function(T value) toWire,
    required T Function(Map<String, Object?> wire) fromWire,
    required Future<T> Function() compute,
  });

  /// Runs (or resumes) a child task of this task at the deterministic id
  /// `'$taskId/$childKey'`.
  ///
  /// The child is a full durable task: it leases its own record, checkpoints
  /// its own phases and replays a completed answer, so re-running a fan-out
  /// phase after a crash does not re-run a child that already committed.
  ///
  /// This task's lease is renewed for the WHOLE child run, not only before it:
  /// a child that outlives one lease cannot hand the parent to another owner
  /// mid-fan-out. If a renewal fails the child's answer is reported as a
  /// superseded lease, because it can no longer be recorded on this task.
  ///
  /// [build] receives the parent id and the child key the child MUST carry as
  /// its `parentId`/`childKey`; a child built at any other id is refused with
  /// `child_task_id_mismatch`, because a non-deterministic id would run the
  /// same work twice on resume.
  ///
  /// The parent's lease is renewed before the child runs: a fan-out of N
  /// children outlives one lease, and a lapsed lease would let another owner
  /// take the parent mid-fan-out. A lost lease is a `ConflictFailure`.
  ///
  /// A child parked by its own retry is never run before its due instant, and
  /// reports a retryable `child_task_waiting` failure instead: the child owns
  /// its retry budget, so the phase loop parks the parent until then rather
  /// than compensating a parent whose child is still scheduled to run.
  Future<Result<O, AppFailure>> childTask<I, O>({
    required String childKey,
    required ZfaTask<I, O> Function(String parentId, String childKey) build,
  });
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
  final Duration leaseDuration;
  final Future<bool> Function(int newLeaseExpiresAtMillis) renewLeaseAt;
  final ZfaTaskRunner runner;

  /// The due instant of a child this phase left parked, or `null`.
  ///
  /// [childTask] sets it when the child it refused to run (still waiting for
  /// its retry) or just ran (parked by its own retry) sits in
  /// [ZfaTaskStatus.waiting]: the child owns its retry schedule, so the phase
  /// loop parks this task until that instant instead of compensating it.
  int? get parkedChildDueMillis => _parkedChildDueMillis;
  int? _parkedChildDueMillis;

  _BoundPhaseRuntime({
    required this.context,
    required this.taskId,
    required this.taskName,
    required this.taskVersion,
    required this.phaseName,
    required this.memo,
    required this.leaseDuration,
    required this.renewLeaseAt,
    required this.runner,
  });

  @override
  Future<bool> renewLease() =>
      renewLeaseAt(context.clock.nowMillis + leaseDuration.inMilliseconds);

  @override
  Future<Result<O, AppFailure>> childTask<I, O>({
    required String childKey,
    required ZfaTask<I, O> Function(String parentId, String childKey) build,
  }) async {
    // Renewed before the child runs: a fan-out of N children outlives one
    // lease, and a lapsed lease would let another owner take the parent
    // between two children.
    if (!await renewLease()) {
      return Result<O, AppFailure>.err(
        runner._leaseSuperseded(taskId, context),
      );
    }
    final child = build(taskId, childKey);
    final expectedId = '$taskId/$childKey';
    if (child.taskId != expectedId) {
      return Result<O, AppFailure>.err(
        UnexpectedFailure.fromTrusted(
          code: 'child_task_id_mismatch',
          isRetryable: false,
          traceId: context.traceId,
          message:
              'Child task for key "$childKey" was built at "${child.taskId}" '
              'instead of "$expectedId" '
              '--> fix: build the child with parentId: "$taskId" and '
              'childKey: "$childKey", so a resumed parent replays it.',
        ),
      );
    }
    // A child parked by its own retry owns its schedule: running it again
    // before its due instant would defeat the backoff. The parent reports the
    // wait instead, and the phase loop parks itself until then.
    final parkedChild = await runner.storage.loadTask(expectedId);
    final parkedChildDueMillis = parkedChild?.nextAttemptAtMillis;
    if (parkedChild != null &&
        parkedChild.status == ZfaTaskStatus.waiting &&
        parkedChildDueMillis != null &&
        parkedChildDueMillis > context.clock.nowMillis) {
      return _parkedChildFailure(expectedId, parkedChildDueMillis);
    }
    // ... and kept renewed WHILE the child runs: one child can outlive a
    // lease too, and the renewal above covers only the gap between children.
    // A failed renewal means another owner took the parent, so the child's
    // answer is no longer recordable and is reported as a superseded lease.
    var parentLeaseLost = false;
    final renewalStop = Completer<void>();
    Timer? renewalTimer;
    // The renewal cadence runs on the WALL clock, never on `context.clock`:
    // the context is also the child's time source, and a virtual clock's
    // `sleep` advances simulated time, so renewing through it would leap the
    // child's deadlines and due comparisons forward. The wait is cancellable:
    // `finally` completes [renewalStop] and cancels the pending timer, so no
    // renewal closure outlives the child. A renewal that throws is treated as
    // a lost lease instead of escaping as an unhandled async error.
    Future<void> renewWhileChildRuns() async {
      final interval = ZfaTaskRunner.childLeaseRenewalInterval(leaseDuration);
      while (!renewalStop.isCompleted) {
        final tick = Completer<void>();
        renewalTimer = Timer(interval, () {
          if (!tick.isCompleted) tick.complete();
        });
        await Future.any<void>(<Future<void>>[tick.future, renewalStop.future]);
        renewalTimer?.cancel();
        if (renewalStop.isCompleted) return;
        try {
          if (!await renewLease()) {
            parentLeaseLost = true;
            return;
          }
        } on Object {
          parentLeaseLost = true;
          return;
        }
      }
    }

    unawaited(renewWhileChildRuns());
    try {
      final childResult = await runner.runOrResume(child, context);
      if (parentLeaseLost) {
        return Result<O, AppFailure>.err(
          runner._leaseSuperseded(taskId, context),
        );
      }
      if (childResult.isErr) {
        // The child answered a retryable failure and parked itself: remember
        // the wait so the loop suspends this task instead of failing it.
        final settledChild = await runner.storage.loadTask(expectedId);
        if (settledChild != null &&
            settledChild.status == ZfaTaskStatus.waiting) {
          _parkedChildDueMillis =
              settledChild.nextAttemptAtMillis ?? context.clock.nowMillis;
        }
      }
      return childResult;
    } finally {
      if (!renewalStop.isCompleted) renewalStop.complete();
      renewalTimer?.cancel();
    }
  }

  /// The report of a child parked until [dueMillis], with the wait recorded
  /// for the phase loop.
  Result<O, AppFailure> _parkedChildFailure<O>(String childId, int dueMillis) {
    _parkedChildDueMillis = dueMillis;
    return Result<O, AppFailure>.err(
      ConflictFailure.fromTrusted(
        code: 'child_task_waiting',
        isRetryable: true,
        traceId: context.traceId,
        message:
            'Child task "$childId" is parked until $dueMillis millis '
            '--> fix: let its retry run at that instant; the parent resumes '
            'then instead of compensating a child that is still scheduled.',
      ),
    );
  }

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
