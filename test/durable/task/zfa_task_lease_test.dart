import 'dart:async';

import 'package:test/test.dart';
import 'package:zuraffa_core/durable.dart';
import 'package:zuraffa_core/runtime.dart';
import 'package:zuraffa_core/testing.dart';
import 'package:zorphy_annotation/zorphy_annotation.dart';

import '../../support/zorphy_polymorphic_doubles.dart';

/// The owner these fixtures lease their tasks as.
const String _ownerA = 'runner-owner-a';
const String _ownerB = 'runner-owner-b';

final class _Intent
    with ZorphyPolymorphicDoubles, ZorphyIntentDoubles
    implements ZorphyIntentBase {
  const _Intent(this.id);

  final String id;
}

ZfaTaskPhase<Object?, Object?> _phase(
  String name, {
  required Future<Result<Object?, AppFailure>> Function(ZfaPhaseRuntime) body,
  Future<Result<void, AppFailure>> Function(Object?, ZfaPhaseRuntime)?
  compensate,
  Future<Result<void, AppFailure>> Function(Object?, ZfaPhaseRuntime)?
  compensatePending,
}) => ZfaTaskPhase<Object?, Object?>(
  name: name,
  decodeInput: (wire) => wire['n'],
  encodeInput: (input) => <String, Object?>{'n': input},
  decodeOutput: (wire) => wire['n'],
  encodeOutput: (output) => <String, Object?>{'n': output},
  execute: (input, runtime) => body(runtime),
  compensate: compensate,
  compensatePending: compensatePending,
);

ZfaTask<_Intent, int> _task(
  String name,
  List<ZfaTaskPhase<Object?, Object?>> phases, {
  int version = 1,
}) => ZfaTask<_Intent, int>(
  name: name,
  version: version,
  input: const _Intent('i'),
  extractIdentity: (intent) => <String, Object?>{'id': intent.id},
  encodeInitialInput: (intent) => <String, Object?>{'n': 0, 'id': intent.id},
  decodeFinalOutput: (wire) => wire['n']! as int,
  phases: phases,
);

/// Registers [task] under its own name so `resumeAll` can rehydrate it.
ZfaTaskRegistry _registryFor(ZfaTask<_Intent, int> task) =>
    ZfaTaskRegistry()..register<_Intent, int>(
      taskName: task.name,
      decodeInitialInput: (wire) => _Intent(wire['id']! as String),
      buildTask: (input) => task,
    );

ZfaTaskRecord _recordFor(
  ZfaTask<_Intent, int> task, {
  required ZfaTaskStatus status,
  String owner = _ownerA,
  int leaseExpiresAtMillis = 0,
}) => ZfaTaskRecord.fromTrusted(
  attemptCount: 0,
  createdAtMillis: 0,
  updatedAtMillis: 0,
  taskId: task.taskId,
  taskName: task.name,
  taskVersion: task.version,
  status: status,
  initialWireInput: task.encodeInitialInput(task.input),
  ownerId: owner,
  leaseExpiresAtMillis: leaseExpiresAtMillis,
);

ZfaTaskCheckpoint _checkpointFor(
  ZfaTask<_Intent, int> task,
  int index, {
  required ZfaCheckpointStatus status,
  Map<String, Object?>? wireOutput,
}) => ZfaTaskCheckpoint.fromTrusted(
  taskId: task.taskId,
  taskName: task.name,
  taskVersion: task.version,
  phaseName: task.phases[index].name,
  phaseIndex: index,
  status: status,
  wireInput: const <String, Object?>{'n': 0},
  wireOutput: wireOutput,
);

/// A [ZfaTaskStorage] that fails exactly the operation a test names, so every
/// fenced-write branch of the runner is reachable on its own.
final class _FlakyStorage implements ZfaTaskStorage {
  _FlakyStorage(this._inner);

  final InMemoryTaskStorage _inner;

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

  /// Statuses whose write is refused (the runner sees a fenced write).
  final Set<ZfaTaskStatus> failStatusFor = <ZfaTaskStatus>{};

  /// Checkpoint writes (1-based) that are refused.
  final Set<int> failCheckpointWrite = <int>{};

  bool failRenew = false;

  /// When true, `loadTask` answers null from the second call onwards — a
  /// compaction sweep in flight.
  bool vanishOnSecondLoad = false;

  /// When true, `loadTask` throws from the second call onwards — a transient
  /// backend error mid-sweep.
  bool throwOnSecondLoad = false;

  int checkpointWrites = 0;
  int loadCalls = 0;
  final List<int> renewedExpiries = <int>[];

  /// The deadline each acquisition proposed, before any renewal overwrites it:
  /// the acquisition is what publishes ownership, so its deadline is the one
  /// that decides whether a second runner may enter.
  final List<int> acquiredExpiries = <int>[];

  @override
  Future<void> upsertTask(ZfaTaskRecord record) => _inner.upsertTask(record);

  @override
  Future<ZfaTaskRecord?> loadTask(String taskId) async {
    loadCalls++;
    if (vanishOnSecondLoad && loadCalls > 1) return null;
    if (throwOnSecondLoad && loadCalls > 1) {
      throw StateError('storage read failed');
    }
    return _inner.loadTask(taskId);
  }

  @override
  Future<bool> tryAcquire(ZfaTaskRecord candidate, {required int nowMillis}) {
    acquiredExpiries.add(candidate.leaseExpiresAtMillis);
    return _inner.tryAcquire(candidate, nowMillis: nowMillis);
  }

  @override
  Future<bool> renewLease({
    required String taskId,
    required String ownerId,
    required int newLeaseExpiresAtMillis,
  }) async {
    renewedExpiries.add(newLeaseExpiresAtMillis);
    if (failRenew) return false;
    return _inner.renewLease(
      taskId: taskId,
      ownerId: ownerId,
      newLeaseExpiresAtMillis: newLeaseExpiresAtMillis,
    );
  }

  @override
  Future<bool> updateTaskStatus(
    String taskId,
    ZfaTaskStatus status, {
    required String ownerId,
  }) async {
    if (failStatusFor.contains(status)) return false;
    return _inner.updateTaskStatus(taskId, status, ownerId: ownerId);
  }

  @override
  Future<List<ZfaTaskRecord>> listIncompleteTasks() =>
      _inner.listIncompleteTasks();

  @override
  Future<bool> saveCheckpoint(
    ZfaTaskCheckpoint checkpoint, {
    required String ownerId,
  }) async {
    checkpointWrites++;
    if (failCheckpointWrite.contains(checkpointWrites)) return false;
    return _inner.saveCheckpoint(checkpoint, ownerId: ownerId);
  }

  @override
  Future<List<ZfaTaskCheckpoint>> loadCheckpoints(String taskId) =>
      _inner.loadCheckpoints(taskId);

  @override
  Future<void> compactCompletedBefore(int maxRetainedCompleted) =>
      _inner.compactCompletedBefore(maxRetainedCompleted);
}

void main() {
  group('InMemoryTaskStorage lease contract', () {
    test('a fresh record is acquired and stored', () async {
      final storage = InMemoryTaskStorage();
      final task = _task('fresh', <ZfaTaskPhase<Object?, Object?>>[
        _phase('only', body: (_) async => const Ok<Object?, AppFailure>(1)),
      ]);
      expect(
        await storage.tryAcquire(
          _recordFor(task, status: ZfaTaskStatus.running),
          nowMillis: 100,
        ),
        isTrue,
      );
      expect((await storage.loadTask(task.taskId))!.ownerId, _ownerA);
    });

    test('a live lease held by another owner is refused', () async {
      final storage = InMemoryTaskStorage();
      final task = _task('held', <ZfaTaskPhase<Object?, Object?>>[
        _phase('only', body: (_) async => const Ok<Object?, AppFailure>(1)),
      ]);
      await storage.upsertTask(
        _recordFor(
          task,
          status: ZfaTaskStatus.running,
          leaseExpiresAtMillis: 1000,
        ),
      );
      expect(
        await storage.tryAcquire(
          _recordFor(task, status: ZfaTaskStatus.running, owner: _ownerB),
          nowMillis: 999,
        ),
        isFalse,
        reason: 'an active lease is strictly greater than nowMillis',
      );
      expect(
        await storage.tryAcquire(
          _recordFor(task, status: ZfaTaskStatus.running, owner: _ownerB),
          nowMillis: 1000,
        ),
        isTrue,
        reason: 'an expired lease is acquirable at exactly its expiry',
      );
      expect((await storage.loadTask(task.taskId))!.ownerId, _ownerB);
    });

    test('the holder is re-entrant inside its own live lease', () async {
      final storage = InMemoryTaskStorage();
      final task = _task('reentrant', <ZfaTaskPhase<Object?, Object?>>[
        _phase('only', body: (_) async => const Ok<Object?, AppFailure>(1)),
      ]);
      await storage.upsertTask(
        _recordFor(
          task,
          status: ZfaTaskStatus.running,
          leaseExpiresAtMillis: 1000,
        ),
      );
      expect(
        await storage.tryAcquire(
          _recordFor(task, status: ZfaTaskStatus.running),
          nowMillis: 1,
        ),
        isTrue,
      );
    });

    test(
      'a completed record is never acquired, and a parked one always is',
      () async {
        final storage = InMemoryTaskStorage();
        final task = _task('terminal', <ZfaTaskPhase<Object?, Object?>>[
          _phase('only', body: (_) async => const Ok<Object?, AppFailure>(1)),
        ]);
        await storage.upsertTask(
          _recordFor(
            task,
            status: ZfaTaskStatus.completed,
            leaseExpiresAtMillis: 1000,
          ),
        );
        expect(
          await storage.tryAcquire(
            _recordFor(task, status: ZfaTaskStatus.running, owner: _ownerB),
            nowMillis: 5000,
          ),
          isFalse,
          reason:
              'a completed task is final: its answer is replayed, not re-owned',
        );

        await storage.upsertTask(
          _recordFor(
            task,
            status: ZfaTaskStatus.compensationFailed,
            leaseExpiresAtMillis: 1000,
          ),
        );
        expect(
          await storage.tryAcquire(
            _recordFor(task, status: ZfaTaskStatus.aborting, owner: _ownerB),
            nowMillis: 1,
          ),
          isTrue,
          reason: 'a compensationFailed park holds no live owner',
        );
        expect(
          (await storage.loadTask(task.taskId))!.status,
          ZfaTaskStatus.aborting,
          reason:
              'the acquisition installs the candidate status, so a second '
              'resumer sees a live lease and is refused',
        );
      },
    );

    test(
      'a re-acquired task leaves the terminal order, so compaction keeps it',
      () async {
        final storage = InMemoryTaskStorage();
        final resurrected = _task(
          'resurrected',
          <ZfaTaskPhase<Object?, Object?>>[
            _phase('only', body: (_) async => const Ok<Object?, AppFailure>(1)),
          ],
        );
        final later = _task('later-terminal', <ZfaTaskPhase<Object?, Object?>>[
          _phase('only', body: (_) async => const Ok<Object?, AppFailure>(1)),
        ]);
        await storage.upsertTask(
          _recordFor(resurrected, status: ZfaTaskStatus.failed),
        );
        expect(
          await storage.tryAcquire(
            _recordFor(resurrected, status: ZfaTaskStatus.running),
            nowMillis: 1,
          ),
          isTrue,
        );
        await storage.upsertTask(
          _recordFor(later, status: ZfaTaskStatus.failed),
        );

        // Keep exactly one terminal task: without the fix the re-acquired
        // (now running) task is still first in the terminal order and is
        // evicted with its checkpoints.
        await storage.compactCompletedBefore(1);

        expect(
          await storage.loadTask(resurrected.taskId),
          isNotNull,
          reason: 'a running task is never compaction garbage',
        );
      },
    );

    test(
      'renewLease needs a known, non-completed, same-owner record',
      () async {
        final storage = InMemoryTaskStorage();
        expect(
          await storage.renewLease(
            taskId: 'unknown',
            ownerId: _ownerA,
            newLeaseExpiresAtMillis: 1,
          ),
          isFalse,
        );

        final task = _task('renewal', <ZfaTaskPhase<Object?, Object?>>[
          _phase('only', body: (_) async => const Ok<Object?, AppFailure>(1)),
        ]);
        await storage.upsertTask(
          _recordFor(task, status: ZfaTaskStatus.running),
        );
        expect(
          await storage.renewLease(
            taskId: task.taskId,
            ownerId: _ownerB,
            newLeaseExpiresAtMillis: 42,
          ),
          isFalse,
        );
        expect(
          await storage.renewLease(
            taskId: task.taskId,
            ownerId: _ownerA,
            newLeaseExpiresAtMillis: 42,
          ),
          isTrue,
        );
        expect((await storage.loadTask(task.taskId))!.leaseExpiresAtMillis, 42);

        await storage.updateTaskStatus(
          task.taskId,
          ZfaTaskStatus.completed,
          ownerId: _ownerA,
        );
        expect(
          await storage.renewLease(
            taskId: task.taskId,
            ownerId: _ownerA,
            newLeaseExpiresAtMillis: 77,
          ),
          isFalse,
          reason: 'a terminal task holds no lease',
        );
      },
    );

    test(
      'the fenced writes refuse an unknown task and a foreign owner',
      () async {
        final storage = InMemoryTaskStorage();
        final task = _task('fenced', <ZfaTaskPhase<Object?, Object?>>[
          _phase('only', body: (_) async => const Ok<Object?, AppFailure>(1)),
        ]);
        expect(
          await storage.updateTaskStatus(
            task.taskId,
            ZfaTaskStatus.completed,
            ownerId: _ownerA,
          ),
          isFalse,
        );
        expect(
          await storage.saveCheckpoint(
            _checkpointFor(task, 0, status: ZfaCheckpointStatus.pending),
            ownerId: _ownerA,
          ),
          isFalse,
        );

        await storage.upsertTask(
          _recordFor(task, status: ZfaTaskStatus.running),
        );
        expect(
          await storage.updateTaskStatus(
            task.taskId,
            ZfaTaskStatus.completed,
            ownerId: _ownerB,
          ),
          isFalse,
        );
        expect(
          await storage.saveCheckpoint(
            _checkpointFor(task, 0, status: ZfaCheckpointStatus.pending),
            ownerId: _ownerB,
          ),
          isFalse,
        );
        expect(
          (await storage.loadTask(task.taskId))!.status,
          ZfaTaskStatus.running,
        );
        expect(await storage.loadCheckpoints(task.taskId), isEmpty);
      },
    );
  });

  group('ZfaTaskRunner lease exclusion', () {
    test('two runners on one task: exactly one executes phase 0, the other '
        'answers task_lease_contention', () async {
      final storage = InMemoryTaskStorage();
      final started = Completer<void>();
      final release = Completer<void>();
      var phaseZeroRuns = 0;
      final task = _task('contended', <ZfaTaskPhase<Object?, Object?>>[
        _phase(
          'only',
          body: (_) async {
            phaseZeroRuns++;
            started.complete();
            await release.future;
            return const Ok<Object?, AppFailure>(1);
          },
        ),
      ]);
      final runnerA = ZfaTaskRunner(storage: storage, ownerId: _ownerA);
      final runnerB = ZfaTaskRunner(storage: storage, ownerId: _ownerB);

      final runA = runnerA.runOrResume(task, ZfaContext.root());
      await started.future; // A is inside phase 0, holding the lease
      final runB = runnerB.runOrResume(task, ZfaContext.root());
      release.complete();
      final outcomes = await Future.wait(<Future<Result<int, AppFailure>>>[
        runA,
        runB,
      ]);

      expect(phaseZeroRuns, 1, reason: 'phase 0 must run exactly once');
      final failures = outcomes
          .map((outcome) => outcome.errorOrNull)
          .whereType<AppFailure>()
          .toList();
      expect(failures, hasLength(1));
      expect(failures.single, isA<ConflictFailure>());
      expect(failures.single.code, 'task_lease_contention');
      expect(failures.single.isRetryable, isTrue);
      expect(outcomes.where((outcome) => outcome.isOk), hasLength(1));
    });

    test('an acquired lease expires one leaseDuration after now', () async {
      // The deadline the acquisition publishes is what every other runner
      // reads to decide whether the task is live: `now + leaseDuration`, never
      // `now - leaseDuration`, which would announce an already-expired lease
      // and let a second runner own the task while phase 0 is still running.
      final storage = _FlakyStorage(InMemoryTaskStorage());
      final clock = ZfaVirtualClock(11);
      final task = _task('lease-span', <ZfaTaskPhase<Object?, Object?>>[
        _phase('only', body: (_) async => const Ok<Object?, AppFailure>(1)),
      ]);
      final runner = ZfaTaskRunner(
        storage: storage,
        ownerId: _ownerA,
        leaseDuration: const Duration(seconds: 45),
      );

      final outcome = await runner.runOrResume(
        task,
        ZfaContext.root(clock: clock),
      );

      expect(outcome.isOk, isTrue);
      expect(storage.acquiredExpiries, <int>[clock.nowMillis + 45000]);
    });

    test(
      'two concurrent runs sharing one runner and ownerId execute phase 0 once',
      () async {
        final storage = InMemoryTaskStorage();
        final started = Completer<void>();
        final release = Completer<void>();
        var phaseZeroRuns = 0;
        final task = _task('same-owner', <ZfaTaskPhase<Object?, Object?>>[
          _phase(
            'only',
            body: (_) async {
              phaseZeroRuns++;
              if (!started.isCompleted) started.complete();
              await release.future;
              return const Ok<Object?, AppFailure>(1);
            },
          ),
        ]);
        final runner = ZfaTaskRunner(storage: storage, ownerId: _ownerA);

        final first = runner.runOrResume(task, ZfaContext.root());
        await started.future; // the first run holds the lease and is inside
        final second = runner.runOrResume(task, ZfaContext.root());
        release.complete();
        final outcomes = await Future.wait(<Future<Result<int, AppFailure>>>[
          first,
          second,
        ]);

        expect(
          phaseZeroRuns,
          1,
          reason:
              'the same owner is re-entrant on the lease, so only the '
              'in-process queue can keep the second run out of phase 0',
        );
        expect(outcomes.every((outcome) => outcome.isOk), isTrue);
        expect(outcomes.last.valueOrNull, 1, reason: 'the second run replays');
      },
    );

    test(
      'a runner whose lease lapses mid-phase cannot commit once another owner '
      're-acquires: the checkpoint write is fenced',
      () async {
        final storage = InMemoryTaskStorage();
        final clock = ZfaVirtualClock(11);
        final context = ZfaContext.root(clock: clock);
        late final ZfaTask<_Intent, int> task;
        task = _task('lapsed', <ZfaTaskPhase<Object?, Object?>>[
          _phase(
            'only',
            body: (_) async {
              // The phase outlives its lease, and another owner takes the task
              // over before this runner records its outcome.
              clock.advance(const Duration(minutes: 5));
              expect(
                await storage.tryAcquire(
                  _recordFor(
                    task,
                    status: ZfaTaskStatus.running,
                    owner: _ownerB,
                    leaseExpiresAtMillis: clock.nowMillis + 60000,
                  ),
                  nowMillis: clock.nowMillis,
                ),
                isTrue,
              );
              return const Ok<Object?, AppFailure>(1);
            },
          ),
        ]);
        final runner = ZfaTaskRunner(
          storage: storage,
          ownerId: _ownerA,
          leaseDuration: const Duration(seconds: 30),
        );

        final outcome = await runner.runOrResume(task, context);

        final failure = outcome.errorOrNull!;
        expect(failure, isA<ConflictFailure>());
        expect(failure.code, 'task_lease_superseded');
        expect(failure.isRetryable, isFalse);
        final stored = await storage.loadTask(task.taskId);
        expect(stored!.ownerId, _ownerB);
        expect(
          stored.status,
          ZfaTaskStatus.running,
          reason: 'the stale runner never advanced the record',
        );
        final checkpoints = await storage.loadCheckpoints(task.taskId);
        expect(
          checkpoints.single.status,
          ZfaCheckpointStatus.pending,
          reason: 'the fenced committed write never landed',
        );
      },
    );

    test('the between-phases renewal renews this runner lease', () async {
      final storage = InMemoryTaskStorage();
      final clock = ZfaVirtualClock(3);
      final start = clock.nowMillis;
      final task = _task('renewed', <ZfaTaskPhase<Object?, Object?>>[
        _phase(
          'first',
          body: (_) async {
            // Move the clock so the between-phases renewal is the only one
            // that can produce the final expiry (the acquire and the phase-0
            // renewal both stamped `start + lease`).
            clock.advance(const Duration(seconds: 10));
            return const Ok<Object?, AppFailure>(1);
          },
        ),
        _phase('second', body: (_) async => const Ok<Object?, AppFailure>(2)),
      ]);
      final runner = ZfaTaskRunner(
        storage: storage,
        ownerId: _ownerA,
        leaseDuration: const Duration(seconds: 45),
      );

      final outcome = await runner.runOrResume(
        task,
        ZfaContext.root(clock: clock),
      );

      expect(outcome.valueOrNull, 2);
      final stored = await storage.loadTask(task.taskId);
      expect(
        stored!.leaseExpiresAtMillis,
        start +
            const Duration(seconds: 10).inMilliseconds +
            const Duration(seconds: 45).inMilliseconds,
        reason: 'the last renewal is the one before the final phase',
      );
    });

    test(
      'a renewal refused mid-run stops the task before the next phase',
      () async {
        final storage = _FlakyStorage(InMemoryTaskStorage());
        final task = _task('renew-refused', <ZfaTaskPhase<Object?, Object?>>[
          _phase('first', body: (_) async => const Ok<Object?, AppFailure>(1)),
          _phase('second', body: (_) async => const Ok<Object?, AppFailure>(2)),
        ]);
        final runner = ZfaTaskRunner(storage: storage, ownerId: _ownerA);
        storage.failRenew = true;

        final outcome = await runner.runOrResume(task, ZfaContext.root());

        expect(outcome.errorOrNull!.code, 'task_lease_superseded');
        expect(
          await storage.loadCheckpoints(task.taskId),
          isEmpty,
          reason: 'a lost lease stops the run before phase 0 records anything',
        );
      },
    );

    test(
      'a fenced pending checkpoint stops the phase before its body runs',
      () async {
        final storage = _FlakyStorage(InMemoryTaskStorage());
        var ran = false;
        final task = _task('pending-fenced', <ZfaTaskPhase<Object?, Object?>>[
          _phase(
            'only',
            body: (_) async {
              ran = true;
              return const Ok<Object?, AppFailure>(1);
            },
          ),
        ]);
        final runner = ZfaTaskRunner(storage: storage, ownerId: _ownerA);
        storage.failCheckpointWrite.add(1);

        final outcome = await runner.runOrResume(task, ZfaContext.root());

        expect(outcome.errorOrNull!.code, 'task_lease_superseded');
        expect(ran, isFalse);
      },
    );

    test(
      'a fenced committed checkpoint reports the lost lease after the body',
      () async {
        final storage = _FlakyStorage(InMemoryTaskStorage());
        var ran = 0;
        final task = _task('committed-fenced', <ZfaTaskPhase<Object?, Object?>>[
          _phase(
            'only',
            body: (_) async {
              ran++;
              return const Ok<Object?, AppFailure>(1);
            },
          ),
        ]);
        final runner = ZfaTaskRunner(storage: storage, ownerId: _ownerA);
        storage.failCheckpointWrite.add(2);

        final outcome = await runner.runOrResume(task, ZfaContext.root());

        expect(ran, 1);
        expect(outcome.errorOrNull!.code, 'task_lease_superseded');
        expect(
          (await storage.loadTask(task.taskId))!.status,
          ZfaTaskStatus.running,
          reason: 'the record is never marked completed behind a fenced write',
        );
      },
    );

    test('a fenced completion write reports the lost lease', () async {
      final storage = _FlakyStorage(InMemoryTaskStorage());
      final task = _task('complete-fenced', <ZfaTaskPhase<Object?, Object?>>[
        _phase('only', body: (_) async => const Ok<Object?, AppFailure>(1)),
      ]);
      final runner = ZfaTaskRunner(storage: storage, ownerId: _ownerA);
      storage.failStatusFor.add(ZfaTaskStatus.completed);

      final outcome = await runner.runOrResume(task, ZfaContext.root());

      expect(outcome.errorOrNull!.code, 'task_lease_superseded');
      expect(
        (await storage.loadTask(task.taskId))!.status,
        ZfaTaskStatus.running,
      );
    });

    test('a runner that loses the race to a finishing owner replays its answer', () async {
      final storage = _FlakyStorage(InMemoryTaskStorage());
      final task = _task('race-to-completion', <ZfaTaskPhase<Object?, Object?>>[
        _phase('only', body: (_) async => const Ok<Object?, AppFailure>(1)),
      ]);
      // The first load (before the lease attempt) sees the running record the
      // contender would race against…
      await storage.upsertTask(
        _recordFor(
          task,
          status: ZfaTaskStatus.running,
          leaseExpiresAtMillis: 9000,
        ),
      );
      await storage.saveCheckpoint(
        _checkpointFor(
          task,
          0,
          status: ZfaCheckpointStatus.committed,
          wireOutput: const <String, Object?>{'n': 41},
        ),
        ownerId: _ownerA,
      );
      // …and by the time the contention reload happens the winner has finished.
      final runner = ZfaTaskRunner(
        storage: _CompletingOnSecondLoad(storage, task),
        ownerId: _ownerB,
      );

      final outcome = await runner.runOrResume(task, ZfaContext.root());

      expect(
        outcome.valueOrNull,
        41,
        reason: 'a contender that lost to a completed task replays its output',
      );
    });

    test(
      'a contention against a vanished record names the unknown holder',
      () async {
        final storage = _FlakyStorage(InMemoryTaskStorage());
        final task = _task('vanished', <ZfaTaskPhase<Object?, Object?>>[
          _phase('only', body: (_) async => const Ok<Object?, AppFailure>(1)),
        ]);
        await storage.upsertTask(
          _recordFor(
            task,
            status: ZfaTaskStatus.running,
            // A lease no wall clock can outlive, so the acquire is refused.
            leaseExpiresAtMillis: 1 << 62,
          ),
        );
        storage.vanishOnSecondLoad = true;
        final runner = ZfaTaskRunner(storage: storage, ownerId: _ownerB);

        final outcome = await runner.runOrResume(task, ZfaContext.root());

        final failure = outcome.errorOrNull!;
        expect(failure.code, 'task_lease_contention');
        expect(failure.message, contains('"unknown"'));
      },
    );
  });

  group('ZfaTaskRunner re-entrant compensation', () {
    test(
      'a failing phase-2 compensation parks the task in compensationFailed, is '
      'listed as incomplete, and resumeAll completes the compensation',
      () async {
        final storage = InMemoryTaskStorage();
        final clock = ZfaVirtualClock(5);
        final context = ZfaContext.root(clock: clock);
        final compensated = <String>[];
        var phaseTwoCompensations = 0;
        final task = _task('three-phase', <ZfaTaskPhase<Object?, Object?>>[
          _phase(
            'one',
            body: (_) async => const Ok<Object?, AppFailure>(1),
            compensate: (output, _) async {
              compensated.add('one');
              return const Ok<void, AppFailure>(null);
            },
          ),
          _phase(
            'two',
            body: (_) async => const Ok<Object?, AppFailure>(2),
            compensate: (output, _) async {
              phaseTwoCompensations++;
              compensated.add('two#$phaseTwoCompensations');
              if (phaseTwoCompensations == 1) {
                throw StateError('refund failed');
              }
              return const Ok<void, AppFailure>(null);
            },
          ),
          _phase(
            'three',
            body: (_) async => throw AppFailure.storage(message: 'ledger down'),
          ),
        ]);
        await storage.upsertTask(
          _recordFor(
            task,
            status: ZfaTaskStatus.running,
            leaseExpiresAtMillis: clock.nowMillis + 60000,
          ),
        );

        final first = await ZfaTaskRunner(
          storage: storage,
          ownerId: _ownerA,
        ).runOrResume(task, context);

        expect(first.errorOrNull, isA<CompositeAbortFailure>());
        final parked = await storage.loadTask(task.taskId);
        expect(parked!.status, ZfaTaskStatus.compensationFailed);
        expect(
          (await storage.listIncompleteTasks()).map((t) => t.taskId),
          <String>[task.taskId],
          reason: 'a half-undone task must never look finished',
        );
        final afterFirst = <int, ZfaCheckpointStatus>{
          for (final checkpoint in await storage.loadCheckpoints(task.taskId))
            checkpoint.phaseIndex: checkpoint.status,
        };
        expect(
          afterFirst[0],
          ZfaCheckpointStatus.compensated,
          reason: 'a compensation that succeeded is recorded as done',
        );
        expect(
          afterFirst[1],
          ZfaCheckpointStatus.committed,
          reason: 'a compensation that failed stays outstanding',
        );

        // A second owner resumes once the park is visible: only the
        // outstanding compensation runs, and the task settles aborted.
        final outcomes = await ZfaTaskRunner(
          storage: storage,
          ownerId: _ownerB,
          registry: _registryFor(task),
        ).resumeAll(context);

        expect(outcomes, hasLength(1));
        final outcome = outcomes.single;
        expect(outcome.taskId, task.taskId);
        expect(outcome.status, ZfaTaskStatus.aborted);
        expect(outcome.result.errorOrNull!.code, 'interrupted_compensated');
        expect(compensated, <String>[
          'two#1',
          'one',
          'two#2',
        ], reason: 'phase one is never compensated twice');
        expect(
          await storage.listIncompleteTasks(),
          isEmpty,
          reason: 'the settled task leaves the incomplete set',
        );
        final finalStatuses = <int, ZfaCheckpointStatus>{
          for (final checkpoint in await storage.loadCheckpoints(task.taskId))
            checkpoint.phaseIndex: checkpoint.status,
        };
        expect(finalStatuses[1], ZfaCheckpointStatus.compensated);
      },
    );

    test(
      'a compensation whose mark is fenced reports the lost lease',
      () async {
        final storage = _FlakyStorage(InMemoryTaskStorage());
        final task = _task('mark-fenced', <ZfaTaskPhase<Object?, Object?>>[
          _phase(
            'one',
            body: (_) async => const Ok<Object?, AppFailure>(1),
            compensate: (output, _) async => const Ok<void, AppFailure>(null),
          ),
          _phase(
            'two',
            body: (_) async => throw AppFailure.storage(message: 'disk'),
          ),
        ]);
        final runner = ZfaTaskRunner(storage: storage, ownerId: _ownerA);
        // writes: phase one pending (1), phase one committed (2), phase two
        // pending (3), and the compensation mark on phase one (4).
        storage.failCheckpointWrite.add(4);

        final outcome = await runner.runOrResume(task, ZfaContext.root());

        expect(outcome.errorOrNull!.code, 'task_lease_superseded');
        expect(
          (await storage.loadCheckpoints(task.taskId))
              .firstWhere((checkpoint) => checkpoint.phaseIndex == 0)
              .status,
          ZfaCheckpointStatus.committed,
          reason:
              'the fenced mark never lands, so the phase still reads as '
              'awaiting compensation',
        );
      },
    );

    test('a reverse sweep whose renewal is refused reports the lost lease and '
        'leaves the checkpoint uncompensated', () async {
      final storage = _FlakyStorage(InMemoryTaskStorage());
      var compensations = 0;
      final task = _task('sweep-renew', <ZfaTaskPhase<Object?, Object?>>[
        _phase(
          'one',
          body: (_) async => const Ok<Object?, AppFailure>(1),
          compensate: (output, _) async {
            compensations++;
            return const Ok<void, AppFailure>(null);
          },
        ),
      ]);
      await storage.upsertTask(
        _recordFor(task, status: ZfaTaskStatus.compensationFailed),
      );
      await storage.saveCheckpoint(
        _checkpointFor(
          task,
          0,
          status: ZfaCheckpointStatus.committed,
          wireOutput: const <String, Object?>{'n': 1},
        ),
        ownerId: _ownerA,
      );
      storage.failRenew = true;

      final outcome = await ZfaTaskRunner(
        storage: storage,
        ownerId: _ownerB,
        registry: _registryFor(task),
      ).resumeOne((await storage.loadTask(task.taskId))!, ZfaContext.root());

      expect(outcome.result.errorOrNull!.code, 'task_lease_superseded');
      expect(
        compensations,
        0,
        reason: 'a lost lease stops before the side effect runs',
      );
      expect(
        (await storage.loadCheckpoints(task.taskId)).single.status,
        ZfaCheckpointStatus.committed,
        reason: 'nothing was compensated, so nothing is marked compensated',
      );
    });

    test(
      'a reverse sweep that cannot write its aborting status stops there',
      () async {
        final storage = _FlakyStorage(InMemoryTaskStorage());
        final task = _task('aborting-fenced', <ZfaTaskPhase<Object?, Object?>>[
          _phase(
            'one',
            body: (_) async => throw AppFailure.storage(message: 'disk'),
          ),
        ]);
        final runner = ZfaTaskRunner(storage: storage, ownerId: _ownerA);
        storage.failStatusFor.add(ZfaTaskStatus.aborting);

        final outcome = await runner.runOrResume(task, ZfaContext.root());

        expect(outcome.errorOrNull!.code, 'task_lease_superseded');
      },
    );

    test(
      'a reverse sweep whose settlement write is fenced reports it',
      () async {
        final storage = _FlakyStorage(InMemoryTaskStorage());
        final task = _task('settle-fenced', <ZfaTaskPhase<Object?, Object?>>[
          _phase(
            'one',
            body: (_) async => throw AppFailure.storage(message: 'disk'),
          ),
        ]);
        final runner = ZfaTaskRunner(storage: storage, ownerId: _ownerA);
        storage.failStatusFor.add(ZfaTaskStatus.failed);

        final outcome = await runner.runOrResume(task, ZfaContext.root());

        expect(outcome.errorOrNull!.code, 'task_lease_superseded');
      },
    );

    test('a reverse sweep whose settlement renewal is refused reports the lost '
        'lease and leaves the task retryable', () async {
      final storage = _FlakyStorage(InMemoryTaskStorage());
      var compensations = 0;
      final task = _task('settle-renew', <ZfaTaskPhase<Object?, Object?>>[
        _phase(
          'one',
          body: (_) async => const Ok<Object?, AppFailure>(1),
          compensate: (output, _) async {
            compensations++;
            // Every compensation has now succeeded: the renewal the settle
            // write renews first is the next call, so refusing renewals from
            // here on refuses exactly that one.
            storage.failRenew = true;
            return const Ok<void, AppFailure>(null);
          },
        ),
      ]);
      await storage.upsertTask(
        _recordFor(task, status: ZfaTaskStatus.compensationFailed),
      );
      await storage.saveCheckpoint(
        _checkpointFor(
          task,
          0,
          status: ZfaCheckpointStatus.committed,
          wireOutput: const <String, Object?>{'n': 1},
        ),
        ownerId: _ownerA,
      );

      final outcome = await ZfaTaskRunner(
        storage: storage,
        ownerId: _ownerB,
        registry: _registryFor(task),
      ).resumeOne((await storage.loadTask(task.taskId))!, ZfaContext.root());

      expect(compensations, 1);
      expect(outcome.result.errorOrNull!.code, 'task_lease_superseded');
      expect(
        (await storage.loadCheckpoints(task.taskId)).single.status,
        ZfaCheckpointStatus.compensated,
        reason:
            'the side effect landed and its mark is durable, so the retry '
            'does not compensate it twice',
      );
      expect(
        (await storage.loadTask(task.taskId))!.status,
        ZfaTaskStatus.aborting,
        reason: 'the settle write renewed first and never ran',
      );
    });

    test('a retry that fails again reports the compensation failure', () async {
      final storage = InMemoryTaskStorage();
      final task = _task('retry-fails', <ZfaTaskPhase<Object?, Object?>>[
        _phase(
          'one',
          body: (_) async => const Ok<Object?, AppFailure>(1),
          compensate: (output, _) async =>
              throw AppFailure.storage(message: 'refund still down'),
        ),
      ]);
      await storage.upsertTask(
        _recordFor(task, status: ZfaTaskStatus.compensationFailed),
      );
      await storage.saveCheckpoint(
        _checkpointFor(
          task,
          0,
          status: ZfaCheckpointStatus.committed,
          wireOutput: const <String, Object?>{'n': 1},
        ),
        ownerId: _ownerA,
      );

      final outcome = await ZfaTaskRunner(
        storage: storage,
        ownerId: _ownerB,
        registry: _registryFor(task),
      ).resumeOne((await storage.loadTask(task.taskId))!, ZfaContext.root());

      expect(outcome.result.errorOrNull, isA<CompositeAbortFailure>());
      expect(outcome.result.errorOrNull!.message, 'resumed_compensation_retry');
      expect(
        outcome.status,
        ZfaTaskStatus.compensationFailed,
        reason: 'a retry that fails again parks the task once more',
      );
    });

    test('a long phase renews its own lease', () async {
      final storage = InMemoryTaskStorage();
      final clock = ZfaVirtualClock(17);
      final start = clock.nowMillis;
      var renewed = false;
      final task = _task('long-phase', <ZfaTaskPhase<Object?, Object?>>[
        _phase(
          'only',
          body: (runtime) async {
            clock.advance(const Duration(seconds: 10));
            renewed = await runtime.renewLease();
            return const Ok<Object?, AppFailure>(1);
          },
        ),
      ]);

      final outcome = await ZfaTaskRunner(
        storage: storage,
        ownerId: _ownerA,
        leaseDuration: const Duration(seconds: 30),
      ).runOrResume(task, ZfaContext.root(clock: clock));

      expect(outcome.valueOrNull, 1);
      expect(renewed, isTrue);
      expect(
        (await storage.loadTask(task.taskId))!.leaseExpiresAtMillis,
        start + const Duration(seconds: 40).inMilliseconds,
        reason: 'the phase extended the lease from the instant it ran at',
      );
    });

    test(
      'a parked task whose compensations all landed settles aborted',
      () async {
        final storage = InMemoryTaskStorage();
        var compensations = 0;
        final task = _task('nothing-left', <ZfaTaskPhase<Object?, Object?>>[
          _phase(
            'one',
            body: (_) async => const Ok<Object?, AppFailure>(1),
            compensate: (output, _) async {
              compensations++;
              return const Ok<void, AppFailure>(null);
            },
          ),
        ]);
        await storage.upsertTask(
          _recordFor(task, status: ZfaTaskStatus.compensationFailed),
        );
        await storage.saveCheckpoint(
          _checkpointFor(
            task,
            0,
            status: ZfaCheckpointStatus.compensated,
            wireOutput: const <String, Object?>{'n': 1},
          ),
          ownerId: _ownerA,
        );

        final outcome = await ZfaTaskRunner(
          storage: storage,
          ownerId: _ownerB,
          registry: _registryFor(task),
        ).resumeOne((await storage.loadTask(task.taskId))!, ZfaContext.root());

        expect(compensations, 0, reason: 'a compensated phase is never re-run');
        expect(outcome.status, ZfaTaskStatus.aborted);
      },
    );

    test(
      'resumeOne reports the pre-attempt status when the record vanished',
      () async {
        final storage = _FlakyStorage(InMemoryTaskStorage());
        final task = _task('vanishing', <ZfaTaskPhase<Object?, Object?>>[
          _phase('only', body: (_) async => const Ok<Object?, AppFailure>(1)),
        ]);
        final record = _recordFor(task, status: ZfaTaskStatus.running);
        await storage.upsertTask(record);
        storage.vanishOnSecondLoad = true;

        final outcome = await ZfaTaskRunner(
          storage: storage,
          ownerId: _ownerA,
          registry: _registryFor(task),
        ).resumeOne(record, ZfaContext.root());

        expect(outcome.status, ZfaTaskStatus.running);
        expect(outcome.taskName, task.name);
      },
    );

    test('a storage error in the post-attempt read degrades that task, not the '
        'sweep', () async {
      final storage = _FlakyStorage(InMemoryTaskStorage());
      final task = _task('load-throws', <ZfaTaskPhase<Object?, Object?>>[
        _phase('only', body: (_) async => const Ok<Object?, AppFailure>(1)),
      ]);
      final record = _recordFor(task, status: ZfaTaskStatus.running);
      await storage.upsertTask(record);
      storage.throwOnSecondLoad = true;

      final outcome = await ZfaTaskRunner(
        storage: storage,
        ownerId: _ownerA,
        registry: _registryFor(task),
      ).resumeOne(record, ZfaContext.root());

      expect(
        outcome.status,
        ZfaTaskStatus.running,
        reason: 'the pre-attempt status is the fallback',
      );
      expect(
        outcome.result.valueOrNull,
        1,
        reason: 'the attempt itself still succeeded',
      );
    });
  });
}

/// Delegates to [inner], but answers a **completed** record on the second load —
/// the contender lost the lease race to an owner that then finished the task.
final class _CompletingOnSecondLoad implements ZfaTaskStorage {
  _CompletingOnSecondLoad(this._inner, this._task);

  final _FlakyStorage _inner;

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
  final ZfaTask<_Intent, int> _task;
  int _loads = 0;

  @override
  Future<ZfaTaskRecord?> loadTask(String taskId) async {
    _loads++;
    if (_loads > 1) {
      return _recordFor(_task, status: ZfaTaskStatus.completed);
    }
    return _inner.loadTask(taskId);
  }

  @override
  Future<bool> tryAcquire(ZfaTaskRecord candidate, {required int nowMillis}) =>
      Future<bool>.value(false);

  @override
  Future<void> upsertTask(ZfaTaskRecord record) => _inner.upsertTask(record);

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
  Future<bool> saveCheckpoint(
    ZfaTaskCheckpoint checkpoint, {
    required String ownerId,
  }) => _inner.saveCheckpoint(checkpoint, ownerId: ownerId);

  @override
  Future<List<ZfaTaskCheckpoint>> loadCheckpoints(String taskId) =>
      _inner.loadCheckpoints(taskId);

  @override
  Future<void> compactCompletedBefore(int maxRetainedCompleted) =>
      _inner.compactCompletedBefore(maxRetainedCompleted);
}
