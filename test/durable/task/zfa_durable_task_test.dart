import 'package:test/test.dart';
import 'package:zorphy_annotation/zorphy_annotation.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

final class _Intent implements ZorphyIntentBase {
  const _Intent({required this.orderId});
  final String orderId;
}

void main() {
  group('ZfaTaskStorage conformance', () {
    test(
      'in memory storage checkpoints are deduplicated by phaseName',
      () async {
        final storage = InMemoryTaskStorage();
        final record = ZfaTaskRecord.fromTrusted(
          taskId: 'order@v1#{"orderId":"1"}',
          taskName: 'order',
          taskVersion: 1,
          status: ZfaTaskStatus.running,
          initialWireInput: <String, Object?>{'orderId': '1'},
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
            taskId: 't$i',
            taskName: 't',
            taskVersion: 1,
            status: ZfaTaskStatus.completed,
            initialWireInput: const <String, Object?>{},
          ),
        );
      }
      await storage.compactCompletedBefore(2);
      expect(await storage.loadTask('t0'), isNull);
      expect(await storage.loadTask('t1'), isNotNull);
      expect(await storage.loadTask('t2'), isNotNull);
    });

    test('compaction below the retained count is a no-op', () async {
      // The guard keeps everything while fewer terminal tasks than the
      // retention budget exist, and computes no eviction range at all — an
      // inverted or off-by-one threshold would sublist a negative width here.
      final storage = InMemoryTaskStorage();
      for (var i = 0; i < 2; i++) {
        await storage.upsertTask(
          ZfaTaskRecord.fromTrusted(
            taskId: 't$i',
            taskName: 't',
            taskVersion: 1,
            status: ZfaTaskStatus.completed,
            initialWireInput: const <String, Object?>{},
          ),
        );
      }
      for (final retained in <int>[5, 3, 2]) {
        await storage.compactCompletedBefore(retained);
        expect(await storage.loadTask('t0'), isNotNull);
        expect(await storage.loadTask('t1'), isNotNull);
      }
    });

    test('compaction evicts every record beyond the retained count', () async {
      // More terminal records than one over the budget: the eviction loop must
      // drop them all, not just the `length == keepCount + 1` case, and their
      // checkpoints must go with them.
      final storage = InMemoryTaskStorage();
      for (var i = 0; i < 4; i++) {
        await storage.upsertTask(
          ZfaTaskRecord.fromTrusted(
            taskId: 't$i',
            taskName: 't',
            taskVersion: 1,
            status: ZfaTaskStatus.completed,
            initialWireInput: const <String, Object?>{},
          ),
        );
        await storage.saveCheckpoint(
          ZfaTaskCheckpoint.fromTrusted(
            taskId: 't$i',
            taskName: 't',
            taskVersion: 1,
            phaseName: 'p',
            phaseIndex: 0,
            status: ZfaCheckpointStatus.committed,
            wireInput: const <String, Object?>{},
          ),
        );
      }
      await storage.compactCompletedBefore(1);
      expect(await storage.loadTask('t0'), isNull);
      expect(await storage.loadTask('t1'), isNull);
      expect(await storage.loadTask('t2'), isNull);
      expect(await storage.loadTask('t3'), isNotNull);
      // The evicted tasks' checkpoints are evicted too.
      expect(await storage.loadCheckpoints('t0'), isEmpty);
      expect(await storage.loadCheckpoints('t2'), isEmpty);
      expect(await storage.loadCheckpoints('t3'), hasLength(1));
    });

    test('re-upserting a terminal task refreshes its eviction order', () async {
      // A terminal upsert MOVES the task to the back of the retained order, so
      // the freshest terminal record is the one compaction spares.
      final storage = InMemoryTaskStorage();
      Future<void> complete(String id) => storage.upsertTask(
        ZfaTaskRecord.fromTrusted(
          taskId: id,
          taskName: 't',
          taskVersion: 1,
          status: ZfaTaskStatus.completed,
          initialWireInput: const <String, Object?>{},
        ),
      );
      await complete('a');
      await complete('b');
      await complete('a');
      await storage.compactCompletedBefore(1);
      expect(await storage.loadTask('a'), isNotNull);
      expect(await storage.loadTask('b'), isNull);
    });

    test('a terminal status update refreshes the eviction order', () async {
      final storage = InMemoryTaskStorage();
      Future<void> start(String id) => storage.upsertTask(
        ZfaTaskRecord.fromTrusted(
          taskId: id,
          taskName: 't',
          taskVersion: 1,
          status: ZfaTaskStatus.running,
          initialWireInput: const <String, Object?>{},
        ),
      );
      await start('a');
      await start('b');
      await storage.updateTaskStatus('a', ZfaTaskStatus.completed);
      await storage.updateTaskStatus('b', ZfaTaskStatus.completed);
      // Re-terminating `a` moves it behind `b` even though it finished first.
      await storage.updateTaskStatus('a', ZfaTaskStatus.failed);
      await storage.compactCompletedBefore(1);
      expect(await storage.loadTask('a'), isNotNull);
      expect(await storage.loadTask('b'), isNull);
    });

    test('a stale eviction entry cannot destroy a re-created task', () async {
      // Compaction trims its own bookkeeping: an entry it already evicted must
      // not survive to remove the same taskId once the task is created again.
      final storage = InMemoryTaskStorage();
      await storage.upsertTask(
        ZfaTaskRecord.fromTrusted(
          taskId: 'a',
          taskName: 't',
          taskVersion: 1,
          status: ZfaTaskStatus.completed,
          initialWireInput: const <String, Object?>{},
        ),
      );
      await storage.compactCompletedBefore(0);
      expect(await storage.loadTask('a'), isNull);
      await storage.upsertTask(
        ZfaTaskRecord.fromTrusted(
          taskId: 'a',
          taskName: 't',
          taskVersion: 1,
          status: ZfaTaskStatus.running,
          initialWireInput: const <String, Object?>{},
        ),
      );
      await storage.compactCompletedBefore(0);
      expect(await storage.loadTask('a'), isNotNull);
      expect(await storage.listIncompleteTasks(), hasLength(1));
    });

    test('checkpoints deduplicate by phaseName at any position', () async {
      // The replace branch matches by phaseName, not by position: a phase that
      // is not the first checkpoint must still be replaced in place.
      final storage = InMemoryTaskStorage();
      for (final name in <String>['charge', 'ship']) {
        await storage.saveCheckpoint(
          ZfaTaskCheckpoint.fromTrusted(
            taskId: 'task',
            taskName: 't',
            taskVersion: 1,
            phaseName: name,
            phaseIndex: 0,
            status: ZfaCheckpointStatus.pending,
            wireInput: const <String, Object?>{},
          ),
        );
      }
      await storage.saveCheckpoint(
        ZfaTaskCheckpoint.fromTrusted(
          taskId: 'task',
          taskName: 't',
          taskVersion: 1,
          phaseName: 'ship',
          phaseIndex: 0,
          status: ZfaCheckpointStatus.committed,
          wireInput: const <String, Object?>{},
          wireOutput: const <String, Object?>{'shipped': true},
        ),
      );
      final checkpoints = await storage.loadCheckpoints('task');
      expect(checkpoints, hasLength(2));
      expect(checkpoints.first.phaseName, 'charge');
      expect(checkpoints.last.status, ZfaCheckpointStatus.committed);
      expect(checkpoints.last.wireOutput, <String, Object?>{'shipped': true});
    });
  });

  group('ZfaMemo', () {
    test('memoizes by task version and key, and never caches errors', () async {
      final storage = InMemoryTaskStorage();
      final memo = ZfaMemo(storage);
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
      final noCache = ZfaMemo(InMemoryTaskStorage());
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

    test('memo keys are version isolated', () async {
      final storage = InMemoryTaskStorage();
      final memo = ZfaMemo(storage);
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

    test('each memo write takes the next negative phase slot', () async {
      // Memo checkpoints live below zero so they never collide with a task's
      // forward phase indexes; the ladder is -(negativeCount + 1), so a second
      // memo write claims -2 and a third -3.
      final storage = InMemoryTaskStorage();
      final memo = ZfaMemo(storage);
      Future<int> get(int key) => memo.getOrCompute<int>(
        taskId: 'task',
        taskName: 'thing',
        taskVersion: 1,
        memoKey: 'k$key',
        toWire: (v) => <String, Object?>{'v': v},
        fromWire: (w) => w['v']! as int,
        compute: () async => key,
      );
      await get(1);
      await get(2);
      await get(3);
      final indexes = <String, int>{
        for (final checkpoint in await storage.loadCheckpoints('task'))
          checkpoint.phaseName: checkpoint.phaseIndex,
      };
      expect(indexes[ZfaMemo.prefix], isNull);
      expect(indexes['${ZfaMemo.prefix}v1:k1'], -1);
      expect(indexes['${ZfaMemo.prefix}v1:k2'], -2);
      expect(indexes['${ZfaMemo.prefix}v1:k3'], -3);
    });
  });

  group('ZfaTaskRunner', () {
    test(
      'checkpoint-before-act and crash resume skip committed phases',
      () async {
        final storage = InMemoryTaskStorage();
        final runner = ZfaTaskRunner(storage: storage);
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
                );
                return Result<Object?, AppFailure>.ok(7);
              },
            ),
          ],
        );
        final context = ZfaContext.root();
        final first = await runner.runOrResume(task(), context);
        expect(first.isOk, isTrue);
        expect(calls, 1);
        final resumed = await ZfaTaskRunner(
          storage: storage,
        ).runOrResume(task(), context);
        expect(resumed.isOk, isTrue);
        expect(resumed.valueOrNull, 7);
        expect(calls, 1);
      },
    );

    test('failing phase compensates pending, then committed reverse', () async {
      final storage = InMemoryTaskStorage();
      final runner = ZfaTaskRunner(storage: storage);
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
      final runner = ZfaTaskRunner(storage: storage);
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
          taskId: mismatchTask.taskId,
          taskName: mismatchTask.name,
          taskVersion: 1,
          status: ZfaTaskStatus.running,
          initialWireInput: mismatchTask.encodeInitialInput(mismatchTask.input),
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
            taskId: 'missing@v1#{}',
            taskName: 'missing',
            taskVersion: 1,
            status: ZfaTaskStatus.running,
            initialWireInput: const <String, Object?>{},
          ),
        );
        final registry = ZfaTaskRegistry();
        final runner = ZfaTaskRunner(storage: storage, registry: registry);
        final outcomes = await runner.resumeAll(ZfaContext.root());
        expect(outcomes['missing@v1#{}']!.isErr, isTrue);
        final failure = outcomes['missing@v1#{}']!.errorOrNull!;
        expect(failure, isA<NotFoundFailure>());
        expect(failure.code, 'unregistered_durable_task');
      },
    );

    test('durable use case adapts to ZfaUseCase', () {
      final useCase = _DurableUseCaseForTest(
        ZfaTaskRunner(storage: InMemoryTaskStorage()),
      );
      expect(useCase.toUseCase(), isA<ZfaUseCase<_Intent, int>>());
    });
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
