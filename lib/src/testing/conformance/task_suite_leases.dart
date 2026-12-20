part of 'task_suite.dart';

/// Registers the task suite's LEASE tests: exclusive acquisition against a
/// live lease, fenced status/checkpoint writes from a superseded owner, and
/// renewal limited to the owning non-terminal task.
///
/// Registration only: the assertions live in the tests, so the same callbacks
/// serve any runner. Split from [runTaskStorageConformanceSuite] so this
/// phase's mutant mass stays inside a mutation shard's ideal slice.
void _registerTaskLeaseTests<B>({
  required ZfaConformanceHarness harness,
  required Future<B> Function() createBackingStore,
  required Future<ZfaTaskStorage> Function(B backingStore) openHandle,
}) {
  harness.test(
    'grants the task lease to one owner at a time and refuses a live lease',
    () async {
      final store = await createBackingStore();
      final storage = await openHandle(store);

      ZfaTaskRecord candidate(String owner, int leaseExpiresAtMillis) =>
          ZfaTaskRecord.fromTrusted(
            attemptCount: 0,
            createdAtMillis: 0,
            updatedAtMillis: 0,
            taskId: 'LeasedTask:1',
            taskName: 'LeasedTask',
            taskVersion: 1,
            status: ZfaTaskStatus.running,
            initialWireInput: const <String, Object?>{'id': '1'},
            ownerId: owner,
            leaseExpiresAtMillis: leaseExpiresAtMillis,
          );

      harness.expectTrue(
        await storage.tryAcquire(candidate(_suiteOwner, 1000), nowMillis: 0),
      );
      final acquired = await storage.loadTask('LeasedTask:1');
      harness.expectEqual(
        acquired!.ownerId,
        _suiteOwner,
        reason: 'the acquired owner is the suite owner',
      );
      harness.expectEqual(
        acquired.leaseExpiresAtMillis,
        1000,
        reason: 'the acquired lease is the granted one',
      );

      // An active lease is strictly greater than `nowMillis`. The SAME
      // challenger is offered again at the expiry instant below, so its
      // owner and lease literals are the ones the granted write stores.
      final challenger = candidate('other-owner', 2000);
      harness.expectFalse(await storage.tryAcquire(challenger, nowMillis: 999));
      final stillOwned = (await storage.loadTask('LeasedTask:1'))!;
      harness.expectEqual(
        stillOwned.ownerId,
        _suiteOwner,
        reason: 'a refused acquire leaves the owner in place',
      );
      harness.expectEqual(
        stillOwned.leaseExpiresAtMillis,
        1000,
        reason: 'a refused acquire leaves the lease in place',
      );

      // Exactly at expiry the lease is free again.
      harness.expectTrue(await storage.tryAcquire(challenger, nowMillis: 1000));
      final superseded = await storage.loadTask('LeasedTask:1');
      harness.expectEqual(
        superseded!.ownerId,
        'other-owner',
        reason: 'the superseding owner is the challenger',
      );
      harness.expectEqual(
        superseded.leaseExpiresAtMillis,
        2000,
        reason: 'the superseding lease is the challenger lease',
      );
    },
  );

  harness.test(
    'fences status and checkpoint writes on a superseded owner',
    () async {
      final store = await createBackingStore();
      final storage = await openHandle(store);
      const taskId = 'FencedTask:1';

      harness.expectTrue(
        await storage.tryAcquire(
          ZfaTaskRecord.fromTrusted(
            attemptCount: 0,
            createdAtMillis: 0,
            updatedAtMillis: 0,
            taskId: taskId,
            taskName: 'FencedTask',
            taskVersion: 1,
            status: ZfaTaskStatus.running,
            initialWireInput: const <String, Object?>{'id': '1'},
            ownerId: _suiteOwner,
            leaseExpiresAtMillis: 1000,
          ),
          nowMillis: 0,
        ),
      );
      harness.expectEqual(
        (await storage.loadTask(taskId))!.leaseExpiresAtMillis,
        1000,
        reason: 'the acquire stores the lease it was offered',
      );
      harness.expectTrue(
        await storage.saveCheckpoint(
          ZfaTaskCheckpoint.fromTrusted(
            taskId: taskId,
            taskName: 'FencedTask',
            taskVersion: 1,
            phaseName: 'step',
            phaseIndex: 0,
            status: ZfaCheckpointStatus.pending,
            wireInput: const <String, Object?>{'id': '1'},
          ),
          ownerId: _suiteOwner,
        ),
      );

      // Another owner takes the task over at expiry.
      harness.expectTrue(
        await storage.tryAcquire(
          ZfaTaskRecord.fromTrusted(
            attemptCount: 0,
            createdAtMillis: 0,
            updatedAtMillis: 0,
            taskId: taskId,
            taskName: 'FencedTask',
            taskVersion: 1,
            status: ZfaTaskStatus.running,
            initialWireInput: const <String, Object?>{'id': '1'},
            ownerId: 'other-owner',
            leaseExpiresAtMillis: 2000,
          ),
          nowMillis: 1000,
        ),
      );
      final takenOver = (await storage.loadTask(taskId))!;
      harness.expectEqual(
        takenOver.ownerId,
        'other-owner',
        reason: 'the takeover installs its owner',
      );
      harness.expectEqual(
        takenOver.leaseExpiresAtMillis,
        2000,
        reason: 'the takeover installs its lease',
      );

      harness.expectFalse(
        await storage.updateTaskStatus(
          taskId,
          ZfaTaskStatus.completed,
          ownerId: _suiteOwner,
        ),
        reason: 'a superseded owner cannot settle the task',
      );
      harness.expectFalse(
        await storage.saveCheckpoint(
          ZfaTaskCheckpoint.fromTrusted(
            taskId: taskId,
            taskName: 'FencedTask',
            taskVersion: 1,
            phaseName: 'step',
            phaseIndex: 0,
            status: ZfaCheckpointStatus.committed,
            wireInput: const <String, Object?>{'id': '1'},
            wireOutput: const <String, Object?>{'n': 1},
          ),
          ownerId: _suiteOwner,
        ),
        reason: 'a superseded owner cannot commit its checkpoint',
      );
      harness.expectEqual(
        (await storage.loadTask(taskId))!.status,
        ZfaTaskStatus.running,
      );
      harness.expectEqual(
        (await storage.loadCheckpoints(taskId)).single.status,
        ZfaCheckpointStatus.pending,
      );
      // The new owner's writes land.
      harness.expectTrue(
        await storage.updateTaskStatus(
          taskId,
          ZfaTaskStatus.completed,
          ownerId: 'other-owner',
        ),
      );
    },
  );

  harness.test(
    'renews a lease only for its owning, non-terminal task',
    () async {
      final store = await createBackingStore();
      final storage = await openHandle(store);
      const taskId = 'RenewedTask:1';

      harness.expectTrue(
        await storage.tryAcquire(
          ZfaTaskRecord.fromTrusted(
            attemptCount: 0,
            createdAtMillis: 0,
            updatedAtMillis: 0,
            taskId: taskId,
            taskName: 'RenewedTask',
            taskVersion: 1,
            status: ZfaTaskStatus.running,
            initialWireInput: const <String, Object?>{},
            ownerId: _suiteOwner,
            leaseExpiresAtMillis: 1000,
          ),
          nowMillis: 0,
        ),
      );
      harness.expectEqual(
        (await storage.loadTask(taskId))!.leaseExpiresAtMillis,
        1000,
        reason: 'the acquire stores the lease it was offered',
      );
      harness.expectFalse(
        await storage.renewLease(
          taskId: taskId,
          ownerId: 'other-owner',
          newLeaseExpiresAtMillis: 5000,
        ),
      );
      harness.expectTrue(
        await storage.renewLease(
          taskId: taskId,
          ownerId: _suiteOwner,
          newLeaseExpiresAtMillis: 5000,
        ),
      );
      harness.expectEqual(
        (await storage.loadTask(taskId))!.leaseExpiresAtMillis,
        5000,
      );

      await storage.updateTaskStatus(
        taskId,
        ZfaTaskStatus.completed,
        ownerId: _suiteOwner,
      );
      harness.expectFalse(
        await storage.renewLease(
          taskId: taskId,
          ownerId: _suiteOwner,
          newLeaseExpiresAtMillis: 9000,
        ),
        reason: 'a terminal task holds no lease',
      );
    },
  );
}
