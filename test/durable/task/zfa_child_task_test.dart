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
  extractIdentity: (input) => <String, Object?>{'n': input},
  encodeInitialInput: (input) => <String, Object?>{'n': input},
  decodeFinalOutput: (wire) => wire['n']! as int,
  retryPolicy: retryPolicy,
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
      expect(
        ZfaTaskRunner.childLeaseRenewalInterval(
          const Duration(milliseconds: 6),
        ),
        ZfaTaskRunner.minLeaseRenewalInterval,
        reason: 'a degenerate lease must not become a busy timer',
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

  group('a child parked by its own retry', () {
    /// A no-retry parent with one fan-out phase over one retrying child: the
    /// child fails its first attempt retryably, so it parks.
    ({
      ZfaTaskRunner runner,
      ZfaTask<int, int> parent,
      ZfaVirtualClock clock,
      InMemoryTaskStorage storage,
      List<String> executed,
      List<String> compensated,
      String Function() childId,
    })
    harness({bool fenceParentOnPark = false}) {
      final storage = InMemoryTaskStorage();
      final clock = ZfaVirtualClock(1000);
      final runner = ZfaTaskRunner(storage: storage, ownerId: _owner);
      final executed = <String>[];
      final compensated = <String>[];
      var childCalls = 0;
      var childId = '';

      final parent = ZfaTask<int, int>(
        name: 'ParentWaitsForChild',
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
              childId = '${runtime.taskId}/seller-1';
              final result = await runtime.childTask<int, int>(
                childKey: 'seller-1',
                build: (parentId, childKey) => _child(
                  n: input,
                  parentId: parentId,
                  childKey: childKey,
                  executed: executed,
                  retryPolicy: ZfaTaskRetryPolicy.linear(
                    maxAttempts: 3,
                    retryBackoff: const Duration(seconds: 1),
                  ),
                  failWork: () => ++childCalls == 1,
                ),
              );
              // Settle the parent out from under the run: its parked-child
              // write is then fenced off and must be reported, not swallowed.
              if (fenceParentOnPark) {
                final parent = await storage.loadTask(runtime.taskId);
                await storage.upsertTask(
                  parent!.copyWith(ownerId: 'another-owner'),
                );
              }
              return result;
            },
            compensate: (output, runtime) async {
              compensated.add('fanOut:$output');
              return const Ok<void, AppFailure>(null);
            },
          ),
        ],
      );

      return (
        runner: runner,
        parent: parent,
        clock: clock,
        storage: storage,
        executed: executed,
        compensated: compensated,
        childId: () => childId,
      );
    }

    test('suspends the parent instead of failing it', () async {
      final fixture = harness();
      final context = ZfaContext.root(clock: fixture.clock);

      final first = await fixture.runner.runOrResume(fixture.parent, context);
      expect(first.isErr, isTrue);

      final childId = fixture.childId();
      final parkedChild = (await fixture.storage.loadTask(childId))!;
      final parkedParent = (await fixture.storage.loadTask(
        fixture.parent.taskId,
      ))!;
      expect(parkedChild.status, ZfaTaskStatus.waiting);
      expect(parkedChild.attemptCount, 1);
      expect(parkedParent.status, ZfaTaskStatus.waiting);
      expect(
        parkedParent.attemptCount,
        0,
        reason: 'the child owns its retry budget, so the parent spends none',
      );
      expect(
        parkedParent.nextAttemptAtMillis,
        parkedChild.nextAttemptAtMillis,
        reason: 'the parent wakes exactly when the child is due',
      );
      expect(
        parkedParent.updatedAtMillis,
        fixture.clock.nowMillis,
        reason: 'the park is stamped with the clock the wait was decided at',
      );
      expect(
        fixture.compensated,
        isEmpty,
        reason: 'a parent is not rolled back while its child is scheduled',
      );

      // The child's own retry now runs and succeeds; the parent resumes with it.
      fixture.clock.advance(const Duration(seconds: 1));
      final second = await fixture.runner.runOrResume(fixture.parent, context);
      expect(second.valueOrNull, 10);
      expect(
        (await fixture.storage.loadTask(fixture.parent.taskId))!.status,
        ZfaTaskStatus.completed,
      );
      expect(fixture.executed, <String>[childId, childId]);
      expect(fixture.compensated, isEmpty);
    });

    test('a parked-child write fenced out reports the lost lease', () async {
      final fixture = harness(fenceParentOnPark: true);
      final context = ZfaContext.root(clock: fixture.clock);

      final outcome = await fixture.runner.runOrResume(fixture.parent, context);

      expect(outcome.errorOrNull?.code, 'task_lease_superseded');
      expect(fixture.compensated, isEmpty);
    });

    test(
      'a waiting child with no due instant wakes the parent at once',
      () async {
        final fixture = harness();
        final context = ZfaContext.root(clock: fixture.clock);
        final childId = '${fixture.parent.taskId}/seller-1';
        // A seeded or migrated waiting record can carry no due instant while a
        // live lease still holds it: the sweep resumes it, so the parent must
        // wake immediately rather than park forever.
        await fixture.storage.upsertTask(
          ZfaTaskRecord.fromTrusted(
            attemptCount: 1,
            createdAtMillis: 0,
            updatedAtMillis: 0,
            taskId: childId,
            taskName: 'Child',
            taskVersion: 1,
            status: ZfaTaskStatus.waiting,
            initialWireInput: const <String, Object?>{'n': 5},
            ownerId: 'other-owner',
            leaseExpiresAtMillis: fixture.clock.nowMillis + 1000000,
            parentId: fixture.parent.taskId,
            childKey: 'seller-1',
          ),
        );

        final outcome = await fixture.runner.runOrResume(
          fixture.parent,
          context,
        );

        expect(outcome.isErr, isTrue);
        expect(fixture.executed, isEmpty);
        final parent = (await fixture.storage.loadTask(fixture.parent.taskId))!;
        expect(parent.status, ZfaTaskStatus.waiting);
        expect(
          parent.nextAttemptAtMillis,
          fixture.clock.nowMillis,
          reason: 'no due instant on the child means the parent wakes at once',
        );
      },
    );

    test(
      'an early parent resume does not run the child before it is due',
      () async {
        final fixture = harness();
        final context = ZfaContext.root(clock: fixture.clock);
        await fixture.runner.runOrResume(fixture.parent, context);

        final childId = fixture.childId();
        final due = (await fixture.storage.loadTask(childId))!
            .nextAttemptAtMillis;
        expect(due, isNotNull);

        // Halfway through the child's backoff: acquiring the parent must not
        // acquire (and thereby run) the child.
        fixture.clock.advance(const Duration(milliseconds: 500));
        final early = await fixture.runner.runOrResume(fixture.parent, context);

        // The runner refuses an early resume of a waiting task before it ever
        // re-enters the child: acquiring a parked record clears its due stamp.
        expect(early.errorOrNull?.code, 'task_waiting_not_due');
        expect(fixture.executed, hasLength(1));
        expect(
          (await fixture.storage.loadTask(childId))!.nextAttemptAtMillis,
          due,
          reason: 'the parent never acquires a child that is not due',
        );
        final parent = (await fixture.storage.loadTask(fixture.parent.taskId))!;
        expect(parent.status, ZfaTaskStatus.waiting);
        expect(parent.nextAttemptAtMillis, due);
      },
    );

    test('a parent that re-enters a parked child reports the wait', () async {
      final fixture = harness();
      final context = ZfaContext.root(clock: fixture.clock);
      await fixture.runner.runOrResume(fixture.parent, context);

      final childId = fixture.childId();
      final childDue = (await fixture.storage.loadTask(childId))!
          .nextAttemptAtMillis;
      expect(childDue, isNotNull);

      // Make the parent due while the child is still parked, so the run
      // reaches the child-level due check instead of the resume guard.
      final parent = (await fixture.storage.loadTask(fixture.parent.taskId))!;
      await fixture.storage.upsertTask(parent.copyWith(nextAttemptAtMillis: 0));

      final early = await fixture.runner.runOrResume(fixture.parent, context);

      expect(early.errorOrNull?.code, 'child_task_waiting');
      expect(fixture.executed, hasLength(1));
      final parked = (await fixture.storage.loadTask(fixture.parent.taskId))!;
      expect(parked.status, ZfaTaskStatus.waiting);
      expect(parked.nextAttemptAtMillis, childDue);
    });
  });
}
