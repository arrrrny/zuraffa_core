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
        );

        await storage.upsertTask(initial);
        final loaded = await storage.loadTask('CheckoutOrder:ord1');
        harness.expectEqual(
          loaded!.taskId,
          'CheckoutOrder:ord1',
          reason:
              'upserts task records idempotently and transitions task status: loaded!.taskId',
        );
        harness.expectEqual(
          loaded.taskVersion,
          1,
          reason:
              'upserts task records idempotently and transitions task status: loaded.taskVersion',
        );
        // The whole record round-trips: a backend that loses or rewrites ANY
        // field on the way to and from the backing store is rejected here.
        harness.expectEqual(
          loaded,
          initial,
          reason:
              'upserts task records idempotently and transitions task status: loaded',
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
          reason:
              'upserts task records idempotently and transitions task status: updated',
        );
        harness.expectHasLength(await storage.listIncompleteTasks(), 1);
        harness.expectEqual(
          await storage.listIncompleteTasks(),
          <ZfaTaskRecord>[initial.copyWith(status: ZfaTaskStatus.aborting)],
        );

        await storage.updateTaskStatus(
          'CheckoutOrder:ord1',
          ZfaTaskStatus.aborted,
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
        const taskId = 'FulfillOrder:ord42';

        await storage.upsertTask(
          ZfaTaskRecord.fromTrusted(
            taskId: taskId,
            taskName: 'FulfillOrder',
            taskVersion: 2,
            status: ZfaTaskStatus.running,
            initialWireInput: const <String, Object?>{'orderId': 'ord42'},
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
        await storage.saveCheckpoint(pendingCheckpoint);

        final pendingList = await storage.loadCheckpoints(taskId);
        // The whole checkpoint round-trips: phaseIndex, taskVersion, taskName
        // and wireInput are as much a part of the stored record as the status.
        harness.expectEqual(
          pendingList.single,
          pendingCheckpoint,
          reason:
              'saves and updates phase checkpoints by (taskId, phaseName) without duplicates: pendingList.single',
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
        await storage.saveCheckpoint(committedCheckpoint);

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
        await storage.saveCheckpoint(paymentCheckpoint);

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
          reason:
              "saves and updates phase checkpoints by (taskId, phaseName) without duplicates: byPhase['reserve_inventory']",
        );
        harness.expectEqual(
          byPhase['capture_payment'],
          paymentCheckpoint,
          reason:
              "saves and updates phase checkpoints by (taskId, phaseName) without duplicates: byPhase['capture_payment']",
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
          ),
        );
        harness.expectEqual(
          await storage.listIncompleteTasks().then((tasks) => tasks.length),
          1,
        );
      },
    );

    harness.test(
      'dedupes checkpoints by (taskId, phaseName) including negative memo phase indices',
      () async {
        final store = await createBackingStore();
        final storage = await openHandle(store);
        const taskId = 'MemoTask:1';

        await storage.upsertTask(
          ZfaTaskRecord.fromTrusted(
            taskId: taskId,
            taskName: 'MemoTask',
            taskVersion: 1,
            status: ZfaTaskStatus.running,
            initialWireInput: const <String, Object?>{'id': '1'},
          ),
        );

        // A memo checkpoint carries a negative phaseIndex (-1 is the memo
        // slot); the dedupe key is (taskId, phaseName), so the phaseIndex — a
        // memo's negative index included — is NOT part of the key.
        final memoPending = ZfaTaskCheckpoint.fromTrusted(
          taskId: taskId,
          taskName: 'MemoTask',
          taskVersion: 1,
          phaseName: 'memo',
          phaseIndex: -1,
          status: ZfaCheckpointStatus.pending,
          wireInput: const <String, Object?>{'note': 'a'},
        );
        await storage.saveCheckpoint(memoPending);

        final memoCommitted = ZfaTaskCheckpoint.fromTrusted(
          taskId: taskId,
          taskName: 'MemoTask',
          taskVersion: 1,
          phaseName: 'memo',
          phaseIndex: -1,
          status: ZfaCheckpointStatus.committed,
          wireInput: const <String, Object?>{'note': 'a'},
          wireOutput: const <String, Object?>{'done': true},
        );
        await storage.saveCheckpoint(memoCommitted);

        // Re-saving the same phaseName replaced the pending memo in place: one
        // entry, exactly the committed record — the negative phaseIndex did not
        // fork a second entry.
        harness.expectEqual(
          await storage.loadCheckpoints(taskId),
          <ZfaTaskCheckpoint>[memoCommitted],
          reason:
              'dedupes checkpoints by (taskId, phaseName) including negative memo phase indices: loadCheckpoints',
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
            taskId: 'ReopenTask:1',
            taskName: 'ReopenTask',
            taskVersion: 1,
            status: ZfaTaskStatus.running,
            initialWireInput: const <String, Object?>{'k': 'v'},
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
          await h1.saveCheckpoint(checkpoint);
          await closeHandle(h1);

          final h2 = await openHandle(store);
          final reopenedTask = await h2.loadTask('ReopenTask:1');
          final checkpoints = await h2.loadCheckpoints('ReopenTask:1');
          // Reopening must hand back exactly what was closed: no field is
          // lost across the serialization boundary.
          harness.expectEqual(
            reopenedTask,
            task,
            reason:
                'persists tasks and checkpoints across handle close and reopen: reopenedTask',
          );
          harness.expectEqual(
            checkpoints.single,
            checkpoint,
            reason:
                'persists tasks and checkpoints across handle close and reopen: checkpoints.single',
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

        harness.expectNull(await storage.load('reqmissing'));

        // A fresh lease on a request id the store has never seen.
        final record = ZfaIdempotencyRecord.fromTrusted(
          requestId: 'req1',
          ownerId: 'worker1',
          leaseExpiresAtMillis: 10000,
          status: ZfaIdempotencyStatus.inFlight,
          replayPolicy: ZfaReplayPolicy.safe,
          partialOutput: const <String, Object?>{'step': 1},
        );
        harness.expectTrue(await storage.tryAcquire(record, nowMillis: 0));

        // The whole record round-trips exactly as acquired: id, owner,
        // lease expiry, status, replay policy and the partial output.
        harness.expectEqual(
          await storage.load('req1'),
          record,
          reason:
              'returns null for unknown requestId and acquires fresh inFlight lease: loaded',
        );

        // The lease is stored as the LIVE boundary, not merely as data: while
        // it runs, a takeover is refused, and it is refused on the lease the
        // suite acquired — one millisecond before 10000 — so a store that
        // parked the expiry anywhere else lets this takeover through.
        final challenger = record.copyWith(ownerId: 'worker2');
        harness.expectFalse(
          await storage.tryAcquire(challenger, nowMillis: 9999),
        );
        harness.expectTrue(
          await storage.tryAcquire(challenger, nowMillis: 10000),
        );
      },
    );

    harness.test(
      'blocks safe takeover before lease expiry and allows takeover at exact expiry boundary',
      () async {
        final store = await createBackingStore();
        final storage = await openHandle(store);

        // An incumbent whose lease expired at the epoch: the acquisition
        // below takes it over only if `nowMillis` is later than 0, which is
        // what makes the instant the suite passes an observed input.
        harness.expectTrue(
          await storage.tryAcquire(
            ZfaIdempotencyRecord.fromTrusted(
              requestId: 'reqsafe',
              ownerId: 'worker0',
              leaseExpiresAtMillis: 0,
              status: ZfaIdempotencyStatus.inFlight,
              replayPolicy: ZfaReplayPolicy.safe,
            ),
            nowMillis: 0,
          ),
        );

        harness.expectTrue(
          await storage.tryAcquire(
            ZfaIdempotencyRecord.fromTrusted(
              requestId: 'reqsafe',
              ownerId: 'worker1',
              leaseExpiresAtMillis: 5000,
              status: ZfaIdempotencyStatus.inFlight,
              replayPolicy: ZfaReplayPolicy.safe,
            ),
            nowMillis: 1000,
          ),
        );

        final incumbent = ZfaIdempotencyRecord.fromTrusted(
          requestId: 'reqsafe',
          ownerId: 'worker1',
          leaseExpiresAtMillis: 5000,
          status: ZfaIdempotencyStatus.inFlight,
          replayPolicy: ZfaReplayPolicy.safe,
        );

        // 1ms prior to the lease that was acquired: blocked, and the refusal
        // writes nothing. The instant is derived from the acquired lease, so
        // the probe carries no mutable literal of its own; what it observes is
        // the refusal itself, at whatever instant is one before the lease.
        final earlyCandidate = ZfaIdempotencyRecord.fromTrusted(
          requestId: 'reqsafe',
          ownerId: 'worker2',
          leaseExpiresAtMillis: 9000,
          status: ZfaIdempotencyStatus.inFlight,
          replayPolicy: ZfaReplayPolicy.safe,
        );
        harness.expectFalse(
          await storage.tryAcquire(
            earlyCandidate,
            nowMillis: incumbent.leaseExpiresAtMillis - 1,
          ),
        );
        // A refused acquisition leaves the incumbent exactly as acquired.
        harness.expectEqual(await storage.load('reqsafe'), incumbent);

        // Exact expiry timestamp (nowMillis == leaseExpiresAtMillis): takeover
        // succeeds.
        harness.expectTrue(
          await storage.tryAcquire(earlyCandidate, nowMillis: 5000),
        );

        // The takeover stores the challenger's WHOLE record — owner, lease,
        // status and policy — not a merge with the record it displaced.
        harness.expectEqual(
          await storage.load('reqsafe'),
          earlyCandidate,
          reason:
              'blocks safe takeover before lease expiry and allows takeover at exact expiry boundary: loaded',
        );

        // ... and the challenger's lease is now THE live boundary, at an
        // absolute instant that lies past the incumbent's 5000 and before the
        // challenger's 9000: the correct store refuses a second takeover here,
        // and one that had kept the old boundary — or parked the challenger's
        // lease anywhere below 8000 — would grant it.
        final secondChallenger = earlyCandidate.copyWith(ownerId: 'worker3');
        harness.expectFalse(
          await storage.tryAcquire(secondChallenger, nowMillis: 8000),
        );
        harness.expectEqual(await storage.load('reqsafe'), earlyCandidate);
        harness.expectTrue(
          await storage.tryAcquire(
            secondChallenger,
            nowMillis: earlyCandidate.leaseExpiresAtMillis,
          ),
        );
      },
    );

    harness.test(
      'keeps an unsafe inFlight record fenced permanently, even after its lease expires',
      () async {
        final store = await createBackingStore();
        final storage = await openHandle(store);

        // A safe incumbent whose lease expired at the epoch holds the request
        // id first: the crashed worker's acquire below succeeds only because
        // its instant (1000) is at or past that expiry, which is what makes the
        // instant an observed input rather than a don't-care.
        harness.expectTrue(
          await storage.tryAcquire(
            ZfaIdempotencyRecord.fromTrusted(
              requestId: 'requnsafe',
              ownerId: 'worker0',
              leaseExpiresAtMillis: 0,
              status: ZfaIdempotencyStatus.inFlight,
              replayPolicy: ZfaReplayPolicy.safe,
            ),
            nowMillis: 0,
          ),
        );

        final crashed = ZfaIdempotencyRecord.fromTrusted(
          requestId: 'requnsafe',
          ownerId: 'workercrashed',
          leaseExpiresAtMillis: 2000,
          status: ZfaIdempotencyStatus.inFlight,
          replayPolicy: ZfaReplayPolicy.unsafe,
          partialOutput: const <String, Object?>{'intent': 'pi_123'},
        );
        harness.expectTrue(await storage.tryAcquire(crashed, nowMillis: 1000));
        // The acquired record reads back whole, spelled out independently: an
        // unsafe record's lease never gates a takeover (the policy refuses
        // first), so this read is the one contract-visible place the lease it
        // was acquired with can be observed at all.
        harness.expectEqual(
          await storage.load('requnsafe'),
          ZfaIdempotencyRecord.fromTrusted(
            requestId: 'requnsafe',
            ownerId: 'workercrashed',
            leaseExpiresAtMillis: 2000,
            status: ZfaIdempotencyStatus.inFlight,
            replayPolicy: ZfaReplayPolicy.unsafe,
            partialOutput: const <String, Object?>{'intent': 'pi_123'},
          ),
          reason:
              'keeps an unsafe inFlight record fenced permanently, even after its lease expires: acquired',
        );

        // Even far past lease expiry, unsafe inFlight must never be
        // re-acquired.
        harness.expectFalse(
          await storage.tryAcquire(
            ZfaIdempotencyRecord.fromTrusted(
              requestId: 'requnsafe',
              ownerId: 'workerrecovery',
              leaseExpiresAtMillis: crashed.leaseExpiresAtMillis,
              status: ZfaIdempotencyStatus.inFlight,
              replayPolicy: ZfaReplayPolicy.unsafe,
            ),
            nowMillis: 500000,
          ),
        );
        // The fence is not just a `false`: the crashed worker's record — and
        // the partial output an operator needs to reconcile by hand — is
        // exactly as it was left.
        harness.expectEqual(
          await storage.load('requnsafe'),
          crashed,
          reason:
              'keeps an unsafe inFlight record fenced permanently, even after its lease expires: storage.load()',
        );

        // The stored lease is real state even under the fence: the crashed
        // worker's own renewal moves it, and the moved value reads back as the
        // ABSOLUTE 9000 — spelled out, not derived from `crashed`, so the
        // lease the record was acquired with is pinned independently of what
        // renewal overwrote it with. An unsafe record's lease never gates a
        // takeover (the policy refuses first), so reading it back is the only
        // contract-visible way to observe that it was stored at all.
        harness.expectTrue(
          await storage.renew(
            requestId: 'requnsafe',
            ownerId: crashed.ownerId,
            newLeaseExpiresAtMillis: 9000,
          ),
        );
        final renewedCrashed = await storage.load('requnsafe');
        harness.expectEqual(
          renewedCrashed,
          ZfaIdempotencyRecord.fromTrusted(
            requestId: 'requnsafe',
            ownerId: 'workercrashed',
            leaseExpiresAtMillis: 9000,
            status: ZfaIdempotencyStatus.inFlight,
            replayPolicy: ZfaReplayPolicy.unsafe,
            partialOutput: const <String, Object?>{'intent': 'pi_123'},
          ),
          reason:
              'keeps an unsafe inFlight record fenced permanently, even after its lease expires: renewed',
        );
        // The fence survives the renewal unchanged: still refused at an
        // instant that would be past the ORIGINAL 2000 expiry and before the
        // renewed one — the refusal is the policy's, at any instant.
        harness.expectFalse(
          await storage.tryAcquire(
            renewedCrashed!.copyWith(ownerId: 'workerrecovery'),
            nowMillis: 8000,
          ),
        );
      },
    );

    harness.test(
      'renews the lease only for the active owner and refuses a second acquire after commit',
      () async {
        final store = await createBackingStore();
        final storage = await openHandle(store);

        final incumbent = ZfaIdempotencyRecord.fromTrusted(
          requestId: 'reqrenew',
          ownerId: 'workera',
          leaseExpiresAtMillis: 5000,
          status: ZfaIdempotencyStatus.inFlight,
          replayPolicy: ZfaReplayPolicy.safe,
        );
        harness.expectTrue(await storage.tryAcquire(incumbent, nowMillis: 0));
        harness.expectEqual(await storage.load('reqrenew'), incumbent);

        // The acquired lease is the live boundary at its ABSOLUTE magnitude: a
        // takeover offered at -1 is refused, because 5000 is still in the
        // future there. A sign-flipped lease (-5000) would already have
        // expired at -1 and would let the takeover through.
        harness.expectFalse(
          await storage.tryAcquire(
            incumbent.copyWith(ownerId: 'workerz'),
            nowMillis: -1,
          ),
        );
        harness.expectEqual(await storage.load('reqrenew'), incumbent);

        // The same renewal is offered by a non-owner and then by the owner:
        // refused for the first, accepted for the second.
        const renewedExpiry = 12000;
        harness.expectFalse(
          await storage.renew(
            requestId: 'reqrenew',
            ownerId: 'workerb',
            newLeaseExpiresAtMillis: renewedExpiry,
          ),
        );
        // A refused renewal leaves the record exactly as acquired.
        harness.expectEqual(await storage.load('reqrenew'), incumbent);

        // Owning worker can renew.
        harness.expectTrue(
          await storage.renew(
            requestId: 'reqrenew',
            ownerId: 'workera',
            newLeaseExpiresAtMillis: renewedExpiry,
          ),
        );
        // Renewal moves ONLY the expiry; owner, status and policy survive.
        final renewed = incumbent.copyWith(leaseExpiresAtMillis: renewedExpiry);
        harness.expectEqual(await storage.load('reqrenew'), renewed);

        // The renewal moved the lease PAST its original expiry, and the renewed
        // lease is itself the takeover boundary: while the record is in flight,
        // a takeover is refused at the ORIGINAL expiry and one millisecond
        // before the renewed one, and succeeds exactly at the renewed one.
        final challenger = renewed.copyWith(ownerId: 'workerd');
        harness.expectFalse(
          await storage.tryAcquire(challenger, nowMillis: 5000),
        );
        harness.expectFalse(
          await storage.tryAcquire(challenger, nowMillis: renewedExpiry - 1),
        );
        // The refused takeovers wrote nothing.
        harness.expectEqual(await storage.load('reqrenew'), renewed);
        harness.expectTrue(
          await storage.tryAcquire(challenger, nowMillis: 12000),
        );
        harness.expectEqual(await storage.load('reqrenew'), challenger);

        // The owner retakes the record at the same boundary and commits it.
        harness.expectTrue(
          await storage.tryAcquire(
            renewed.copyWith(ownerId: 'workera'),
            nowMillis: renewedExpiry,
          ),
        );
        final sealed = renewed.copyWith(
          ownerId: 'workera',
          status: ZfaIdempotencyStatus.committed,
          wireOutput: const <String, Object?>{
            'ok': true,
            'value': <String, Object?>{'id': 7},
          },
          completedAtMillis: 6000,
        );
        await storage.commit(sealed);

        // The seal is durable: a committed record reads back whole, with its
        // terminal outcome and completion time intact.
        harness.expectEqual(await storage.load('reqrenew'), sealed);

        // Renew and tryAcquire both fail once committed. Each refusal offers
        // the sealed record's own, still-unexpired lease, so the seal alone —
        // not an expired lease — is what refuses it, and neither refusal may
        // disturb the sealed record.
        harness.expectFalse(
          await storage.renew(
            requestId: 'reqrenew',
            ownerId: 'workera',
            newLeaseExpiresAtMillis: sealed.leaseExpiresAtMillis,
          ),
        );
        harness.expectEqual(await storage.load('reqrenew'), sealed);
        harness.expectFalse(
          await storage.tryAcquire(
            sealed.copyWith(status: ZfaIdempotencyStatus.inFlight),
            nowMillis: 19000,
          ),
        );
        harness.expectEqual(await storage.load('reqrenew'), sealed);

        // The seal carries the completion time it was given: compaction keeps
        // the record against a cutoff before it and evicts it against one
        // after. A second, earlier seal completed at 4000 makes the first
        // cutoff load-bearing from both sides — 5000 evicts the earlier seal
        // and keeps this one, while a sign-flipped cutoff (-5000) evicts
        // nothing at all.
        await storage.commit(
          sealed.copyWith(
            requestId: 'reqrenewearlier',
            wireOutput: const <String, Object?>{
              'ok': true,
              'value': <String, Object?>{'id': 6},
            },
            completedAtMillis: 4000,
          ),
        );
        harness.expectEqual(
          await storage.compactExpired(beforeMillis: 5000),
          1,
          reason:
              'renews the lease only for the active owner and refuses a second acquire after commit: earlier seal evicted',
        );
        harness.expectNull(await storage.load('reqrenewearlier'));
        harness.expectEqual(await storage.load('reqrenew'), sealed);
        harness.expectEqual(
          await storage.compactExpired(beforeMillis: 7000),
          1,
        );
        harness.expectNull(await storage.load('reqrenew'));
      },
    );

    harness.test(
      'release removes inFlight record only for matching owner and never removes committed records',
      () async {
        final store = await createBackingStore();
        final storage = await openHandle(store);

        final inFlight = ZfaIdempotencyRecord.fromTrusted(
          requestId: 'reqrel',
          ownerId: 'owner1',
          leaseExpiresAtMillis: 5000,
          status: ZfaIdempotencyStatus.inFlight,
          replayPolicy: ZfaReplayPolicy.safe,
        );
        harness.expectTrue(await storage.tryAcquire(inFlight, nowMillis: 0));
        harness.expectEqual(await storage.load('reqrel'), inFlight);

        // Mismatched owner does not delete.
        await storage.release('reqrel', ownerId: 'ownerother');
        harness.expectEqual(await storage.load('reqrel'), inFlight);

        // Matching owner deletes, and the lease goes with the record: the
        // request id is free again, so the same lease can be acquired afresh
        // at an instant that an unexpired incumbent would have refused.
        await storage.release('reqrel', ownerId: 'owner1');
        harness.expectNull(await storage.load('reqrel'));
        harness.expectTrue(await storage.tryAcquire(inFlight, nowMillis: 0));
        harness.expectEqual(await storage.load('reqrel'), inFlight);
        // ... and the fresh lease is live at its ABSOLUTE magnitude: a
        // contender is refused at 4999 — one millisecond before the 5000 the
        // lease was acquired with, spelled independently so a sign-flipped
        // lease (-5000), already expired at 4999, cannot hide behind a probe
        // derived from it — and takes over exactly at 5000.
        final contender = inFlight.copyWith(ownerId: 'ownerother');
        harness.expectFalse(
          await storage.tryAcquire(contender, nowMillis: 4999),
        );
        harness.expectEqual(await storage.load('reqrel'), inFlight);
        harness.expectTrue(
          await storage.tryAcquire(contender, nowMillis: 5000),
        );
        harness.expectEqual(await storage.load('reqrel'), contender);

        // Committed records cannot be released.
        final sealed = contender.copyWith(
          requestId: 'reqsealed',
          status: ZfaIdempotencyStatus.committed,
          replayPolicy: ZfaReplayPolicy.unsafe,
          wireOutput: const <String, Object?>{
            'ok': true,
            'value': <String, Object?>{},
          },
          completedAtMillis: 2000,
        );
        await storage.commit(sealed);
        await storage.release('reqsealed', ownerId: sealed.ownerId);
        // ... and the refused release leaves the sealed record intact,
        // completion time and lease included.
        harness.expectEqual(await storage.load('reqsealed'), sealed);

        // The completion time survived the refused release: a second, earlier
        // seal completed at 500 makes the first cutoff partition from both
        // sides — 1000 evicts the earlier seal and keeps this one, while a
        // sign-flipped cutoff (-1000) evicts nothing.
        await storage.commit(
          sealed.copyWith(
            requestId: 'reqsealedearlier',
            completedAtMillis: 500,
          ),
        );
        harness.expectEqual(
          await storage.compactExpired(beforeMillis: 1000),
          1,
          reason:
              'release removes inFlight record only for matching owner and never removes committed records: earlier seal evicted',
        );
        harness.expectNull(await storage.load('reqsealedearlier'));
        harness.expectEqual(await storage.load('reqsealed'), sealed);
        harness.expectEqual(
          await storage.compactExpired(beforeMillis: 3000),
          1,
        );
        harness.expectNull(await storage.load('reqsealed'));
      },
    );

    harness.test(
      'compactExpired evicts committed records strictly older than beforeMillis while preserving boundary and inFlight records',
      () async {
        final store = await createBackingStore();
        final storage = await openHandle(store);

        final oldRecord = ZfaIdempotencyRecord.fromTrusted(
          requestId: 'oldcommitted',
          ownerId: 'w1',
          leaseExpiresAtMillis: 5000,
          status: ZfaIdempotencyStatus.committed,
          replayPolicy: ZfaReplayPolicy.unsafe,
          wireOutput: const <String, Object?>{
            'ok': true,
            'value': <String, Object?>{},
          },
          completedAtMillis: 1000,
        );
        await storage.commit(oldRecord);
        final boundaryRecord = ZfaIdempotencyRecord.fromTrusted(
          requestId: 'boundarycommitted',
          ownerId: 'w1',
          leaseExpiresAtMillis: 5000,
          status: ZfaIdempotencyStatus.committed,
          replayPolicy: ZfaReplayPolicy.unsafe,
          wireOutput: const <String, Object?>{
            'ok': true,
            'value': <String, Object?>{},
          },
          completedAtMillis: 2000,
        );
        await storage.commit(boundaryRecord);
        // A fresh lease on the boundary id, offered only AFTER the cutoff that
        // must have evicted the seal: a committed record refuses every
        // acquire, so a grant proves the eviction really happened.
        final freshAfterEviction = ZfaIdempotencyRecord.fromTrusted(
          requestId: 'boundarycommitted',
          ownerId: 'w2',
          leaseExpiresAtMillis: 9999,
          status: ZfaIdempotencyStatus.inFlight,
          replayPolicy: ZfaReplayPolicy.safe,
        );
        await storage.tryAcquire(
          ZfaIdempotencyRecord.fromTrusted(
            requestId: 'activeinflight',
            ownerId: 'w0',
            leaseExpiresAtMillis: 0,
            status: ZfaIdempotencyStatus.inFlight,
            replayPolicy: ZfaReplayPolicy.safe,
          ),
          nowMillis: 0,
        );
        harness.expectTrue(
          await storage.tryAcquire(
            ZfaIdempotencyRecord.fromTrusted(
              requestId: 'activeinflight',
              ownerId: 'w1',
              leaseExpiresAtMillis: 500,
              status: ZfaIdempotencyStatus.inFlight,
              replayPolicy: ZfaReplayPolicy.unsafe,
            ),
            nowMillis: 100,
          ),
        );

        // Compaction is judged against each record's OWN completion time. Every
        // assertion below is ONE statement over a combined observable, so no
        // clause has a twin elsewhere that could carry a deleted assertion:
        //
        //   cutoff 1000 -> 0 evicted and the oldest record (completed AT it)
        //                  is still there.
        //   cutoff 1001 -> exactly 1 evicted: the oldest is gone AND the later
        //                  record is intact — which record went is pinned.
        //   cutoff 2000 -> 0 evicted and the survivor (completed AT it) still
        //                  there.
        //   cutoff 2001 -> exactly 1 evicted, and that record is gone.
        //
        // A backend that evicts nothing, evicts the wrong record, evicts a
        // record completed AT the cutoff, or miscounts fails exactly one of
        // these; none restates another.
        const reason =
            'compactExpired evicts committed records strictly older than beforeMillis while preserving boundary and inFlight records';

        harness.expectEqual(
          [
            await storage.compactExpired(beforeMillis: 1000),
            await storage.load('oldcommitted') == oldRecord,
          ],
          [0, true],
          reason:
              '$reason: nothing is strictly older than the oldest completion, '
              'so the record completed AT the cutoff is still there',
        );

        harness.expectEqual(
          [
            await storage.compactExpired(beforeMillis: 1001),
            await storage.load('oldcommitted'),
            await storage.load('boundarycommitted') == boundaryRecord,
          ],
          [1, null, true],
          reason:
              '$reason: exactly the record completed at the earlier stamp is '
              'older than the cutoff just past it — it is gone and the later record is intact',
        );

        harness.expectEqual(
          [
            await storage.compactExpired(beforeMillis: 2000),
            await storage.load('boundarycommitted') == boundaryRecord,
          ],
          [0, true],
          reason:
              '$reason: the survivor completed AT this cutoff, so it is not '
              'older and is still there afterwards',
        );

        harness.expectEqual(
          [
            await storage.compactExpired(beforeMillis: 2001),
            await storage.load('boundarycommitted'),
            // An evicted seal no longer fences: the same id acquires fresh.
            await storage.tryAcquire(freshAfterEviction, nowMillis: 9000),
          ],
          [1, null, true],
          reason:
              '$reason: exactly the last committed record is older than the '
              'cutoff just past its stamp — it is gone, so its id no longer refuses a fresh acquire',
        );

        // The in-flight lease was never eviction material at any cutoff, and is
        // proven intact by an operation only its live owner can perform: a
        // renewal that a backend which dropped or damaged the lease refuses,
        // whose effect is read back on the lease itself.
        harness.expectEqual(
          [
            await storage.load('activeinflight'),
            await storage.renew(
              requestId: 'activeinflight',
              ownerId: 'w1',
              newLeaseExpiresAtMillis: 600,
            ),
            (await storage.load('activeinflight'))!.leaseExpiresAtMillis,
          ],
          [
            ZfaIdempotencyRecord.fromTrusted(
              requestId: 'activeinflight',
              ownerId: 'w1',
              leaseExpiresAtMillis: 500,
              status: ZfaIdempotencyStatus.inFlight,
              replayPolicy: ZfaReplayPolicy.unsafe,
            ),
            true,
            600,
          ],
          reason:
              '$reason: the in flight lease survives every cutoff and its '
              'owner can still renew it',
        );
      },
    );

    if (closeHandle != null) {
      harness.test(
        'persists committed outputs and unsafe crash fences across handle close and reopen',
        () async {
          final store = await createBackingStore();
          final h1 = await openHandle(store);

          final committed = ZfaIdempotencyRecord.fromTrusted(
            requestId: 'reopencommitted',
            ownerId: 'w1',
            leaseExpiresAtMillis: 5000,
            status: ZfaIdempotencyStatus.committed,
            replayPolicy: ZfaReplayPolicy.unsafe,
            wireOutput: const <String, Object?>{
              'ok': true,
              'value': <String, Object?>{'receipt': 'r1'},
            },
            completedAtMillis: 3000,
          );
          await h1.commit(committed);
          // The first handle wrote real state: read it back whole before the
          // close, so the reopen below is proven to preserve rather than to
          // invent it.
          harness.expectEqual(
            await h1.load('reopencommitted'),
            committed,
            reason:
                'persists committed outputs and unsafe crash fences across handle close and reopen: h1 committed before close',
          );
          final fenced = ZfaIdempotencyRecord.fromTrusted(
            requestId: 'reopenfenced',
            ownerId: 'w1',
            leaseExpiresAtMillis: 2000,
            status: ZfaIdempotencyStatus.inFlight,
            replayPolicy: ZfaReplayPolicy.unsafe,
            partialOutput: const <String, Object?>{'intent': 'pi_1'},
          );
          harness.expectTrue(
            await h1.tryAcquire(
              ZfaIdempotencyRecord.fromTrusted(
                requestId: 'reopenfenced',
                ownerId: 'w0',
                leaseExpiresAtMillis: 0,
                status: ZfaIdempotencyStatus.inFlight,
                replayPolicy: ZfaReplayPolicy.safe,
              ),
              nowMillis: 0,
            ),
          );
          harness.expectTrue(await h1.tryAcquire(fenced, nowMillis: 1000));
          // The takeover installed the UNSAFE fence rather than leaving the
          // earlier safe lease in place: at an instant where that safe lease
          // (expiry 0) would have granted a takeover, the fence refuses one.
          // Only a read taken BEFORE the close can observe this — the fence's
          // survival across the reopen is asserted separately below.
          harness.expectEqual(
            [
              await h1.load('reopenfenced') == fenced,
              await h1.tryAcquire(
                ZfaIdempotencyRecord.fromTrusted(
                  requestId: 'reopenfenced',
                  ownerId: 'w9',
                  leaseExpiresAtMillis: 9999,
                  status: ZfaIdempotencyStatus.inFlight,
                  replayPolicy: ZfaReplayPolicy.safe,
                ),
                nowMillis: 1,
              ),
            ],
            [true, false],
            reason:
                'persists committed outputs and unsafe crash fences across handle close and reopen: h1 fenced before close',
          );
          await closeHandle(h1);

          final h2 = await openHandle(store);
          // The reopened handle hands back exactly what was committed, spelled
          // independently: completion time and lease are pinned against
          // absolute values, so a store that lost or altered either across the
          // serialization boundary — and a sign flip in the literals that
          // built the record — cannot hide behind a self-referential check.
          harness.expectEqual(
            await h2.load('reopencommitted'),
            ZfaIdempotencyRecord.fromTrusted(
              requestId: 'reopencommitted',
              ownerId: 'w1',
              leaseExpiresAtMillis: 5000,
              status: ZfaIdempotencyStatus.committed,
              replayPolicy: ZfaReplayPolicy.unsafe,
              wireOutput: const <String, Object?>{
                'ok': true,
                'value': <String, Object?>{'receipt': 'r1'},
              },
              completedAtMillis: 3000,
            ),
            reason:
                'persists committed outputs and unsafe crash fences across handle close and reopen: loaded',
          );
          // An unsafe in-flight record stays fenced across the reopen: the
          // crash fence is durable state, not process memory — and the lease
          // it was fenced with reads back as the absolute 2000 it was given.
          harness.expectEqual(
            await h2.load('reopenfenced'),
            ZfaIdempotencyRecord.fromTrusted(
              requestId: 'reopenfenced',
              ownerId: 'w1',
              leaseExpiresAtMillis: 2000,
              status: ZfaIdempotencyStatus.inFlight,
              replayPolicy: ZfaReplayPolicy.unsafe,
              partialOutput: const <String, Object?>{'intent': 'pi_1'},
            ),
            reason:
                'persists committed outputs and unsafe crash fences across handle close and reopen: h2.load()',
          );
          harness.expectFalse(
            await h2.tryAcquire(
              ZfaIdempotencyRecord.fromTrusted(
                requestId: 'reopenfenced',
                ownerId: 'w2',
                leaseExpiresAtMillis: fenced.leaseExpiresAtMillis,
                status: ZfaIdempotencyStatus.inFlight,
                replayPolicy: ZfaReplayPolicy.unsafe,
              ),
              nowMillis: 500000,
            ),
          );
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

        harness.expectEqual(
          await storage.maxSequence(),
          0,
          reason:
              'starts at maxSequence 0 with empty readAll and readUncommitted: storage.maxSequence()',
        );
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
          intentDigest: 'digest0001',
          wirePayload: const <String, Object?>{'orderId': 'ord1'},
          replaySafe: true,
          status: ZfaWalStatus.pending,
        );
        final r2 = ZfaWalRecord.fromTrusted(
          sequence: 2,
          intentName: 'ChargeCardIntent',
          intentDigest: 'digest0002',
          wirePayload: const <String, Object?>{
            'orderId': 'ord1',
            'cents': '500',
          },
          replaySafe: false,
          status: ZfaWalStatus.pending,
        );
        final r3 = ZfaWalRecord.fromTrusted(
          sequence: 3,
          intentName: 'NotifyUserIntent',
          intentDigest: 'digest0003',
          wirePayload: const <String, Object?>{'orderId': 'ord1'},
          replaySafe: true,
          status: ZfaWalStatus.pending,
        );

        await storage.append(r1);
        await storage.append(r2);
        await storage.append(r3);

        harness.expectEqual(
          await storage.maxSequence(),
          3,
          reason:
              'appends WAL records, tracks maxSequence, marks committed, and compacts through sequenceNumber: storage.maxSequence()',
        );
        harness.expectHasLength(await storage.readAll(), 3);
        // Every appended record round-trips whole: the intent name and digest
        // (the storage key), the replay-safety flag and the payload are stored
        // exactly as journaled.
        harness.expectEqual(await storage.readAll(), <ZfaWalRecord>[
          r1,
          r2,
          r3,
        ]);
        harness.expectEqual(await storage.readUncommitted(), <ZfaWalRecord>[
          r1,
          r2,
          r3,
        ]);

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
        // Committing r1 changes ONLY its status: every other field of every
        // record in the log is exactly what was appended.
        harness.expectEqual(all, <ZfaWalRecord>[
          r1.copyWith(status: ZfaWalStatus.committed),
          r2,
          r3,
        ]);

        // Compact inclusive through sequence 2 -> only sequence 3 remains.
        await storage.compactThrough(2);
        final afterCompact = await storage.readAll();
        harness.expectEqual(
          afterCompact,
          <ZfaWalRecord>[r3],
          reason:
              'appends WAL records, tracks maxSequence, marks committed, and compacts through sequenceNumber: afterCompact',
        );
      },
    );

    harness.test(
      'markCommitted is idempotent and compactThrough is monotonic and never resurrects',
      () async {
        final store = await createBackingStore();
        final storage = await openHandle(store);

        final r1 = ZfaWalRecord.fromTrusted(
          sequence: 1,
          intentName: 'CreateOrderIntent',
          intentDigest: 'digest0001',
          wirePayload: const <String, Object?>{'orderId': 'ord1'},
          replaySafe: true,
          status: ZfaWalStatus.pending,
        );
        final r2 = ZfaWalRecord.fromTrusted(
          sequence: 2,
          intentName: 'ChargeCardIntent',
          intentDigest: 'digest0002',
          wirePayload: const <String, Object?>{'orderId': 'ord1'},
          replaySafe: false,
          status: ZfaWalStatus.pending,
        );
        await storage.append(r1);
        await storage.append(r2);

        // markCommitted is idempotent: a second marking of the SAME record is
        // a no-op — it neither throws nor duplicates nor regresses the status,
        // and the still-pending record is the only uncommitted one left.
        await storage.markCommitted(r1.recordId);
        await storage.markCommitted(r1.recordId);
        harness.expectEqual(
          await storage.readUncommitted(),
          <ZfaWalRecord>[r2],
          reason:
              'markCommitted is idempotent and compactThrough is monotonic and never resurrects: readUncommitted after double markCommitted',
        );
        harness.expectEqual(
          (await storage.readAll()).map((r) => r.status).toList(),
          <ZfaWalStatus>[ZfaWalStatus.committed, ZfaWalStatus.pending],
          reason:
              'markCommitted is idempotent and compactThrough is monotonic and never resurrects: statuses after double markCommitted',
        );

        // Compaction drops the committed prefix and never resurrects it; the
        // high-water mark is monotonic, so a later append continues PAST the
        // compacted sequence rather than reusing it.
        await storage.compactThrough(1);
        harness.expectEqual(
          await storage.readAll(),
          <ZfaWalRecord>[r2],
          reason:
              'markCommitted is idempotent and compactThrough is monotonic and never resurrects: readAll after compactThrough(1)',
        );
        final r3 = ZfaWalRecord.fromTrusted(
          sequence: 3,
          intentName: 'NotifyUserIntent',
          intentDigest: 'digest0003',
          wirePayload: const <String, Object?>{'orderId': 'ord1'},
          replaySafe: true,
          status: ZfaWalStatus.pending,
        );
        await storage.append(r3);
        // The compacted sequence 1 is gone for good (no resurrection) and the
        // high-water mark advanced to 3, not back to 1.
        harness.expectEqual(
          await storage.maxSequence(),
          3,
          reason:
              'markCommitted is idempotent and compactThrough is monotonic and never resurrects: maxSequence after append past a compacted prefix',
        );
        harness.expectEqual(
          await storage.readAll(),
          <ZfaWalRecord>[r2, r3],
          reason:
              'markCommitted is idempotent and compactThrough is monotonic and never resurrects: readAll after append past a compacted prefix',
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
            intentDigest: 'digest0007',
            wirePayload: const <String, Object?>{'sku': 'SKU7'},
            replaySafe: true,
            status: ZfaWalStatus.pending,
          );
          await h1.append(rec);
          await closeHandle(h1);

          final h2 = await openHandle(store);
          harness.expectEqual(
            await h2.maxSequence(),
            7,
            reason:
                'retains uncommitted records and maxSequence across handle close and reopen: h2.maxSequence()',
          );
          final pending = await h2.readUncommitted();
          harness.expectEqual(
            pending.single,
            rec,
            reason:
                'retains uncommitted records and maxSequence across handle close and reopen: pending.single',
          );
          harness.expectEqual(
            await h2.readAll(),
            <ZfaWalRecord>[rec],
            reason:
                'retains uncommitted records and maxSequence across handle close and reopen: h2.readAll()',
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
          entryId: 'out1',
          entityType: 'Order',
          entityKeyWire: const <String, Object?>{'id': 'ord1'},
          requestId: 'req1',
          patchWire: const <String, Object?>{'status': 'paid'},
          createdAtMillis: 0,
        );
        final e2 = ZfaOutboxEntry.fromTrusted(
          entryId: 'out2',
          entityType: 'Order',
          entityKeyWire: const <String, Object?>{
            'tenantId': 't1',
            'id': 'ord2',
          },
          requestId: 'req2',
          patchWire: const <String, Object?>{'status': 'shipped'},
          createdAtMillis: 0,
        );

        await storage.enqueue(e1);
        await storage.enqueue(e2);

        final pending1 = await storage.readPending();
        // Every enqueued entry round-trips whole and in FIFO order: entity
        // type, key, request id, patch and creation time are stored exactly
        // as enqueued.
        harness.expectEqual(
          pending1,
          <ZfaOutboxEntry>[e1, e2],
          reason:
              'enqueues pending entries in FIFO order, marks delivered, replaces pending, and compacts delivered: pending1',
        );

        await storage.markDelivered('out1');
        // Idempotent duplicate markDelivered call must not throw.
        await storage.markDelivered('out1');

        final pending2 = await storage.readPending();
        // Delivering one entry leaves the others exactly as they were.
        harness.expectEqual(
          pending2,
          <ZfaOutboxEntry>[e2],
          reason:
              'enqueues pending entries in FIFO order, marks delivered, replaces pending, and compacts delivered: pending2',
        );

        await storage.compactDelivered();
        final afterCompact = await storage.readPending();
        harness.expectEqual(
          afterCompact,
          <ZfaOutboxEntry>[e2],
          reason:
              'enqueues pending entries in FIFO order, marks delivered, replaces pending, and compacts delivered: afterCompact',
        );

        final replacement = ZfaOutboxEntry.fromTrusted(
          entryId: 'outmerged',
          entityType: 'Order',
          entityKeyWire: const <String, Object?>{'id': 'ord2'},
          requestId: 'reqmerged',
          patchWire: const <String, Object?>{'status': 'delivered'},
          createdAtMillis: 0,
        );
        await storage.replacePending(<ZfaOutboxEntry>[replacement]);

        final pending3 = await storage.readPending();
        harness.expectEqual(
          pending3,
          <ZfaOutboxEntry>[replacement],
          reason:
              'enqueues pending entries in FIFO order, marks delivered, replaces pending, and compacts delivered: pending3',
        );
      },
    );

    if (closeHandle != null) {
      harness.test(
        'persists pending entries and delivered tombstones across handle close and reopen',
        () async {
          final store = await createBackingStore();
          final h1 = await openHandle(store);

          final delivered = ZfaOutboxEntry.fromTrusted(
            entryId: 'outdelivered',
            entityType: 'Order',
            entityKeyWire: const <String, Object?>{'id': 'ord10'},
            requestId: 'req10',
            patchWire: const <String, Object?>{'step': '1'},
            createdAtMillis: 0,
          );
          await h1.enqueue(delivered);
          final pending = ZfaOutboxEntry.fromTrusted(
            entryId: 'outpending',
            entityType: 'Order',
            entityKeyWire: const <String, Object?>{'id': 'ord11'},
            requestId: 'req11',
            patchWire: const <String, Object?>{'step': '2'},
            createdAtMillis: 0,
          );
          await h1.enqueue(pending);
          // Both entries are pending, in FIFO order, with their creation
          // times stored verbatim, before anything is delivered.
          final beforeDelivery = await h1.readPending();
          harness.expectEqual(
            beforeDelivery,
            <ZfaOutboxEntry>[delivered, pending],
            reason:
                'persists pending entries and delivered tombstones across handle close and reopen: beforeDelivery',
          );
          await h1.markDelivered('outdelivered');
          await closeHandle(h1);

          final h2 = await openHandle(store);
          final reopened = await h2.readPending();
          // The pending entry survives the reopen whole, and the delivered
          // tombstone survives with it: re-marking the delivered id is a
          // no-op, and a compaction on the reopened handle drops nothing
          // that is still pending.
          harness.expectEqual(
            reopened,
            <ZfaOutboxEntry>[pending],
            reason:
                'persists pending entries and delivered tombstones across handle close and reopen: reopened',
          );
          await h2.markDelivered('outdelivered');
          harness.expectEqual(await h2.readPending(), <ZfaOutboxEntry>[
            pending,
          ]);
          await h2.compactDelivered();
          harness.expectEqual(await h2.readPending(), <ZfaOutboxEntry>[
            pending,
          ]);
        },
      );
    }
  });
}
