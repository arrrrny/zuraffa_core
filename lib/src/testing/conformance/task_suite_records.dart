part of 'task_suite.dart';

/// Registers the task suite's RECORD tests: absence, the idempotent upsert
/// behind every status transition, the incomplete-task listing, and crash
/// reopen across handle close.
///
/// Registration only: the assertions live in the tests, so the same callbacks
/// serve any runner. Split from [runTaskStorageConformanceSuite] so this
/// phase's mutant mass stays inside a mutation shard's ideal slice.
void _registerTaskRecordTests<B>({
  required ZfaConformanceHarness harness,
  required Future<B> Function() createBackingStore,
  required Future<ZfaTaskStorage> Function(B backingStore) openHandle,
  Future<void> Function(ZfaTaskStorage handle)? closeHandle,
}) {
  harness.test(
    'returns null and empty checkpoints for unknown taskId',
    () async {
      final store = await createBackingStore();
      final storage = await openHandle(store);

      harness.expectNull(await storage.loadTask('missingtask'));
      harness.expectEmpty(await storage.loadCheckpoints('missingtask'));
      harness.expectEmpty(await storage.listIncompleteTasks());
    },
  );

  harness.test(
    'upserts task records idempotently and transitions task status',
    () async {
      final store = await createBackingStore();
      final storage = await openHandle(store);

      final initial = ZfaTaskRecord.fromTrusted(
        attemptCount: 0,
        createdAtMillis: 0,
        updatedAtMillis: 0,
        taskId: 'CheckoutOrder:ord1',
        taskName: 'CheckoutOrder',
        taskVersion: 1,
        status: ZfaTaskStatus.running,
        initialWireInput: const <String, Object?>{
          'tenantId': 'ten1',
          'orderId': 'ord1',
          'amountCents': '2500',
        },
        ownerId: _suiteOwner,
        leaseExpiresAtMillis: 0,
      );

      await storage.upsertTask(initial);
      final loaded = await storage.loadTask('CheckoutOrder:ord1');
      harness.expectEqual(
        loaded!.taskId,
        'CheckoutOrder:ord1',
        reason: 'upserts task records idempotently and transitions task status: loaded!.taskId',
      );
      harness.expectEqual(
        loaded.taskVersion,
        1,
        reason: 'upserts task records idempotently and transitions task status: loaded.taskVersion',
      );
      // The whole record round-trips: a backend that loses or rewrites ANY
      // field on the way to and from the backing store is rejected here.
      harness.expectEqual(
        loaded,
        initial,
        reason: 'upserts task records idempotently and transitions task status: loaded',
      );

      // Re-upserting same taskId updates in place without duplicating
      // incomplete entries.
      await storage.upsertTask(
        initial.copyWith(status: ZfaTaskStatus.aborting),
      );
      final updated = await storage.loadTask('CheckoutOrder:ord1');
      harness.expectEqual(
        updated,
        initial.copyWith(status: ZfaTaskStatus.aborting),
        reason: 'upserts task records idempotently and transitions task status: updated',
      );
      harness.expectHasLength(await storage.listIncompleteTasks(), 1);
      harness.expectEqual(await storage.listIncompleteTasks(), <ZfaTaskRecord>[
        initial.copyWith(status: ZfaTaskStatus.aborting),
      ]);

      await storage.updateTaskStatus(
        'CheckoutOrder:ord1',
        ZfaTaskStatus.aborted,
        ownerId: _suiteOwner,
      );
      final aborted = await storage.loadTask('CheckoutOrder:ord1');
      // updateTaskStatus changes ONLY the status — every other field of the
      // stored record survives the transition intact.
      harness.expectEqual(
        aborted,
        initial.copyWith(status: ZfaTaskStatus.aborted),
      );
      harness.expectEmpty(await storage.listIncompleteTasks());
    },
  );

  harness.test(
    'listIncompleteTasks returns only the non-terminal tasks',
    () async {
      final store = await createBackingStore();
      final storage = await openHandle(store);

      for (final status in ZfaTaskStatus.values) {
        await storage.upsertTask(
          ZfaTaskRecord.fromTrusted(
            attemptCount: 0,
            createdAtMillis: 0,
            updatedAtMillis: 0,
            taskId: 'Task:${status.name}',
            taskName: 'Task',
            taskVersion: 1,
            status: status,
            initialWireInput: <String, Object?>{'status': status.name},
            ownerId: _suiteOwner,
            leaseExpiresAtMillis: 0,
          ),
        );
      }

      final incomplete = await storage.listIncompleteTasks();
      harness.expectEqual(
        incomplete.map((t) => t.taskId).toSet(),
        const <String>{
          'Task:running',
          'Task:aborting',
          'Task:compensationFailed',
          'Task:waiting',
        },
      );
    },
  );
  if (closeHandle != null) {
    harness.test(
      'persists tasks and checkpoints across handle close and reopen',
      () async {
        final store = await createBackingStore();
        final h1 = await openHandle(store);

        final task = ZfaTaskRecord.fromTrusted(
          attemptCount: 2,
          createdAtMillis: 10,
          updatedAtMillis: 20,
          taskId: 'ReopenTask:1',
          taskName: 'ReopenTask',
          taskVersion: 1,
          status: ZfaTaskStatus.running,
          initialWireInput: const <String, Object?>{'k': 'v'},
          ownerId: _suiteOwner,
          leaseExpiresAtMillis: 0,
          lastFailure: const <String, Object?>{'code': 'network'},
        );
        await h1.upsertTask(task);
        final checkpoint = ZfaTaskCheckpoint.fromTrusted(
          taskId: 'ReopenTask:1',
          taskName: 'ReopenTask',
          taskVersion: 1,
          phaseName: 'p1',
          phaseIndex: 0,
          status: ZfaCheckpointStatus.committed,
          wireInput: const <String, Object?>{'k': 'v'},
          wireOutput: const <String, Object?>{'out': '99'},
        );
        await h1.saveCheckpoint(checkpoint, ownerId: _suiteOwner);
        await closeHandle(h1);

        final h2 = await openHandle(store);
        final reopenedTask = await h2.loadTask('ReopenTask:1');
        final checkpoints = await h2.loadCheckpoints('ReopenTask:1');
        // Reopening must hand back exactly what was closed: no field is
        // lost across the serialization boundary.
        harness.expectEqual(
          reopenedTask,
          task,
          reason: 'persists tasks and checkpoints across handle close and reopen: reopenedTask',
        );
        harness.expectEqual(
          reopenedTask!.createdAtMillis,
          10,
          reason: 'the creation stamp survives the reopen',
        );
        harness.expectEqual(
          reopenedTask.updatedAtMillis,
          20,
          reason: 'the update stamp survives the reopen',
        );
        harness.expectEqual(
          checkpoints.single,
          checkpoint,
          reason: 'persists tasks and checkpoints across handle close and reopen: checkpoints.single',
        );
      },
    );
  }
}
