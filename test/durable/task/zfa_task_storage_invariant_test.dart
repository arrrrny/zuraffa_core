import 'package:test/test.dart';

import 'package:zuraffa_core/durable.dart';

/// Builds a checkpoint for [taskId] at [phaseIndex] with [phaseName].
ZfaTaskCheckpoint _checkpoint({
  required String taskId,
  required int phaseIndex,
  required String phaseName,
  required ZfaCheckpointStatus status,
  Map<String, Object?>? wireOutput,
}) => ZfaTaskCheckpoint(
  taskId: taskId,
  taskName: 't',
  taskVersion: 1,
  phaseName: phaseName,
  phaseIndex: phaseIndex,
  status: status,
  wireInput: const <String, Object?>{'n': 0},
  wireOutput: wireOutput,
);

void main() {
  group('InMemoryTaskStorage checkpoint/terminal-order invariants', () {
    late InMemoryTaskStorage storage;

    setUp(() => storage = InMemoryTaskStorage());

    test('saveCheckpoint keys by phaseIndex, not phaseName', () async {
      await storage.upsertTask(
        ZfaTaskRecord(
          taskId: 't1',
          taskName: 't',
          taskVersion: 1,
          status: ZfaTaskStatus.running,
          initialWireInput: const <String, Object?>{},
          ownerId: 'o',
          leaseExpiresAtMillis: 1000,
        ),
      );

      // Two phases that share a name but occupy different indices: the
      // storage must keep both, keyed by index.
      expect(
        await storage.saveCheckpoint(
          _checkpoint(
            taskId: 't1',
            phaseIndex: 0,
            phaseName: 'same',
            status: ZfaCheckpointStatus.committed,
            wireOutput: const <String, Object?>{'n': 1},
          ),
          ownerId: 'o',
        ),
        isTrue,
      );
      expect(
        await storage.saveCheckpoint(
          _checkpoint(
            taskId: 't1',
            phaseIndex: 1,
            phaseName: 'same',
            status: ZfaCheckpointStatus.committed,
            wireOutput: const <String, Object?>{'n': 2},
          ),
          ownerId: 'o',
        ),
        isTrue,
      );

      final checkpoints = await storage.loadCheckpoints('t1');
      expect(
        checkpoints.length,
        2,
        reason: 'a checkpoint per phase index, not per phase name',
      );
      final byIndex = {for (final c in checkpoints) c.phaseIndex: c};
      expect(byIndex[0]!.wireOutput, {'n': 1});
      expect(byIndex[1]!.wireOutput, {'n': 2});
    });

    test('re-saving a checkpoint at the same index replaces it', () async {
      await storage.upsertTask(
        ZfaTaskRecord(
          taskId: 't2',
          taskName: 't',
          taskVersion: 1,
          status: ZfaTaskStatus.running,
          initialWireInput: const <String, Object?>{},
          ownerId: 'o',
          leaseExpiresAtMillis: 1000,
        ),
      );

      await storage.saveCheckpoint(
        _checkpoint(
          taskId: 't2',
          phaseIndex: 0,
          phaseName: 'p',
          status: ZfaCheckpointStatus.pending,
        ),
        ownerId: 'o',
      );
      await storage.saveCheckpoint(
        _checkpoint(
          taskId: 't2',
          phaseIndex: 0,
          phaseName: 'p',
          status: ZfaCheckpointStatus.committed,
          wireOutput: const <String, Object?>{'n': 9},
        ),
        ownerId: 'o',
      );

      final checkpoints = await storage.loadCheckpoints('t2');
      expect(checkpoints.length, 1);
      expect(checkpoints.single.status, ZfaCheckpointStatus.committed);
    });

    test('upsertTask re-opening a terminal task drops it from the terminal '
        'order so compaction keeps it', () async {
      await storage.upsertTask(
        ZfaTaskRecord(
          taskId: 'reopen',
          taskName: 't',
          taskVersion: 1,
          status: ZfaTaskStatus.completed,
          initialWireInput: const <String, Object?>{},
          ownerId: 'o',
          leaseExpiresAtMillis: 1000,
        ),
      );
      await storage.upsertTask(
        ZfaTaskRecord(
          taskId: 'other',
          taskName: 't',
          taskVersion: 1,
          status: ZfaTaskStatus.completed,
          initialWireInput: const <String, Object?>{},
          ownerId: 'o',
          leaseExpiresAtMillis: 1000,
        ),
      );

      // Re-open the completed task as running: it is no longer terminal and
      // must survive a compaction that keeps no completed tasks.
      await storage.upsertTask(
        ZfaTaskRecord(
          taskId: 'reopen',
          taskName: 't',
          taskVersion: 1,
          status: ZfaTaskStatus.running,
          initialWireInput: const <String, Object?>{},
          ownerId: 'o',
          leaseExpiresAtMillis: 2000,
        ),
      );

      await storage.compactCompletedBefore(0);

      expect(
        await storage.loadTask('reopen'),
        isNotNull,
        reason:
            'a re-opened (non-terminal) task must not be compacted '
            'away',
      );
      expect(await storage.loadTask('other'), isNull);
    });

    test('updateTaskStatus to a non-terminal status drops it from the '
        'terminal order', () async {
      await storage.upsertTask(
        ZfaTaskRecord(
          taskId: 'aborting',
          taskName: 't',
          taskVersion: 1,
          status: ZfaTaskStatus.completed,
          initialWireInput: const <String, Object?>{},
          ownerId: 'o',
          leaseExpiresAtMillis: 1000,
        ),
      );
      await storage.upsertTask(
        ZfaTaskRecord(
          taskId: 'keep',
          taskName: 't',
          taskVersion: 1,
          status: ZfaTaskStatus.completed,
          initialWireInput: const <String, Object?>{},
          ownerId: 'o',
          leaseExpiresAtMillis: 1000,
        ),
      );

      // The runner moves a task through `aborting` (non-terminal) before a
      // terminal settle; that write must leave the terminal order.
      expect(
        await storage.updateTaskStatus(
          'aborting',
          ZfaTaskStatus.aborting,
          ownerId: 'o',
        ),
        isTrue,
      );

      await storage.compactCompletedBefore(0);

      expect(
        await storage.loadTask('aborting'),
        isNotNull,
        reason:
            'a task moved to a non-terminal status must not be '
            'compacted away',
      );
      expect(await storage.loadTask('keep'), isNull);
    });
  });
}
