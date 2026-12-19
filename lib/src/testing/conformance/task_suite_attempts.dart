part of 'task_suite.dart';

/// Registers the task suite's SCHEDULING tests: due waiting tasks, the retry
/// park (due instant, attempt history, released lease), the terminal attempt
/// that keeps status and lease, the owner fence on attempts, and acquisition
/// clearing a parked due instant.
///
/// Registration only: the assertions live in the tests, so the same callbacks
/// serve any runner. Split from [runTaskStorageConformanceSuite] so this
/// phase's mutant mass stays inside a mutation shard's ideal slice.
void _registerTaskAttemptTests<B>({
  required ZfaConformanceHarness harness,
  required Future<B> Function() createBackingStore,
  required Future<ZfaTaskStorage> Function(B backingStore) openHandle,
}) {
  harness.test(
    'listDueTasks answers only due waiting tasks, oldest due first',
    () async {
      final store = await createBackingStore();
      final storage = await openHandle(store);

      Future<void> seed(
        String id,
        ZfaTaskStatus status,
        int? nextAttemptAtMillis,
      ) => storage.upsertTask(
        ZfaTaskRecord.fromTrusted(
          attemptCount: 0,
          createdAtMillis: 0,
          updatedAtMillis: 0,
          taskId: id,
          taskName: 'DueTask',
          taskVersion: 1,
          status: status,
          initialWireInput: <String, Object?>{'id': id},
          ownerId: _suiteOwner,
          leaseExpiresAtMillis: 0,
          nextAttemptAtMillis: nextAttemptAtMillis,
        ),
      );

      await seed('Due:late', ZfaTaskStatus.waiting, 300);
      await seed('Due:early-b', ZfaTaskStatus.waiting, 100);
      await seed('Due:early-a', ZfaTaskStatus.waiting, 100);
      await seed('Due:unscheduled', ZfaTaskStatus.waiting, null);
      await seed('Due:running', ZfaTaskStatus.running, 100);
      await seed('Due:future', ZfaTaskStatus.waiting, 301);

      harness.expectEqual(
        (await storage.listDueTasks(300)).map((task) => task.taskId).toList(),
        <String>['Due:early-a', 'Due:early-b', 'Due:late'],
        reason:
            'exactly the waiting tasks due at 300, oldest due first, '
            'ties by taskId',
      );
      harness.expectEmpty(await storage.listDueTasks(99));
    },
  );

  harness.test(
    'recordAttempt parks a retry: waiting, due instant stored, lease released',
    () async {
      final store = await createBackingStore();
      final storage = await openHandle(store);
      const taskId = 'AttemptTask:park';
      await storage.upsertTask(
        ZfaTaskRecord.fromTrusted(
          attemptCount: 0,
          createdAtMillis: 1,
          updatedAtMillis: 1,
          taskId: taskId,
          taskName: 'AttemptTask',
          taskVersion: 1,
          status: ZfaTaskStatus.running,
          initialWireInput: const <String, Object?>{'id': '1'},
          ownerId: _suiteOwner,
          leaseExpiresAtMillis: 9000,
        ),
      );

      harness.expectTrue(
        await storage.recordAttempt(
          taskId: taskId,
          ownerId: _suiteOwner,
          attemptCount: 1,
          nextAttemptAtMillis: 5000,
          lastFailure: const <String, Object?>{'code': 'network'},
          updatedAtMillis: 4000,
        ),
      );

      final parked = (await storage.loadTask(taskId))!;
      harness.expectEqual(parked.status, ZfaTaskStatus.waiting);
      harness.expectEqual(parked.attemptCount, 1);
      harness.expectEqual(parked.nextAttemptAtMillis, 5000);
      harness.expectEqual(parked.lastFailure, const <String, Object?>{
        'code': 'network',
      });
      harness.expectEqual(parked.updatedAtMillis, 4000);
      harness.expectEqual(
        parked.leaseExpiresAtMillis,
        0,
        reason: 'a parked task is not running, so its lease is released',
      );
      harness.expectEqual(
        parked.createdAtMillis,
        1,
        reason: 'an attempt write does not re-stamp creation',
      );
      harness.expectEqual(
        (await storage.listDueTasks(5000)).single.taskId,
        taskId,
        reason: 'the parked task is due at the stored instant',
      );
    },
  );

  harness.test('recordAttempt on a terminal attempt keeps status and lease, clears the due instant', () async {
    final store = await createBackingStore();
    final storage = await openHandle(store);
    const taskId = 'AttemptTask:terminal';
    await storage.upsertTask(
      ZfaTaskRecord.fromTrusted(
        attemptCount: 1,
        createdAtMillis: 1,
        updatedAtMillis: 1,
        taskId: taskId,
        taskName: 'AttemptTask',
        taskVersion: 1,
        status: ZfaTaskStatus.running,
        initialWireInput: const <String, Object?>{'id': '1'},
        ownerId: _suiteOwner,
        leaseExpiresAtMillis: 9000,
        nextAttemptAtMillis: 5000,
      ),
    );

    harness.expectTrue(
      await storage.recordAttempt(
        taskId: taskId,
        ownerId: _suiteOwner,
        attemptCount: 2,
        nextAttemptAtMillis: null,
        lastFailure: const <String, Object?>{'code': 'network'},
        updatedAtMillis: 4000,
      ),
    );

    final failed = (await storage.loadTask(taskId))!;
    harness.expectEqual(
      failed.status,
      ZfaTaskStatus.running,
      reason: 'a terminal attempt is recorded before the sweep settles it',
    );
    harness.expectEqual(
      failed.leaseExpiresAtMillis,
      9000,
      reason: 'the compensating owner keeps its lease',
    );
    harness.expectEqual(failed.attemptCount, 2);
    harness.expectEqual(failed.nextAttemptAtMillis, null);
    harness.expectEqual(failed.lastFailure, const <String, Object?>{
      'code': 'network',
    });
    harness.expectEqual(failed.updatedAtMillis, 4000);
  });

  harness.test(
    'recordAttempt refuses an unknown task or a superseded owner',
    () async {
      final store = await createBackingStore();
      final storage = await openHandle(store);
      const taskId = 'AttemptTask:fenced';
      final seeded = ZfaTaskRecord.fromTrusted(
        attemptCount: 0,
        createdAtMillis: 1,
        updatedAtMillis: 1,
        taskId: taskId,
        taskName: 'AttemptTask',
        taskVersion: 1,
        status: ZfaTaskStatus.running,
        initialWireInput: const <String, Object?>{'id': '1'},
        ownerId: _suiteOwner,
        leaseExpiresAtMillis: 9000,
      );
      await storage.upsertTask(seeded);

      Future<bool> attempt(String id, String owner) => storage.recordAttempt(
        taskId: id,
        ownerId: owner,
        attemptCount: 1,
        nextAttemptAtMillis: 5000,
        lastFailure: const <String, Object?>{'code': 'network'},
        updatedAtMillis: 4000,
      );

      harness.expectFalse(await attempt('AttemptTask:missing', _suiteOwner));
      harness.expectFalse(await attempt(taskId, 'other-owner'));
      harness.expectEqual(
        await storage.loadTask(taskId),
        seeded,
        reason: 'a refused attempt leaves the record untouched',
      );
    },
  );

  harness.test(
    'tryAcquire clears a parked due instant and keeps the attempt count',
    () async {
      final store = await createBackingStore();
      final storage = await openHandle(store);
      const taskId = 'AttemptTask:acquired';
      await storage.upsertTask(
        ZfaTaskRecord.fromTrusted(
          attemptCount: 3,
          createdAtMillis: 1,
          updatedAtMillis: 1,
          taskId: taskId,
          taskName: 'AttemptTask',
          taskVersion: 1,
          status: ZfaTaskStatus.waiting,
          initialWireInput: const <String, Object?>{'id': '1'},
          ownerId: 'old-owner',
          leaseExpiresAtMillis: 0,
          nextAttemptAtMillis: 5000,
        ),
      );

      harness.expectTrue(
        await storage.tryAcquire(
          ZfaTaskRecord.fromTrusted(
            attemptCount: 0,
            createdAtMillis: 2,
            updatedAtMillis: 2,
            taskId: taskId,
            taskName: 'AttemptTask',
            taskVersion: 1,
            status: ZfaTaskStatus.running,
            initialWireInput: const <String, Object?>{'id': '1'},
            ownerId: 'new-owner',
            leaseExpiresAtMillis: 1000,
          ),
          nowMillis: 0,
        ),
      );

      final acquired = (await storage.loadTask(taskId))!;
      harness.expectEqual(acquired.status, ZfaTaskStatus.running);
      harness.expectEqual(acquired.ownerId, 'new-owner');
      harness.expectEqual(
        acquired.nextAttemptAtMillis,
        null,
        reason: 'an owned task is not parked',
      );
      harness.expectEqual(
        acquired.attemptCount,
        3,
        reason: 'acquisition keeps the attempt history',
      );
    },
  );
}
