import 'dart:async';

import 'package:test/test.dart';

import 'package:zuraffa_core/durable.dart';
import 'package:zuraffa_core/runtime.dart';
import 'package:zorphy_annotation/zorphy_annotation.dart';

import '../../support/zorphy_polymorphic_doubles.dart';

/// The owner these fixtures lease their tasks as.
const String _owner = 'settle-owner';

final class _Intent
    with ZorphyPolymorphicDoubles, ZorphyIntentDoubles
    implements ZorphyIntentBase {
  const _Intent(this.id);

  final String id;
}

/// A storage that delegates to [inner] and can refuse the next renewal on
/// demand, simulating a runner that believes its lease is gone while the
/// record is still owned by it — the transient lease_superseded the issue
/// reports being compensated.
final class _DenyNextRenewalStorage implements ZfaTaskStorage {
  _DenyNextRenewalStorage(this._inner);

  final InMemoryTaskStorage _inner;
  bool denyNextRenewal = false;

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
  }) async {
    if (denyNextRenewal) {
      denyNextRenewal = false;
      return false;
    }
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
  }) => _inner.saveCheckpoint(checkpoint, ownerId: ownerId);

  @override
  Future<List<ZfaTaskCheckpoint>> loadCheckpoints(String taskId) =>
      _inner.loadCheckpoints(taskId);

  @override
  Future<void> compactCompletedBefore(int maxRetainedCompleted) =>
      _inner.compactCompletedBefore(maxRetainedCompleted);
}

ZfaTaskPhase<Object?, Object?> _phase(
  String name,
  List<String> ran,
  List<String> compensated, {
  required Future<Result<Object?, AppFailure>> Function(int input) execute,
  required void Function(int output) compensate,
  required void Function(int input) compensatePending,
}) => ZfaTaskPhase<Object?, Object?>(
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
    compensate(output! as int);
    return const Ok<void, AppFailure>(null);
  },
  compensatePending: (input, _) async {
    compensatePending(input! as int);
    return const Ok<void, AppFailure>(null);
  },
);

/// A one-phase parent whose phase runs a pre-seeded parked child `k1` (ignored)
/// and then a second child `k2`, returning k2's outcome.
ZfaTask<_Intent, int> _parentWithSecondChild({
  required String k2Failure, // 'fatal' | 'retryable'
  required ZfaTaskRetryPolicy parentPolicy,
  required List<String> compensated,
}) {
  return ZfaTask<_Intent, int>(
    name: 'parenting',
    version: 1,
    input: const _Intent('i'),
    extractIdentity: (intent) => <String, Object?>{'id': intent.id},
    encodeInitialInput: (intent) => <String, Object?>{'n': 0, 'id': intent.id},
    decodeFinalOutput: (wire) => wire['n']! as int,
    retryPolicy: parentPolicy,
    phases: <ZfaTaskPhase<Object?, Object?>>[
      ZfaTaskPhase<Object?, Object?>(
        name: 'fan',
        decodeInput: (wire) => wire['n'],
        encodeInput: (input) => <String, Object?>{'n': input},
        decodeOutput: (wire) => wire['n'],
        encodeOutput: (output) => <String, Object?>{'n': output},
        execute: (input, runtime) async {
          // k1 parks (pre-seeded waiting, not due); the parent continues.
          await runtime.childTask<_Intent, int>(
            childKey: 'k1',
            build: (parentId, childKey) => _childTask(
              parentId: parentId,
              childKey: childKey,
              succeed: true,
            ),
          );
          // k2 runs for real and fails the way the test says.
          return runtime.childTask<_Intent, int>(
            childKey: 'k2',
            build: (parentId, childKey) => _childTask(
              parentId: parentId,
              childKey: childKey,
              succeed: false,
              retryable: k2Failure == 'retryable',
            ),
          );
        },
        compensate: (output, _) async {
          compensated.add('fan:$output');
          return const Ok<void, AppFailure>(null);
        },
        compensatePending: (input, _) async {
          compensated.add('fan:pending:$input');
          return const Ok<void, AppFailure>(null);
        },
      ),
    ],
  );
}

ZfaTask<_Intent, int> _childTask({
  required String parentId,
  required String childKey,
  required bool succeed,
  bool retryable = false,
}) {
  return ZfaTask<_Intent, int>(
    name: 'Child',
    version: 1,
    input: const _Intent('c'),
    parentId: parentId,
    childKey: childKey,
    extractIdentity: (intent) => <String, Object?>{'id': intent.id},
    encodeInitialInput: (intent) => <String, Object?>{'n': 0, 'id': intent.id},
    decodeFinalOutput: (wire) => wire['n']! as int,
    // A single attempt: a retryable failure still settles the child, so the
    // parent observes the failure instead of a parked child.
    retryPolicy: ZfaTaskRetryPolicy.noRetry(),
    phases: <ZfaTaskPhase<Object?, Object?>>[
      ZfaTaskPhase<Object?, Object?>(
        name: 'work',
        decodeInput: (wire) => wire['n'],
        encodeInput: (input) => <String, Object?>{'n': input},
        decodeOutput: (wire) => wire['n'],
        encodeOutput: (output) => <String, Object?>{'n': output},
        execute: (input, runtime) async {
          if (!succeed) {
            if (retryable) {
              throw NetworkFailure.fromTrusted(
                message: 'k2 transient',
                isRetryable: true,
              );
            }
            throw StateError('k2 boom');
          }
          return const Ok<Object?, AppFailure>(1);
        },
      ),
    ],
  );
}

/// A child like [_childTask] but with a retry policy, so a retryable failure
/// parks it (waiting, scheduled) instead of settling it — a real parked child
/// the parent records via the 198-204 path.
ZfaTask<_Intent, int> _childTaskRetryableParking({
  required String parentId,
  required String childKey,
}) {
  return ZfaTask<_Intent, int>(
    name: 'Child',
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
        execute: (input, runtime) async {
          throw NetworkFailure.fromTrusted(
            message: 'k1 transient',
            isRetryable: true,
          );
        },
      ),
    ],
  );
}

Future<void> _seedParkedChild(
  ZfaTaskStorage storage,
  String parentId,
  String childKey,
  int dueMillis,
) async {
  await storage.upsertTask(
    ZfaTaskRecord(
      taskId: '$parentId/$childKey',
      taskName: 'Child',
      taskVersion: 1,
      status: ZfaTaskStatus.waiting,
      initialWireInput: const <String, Object?>{'n': 0},
      ownerId: '',
      leaseExpiresAtMillis: 0,
      nextAttemptAtMillis: dueMillis,
    ),
  );
}

/// A one-phase parent that parks a pre-seeded child `k1` and then answers a
/// FRESH retryable `child_task_waiting` failure (a new instance, not the one
/// the runtime recorded for the park).
ZfaTask<_Intent, int> _parentReturningFreshWaitingFailure() =>
    ZfaTask<_Intent, int>(
      name: 'parenting',
      version: 1,
      input: const _Intent('i'),
      extractIdentity: (intent) => <String, Object?>{'id': intent.id},
      encodeInitialInput: (intent) => <String, Object?>{
        'n': 0,
        'id': intent.id,
      },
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
            await runtime.childTask<_Intent, int>(
              childKey: 'k1',
              build: (parentId, childKey) => _childTask(
                parentId: parentId,
                childKey: childKey,
                succeed: true,
              ),
            );
            return Err<Object?, AppFailure>(
              ConflictFailure.fromTrusted(
                code: 'child_task_waiting',
                isRetryable: true,
                message: 'child parked again',
              ),
            );
          },
          compensate: (output, _) async => const Ok<void, AppFailure>(null),
          compensatePending: (input, _) async =>
              const Ok<void, AppFailure>(null),
        ),
      ],
    );

final class _ChildHarness {
  _ChildHarness() {
    storage = InMemoryTaskStorage();
    runner = ZfaTaskRunner(
      storage: storage,
      registry: ZfaTaskRegistry(),
      ownerId: _owner,
    );
    clock = ZfaVirtualClock(7);
  }

  late final InMemoryTaskStorage storage;
  late final ZfaTaskRunner runner;
  late final ZfaVirtualClock clock;
  final List<String> compensated = <String>[];

  Future<Result<int, AppFailure>> run(ZfaTask<_Intent, int> parent) =>
      runner.runOrResume(parent, ZfaContext.root(clock: clock));

  Future<ZfaTaskRecord> record(String taskId) async =>
      (await storage.loadTask(taskId))!;
}

void main() {
  group(
    'a lease_superseded phase failure is a fencing event, not a task failure',
    () {
      test('does not compensate committed work', () async {
        final storage = _DenyNextRenewalStorage(InMemoryTaskStorage());
        final compensated = <String>[];
        final clock = ZfaVirtualClock(7);
        final task = ZfaTask<_Intent, int>(
          name: 'settling',
          version: 1,
          input: const _Intent('i'),
          extractIdentity: (intent) => <String, Object?>{'id': intent.id},
          encodeInitialInput: (intent) => <String, Object?>{
            'n': 0,
            'id': intent.id,
          },
          decodeFinalOutput: (wire) => wire['n']! as int,
          phases: <ZfaTaskPhase<Object?, Object?>>[
            _phase(
              'fetch',
              <String>[],
              compensated,
              execute: (value) async => Ok<Object?, AppFailure>(value + 1),
              compensate: (value) => compensated.add('fetch:$value'),
              compensatePending: (value) =>
                  compensated.add('fetch:pending:$value'),
            ),
            ZfaTaskPhase<Object?, Object?>(
              name: 'parse',
              decodeInput: (wire) => wire['n'],
              encodeInput: (input) => <String, Object?>{'n': input},
              decodeOutput: (wire) => wire['n'],
              encodeOutput: (output) => <String, Object?>{'n': output},
              execute: (input, runtime) async {
                // Arm the refusal after the runner's pre-phase renewal, so
                // the refused renewal is the one withLeaseRenewal issues
                // while this body runs (a short cadence so it fires inside
                // the body).
                storage.denyNextRenewal = true;
                return runtime.withLeaseRenewal(() async {
                  await Future<void>.delayed(const Duration(milliseconds: 200));
                  return const Ok<Object?, AppFailure>(2);
                }, interval: const Duration(milliseconds: 10));
              },
              compensate: (output, _) async {
                compensated.add('parse:$output');
                return const Ok<void, AppFailure>(null);
              },
              compensatePending: (input, _) async {
                compensated.add('parse:pending:$input');
                return const Ok<void, AppFailure>(null);
              },
            ),
          ],
        );
        final runner = ZfaTaskRunner(
          storage: storage,
          registry: ZfaTaskRegistry(),
          ownerId: _owner,
        );

        final outcome = await runner.runOrResume(
          task,
          ZfaContext.root(clock: clock),
        );

        expect(
          outcome.errorOrNull?.code,
          'task_lease_superseded',
          reason: 'the refused renewal is reported as the lost lease',
        );
        expect(
          compensated,
          isEmpty,
          reason: 'a fenced lease must not roll back committed work',
        );
        expect(
          (await storage.loadTask(task.taskId))!.status,
          ZfaTaskStatus.running,
          reason: 'the record is left for the new owner, not failed/aborted',
        );
      });

      test(
        'control: the same phase completes when the renewal is allowed',
        () async {
          final storage = InMemoryTaskStorage();
          final compensated = <String>[];
          final clock = ZfaVirtualClock(7);
          final task = ZfaTask<_Intent, int>(
            name: 'settling',
            version: 1,
            input: const _Intent('i'),
            extractIdentity: (intent) => <String, Object?>{'id': intent.id},
            encodeInitialInput: (intent) => <String, Object?>{
              'n': 0,
              'id': intent.id,
            },
            decodeFinalOutput: (wire) => wire['n']! as int,
            phases: <ZfaTaskPhase<Object?, Object?>>[
              _phase(
                'fetch',
                <String>[],
                compensated,
                execute: (value) async => Ok<Object?, AppFailure>(value + 1),
                compensate: (value) => compensated.add('fetch:$value'),
                compensatePending: (value) =>
                    compensated.add('fetch:pending:$value'),
              ),
              ZfaTaskPhase<Object?, Object?>(
                name: 'parse',
                decodeInput: (wire) => wire['n'],
                encodeInput: (input) => <String, Object?>{'n': input},
                decodeOutput: (wire) => wire['n'],
                encodeOutput: (output) => <String, Object?>{'n': output},
                execute: (input, runtime) async =>
                    runtime.withLeaseRenewal(() async {
                      await Future<void>.delayed(
                        const Duration(milliseconds: 50),
                      );
                      return const Ok<Object?, AppFailure>(2);
                    }),
                compensate: (output, _) async {
                  compensated.add('parse:$output');
                  return const Ok<void, AppFailure>(null);
                },
                compensatePending: (input, _) async {
                  compensated.add('parse:pending:$input');
                  return const Ok<void, AppFailure>(null);
                },
              ),
            ],
          );
          final runner = ZfaTaskRunner(
            storage: storage,
            registry: ZfaTaskRegistry(),
            ownerId: _owner,
          );

          final outcome = await runner.runOrResume(
            task,
            ZfaContext.root(clock: clock),
          );

          expect(outcome.isOk, isTrue, reason: '${outcome.errorOrNull}');
          expect(compensated, isEmpty);
          expect(
            (await storage.loadTask(task.taskId))!.status,
            ZfaTaskStatus.completed,
          );
        },
      );

      test(
        'control: a genuine non-retryable phase failure still compensates',
        () async {
          final storage = InMemoryTaskStorage();
          final compensated = <String>[];
          final clock = ZfaVirtualClock(7);
          final task = ZfaTask<_Intent, int>(
            name: 'settling',
            version: 1,
            input: const _Intent('i'),
            extractIdentity: (intent) => <String, Object?>{'id': intent.id},
            encodeInitialInput: (intent) => <String, Object?>{
              'n': 0,
              'id': intent.id,
            },
            decodeFinalOutput: (wire) => wire['n']! as int,
            phases: <ZfaTaskPhase<Object?, Object?>>[
              _phase(
                'fetch',
                <String>[],
                compensated,
                execute: (value) async => Ok<Object?, AppFailure>(value + 1),
                compensate: (value) => compensated.add('fetch:$value'),
                compensatePending: (value) =>
                    compensated.add('fetch:pending:$value'),
              ),
              ZfaTaskPhase<Object?, Object?>(
                name: 'parse',
                decodeInput: (wire) => wire['n'],
                encodeInput: (input) => <String, Object?>{'n': input},
                decodeOutput: (wire) => wire['n'],
                encodeOutput: (output) => <String, Object?>{'n': output},
                execute: (input, _) async => Err<Object?, AppFailure>(
                  UnexpectedFailure.fromTrusted(
                    message: 'boom',
                    isRetryable: false,
                  ),
                ),
                compensate: (output, _) async {
                  compensated.add('parse:$output');
                  return const Ok<void, AppFailure>(null);
                },
                compensatePending: (input, _) async {
                  compensated.add('parse:pending:$input');
                  return const Ok<void, AppFailure>(null);
                },
              ),
            ],
          );
          final runner = ZfaTaskRunner(
            storage: storage,
            registry: ZfaTaskRegistry(),
            ownerId: _owner,
          );

          final outcome = await runner.runOrResume(
            task,
            ZfaContext.root(clock: clock),
          );

          expect(outcome.isErr, isTrue);
          expect(
            compensated,
            isNotEmpty,
            reason:
                'only lease_superseded is exempt; a real failure still '
                'rolls back',
          );
          expect(
            (await storage.loadTask(task.taskId))!.status,
            ZfaTaskStatus.failed,
          );
        },
      );
    },
  );

  group('a parked child does not mask an unrelated later failure', () {
    test(
      'a fatal later child failure compensates instead of parking',
      () async {
        final harness = _ChildHarness();
        final parent = _parentWithSecondChild(
          k2Failure: 'fatal',
          parentPolicy: ZfaTaskRetryPolicy.noRetry(),
          compensated: harness.compensated,
        );
        await _seedParkedChild(
          harness.storage,
          parent.taskId,
          'k1',
          harness.clock.nowMillis + 60000,
        );

        final outcome = await harness.run(parent);

        expect(outcome.isErr, isTrue);
        expect(
          harness.compensated,
          contains('fan:pending:0'),
          reason: 'the fatal k2 must compensate the parent, not park it',
        );
        final record = await harness.record(parent.taskId);
        expect(
          record.status,
          ZfaTaskStatus.failed,
          reason: 'the parent is not parked waiting for k1',
        );
        expect(
          record.nextAttemptAtMillis,
          isNot(harness.clock.nowMillis + 60000),
          reason: 'the parked due instant must not be reused',
        );
      },
    );

    test('a real parked child plus a different retryable failure evaluates the '
        'non-identical guard (180)', () async {
      final harness = _ChildHarness();
      // k1 runs for real and fails retryable with a retry policy, so it parks
      // (waiting, scheduled); handling its result records it as the parked
      // child via the 198-204 path (setting parkedChildDueMillis). k2 then
      // fails a different retryable (noRetry, so it settles rather than
      // parks); the parent's phase failure is not identical to
      // parkedChildError, so the retry gate evaluates the non-identical
      // child_task_waiting guard (zfa_task_retry_gate.dart:180).
      final parent = ZfaTask<_Intent, int>(
        name: 'parenting-park',
        version: 1,
        input: const _Intent('i'),
        extractIdentity: (i) => <String, Object?>{'id': i.id},
        encodeInitialInput: (i) => <String, Object?>{'n': 0, 'id': i.id},
        decodeFinalOutput: (w) => w['n']! as int,
        retryPolicy: ZfaTaskRetryPolicy.noRetry(),
        phases: <ZfaTaskPhase<Object?, Object?>>[
          ZfaTaskPhase<Object?, Object?>(
            name: 'fan',
            decodeInput: (w) => w['n'],
            encodeInput: (i) => <String, Object?>{'n': i},
            decodeOutput: (w) => w['n'],
            encodeOutput: (o) => <String, Object?>{'n': o},
            execute: (input, runtime) async {
              await runtime.childTask<_Intent, int>(
                childKey: 'k1',
                build: (parentId, childKey) => _childTaskRetryableParking(
                  parentId: parentId,
                  childKey: childKey,
                ),
              );
              return runtime.childTask<_Intent, int>(
                childKey: 'k2',
                build: (parentId, childKey) => _childTask(
                  parentId: parentId,
                  childKey: childKey,
                  succeed: false,
                  retryable: true,
                ),
              );
            },
            compensate: (output, _) async => const Ok<void, AppFailure>(null),
            compensatePending: (input, _) async =>
                const Ok<void, AppFailure>(null),
          ),
        ],
      );

      final outcome = await harness.run(parent);
      expect(outcome.isErr, isTrue);
    });

    test('a fresh retryable child_task_waiting failure parks at the child due '
        'instant', () async {
      final harness = _ChildHarness();
      final due = harness.clock.nowMillis + 60000;
      final parent = _parentReturningFreshWaitingFailure();
      await _seedParkedChild(harness.storage, parent.taskId, 'k1', due);

      final outcome = await harness.run(parent);

      expect(outcome.isErr, isTrue);
      expect(outcome.errorOrNull?.code, 'child_task_waiting');
      final record = await harness.record(parent.taskId);
      expect(record.status, ZfaTaskStatus.waiting);
      expect(record.nextAttemptAtMillis, due);
    });
    test('a retryable later failure retries instead of parking', () async {
      final harness = _ChildHarness();
      final parent = _parentWithSecondChild(
        k2Failure: 'retryable',
        parentPolicy: ZfaTaskRetryPolicy.linear(
          maxAttempts: 3,
          retryBackoff: Duration(seconds: 1),
        ),
        compensated: harness.compensated,
      );
      await _seedParkedChild(
        harness.storage,
        parent.taskId,
        'k1',
        harness.clock.nowMillis + 60000,
      );

      final outcome = await harness.run(parent);

      expect(outcome.isErr, isTrue);
      final record = await harness.record(parent.taskId);
      expect(
        record.nextAttemptAtMillis,
        isNot(harness.clock.nowMillis + 60000),
        reason:
            'the buggy code parks on k1 due; the fix schedules the '
            'parent retry instead',
      );
      expect(
        record.lastFailure?['message'],
        'k2 transient',
        reason: 'the parked child must not overwrite the real failure',
      );
    });
  });
}
