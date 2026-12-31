import '../profile/zfa_profile_scope.dart';
import 'zfa_task_checkpoint.dart';

/// Single-owner persistence seam for durable task records and phase checkpoints.
///
/// Ownership is a **lease**, exactly as [ZfaIdempotencyStorage] models it:
/// [tryAcquire] installs `(ownerId, leaseExpiresAtMillis)` atomically, and every
/// write that advances a task's progress ([updateTaskStatus], [saveCheckpoint])
/// is **owner-fenced** — it lands only while the stored record still names the
/// calling owner. A superseded worker therefore cannot overwrite the new
/// owner's progress: its write reports `false` and the runner converts that into
/// a typed [ConflictFailure] instead of duplicating side effects.
abstract interface class ZfaTaskStorage {
  /// Unfenced bootstrap write: seeds a record (fixtures, migration) without
  /// taking the lease. The runtime path acquires ownership through
  /// [tryAcquire] instead.
  Future<void> upsertTask(ZfaTaskRecord record);

  /// Loads the record for [taskId], or `null` if unseen.
  Future<ZfaTaskRecord?> loadTask(String taskId);

  /// Atomically acquires the lease for [candidate] at [nowMillis].
  ///
  /// Must return `true` only when:
  /// 1. No record exists for `candidate.taskId` (the candidate is stored
  ///    as-is), OR
  /// 2. The existing record is **not completed** AND one of:
  ///    - it already belongs to `candidate.ownerId` (re-entrant: the same runner
  ///      may resume its own task inside its own live lease);
  ///    - its lease has expired — `existing.leaseExpiresAtMillis <= nowMillis`,
  ///      the same strict `>` active check the idempotency store uses (an active
  ///      lease satisfies `leaseExpiresAtMillis > nowMillis`);
  ///    - it is **parked** in [ZfaTaskStatus.compensationFailed], a resumable
  ///      state that holds no live owner.
  ///
  /// A completed record is never acquirable: its answer is replayed from its
  /// committed final checkpoint.
  ///
  /// It also refuses, even when the lease would otherwise allow it:
  /// - a **non-due** `waiting` record (`nextAttemptAtMillis > nowMillis`) —
  ///   stealing it early would defeat the retry backoff; this atomic re-read
  ///   closes the loadTask-to-tryAcquire TOCTOU (issue #680);
  /// - a record that is `aborting` or `compensationFailed` when [candidate]
  ///   would be written as `running` — a parked record is never downgraded by
  ///   a stale candidate (issue #680). The recovery path's `aborting` candidate
  ///   over a `compensationFailed` park stays allowed.
  ///
  /// On success the stored record takes the candidate's `ownerId`,
  /// `leaseExpiresAtMillis` and `status`, and keeps its own `taskName`,
  /// `taskVersion` and `initialWireInput` when it already exists.
  Future<bool> tryAcquire(ZfaTaskRecord candidate, {required int nowMillis});

  /// Extends the lease to [newLeaseExpiresAtMillis] iff the record is
  /// non-terminal and still owned by [ownerId].
  Future<bool> renewLease({
    required String taskId,
    required String ownerId,
    required int newLeaseExpiresAtMillis,
  });

  /// Owner-fenced status write: returns `false` when [taskId] is not owned by
  /// [ownerId] (or does not exist), leaving the stored status untouched.
  Future<bool> updateTaskStatus(
    String taskId,
    ZfaTaskStatus status, {
    required String ownerId,
  });

  Future<List<ZfaTaskRecord>> listIncompleteTasks();

  /// The tasks parked in [ZfaTaskStatus.waiting] whose
  /// [ZfaTaskRecord.nextAttemptAtMillis] is at or before [nowMillis], oldest
  /// due instant first (ties by `taskId`).
  ///
  /// The due-read half of the retry schedule, mirroring
  /// `ZfaOutboxStorage.readDue`: `ZfaTaskRunner.resumeDue` reads exactly this
  /// list, so a backend that scans the whole store here costs every resume.
  Future<List<ZfaTaskRecord>> listDueTasks(int nowMillis);

  /// Owner-fenced attempt write: records the failed attempt on [taskId].
  ///
  /// Stores [attemptCount], [lastFailure] and [updatedAtMillis] on the record.
  /// With a non-null [nextAttemptAtMillis] the task is parked for a retry: it
  /// moves to [ZfaTaskStatus.waiting], the instant is stored, and its lease is
  /// released (0) — a task that is not running is not owned, so a due retry is
  /// never gated on the failed owner's lease. With a null instant the attempt
  /// is recorded on the task as it stands, status and lease untouched: that is
  /// the terminal path, about to be compensated.
  ///
  /// Returns `false` when [taskId] is unknown or not owned by [ownerId],
  /// leaving the stored record untouched.
  Future<bool> recordAttempt({
    required String taskId,
    required String ownerId,
    required int attemptCount,
    required int? nextAttemptAtMillis,
    required Map<String, Object?> lastFailure,
    required int updatedAtMillis,
  });

  /// Owner-fenced checkpoint write: returns `false` when [checkpoint]'s task is
  /// not owned by [ownerId], so a stale worker's checkpoint never lands.
  Future<bool> saveCheckpoint(
    ZfaTaskCheckpoint checkpoint, {
    required String ownerId,
  });

  Future<List<ZfaTaskCheckpoint>> loadCheckpoints(String taskId);
  Future<void> compactCompletedBefore(int maxRetainedCompleted);
}

/// In-memory implementation for proofs and tests.
///
/// Partitioned by [ZfaProfileScope] (issue #345): every namespace has its own
/// records, terminal order and checkpoints, and [forProfile] hands out a
/// handle on another namespace over the same backend.
final class InMemoryTaskStorage
    implements ZfaTaskStorage, ZfaProfileScoped<ZfaTaskStorage> {
  InMemoryTaskStorage({this._profileScope = ZfaProfileScope.root})
    : _states = <ZfaProfileScope, _TaskState>{},
      _handles = <ZfaProfileScope, InMemoryTaskStorage>{} {
    _handles[_profileScope] = this;
  }

  InMemoryTaskStorage._(this._states, this._profileScope, this._handles) {
    _handles[_profileScope] = this;
  }

  final Map<ZfaProfileScope, _TaskState> _states;

  /// Every handle of this storage family, root included: one scope is one
  /// storage instance whichever handle resolves it, so `forProfile(s)` and
  /// `forProfile(other).forProfile(s)` answer the same instance over the same
  /// data (issue #675).
  final Map<ZfaProfileScope, InMemoryTaskStorage> _handles;

  final ZfaProfileScope _profileScope;

  @override
  ZfaProfileScope get profileScope => _profileScope;

  @override
  ZfaTaskStorage forProfile(ZfaProfileScope scope) {
    if (scope == _profileScope) return this;
    final cached = _handles[scope];
    if (cached != null) return cached;
    return InMemoryTaskStorage._(_states, scope, _handles);
  }

  _TaskState get _state => _states.putIfAbsent(_profileScope, _TaskState.new);

  Map<String, ZfaTaskRecord> get _tasks => _state.tasks;
  List<String> get _terminalOrder => _state.terminalOrder;
  Map<String, List<ZfaTaskCheckpoint>> get _checkpoints => _state.checkpoints;

  static bool _isTerminal(ZfaTaskStatus status) =>
      status == ZfaTaskStatus.completed ||
      status == ZfaTaskStatus.failed ||
      status == ZfaTaskStatus.aborted;

  @override
  Future<void> upsertTask(ZfaTaskRecord record) async {
    _tasks[record.taskId] = record;
    // A non-terminal record must not stay in the terminal order: a later
    // compaction would evict a live task's checkpoints and row. Terminal
    // statuses re-append so the order stays "most recently terminal first".
    _terminalOrder.remove(record.taskId);
    if (_isTerminal(record.status)) {
      _terminalOrder.add(record.taskId);
    }
  }

  @override
  Future<ZfaTaskRecord?> loadTask(String taskId) async => _tasks[taskId];

  @override
  Future<bool> tryAcquire(
    ZfaTaskRecord candidate, {
    required int nowMillis,
  }) async {
    final existing = _tasks[candidate.taskId];
    if (existing == null) {
      _tasks[candidate.taskId] = candidate;
      return true;
    }

    // A completed task is final: its answer is replayed from its committed
    // final checkpoint, never re-owned and never re-run.
    if (existing.status == ZfaTaskStatus.completed) return false;

    // A non-due waiting task is not acquireable: stealing it early would run
    // the task before its retry schedule allows and defeat the backoff. This
    // is the atomic re-read that closes the loadTask-to-tryAcquire TOCTOU —
    // the caller may have loaded the task as due, but this fresh record
    // decides (issue #680).
    if (existing.status == ZfaTaskStatus.waiting &&
        (existing.nextAttemptAtMillis ?? 0) > nowMillis) {
      return false;
    }

    // A parked/aborting record is never downgraded by a stale candidate that
    // loaded before the cancellation: `aborting` is never overwritten back to
    // `running`, and neither is a `compensationFailed` park run forward from.
    // The lease manager's own recovery path carries an `aborting` candidate
    // over a compensationFailed park — the intended forward conversion — and
    // stays allowed because its candidate is not `running` (issue #680).
    final freshParked =
        existing.status == ZfaTaskStatus.aborting ||
        existing.status == ZfaTaskStatus.compensationFailed;
    if (freshParked && candidate.status == ZfaTaskStatus.running) return false;

    // Re-entrant for the owner that already holds the lease, so one runner can
    // resume its own task — a retry after a failed phase — without waiting out
    // its own lease. A DIFFERENT owner still needs the lease to lapse (strict
    // `>`: an active lease is `leaseExpiresAtMillis > nowMillis`).
    final sameOwner = existing.ownerId == candidate.ownerId;
    final leaseExpired = existing.leaseExpiresAtMillis <= nowMillis;
    // A compensationFailed park holds no live owner: the previous owner gave up
    // after a failed compensation, so the next owner may resume it at once.
    // The acquisition installs the candidate's status, so two racing resumers
    // cannot both win — the loser sees a live lease and is refused.
    final parkedForRecovery =
        existing.status == ZfaTaskStatus.compensationFailed;
    if (!sameOwner && !leaseExpired && !parkedForRecovery) return false;

    _tasks[candidate.taskId] = existing.copyWith(
      ownerId: candidate.ownerId,
      leaseExpiresAtMillis: candidate.leaseExpiresAtMillis,
      status: candidate.status,
      // The wait is over the moment a runner owns the task again: keeping the
      // instant would leave an acquired task looking parked to listDueTasks
      // if it ever returned to waiting without a new attempt write.
      nextAttemptAtMillis: null,
    );
    // A resurrected record (failed/aborted re-acquired as running) is live
    // again: it must leave the terminal order, or a later compaction evicts it
    // and its checkpoints while this owner is still running it.
    if (!_isTerminal(candidate.status)) {
      _terminalOrder.remove(candidate.taskId);
    }
    return true;
  }

  @override
  Future<bool> renewLease({
    required String taskId,
    required String ownerId,
    required int newLeaseExpiresAtMillis,
  }) async {
    final existing = _tasks[taskId];
    if (existing == null ||
        _isTerminal(existing.status) ||
        existing.ownerId != ownerId) {
      return false;
    }

    _tasks[taskId] = existing.copyWith(
      leaseExpiresAtMillis: newLeaseExpiresAtMillis,
    );
    return true;
  }

  @override
  Future<bool> updateTaskStatus(
    String taskId,
    ZfaTaskStatus status, {
    required String ownerId,
  }) async {
    final existing = _tasks[taskId];
    if (existing == null || existing.ownerId != ownerId) return false;
    _tasks[taskId] = existing.copyWith(status: status);
    // Any non-terminal transition (e.g. into `aborting` before a terminal
    // settle) leaves the terminal order, or compaction would evict the task
    // while it is still live.
    _terminalOrder.remove(taskId);
    if (_isTerminal(status)) {
      _terminalOrder.add(taskId);
    }
    return true;
  }

  @override
  Future<List<ZfaTaskRecord>> listIncompleteTasks() async => _tasks.values
      .where((task) => !_isTerminal(task.status))
      .toList(growable: false);

  @override
  Future<List<ZfaTaskRecord>> listDueTasks(int nowMillis) async {
    final due =
        _tasks.values
            .where((task) {
              if (task.status != ZfaTaskStatus.waiting) return false;
              final next = task.nextAttemptAtMillis;
              return next != null && next <= nowMillis;
            })
            .toList(growable: false)
          ..sort((a, b) {
            final byDue = a.nextAttemptAtMillis!.compareTo(
              b.nextAttemptAtMillis!,
            );
            return byDue != 0 ? byDue : a.taskId.compareTo(b.taskId);
          });
    return List<ZfaTaskRecord>.unmodifiable(due);
  }

  @override
  Future<bool> recordAttempt({
    required String taskId,
    required String ownerId,
    required int attemptCount,
    required int? nextAttemptAtMillis,
    required Map<String, Object?> lastFailure,
    required int updatedAtMillis,
  }) async {
    final existing = _tasks[taskId];
    if (existing == null || existing.ownerId != ownerId) return false;
    final parked = nextAttemptAtMillis != null;
    _tasks[taskId] = existing.copyWith(
      attemptCount: attemptCount,
      nextAttemptAtMillis: nextAttemptAtMillis,
      lastFailure: lastFailure,
      updatedAtMillis: updatedAtMillis,
      status: parked ? ZfaTaskStatus.waiting : existing.status,
      leaseExpiresAtMillis: parked ? 0 : existing.leaseExpiresAtMillis,
    );
    return true;
  }

  @override
  Future<bool> saveCheckpoint(
    ZfaTaskCheckpoint checkpoint, {
    required String ownerId,
  }) async {
    final task = _tasks[checkpoint.taskId];
    if (task == null || task.ownerId != ownerId) return false;
    final list = _checkpoints.putIfAbsent(
      checkpoint.taskId,
      () => <ZfaTaskCheckpoint>[],
    );
    final index = list.indexWhere(
      (candidate) => candidate.phaseIndex == checkpoint.phaseIndex,
    );
    if (index >= 0) {
      list[index] = checkpoint;
    } else {
      list.add(checkpoint);
    }
    return true;
  }

  @override
  Future<List<ZfaTaskCheckpoint>> loadCheckpoints(String taskId) async =>
      List<ZfaTaskCheckpoint>.unmodifiable(
        _checkpoints[taskId] ?? const <ZfaTaskCheckpoint>[],
      );

  @override
  Future<void> compactCompletedBefore(int maxRetainedCompleted) async {
    final keepCount = maxRetainedCompleted < 0 ? 0 : maxRetainedCompleted;
    if (_terminalOrder.length <= keepCount) return;
    final evictCount = _terminalOrder.length - keepCount;
    final toEvict = _terminalOrder.sublist(0, evictCount);
    for (final taskId in toEvict) {
      _tasks.remove(taskId);
      _checkpoints.remove(taskId);
    }
    _terminalOrder.removeRange(0, evictCount);
  }
}

/// One profile's records inside an [InMemoryTaskStorage].
final class _TaskState {
  final Map<String, ZfaTaskRecord> tasks = <String, ZfaTaskRecord>{};
  final List<String> terminalOrder = <String>[];
  final Map<String, List<ZfaTaskCheckpoint>> checkpoints =
      <String, List<ZfaTaskCheckpoint>>{};
}

/// The profile namespace of any [ZfaTaskStorage] (issue #345).
///
/// A storage that implements [ZfaProfileScoped] partitions its state by
/// namespace; one that does not is a single root namespace and refuses any
/// other profile instead of silently sharing its records.
extension ZfaTaskStorageProfiles on ZfaTaskStorage {
  /// The namespace this storage is bound to, [ZfaProfileScope.root] when it
  /// does not opt into profiles.
  ZfaProfileScope get profileScope =>
      zfaProfiled<ZfaTaskStorage>(this)?.profileScope ?? ZfaProfileScope.root;

  /// An isolated handle over [scope], or this storage when it does not opt
  /// into profiles.
  ///
  /// Throws an [UnsupportedError] for a non-opting storage asked for a
  /// non-root profile: sharing one record set between two profiles is the
  /// leak this contract exists to prevent.
  ZfaTaskStorage forProfile(ZfaProfileScope scope) {
    final scoped = zfaProfiled<ZfaTaskStorage>(this);
    if (scoped != null) return scoped.forProfile(scope);
    if (scope == ZfaProfileScope.root) return this;
    throw UnsupportedError(
      'ZfaTaskStorage $runtimeType does not support profiles',
    );
  }
}
