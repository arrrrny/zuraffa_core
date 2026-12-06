import 'zfa_task_checkpoint.dart';

/// Single-owner persistence seam for durable task records and phase checkpoints.
abstract interface class ZfaTaskStorage {
  Future<void> upsertTask(ZfaTaskRecord record);
  Future<ZfaTaskRecord?> loadTask(String taskId);
  Future<void> updateTaskStatus(String taskId, ZfaTaskStatus status);
  Future<List<ZfaTaskRecord>> listIncompleteTasks();
  Future<void> saveCheckpoint(ZfaTaskCheckpoint checkpoint);
  Future<List<ZfaTaskCheckpoint>> loadCheckpoints(String taskId);
  Future<void> compactCompletedBefore(int maxRetainedCompleted);
}

/// In-memory implementation for proofs and tests.
final class InMemoryTaskStorage implements ZfaTaskStorage {
  final Map<String, ZfaTaskRecord> _tasks = <String, ZfaTaskRecord>{};
  final List<String> _terminalOrder = <String>[];
  final Map<String, List<ZfaTaskCheckpoint>> _checkpoints =
      <String, List<ZfaTaskCheckpoint>>{};

  static bool _isTerminal(ZfaTaskStatus status) =>
      status == ZfaTaskStatus.completed ||
      status == ZfaTaskStatus.failed ||
      status == ZfaTaskStatus.aborted;

  @override
  Future<void> upsertTask(ZfaTaskRecord record) async {
    _tasks[record.taskId] = record;
    if (_isTerminal(record.status)) {
      _terminalOrder.remove(record.taskId);
      _terminalOrder.add(record.taskId);
    }
  }

  @override
  Future<ZfaTaskRecord?> loadTask(String taskId) async => _tasks[taskId];

  @override
  Future<void> updateTaskStatus(String taskId, ZfaTaskStatus status) async {
    final existing = _tasks[taskId];
    if (existing == null) return;
    _tasks[taskId] = existing.copyWith(status: status);
    if (_isTerminal(status)) {
      _terminalOrder.remove(taskId);
      _terminalOrder.add(taskId);
    }
  }

  @override
  Future<List<ZfaTaskRecord>> listIncompleteTasks() async => _tasks.values
      .where((task) => !_isTerminal(task.status))
      .toList(growable: false);

  @override
  Future<void> saveCheckpoint(ZfaTaskCheckpoint checkpoint) async {
    final list = _checkpoints.putIfAbsent(
      checkpoint.taskId,
      () => <ZfaTaskCheckpoint>[],
    );
    final index = list.indexWhere(
      (candidate) => candidate.phaseName == checkpoint.phaseName,
    );
    if (index >= 0) {
      list[index] = checkpoint;
    } else {
      list.add(checkpoint);
    }
  }

  @override
  Future<List<ZfaTaskCheckpoint>> loadCheckpoints(String taskId) async =>
      List<ZfaTaskCheckpoint>.unmodifiable(
        _checkpoints[taskId] ?? const <ZfaTaskCheckpoint>[],
      );

  @override
  Future<void> compactCompletedBefore(int maxRetainedCompleted) async {
    final keepCount = maxRetainedCompleted < 0 ? 0 : maxRetainedCompleted;
    // A POSITIVE guard on `keepCount + 1`, not an early return at
    // `length <= keepCount`: at that boundary the `<` mutant of the early return
    // is observationally identical (a zero-width eviction is a no-op), so no
    // test could ever kill it (ZFC-017). Here every mutant has an input that
    // shows it — `>` skips a single-record eviction, `==` skips a multi-record
    // one, and `keepCount - 1` throws on a sublist of negative width.
    if (_terminalOrder.length >= keepCount + 1) {
      final evictCount = _terminalOrder.length - keepCount;
      final toEvict = _terminalOrder.sublist(0, evictCount);
      for (final taskId in toEvict) {
        _tasks.remove(taskId);
        _checkpoints.remove(taskId);
      }
      _terminalOrder.removeRange(0, evictCount);
    }
  }
}
