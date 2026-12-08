import 'package:zuraffa_core/durable.dart';

import 'harness.dart';

/// The owner every fixture in this suite leases as: a fenced write only lands
/// when it names the record's owner.
const String _suiteOwner = 'conformance-owner';

/// Shared contract conformance suite for any [ZfaTaskStorage] implementation
/// (`InMemoryTaskStorage`, `JsonlDurableStorage`, `SqliteDurableStorage`, etc.).
///
/// Provide [createBackingStore] and [openHandle] creating an isolated backing
/// store per test case. When [closeHandle] is also provided, additional tests
/// verify crash-reopen persistence across closed handles on the same backing
/// store.
void runTaskStorageConformanceSuite<B>({
  required ZfaConformanceHarness harness,
  required Future<B> Function() createBackingStore,
  required Future<ZfaTaskStorage> Function(B backingStore) openHandle,
  Future<void> Function(ZfaTaskStorage handle)? closeHandle,
}) {
  harness.group('ZfaTaskStorage conformance suite', () {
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
        harness.expectEqual(
          await storage.listIncompleteTasks(),
          <ZfaTaskRecord>[initial.copyWith(status: ZfaTaskStatus.aborting)],
        );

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
          },
        );
      },
    );

    harness.test(
      'grants the task lease to one owner at a time and refuses a live lease',
      () async {
        final store = await createBackingStore();
        final storage = await openHandle(store);

        ZfaTaskRecord candidate(String owner, int leaseExpiresAtMillis) =>
            ZfaTaskRecord.fromTrusted(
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
        harness.expectEqual(acquired!.ownerId, _suiteOwner);
        harness.expectEqual(acquired.leaseExpiresAtMillis, 1000);

        // An active lease is strictly greater than `nowMillis`.
        harness.expectFalse(
          await storage.tryAcquire(
            candidate('other-owner', 2000),
            nowMillis: 999,
          ),
        );
        harness.expectEqual(
          (await storage.loadTask('LeasedTask:1'))!.ownerId,
          _suiteOwner,
        );

        // Exactly at expiry the lease is free again.
        harness.expectTrue(
          await storage.tryAcquire(
            candidate('other-owner', 2000),
            nowMillis: 1000,
          ),
        );
        final superseded = await storage.loadTask('LeasedTask:1');
        harness.expectEqual(superseded!.ownerId, 'other-owner');
        harness.expectEqual(superseded.leaseExpiresAtMillis, 2000);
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

    harness.test('saves and updates phase checkpoints by (taskId, phaseName) without duplicates', () async {
      final store = await createBackingStore();
      final storage = await openHandle(store);
      const taskId = 'FulfillOrder:ord42';

      await storage.upsertTask(
        ZfaTaskRecord.fromTrusted(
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
        reason: 're-saving a phase replaces its pending checkpoint',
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
        await storage.updateTaskStatus(
          id,
          terminalStatus,
          ownerId: _suiteOwner,
        );
      }

      await seedTerminal('job1', ZfaTaskStatus.completed);
      await seedTerminal('job2', ZfaTaskStatus.failed);
      await seedTerminal('job3', ZfaTaskStatus.aborted);

      // Active running task must never be evicted.
      await storage.upsertTask(
        ZfaTaskRecord.fromTrusted(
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

    if (closeHandle != null) {
      harness.test(
        'persists tasks and checkpoints across handle close and reopen',
        () async {
          final store = await createBackingStore();
          final h1 = await openHandle(store);

          final task = ZfaTaskRecord.fromTrusted(
            taskId: 'ReopenTask:1',
            taskName: 'ReopenTask',
            taskVersion: 1,
            status: ZfaTaskStatus.running,
            initialWireInput: const <String, Object?>{'k': 'v'},
            ownerId: _suiteOwner,
            leaseExpiresAtMillis: 0,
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
            checkpoints.single,
            checkpoint,
            reason: 'persists tasks and checkpoints across handle close and reopen: checkpoints.single',
          );
        },
      );
    }
  });
}
