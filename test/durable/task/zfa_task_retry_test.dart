import 'dart:async';

import 'package:test/test.dart';

import 'package:zuraffa_core/durable.dart';
import 'package:zuraffa_core/runtime.dart';
import 'package:zorphy_annotation/zorphy_annotation.dart';

import '../../support/zorphy_polymorphic_doubles.dart';

/// The owner these fixtures lease their tasks as.
const String _owner = 'retry-owner';

final class _Intent
    with ZorphyPolymorphicDoubles, ZorphyIntentDoubles
    implements ZorphyIntentBase {
  const _Intent(this.id);

  final String id;
}

ZfaTaskPhase<Object?, Object?> _phase(
  String name,
  List<String> ran,
  List<String> compensated,
  Future<Result<Object?, AppFailure>> Function(int input) execute,
) => ZfaTaskPhase<Object?, Object?>(
  name: name,
  decodeInput: (wire) => wire['n'],
  encodeInput: (input) => <String, Object?>{'n': input},
  decodeOutput: (wire) => wire['n'],
  encodeOutput: (output) => <String, Object?>{'n': output},
  execute: (input, _) {
    ran.add(name);
    return execute(input! as int);
  },
  compensate: (output, _) async {
    compensated.add('$name:$output');
    return const Ok<void, AppFailure>(null);
  },
  compensatePending: (input, _) async {
    compensated.add('$name:pending:$input');
    return const Ok<void, AppFailure>(null);
  },
);

/// A three-phase task (fetch -> parse -> publish) whose third phase is the
/// one under test: every phase records that it ran, and every compensation
/// records that it ran.
ZfaTask<_Intent, int> _threePhaseTask({
  required _Intent input,
  required List<String> ran,
  required List<String> compensated,
  required Future<Result<Object?, AppFailure>> Function() publish,
  ZfaTaskRetryPolicy? retryPolicy,
}) => ZfaTask<_Intent, int>(
  name: 'retrying',
  version: 1,
  input: input,
  extractIdentity: (intent) => <String, Object?>{'id': intent.id},
  encodeInitialInput: (intent) => <String, Object?>{'n': 0, 'id': intent.id},
  decodeFinalOutput: (wire) => wire['n']! as int,
  retryPolicy: retryPolicy,
  phases: <ZfaTaskPhase<Object?, Object?>>[
    _phase(
      'fetch',
      ran,
      compensated,
      (value) async => Ok<Object?, AppFailure>(value + 1),
    ),
    _phase(
      'parse',
      ran,
      compensated,
      (value) async => Ok<Object?, AppFailure>(value + 1),
    ),
    _phase('publish', ran, compensated, (_) => publish()),
  ],
);

NetworkFailure _networkFailure() =>
    NetworkFailure.fromTrusted(message: '503 from publish', isRetryable: true);

/// One task fixture wired through storage, registry and a virtual clock, so a
/// resume is driven exactly as a host drives it.
final class _Harness {
  _Harness({
    ZfaTaskRetryPolicy runnerPolicy = const ZfaTaskRetryPolicy.noRetry(),
    ZfaTaskRetryPolicy? taskPolicy,
    Future<Result<Object?, AppFailure>> Function()? publish,
  }) : clock = ZfaVirtualClock(7) {
    final publishBody = publish ?? () async => Ok<Object?, AppFailure>(3);
    ZfaTask<_Intent, int> build(_Intent input) => _threePhaseTask(
      input: input,
      ran: ran,
      compensated: compensated,
      publish: publishBody,
      retryPolicy: taskPolicy,
    );
    registry.register<_Intent, int>(
      taskName: 'retrying',
      decodeInitialInput: (wire) => _Intent(wire['id']! as String),
      buildTask: build,
    );
    runner = ZfaTaskRunner(
      storage: storage,
      registry: registry,
      ownerId: _owner,
      retryPolicy: runnerPolicy,
    );
    task = build(const _Intent('i'));
  }

  final ZfaVirtualClock clock;
  final InMemoryTaskStorage storage = InMemoryTaskStorage();
  final ZfaTaskRegistry registry = ZfaTaskRegistry();
  final List<String> ran = <String>[];
  final List<String> compensated = <String>[];
  late final ZfaTask<_Intent, int> task;
  late final ZfaTaskRunner runner;

  ZfaContext get context => ZfaContext.root(clock: clock);

  Future<Result<int, AppFailure>> run() => runner.runOrResume(task, context);

  Future<ZfaTaskRecord> record() async =>
      (await storage.loadTask(task.taskId))!;
}

void main() {
  group('a retryable phase failure', () {
    test('a retry whose write is fenced out reports the lost lease', () async {
      // The scheduled-retry write is the one place a runner can lose the task
      // between "the phase failed retryably" and "park it": `recordAttempt`
      // refuses a write whose owner no longer holds the record. That answer
      // used to be swallowed, leaving a task parked under an owner that could
      // never resume it, so it is asserted here rather than left uncovered.
      late _Harness harness;
      harness = _Harness(
        runnerPolicy: ZfaTaskRetryPolicy.linear(
          maxAttempts: 3,
          retryBackoff: const Duration(seconds: 1),
        ),
        publish: () async {
          // Fence this runner out mid-run: after this the record belongs to
          // another owner, so its retry write is refused.
          final current = await harness.storage.loadTask(harness.task.taskId);
          await harness.storage.upsertTask(
            current!.copyWith(ownerId: 'another-owner'),
          );
          return Err<Object?, AppFailure>(_networkFailure());
        },
      );

      final outcome = await harness.run();

      expect(
        outcome.errorOrNull?.code,
        'task_lease_superseded',
        reason:
            'a fenced retry write must surface as a lost lease, not as '
            'a silently parked task',
      );
      // Nothing ran backwards: the retry was going to be scheduled, so the
      // committed phases are not compensated.
      expect(harness.compensated, isEmpty);
    });

    test(
      'parks the task with the memo intact instead of compensating it',
      () async {
        final harness = _Harness(
          runnerPolicy: ZfaTaskRetryPolicy.linear(
            maxAttempts: 3,
            retryBackoff: const Duration(seconds: 1),
          ),
          publish: () async => Err<Object?, AppFailure>(_networkFailure()),
        );
        final startedAt = harness.clock.nowMillis;

        final outcome = await harness.run();

        expect(outcome.errorOrNull, isA<NetworkFailure>());
        expect(harness.ran, <String>['fetch', 'parse', 'publish']);
        expect(
          harness.compensated,
          isEmpty,
          reason: 'a scheduled retry is not a rollback',
        );
        final record = await harness.record();
        expect(record.status, ZfaTaskStatus.waiting);
        expect(record.attemptCount, 1);
        expect(
          record.nextAttemptAtMillis,
          startedAt + const Duration(seconds: 1).inMilliseconds,
          reason: 'the wait is the policy backoff added to the clock instant',
        );
        expect(record.lastFailure, isNotNull);
        expect(
          record.leaseExpiresAtMillis,
          0,
          reason: 'a parked task is not running, so it holds no lease',
        );
      },
    );

    test('parks until the Retry-After the failure asked for', () async {
      final harness = _Harness(
        runnerPolicy: ZfaTaskRetryPolicy.linear(
          maxAttempts: 3,
          retryBackoff: const Duration(seconds: 1),
        ),
        publish: () async => Err<Object?, AppFailure>(
          NetworkFailure.fromTrusted(
            message: '429 from publish',
            isRetryable: true,
            retryAfter: const Duration(minutes: 10),
          ),
        ),
      );
      final startedAt = harness.clock.nowMillis;

      await harness.run();

      final record = await harness.record();
      expect(record.status, ZfaTaskStatus.waiting);
      expect(
        record.nextAttemptAtMillis,
        startedAt + const Duration(minutes: 10).inMilliseconds,
        reason: 'the server hint outranks the one-second backoff',
      );
    });

    test('caps the Retry-After at the policy maxDelay', () async {
      final harness = _Harness(
        runnerPolicy: ZfaTaskRetryPolicy.linear(
          maxAttempts: 3,
          retryBackoff: const Duration(seconds: 1),
          maxRetryDelay: const Duration(minutes: 2),
        ),
        publish: () async => Err<Object?, AppFailure>(
          NetworkFailure.fromTrusted(
            message: '429 from publish',
            isRetryable: true,
            retryAfter: const Duration(minutes: 10),
          ),
        ),
      );
      final startedAt = harness.clock.nowMillis;

      await harness.run();

      final record = await harness.record();
      expect(record.status, ZfaTaskStatus.waiting);
      expect(
        record.nextAttemptAtMillis,
        startedAt + const Duration(minutes: 2).inMilliseconds,
        reason: 'maxDelay is the ceiling even over the server hint',
      );
    });

    test('honors a rate limit Retry-After too', () async {
      final harness = _Harness(
        runnerPolicy: ZfaTaskRetryPolicy.linear(
          maxAttempts: 3,
          retryBackoff: const Duration(seconds: 1),
        ),
        publish: () async => Err<Object?, AppFailure>(
          RateLimitFailure.fromTrusted(
            message: '429 from publish',
            isRetryable: true,
            retryAfter: const Duration(minutes: 3),
          ),
        ),
      );
      final startedAt = harness.clock.nowMillis;

      await harness.run();

      final record = await harness.record();
      expect(record.status, ZfaTaskStatus.waiting);
      expect(
        record.nextAttemptAtMillis,
        startedAt + const Duration(minutes: 3).inMilliseconds,
      );
    });

    test('a retryable failure with no hint keeps the plain backoff', () async {
      final harness = _Harness(
        runnerPolicy: ZfaTaskRetryPolicy.linear(
          maxAttempts: 3,
          retryBackoff: const Duration(seconds: 2),
        ),
        publish: () async => Err<Object?, AppFailure>(
          TimeoutFailure.fromTrusted(message: 'no answer', isRetryable: true),
        ),
      );
      final startedAt = harness.clock.nowMillis;

      await harness.run();

      final record = await harness.record();
      expect(record.status, ZfaTaskStatus.waiting);
      expect(
        record.nextAttemptAtMillis,
        startedAt + const Duration(seconds: 2).inMilliseconds,
      );
    });

    test('is left alone by resumeAll while it is not due', () async {
      final harness = _Harness(
        runnerPolicy: ZfaTaskRetryPolicy.linear(
          maxAttempts: 3,
          retryBackoff: const Duration(seconds: 1),
        ),
        publish: () async => Err<Object?, AppFailure>(_networkFailure()),
      );
      await harness.run();
      harness.ran.clear();

      // Strictly before the due instant: the sweep must not re-enter it.
      harness.clock.advance(const Duration(milliseconds: 999));
      final outcomes = await harness.runner.resumeAll(harness.context);

      expect(outcomes, isEmpty);
      expect(harness.ran, isEmpty);
      expect((await harness.record()).status, ZfaTaskStatus.waiting);
    });

    test('is resumed by resumeAll at the exact due instant', () async {
      var publishCalls = 0;
      final harness = _Harness(
        runnerPolicy: ZfaTaskRetryPolicy.linear(
          maxAttempts: 3,
          retryBackoff: const Duration(seconds: 1),
        ),
        publish: () async {
          publishCalls++;
          return publishCalls == 1
              ? Err<Object?, AppFailure>(_networkFailure())
              : Ok<Object?, AppFailure>(3);
        },
      );
      await harness.run();
      harness.ran.clear();

      // Exactly due: `waiting && next > now` must not hold at equality.
      harness.clock.advance(const Duration(seconds: 1));
      final outcomes = await harness.runner.resumeAll(harness.context);

      expect(outcomes, hasLength(1));
      expect(harness.ran, <String>['publish']);
    });

    test(
      'is resumed by resumeAll when it is waiting without a due instant',
      () async {
        final harness = _Harness();
        await harness.storage.upsertTask(
          ZfaTaskRecord.fromTrusted(
            createdAtMillis: 0,
            updatedAtMillis: 0,
            taskId: harness.task.taskId,
            taskName: 'retrying',
            taskVersion: 1,
            status: ZfaTaskStatus.waiting,
            initialWireInput: const <String, Object?>{'n': 0, 'id': 'i'},
            ownerId: _owner,
            leaseExpiresAtMillis: 0,
            attemptCount: 1,
          ),
        );

        final outcomes = await harness.runner.resumeAll(harness.context);

        expect(
          outcomes,
          hasLength(1),
          reason:
              'a waiting record with no instant is not schedulable, so the '
              'sweep is the only thing that can move it',
        );
        expect((await harness.record()).status, ZfaTaskStatus.completed);
      },
    );

    test('resumes from the failing phase once resumeDue sees it due', () async {
      var publishCalls = 0;
      final harness = _Harness(
        runnerPolicy: ZfaTaskRetryPolicy.linear(
          maxAttempts: 3,
          retryBackoff: const Duration(seconds: 1),
        ),
        publish: () async {
          publishCalls++;
          return publishCalls == 1
              ? Err<Object?, AppFailure>(_networkFailure())
              : Ok<Object?, AppFailure>(3);
        },
      );
      await harness.run();
      harness.ran.clear();

      // Exactly at the due instant: due is `<=`, not `<`.
      harness.clock.advance(const Duration(seconds: 1));
      final outcomes = await harness.runner.resumeDue(harness.context);

      expect(outcomes, hasLength(1));
      expect(outcomes.single.result.valueOrNull, 3);
      expect(harness.ran, <String>[
        'publish',
      ], reason: 'the committed phases are the memo and must not re-run');
      expect((await harness.record()).status, ZfaTaskStatus.completed);
    });

    test(
      'compensates and fails on the attempt that exhausts maxAttempts',
      () async {
        final harness = _Harness(
          runnerPolicy: ZfaTaskRetryPolicy.linear(
            maxAttempts: 2,
            retryBackoff: const Duration(seconds: 1),
          ),
          publish: () async => Err<Object?, AppFailure>(_networkFailure()),
        );

        // Attempt 1: parked (1 < 2).
        await harness.run();
        expect((await harness.record()).status, ZfaTaskStatus.waiting);
        expect((await harness.record()).attemptCount, 1);

        // Attempt 2: the last one allowed, so it compensates and fails.
        harness.clock.advance(const Duration(seconds: 1));
        await harness.runner.resumeDue(harness.context);

        final record = await harness.record();
        expect(record.status, ZfaTaskStatus.failed);
        expect(record.attemptCount, 2);
        expect(
          record.nextAttemptAtMillis,
          isNull,
          reason: 'a terminal attempt schedules nothing',
        );
        expect(
          harness.compensated,
          containsAll(<String>['fetch:1', 'parse:2']),
          reason: 'the terminal attempt sweeps the committed phases',
        );
      },
    );

    test('a task policy overrides the runner default', () async {
      final harness = _Harness(
        taskPolicy: ZfaTaskRetryPolicy.linear(
          maxAttempts: 2,
          retryBackoff: const Duration(seconds: 5),
        ),
        publish: () async => Err<Object?, AppFailure>(_networkFailure()),
      );

      await harness.run();

      expect((await harness.record()).status, ZfaTaskStatus.waiting);
      expect((await harness.record()).attemptCount, 1);
    });
  });

  group('a non-retryable phase failure', () {
    test('compensates at once even under a retrying policy', () async {
      final harness = _Harness(
        runnerPolicy: ZfaTaskRetryPolicy.linear(
          maxAttempts: 5,
          retryBackoff: const Duration(seconds: 1),
        ),
        publish: () async => Err<Object?, AppFailure>(
          PolicyDeniedFailure.fromTrusted(
            message: 'forbidden',
            isRetryable: false,
          ),
        ),
      );

      await harness.run();

      final record = await harness.record();
      expect(record.status, ZfaTaskStatus.failed);
      expect(record.attemptCount, 1);
      expect(harness.compensated, isNotEmpty);
    });
  });

  group('resumeDue', () {
    test('bounds concurrent resumes with the pool', () async {
      final gate = Completer<void>();
      var started = 0;
      final harness = _Harness(
        runnerPolicy: ZfaTaskRetryPolicy.linear(
          maxAttempts: 3,
          retryBackoff: const Duration(seconds: 1),
        ),
        publish: () async {
          started++;
          await gate.future;
          return Ok<Object?, AppFailure>(3);
        },
      );
      // Two due waiting tasks whose built task ids are the seeded ones.
      for (final id in <String>['a', 'b']) {
        final intent = _Intent(id);
        final taskId = _threePhaseTask(
          input: intent,
          ran: <String>[],
          compensated: <String>[],
          publish: () async => Ok<Object?, AppFailure>(3),
        ).taskId;
        await harness.storage.upsertTask(
          ZfaTaskRecord.fromTrusted(
            createdAtMillis: 0,
            updatedAtMillis: 0,
            taskId: taskId,
            taskName: 'retrying',
            taskVersion: 1,
            status: ZfaTaskStatus.waiting,
            initialWireInput: <String, Object?>{'n': 0, 'id': id},
            ownerId: _owner,
            leaseExpiresAtMillis: 0,
            attemptCount: 1,
            nextAttemptAtMillis: 0,
          ),
        );
      }
      final pool = ZfaPool(1);
      final inFlight = harness.runner.resumeDue(harness.context, pool: pool);
      await Future<void>.delayed(Duration.zero);
      expect(started, 1, reason: 'a one-slot pool admits one resume at a time');
      gate.complete();
      final outcomes = await inFlight;
      expect(outcomes, hasLength(2));
      expect(started, 2);
    });

    test('a closed pool resumes nothing', () async {
      final harness = _Harness();
      final pool = ZfaPool(1);
      await pool.close();
      final outcomes = await harness.runner.resumeDue(
        harness.context,
        pool: pool,
      );
      expect(outcomes, isEmpty);
    });

    test('requires a registry like resumeAll', () {
      final runner = ZfaTaskRunner(
        storage: InMemoryTaskStorage(),
        ownerId: _owner,
      );
      expect(
        () => runner.resumeDue(ZfaContext.root()),
        throwsA(
          isA<StateError>().having(
            (error) => error.message,
            'message',
            contains('registry: ZfaTaskRegistry()'),
          ),
        ),
      );
    });
  });
}
