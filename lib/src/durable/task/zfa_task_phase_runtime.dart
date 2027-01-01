part of 'zfa_task_runner.dart';

abstract interface class ZfaPhaseRuntime {
  ZfaContext get context;

  /// The current attempt number: the attempts already recorded plus this one.
  int get attempt;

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

  /// Runs [work] while this task's lease is kept renewed, so a phase that
  /// outlives [ZfaTaskRunner.leaseDuration] keeps its ownership instead of
  /// letting the next runner acquire the task mid-phase.
  ///
  /// The cadence is [interval], defaulting to
  /// [ZfaTaskRunner.phaseLeaseRenewalInterval]: half the lease, so a renewal
  /// lands well inside every window. An explicit [interval] is clamped to
  /// [ZfaTaskRunner.minLeaseRenewalInterval], so a degenerate cadence cannot
  /// become a busy timer. The renewal timer is cancelled on every ending —
  /// [work] completing, throwing or answering an error, and the context being
  /// cancelled (which [work] observes and unwinds on).
  ///
  /// A renewal that is refused or throws means the lease is already lost
  /// (another owner holds the task): the answer is then the typed
  /// lease-superseded [ConflictFailure] instead of [work]'s result, which can
  /// no longer be recorded.
  Future<Result<R, AppFailure>> withLeaseRenewal<R>(
    Future<Result<R, AppFailure>> Function() work, {
    Duration? interval,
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

  /// The current attempt number: the attempts already recorded plus this one.
  ///
  /// Equals the `attemptCount` the runner records when this attempt parks, so
  /// a tracker persisting "attempt N, due at T" reads the same [attempt] the
  /// park seam reports.
  @override
  final int attempt;

  /// The due instant of a child this phase left parked, or `null`.
  ///
  /// [childTask] sets it when the child it refused to run (still waiting for
  /// its retry) or just ran (parked by its own retry) sits in
  /// [ZfaTaskStatus.waiting]: the child owns its retry schedule, so the phase
  /// loop parks this task until that instant instead of compensating it.
  int? get parkedChildDueMillis => _parkedChildDueMillis;
  int? _parkedChildDueMillis;

  /// The exact failure [childTask] produced for the current park, or `null`.
  ///
  /// The phase loop parks only when the failure it settles is this error, so a
  /// failure raised after an earlier parked child does not inherit the park
  /// (issue #691).
  Object? get parkedChildError => _parkedChildError;
  Object? _parkedChildError;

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
    required this.attempt,
  });

  @override
  Future<bool> renewLease() =>
      renewLeaseAt(context.clock.nowMillis + leaseDuration.inMilliseconds);

  @override
  Future<Result<O, AppFailure>> childTask<I, O>({
    required String childKey,
    required ZfaTask<I, O> Function(String parentId, String childKey) build,
  }) async {
    // Every child call starts with no park provenance: only THIS call parks
    // if it parks, so a later failure cannot inherit an earlier park
    // (issue #691).
    _parkedChildError = null;
    _parkedChildDueMillis = null;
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
    final renewal = _LeaseRenewal(
      interval: ZfaTaskRunner.childLeaseRenewalInterval(leaseDuration),
      renewLease: renewLease,
    )..start();
    late final Result<O, AppFailure> childResult;
    try {
      childResult = await runner.runOrResume(child, context);
    } finally {
      // Awaited: a renewal already in flight can still refuse after the
      // child finished, and that refusal must be seen before the answer is
      // read as recordable.
      await renewal.stop();
    }
    if (renewal.leaseLost) {
      return Result<O, AppFailure>.err(
        runner._leaseSuperseded(taskId, context),
      );
    }
    if (childResult.isErr) {
      final settledChild = await runner.storage.loadTask(expectedId);
      final childFailure = childResult.errorOrNull;
      // Park only when the child is still waiting AND its error is the
      // retryable one that put it there: a fatal or unrelated child failure
      // must not inherit a park (issue #691).
      if (settledChild != null &&
          settledChild.status == ZfaTaskStatus.waiting &&
          childFailure != null &&
          childFailure.isRetryable) {
        _parkedChildDueMillis =
            settledChild.nextAttemptAtMillis ?? context.clock.nowMillis;
        _parkedChildError = childFailure;
      }
    }
    return childResult;
  }

  @override
  Future<Result<R, AppFailure>> withLeaseRenewal<R>(
    Future<Result<R, AppFailure>> Function() work, {
    Duration? interval,
  }) async {
    final requested =
        interval ?? ZfaTaskRunner.phaseLeaseRenewalInterval(leaseDuration);
    final renewal = _LeaseRenewal(
      // An explicit interval gets the same busy-timer floor as the default.
      interval: requested < ZfaTaskRunner.minLeaseRenewalInterval
          ? ZfaTaskRunner.minLeaseRenewalInterval
          : requested,
      renewLease: renewLease,
    )..start();
    late final Result<R, AppFailure> result;
    try {
      result = await work();
    } finally {
      // Awaited: a renewal already in flight can still refuse after the
      // work finished, and that refusal must be seen before the result is
      // read as recordable.
      await renewal.stop();
    }
    if (renewal.leaseLost) {
      return Result<R, AppFailure>.err(
        runner._leaseSuperseded(taskId, context),
      );
    }
    return result;
  }

  /// The report of a child parked until [dueMillis], with the wait recorded
  /// for the phase loop and the exact failure the loop must park on.
  Result<O, AppFailure> _parkedChildFailure<O>(String childId, int dueMillis) {
    _parkedChildDueMillis = dueMillis;
    final failure = ConflictFailure.fromTrusted(
      code: 'child_task_waiting',
      isRetryable: true,
      traceId: context.traceId,
      message:
          'Child task "$childId" is parked until $dueMillis millis '
          '--> fix: let its retry run at that instant; the parent resumes '
          'then instead of compensating a child that is still scheduled.',
    );
    _parkedChildError = failure;
    return Result<O, AppFailure>.err(failure);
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

/// The lease-renewal loop a phase runs around work that can outlive a lease.
///
/// One timer at a time, and [stop] always cancels the pending one, so no
/// renewal closure outlives the work it guards. The cadence runs on the WALL
/// clock, never on `context.clock`: the context is also the work's time
/// source, and a virtual clock's `sleep` advances simulated time, so renewing
/// through it would leap the work's own deadlines and due comparisons
/// forward. A renewal that throws is treated as a lost lease instead of
/// escaping as an unhandled async error.
final class _LeaseRenewal {
  _LeaseRenewal({required this.interval, required this.renewLease});

  final Duration interval;
  final Future<bool> Function() renewLease;
  final Completer<void> _stop = Completer<void>();
  late final Future<void> _done;
  Timer? _timer;

  /// Whether a renewal was refused or threw: the lease is no longer ours.
  bool leaseLost = false;

  void start() {
    _done = _run();
  }

  Future<void> _run() async {
    while (!_stop.isCompleted) {
      final tick = Completer<void>();
      _timer = Timer(interval, tick.complete);
      await Future.any<void>(<Future<void>>[tick.future, _stop.future]);
      _timer?.cancel();
      if (_stop.isCompleted) return;
      try {
        if (!await renewLease()) {
          leaseLost = true;
          return;
        }
      } on Object {
        leaseLost = true;
        return;
      }
    }
  }

  Future<void> stop() async {
    if (!_stop.isCompleted) _stop.complete();
    _timer?.cancel();
    // Waits out a renewal already in flight: it can still refuse or throw
    // after the work ended, and [leaseLost] is only final once it settles.
    await _done;
  }
}
