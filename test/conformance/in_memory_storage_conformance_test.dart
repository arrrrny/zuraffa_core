import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

void runTaskStorageConformanceSuite(ZfaTaskStorage Function() createStorage) {
  test('upsert/load/status/update and incomplete listing', () async {
    final storage = createStorage();
    final record = ZfaTaskRecord.fromTrusted(
      taskId: 'a@v1#{}',
      taskName: 'a',
      taskVersion: 1,
      status: ZfaTaskStatus.running,
      initialWireInput: <String, Object?>{},
    );
    await storage.upsertTask(record);
    expect(await storage.loadTask(record.taskId), record);
    await storage.updateTaskStatus(record.taskId, ZfaTaskStatus.completed);
    expect(
      (await storage.loadTask(record.taskId))!.status,
      ZfaTaskStatus.completed,
    );
    expect(await storage.listIncompleteTasks(), isEmpty);
  });

  test(
    'checkpoints deduplicate by phaseName and memo checkpoints evict together',
    () async {
      final storage = createStorage();
      for (var i = 0; i < 3; i++) {
        await storage.upsertTask(
          ZfaTaskRecord.fromTrusted(
            taskId: 't$i',
            taskName: 't',
            taskVersion: 1,
            status: ZfaTaskStatus.completed,
            initialWireInput: const <String, Object?>{},
          ),
        );
        await storage.saveCheckpoint(
          ZfaTaskCheckpoint.fromTrusted(
            taskId: 't$i',
            taskName: 't',
            taskVersion: 1,
            phaseName: 'phase',
            phaseIndex: 0,
            status: ZfaCheckpointStatus.committed,
            wireInput: const <String, Object?>{},
            wireOutput: <String, Object?>{'i': i},
          ),
        );
      }
      await storage.compactCompletedBefore(1);
      expect(await storage.loadTask('t0'), isNull);
      expect(await storage.loadTask('t1'), isNull);
      expect(await storage.loadCheckpoints('t0'), isEmpty);
      expect(await storage.loadCheckpoints('t2'), hasLength(1));
    },
  );
}

void main() {
  runTaskStorageConformanceSuite(InMemoryTaskStorage.new);
}
