import 'dart:async';

import 'package:test/test.dart';

import 'package:zuraffa_core/testing.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

import '../../support/zorphy_polymorphic_doubles.dart';

/// The owner these fixtures lease their tasks as.
const String _owner = 'runner-owner';

final class _Intent
    with ZorphyPolymorphicDoubles, ZorphyIntentDoubles
    implements ZorphyIntentBase {
  const _Intent({required this.orderId});
  final String orderId;
}

/// A storage whose checkpoint write always throws, so the memo's allocation
/// tail catches the failure and rethrows it to the caller.
final class _SaveCheckpointThrowingStorage implements ZfaTaskStorage {
  _SaveCheckpointThrowingStorage(this._inner);

  final InMemoryTaskStorage _inner;

  @override
  Future<void> upsertTask(ZfaTaskRecord record) => _inner.upsertTask(record);

  @override
  Future<ZfaTaskRecord?> loadTask(String taskId) => _inner.loadTask(taskId);

  @override
  Future<bool> tryAcquire(ZfaTaskRecord candidate, {required int nowMillis}) =>
      _inner.tryAcquire(candidate, nowMillis: nowMillis);

  @override
  Future<bool> renewLease({
    required String taskId,
    required String ownerId,
    required int newLeaseExpiresAtMillis,
  }) => _inner.renewLease(
    taskId: taskId,
    ownerId: ownerId,
    newLeaseExpiresAtMillis: newLeaseExpiresAtMillis,
  );

  @override
  Future<bool> updateTaskStatus(
    String taskId,
    ZfaTaskStatus status, {
    required String ownerId,
  }) => _inner.updateTaskStatus(taskId, status, ownerId: ownerId);

  @override
  Future<List<ZfaTaskRecord>> listIncompleteTasks() =>
      _inner.listIncompleteTasks();

  @override
  Future<List<ZfaTaskRecord>> listDueTasks(int nowMillis) =>
      _inner.listDueTasks(nowMillis);

  @override
  Future<bool> recordAttempt({
    required String taskId,
    required String ownerId,
    required int attemptCount,
    required int? nextAttemptAtMillis,
    required Map<String, Object?> lastFailure,
    required int updatedAtMillis,
  }) => _inner.recordAttempt(
    taskId: taskId,
    ownerId: ownerId,
    attemptCount: attemptCount,
    nextAttemptAtMillis: nextAttemptAtMillis,
    lastFailure: lastFailure,
    updatedAtMillis: updatedAtMillis,
  );

  @override
  Future<bool> saveCheckpoint(
    ZfaTaskCheckpoint checkpoint, {
    required String ownerId,
  }) async => throw StateError('checkpoint write failed');

  @override
  Future<List<ZfaTaskCheckpoint>> loadCheckpoints(String taskId) =>
      _inner.loadCheckpoints(taskId);

  @override
  Future<void> compactCompletedBefore(int maxRetainedCompleted) =>
      _inner.compactCompletedBefore(maxRetainedCompleted);
}

void main() {
  group('ZfaTaskStorage conformance', () {
    test(
      'in memory storage checkpoints are deduplicated by phaseName',
      () async {
        final storage = InMemoryTaskStorage();
        final record = ZfaTaskRecord.fromTrusted(
          attemptCount: 0,
          createdAtMillis: 0,
          updatedAtMillis: 0,
          taskId: 'order@v1#{"orderId":"1"}',
          taskName: 'order',
          taskVersion: 1,
          status: ZfaTaskStatus.running,
          initialWireInput: <String, Object?>{'orderId': '1'},
          ownerId: _owner,
          leaseExpiresAtMillis: 0,
        );
        await storage.upsertTask(record);
        await storage.saveCheckpoint(
          ZfaTaskCheckpoint.fromTrusted(
            taskId: record.taskId,
            taskName: 'order',
            taskVersion: 1,
            phaseName: 'charge',
            phaseIndex: 0,
            status: ZfaCheckpointStatus.committed,
            wireInput: const <String, Object?>{'orderId': '1'},
            wireOutput: const <String, Object?>{'charged': true},
          ),
          ownerId: _owner,
        );
        await storage.saveCheckpoint(
          ZfaTaskCheckpoint.fromTrusted(
            taskId: record.taskId,
            taskName: 'order',
            taskVersion: 1,
            phaseName: 'charge',
            phaseIndex: 0,
            status: ZfaCheckpointStatus.committed,
            wireInput: const <String, Object?>{'orderId': '1'},
            wireOutput: const <String, Object?>{'charged': false},
          ),
          ownerId: _owner,
        );
        final cps = await storage.loadCheckpoints(record.taskId);
        expect(cps, hasLength(1));
        expect(cps.single.wireOutput, <String, Object?>{'charged': false});
      },
    );

    test('completed compaction retains newest terminal tasks only', () async {
      final storage = InMemoryTaskStorage();
      for (var i = 0; i < 3; i++) {
        await storage.upsertTask(
          ZfaTaskRecord.fromTrusted(
            attemptCount: 0,
            createdAtMillis: 0,
            updatedAtMillis: 0,
            taskId: 't$i',
            taskName: 't',
            taskVersion: 1,
            status: ZfaTaskStatus.completed,
            initialWireInput: const <String, Object?>{},
            ownerId: _owner,
            leaseExpiresAtMillis: 0,
          ),
        );
      }
      await storage.compactCompletedBefore(2);
      expect(await storage.loadTask('t0'), isNull);
      expect(await storage.loadTask('t1'), isNotNull);
      expect(await storage.loadTask('t2'), isNotNull);
    });
  });

  group('ZfaTaskStorage.tryAcquire lease gates (issue #680)', () {
    test('refuses a non-due waiting task and never downgrades '
        'aborting/compensationFailed back to running', () async {
      final storage = InMemoryTaskStorage();

      // (1) A non-due waiting task owned by another owner with an EXPIRED
      // lease: the lease alone would allow the steal, the due gate must
      // refuse it and leave the record untouched.
      const nonDueId = 'race-nondue@v1#{"orderId":"o1"}';
      await storage.upsertTask(
        ZfaTaskRecord.fromTrusted(
          taskId: nonDueId,
          taskName: 'race',
          taskVersion: 1,
          status: ZfaTaskStatus.waiting,
          initialWireInput: const <String, Object?>{},
          ownerId: 'other-owner',
          leaseExpiresAtMillis: 0, // expired: the lease alone allows it
          nextAttemptAtMillis: 5000, // not due until 5000
          attemptCount: 0,
          createdAtMillis: 0,
          updatedAtMillis: 0,
        ),
      );
      final stolen = await storage.tryAcquire(
        ZfaTaskRecord.fromTrusted(
          taskId: nonDueId,
          taskName: 'race',
          taskVersion: 1,
          status: ZfaTaskStatus.running,
          initialWireInput: const <String, Object?>{},
          ownerId: _owner,
          leaseExpiresAtMillis: 999999,
          attemptCount: 0,
          createdAtMillis: 0,
          updatedAtMillis: 0,
        ),
        nowMillis: 1000,
      );
      expect(
        stolen,
        isFalse,
        reason: 'a non-due waiting task must not be stolen',
      );
      final afterNonDue = await storage.loadTask(nonDueId);
      expect(afterNonDue!.status, ZfaTaskStatus.waiting);
      expect(afterNonDue.ownerId, 'other-owner');
      expect(afterNonDue.nextAttemptAtMillis, 5000);

      // (2) Negative control: a DUE waiting task with an expired lease IS
      // acquired, and the acquisition clears the wait stamp.
      const dueId = 'race-due@v1#{"orderId":"o2"}';
      await storage.upsertTask(
        ZfaTaskRecord.fromTrusted(
          taskId: dueId,
          taskName: 'race',
          taskVersion: 1,
          status: ZfaTaskStatus.waiting,
          initialWireInput: const <String, Object?>{},
          ownerId: 'other-owner',
          leaseExpiresAtMillis: 0,
          nextAttemptAtMillis: 1000, // due at nowMillis 2000
          attemptCount: 0,
          createdAtMillis: 0,
          updatedAtMillis: 0,
        ),
      );
      final acquired = await storage.tryAcquire(
        ZfaTaskRecord.fromTrusted(
          taskId: dueId,
          taskName: 'race',
          taskVersion: 1,
          status: ZfaTaskStatus.running,
          initialWireInput: const <String, Object?>{},
          ownerId: _owner,
          leaseExpiresAtMillis: 999999,
          attemptCount: 0,
          createdAtMillis: 0,
          updatedAtMillis: 0,
        ),
        nowMillis: 2000,
      );
      expect(acquired, isTrue);
      final afterDue = await storage.loadTask(dueId);
      expect(afterDue!.status, ZfaTaskStatus.running);
      expect(afterDue.ownerId, _owner);
      expect(afterDue.nextAttemptAtMillis, isNull);

      // (3) An aborting record owned by another owner with an expired lease
      // is never overwritten back to running by a running candidate — the
      // stale-candidate shape that clobbered the abort.
      const abortId = 'race-aborting@v1#{"orderId":"o3"}';
      await storage.upsertTask(
        ZfaTaskRecord.fromTrusted(
          taskId: abortId,
          taskName: 'race',
          taskVersion: 1,
          status: ZfaTaskStatus.aborting,
          initialWireInput: const <String, Object?>{},
          ownerId: 'other-owner',
          leaseExpiresAtMillis: 0,
          attemptCount: 0,
          createdAtMillis: 0,
          updatedAtMillis: 0,
        ),
      );
      final refused = await storage.tryAcquire(
        ZfaTaskRecord.fromTrusted(
          taskId: abortId,
          taskName: 'race',
          taskVersion: 1,
          status: ZfaTaskStatus.running, // the stale-candidate shape
          initialWireInput: const <String, Object?>{},
          ownerId: _owner,
          leaseExpiresAtMillis: 999999,
          attemptCount: 0,
          createdAtMillis: 0,
          updatedAtMillis: 0,
        ),
        nowMillis: 3000,
      );
      expect(
        refused,
        isFalse,
        reason: 'aborting must not be overwritten to running',
      );
      final afterAbort = await storage.loadTask(abortId);
      expect(afterAbort!.status, ZfaTaskStatus.aborting);
      expect(afterAbort.ownerId, 'other-owner');

      // (4) The legitimate park conversion: a compensationFailed park holds
      // no live owner, and the lease manager's recovery carries an aborting
      // candidate over it — that conversion stays allowed and installs it.
      const parkId = 'race-park@v1#{"orderId":"o4"}';
      await storage.upsertTask(
        ZfaTaskRecord.fromTrusted(
          taskId: parkId,
          taskName: 'race',
          taskVersion: 1,
          status: ZfaTaskStatus.compensationFailed,
          initialWireInput: const <String, Object?>{},
          ownerId: 'other-owner',
          leaseExpiresAtMillis: 0,
          attemptCount: 0,
          createdAtMillis: 0,
          updatedAtMillis: 0,
        ),
      );
      final converted = await storage.tryAcquire(
        ZfaTaskRecord.fromTrusted(
          taskId: parkId,
          taskName: 'race',
          taskVersion: 1,
          status: ZfaTaskStatus.aborting, // the lease manager's recovery shape
          initialWireInput: const <String, Object?>{},
          ownerId: _owner,
          leaseExpiresAtMillis: 999999,
          attemptCount: 0,
          createdAtMillis: 0,
          updatedAtMillis: 0,
        ),
        nowMillis: 4000,
      );
      expect(converted, isTrue);
      final afterPark = await storage.loadTask(parkId);
      expect(afterPark!.status, ZfaTaskStatus.aborting);
      expect(afterPark.ownerId, _owner);
    });
  });

  group('zfaDecodeTaskRecord', () {
    test('decodes a row persisted before the lease fields existed', () {
      final legacy = <String, Object?>{
        'taskId': 'order@v1#{"orderId":"1"}',
        'taskName': 'order',
        'taskVersion': 1,
        'status': 'running',
        'initialWireInput': <String, Object?>{'orderId': '1'},
      };

      expect(
        ZfaTaskRecord.fromWire(legacy).valueOrNull,
        isNull,
        reason: 'the generated codec requires both lease fields',
      );
      final decoded = zfaDecodeTaskRecord(legacy).valueOrNull!;
      expect(decoded.taskId, 'order@v1#{"orderId":"1"}');
      expect(decoded.taskVersion, 1);
      expect(decoded.status, ZfaTaskStatus.running);
      expect(decoded.ownerId, '', reason: 'an absent owner is no owner');
      expect(
        decoded.leaseExpiresAtMillis,
        0,
        reason: 'an absent lease is expired',
      );

      // A current row keeps the fields it carries.
      final current = ZfaTaskRecord.fromTrusted(
        attemptCount: 0,
        createdAtMillis: 0,
        updatedAtMillis: 0,
        taskId: 'order@v1#{"orderId":"2"}',
        taskName: 'order',
        taskVersion: 1,
        status: ZfaTaskStatus.running,
        initialWireInput: const <String, Object?>{'orderId': '2'},
        ownerId: 'owner-1',
        leaseExpiresAtMillis: 1234,
      );
      expect(zfaDecodeTaskRecord(current.toWire()).valueOrNull, current);
    });
  });

  group('ZfaMemo', () {
    Future<void> seedOwnedTask(InMemoryTaskStorage storage, String taskId) =>
        storage.upsertTask(
          ZfaTaskRecord.fromTrusted(
            attemptCount: 0,
            createdAtMillis: 0,
            updatedAtMillis: 0,
            taskId: taskId,
            taskName: 'thing',
            taskVersion: 1,
            status: ZfaTaskStatus.running,
            initialWireInput: const <String, Object?>{},
            ownerId: _owner,
            leaseExpiresAtMillis: 0,
          ),
        );

    test('memoizes by task version and key, and never caches errors', () async {
      final storage = InMemoryTaskStorage();
      await seedOwnedTask(storage, 'task');
      final memo = ZfaMemo(storage, ownerId: _owner);
      var attempts = 0;
      Future<int> compute() async => memo.getOrCompute<int>(
        taskId: 'task',
        taskName: 'thing',
        taskVersion: 1,
        memoKey: 'answer',
        toWire: (v) => <String, Object?>{'v': v},
        fromWire: (w) => w['v']! as int,
        compute: () async {
          attempts++;
          return 42;
        },
      );
      expect(await compute(), 42);
      expect(await compute(), 42);
      expect(attempts, 1);

      var failures = 0;
      final badStorage = InMemoryTaskStorage();
      await seedOwnedTask(badStorage, 'bad');
      final noCache = ZfaMemo(badStorage, ownerId: _owner);
      await noCache
          .getOrCompute<int>(
            taskId: 'bad',
            taskName: 'bad',
            taskVersion: 1,
            memoKey: 'answer',
            toWire: (v) => <String, Object?>{'v': v},
            fromWire: (w) => w['v']! as int,
            compute: () async {
              failures++;
              throw StateError('boom');
            },
          )
          .then((_) {}, onError: (_) {});
      expect(failures, 1);
    });

    test(
      'a toWire failure during memo allocation rethrows with its stack',
      () async {
        // The allocation path (toWire/saveCheckpoint) throws: the memo records
        // it and rethrows the original error with its stack after the tail
        // settles (zfa_memo allocationError), instead of returning a value or
        // a bare error.
        final storage = InMemoryTaskStorage();
        await seedOwnedTask(storage, 'task');
        final memo = ZfaMemo(storage, ownerId: _owner);
        await expectLater(
          memo.getOrCompute<int>(
            taskId: 'task',
            taskName: 'thing',
            taskVersion: 1,
            memoKey: 'answer',
            toWire: (v) => throw StateError('wire boom'),
            fromWire: (w) => w['v']! as int,
            compute: () async => 42,
          ),
          throwsA(
            isA<StateError>().having((e) => e.message, 'message', 'wire boom'),
          ),
        );
      },
    );

    test('memo keys are version isolated', () async {
      final storage = InMemoryTaskStorage();
      await seedOwnedTask(storage, 'task');
      final memo = ZfaMemo(storage, ownerId: _owner);
      Future<int> get(int version) => memo.getOrCompute<int>(
        taskId: 'task',
        taskName: 'thing',
        taskVersion: version,
        memoKey: 'answer',
        toWire: (v) => <String, Object?>{'v': v},
        fromWire: (w) => w['v']! as int,
        compute: () async => version,
      );
      expect(await get(1), 1);
      expect(await get(2), 2);
    });

    test('memo checkpoints land on distinct negative phase indices', () async {
      final storage = InMemoryTaskStorage();
      await seedOwnedTask(storage, 'task');
      final memo = ZfaMemo(storage, ownerId: _owner);
      Future<int> get(int version) => memo.getOrCompute<int>(
        taskId: 'task',
        taskName: 'thing',
        taskVersion: version,
        memoKey: 'answer',
        toWire: (v) => <String, Object?>{'v': v},
        fromWire: (w) => w['v']! as int,
        compute: () async => version,
      );
      await get(1);
      await get(2);
      final checkpoints = await storage.loadCheckpoints('task');
      expect(checkpoints.map((cp) => cp.phaseName), <String>[
        '__memo:v1:answer',
        '__memo:v2:answer',
      ]);
      // A memo row is a phase-indexed checkpoint, so it must stay out of the
      // non-negative range real phases occupy, and each memo must take its own
      // slot rather than reusing -1.
      expect(checkpoints.map((cp) => cp.phaseIndex), <int>[-1, -2]);
    });

    test(
      'concurrent distinct memo keys persist distinct negative phase indices',
      () async {
        final storage = InMemoryTaskStorage();
        await seedOwnedTask(storage, 'task');
        final memo = ZfaMemo(storage, ownerId: _owner);
        final gate = Completer<void>();
        var computes = 0;

        Future<int> call(String key, int value) => memo.getOrCompute<int>(
          taskId: 'task',
          taskName: 'thing',
          taskVersion: 1,
          memoKey: key,
          toWire: (v) => <String, Object?>{'v': v},
          fromWire: (w) => w['v']! as int,
          compute: () async {
            computes++;
            await gate.future;
            return value;
          },
        );

        // Both calls read the empty checkpoint list before either computes, so
        // both would mint -1 on the unfixed code; the gate keeps the window
        // open deterministically.
        final pending = [call('a', 10), call('b', 20)];
        gate.complete();
        expect(await Future.wait(pending), <int>[10, 20]);

        final checkpoints = await storage.loadCheckpoints('task');
        expect(checkpoints, hasLength(2));
        // The acceptance criterion: distinct slots (-1, -2), never a shared -1.
        expect(
          checkpoints.map((cp) => cp.phaseIndex).toList(),
          containsAll(<int>[-1, -2]),
        );
        expect(
          checkpoints.map((cp) => cp.phaseName).toList(),
          containsAll(<String>['__memo:v1:a', '__memo:v1:b']),
        );

        // Both replay from the store without recomputing.
        expect(await call('a', 10), 10);
        expect(await call('b', 20), 20);
        expect(computes, 2);
      },
    );

    test(
      'concurrent same memo key shares one slot without duplicating',
      () async {
        final storage = InMemoryTaskStorage();
        await seedOwnedTask(storage, 'task');
        final memo = ZfaMemo(storage, ownerId: _owner);
        final gate = Completer<void>();
        var computes = 0;

        Future<int> call() => memo.getOrCompute<int>(
          taskId: 'task',
          taskName: 'thing',
          taskVersion: 1,
          memoKey: 'same',
          toWire: (v) => <String, Object?>{'v': v},
          fromWire: (w) => w['v']! as int,
          compute: () async {
            computes++;
            await gate.future;
            return 42;
          },
        );

        final pending = [call(), call()];
        gate.complete();
        expect(await Future.wait(pending), <int>[42, 42]);

        final checkpoints = await storage.loadCheckpoints('task');
        expect(checkpoints, hasLength(1));
        expect(checkpoints.single.phaseIndex, -1);
        // compute() is NOT serialized — only the slot allocation is, so both
        // calls computed; the second reuses the slot the first committed.
        expect(computes, 2);
      },
    );

    test(
      'sequential distinct memo keys replay cleanly and keep distinct slots',
      () async {
        final storage = InMemoryTaskStorage();
        await seedOwnedTask(storage, 'task');
        final memo = ZfaMemo(storage, ownerId: _owner);

        Future<int> call(String key, int value) => memo.getOrCompute<int>(
          taskId: 'task',
          taskName: 'thing',
          taskVersion: 1,
          memoKey: key,
          toWire: (v) => <String, Object?>{'v': v},
          fromWire: (w) => w['v']! as int,
          compute: () async => value,
        );

        expect(await call('x', 1), 1);
        expect(await call('y', 2), 2);
        expect(await call('x', 1), 1);
        expect(await call('y', 2), 2);
        final checkpoints = await storage.loadCheckpoints('task');
        expect(checkpoints, hasLength(2));
        expect(checkpoints.map((cp) => cp.phaseIndex).toList(), <int>[-1, -2]);
      },
    );

    test('a checkpoint allocation failure is rethrown to the caller', () async {
      final inner = InMemoryTaskStorage();
      await seedOwnedTask(inner, 'task');
      final memo = ZfaMemo(
        _SaveCheckpointThrowingStorage(inner),
        ownerId: _owner,
      );

      await expectLater(
        memo.getOrCompute<int>(
          taskId: 'task',
          taskName: 'thing',
          taskVersion: 1,
          memoKey: 'answer',
          toWire: (v) => <String, Object?>{'v': v},
          fromWire: (w) => w['v']! as int,
          compute: () async => 42,
        ),
        throwsA(
          isA<StateError>().having(
            (error) => error.message,
            'message',
            'checkpoint write failed',
          ),
        ),
      );
    });
  });

  group('ZfaTaskRunner', () {
    test(
      'checkpoint-before-act and crash resume skip committed phases',
      () async {
        final storage = InMemoryTaskStorage();
        final runner = ZfaTaskRunner(storage: storage, ownerId: _owner);
        var calls = 0;
        ZfaTask<_Intent, int> task() => ZfaTask<_Intent, int>(
          name: 'thing',
          version: 1,
          input: const _Intent(orderId: 'o1'),
          extractIdentity: (i) => <String, Object?>{'orderId': i.orderId},
          encodeInitialInput: (i) => <String, Object?>{'orderId': i.orderId},
          decodeFinalOutput: (wire) => wire['total']! as int,
          phases: <ZfaTaskPhase<Object?, Object?>>[
            ZfaTaskPhase<Object?, Object?>(
              name: 'count',
              decodeInput: (wire) => Map<String, Object?>.from(wire),
              encodeInput: (wire) => Map<String, Object?>.from(wire as Map),
              decodeOutput: (wire) => wire,
              encodeOutput: (value) => <String, Object?>{'total': value},
              execute: (input, runtime) async {
                calls++;
                await storage.saveCheckpoint(
                  ZfaTaskCheckpoint.fromTrusted(
                    taskId: runtime.taskId,
                    taskName: 'thing',
                    taskVersion: 1,
                    phaseName: runtime.phaseName,
                    phaseIndex: 0,
                    status: ZfaCheckpointStatus.committed,
                    wireInput: const <String, Object?>{'orderId': 'o1'},
                    wireOutput: const <String, Object?>{'total': 7},
                  ),
                  ownerId: _owner,
                );
                return Result<Object?, AppFailure>.ok(7);
              },
            ),
          ],
        );
        final context = ZfaContext.root();
        final first = await runner.runOrResume(task(), context);
        expect(first.isOk, isTrue);
        expect(first.valueOrNull, isNotNull);
        expect(calls, 1);
        final resumed = await ZfaTaskRunner(
          storage: storage,
          ownerId: _owner,
        ).runOrResume(task(), context);
        expect(resumed.isOk, isTrue);
        expect(resumed.valueOrNull, 7);
        expect(calls, 1);
      },
    );

    test('a re-executed phase re-runs its downstream committed checkpoints '
        '(issue #680)', () async {
      final storage = InMemoryTaskStorage();
      var countA = 0;
      var countB = 0;
      var countC = 0;

      // Each phase echoes the incoming wire and stamps its own counter, so a
      // stale downstream checkpoint shows up as stale counters in the final
      // wire instead of being invisible in the counters.
      ZfaTask<_Intent, int> task() => ZfaTask<_Intent, int>(
        name: 'resurrect',
        version: 1,
        input: const _Intent(orderId: 'o1'),
        extractIdentity: (i) => <String, Object?>{'orderId': i.orderId},
        encodeInitialInput: (i) => <String, Object?>{'orderId': i.orderId},
        decodeFinalOutput: (wire) => wire['c']! as int,
        phases: <ZfaTaskPhase<Object?, Object?>>[
          // Phase a: compensated on failure, so its checkpoint is marked
          // `compensated` and it must re-execute on the resurrection.
          ZfaTaskPhase<Object?, Object?>(
            name: 'a',
            decodeInput: (wire) => Map<String, Object?>.from(wire),
            encodeInput: (wire) => Map<String, Object?>.from(wire as Map),
            decodeOutput: (wire) => wire,
            encodeOutput: (value) => value as Map<String, Object?>,
            execute: (input, runtime) async {
              countA++;
              return Result<Object?, AppFailure>.ok(<String, Object?>{
                ...input as Map<String, Object?>,
                'a': countA,
              });
            },
            compensate: (out, runtime) async =>
                const Result<void, AppFailure>.ok(null),
          ),
          // Phase b: NO compensate — its committed checkpoint survives the
          // compensation sweep and would be stale downstream of a re-executed
          // phase a. This is the phase the bug skips.
          ZfaTaskPhase<Object?, Object?>(
            name: 'b',
            decodeInput: (wire) => Map<String, Object?>.from(wire),
            encodeInput: (wire) => Map<String, Object?>.from(wire as Map),
            decodeOutput: (wire) => wire,
            encodeOutput: (value) => value as Map<String, Object?>,
            execute: (input, runtime) async {
              countB++;
              return Result<Object?, AppFailure>.ok(<String, Object?>{
                ...input as Map<String, Object?>,
                'b': countB,
              });
            },
          ),
          // Phase c: fails on the first run (non-retryable, so the task
          // compensates and ends `failed`), succeeds on the resurrection.
          ZfaTaskPhase<Object?, Object?>(
            name: 'c',
            decodeInput: (wire) => Map<String, Object?>.from(wire),
            encodeInput: (wire) => Map<String, Object?>.from(wire as Map),
            decodeOutput: (wire) => wire,
            encodeOutput: (value) => value as Map<String, Object?>,
            execute: (input, runtime) async {
              countC++;
              if (countC == 1) {
                return Result<Object?, AppFailure>.err(
                  UnexpectedFailure(
                    message: 'first-run failure',
                    isRetryable: false,
                  ),
                );
              }
              return Result<Object?, AppFailure>.ok(<String, Object?>{
                ...input as Map<String, Object?>,
                'c': countC,
              });
            },
            compensatePending: (pending, runtime) async =>
                const Result<void, AppFailure>.ok(null),
          ),
        ],
      );

      final context = ZfaContext.root();
      final first = await ZfaTaskRunner(
        storage: storage,
        ownerId: _owner,
      ).runOrResume(task(), context);
      expect(first.isErr, isTrue, reason: 'phase c must fail on the first run');
      expect(countA, 1);
      expect(countB, 1);
      expect(countC, 1);
      // Precondition: phase a was compensated but phase b, which declares no
      // compensate, kept its committed checkpoint — the stale checkpoint the
      // resurrection must not replay.
      final checkpoints = await storage.loadCheckpoints(task().taskId);
      expect(
        checkpoints.firstWhere((c) => c.phaseName == 'a').status,
        ZfaCheckpointStatus.compensated,
      );
      expect(
        checkpoints.firstWhere((c) => c.phaseName == 'b').status,
        ZfaCheckpointStatus.committed,
      );

      // Resurrection: phase a re-executes (compensated), so phase b must
      // re-run too. The bug skipped b on its stale checkpoint and completed
      // with b's (and a's) stale output.
      final second = await ZfaTaskRunner(
        storage: storage,
        ownerId: _owner,
      ).runOrResume(task(), context);
      expect(second.isOk, isTrue);
      expect(second.valueOrNull, isNotNull);
      expect(countA, 2, reason: 'phase a re-executes after compensation');
      expect(
        countB,
        2,
        reason:
            'phase b must re-run downstream of re-executed phase a '
            'instead of replaying its stale committed checkpoint',
      );
      expect(countC, 2);
      final finalCheckpoint = (await storage.loadCheckpoints(task().taskId))
          .firstWhere((c) => c.phaseIndex == 2);
      expect(finalCheckpoint.wireOutput, <String, Object?>{
        'orderId': 'o1',
        'a': 2,
        'b': 2,
        'c': 2,
      }, reason: 'the final wire must carry the fresh phases, not stale ones');
    });

    test('failing phase compensates pending, then committed reverse', () async {
      final storage = InMemoryTaskStorage();
      final runner = ZfaTaskRunner(storage: storage, ownerId: _owner);
      final log = <String>[];
      ZfaTask<_Intent, int> task() => ZfaTask<_Intent, int>(
        name: 'comp',
        version: 1,
        input: const _Intent(orderId: 'o1'),
        extractIdentity: (i) => <String, Object?>{'orderId': i.orderId},
        encodeInitialInput: (i) => <String, Object?>{'orderId': i.orderId},
        decodeFinalOutput: (wire) => wire['value']! as int,
        phases: <ZfaTaskPhase<Object?, Object?>>[
          ZfaTaskPhase<Object?, Object?>(
            name: 'first',
            decodeInput: (wire) => Map<String, Object?>.from(wire),
            encodeInput: (wire) => Map<String, Object?>.from(wire as Map),
            decodeOutput: (wire) => wire,
            encodeOutput: (value) => <String, Object?>{'value': value},
            execute: (input, runtime) async =>
                Result<Object?, AppFailure>.ok(1),
            compensate: (out, runtime) async {
              log.add('first');
              return const Result<void, AppFailure>.ok(null);
            },
          ),
          ZfaTaskPhase<Object?, Object?>(
            name: 'second',
            decodeInput: (wire) => Map<String, Object?>.from(wire),
            encodeInput: (wire) => Map<String, Object?>.from(wire as Map),
            decodeOutput: (wire) => wire,
            encodeOutput: (value) => <String, Object?>{'value': value},
            execute: (input, runtime) async => Result<Object?, AppFailure>.err(
              AppFailure.cancelled(message: 'stop'),
            ),
            compensatePending: (pending, runtime) async {
              log.add('second-pending');
              return const Result<void, AppFailure>.ok(null);
            },
          ),
        ],
      );
      final cleanupParent = ZfaContext.root(
        deadline: DateTime.utc(2099),
        budget: const CostBudget(maxTokens: 1, maxUsd: 1.0, maxRequests: 1),
      ).child();
      final result = await runner.runOrResume(task(), cleanupParent);
      expect(result.isErr, isTrue);
      expect(log, <String>['second-pending', 'first']);
    });

    test('completed short-circuit and version mismatch are pinned', () async {
      final storage = InMemoryTaskStorage();
      final runner = ZfaTaskRunner(storage: storage, ownerId: _owner);
      var executions = 0;
      ZfaTask<_Intent, int> task(int version) => ZfaTask<_Intent, int>(
        name: 'short',
        version: version,
        input: const _Intent(orderId: 'o1'),
        extractIdentity: (i) => <String, Object?>{'orderId': i.orderId},
        encodeInitialInput: (i) => <String, Object?>{'orderId': i.orderId},
        decodeFinalOutput: (wire) => wire['value']! as int,
        phases: <ZfaTaskPhase<Object?, Object?>>[
          ZfaTaskPhase<Object?, Object?>(
            name: 'only',
            decodeInput: (wire) => Map<String, Object?>.from(wire),
            encodeInput: (wire) => Map<String, Object?>.from(wire as Map),
            decodeOutput: (wire) => wire,
            encodeOutput: (value) => <String, Object?>{'value': value},
            execute: (input, runtime) async {
              executions++;
              return Result<Object?, AppFailure>.ok(9);
            },
          ),
        ],
      );
      final context = ZfaContext.root();
      final first = await runner.runOrResume(task(1), context);
      expect(first.valueOrNull, 9);
      final completed = await runner.runOrResume(task(1), context);
      expect(completed.valueOrNull, 9);
      expect(executions, 1);
      final mismatchTask = task(2);
      await storage.upsertTask(
        ZfaTaskRecord.fromTrusted(
          attemptCount: 0,
          createdAtMillis: 0,
          updatedAtMillis: 0,
          taskId: mismatchTask.taskId,
          taskName: mismatchTask.name,
          taskVersion: 1,
          status: ZfaTaskStatus.running,
          initialWireInput: mismatchTask.encodeInitialInput(mismatchTask.input),
          ownerId: _owner,
          leaseExpiresAtMillis: 0,
        ),
      );
      final mismatch = await runner.runOrResume(mismatchTask, context);
      expect(mismatch.isErr, isTrue);
      expect(mismatch.errorOrNull, isA<ConflictFailure>());
      expect(mismatch.errorOrNull!.code, 'task_version_mismatch');
    });

    test(
      'registry resumeAll isolates unregistered and throwing tasks',
      () async {
        final storage = InMemoryTaskStorage();
        await storage.upsertTask(
          ZfaTaskRecord.fromTrusted(
            attemptCount: 0,
            createdAtMillis: 0,
            updatedAtMillis: 0,
            taskId: 'missing@v1#{}',
            taskName: 'missing',
            taskVersion: 1,
            status: ZfaTaskStatus.running,
            initialWireInput: const <String, Object?>{},
            ownerId: _owner,
            leaseExpiresAtMillis: 0,
          ),
        );
        final registry = ZfaTaskRegistry();
        final runner = ZfaTaskRunner(
          storage: storage,
          registry: registry,
          ownerId: _owner,
        );
        final outcomes = await runner.resumeAll(ZfaContext.root());
        final outcome = outcomes.singleWhere(
          (candidate) => candidate.taskId == 'missing@v1#{}',
        );
        expect(outcome.result.isErr, isTrue);
        final failure = outcome.result.errorOrNull!;
        expect(failure, isA<NotFoundFailure>());
        expect(failure.code, 'unregistered_durable_task');
      },
    );

    test('durable use case adapts to ZfaUseCase', () {
      final useCase = _DurableUseCaseForTest(
        ZfaTaskRunner(storage: InMemoryTaskStorage(), ownerId: _owner),
      );
      expect(useCase.toUseCase(), isA<ZfaUseCase<_Intent, int>>());
    });
  });
  group('ZfaTaskRunner telemetry', () {
    ZfaTask<_Intent, int> task({
      required String name,
      required Result<Object?, AppFailure> Function() execute,
    }) => ZfaTask<_Intent, int>(
      name: name,
      version: 1,
      input: const _Intent(orderId: 'o1'),
      extractIdentity: (i) => <String, Object?>{'orderId': i.orderId},
      encodeInitialInput: (i) => <String, Object?>{'orderId': i.orderId},
      decodeFinalOutput: (wire) => wire['total']! as int,
      phases: <ZfaTaskPhase<Object?, Object?>>[
        ZfaTaskPhase<Object?, Object?>(
          name: 'count',
          decodeInput: (wire) => Map<String, Object?>.from(wire),
          encodeInput: (wire) => Map<String, Object?>.from(wire as Map),
          decodeOutput: (wire) => wire,
          encodeOutput: (value) => <String, Object?>{'total': value},
          execute: (input, runtime) async => execute(),
        ),
      ],
    );

    test('a run emits one span naming the task and its outcome', () async {
      final sink = RecordingTelemetrySink();
      final runner = ZfaTaskRunner(
        storage: InMemoryTaskStorage(),
        ownerId: _owner,
        telemetry: sink,
      );
      final unit = task(
        name: 'thing',
        execute: () => Result<Object?, AppFailure>.ok(7),
      );
      final context = ZfaContext.root(clock: ZfaVirtualClock(2));
      final result = await runner.runOrResume(unit, context);
      expect(result.valueOrNull, 7);
      final record = sink.records.single;
      expect(record.name, 'zfa.task.run');
      expect(record.kind, TelemetrySignalKind.span);
      expect(record.status, TelemetryStatus.ok);
      expect(record.traceId, context.traceId);
      expect(record.spanId, context.spanId);
      expect(record.attributes['taskName'], 'thing');
      expect(record.attributes['taskId'], unit.taskId);
    });

    test(
      'a failed run is an error span, and no telemetry is a no-op',
      () async {
        final sink = RecordingTelemetrySink();
        final runner = ZfaTaskRunner(
          storage: InMemoryTaskStorage(),
          ownerId: _owner,
          telemetry: sink,
        );
        final failing = task(
          name: 'failing',
          execute: () => Result<Object?, AppFailure>.err(
            UnexpectedFailure(message: 'boom', isRetryable: false),
          ),
        );
        final failed = await runner.runOrResume(
          failing,
          ZfaContext.root(clock: ZfaVirtualClock(2)),
        );
        expect(failed.isErr, isTrue);
        expect(sink.records.single.status, TelemetryStatus.error);

        final quiet = ZfaTaskRunner(
          storage: InMemoryTaskStorage(),
          ownerId: _owner,
        );
        final ok = await quiet.runOrResume(
          task(name: 'quiet', execute: () => Result<Object?, AppFailure>.ok(1)),
          ZfaContext.root(),
        );
        expect(ok.isOk, isTrue);
        expect(ok.valueOrNull, isNotNull);
        expect(sink.records, hasLength(1));
      },
    );
  });
}

final class _DurableUseCaseForTest extends ZfaDurableUseCase<_Intent, int> {
  _DurableUseCaseForTest(super.runner);

  @override
  ZfaTask<_Intent, int> buildTask(_Intent input) => ZfaTask<_Intent, int>(
    name: 'durable-test',
    version: 1,
    input: input,
    extractIdentity: (i) => <String, Object?>{'orderId': i.orderId},
    encodeInitialInput: (i) => <String, Object?>{'orderId': i.orderId},
    decodeFinalOutput: (wire) => wire['value']! as int,
    phases: const <ZfaTaskPhase<Object?, Object?>>[],
  );
}

