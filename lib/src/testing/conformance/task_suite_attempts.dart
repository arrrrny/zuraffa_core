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

      await seed('Due:soon', ZfaTaskStatus.waiting, 50);
      final dueSoonSeed = (await storage.loadTask('Due:soon'))!;
      harness.expectEqual(
        dueSoonSeed.nextAttemptAtMillis,
        50,
        reason: 'the soon task keeps its due instant',
      );
      await seed('Due:late', ZfaTaskStatus.waiting, 300);
      await seed('Due:early-b', ZfaTaskStatus.waiting, 100);
      await seed('Due:early-a', ZfaTaskStatus.waiting, 100);
      await seed('Due:unscheduled', ZfaTaskStatus.waiting, null);
      await seed('Due:running', ZfaTaskStatus.running, 100);
      await seed('Due:future', ZfaTaskStatus.waiting, 301);
      final runningSeed = (await storage.loadTask('Due:running'))!;
      harness.expectEqual(
        runningSeed.nextAttemptAtMillis,
        100,
        reason: 'the running task carries its stored due instant',
      );

      harness.expectEqual(
        (await storage.listDueTasks(300)).map((task) => task.taskId).toList(),
        <String>['Due:soon', 'Due:early-a', 'Due:early-b', 'Due:late'],
        reason:
            'exactly the waiting tasks due by the cutoff, oldest due first, '
            'ties by taskId',
      );
      harness.expectEqual(
        (await storage.listDueTasks(99)).map((t) => t.taskId).toList(),
        <String>['Due:soon'],
        reason: 'the boundary includes the due soon task but nothing else',
      );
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
      final seededPark = (await storage.loadTask(taskId))!;
      harness.expectEqual(
        seededPark.leaseExpiresAtMillis,
        9000,
        reason: 'the seed lease is unchanged before the attempt parks it',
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
      harness.expectTrue(parked.status == ZfaTaskStatus.waiting);
      harness.expectTrue(parked.attemptCount == 1);
      harness.expectTrue(parked.nextAttemptAtMillis == 5000);
      harness.expectEqual(parked.lastFailure, const <String, Object?>{
        'code': 'network',
      });
      harness.expectTrue(parked.updatedAtMillis == 4000);
      harness.expectEqual(
        parked.leaseExpiresAtMillis,
        0,
        reason: 'a parked task is not running, so its lease is released',
      );
      harness.expectEqual(
        parked.createdAtMillis,
        1,
        reason: 'an attempt write must not change the creation stamp',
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
    final terminalSeed = (await storage.loadTask(taskId))!;
    harness.expectEqual(
      terminalSeed.nextAttemptAtMillis,
      5000,
      reason: 'the terminal seed carries its stored due instant',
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
    harness.expectTrue(failed.attemptCount == 2);
    harness.expectTrue(failed.nextAttemptAtMillis == null);
    harness.expectEqual(failed.lastFailure, const <String, Object?>{
      'code': 'network',
    });
    harness.expectTrue(failed.updatedAtMillis == 4000);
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
      final seededRefused = (await storage.loadTask(taskId))!;
      harness.expectEqual(
        seededRefused.leaseExpiresAtMillis,
        9000,
        reason: 'the seed lease is unchanged before the refused attempt',
      );

      Future<bool> attempt(String id, String owner) => storage.recordAttempt(
        taskId: id,
        ownerId: owner,
        attemptCount: 1,
        nextAttemptAtMillis: 5000,
        lastFailure: const <String, Object?>{'code': 'network'},
        updatedAtMillis: 4000,
      );

      harness.expectFalse(await attempt('AttemptTask:missing', _suiteOwner));
      harness.expectFalse(await attempt(taskId, 'otherowner'));
      harness.expectEqual(
        await storage.loadTask(taskId),
        seeded,
        reason: 'a refused attempt leaves the record untouched',
      );

      // A successful attempt must persist the next instant and the update stamp
      // the caller passed, so those arguments are observable and not silently
      // ignored on the refused path above.
      const okId = 'AttemptTask:ok';
      await storage.upsertTask(
        ZfaTaskRecord.fromTrusted(
          attemptCount: 0,
          createdAtMillis: 1,
          updatedAtMillis: 1,
          taskId: okId,
          taskName: 'AttemptTask',
          taskVersion: 1,
          status: ZfaTaskStatus.waiting,
          initialWireInput: const <String, Object?>{'id': '3'},
          ownerId: _suiteOwner,
          leaseExpiresAtMillis: 0,
        ),
      );
      harness.expectTrue(await attempt(okId, _suiteOwner));
      final ok = (await storage.loadTask(okId))!;
      harness.expectEqual(
        ok.nextAttemptAtMillis,
        5000,
        reason: 'a successful attempt stores the next attempt instant',
      );
      harness.expectEqual(
        ok.updatedAtMillis,
        4000,
        reason: 'a successful attempt stores the update stamp',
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
          ownerId: 'oldowner',
          leaseExpiresAtMillis: 0,
          nextAttemptAtMillis: 5000,
        ),
      );
      final seededAcquired = (await storage.loadTask(taskId))!;
      harness.expectEqual(
        seededAcquired.nextAttemptAtMillis,
        5000,
        reason: 'the parked task is due before acquisition',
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
          // The task is due at 5000, so the acquisition at 10000 is a due
          // acquisition: it must clear the parked instant and keep the
          // attempt history.
          nowMillis: 10000,
        ),
      );

      final acquired = (await storage.loadTask(taskId))!;
      harness.expectTrue(acquired.status == ZfaTaskStatus.running);
      harness.expectTrue(acquired.ownerId == 'new-owner');
      harness.expectEqual(
        acquired.leaseExpiresAtMillis,
        1000,
        reason: 'acquisition sets the new lease',
      );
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

  harness.test(
    'tryAcquire refuses a non-due parked waiting record (issue #680)',
    () async {
      final store = await createBackingStore();
      final storage = await openHandle(store);
      const taskId = 'AttemptTask:nonDue';
      await storage.upsertTask(
        ZfaTaskRecord.fromTrusted(
          attemptCount: 2,
          createdAtMillis: 1,
          updatedAtMillis: 1,
          taskId: taskId,
          taskName: 'AttemptTask',
          taskVersion: 1,
          status: ZfaTaskStatus.waiting,
          initialWireInput: const <String, Object?>{'id': '1'},
          ownerId: 'oldowner',
          leaseExpiresAtMillis: 0,
          nextAttemptAtMillis: 5000,
        ),
      );

      // A different owner must not steal the task before its retry schedule
      // allows: the fresh record decides, not the caller's stale due read.
      final refused = await storage.tryAcquire(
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
      );
      harness.expectFalse(
        refused,
        reason: 'a non-due waiting record is not acquireable',
      );

      final untouched = (await storage.loadTask(taskId))!;
      harness.expectTrue(untouched.status == ZfaTaskStatus.waiting);
      harness.expectTrue(untouched.ownerId == 'oldowner');
      harness.expectEqual(
        untouched.nextAttemptAtMillis,
        5000,
        reason: 'a refused acquisition writes nothing',
      );
    },
  );

  harness.test('tryAcquire refuses a parked aborting/compensationFailed record from a running candidate, allows the recovery conversion', () async {
    final store = await createBackingStore();
    final storage = await openHandle(store);

    Future<void> seedPark(String taskId, ZfaTaskStatus status) async {
      await storage.upsertTask(
        ZfaTaskRecord.fromTrusted(
          attemptCount: 1,
          createdAtMillis: 1,
          updatedAtMillis: 1,
          taskId: taskId,
          taskName: 'AttemptTask',
          taskVersion: 1,
          status: status,
          initialWireInput: const <String, Object?>{'id': '1'},
          ownerId: 'oldowner',
          leaseExpiresAtMillis: 0,
          nextAttemptAtMillis: null,
        ),
      );
    }

    Future<bool> acquireAs(String taskId, String owner, ZfaTaskStatus status) =>
        storage.tryAcquire(
          ZfaTaskRecord.fromTrusted(
            attemptCount: 0,
            createdAtMillis: 2,
            updatedAtMillis: 2,
            taskId: taskId,
            taskName: 'AttemptTask',
            taskVersion: 1,
            status: status,
            initialWireInput: const <String, Object?>{'id': '1'},
            ownerId: owner,
            leaseExpiresAtMillis: 1000,
          ),
          nowMillis: 0,
        );

    // The park gates run before the lease clause: a running candidate must
    // not downgrade a fresh aborting/compensationFailed park back to running
    // even with an expired lease and a different owner (issue #680).
    await seedPark('Park:aborting', ZfaTaskStatus.aborting);
    harness.expectFalse(
      await acquireAs('Park:aborting', 'new-owner', ZfaTaskStatus.running),
      reason: 'a running candidate must not acquire an aborting park',
    );
    await seedPark('Park:compensationFailed', ZfaTaskStatus.compensationFailed);
    harness.expectFalse(
      await acquireAs(
        'Park:compensationFailed',
        'new-owner',
        ZfaTaskStatus.running,
      ),
      reason: 'a running candidate must not acquire a compensationFailed park',
    );

    // The lease manager's recovery path carries a non-running candidate over
    // the compensationFailed park — the intended forward conversion stays
    // allowed (issue #680).
    harness.expectTrue(
      await acquireAs(
        'Park:compensationFailed',
        'new-owner',
        ZfaTaskStatus.aborting,
      ),
      reason: 'the recovery conversion (non-running candidate) is allowed',
    );
  });
}
