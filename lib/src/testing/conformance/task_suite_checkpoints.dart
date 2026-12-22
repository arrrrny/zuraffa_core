part of 'task_suite.dart';

/// Registers the task suite's CHECKPOINT tests: phase checkpoints keyed by
/// `(taskId, phaseName)` with no duplicates, and terminal-task compaction
/// that evicts old records and their checkpoints without rewriting survivors.
///
/// Registration only: the assertions live in the tests, so the same callbacks
/// serve any runner. Split from [runTaskStorageConformanceSuite] so this
/// phase's mutant mass stays inside a mutation shard's ideal slice.
void _registerTaskCheckpointTests<B>({
  required ZfaConformanceHarness harness,
  required Future<B> Function() createBackingStore,
  required Future<ZfaTaskStorage> Function(B backingStore) openHandle,
}) {
  harness.test('saves and updates phase checkpoints by (taskId, phaseName) without duplicates', () async {
    final store = await createBackingStore();
    final storage = await openHandle(store);
    const taskId = 'FulfillOrder:ord42';

    await storage.upsertTask(
      ZfaTaskRecord.fromTrusted(
        attemptCount: 0,
        createdAtMillis: 0,
        updatedAtMillis: 0,
        taskId: taskId,
        taskName: 'FulfillOrder',
        taskVersion: 2,
        status: ZfaTaskStatus.running,
        initialWireInput: const <String, Object?>{'orderId': 'ord42'},
        ownerId: _suiteOwner,
        leaseExpiresAtMillis: 0,
      ),
    );

    // Save pending checkpoint before acting.
    final pendingCheckpoint = ZfaTaskCheckpoint.fromTrusted(
      taskId: taskId,
      taskName: 'FulfillOrder',
      taskVersion: 2,
      phaseName: 'reserve_inventory',
      phaseIndex: 0,
      status: ZfaCheckpointStatus.pending,
      wireInput: const <String, Object?>{'orderId': 'ord42'},
      traceId: 'trace42',
    );
    await storage.saveCheckpoint(pendingCheckpoint, ownerId: _suiteOwner);

    final pendingList = await storage.loadCheckpoints(taskId);
    // The whole checkpoint round-trips: phaseIndex, taskVersion, taskName
    // and wireInput are as much a part of the stored record as the status.
    harness.expectEqual(
      pendingList.single,
      pendingCheckpoint,
      reason: 'saves and updates phase checkpoints by (taskId, phaseName) without duplicates: pendingList.single',
    );

    // Update same phase to committed with wireOutput.
    final committedCheckpoint = ZfaTaskCheckpoint.fromTrusted(
      taskId: taskId,
      taskName: 'FulfillOrder',
      taskVersion: 2,
      phaseName: 'reserve_inventory',
      phaseIndex: 0,
      status: ZfaCheckpointStatus.committed,
      wireInput: const <String, Object?>{'orderId': 'ord42'},
      wireOutput: const <String, Object?>{'reservationId': 'res42'},
      traceId: 'trace42',
    );
    await storage.saveCheckpoint(committedCheckpoint, ownerId: _suiteOwner);

    // Save second phase checkpoint.
    final paymentCheckpoint = ZfaTaskCheckpoint.fromTrusted(
      taskId: taskId,
      taskName: 'FulfillOrder',
      taskVersion: 2,
      phaseName: 'capture_payment',
      phaseIndex: 1,
      status: ZfaCheckpointStatus.committed,
      wireInput: const <String, Object?>{'reservationId': 'res42'},
      wireOutput: const <String, Object?>{'receiptId': 'rcpt42'},
      traceId: 'trace42',
    );
    await storage.saveCheckpoint(paymentCheckpoint, ownerId: _suiteOwner);

    final checkpoints = await storage.loadCheckpoints(taskId);
    final byPhase = <String, ZfaTaskCheckpoint>{
      for (final cp in checkpoints) cp.phaseName: cp,
    };
    harness.expectEqual(
      byPhase['reserve_inventory']!.status,
      ZfaCheckpointStatus.committed,
      reason: 'saving a phase again replaces its pending checkpoint',
    );
    harness.expectEqual(
      byPhase['reserve_inventory']!.wireOutput,
      const <String, Object?>{'reservationId': 'res42'},
    );
    harness.expectEqual(
      byPhase['capture_payment']!.wireOutput,
      const <String, Object?>{'receiptId': 'rcpt42'},
    );
    // Each stored phase is EXACTLY the last checkpoint written for it —
    // the re-save replaced the pending record rather than merging into it
    // or leaving a second entry behind.
    harness.expectEqual(
      byPhase['reserve_inventory'],
      committedCheckpoint,
      reason: "saves and updates phase checkpoints by (taskId, phaseName) without duplicates: byPhase['reserve_inventory']",
    );
    harness.expectEqual(
      byPhase['capture_payment'],
      paymentCheckpoint,
      reason: "saves and updates phase checkpoints by (taskId, phaseName) without duplicates: byPhase['capture_payment']",
    );
  });

  harness.test('compactCompletedBefore evicts oldest terminal tasks and checkpoints while retaining recent and incomplete tasks', () async {
    final store = await createBackingStore();
    final storage = await openHandle(store);

    Future<void> seedTerminal(String id, ZfaTaskStatus terminalStatus) async {
      await storage.upsertTask(
        ZfaTaskRecord.fromTrusted(
          attemptCount: 0,
          createdAtMillis: 0,
          updatedAtMillis: 0,
          taskId: id,
          taskName: 'BatchJob',
          taskVersion: 1,
          status: ZfaTaskStatus.running,
          initialWireInput: <String, Object?>{'id': id},
          ownerId: _suiteOwner,
          leaseExpiresAtMillis: 0,
        ),
      );
      await storage.saveCheckpoint(
        ZfaTaskCheckpoint.fromTrusted(
          taskId: id,
          taskName: 'BatchJob',
          taskVersion: 1,
          phaseName: 'step_1',
          phaseIndex: 0,
          status: ZfaCheckpointStatus.committed,
          wireInput: <String, Object?>{'id': id},
          wireOutput: const <String, Object?>{'done': true},
        ),
        ownerId: _suiteOwner,
      );
      await storage.updateTaskStatus(id, terminalStatus, ownerId: _suiteOwner);
    }

    await seedTerminal('job1', ZfaTaskStatus.completed);
    await seedTerminal('job2', ZfaTaskStatus.failed);
    await seedTerminal('job3', ZfaTaskStatus.aborted);

    // Active running task must never be evicted.
    await storage.upsertTask(
      ZfaTaskRecord.fromTrusted(
        attemptCount: 0,
        createdAtMillis: 0,
        updatedAtMillis: 0,
        taskId: 'jobrunning',
        taskName: 'BatchJob',
        taskVersion: 1,
        status: ZfaTaskStatus.running,
        initialWireInput: const <String, Object?>{'id': 'jobrunning'},
        ownerId: _suiteOwner,
        leaseExpiresAtMillis: 0,
      ),
    );
    await storage.saveCheckpoint(
      ZfaTaskCheckpoint.fromTrusted(
        taskId: 'jobrunning',
        taskName: 'BatchJob',
        taskVersion: 1,
        phaseName: 'step_1',
        phaseIndex: 0,
        status: ZfaCheckpointStatus.pending,
        wireInput: const <String, Object?>{'id': 'jobrunning'},
      ),
      ownerId: _suiteOwner,
    );

    await storage.compactCompletedBefore(1);

    harness.expectNull(await storage.loadTask('job1'));
    harness.expectEmpty(await storage.loadCheckpoints('job1'));
    harness.expectNull(await storage.loadTask('job2'));
    harness.expectEmpty(await storage.loadCheckpoints('job2'));

    harness.expectNotNull(await storage.loadTask('job3'));
    harness.expectHasLength(await storage.loadCheckpoints('job3'), 1);

    harness.expectNotNull(await storage.loadTask('jobrunning'));
    harness.expectHasLength(await storage.loadCheckpoints('jobrunning'), 1);
    // Compaction evicts; it never rewrites. Every surviving record is
    // byte-for-byte what was stored before the sweep.
    harness.expectEqual(
      await storage.loadTask('job3'),
      ZfaTaskRecord.fromTrusted(
        attemptCount: 0,
        createdAtMillis: 0,
        updatedAtMillis: 0,
        taskId: 'job3',
        taskName: 'BatchJob',
        taskVersion: 1,
        status: ZfaTaskStatus.aborted,
        initialWireInput: <String, Object?>{'id': 'job3'},
        ownerId: _suiteOwner,
        leaseExpiresAtMillis: 0,
      ),
    );
    harness.expectEqual(
      await storage.loadCheckpoints('job3'),
      <ZfaTaskCheckpoint>[
        ZfaTaskCheckpoint.fromTrusted(
          taskId: 'job3',
          taskName: 'BatchJob',
          taskVersion: 1,
          phaseName: 'step_1',
          phaseIndex: 0,
          status: ZfaCheckpointStatus.committed,
          wireInput: <String, Object?>{'id': 'job3'},
          wireOutput: const <String, Object?>{'done': true},
        ),
      ],
    );
    harness.expectEqual(
      await storage.loadTask('jobrunning'),
      ZfaTaskRecord.fromTrusted(
        attemptCount: 0,
        createdAtMillis: 0,
        updatedAtMillis: 0,
        taskId: 'jobrunning',
        taskName: 'BatchJob',
        taskVersion: 1,
        status: ZfaTaskStatus.running,
        initialWireInput: const <String, Object?>{'id': 'jobrunning'},
        ownerId: _suiteOwner,
        leaseExpiresAtMillis: 0,
      ),
    );
    harness.expectEqual(
      await storage.listIncompleteTasks().then((tasks) => tasks.length),
      1,
    );
  });
}
