import 'package:test/test.dart';

import 'package:zuraffa_core/durable.dart';
import 'package:zuraffa_core/runtime.dart';

/// The input the fixtures carry; the phase sees only the encoded wire, so the
/// payload is opaque to the runner.
class _Intent {
  const _Intent(this.id);

  final String id;
}

/// A one-phase task that records [runtime.attempt] on every execution and
/// fails retryable (or fatal) for the first [failTimes] executions, then
/// succeeds with the execution count as its output.
({ZfaTask<_Intent, int> task, List<int> attempts, List<String> compensated})
_flakyTask({
  required ZfaTaskRetryPolicy policy,
  required int failTimes,
  required bool retryable,
  List<String>? compensated,
}) {
  final attempts = <int>[];
  final log = compensated ?? <String>[];
  final task = ZfaTask<_Intent, int>(
    name: 'flaky',
    version: 1,
    input: const _Intent('i'),
    extractIdentity: (intent) => <String, Object?>{'id': intent.id},
    encodeInitialInput: (intent) => <String, Object?>{'n': 0, 'id': intent.id},
    decodeFinalOutput: (wire) => wire['n']! as int,
    retryPolicy: policy,
    phases: <ZfaTaskPhase<Object?, Object?>>[
      ZfaTaskPhase<Object?, Object?>(
        name: 'work',
        decodeInput: (wire) => wire['n'],
        encodeInput: (input) => <String, Object?>{'n': input},
        decodeOutput: (wire) => wire['n'],
        encodeOutput: (output) => <String, Object?>{'n': output},
        execute: (input, runtime) async {
          final attempt = runtime.attempt;
          attempts.add(attempt);
          if (attempts.length <= failTimes) {
            throw retryable
                ? NetworkFailure.fromTrusted(
                    message: 'transient $attempt',
                    isRetryable: true,
                  )
                : StateError('fatal $attempt');
          }
          return Ok<Object?, AppFailure>(attempts.length);
        },
        compensatePending: (input, _) async {
          log.add('pending:$input');
          return const Ok<void, AppFailure>(null);
        },
      ),
    ],
  );
  return (task: task, attempts: attempts, compensated: log);
}

/// A child task that fails retryable and therefore parks under [policy].
ZfaTask<_Intent, int> _parkableChild(String parentId, String childKey) {
  return ZfaTask<_Intent, int>(
    name: 'child',
    version: 1,
    input: const _Intent('c'),
    parentId: parentId,
    childKey: childKey,
    extractIdentity: (intent) => <String, Object?>{'id': intent.id},
    encodeInitialInput: (intent) => <String, Object?>{'n': 0, 'id': intent.id},
    decodeFinalOutput: (wire) => wire['n']! as int,
    retryPolicy: ZfaTaskRetryPolicy.linear(
      maxAttempts: 3,
      retryBackoff: Duration(seconds: 1),
    ),
    phases: <ZfaTaskPhase<Object?, Object?>>[
      ZfaTaskPhase<Object?, Object?>(
        name: 'work',
        decodeInput: (wire) => wire['n'],
        encodeInput: (input) => <String, Object?>{'n': input},
        decodeOutput: (wire) => wire['n'],
        encodeOutput: (output) => <String, Object?>{'n': output},
        execute: (input, runtime) async => throw NetworkFailure.fromTrusted(
          message: 'child transient',
          isRetryable: true,
        ),
      ),
    ],
  );
}

/// A one-phase parent that runs a parkable child and returns its outcome, so
/// the parent parks on the child's due instant through the runtime seam.
ZfaTask<_Intent, int> _parentRunningChild() {
  return ZfaTask<_Intent, int>(
    name: 'parent',
    version: 1,
    input: const _Intent('p'),
    extractIdentity: (intent) => <String, Object?>{'id': intent.id},
    encodeInitialInput: (intent) => <String, Object?>{'n': 0, 'id': intent.id},
    decodeFinalOutput: (wire) => wire['n']! as int,
    retryPolicy: ZfaTaskRetryPolicy.noRetry(),
    phases: <ZfaTaskPhase<Object?, Object?>>[
      ZfaTaskPhase<Object?, Object?>(
        name: 'fan',
        decodeInput: (wire) => wire['n'],
        encodeInput: (input) => <String, Object?>{'n': input},
        decodeOutput: (wire) => wire['n'],
        encodeOutput: (output) => <String, Object?>{'n': output},
        execute: (input, runtime) async {
          return runtime.childTask<_Intent, int>(
            childKey: 'k1',
            build: (parentId, childKey) => _parkableChild(parentId, childKey),
          );
        },
        compensate: (output, _) async => const Ok<void, AppFailure>(null),
        compensatePending: (input, _) async => const Ok<void, AppFailure>(null),
      ),
    ],
  );
}

void main() {
  group('ZfaPhaseRuntime.attempt (issue #876)', () {
    test(
      'AC-1: attempt increments across retries and the row records them',
      () async {
        final storage = InMemoryTaskStorage();
        final policy = ZfaTaskRetryPolicy.linear(
          maxAttempts: 3,
          retryBackoff: Duration(seconds: 1),
        );
        final fixture = _flakyTask(
          policy: policy,
          failTimes: 2,
          retryable: true,
        );
        final runner = ZfaTaskRunner(
          storage: storage,
          ownerId: 'owner',
          retryPolicy: policy,
        );
        final clock = ZfaVirtualClock.atEpoch(
          DateTime.fromMillisecondsSinceEpoch(2000, isUtc: true),
        );

        var outcome = await runner.runOrResume(
          fixture.task,
          ZfaContext.root(clock: clock),
        );
        expect(outcome.isErr, isTrue);
        expect(fixture.attempts, [1]);

        clock.advance(const Duration(seconds: 5));
        outcome = await runner.runOrResume(
          fixture.task,
          ZfaContext.root(clock: clock),
        );
        expect(outcome.isErr, isTrue);
        expect(fixture.attempts, [1, 2]);

        clock.advance(const Duration(seconds: 5));
        outcome = await runner.runOrResume(
          fixture.task,
          ZfaContext.root(clock: clock),
        );
        expect(outcome.isOk, isTrue, reason: '${outcome.errorOrNull}');
        expect(fixture.attempts, [1, 2, 3]);

        final record = await storage.loadTask(fixture.task.taskId);
        expect(record!.status, ZfaTaskStatus.completed);
        expect(record.attemptCount, 2, reason: 'two attempts parked the task');
      },
    );
  });

  group('the post-phase park seam (issue #876)', () {
    test(
      'AC-2: the hook patches the row with the runner-computed due instant',
      () async {
        final storage = InMemoryTaskStorage();
        final parks = <(int, int)>[];
        final policy = ZfaTaskRetryPolicy.linear(
          maxAttempts: 3,
          retryBackoff: Duration(seconds: 1),
        );
        final fixture = _flakyTask(
          policy: policy,
          failTimes: 99,
          retryable: true,
        );
        final runner = ZfaTaskRunner(
          storage: storage,
          ownerId: 'owner',
          retryPolicy: policy,
          onTaskParked: (attempt, due) => parks.add((attempt, due)),
        );
        final clock = ZfaVirtualClock.atEpoch(
          DateTime.fromMillisecondsSinceEpoch(2000, isUtc: true),
        );

        final outcome = await runner.runOrResume(
          fixture.task,
          ZfaContext.root(clock: clock),
        );
        expect(outcome.isErr, isTrue);
        // The hook fires with the attempt and the exact instant written to the
        // row: attempt 1 at now + 1s, independently computed from the policy.
        expect(parks, [(1, 3000)]);
        final record = await storage.loadTask(fixture.task.taskId);
        expect(record!.status, ZfaTaskStatus.waiting);
        expect(record.attemptCount, 1);
        expect(
          record.nextAttemptAtMillis,
          3000,
          reason:
              'the row carries the runner-computed deadline, not the hook’s '
              'guess',
        );

        clock.advance(const Duration(seconds: 5));
        await runner.runOrResume(fixture.task, ZfaContext.root(clock: clock));
        expect(parks, [(1, 3000), (2, 9000)]);
        final record2 = await storage.loadTask(fixture.task.taskId);
        expect(record2!.attemptCount, 2);
        expect(record2.nextAttemptAtMillis, 9000);
      },
    );

    test('AC-2: the hook fires when a parked child parks the parent', () async {
      final storage = InMemoryTaskStorage();
      final parks = <(int, int)>[];
      final runner = ZfaTaskRunner(
        storage: storage,
        ownerId: 'owner',
        onTaskParked: (attempt, due) => parks.add((attempt, due)),
      );
      final clock = ZfaVirtualClock.atEpoch(
        DateTime.fromMillisecondsSinceEpoch(2000, isUtc: true),
      );
      final parentTask = _parentRunningChild();

      final outcome = await runner.runOrResume(
        parentTask,
        ZfaContext.root(clock: clock),
      );
      expect(outcome.isErr, isTrue);

      final childDue = 3000; // child attempt 1: 2000 + 1s
      // The child parks and the parent inherits the park: both rows carry the
      // child's runner-computed deadline and the hook saw it twice (child +
      // parent), each with the attempt and that instant.
      expect(parks, [(1, childDue), (1, childDue)]);
      final parent = await storage.loadTask(parentTask.taskId);
      final child = await storage.loadTask('${parentTask.taskId}/k1');
      expect(parent!.status, ZfaTaskStatus.waiting);
      expect(child!.status, ZfaTaskStatus.waiting);
      expect(parent.nextAttemptAtMillis, childDue);
      expect(child.nextAttemptAtMillis, childDue);
    });

    test(
      'AC-2: a throwing park hook cannot change the settle (fail-closed)',
      () async {
        final storage = InMemoryTaskStorage();
        final policy = ZfaTaskRetryPolicy.linear(
          maxAttempts: 3,
          retryBackoff: Duration(seconds: 1),
        );
        final fixture = _flakyTask(
          policy: policy,
          failTimes: 99,
          retryable: true,
        );
        final runner = ZfaTaskRunner(
          storage: storage,
          ownerId: 'owner',
          retryPolicy: policy,
          onTaskParked: (attempt, due) => throw StateError('hook boom'),
        );
        final clock = ZfaVirtualClock.atEpoch(
          DateTime.fromMillisecondsSinceEpoch(2000, isUtc: true),
        );

        final outcome = await runner.runOrResume(
          fixture.task,
          ZfaContext.root(clock: clock),
        );

        // The row is parked exactly as without the hook, and the caller still
        // gets the phase's own failure — a hook throw must not masquerade as
        // the task outcome or lose the park.
        expect(outcome.isErr, isTrue);
        expect(outcome.errorOrNull?.message, 'transient 1');
        final record = await storage.loadTask(fixture.task.taskId);
        expect(record!.status, ZfaTaskStatus.waiting);
        expect(record.nextAttemptAtMillis, 3000);
        expect(record.attemptCount, 1);
      },
    );
  });

  group('non-retrying tasks are unchanged (issue #876)', () {
    test(
      'AC-3: a non-retrying failure still compensates and never parks',
      () async {
        final storage = InMemoryTaskStorage();
        final parks = <(int, int)>[];
        // A retry policy exists, but the failure is fatal: no retry, no park.
        final policy = ZfaTaskRetryPolicy.linear(
          maxAttempts: 3,
          retryBackoff: Duration(seconds: 1),
        );
        final fixture = _flakyTask(
          policy: policy,
          failTimes: 99,
          retryable: false,
          compensated: <String>[],
        );
        final runner = ZfaTaskRunner(
          storage: storage,
          ownerId: 'owner',
          retryPolicy: policy,
          onTaskParked: (attempt, due) => parks.add((attempt, due)),
        );
        final clock = ZfaVirtualClock.atEpoch(
          DateTime.fromMillisecondsSinceEpoch(2000, isUtc: true),
        );

        final outcome = await runner.runOrResume(
          fixture.task,
          ZfaContext.root(clock: clock),
        );

        expect(outcome.isErr, isTrue);
        expect(
          fixture.compensated,
          contains('pending:0'),
          reason: 'the fatal attempt is compensated as before',
        );
        final record = await storage.loadTask(fixture.task.taskId);
        expect(record!.status, ZfaTaskStatus.failed);
        expect(
          record.nextAttemptAtMillis,
          isNull,
          reason: 'a terminal failure is not parked',
        );
        expect(parks, isEmpty, reason: 'no park hook on a terminal failure');
      },
    );

    test(
      'AC-3: a successful task completes without parking (control)',
      () async {
        final storage = InMemoryTaskStorage();
        final parks = <(int, int)>[];
        final policy = ZfaTaskRetryPolicy.linear(
          maxAttempts: 3,
          retryBackoff: Duration(seconds: 1),
        );
        final fixture = _flakyTask(
          policy: policy,
          failTimes: 0,
          retryable: true,
        );
        final runner = ZfaTaskRunner(
          storage: storage,
          ownerId: 'owner',
          retryPolicy: policy,
          onTaskParked: (attempt, due) => parks.add((attempt, due)),
        );
        final clock = ZfaVirtualClock.atEpoch(
          DateTime.fromMillisecondsSinceEpoch(2000, isUtc: true),
        );

        final outcome = await runner.runOrResume(
          fixture.task,
          ZfaContext.root(clock: clock),
        );

        expect(outcome.valueOrNull, 1);
        expect(fixture.attempts, [1]);
        final record = await storage.loadTask(fixture.task.taskId);
        expect(record!.status, ZfaTaskStatus.completed);
        expect(record.nextAttemptAtMillis, isNull);
        expect(parks, isEmpty);
      },
    );
  });
}
