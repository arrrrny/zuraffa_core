import 'package:test/test.dart';

import 'package:zuraffa_core/durable.dart';
import 'package:zuraffa_core/runtime.dart';

/// The owner these fixtures lease their tasks as.
const String _owner = 'runner-owner';

/// A child task carrying its deterministic anchor: the runner derives its id as
/// `parentId/childKey`, and [executed] records what actually ran.
ZfaTask<int, int> _child({
  required int n,
  required String parentId,
  required String childKey,
  required List<String> executed,
  bool Function()? failWork,
  ZfaTaskRetryPolicy? retryPolicy,
}) => ZfaTask<int, int>(
  name: 'Child',
  version: 1,
  input: n,
  parentId: parentId,
  childKey: childKey,
  retryPolicy: retryPolicy,
  extractIdentity: (input) => <String, Object?>{'n': input},
  encodeInitialInput: (input) => <String, Object?>{'n': input},
  decodeFinalOutput: (wire) => wire['n']! as int,
  phases: <ZfaTaskPhase<Object?, Object?>>[
    ZfaTaskPhase<int, int>(
      name: 'work',
      decodeInput: (wire) => wire['n']! as int,
      encodeInput: (input) => <String, Object?>{'n': input},
      decodeOutput: (wire) => wire['n']! as int,
      encodeOutput: (output) => <String, Object?>{'n': output},
      execute: (input, runtime) async {
        executed.add(runtime.taskId);
        if (failWork != null && failWork()) {
          return Result<int, AppFailure>.err(
            NetworkFailure.fromTrusted(
              message: 'child work unavailable',
              isRetryable: true,
            ),
          );
        }
        return Result<int, AppFailure>.ok(input * 2);
      },
    ),
  ],
);

/// One parent task fanning out to a single child, with both records
/// re-hydratable through [registry] so a sweep drives them exactly as a host
/// does.
final class _ParkedChildCase {
  _ParkedChildCase({
    this.childPolicy = const ZfaTaskRetryPolicy.noRetry(),
    this.childFails = true,
    this.swallowsChildError = false,
  }) : clock = ZfaVirtualClock(1000) {
    parent = ZfaTask<int, int>(
      name: 'ParkingParent',
      version: 1,
      input: 5,
      extractIdentity: (input) => <String, Object?>{'n': input},
      encodeInitialInput: (input) => <String, Object?>{'n': input},
      decodeFinalOutput: (wire) => wire['n']! as int,
      phases: <ZfaTaskPhase<Object?, Object?>>[
        ZfaTaskPhase<int, int>(
          name: 'fanOut',
          decodeInput: (wire) => wire['n']! as int,
          encodeInput: (input) => <String, Object?>{'n': input},
          decodeOutput: (wire) => wire['n']! as int,
          encodeOutput: (output) => <String, Object?>{'n': output},
          execute: (input, runtime) async {
            parentRuns++;
            final result = await runtime.childTask<int, int>(
              childKey: 'seller-1',
              build: (parentId, childKey) => _child(
                n: input,
                parentId: parentId,
                childKey: childKey,
                executed: executed,
                failWork: () => childFails,
                retryPolicy: childPolicy,
              ),
            );
            if (swallowsChildError) {
              return Result<int, AppFailure>.ok(0);
            }
            return result.fold(
              (value) => Result<int, AppFailure>.ok(value),
              (failure) => Result<int, AppFailure>.err(failure),
            );
          },
          compensate: (output, _) async {
            compensated.add('fanOut:$output');
            return const Ok<void, AppFailure>(null);
          },
          compensatePending: (input, _) async {
            compensated.add('fanOut:pending');
            return const Ok<void, AppFailure>(null);
          },
        ),
      ],
    );
    childId = '${parent.taskId}/seller-1';
    registry
      ..register<int, int>(
        taskName: 'ParkingParent',
        decodeInitialInput: (wire) => wire['n']! as int,
        buildTask: (_) => parent,
      )
      ..register<int, int>(
        taskName: 'Child',
        decodeInitialInput: (wire) => wire['n']! as int,
        buildTask: (_) => fail('a child record must never hydrate as a root'),
        buildChildTask: (input, parentId, childKey) => _child(
          n: input,
          parentId: parentId,
          childKey: childKey,
          executed: executed,
          failWork: () => childFails,
          retryPolicy: childPolicy,
        ),
      );
    runner = ZfaTaskRunner(
      storage: storage,
      registry: registry,
      ownerId: _owner,
    );
  }

  final ZfaTaskRetryPolicy childPolicy;
  bool childFails;
  final bool swallowsChildError;
  final ZfaVirtualClock clock;
  final InMemoryTaskStorage storage = InMemoryTaskStorage();
  final ZfaTaskRegistry registry = ZfaTaskRegistry();
  final List<String> executed = <String>[];
  final List<String> compensated = <String>[];
  int parentRuns = 0;
  late final ZfaTask<int, int> parent;
  late final String childId;
  late final ZfaTaskRunner runner;

  ZfaContext get context => ZfaContext.root(clock: clock);

  Future<ZfaTaskRecord?> record(String taskId) => storage.loadTask(taskId);
}

void main() {
  group('child-task composition', () {
    test('a child task id is the deterministic parentId/childKey', () {
      final root = ZfaTask<int, int>(
        name: 'Root',
        version: 1,
        input: 1,
        extractIdentity: (input) => <String, Object?>{'n': input},
        encodeInitialInput: (input) => <String, Object?>{'n': input},
        decodeFinalOutput: (wire) => wire['n']! as int,
        phases: const <ZfaTaskPhase<Object?, Object?>>[],
      );
      final child = _child(
        n: 1,
        parentId: root.taskId,
        childKey: 'seller-1',
        executed: <String>[],
      );
      expect(child.taskId, '${root.taskId}/seller-1');
      // The root id keeps its name@version#identity shape.
      expect(root.taskId, startsWith('Root@v1#'));
    });

    test('a task declares parentId and childKey together', () {
      ZfaTask<int, int> half({String? parentId, String? childKey}) =>
          ZfaTask<int, int>(
            name: 'Half',
            version: 1,
            input: 1,
            extractIdentity: (input) => <String, Object?>{'n': input},
            encodeInitialInput: (input) => <String, Object?>{'n': input},
            decodeFinalOutput: (wire) => wire['n']! as int,
            phases: const <ZfaTaskPhase<Object?, Object?>>[],
            parentId: parentId,
            childKey: childKey,
          );

      // Runtime validation, not an assert: a release build must refuse a half
      // lineage too, because it would persist under a non-deterministic id.
      expect(
        () => half(parentId: 'parent'),
        throwsA(isA<ArgumentError>()),
        reason: 'a parent without a child key has no deterministic id',
      );
      expect(
        () => half(childKey: 'seller-1'),
        throwsA(isA<ArgumentError>()),
        reason: 'a child key without a parent names nothing',
      );
      expect(
        () => half(parentId: 'parent', childKey: ''),
        throwsA(isA<ArgumentError>()),
        reason: 'an empty child key is not a stable id segment',
      );
      expect(
        () => half(parentId: 'parent', childKey: 'a/b'),
        throwsA(isA<ArgumentError>()),
        reason: '"/" would make the id ambiguous with a nested child',
      );
    });

    test('a refused child key names the exact rule it breaks', () {
      // The message is the whole diagnostic: a bare ArgumentError tells the
      // caller nothing about which key shape is refused or why the id would be
      // ambiguous, so the sentence itself is pinned rather than its type.
      ZfaTask<int, int> half(String childKey) => ZfaTask<int, int>(
        name: 'Half',
        version: 1,
        input: 1,
        extractIdentity: (input) => <String, Object?>{'n': input},
        encodeInitialInput: (input) => <String, Object?>{'n': input},
        decodeFinalOutput: (wire) => wire['n']! as int,
        phases: const <ZfaTaskPhase<Object?, Object?>>[],
        parentId: 'parent',
        childKey: childKey,
      );
      Object? refusal(String childKey) {
        try {
          half(childKey);
        } on ArgumentError catch (error) {
          return error;
        }
        return fail('the constructor must refuse childKey "$childKey"');
      }

      expect(
        (refusal('')! as ArgumentError).message,
        'a child task needs a non-empty childKey',
      );
      expect(
        (refusal('a/b')! as ArgumentError).message,
        'must not contain "/": the child id is "<parentId>/<childKey>" and '
        'a slash makes it ambiguous with a nested child',
      );
    });

    test(
      'a child key containing "/" is refused, not silently ambiguous',
      () async {
        // 'P/a' + '/b' and 'P' + '/a/b' would both address 'P/a/b': one durable
        // record shared by two different tasks, and a resume that replays the
        // wrong committed checkpoint. The constructor refuses the key, and a
        // persisted record carrying one fails typed instead of hydrating.
        final storage = InMemoryTaskStorage();
        await storage.upsertTask(
          ZfaTaskRecord.fromTrusted(
            attemptCount: 0,
            createdAtMillis: 0,
            updatedAtMillis: 0,
            taskId: 'Parent@v1#{}/a/b',
            taskName: 'Child',
            taskVersion: 1,
            status: ZfaTaskStatus.running,
            initialWireInput: const <String, Object?>{'n': 1},
            ownerId: _owner,
            leaseExpiresAtMillis: 0,
            parentId: 'Parent@v1#{}',
            childKey: 'a/b',
          ),
        );
        final registry = ZfaTaskRegistry()
          ..register<int, int>(
            taskName: 'Child',
            decodeInitialInput: (wire) => wire['n']! as int,
            buildTask: (input) =>
                fail('a child record must never hydrate as a root task'),
            buildChildTask: (input, parentId, childKey) => _child(
              n: input,
              parentId: parentId,
              childKey: childKey,
              executed: <String>[],
            ),
          );
        final outcomes = await ZfaTaskRunner(
          storage: storage,
          registry: registry,
          ownerId: _owner,
        ).resumeAll(ZfaContext.root());

        expect(outcomes.single.result.isErr, isTrue);
        expect(outcomes.single.result.errorOrNull!.code, 'child_key_invalid');
        expect(
          outcomes.single.result.errorOrNull!.message,
          'Child record "Parent@v1#{}/a/b" carries childKey "a/b", which is '
          'not one id segment '
          '--> fix: use a childKey without "/" so a nested child cannot '
          'share the record.',
        );
      },
    );

    test(
      'a fan-out phase spawns children that replay instead of re-running',
      () async {
        final storage = InMemoryTaskStorage();
        final runner = ZfaTaskRunner(storage: storage, ownerId: _owner);
        final executed = <String>[];
        var failThirdChild = true;

        final parent = ZfaTask<int, int>(
          name: 'Parent',
          version: 1,
          input: 5,
          extractIdentity: (input) => <String, Object?>{'n': input},
          encodeInitialInput: (input) => <String, Object?>{'n': input},
          decodeFinalOutput: (wire) => wire['n']! as int,
          phases: <ZfaTaskPhase<Object?, Object?>>[
            ZfaTaskPhase<int, int>(
              name: 'fanOut',
              decodeInput: (wire) => wire['n']! as int,
              encodeInput: (input) => <String, Object?>{'n': input},
              decodeOutput: (wire) => wire['n']! as int,
              encodeOutput: (output) => <String, Object?>{'n': output},
              execute: (input, runtime) async {
                var total = 0;
                for (final key in <String>[
                  'seller-1',
                  'seller-2',
                  'seller-3',
                ]) {
                  final result = await runtime.childTask<int, int>(
                    childKey: key,
                    build: (parentId, childKey) => _child(
                      n: input,
                      parentId: parentId,
                      childKey: childKey,
                      executed: executed,
                      failWork: () => key == 'seller-3' && failThirdChild,
                    ),
                  );
                  if (result.isErr) {
                    return Result<int, AppFailure>.err(result.errorOrNull!);
                  }
                  total += result.valueOrNull!;
                }
                return Result<int, AppFailure>.ok(total);
              },
            ),
          ],
        );
        final parentId = parent.taskId;

        final first = await runner.runOrResume(parent, ZfaContext.root());
        expect(first.isErr, isTrue);
        expect(first.errorOrNull, isA<NetworkFailure>());
        expect(executed, <String>[
          '$parentId/seller-1',
          '$parentId/seller-2',
          '$parentId/seller-3',
        ]);

        // The two completed children persisted under their deterministic ids,
        // with their lineage recorded for recovery.
        for (final key in <String>['seller-1', 'seller-2']) {
          final record = await storage.loadTask('$parentId/$key');
          expect(record, isNotNull);
          expect(record!.parentId, parentId);
          expect(record.childKey, key);
          expect(record.status, ZfaTaskStatus.completed);
        }

        // Resume: the fan-out phase re-runs, but a completed child replays its
        // answer from its committed checkpoint instead of executing twice.
        failThirdChild = false;
        final second = await ZfaTaskRunner(
          storage: storage,
          ownerId: _owner,
        ).runOrResume(parent, ZfaContext.root());
        expect(second.valueOrNull, 30);
        expect(executed, <String>[
          '$parentId/seller-1',
          '$parentId/seller-2',
          '$parentId/seller-3',
          '$parentId/seller-3',
        ]);
      },
    );

    test('a child built at a non-deterministic id is refused', () async {
      final storage = InMemoryTaskStorage();
      final runner = ZfaTaskRunner(storage: storage, ownerId: _owner);
      Result<int, AppFailure>? wrongId;

      final parent = ZfaTask<int, int>(
        name: 'ParentBadChild',
        version: 1,
        input: 1,
        extractIdentity: (input) => <String, Object?>{'n': input},
        encodeInitialInput: (input) => <String, Object?>{'n': input},
        decodeFinalOutput: (wire) => wire['n']! as int,
        phases: <ZfaTaskPhase<Object?, Object?>>[
          ZfaTaskPhase<int, int>(
            name: 'fanOut',
            decodeInput: (wire) => wire['n']! as int,
            encodeInput: (input) => <String, Object?>{'n': input},
            decodeOutput: (wire) => wire['n']! as int,
            encodeOutput: (output) => <String, Object?>{'n': output},
            execute: (input, runtime) async {
              wrongId = await runtime.childTask<int, int>(
                childKey: 'seller-1',
                build: (parentId, childKey) => _child(
                  n: input,
                  parentId: 'somewhere-else',
                  childKey: childKey,
                  executed: <String>[],
                ),
              );
              return Result<int, AppFailure>.ok(0);
            },
          ),
        ],
      );

      await runner.runOrResume(parent, ZfaContext.root());
      expect(wrongId!.isErr, isTrue);
      expect(wrongId!.errorOrNull!.code, 'child_task_id_mismatch');
    });

    test(
      'a child is refused when the parent lease can no longer be renewed',
      () async {
        final storage = InMemoryTaskStorage();
        final runner = ZfaTaskRunner(storage: storage, ownerId: _owner);
        Result<int, AppFailure>? observed;

        final parent = ZfaTask<int, int>(
          name: 'ParentLostLease',
          version: 1,
          input: 1,
          extractIdentity: (input) => <String, Object?>{'n': input},
          encodeInitialInput: (input) => <String, Object?>{'n': input},
          decodeFinalOutput: (wire) => wire['n']! as int,
          phases: <ZfaTaskPhase<Object?, Object?>>[
            ZfaTaskPhase<int, int>(
              name: 'fanOut',
              decodeInput: (wire) => wire['n']! as int,
              encodeInput: (input) => <String, Object?>{'n': input},
              decodeOutput: (wire) => wire['n']! as int,
              encodeOutput: (output) => <String, Object?>{'n': output},
              execute: (input, runtime) async {
                // Settle the task out from under the runtime: a terminal record
                // has no renew-able lease, so the fan-out must report the lost
                // lease instead of spawning work it can no longer checkpoint.
                await storage.updateTaskStatus(
                  runtime.taskId,
                  ZfaTaskStatus.failed,
                  ownerId: _owner,
                );
                observed = await runtime.childTask<int, int>(
                  childKey: 'seller-1',
                  build: (parentId, childKey) => _child(
                    n: input,
                    parentId: parentId,
                    childKey: childKey,
                    executed: <String>[],
                  ),
                );
                return Result<int, AppFailure>.ok(0);
              },
            ),
          ],
        );

        await runner.runOrResume(parent, ZfaContext.root());
        expect(observed!.isErr, isTrue);
        expect(observed!.errorOrNull!.code, 'task_lease_superseded');
      },
    );

    test('a record carrying half a lineage fails typed', () async {
      final halves = <({String? parentId, String? childKey})>[
        (parentId: 'Parent@v1#{}', childKey: null),
        (parentId: null, childKey: 'seller-1'),
      ];
      for (final half in halves) {
        final storage = InMemoryTaskStorage();
        await storage.upsertTask(
          ZfaTaskRecord.fromTrusted(
            attemptCount: 0,
            createdAtMillis: 0,
            updatedAtMillis: 0,
            taskId: 'half-${half.parentId}-${half.childKey}',
            taskName: 'Child',
            taskVersion: 1,
            status: ZfaTaskStatus.running,
            initialWireInput: const <String, Object?>{'n': 1},
            ownerId: _owner,
            leaseExpiresAtMillis: 0,
            parentId: half.parentId,
            childKey: half.childKey,
          ),
        );
        final registry = ZfaTaskRegistry()
          ..register<int, int>(
            taskName: 'Child',
            decodeInitialInput: (wire) => wire['n']! as int,
            buildTask: (input) =>
                fail('half a lineage must never hydrate as a root task'),
            buildChildTask: (input, parentId, childKey) =>
                fail('half a lineage must never build a child'),
          );
        final outcomes = await ZfaTaskRunner(
          storage: storage,
          registry: registry,
          ownerId: _owner,
        ).resumeAll(ZfaContext.root());
        expect(
          outcomes.single.result.errorOrNull!.code,
          'unregistered_durable_child_task',
          reason: 'lineage $half is not a complete child anchor',
        );
      }
    });

    test(
      'the registry resumes a child record through its child builder',
      () async {
        final storage = InMemoryTaskStorage();
        final parentId = 'Parent@v1#{"n":1}';
        await storage.upsertTask(
          ZfaTaskRecord.fromTrusted(
            attemptCount: 0,
            createdAtMillis: 0,
            updatedAtMillis: 0,
            taskId: '$parentId/seller-9',
            taskName: 'Child',
            taskVersion: 1,
            status: ZfaTaskStatus.running,
            initialWireInput: const <String, Object?>{'n': 4},
            ownerId: _owner,
            leaseExpiresAtMillis: 0,
            parentId: parentId,
            childKey: 'seller-9',
          ),
        );
        final executed = <String>[];
        final registry = ZfaTaskRegistry()
          ..register<int, int>(
            taskName: 'Child',
            decodeInitialInput: (wire) => wire['n']! as int,
            buildTask: (input) =>
                fail('a child record must never hydrate as a root task'),
            buildChildTask: (input, parentId, childKey) => _child(
              n: input,
              parentId: parentId,
              childKey: childKey,
              executed: executed,
            ),
          );
        final runner = ZfaTaskRunner(
          storage: storage,
          registry: registry,
          ownerId: _owner,
        );

        final outcomes = await runner.resumeAll(ZfaContext.root());

        expect(outcomes.single.taskId, '$parentId/seller-9');
        expect(outcomes.single.status, ZfaTaskStatus.completed);
        expect(executed, <String>['$parentId/seller-9']);
      },
    );

    test(
      'a registry child built at a different id is refused, record unsettled',
      () async {
        final storage = InMemoryTaskStorage();
        final parentId = 'Parent@v1#{"n":1}';
        final record = ZfaTaskRecord.fromTrusted(
          attemptCount: 0,
          createdAtMillis: 0,
          updatedAtMillis: 0,
          taskId: '$parentId/seller-9',
          taskName: 'Child',
          taskVersion: 1,
          status: ZfaTaskStatus.running,
          initialWireInput: const <String, Object?>{'n': 4},
          ownerId: _owner,
          leaseExpiresAtMillis: 0,
          parentId: parentId,
          childKey: 'seller-9',
        );
        await storage.upsertTask(record);
        final registry = ZfaTaskRegistry()
          ..register<int, int>(
            taskName: 'Child',
            decodeInitialInput: (wire) => wire['n']! as int,
            buildTask: (input) =>
                fail('a child record must never hydrate as a root task'),
            // Ignores its lineage arguments and builds a root-shaped task: the
            // run would execute under another id and never settle the loaded
            // record, so every sweep would repeat it while reporting Ok.
            buildChildTask: (input, parentId, childKey) => ZfaTask<int, int>(
              name: 'Child',
              version: 1,
              input: input,
              extractIdentity: (input) => <String, Object?>{'n': input},
              encodeInitialInput: (input) => <String, Object?>{'n': input},
              decodeFinalOutput: (wire) => wire['n']! as int,
              phases: const <ZfaTaskPhase<Object?, Object?>>[],
            ),
          );
        final runner = ZfaTaskRunner(
          storage: storage,
          registry: registry,
          ownerId: _owner,
        );

        final first = await runner.resumeAll(ZfaContext.root());
        final second = await runner.resumeAll(ZfaContext.root());

        for (final outcome in <ZfaTaskResumeOutcome>[
          first.single,
          second.single,
        ]) {
          expect(outcome.result.isErr, isTrue);
          expect(outcome.result.errorOrNull!.code, 'child_task_id_mismatch');
        }
        expect(
          (await storage.loadTask(record.taskId))!.status,
          ZfaTaskStatus.running,
          reason: 'the persisted record was never settled by the stray run',
        );
      },
    );

    test('the parent lease is renewed while a long child runs', () async {
      final storage = InMemoryTaskStorage();
      final runner = ZfaTaskRunner(
        storage: storage,
        ownerId: _owner,
        leaseDuration: const Duration(milliseconds: 120),
      );
      int? leaseAtChildStart;
      int? leaseAtChildEnd;
      late String parentTaskId;

      final parent = ZfaTask<int, int>(
        name: 'ParentLongChild',
        version: 1,
        input: 1,
        extractIdentity: (input) => <String, Object?>{'n': input},
        encodeInitialInput: (input) => <String, Object?>{'n': input},
        decodeFinalOutput: (wire) => wire['n']! as int,
        phases: <ZfaTaskPhase<Object?, Object?>>[
          ZfaTaskPhase<int, int>(
            name: 'fanOut',
            decodeInput: (wire) => wire['n']! as int,
            encodeInput: (input) => <String, Object?>{'n': input},
            decodeOutput: (wire) => wire['n']! as int,
            encodeOutput: (output) => <String, Object?>{'n': output},
            execute: (input, runtime) async {
              parentTaskId = runtime.taskId;
              return runtime.childTask<int, int>(
                childKey: 'slow',
                build: (parentId, childKey) => ZfaTask<int, int>(
                  name: 'SlowChild',
                  version: 1,
                  input: input,
                  parentId: parentId,
                  childKey: childKey,
                  extractIdentity: (input) => <String, Object?>{'n': input},
                  encodeInitialInput: (input) => <String, Object?>{'n': input},
                  decodeFinalOutput: (wire) => wire['n']! as int,
                  phases: <ZfaTaskPhase<Object?, Object?>>[
                    ZfaTaskPhase<int, int>(
                      name: 'slowWork',
                      decodeInput: (wire) => wire['n']! as int,
                      encodeInput: (input) => <String, Object?>{'n': input},
                      decodeOutput: (wire) => wire['n']! as int,
                      encodeOutput: (output) => <String, Object?>{'n': output},
                      execute: (input, runtime) async {
                        leaseAtChildStart = (await storage.loadTask(
                          parentTaskId,
                        ))!.leaseExpiresAtMillis;
                        // Well past two parent leases: a parent renewed only
                        // before the child would lapse here.
                        await Future<void>.delayed(
                          const Duration(milliseconds: 500),
                        );
                        leaseAtChildEnd = (await storage.loadTask(
                          parentTaskId,
                        ))!.leaseExpiresAtMillis;
                        return Result<int, AppFailure>.ok(input);
                      },
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      );

      final run = await runner.runOrResume(parent, ZfaContext.root());

      expect(run.isOk, isTrue);
      expect(leaseAtChildStart, isNotNull);
      expect(leaseAtChildEnd, isNotNull);
      expect(
        leaseAtChildEnd!,
        greaterThan(leaseAtChildStart!),
        reason: 'the parent lease must keep being renewed while the child runs',
      );
    });

    test('the parent-lease renewal cadence is a third of the lease', () {
      expect(
        ZfaTaskRunner.childLeaseRenewalInterval(
          const Duration(milliseconds: 120),
        ),
        const Duration(milliseconds: 40),
      );
    });

    test('a child that outlives the parent lease reports the lost lease', () async {
      final storage = InMemoryTaskStorage();
      final runner = ZfaTaskRunner(
        storage: storage,
        ownerId: _owner,
        leaseDuration: const Duration(milliseconds: 120),
      );
      Result<int, AppFailure>? observed;
      late String parentTaskId;

      final parent = ZfaTask<int, int>(
        name: 'ParentLeaseLostDuringChild',
        version: 1,
        input: 1,
        extractIdentity: (input) => <String, Object?>{'n': input},
        encodeInitialInput: (input) => <String, Object?>{'n': input},
        decodeFinalOutput: (wire) => wire['n']! as int,
        phases: <ZfaTaskPhase<Object?, Object?>>[
          ZfaTaskPhase<int, int>(
            name: 'fanOut',
            decodeInput: (wire) => wire['n']! as int,
            encodeInput: (input) => <String, Object?>{'n': input},
            decodeOutput: (wire) => wire['n']! as int,
            encodeOutput: (output) => <String, Object?>{'n': output},
            execute: (input, runtime) async {
              parentTaskId = runtime.taskId;
              observed = await runtime.childTask<int, int>(
                childKey: 'slow',
                build: (parentId, childKey) => ZfaTask<int, int>(
                  name: 'SlowChild',
                  version: 1,
                  input: input,
                  parentId: parentId,
                  childKey: childKey,
                  extractIdentity: (input) => <String, Object?>{'n': input},
                  encodeInitialInput: (input) => <String, Object?>{'n': input},
                  decodeFinalOutput: (wire) => wire['n']! as int,
                  phases: <ZfaTaskPhase<Object?, Object?>>[
                    ZfaTaskPhase<int, int>(
                      name: 'slowWork',
                      decodeInput: (wire) => wire['n']! as int,
                      encodeInput: (input) => <String, Object?>{'n': input},
                      decodeOutput: (wire) => wire['n']! as int,
                      encodeOutput: (output) => <String, Object?>{'n': output},
                      execute: (input, runtime) async {
                        // The parent is settled out from under the run: its
                        // next lease renewal is refused, so the child's answer
                        // must be reported as unrecordable, not returned Ok.
                        await storage.updateTaskStatus(
                          parentTaskId,
                          ZfaTaskStatus.failed,
                          ownerId: _owner,
                        );
                        await Future<void>.delayed(
                          const Duration(milliseconds: 300),
                        );
                        return Result<int, AppFailure>.ok(input);
                      },
                    ),
                  ],
                ),
              );
              return Result<int, AppFailure>.ok(0);
            },
          ),
        ],
      );

      await runner.runOrResume(parent, ZfaContext.root());

      expect(observed!.isErr, isTrue);
      expect(observed!.errorOrNull!.code, 'task_lease_superseded');
    });

    test(
      'a child record without a child builder fails typed, not as a root',
      () async {
        final storage = InMemoryTaskStorage();
        await storage.upsertTask(
          ZfaTaskRecord.fromTrusted(
            attemptCount: 0,
            createdAtMillis: 0,
            updatedAtMillis: 0,
            taskId: 'Parent@v1#{}/seller-1',
            taskName: 'Child',
            taskVersion: 1,
            status: ZfaTaskStatus.running,
            initialWireInput: const <String, Object?>{'n': 1},
            ownerId: _owner,
            leaseExpiresAtMillis: 0,
            parentId: 'Parent@v1#{}',
            childKey: 'seller-1',
          ),
        );
        final registry = ZfaTaskRegistry()
          ..register<int, int>(
            taskName: 'Child',
            decodeInitialInput: (wire) => wire['n']! as int,
            buildTask: (input) =>
                fail('a child record must never hydrate as a root task'),
          );
        final runner = ZfaTaskRunner(
          storage: storage,
          registry: registry,
          ownerId: _owner,
        );

        final outcomes = await runner.resumeAll(ZfaContext.root());

        expect(outcomes.single.result.isErr, isTrue);
        expect(
          outcomes.single.result.errorOrNull!.code,
          'unregistered_durable_child_task',
        );
      },
    );
  });

  group('a parked child', () {
    test(
      'a parent parks with its retrying child instead of compensating',
      () async {
        final parked = _ParkedChildCase(
          childPolicy: ZfaTaskRetryPolicy.linear(
            maxAttempts: 3,
            retryBackoff: const Duration(seconds: 1),
          ),
        );
        final startedAt = parked.clock.nowMillis;

        final first = await parked.runner.runOrResume(
          parked.parent,
          parked.context,
        );

        expect(first.isErr, isTrue);
        expect(first.errorOrNull, isA<NetworkFailure>());
        expect(
          parked.compensated,
          isEmpty,
          reason:
              'the child is still scheduled, so the parent must not roll '
              'back while it can still complete',
        );
        final parentRecord = await parked.record(parked.parent.taskId);
        expect(parentRecord!.status, ZfaTaskStatus.waiting);
        expect(
          parentRecord.attemptCount,
          0,
          reason: 'waiting on a child is a dependency, not an attempt',
        );
        expect(
          parentRecord.nextAttemptAtMillis,
          startedAt + const Duration(seconds: 1).inMilliseconds,
          reason: 'the parent wakes exactly when its child is due',
        );
        final childRecord = await parked.record(parked.childId);
        expect(childRecord!.status, ZfaTaskStatus.waiting);
        expect(childRecord.attemptCount, 1);
        expect(
          childRecord.nextAttemptAtMillis,
          parentRecord.nextAttemptAtMillis,
        );

        // The due sweep resumes both: the child retries and the parent finishes
        // on the child's answer.
        parked.childFails = false;
        parked.clock.advance(const Duration(seconds: 1));
        await parked.runner.resumeDue(parked.context);

        expect(
          (await parked.record(parked.parent.taskId))!.status,
          ZfaTaskStatus.completed,
        );
        expect(
          (await parked.record(parked.childId))!.status,
          ZfaTaskStatus.completed,
        );
        expect(
          parked.executed,
          hasLength(2),
          reason: 'the child ran its failed attempt and its resumed one',
        );
        expect(parked.parentRuns, 2);
      },
    );

    test(
      'a stale due entry does not run a child before its new due instant',
      () async {
        final parked = _ParkedChildCase(
          childPolicy: ZfaTaskRetryPolicy.linear(
            maxAttempts: 3,
            retryBackoff: const Duration(seconds: 1),
          ),
        );
        await parked.runner.runOrResume(parked.parent, parked.context);
        parked.clock.advance(const Duration(seconds: 1));

        // The sweep reads the due list once: the parent and the child are both
        // due at 2000, the parent resumes first and the child's second attempt
        // fails, parking it at 3000. The sweep's own child entry is then stale.
        await parked.runner.resumeDue(parked.context);

        final childRecord = await parked.record(parked.childId);
        expect(childRecord!.attemptCount, 2);
        expect(
          childRecord.nextAttemptAtMillis,
          parked.clock.nowMillis + const Duration(seconds: 2).inMilliseconds,
          reason: 'linear backoff: the second attempt waits two seconds',
        );
        expect(
          parked.executed,
          hasLength(2),
          reason: 'the stale entry must not run the third attempt early',
        );
        final parentRecord = await parked.record(parked.parent.taskId);
        expect(parentRecord!.status, ZfaTaskStatus.waiting);
        expect(
          parentRecord.nextAttemptAtMillis,
          childRecord.nextAttemptAtMillis,
        );

        parked.childFails = false;
        parked.clock.advance(const Duration(seconds: 2));
        await parked.runner.resumeDue(parked.context);
        expect(
          (await parked.record(parked.parent.taskId))!.status,
          ZfaTaskStatus.completed,
        );
      },
    );

    test(
      'a child that exhausts its retries still compensates the parent',
      () async {
        final parked = _ParkedChildCase();

        final outcome = await parked.runner.runOrResume(
          parked.parent,
          parked.context,
        );

        expect(outcome.isErr, isTrue);
        expect(
          (await parked.record(parked.parent.taskId))!.status,
          ZfaTaskStatus.failed,
        );
        expect(
          parked.compensated,
          contains('fanOut:pending'),
          reason: 'a child with no retry left is an ordinary phase failure',
        );
        expect(
          (await parked.record(parked.childId))!.status,
          ZfaTaskStatus.failed,
        );
      },
    );

    test(
      'a waiting child with no due instant parks the parent at now',
      () async {
        final parked = _ParkedChildCase(childFails: false);
        // An unschedulable waiting record (no due instant) held by another
        // owner: this run's child attempt contends, so the parent must park
        // rather than settle while the sweep could still resume the child.
        await parked.storage.upsertTask(
          ZfaTaskRecord.fromTrusted(
            taskId: parked.childId,
            taskName: 'Child',
            taskVersion: 1,
            status: ZfaTaskStatus.waiting,
            initialWireInput: const <String, Object?>{'n': 5},
            ownerId: 'other-owner',
            leaseExpiresAtMillis: parked.clock.nowMillis + 1000,
            attemptCount: 1,
            createdAtMillis: 0,
            updatedAtMillis: 0,
          ),
        );

        final first = await parked.runner.runOrResume(
          parked.parent,
          parked.context,
        );

        expect(first.isErr, isTrue);
        final parentRecord = await parked.record(parked.parent.taskId);
        expect(parentRecord!.status, ZfaTaskStatus.waiting);
        expect(
          parentRecord.nextAttemptAtMillis,
          parked.clock.nowMillis,
          reason: 'an unschedulable child is retried at the next sweep',
        );
        expect(parked.executed, isEmpty);

        parked.clock.advance(const Duration(seconds: 1));
        await parked.runner.resumeDue(parked.context);
        expect(
          (await parked.record(parked.parent.taskId))!.status,
          ZfaTaskStatus.completed,
        );
        expect(
          (await parked.record(parked.childId))!.status,
          ZfaTaskStatus.completed,
        );
        expect(parked.executed, hasLength(1));
      },
    );

    test(
      'a phase that swallows the child error still parks the parent',
      () async {
        final parked = _ParkedChildCase(
          childPolicy: ZfaTaskRetryPolicy.linear(
            maxAttempts: 3,
            retryBackoff: const Duration(seconds: 1),
          ),
          swallowsChildError: true,
        );

        final outcome = await parked.runner.runOrResume(
          parked.parent,
          parked.context,
        );

        expect(
          outcome.isErr,
          isTrue,
          reason: 'a parked child is not a success, whatever the phase returns',
        );
        final parentRecord = await parked.record(parked.parent.taskId);
        expect(parentRecord!.status, ZfaTaskStatus.waiting);
        expect(parentRecord.attemptCount, 0);
      },
    );

    test('runOrResume refuses a waiting task before its due instant', () async {
      final executed = <String>[];
      final child = _child(
        n: 5,
        parentId: 'Parent',
        childKey: 'k',
        executed: executed,
      );
      final storage = InMemoryTaskStorage();
      final clock = ZfaVirtualClock(1000);
      await storage.upsertTask(
        ZfaTaskRecord.fromTrusted(
          taskId: child.taskId,
          taskName: 'Child',
          taskVersion: 1,
          status: ZfaTaskStatus.waiting,
          initialWireInput: const <String, Object?>{'n': 5},
          ownerId: _owner,
          leaseExpiresAtMillis: 0,
          attemptCount: 1,
          nextAttemptAtMillis: clock.nowMillis + 1000,
          createdAtMillis: 0,
          updatedAtMillis: 0,
        ),
      );
      final runner = ZfaTaskRunner(storage: storage, ownerId: _owner);

      final early = await runner.runOrResume(
        child,
        ZfaContext.root(clock: clock),
      );

      expect(early.isErr, isTrue);
      expect(early.errorOrNull!.code, 'task_waiting_not_due');
      expect(
        executed,
        isEmpty,
        reason: 'the backoff is not a deadline to beat',
      );
      expect(
        (await storage.loadTask(child.taskId))!.status,
        ZfaTaskStatus.waiting,
      );

      clock.advance(const Duration(seconds: 1));
      final due = await runner.runOrResume(
        child,
        ZfaContext.root(clock: clock),
      );
      expect(due.valueOrNull, 10);
      expect(executed, hasLength(1));
    });
  });
}
