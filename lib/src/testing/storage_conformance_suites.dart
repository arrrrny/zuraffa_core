import 'dart:async';

import 'package:meta/meta.dart';
import 'package:zuraffa_core/durable.dart';

/// Registers a nested test group ([description]) whose body registers tests.
typedef ZfaConformanceGroupFn =
    void Function(String description, void Function() body);

/// Registers one test case named [description].
typedef ZfaConformanceTestFn =
    void Function(String description, FutureOr<void> Function() body);

/// Registers [callback] to run after the current test completes.
typedef ZfaConformanceTearDownFn =
    void Function(FutureOr<void> Function() callback);

/// Asserts [actual] equals [expected].
typedef ZfaConformanceExpectEqualFn =
    void Function(Object? actual, Object? expected, {String? reason});

/// Fails the current test with [message].
typedef ZfaConformanceFailFn = Never Function(String message);

/// Lightweight test-runner adapter so `package:zuraffa_core/testing.dart` stays
/// 100% free of `package:test` runtime dependencies while delegating test
/// registration and deep-equality diagnostics to the caller's test framework.
///
/// A caller wires its own framework in a few lines — for `package:test`:
///
/// ```dart
/// const harness = ZfaConformanceHarness(
///   group: group,
///   test: test,
///   expectEqual: expect,
///   fail: fail,
///   addTearDown: addTearDown,
/// );
/// ```
@immutable
final class ZfaConformanceHarness {
  /// Registers a nested test group.
  final ZfaConformanceGroupFn group;

  /// Registers one test case.
  final ZfaConformanceTestFn test;

  /// Asserts two values are equal.
  final ZfaConformanceExpectEqualFn expectEqual;

  /// Fails the current test.
  final ZfaConformanceFailFn fail;

  /// Registers a teardown callback, when the caller's framework offers one.
  final ZfaConformanceTearDownFn? addTearDown;

  /// Creates a harness over the caller's test framework.
  const ZfaConformanceHarness({
    required this.group,
    required this.test,
    required this.expectEqual,
    required this.fail,
    this.addTearDown,
  });

  /// Asserts [actual] is `null`.
  void expectNull(Object? actual, {String? reason}) {
    expectEqual(actual, null, reason: reason);
  }

  /// Asserts [actual] is not `null`.
  void expectNotNull(Object? actual, {String? reason}) {
    if (actual == null) {
      fail(reason ?? 'Expected a non-null value, but received null.');
    }
  }

  /// Asserts [actual] is `true`.
  void expectTrue(bool actual, {String? reason}) {
    expectEqual(actual, true, reason: reason);
  }

  /// Asserts [actual] is `false`.
  void expectFalse(bool actual, {String? reason}) {
    expectEqual(actual, false, reason: reason);
  }

  /// Asserts [actual] has no elements.
  void expectEmpty(Iterable<Object?> actual, {String? reason}) {
    expectEqual(actual.toList(), const <Object?>[], reason: reason);
  }

  /// Asserts [actual] has exactly [expectedLength] elements.
  void expectHasLength(
    Iterable<Object?> actual,
    int expectedLength, {
    String? reason,
  }) {
    expectEqual(actual.length, expectedLength, reason: reason);
  }
}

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

        harness.expectNull(await storage.loadTask('missing-task'));
        harness.expectEmpty(await storage.loadCheckpoints('missing-task'));
        harness.expectEmpty(await storage.listIncompleteTasks());
      },
    );

    harness.test(
      'upserts task records idempotently and transitions task status',
      () async {
        final store = await createBackingStore();
        final storage = await openHandle(store);

        final initial = ZfaTaskRecord.fromTrusted(
          taskId: 'CheckoutOrder:ord-1',
          taskName: 'CheckoutOrder',
          taskVersion: 1,
          status: ZfaTaskStatus.running,
          initialWireInput: const <String, Object?>{
            'tenantId': 'ten-1',
            'orderId': 'ord-1',
            'amountCents': 2500,
          },
        );

        await storage.upsertTask(initial);
        final loaded = await storage.loadTask('CheckoutOrder:ord-1');
        harness.expectNotNull(loaded);
        harness.expectEqual(loaded!.taskId, 'CheckoutOrder:ord-1');
        harness.expectEqual(loaded.taskName, 'CheckoutOrder');
        harness.expectEqual(loaded.taskVersion, 1);
        harness.expectEqual(loaded.status, ZfaTaskStatus.running);
        harness.expectEqual(loaded.initialWireInput, const <String, Object?>{
          'tenantId': 'ten-1',
          'orderId': 'ord-1',
          'amountCents': 2500,
        });

        // Re-upserting same taskId updates in place without duplicating
        // incomplete entries.
        await storage.upsertTask(
          initial.copyWith(status: ZfaTaskStatus.aborting),
        );
        final updated = await storage.loadTask('CheckoutOrder:ord-1');
        harness.expectEqual(updated!.status, ZfaTaskStatus.aborting);
        harness.expectHasLength(await storage.listIncompleteTasks(), 1);

        await storage.updateTaskStatus(
          'CheckoutOrder:ord-1',
          ZfaTaskStatus.aborted,
        );
        final aborted = await storage.loadTask('CheckoutOrder:ord-1');
        harness.expectEqual(aborted!.status, ZfaTaskStatus.aborted);
        harness.expectEmpty(await storage.listIncompleteTasks());
      },
    );

    harness.test(
      'listIncompleteTasks returns only running and aborting tasks',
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
            ),
          );
        }

        final incomplete = await storage.listIncompleteTasks();
        harness.expectEqual(
          incomplete.map((t) => t.taskId).toSet(),
          const <String>{'Task:running', 'Task:aborting'},
        );
      },
    );

    harness.test(
      'saves and updates phase checkpoints by (taskId, phaseName) without duplicates',
      () async {
        final store = await createBackingStore();
        final storage = await openHandle(store);
        const taskId = 'FulfillOrder:ord-42';

        await storage.upsertTask(
          ZfaTaskRecord.fromTrusted(
            taskId: taskId,
            taskName: 'FulfillOrder',
            taskVersion: 2,
            status: ZfaTaskStatus.running,
            initialWireInput: const <String, Object?>{'orderId': 'ord-42'},
          ),
        );

        // Save pending checkpoint before acting.
        await storage.saveCheckpoint(
          ZfaTaskCheckpoint.fromTrusted(
            taskId: taskId,
            taskName: 'FulfillOrder',
            taskVersion: 2,
            phaseName: 'reserve_inventory',
            phaseIndex: 0,
            status: ZfaCheckpointStatus.pending,
            wireInput: const <String, Object?>{'orderId': 'ord-42'},
            traceId: 'trace-42',
          ),
        );

        final pendingList = await storage.loadCheckpoints(taskId);
        harness.expectHasLength(pendingList, 1);
        harness.expectEqual(
          pendingList.single.status,
          ZfaCheckpointStatus.pending,
        );
        harness.expectNull(pendingList.single.wireOutput);
        harness.expectEqual(pendingList.single.traceId, 'trace-42');

        // Update same phase to committed with wireOutput.
        await storage.saveCheckpoint(
          ZfaTaskCheckpoint.fromTrusted(
            taskId: taskId,
            taskName: 'FulfillOrder',
            taskVersion: 2,
            phaseName: 'reserve_inventory',
            phaseIndex: 0,
            status: ZfaCheckpointStatus.committed,
            wireInput: const <String, Object?>{'orderId': 'ord-42'},
            wireOutput: const <String, Object?>{'reservationId': 'res-42'},
            traceId: 'trace-42',
          ),
        );

        // Save second phase checkpoint.
        await storage.saveCheckpoint(
          ZfaTaskCheckpoint.fromTrusted(
            taskId: taskId,
            taskName: 'FulfillOrder',
            taskVersion: 2,
            phaseName: 'capture_payment',
            phaseIndex: 1,
            status: ZfaCheckpointStatus.committed,
            wireInput: const <String, Object?>{'reservationId': 'res-42'},
            wireOutput: const <String, Object?>{'receiptId': 'rcpt-42'},
            traceId: 'trace-42',
          ),
        );

        final checkpoints = await storage.loadCheckpoints(taskId);
        harness.expectHasLength(checkpoints, 2);
        final byPhase = <String, ZfaTaskCheckpoint>{
          for (final cp in checkpoints) cp.phaseName: cp,
        };
        harness.expectEqual(
          byPhase['reserve_inventory']!.status,
          ZfaCheckpointStatus.committed,
        );
        harness.expectEqual(
          byPhase['reserve_inventory']!.wireOutput,
          const <String, Object?>{'reservationId': 'res-42'},
        );
        harness.expectEqual(
          byPhase['capture_payment']!.wireOutput,
          const <String, Object?>{'receiptId': 'rcpt-42'},
        );
      },
    );

    harness.test(
      'compactCompletedBefore evicts oldest terminal tasks and checkpoints while retaining recent and incomplete tasks',
      () async {
        final store = await createBackingStore();
        final storage = await openHandle(store);

        Future<void> seedTerminal(
          String id,
          ZfaTaskStatus terminalStatus,
        ) async {
          await storage.upsertTask(
            ZfaTaskRecord.fromTrusted(
              taskId: id,
              taskName: 'BatchJob',
              taskVersion: 1,
              status: ZfaTaskStatus.running,
              initialWireInput: <String, Object?>{'id': id},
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
          );
          await storage.updateTaskStatus(id, terminalStatus);
        }

        await seedTerminal('job-1', ZfaTaskStatus.completed);
        await seedTerminal('job-2', ZfaTaskStatus.failed);
        await seedTerminal('job-3', ZfaTaskStatus.aborted);

        // Active running task must never be evicted.
        await storage.upsertTask(
          ZfaTaskRecord.fromTrusted(
            taskId: 'job-running',
            taskName: 'BatchJob',
            taskVersion: 1,
            status: ZfaTaskStatus.running,
            initialWireInput: const <String, Object?>{'id': 'job-running'},
          ),
        );
        await storage.saveCheckpoint(
          ZfaTaskCheckpoint.fromTrusted(
            taskId: 'job-running',
            taskName: 'BatchJob',
            taskVersion: 1,
            phaseName: 'step_1',
            phaseIndex: 0,
            status: ZfaCheckpointStatus.pending,
            wireInput: const <String, Object?>{'id': 'job-running'},
          ),
        );

        await storage.compactCompletedBefore(1);

        harness.expectNull(await storage.loadTask('job-1'));
        harness.expectEmpty(await storage.loadCheckpoints('job-1'));
        harness.expectNull(await storage.loadTask('job-2'));
        harness.expectEmpty(await storage.loadCheckpoints('job-2'));

        harness.expectNotNull(await storage.loadTask('job-3'));
        harness.expectHasLength(await storage.loadCheckpoints('job-3'), 1);

        harness.expectNotNull(await storage.loadTask('job-running'));
        harness.expectHasLength(
          await storage.loadCheckpoints('job-running'),
          1,
        );
      },
    );

    if (closeHandle != null) {
      harness.test(
        'persists tasks and checkpoints across handle close and reopen',
        () async {
          final store = await createBackingStore();
          final h1 = await openHandle(store);

          await h1.upsertTask(
            ZfaTaskRecord.fromTrusted(
              taskId: 'ReopenTask:1',
              taskName: 'ReopenTask',
              taskVersion: 1,
              status: ZfaTaskStatus.running,
              initialWireInput: const <String, Object?>{'k': 'v'},
            ),
          );
          await h1.saveCheckpoint(
            ZfaTaskCheckpoint.fromTrusted(
              taskId: 'ReopenTask:1',
              taskName: 'ReopenTask',
              taskVersion: 1,
              phaseName: 'p1',
              phaseIndex: 0,
              status: ZfaCheckpointStatus.committed,
              wireInput: const <String, Object?>{'k': 'v'},
              wireOutput: const <String, Object?>{'out': 99},
            ),
          );
          await closeHandle(h1);

          final h2 = await openHandle(store);
          final task = await h2.loadTask('ReopenTask:1');
          harness.expectNotNull(task);
          harness.expectEqual(task!.status, ZfaTaskStatus.running);
          final checkpoints = await h2.loadCheckpoints('ReopenTask:1');
          harness.expectHasLength(checkpoints, 1);
          harness.expectEqual(
            checkpoints.single.wireOutput,
            const <String, Object?>{'out': 99},
          );
        },
      );
    }
  });
}

/// Shared contract conformance suite for any [ZfaIdempotencyStorage]
/// implementation (`InMemoryIdempotencyStorage`, `JsonlDurableStorage`,
/// `SqliteDurableStorage`, etc.).
void runIdempotencyStorageConformanceSuite<B>({
  required ZfaConformanceHarness harness,
  required Future<B> Function() createBackingStore,
  required Future<ZfaIdempotencyStorage> Function(B backingStore) openHandle,
  Future<void> Function(ZfaIdempotencyStorage handle)? closeHandle,
}) {
  harness.group('ZfaIdempotencyStorage conformance suite', () {
    harness.test(
      'returns null for unknown requestId and acquires fresh inFlight lease',
      () async {
        final store = await createBackingStore();
        final storage = await openHandle(store);

        harness.expectNull(await storage.load('req-missing'));

        final record = ZfaIdempotencyRecord.fromTrusted(
          requestId: 'req-1',
          ownerId: 'worker-1',
          leaseExpiresAtMillis: 10000,
          status: ZfaIdempotencyStatus.inFlight,
          replayPolicy: ZfaReplayPolicy.safe,
          partialOutput: const <String, Object?>{'step': 1},
        );

        harness.expectTrue(await storage.tryAcquire(record, nowMillis: 1000));

        final loaded = await storage.load('req-1');
        harness.expectNotNull(loaded);
        harness.expectEqual(loaded!.requestId, 'req-1');
        harness.expectEqual(loaded.ownerId, 'worker-1');
        harness.expectEqual(loaded.leaseExpiresAtMillis, 10000);
        harness.expectEqual(loaded.status, ZfaIdempotencyStatus.inFlight);
        harness.expectEqual(loaded.replayPolicy, ZfaReplayPolicy.safe);
        harness.expectEqual(loaded.partialOutput, const <String, Object?>{
          'step': 1,
        });
      },
    );

    harness.test(
      'blocks safe takeover before lease expiry and allows takeover at exact expiry boundary',
      () async {
        final store = await createBackingStore();
        final storage = await openHandle(store);

        harness.expectTrue(
          await storage.tryAcquire(
            ZfaIdempotencyRecord.fromTrusted(
              requestId: 'req-safe',
              ownerId: 'worker-1',
              leaseExpiresAtMillis: 5000,
              status: ZfaIdempotencyStatus.inFlight,
              replayPolicy: ZfaReplayPolicy.safe,
            ),
            nowMillis: 1000,
          ),
        );

        // 1ms prior to expiry: blocked.
        harness.expectFalse(
          await storage.tryAcquire(
            ZfaIdempotencyRecord.fromTrusted(
              requestId: 'req-safe',
              ownerId: 'worker-2',
              leaseExpiresAtMillis: 9000,
              status: ZfaIdempotencyStatus.inFlight,
              replayPolicy: ZfaReplayPolicy.safe,
            ),
            nowMillis: 4999,
          ),
        );

        // Exact expiry timestamp (nowMillis == leaseExpiresAtMillis): takeover
        // succeeds.
        harness.expectTrue(
          await storage.tryAcquire(
            ZfaIdempotencyRecord.fromTrusted(
              requestId: 'req-safe',
              ownerId: 'worker-2',
              leaseExpiresAtMillis: 9000,
              status: ZfaIdempotencyStatus.inFlight,
              replayPolicy: ZfaReplayPolicy.safe,
            ),
            nowMillis: 5000,
          ),
        );

        final loaded = await storage.load('req-safe');
        harness.expectEqual(loaded!.ownerId, 'worker-2');
        harness.expectEqual(loaded.leaseExpiresAtMillis, 9000);
      },
    );

    harness.test(
      'crash-fences unsafe inFlight records permanently even after lease expiry',
      () async {
        final store = await createBackingStore();
        final storage = await openHandle(store);

        harness.expectTrue(
          await storage.tryAcquire(
            ZfaIdempotencyRecord.fromTrusted(
              requestId: 'req-unsafe',
              ownerId: 'worker-crashed',
              leaseExpiresAtMillis: 2000,
              status: ZfaIdempotencyStatus.inFlight,
              replayPolicy: ZfaReplayPolicy.unsafe,
              partialOutput: const <String, Object?>{'intent': 'pi_123'},
            ),
            nowMillis: 1000,
          ),
        );

        // Even far past lease expiry, unsafe inFlight must never be
        // re-acquired.
        harness.expectFalse(
          await storage.tryAcquire(
            ZfaIdempotencyRecord.fromTrusted(
              requestId: 'req-unsafe',
              ownerId: 'worker-recovery',
              leaseExpiresAtMillis: 999999,
              status: ZfaIdempotencyStatus.inFlight,
              replayPolicy: ZfaReplayPolicy.unsafe,
            ),
            nowMillis: 500000,
          ),
        );
      },
    );

    harness.test(
      'renews lease only for active owner and rejects re-acquire after commit',
      () async {
        final store = await createBackingStore();
        final storage = await openHandle(store);

        await storage.tryAcquire(
          ZfaIdempotencyRecord.fromTrusted(
            requestId: 'req-renew',
            ownerId: 'worker-a',
            leaseExpiresAtMillis: 5000,
            status: ZfaIdempotencyStatus.inFlight,
            replayPolicy: ZfaReplayPolicy.safe,
          ),
          nowMillis: 1000,
        );

        // Wrong owner cannot renew.
        harness.expectFalse(
          await storage.renew(
            requestId: 'req-renew',
            ownerId: 'worker-b',
            newLeaseExpiresAtMillis: 12000,
          ),
        );

        // Owning worker can renew.
        harness.expectTrue(
          await storage.renew(
            requestId: 'req-renew',
            ownerId: 'worker-a',
            newLeaseExpiresAtMillis: 12000,
          ),
        );
        harness.expectEqual(
          (await storage.load('req-renew'))!.leaseExpiresAtMillis,
          12000,
        );

        // Commit seals the record.
        await storage.commit(
          ZfaIdempotencyRecord.fromTrusted(
            requestId: 'req-renew',
            ownerId: 'worker-a',
            leaseExpiresAtMillis: 12000,
            status: ZfaIdempotencyStatus.committed,
            replayPolicy: ZfaReplayPolicy.safe,
            wireOutput: const <String, Object?>{
              'ok': true,
              'value': <String, Object?>{'id': 7},
            },
            completedAtMillis: 6000,
          ),
        );

        // The seal is durable: a committed record reads back committed, with
        // its terminal outcome and completion time intact.
        final sealed = await storage.load('req-renew');
        harness.expectEqual(sealed!.status, ZfaIdempotencyStatus.committed);
        harness.expectEqual(sealed.ownerId, 'worker-a');
        harness.expectEqual(sealed.wireOutput, const <String, Object?>{
          'ok': true,
          'value': <String, Object?>{'id': 7},
        });
        harness.expectEqual(sealed.completedAtMillis, 6000);

        // Renew and tryAcquire both fail once committed.
        harness.expectFalse(
          await storage.renew(
            requestId: 'req-renew',
            ownerId: 'worker-a',
            newLeaseExpiresAtMillis: 20000,
          ),
        );
        harness.expectFalse(
          await storage.tryAcquire(
            ZfaIdempotencyRecord.fromTrusted(
              requestId: 'req-renew',
              ownerId: 'worker-a',
              leaseExpiresAtMillis: 20000,
              status: ZfaIdempotencyStatus.inFlight,
              replayPolicy: ZfaReplayPolicy.safe,
            ),
            nowMillis: 19000,
          ),
        );
      },
    );

    harness.test(
      'release removes inFlight record only for matching owner and never removes committed records',
      () async {
        final store = await createBackingStore();
        final storage = await openHandle(store);

        await storage.tryAcquire(
          ZfaIdempotencyRecord.fromTrusted(
            requestId: 'req-rel',
            ownerId: 'owner-1',
            leaseExpiresAtMillis: 5000,
            status: ZfaIdempotencyStatus.inFlight,
            replayPolicy: ZfaReplayPolicy.safe,
          ),
          nowMillis: 1000,
        );

        // Mismatched owner does not delete.
        await storage.release('req-rel', ownerId: 'owner-other');
        harness.expectNotNull(await storage.load('req-rel'));

        // Matching owner deletes.
        await storage.release('req-rel', ownerId: 'owner-1');
        harness.expectNull(await storage.load('req-rel'));

        // Committed records cannot be released.
        await storage.commit(
          ZfaIdempotencyRecord.fromTrusted(
            requestId: 'req-sealed',
            ownerId: 'owner-1',
            leaseExpiresAtMillis: 5000,
            status: ZfaIdempotencyStatus.committed,
            replayPolicy: ZfaReplayPolicy.unsafe,
            wireOutput: const <String, Object?>{
              'ok': true,
              'value': <String, Object?>{},
            },
            completedAtMillis: 2000,
          ),
        );
        await storage.release('req-sealed', ownerId: 'owner-1');
        harness.expectNotNull(await storage.load('req-sealed'));
      },
    );

    harness.test(
      'compactExpired evicts committed records strictly older than beforeMillis while preserving boundary and inFlight records',
      () async {
        final store = await createBackingStore();
        final storage = await openHandle(store);

        await storage.commit(
          ZfaIdempotencyRecord.fromTrusted(
            requestId: 'old-committed',
            ownerId: 'w1',
            leaseExpiresAtMillis: 5000,
            status: ZfaIdempotencyStatus.committed,
            replayPolicy: ZfaReplayPolicy.unsafe,
            wireOutput: const <String, Object?>{
              'ok': true,
              'value': <String, Object?>{},
            },
            completedAtMillis: 1000,
          ),
        );
        await storage.commit(
          ZfaIdempotencyRecord.fromTrusted(
            requestId: 'boundary-committed',
            ownerId: 'w1',
            leaseExpiresAtMillis: 5000,
            status: ZfaIdempotencyStatus.committed,
            replayPolicy: ZfaReplayPolicy.unsafe,
            wireOutput: const <String, Object?>{
              'ok': true,
              'value': <String, Object?>{},
            },
            completedAtMillis: 2000,
          ),
        );
        await storage.tryAcquire(
          ZfaIdempotencyRecord.fromTrusted(
            requestId: 'active-in-flight',
            ownerId: 'w1',
            leaseExpiresAtMillis: 500,
            status: ZfaIdempotencyStatus.inFlight,
            replayPolicy: ZfaReplayPolicy.unsafe,
          ),
          nowMillis: 100,
        );

        final evicted = await storage.compactExpired(beforeMillis: 2000);
        harness.expectEqual(evicted, 1);
        harness.expectNull(await storage.load('old-committed'));
        harness.expectNotNull(await storage.load('boundary-committed'));
        harness.expectNotNull(await storage.load('active-in-flight'));
      },
    );

    if (closeHandle != null) {
      harness.test(
        'persists committed outputs and unsafe crash fences across handle close and reopen',
        () async {
          final store = await createBackingStore();
          final h1 = await openHandle(store);

          await h1.commit(
            ZfaIdempotencyRecord.fromTrusted(
              requestId: 'reopen-committed',
              ownerId: 'w1',
              leaseExpiresAtMillis: 5000,
              status: ZfaIdempotencyStatus.committed,
              replayPolicy: ZfaReplayPolicy.unsafe,
              wireOutput: const <String, Object?>{
                'ok': true,
                'value': <String, Object?>{'receipt': 'r-1'},
              },
              completedAtMillis: 3000,
            ),
          );
          await closeHandle(h1);

          final h2 = await openHandle(store);
          final loaded = await h2.load('reopen-committed');
          harness.expectNotNull(loaded);
          harness.expectEqual(loaded!.status, ZfaIdempotencyStatus.committed);
          harness.expectEqual(loaded.wireOutput, const <String, Object?>{
            'ok': true,
            'value': <String, Object?>{'receipt': 'r-1'},
          });
        },
      );
    }
  });
}

/// Shared contract conformance suite for any [ZfaJournalStorage] implementation
/// (`InMemoryJournalStorage`, `JsonlDurableStorage`, `SqliteDurableStorage`,
/// etc.).
void runJournalStorageConformanceSuite<B>({
  required ZfaConformanceHarness harness,
  required Future<B> Function() createBackingStore,
  required Future<ZfaJournalStorage> Function(B backingStore) openHandle,
  Future<void> Function(ZfaJournalStorage handle)? closeHandle,
}) {
  harness.group('ZfaJournalStorage conformance suite', () {
    harness.test(
      'starts at maxSequence 0 with empty readAll and readUncommitted',
      () async {
        final store = await createBackingStore();
        final storage = await openHandle(store);

        harness.expectEqual(await storage.maxSequence(), 0);
        harness.expectEmpty(await storage.readAll());
        harness.expectEmpty(await storage.readUncommitted());
      },
    );

    harness.test(
      'appends WAL records, tracks maxSequence, marks committed, and compacts through sequenceNumber',
      () async {
        final store = await createBackingStore();
        final storage = await openHandle(store);

        final r1 = ZfaWalRecord.fromTrusted(
          sequence: 1,
          intentName: 'CreateOrderIntent',
          intentDigest: 'digest-0001',
          wirePayload: const <String, Object?>{'orderId': 'ord-1'},
          replaySafe: true,
          status: ZfaWalStatus.pending,
        );
        final r2 = ZfaWalRecord.fromTrusted(
          sequence: 2,
          intentName: 'ChargeCardIntent',
          intentDigest: 'digest-0002',
          wirePayload: const <String, Object?>{
            'orderId': 'ord-1',
            'cents': 500,
          },
          replaySafe: false,
          status: ZfaWalStatus.pending,
        );
        final r3 = ZfaWalRecord.fromTrusted(
          sequence: 3,
          intentName: 'NotifyUserIntent',
          intentDigest: 'digest-0003',
          wirePayload: const <String, Object?>{'orderId': 'ord-1'},
          replaySafe: true,
          status: ZfaWalStatus.pending,
        );

        await storage.append(r1);
        await storage.append(r2);
        await storage.append(r3);

        harness.expectEqual(await storage.maxSequence(), 3);
        harness.expectHasLength(await storage.readAll(), 3);
        harness.expectHasLength(await storage.readUncommitted(), 3);

        await storage.markCommitted(
          r1.recordId,
          commitMetadata: const <String, Object?>{'committedBy': 'supervisor'},
        );

        final uncommitted = await storage.readUncommitted();
        harness.expectEqual(
          uncommitted.map((r) => r.sequence).toList(),
          const <int>[2, 3],
        );

        final all = await storage.readAll();
        harness.expectEqual(all.first.status, ZfaWalStatus.committed);
        harness.expectFalse(all[1].replaySafe);
        harness.expectEqual(all[1].wirePayload, const <String, Object?>{
          'orderId': 'ord-1',
          'cents': 500,
        });

        // Compact inclusive through sequence 2 -> only sequence 3 remains.
        await storage.compactThrough(2);
        final afterCompact = await storage.readAll();
        harness.expectEqual(
          afterCompact.map((r) => r.sequence).toList(),
          const <int>[3],
        );
      },
    );

    if (closeHandle != null) {
      harness.test(
        'retains uncommitted records and maxSequence across handle close and reopen',
        () async {
          final store = await createBackingStore();
          final h1 = await openHandle(store);

          final rec = ZfaWalRecord.fromTrusted(
            sequence: 7,
            intentName: 'SyncInventoryIntent',
            intentDigest: 'digest-0007',
            wirePayload: const <String, Object?>{'sku': 'SKU-7'},
            replaySafe: true,
            status: ZfaWalStatus.pending,
          );
          await h1.append(rec);
          await closeHandle(h1);

          final h2 = await openHandle(store);
          harness.expectEqual(await h2.maxSequence(), 7);
          final pending = await h2.readUncommitted();
          harness.expectHasLength(pending, 1);
          harness.expectEqual(pending.single.recordId, rec.recordId);
          harness.expectEqual(
            pending.single.wirePayload,
            const <String, Object?>{'sku': 'SKU-7'},
          );
        },
      );
    }
  });
}

/// Shared contract conformance suite for any [ZfaOutboxStorage] implementation
/// (`InMemoryOutboxStorage`, `JsonlDurableStorage`, `SqliteDurableStorage`,
/// etc.).
void runOutboxStorageConformanceSuite<B>({
  required ZfaConformanceHarness harness,
  required Future<B> Function() createBackingStore,
  required Future<ZfaOutboxStorage> Function(B backingStore) openHandle,
  Future<void> Function(ZfaOutboxStorage handle)? closeHandle,
}) {
  harness.group('ZfaOutboxStorage conformance suite', () {
    harness.test(
      'enqueues pending entries in FIFO order, marks delivered, replaces pending, and compacts delivered',
      () async {
        final store = await createBackingStore();
        final storage = await openHandle(store);

        harness.expectEmpty(await storage.readPending());

        final e1 = ZfaOutboxEntry.fromTrusted(
          entryId: 'out-1',
          entityType: 'Order',
          entityKeyWire: const <String, Object?>{'id': 'ord-1'},
          requestId: 'req-1',
          patchWire: const <String, Object?>{'status': 'paid'},
          createdAtMillis: 1000,
        );
        final e2 = ZfaOutboxEntry.fromTrusted(
          entryId: 'out-2',
          entityType: 'Order',
          entityKeyWire: const <String, Object?>{
            'tenantId': 't1',
            'id': 'ord-2',
          },
          requestId: 'req-2',
          patchWire: const <String, Object?>{'status': 'shipped'},
          createdAtMillis: 2000,
        );

        await storage.enqueue(e1);
        await storage.enqueue(e2);

        final pending1 = await storage.readPending();
        harness.expectEqual(
          pending1.map((e) => e.entryId).toList(),
          const <String>['out-1', 'out-2'],
        );
        harness.expectEqual(pending1[1].entityKeyWire, const <String, Object?>{
          'tenantId': 't1',
          'id': 'ord-2',
        });

        await storage.markDelivered('out-1');
        // Idempotent duplicate markDelivered call must not throw.
        await storage.markDelivered('out-1');

        final pending2 = await storage.readPending();
        harness.expectEqual(
          pending2.map((e) => e.entryId).toList(),
          const <String>['out-2'],
        );

        await storage.compactDelivered();
        harness.expectEqual(
          (await storage.readPending()).map((e) => e.entryId).toList(),
          const <String>['out-2'],
        );

        final replacement = ZfaOutboxEntry.fromTrusted(
          entryId: 'out-merged',
          entityType: 'Order',
          entityKeyWire: const <String, Object?>{'id': 'ord-2'},
          requestId: 'req-merged',
          patchWire: const <String, Object?>{'status': 'delivered'},
          createdAtMillis: 3000,
        );
        await storage.replacePending(<ZfaOutboxEntry>[replacement]);

        final pending3 = await storage.readPending();
        harness.expectHasLength(pending3, 1);
        harness.expectEqual(pending3.single.entryId, 'out-merged');
        harness.expectEqual(pending3.single.patchWire, const <String, Object?>{
          'status': 'delivered',
        });
      },
    );

    if (closeHandle != null) {
      harness.test(
        'persists pending entries and delivered tombstones across handle close and reopen',
        () async {
          final store = await createBackingStore();
          final h1 = await openHandle(store);

          await h1.enqueue(
            ZfaOutboxEntry.fromTrusted(
              entryId: 'out-delivered',
              entityType: 'Order',
              entityKeyWire: const <String, Object?>{'id': 'ord-10'},
              requestId: 'req-10',
              patchWire: const <String, Object?>{'step': 1},
              createdAtMillis: 1000,
            ),
          );
          await h1.enqueue(
            ZfaOutboxEntry.fromTrusted(
              entryId: 'out-pending',
              entityType: 'Order',
              entityKeyWire: const <String, Object?>{'id': 'ord-11'},
              requestId: 'req-11',
              patchWire: const <String, Object?>{'step': 2},
              createdAtMillis: 2000,
            ),
          );
          await h1.markDelivered('out-delivered');
          await closeHandle(h1);

          final h2 = await openHandle(store);
          final pending = await h2.readPending();
          harness.expectEqual(
            pending.map((e) => e.entryId).toList(),
            const <String>['out-pending'],
          );
          harness.expectEqual(pending.single.patchWire, const <String, Object?>{
            'step': 2,
          });
        },
      );
    }
  });
}
