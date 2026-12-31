import 'dart:async';

import 'package:test/test.dart';

import 'package:zuraffa_core/runtime.dart';
import 'package:zuraffa_core/durable.dart';
import 'package:zorphy_annotation/zorphy_annotation.dart';

import '../../support/zorphy_polymorphic_doubles.dart';

/// The owner these fixtures lease their tasks as.
const String _owner = 'runner-owner';

final class _Intent
    with ZorphyPolymorphicDoubles, ZorphyIntentDoubles
    implements ZorphyIntentBase {
  const _Intent(this.id);

  final String id;
}

/// A single-phase task whose [body] is the phase body; every wire form is a
/// plain `{'n': <int>}` map so assertions read as arithmetic.
ZfaTask<_Intent, int> _task(
  String name, {
  required Future<Result<Object?, AppFailure>> Function(ZfaPhaseRuntime) body,
  Future<Result<void, AppFailure>> Function(Object?, ZfaPhaseRuntime)?
  compensate,
  Future<Result<void, AppFailure>> Function(Object?, ZfaPhaseRuntime)?
  compensatePending,
  int version = 1,
  Map<String, Object?> Function(Object? output)? encodeOutput,
  int Function(Map<String, Object?> wire)? decodeFinalOutput,
}) => ZfaTask<_Intent, int>(
  name: name,
  version: version,
  input: const _Intent('i'),
  extractIdentity: (intent) => <String, Object?>{'id': intent.id},
  encodeInitialInput: (intent) => <String, Object?>{'n': 0, 'id': intent.id},
  decodeFinalOutput: decodeFinalOutput ?? (wire) => wire['n']! as int,
  phases: <ZfaTaskPhase<Object?, Object?>>[
    ZfaTaskPhase<Object?, Object?>(
      name: 'only',
      decodeInput: (wire) => wire['n'],
      encodeInput: (input) => <String, Object?>{'n': input},
      decodeOutput: (wire) => wire['n'],
      encodeOutput: encodeOutput ?? (output) => <String, Object?>{'n': output},
      execute: (input, runtime) => body(runtime),
      compensate: compensate,
      compensatePending: compensatePending,
    ),
  ],
);

void main() {
  group('ZfaTaskRunner.resumeAll', () {
    test('requires a registry and names the fix when none is configured', () {
      final runner = ZfaTaskRunner(
        storage: InMemoryTaskStorage(),
        ownerId: _owner,
      );
      expect(
        () => runner.resumeAll(ZfaContext.root()),
        throwsA(
          isA<StateError>().having(
            (e) => e.message,
            'message',
            contains('registry: ZfaTaskRegistry()'),
          ),
        ),
      );
    });

    test('returns the per-task outcomes of the recovery sweep', () async {
      final storage = InMemoryTaskStorage();
      final registry = ZfaTaskRegistry();
      final runner = ZfaTaskRunner(
        storage: storage,
        registry: registry,
        ownerId: _owner,
      );
      registry.register<_Intent, int>(
        taskName: 'done',
        decodeInitialInput: (wire) => _Intent(wire['id']! as String),
        buildTask: (input) => _task('done', body: (_) async => const Ok(7)),
      );
      await storage.upsertTask(
        ZfaTaskRecord.fromTrusted(
          attemptCount: 0,
          createdAtMillis: 0,
          updatedAtMillis: 0,
          taskId: 'done@v1#{"id":"i"}',
          taskName: 'done',
          taskVersion: 1,
          status: ZfaTaskStatus.running,
          initialWireInput: <String, Object?>{'id': 'i'},
          ownerId: _owner,
          leaseExpiresAtMillis: 0,
        ),
      );
      final outcomes = await runner.resumeAll(ZfaContext.root());
      final outcome = outcomes.singleWhere(
        (candidate) => candidate.taskId == 'done@v1#{"id":"i"}',
      );
      expect(outcome.result.valueOrNull, 7);
      expect(outcome.status, ZfaTaskStatus.completed);
      expect(await storage.loadTask('done@v1#{"id":"i"}'), isNotNull);
    });

    test(
      'a hydrator that throws is reported as a retryable Err, not rethrown',
      () async {
        final storage = InMemoryTaskStorage();
        final registry = ZfaTaskRegistry();
        final runner = ZfaTaskRunner(
          storage: storage,
          registry: registry,
          ownerId: _owner,
        );
        registry.register<_Intent, int>(
          taskName: 'boom',
          decodeInitialInput: (_) => throw StateError('decode exploded'),
          buildTask: (input) => _task('boom', body: (_) async => const Ok(1)),
        );
        await storage.upsertTask(
          ZfaTaskRecord.fromTrusted(
            attemptCount: 0,
            createdAtMillis: 0,
            updatedAtMillis: 0,
            taskId: 'boom@v1#{}',
            taskName: 'boom',
            taskVersion: 1,
            status: ZfaTaskStatus.running,
            initialWireInput: const <String, Object?>{},
            ownerId: _owner,
            leaseExpiresAtMillis: 0,
          ),
        );
        final outcomes = await runner.resumeAll(ZfaContext.root());
        final failure = outcomes
            .singleWhere((candidate) => candidate.taskId == 'boom@v1#{}')
            .result
            .errorOrNull!;
        expect(failure, isA<UnexpectedFailure>());
        expect(failure.code, 'durable_recovery_threw');
        expect(failure.isRetryable, isTrue);
        expect(failure.message, contains('decode exploded'));
      },
    );
  });

  group('ZfaTaskRunner.runOrResume edge branches', () {
    test(
      'a task with zero phases decodes its initial input as the output',
      () async {
        final task = ZfaTask<_Intent, int>(
          name: 'noop',
          version: 1,
          input: const _Intent('i'),
          extractIdentity: (intent) => <String, Object?>{'id': intent.id},
          encodeInitialInput: (intent) => <String, Object?>{
            'n': 42,
            'id': intent.id,
          },
          decodeFinalOutput: (wire) => wire['n']! as int,
          phases: const <ZfaTaskPhase<Object?, Object?>>[],
        );
        final outcome = await ZfaTaskRunner(
          storage: InMemoryTaskStorage(),
          ownerId: _owner,
        ).runOrResume(task, ZfaContext.root());
        expect(outcome.valueOrNull, 42);
      },
    );

    test('resuming a task parked in aborting runs the reverse sweep and reports interrupted', () async {
      final storage = InMemoryTaskStorage();
      final runner = ZfaTaskRunner(storage: storage, ownerId: _owner);
      final compensated = <String>[];
      final task = _task(
        'aborting',
        compensate: (output, _) async {
          compensated.add('committed:$output');
          return const Ok<void, AppFailure>(null);
        },
        body: (_) async => const Ok(5),
      );
      // Persist the task as aborting with a committed phase checkpoint.
      await storage.upsertTask(
        ZfaTaskRecord.fromTrusted(
          attemptCount: 0,
          createdAtMillis: 0,
          updatedAtMillis: 0,
          taskId: task.taskId,
          taskName: 'aborting',
          taskVersion: 1,
          status: ZfaTaskStatus.aborting,
          initialWireInput: task.encodeInitialInput(task.input),
          ownerId: _owner,
          leaseExpiresAtMillis: 0,
        ),
      );
      await storage.saveCheckpoint(
        ZfaTaskCheckpoint.fromTrusted(
          taskId: task.taskId,
          taskName: 'aborting',
          taskVersion: 1,
          phaseName: 'only',
          phaseIndex: 0,
          status: ZfaCheckpointStatus.committed,
          wireInput: const <String, Object?>{'n': 0},
          wireOutput: const <String, Object?>{'n': 5},
        ),
        ownerId: _owner,
      );
      final outcome = await runner.runOrResume(task, ZfaContext.root());
      final failure = outcome.errorOrNull!;
      expect(failure, isA<InterruptedFailure>());
      expect(failure.code, 'interrupted_unsafe_in_flight');
      expect(compensated, <String>['committed:5']);
      expect(
        (await storage.loadTask(task.taskId))!.status,
        ZfaTaskStatus.aborted,
      );
    });

    test('a cancellation observed before a phase compensates and reports the abort', () async {
      final storage = InMemoryTaskStorage();
      final runner = ZfaTaskRunner(storage: storage, ownerId: _owner);
      final token = CancellationToken();
      final context = ZfaContext.root(cancellation: token);
      final compensated = <String>[];
      var first = true;
      final task = _task(
        'cancel-mid',
        compensate: (output, _) async {
          compensated.add('c:$output');
          return const Ok<void, AppFailure>(null);
        },
        body: (_) async {
          if (first) {
            first = false;
            return const Ok<Object?, AppFailure>(1);
          }
          return const Ok<Object?, AppFailure>(2);
        },
      );
      // Drive a clean first run so a committed checkpoint exists.
      await runner.runOrResume(task, ZfaContext.root());
      // Re-run a NEW task (version 2) of the same name whose second phase sees
      // a cancelled context: version 1 completed, so make a fresh task id.
      final fresh = _task(
        'cancel-mid-2',
        compensate: (output, _) async {
          compensated.add('c:$output');
          return const Ok<void, AppFailure>(null);
        },
        body: (_) async => const Ok(9),
      );
      // Pre-seed a pending checkpoint so the phase is re-entered.
      await storage.upsertTask(
        ZfaTaskRecord.fromTrusted(
          attemptCount: 0,
          createdAtMillis: 0,
          updatedAtMillis: 0,
          taskId: fresh.taskId,
          taskName: 'cancel-mid-2',
          taskVersion: 1,
          status: ZfaTaskStatus.running,
          initialWireInput: fresh.encodeInitialInput(fresh.input),
          ownerId: _owner,
          leaseExpiresAtMillis: 0,
        ),
      );
      token.cancel('stop');
      final outcome = await runner.runOrResume(fresh, context);
      final failure = outcome.errorOrNull!;
      expect(failure, isA<CancelledFailure>());
      expect(failure.message, contains('stop'));
      expect(
        (await storage.loadTask(fresh.taskId))!.status,
        ZfaTaskStatus.aborted,
      );
    });

    test('a task whose initial-input encoder throws a raw error converts to AppFailure', () async {
      // The run-level boundary throw (input encoder/storage/hydrator) is
      // converted to AppFailure rather than escaping as a raw error.
      final runner = ZfaTaskRunner(
        storage: InMemoryTaskStorage(),
        ownerId: _owner,
      );
      final task = ZfaTask<_Intent, int>(
        name: 'bad-encoder',
        version: 1,
        input: const _Intent('i'),
        extractIdentity: (intent) => <String, Object?>{'id': intent.id},
        encodeInitialInput: (intent) => throw StateError('encoder boom'),
        decodeFinalOutput: (wire) => wire['n']! as int,
        phases: <ZfaTaskPhase<Object?, Object?>>[
          ZfaTaskPhase<Object?, Object?>(
            name: 'only',
            decodeInput: (wire) => wire['n'],
            encodeInput: (input) => <String, Object?>{'n': input},
            decodeOutput: (wire) => wire['n'],
            encodeOutput: (output) => <String, Object?>{'n': output},
            execute: (_, _) async => const Ok<Object?, AppFailure>(1),
          ),
        ],
      );
      final outcome = await runner.runOrResume(task, ZfaContext.root());
      expect(outcome.isErr, isTrue);
      expect(outcome.errorOrNull, isA<AppFailure>());
    });

    test(
      'a phase that throws a raw error is wrapped as UnexpectedFailure',
      () async {
        final runner = ZfaTaskRunner(
          storage: InMemoryTaskStorage(),
          ownerId: _owner,
        );
        final task = _task(
          'throws',
          body: (_) async => throw StateError('phase blew up'),
        );
        final outcome = await runner.runOrResume(task, ZfaContext.root());
        final failure = outcome.errorOrNull!;
        expect(failure, isA<UnexpectedFailure>());
        expect(failure.message, contains('Phase "only" threw'));
        expect(failure.message, contains('phase blew up'));
        expect(
          (await runner.storage.loadTask(task.taskId))!.status,
          ZfaTaskStatus.failed,
        );
      },
    );

    test(
      'a phase that throws an AppFailure surfaces that failure unchanged',
      () async {
        final runner = ZfaTaskRunner(
          storage: InMemoryTaskStorage(),
          ownerId: _owner,
        );
        final task = _task(
          'typed-throw',
          body: (_) async => throw AppFailure.policyDenied(message: 'no'),
        );
        final outcome = await runner.runOrResume(task, ZfaContext.root());
        expect(outcome.errorOrNull, isA<PolicyDeniedFailure>());
      },
    );

    test(
      'an encodeInitialInput throw answers a typed Err instead of escaping',
      () async {
        final runner = ZfaTaskRunner(
          storage: InMemoryTaskStorage(),
          ownerId: _owner,
        );
        final task = ZfaTask<_Intent, int>(
          name: 'encode-throws',
          version: 1,
          input: const _Intent('i'),
          extractIdentity: (intent) => <String, Object?>{'id': intent.id},
          encodeInitialInput: (_) => throw StateError('encode exploded'),
          decodeFinalOutput: (wire) => wire['n']! as int,
          phases: <ZfaTaskPhase<Object?, Object?>>[
            ZfaTaskPhase<Object?, Object?>(
              name: 'only',
              decodeInput: (wire) => wire['n'],
              encodeInput: (input) => <String, Object?>{'n': input},
              decodeOutput: (wire) => wire['n'],
              encodeOutput: (output) => <String, Object?>{'n': output},
              execute: (_, _) async => const Ok<Object?, AppFailure>(1),
            ),
          ],
        );

        final outcome = await runner.runOrResume(task, ZfaContext.root());

        final failure = outcome.errorOrNull!;
        expect(failure, isA<UnexpectedFailure>());
        expect(failure.message, contains('encode exploded'));
      },
    );

    test('a committed compensation that throws a raw error becomes a CompositeAbortFailure', () async {
      // Two phases: phase A commits, then phase B fails. The reverse sweep
      // compensates A (committed) — and A's compensation throws a raw error,
      // which must be wrapped and collected rather than escape the sweep.
      Future<Result<Object?, AppFailure>> ok(Object? v) async =>
          Ok<Object?, AppFailure>(v);
      final task = ZfaTask<_Intent, int>(
        name: 'two-phase',
        version: 1,
        input: const _Intent('i'),
        extractIdentity: (intent) => <String, Object?>{'id': intent.id},
        encodeInitialInput: (intent) => <String, Object?>{
          'n': 0,
          'id': intent.id,
        },
        decodeFinalOutput: (wire) => wire['n']! as int,
        phases: <ZfaTaskPhase<Object?, Object?>>[
          ZfaTaskPhase<Object?, Object?>(
            name: 'A',
            decodeInput: (wire) => wire['n'],
            encodeInput: (i) => <String, Object?>{'n': i},
            decodeOutput: (wire) => wire['n'],
            encodeOutput: (o) => <String, Object?>{'n': o, 'stage': 'A'},
            execute: (_, _) async => ok(1),
            compensate: (output, _) async => throw StateError('refund failed'),
          ),
          ZfaTaskPhase<Object?, Object?>(
            name: 'B',
            decodeInput: (wire) => wire['n'],
            encodeInput: (i) => <String, Object?>{'n': i},
            decodeOutput: (wire) => wire['n'],
            encodeOutput: (o) => <String, Object?>{'n': o},
            execute: (_, _) async => throw AppFailure.storage(message: 'disk'),
          ),
        ],
      );
      final runner = ZfaTaskRunner(
        storage: InMemoryTaskStorage(),
        ownerId: _owner,
      );
      final outcome = await runner.runOrResume(task, ZfaContext.root());
      final failure = outcome.errorOrNull!;
      expect(failure, isA<CompositeAbortFailure>());
      final composite = failure as CompositeAbortFailure;
      expect(composite.attemptedCompensations, 1);
      expect(composite.failures.single, isA<UnexpectedFailure>());
      expect(composite.failures.single.message, contains('refund failed'));
      // A half-compensated task is NOT terminal: it parks so the next sweep
      // retries exactly the compensation that failed.
      expect(
        (await runner.storage.loadTask(task.taskId))!.status,
        ZfaTaskStatus.compensationFailed,
      );
    });

    test('a phase aborted mid-execute with an Err compensation reports the compensation failure', () async {
      // The execute-path compensation fold: the phase throws
      // ZfaContextAbortedException from inside execute (past the pre-phase
      // guard), the reverse compensation runs, and a committed phase whose
      // compensation returns Err surfaces that compensation failure.
      final storage = InMemoryTaskStorage();
      final runner = ZfaTaskRunner(storage: storage, ownerId: _owner);
      final token = CancellationToken();
      final context = ZfaContext.root(cancellation: token);
      final task = ZfaTask<_Intent, int>(
        name: 'abort-mid-execute',
        version: 1,
        input: const _Intent('i'),
        extractIdentity: (intent) => <String, Object?>{'id': intent.id},
        encodeInitialInput: (intent) => <String, Object?>{
          'n': 0,
          'id': intent.id,
        },
        decodeFinalOutput: (wire) => wire['n']! as int,
        phases: <ZfaTaskPhase<Object?, Object?>>[
          ZfaTaskPhase<Object?, Object?>(
            name: 'A',
            decodeInput: (wire) => wire['n'],
            encodeInput: (i) => <String, Object?>{'n': i},
            decodeOutput: (wire) => wire['n'],
            encodeOutput: (o) => <String, Object?>{'n': o},
            execute: (_, _) async => const Ok<Object?, AppFailure>(1),
            compensate: (output, _) async => const Err<void, AppFailure>(
              NetworkFailure.fromTrusted(message: 'refund failed'),
            ),
          ),
          ZfaTaskPhase<Object?, Object?>(
            name: 'B',
            decodeInput: (wire) => wire['n'],
            encodeInput: (i) => <String, Object?>{'n': i},
            decodeOutput: (wire) => wire['n'],
            encodeOutput: (o) => <String, Object?>{'n': o},
            execute: (_, runtime) async {
              runtime.context.cancellation.cancel('mid');
              runtime.context.throwIfCancelled();
              return const Err<Object?, AppFailure>(
                NetworkFailure.fromTrusted(message: 'unreachable'),
              );
            },
          ),
        ],
      );
      final outcome = await runner.runOrResume(task, context);
      expect(outcome.isErr, isTrue);
      expect(outcome.errorOrNull, isA<AppFailure>());
    });

    test('a phase aborted mid-encodeOutput with an Err compensation reports the compensation failure', () async {
      // The encodeOutput-path compensation fold: the phase's execute succeeds
      // but encodeOutput throws ZfaContextAbortedException (the context was
      // cancelled mid-encode), and a committed phase whose compensation
      // returns Err surfaces that compensation failure.
      final storage = InMemoryTaskStorage();
      final runner = ZfaTaskRunner(storage: storage, ownerId: _owner);
      final token = CancellationToken();
      final context = ZfaContext.root(cancellation: token);
      final task = ZfaTask<_Intent, int>(
        name: 'abort-mid-encode',
        version: 1,
        input: const _Intent('i'),
        extractIdentity: (intent) => <String, Object?>{'id': intent.id},
        encodeInitialInput: (intent) => <String, Object?>{
          'n': 0,
          'id': intent.id,
        },
        decodeFinalOutput: (wire) => wire['n']! as int,
        phases: <ZfaTaskPhase<Object?, Object?>>[
          ZfaTaskPhase<Object?, Object?>(
            name: 'A',
            decodeInput: (wire) => wire['n'],
            encodeInput: (i) => <String, Object?>{'n': i},
            decodeOutput: (wire) => wire['n'],
            encodeOutput: (o) => <String, Object?>{'n': o},
            execute: (_, _) async => const Ok<Object?, AppFailure>(1),
            compensate: (output, _) async => const Err<void, AppFailure>(
              NetworkFailure.fromTrusted(message: 'refund failed'),
            ),
          ),
          ZfaTaskPhase<Object?, Object?>(
            name: 'B',
            decodeInput: (wire) => wire['n'],
            encodeInput: (i) => <String, Object?>{'n': i},
            decodeOutput: (wire) => wire['n'],
            encodeOutput: (o) {
              token.cancel('mid-encode');
              context.throwIfCancelled();
              return <String, Object?>{'n': o};
            },
            execute: (_, _) async => const Ok<Object?, AppFailure>(2),
          ),
        ],
      );
      final outcome = await runner.runOrResume(task, context);
      expect(outcome.isErr, isTrue);
      expect(outcome.errorOrNull, isA<AppFailure>());
    });

    test(
      'a committed compensation that returns Err is collected, not thrown',
      () async {
        Future<Result<Object?, AppFailure>> ok(Object? v) async =>
            Ok<Object?, AppFailure>(v);
        final task = ZfaTask<_Intent, int>(
          name: 'committed-err',
          version: 1,
          input: const _Intent('i'),
          extractIdentity: (intent) => <String, Object?>{'id': intent.id},
          encodeInitialInput: (intent) => <String, Object?>{
            'n': 0,
            'id': intent.id,
          },
          decodeFinalOutput: (wire) => wire['n']! as int,
          phases: <ZfaTaskPhase<Object?, Object?>>[
            ZfaTaskPhase<Object?, Object?>(
              name: 'A',
              decodeInput: (wire) => wire['n'],
              encodeInput: (i) => <String, Object?>{'n': i},
              decodeOutput: (wire) => wire['n'],
              encodeOutput: (o) => <String, Object?>{'n': o, 'stage': 'A'},
              execute: (_, _) async => ok(1),
              compensate: (output, _) async => const Err<void, AppFailure>(
                NetworkFailure.fromTrusted(message: 'n', isRetryable: true),
              ),
            ),
            ZfaTaskPhase<Object?, Object?>(
              name: 'B',
              decodeInput: (wire) => wire['n'],
              encodeInput: (i) => <String, Object?>{'n': i},
              decodeOutput: (wire) => wire['n'],
              encodeOutput: (o) => <String, Object?>{'n': o},
              execute: (_, _) async =>
                  throw AppFailure.storage(message: 'disk'),
            ),
          ],
        );
        final runner = ZfaTaskRunner(
          storage: InMemoryTaskStorage(),
          ownerId: _owner,
        );
        final outcome = await runner.runOrResume(task, ZfaContext.root());
        final failure = outcome.errorOrNull!;
        expect(failure, isA<CompositeAbortFailure>());
        final composite = failure as CompositeAbortFailure;
        expect(composite.failures.single, isA<NetworkFailure>());
      },
    );

    test('a committed compensation that throws an AppFailure surfaces that variant', () async {
      Future<Result<Object?, AppFailure>> ok(Object? v) async =>
          Ok<Object?, AppFailure>(v);
      final task = ZfaTask<_Intent, int>(
        name: 'committed-typed',
        version: 1,
        input: const _Intent('i'),
        extractIdentity: (intent) => <String, Object?>{'id': intent.id},
        encodeInitialInput: (intent) => <String, Object?>{
          'n': 0,
          'id': intent.id,
        },
        decodeFinalOutput: (wire) => wire['n']! as int,
        phases: <ZfaTaskPhase<Object?, Object?>>[
          ZfaTaskPhase<Object?, Object?>(
            name: 'A',
            decodeInput: (wire) => wire['n'],
            encodeInput: (i) => <String, Object?>{'n': i},
            decodeOutput: (wire) => wire['n'],
            encodeOutput: (o) => <String, Object?>{'n': o, 'stage': 'A'},
            execute: (_, _) async => ok(1),
            compensate: (output, _) async =>
                throw AppFailure.timeout(message: 'slow'),
          ),
          ZfaTaskPhase<Object?, Object?>(
            name: 'B',
            decodeInput: (wire) => wire['n'],
            encodeInput: (i) => <String, Object?>{'n': i},
            decodeOutput: (wire) => wire['n'],
            encodeOutput: (o) => <String, Object?>{'n': o},
            execute: (_, _) async => throw AppFailure.storage(message: 'disk'),
          ),
        ],
      );
      final runner = ZfaTaskRunner(
        storage: InMemoryTaskStorage(),
        ownerId: _owner,
      );
      final outcome = await runner.runOrResume(task, ZfaContext.root());
      final failure = outcome.errorOrNull!;
      expect(failure, isA<CompositeAbortFailure>());
      final composite = failure as CompositeAbortFailure;
      expect(composite.failures.single, isA<TimeoutFailure>());
    });

    test('a pending compensation that throws a raw error is reported in the composite', () async {
      final runner = ZfaTaskRunner(
        storage: InMemoryTaskStorage(),
        ownerId: _owner,
      );
      final task = _task(
        'bad-pending',
        compensatePending: (input, _) async => throw StateError('void failed'),
        body: (_) async => throw StateError('phase blew up'),
      );
      final outcome = await runner.runOrResume(task, ZfaContext.root());
      final failure = outcome.errorOrNull!;
      expect(failure, isA<CompositeAbortFailure>());
      final composite = failure as CompositeAbortFailure;
      expect(composite.attemptedCompensations, 1);
      expect(composite.failures.single.message, contains('void failed'));
    });

    test(
      'a compensation that returns Err is collected into the composite',
      () async {
        final runner = ZfaTaskRunner(
          storage: InMemoryTaskStorage(),
          ownerId: _owner,
        );
        final task = _task(
          'err-compensate',
          compensatePending: (input, _) async => const Err<void, AppFailure>(
            CancelledFailure.fromTrusted(message: 'x', isRetryable: false),
          ),
          body: (_) async => throw AppFailure.storage(message: 'disk'),
        );
        final outcome = await runner.runOrResume(task, ZfaContext.root());
        final failure = outcome.errorOrNull!;
        expect(failure, isA<CompositeAbortFailure>());
        final composite = failure as CompositeAbortFailure;
        expect(composite.failures.single, isA<CancelledFailure>());
      },
    );

    test(
      'a compensation that throws an AppFailure surfaces it in the composite',
      () async {
        final runner = ZfaTaskRunner(
          storage: InMemoryTaskStorage(),
          ownerId: _owner,
        );
        final task = _task(
          'typed-compensate',
          compensatePending: (input, _) async =>
              throw AppFailure.timeout(message: 'slow'),
          body: (_) async => throw AppFailure.storage(message: 'disk'),
        );
        final outcome = await runner.runOrResume(task, ZfaContext.root());
        final failure = outcome.errorOrNull!;
        expect(failure, isA<CompositeAbortFailure>());
        final composite = failure as CompositeAbortFailure;
        expect(composite.failures.single, isA<TimeoutFailure>());
      },
    );

    test('identity canonicalizes a list value element-wise', () {
      ZfaTask<_Intent, int> withIdentity(
        Map<String, Object?> Function(_Intent) extract,
      ) => ZfaTask<_Intent, int>(
        name: 'listy',
        version: 1,
        input: const _Intent('i'),
        extractIdentity: extract,
        encodeInitialInput: (_) => const <String, Object?>{'n': 0},
        decodeFinalOutput: (wire) => wire['n']! as int,
        phases: const <ZfaTaskPhase<Object?, Object?>>[],
      );
      // List order is significant, and nested maps inside the list are
      // canonicalized (key-sorted) exactly like a top-level map.
      final a = withIdentity(
        (_) => <String, Object?>{
          'tags': <Object?>[
            'x',
            <String, Object?>{'b': 2, 'a': 1},
          ],
        },
      );
      final same = withIdentity(
        (_) => <String, Object?>{
          'tags': <Object?>[
            'x',
            <String, Object?>{'a': 1, 'b': 2},
          ],
        },
      );
      final reordered = withIdentity(
        (_) => <String, Object?>{
          'tags': <Object?>[
            <String, Object?>{'b': 2, 'a': 1},
            'x',
          ],
        },
      );
      expect(a.taskId, same.taskId);
      expect(a.taskId, isNot(reordered.taskId));
      expect(a.taskId, contains(r'["x",{"a":1,"b":2}]'));
    });

    test(
      'a completed zero-phase task replays its decoded initial output',
      () async {
        final storage = InMemoryTaskStorage();
        final runner = ZfaTaskRunner(storage: storage, ownerId: _owner);
        final task = ZfaTask<_Intent, int>(
          name: 'done-noop',
          version: 1,
          input: const _Intent('i'),
          extractIdentity: (intent) => <String, Object?>{'id': intent.id},
          encodeInitialInput: (_) => const <String, Object?>{'n': 42},
          decodeFinalOutput: (wire) => wire['n']! as int,
          phases: const <ZfaTaskPhase<Object?, Object?>>[],
        );
        await storage.upsertTask(
          ZfaTaskRecord.fromTrusted(
            attemptCount: 0,
            createdAtMillis: 0,
            updatedAtMillis: 0,
            taskId: task.taskId,
            taskName: 'done-noop',
            taskVersion: 1,
            status: ZfaTaskStatus.completed,
            initialWireInput: const <String, Object?>{'n': 42},
            ownerId: _owner,
            leaseExpiresAtMillis: 0,
          ),
        );
        final outcome = await runner.runOrResume(task, ZfaContext.root());
        expect(outcome.valueOrNull, 42);
      },
    );

    test('a completed task missing its last checkpoint fails closed with '
        'StorageFailure instead of re-running', () async {
      final storage = InMemoryTaskStorage();
      final runner = ZfaTaskRunner(storage: storage, ownerId: _owner);
      var runs = 0;
      final task = _task(
        'completed-no-cp',
        body: (_) async {
          runs++;
          return const Ok<Object?, AppFailure>(5);
        },
      );
      // Persisted as completed but with NO checkpoint for the only phase: a
      // state the save-then-complete ordering prevents, so the runner surfaces
      // the corruption instead of silently re-running every phase.
      await storage.upsertTask(
        ZfaTaskRecord.fromTrusted(
          attemptCount: 0,
          createdAtMillis: 0,
          updatedAtMillis: 0,
          taskId: task.taskId,
          taskName: 'completed-no-cp',
          taskVersion: 1,
          status: ZfaTaskStatus.completed,
          initialWireInput: task.encodeInitialInput(task.input),
          ownerId: _owner,
          leaseExpiresAtMillis: 0,
        ),
      );
      final outcome = await runner.runOrResume(task, ZfaContext.root());
      final failure = outcome.errorOrNull!;
      expect(failure, isA<StorageFailure>());
      expect(failure.code, 'task_completed_missing_checkpoint');
      expect(failure.isRetryable, isFalse);
      expect(runs, 0, reason: 'the phase must NOT re-run on corruption');
    });

    test('an aborting task whose recovery compensation fails surfaces that failure', () async {
      final storage = InMemoryTaskStorage();
      final runner = ZfaTaskRunner(storage: storage, ownerId: _owner);
      final task = _task(
        'aborting-bad-comp',
        compensate: (_, _) async => throw StateError('refund down'),
        body: (_) async => const Ok(5),
      );
      await storage.upsertTask(
        ZfaTaskRecord.fromTrusted(
          attemptCount: 0,
          createdAtMillis: 0,
          updatedAtMillis: 0,
          taskId: task.taskId,
          taskName: 'aborting-bad-comp',
          taskVersion: 1,
          status: ZfaTaskStatus.aborting,
          initialWireInput: task.encodeInitialInput(task.input),
          ownerId: _owner,
          leaseExpiresAtMillis: 0,
        ),
      );
      await storage.saveCheckpoint(
        ZfaTaskCheckpoint.fromTrusted(
          taskId: task.taskId,
          taskName: 'aborting-bad-comp',
          taskVersion: 1,
          phaseName: 'only',
          phaseIndex: 0,
          status: ZfaCheckpointStatus.committed,
          wireInput: const <String, Object?>{'n': 0},
          wireOutput: const <String, Object?>{'n': 5},
        ),
        ownerId: _owner,
      );
      final outcome = await runner.runOrResume(task, ZfaContext.root());
      final failure = outcome.errorOrNull!;
      // The sweep's own failure wins over the generic "aborted" Interrupted.
      expect(failure, isA<CompositeAbortFailure>());
      final composite = failure as CompositeAbortFailure;
      expect(composite.failures.single.message, contains('refund down'));
    });

    test('a cancellation whose reverse sweep fails surfaces the compensation failure', () async {
      final storage = InMemoryTaskStorage();
      final runner = ZfaTaskRunner(storage: storage, ownerId: _owner);
      final token = CancellationToken();
      final context = ZfaContext.root(cancellation: token);
      final task = ZfaTask<_Intent, int>(
        name: 'cancel-bad-sweep',
        version: 1,
        input: const _Intent('i'),
        extractIdentity: (intent) => <String, Object?>{'id': intent.id},
        encodeInitialInput: (intent) => <String, Object?>{
          'n': 0,
          'id': intent.id,
        },
        decodeFinalOutput: (wire) => wire['n']! as int,
        phases: <ZfaTaskPhase<Object?, Object?>>[
          ZfaTaskPhase<Object?, Object?>(
            name: 'A',
            decodeInput: (wire) => wire['n'],
            encodeInput: (i) => <String, Object?>{'n': i},
            decodeOutput: (wire) => wire['n'],
            encodeOutput: (o) => <String, Object?>{'n': o},
            execute: (_, _) async => const Ok<Object?, AppFailure>(1),
            compensate: (_, _) async => throw StateError('refund down'),
          ),
          ZfaTaskPhase<Object?, Object?>(
            name: 'B',
            decodeInput: (wire) => wire['n'],
            encodeInput: (i) => <String, Object?>{'n': i},
            decodeOutput: (wire) => wire['n'],
            encodeOutput: (o) => <String, Object?>{'n': o},
            execute: (_, _) async => const Ok<Object?, AppFailure>(2),
          ),
        ],
      );
      // Phase A committed; phase B never started. Cancelling before B makes
      // the runner observe the abort at index 1, so the reverse sweep starts
      // at A (index 0) -- whose compensation throws.
      await storage.upsertTask(
        ZfaTaskRecord.fromTrusted(
          attemptCount: 0,
          createdAtMillis: 0,
          updatedAtMillis: 0,
          taskId: task.taskId,
          taskName: 'cancel-bad-sweep',
          taskVersion: 1,
          status: ZfaTaskStatus.running,
          initialWireInput: task.encodeInitialInput(task.input),
          ownerId: _owner,
          leaseExpiresAtMillis: 0,
        ),
      );
      await storage.saveCheckpoint(
        ZfaTaskCheckpoint.fromTrusted(
          taskId: task.taskId,
          taskName: 'cancel-bad-sweep',
          taskVersion: 1,
          phaseName: 'A',
          phaseIndex: 0,
          status: ZfaCheckpointStatus.committed,
          wireInput: const <String, Object?>{'n': 0},
          wireOutput: const <String, Object?>{'n': 1},
        ),
        ownerId: _owner,
      );
      token.cancel('halt');
      final outcome = await runner.runOrResume(task, context);
      final failure = outcome.errorOrNull!;
      expect(failure, isA<CompositeAbortFailure>());
      final composite = failure as CompositeAbortFailure;
      expect(composite.failures.single.message, contains('refund down'));
    });

    test(
      'a committed checkpoint with no wire output is never compensated',
      () async {
        final storage = InMemoryTaskStorage();
        final runner = ZfaTaskRunner(storage: storage, ownerId: _owner);
        final compensated = <String>[];
        final task = _task(
          'abort-no-output',
          compensate: (output, _) async {
            compensated.add('committed:$output');
            return const Ok<void, AppFailure>(null);
          },
          body: (_) async => const Ok(5),
        );
        await storage.upsertTask(
          ZfaTaskRecord.fromTrusted(
            attemptCount: 0,
            createdAtMillis: 0,
            updatedAtMillis: 0,
            taskId: task.taskId,
            taskName: 'abort-no-output',
            taskVersion: 1,
            status: ZfaTaskStatus.aborting,
            initialWireInput: task.encodeInitialInput(task.input),
            ownerId: _owner,
            leaseExpiresAtMillis: 0,
          ),
        );
        // Committed, but its output was never persisted: there is nothing to
        // hand the compensation, so the sweep must skip it rather than attempt
        // to decode a null output.
        await storage.saveCheckpoint(
          ZfaTaskCheckpoint.fromTrusted(
            taskId: task.taskId,
            taskName: 'abort-no-output',
            taskVersion: 1,
            phaseName: 'only',
            phaseIndex: 0,
            status: ZfaCheckpointStatus.committed,
            wireInput: const <String, Object?>{'n': 0},
          ),
          ownerId: _owner,
        );
        final outcome = await runner.runOrResume(task, ZfaContext.root());
        expect(outcome.errorOrNull, isA<InterruptedFailure>());
        expect(
          compensated,
          isEmpty,
          reason: 'a committed checkpoint without an output is skipped',
        );
      },
    );

    test(
      'a pending checkpoint never runs the committed compensation',
      () async {
        final storage = InMemoryTaskStorage();
        final runner = ZfaTaskRunner(storage: storage, ownerId: _owner);
        final compensated = <String>[];
        final task = _task(
          'abort-pending',
          compensate: (output, _) async {
            compensated.add('committed:$output');
            return const Ok<void, AppFailure>(null);
          },
          body: (_) async => const Ok(5),
        );
        await storage.upsertTask(
          ZfaTaskRecord.fromTrusted(
            attemptCount: 0,
            createdAtMillis: 0,
            updatedAtMillis: 0,
            taskId: task.taskId,
            taskName: 'abort-pending',
            taskVersion: 1,
            status: ZfaTaskStatus.aborting,
            initialWireInput: task.encodeInitialInput(task.input),
            ownerId: _owner,
            leaseExpiresAtMillis: 0,
          ),
        );
        // A pending checkpoint with a persisted output: the phase HAS a
        // `compensate`, but only `compensatePending` applies to a pending
        // checkpoint — and this phase declares none.
        await storage.saveCheckpoint(
          ZfaTaskCheckpoint.fromTrusted(
            taskId: task.taskId,
            taskName: 'abort-pending',
            taskVersion: 1,
            phaseName: 'only',
            phaseIndex: 0,
            status: ZfaCheckpointStatus.pending,
            wireInput: const <String, Object?>{'n': 0},
            wireOutput: const <String, Object?>{'n': 9},
          ),
          ownerId: _owner,
        );
        final outcome = await runner.runOrResume(task, ZfaContext.root());
        expect(outcome.errorOrNull, isA<InterruptedFailure>());
        expect(
          compensated,
          isEmpty,
          reason:
              'a pending checkpoint takes compensatePending, not compensate',
        );
      },
    );
  });

  group('ZfaTaskRegistry root recovery and in-phase aborts', () {
    test(
      'root recovery rejects a version drift without running any phase',
      () async {
        final storage = InMemoryTaskStorage();
        final registry = ZfaTaskRegistry();
        final runner = ZfaTaskRunner(
          storage: storage,
          registry: registry,
          ownerId: _owner,
        );
        var executions = 0;
        // The persisted row is v1; the registered builder rebuilds v2. Without
        // the registry check the runner would load the drifted id (no record)
        // and re-run the work under a second durable record.
        registry.register<_Intent, int>(
          taskName: 'drift-version',
          decodeInitialInput: (wire) => _Intent(wire['id']! as String),
          buildTask: (input) => _task(
            'drift-version',
            version: 2,
            body: (_) async {
              executions++;
              return const Ok<Object?, AppFailure>(99);
            },
          ),
        );
        const recordId = 'drift-version@v1#{"id":"i"}';
        await storage.upsertTask(
          ZfaTaskRecord.fromTrusted(
            attemptCount: 0,
            createdAtMillis: 0,
            updatedAtMillis: 0,
            taskId: recordId,
            taskName: 'drift-version',
            taskVersion: 1,
            status: ZfaTaskStatus.running,
            initialWireInput: const <String, Object?>{'n': 0, 'id': 'i'},
            ownerId: _owner,
            leaseExpiresAtMillis: 0,
          ),
        );

        final record = (await storage.loadTask(recordId))!;
        final outcome = await runner.resumeOne(record, ZfaContext.root());

        final failure = outcome.result.errorOrNull!;
        expect(failure, isA<UnexpectedFailure>());
        expect(failure.code, 'root_task_version_mismatch');
        expect(executions, 0, reason: 'the drifted build must not run a phase');
        expect(
          await storage.loadTask('drift-version@v2#{"id":"i"}'),
          isNull,
          reason: 'no second record may be created under the drifted id',
        );
        expect(
          (await storage.loadTask(recordId))!.status,
          ZfaTaskStatus.running,
          reason: 'the persisted row is untouched',
        );
      },
    );

    test(
      'root recovery rejects an identity drift at the same version',
      () async {
        final storage = InMemoryTaskStorage();
        final registry = ZfaTaskRegistry();
        final runner = ZfaTaskRunner(
          storage: storage,
          registry: registry,
          ownerId: _owner,
        );
        var executions = 0;
        registry.register<_Intent, int>(
          taskName: 'drift-identity',
          decodeInitialInput: (wire) => _Intent(wire['id']! as String),
          // Same version, but the builder derives a different identity, so the
          // rebuilt task ids elsewhere than the persisted row.
          buildTask: (input) => ZfaTask<_Intent, int>(
            name: 'drift-identity',
            version: 1,
            input: input,
            extractIdentity: (_) => const <String, Object?>{'id': 'DRIFT'},
            encodeInitialInput: (intent) => <String, Object?>{
              'n': 0,
              'id': intent.id,
            },
            decodeFinalOutput: (wire) => wire['n']! as int,
            phases: <ZfaTaskPhase<Object?, Object?>>[
              ZfaTaskPhase<Object?, Object?>(
                name: 'only',
                decodeInput: (wire) => wire['n'],
                encodeInput: (input) => <String, Object?>{'n': input},
                decodeOutput: (wire) => wire['n'],
                encodeOutput: (output) => <String, Object?>{'n': output},
                execute: (_, _) async {
                  executions++;
                  return const Ok<Object?, AppFailure>(99);
                },
              ),
            ],
          ),
        );
        const recordId = 'drift-identity@v1#{"id":"i"}';
        await storage.upsertTask(
          ZfaTaskRecord.fromTrusted(
            attemptCount: 0,
            createdAtMillis: 0,
            updatedAtMillis: 0,
            taskId: recordId,
            taskName: 'drift-identity',
            taskVersion: 1,
            status: ZfaTaskStatus.running,
            initialWireInput: const <String, Object?>{'n': 0, 'id': 'i'},
            ownerId: _owner,
            leaseExpiresAtMillis: 0,
          ),
        );

        final record = (await storage.loadTask(recordId))!;
        final outcome = await runner.resumeOne(record, ZfaContext.root());

        final failure = outcome.result.errorOrNull!;
        expect(failure, isA<UnexpectedFailure>());
        expect(failure.code, 'root_task_id_mismatch');
        expect(executions, 0, reason: 'the drifted build must not run a phase');
        expect(
          await storage.loadTask('drift-identity@v1#{"id":"DRIFT"}'),
          isNull,
          reason: 'no second record may be created under the drifted id',
        );
      },
    );

    test('an in-phase throwIfCancelled during execute settles aborted and compensates', () async {
      final storage = InMemoryTaskStorage();
      final runner = ZfaTaskRunner(storage: storage, ownerId: _owner);
      final log = <String>[];
      final token = CancellationToken();
      final context = ZfaContext.root(cancellation: token);
      final started = Completer<void>();
      final gate = Completer<void>();
      final task = _task(
        'abort-in-execute',
        compensatePending: (_, _) async {
          log.add('only-pending');
          return const Ok<void, AppFailure>(null);
        },
        body: (runtime) async {
          started.complete();
          await gate.future;
          // Cancelled while the phase is running: the abort surfaces INSIDE
          // the phase execution, past the phase boundary, so the pre-phase
          // guard has already passed for this index.
          runtime.context.throwIfCancelled();
          return const Ok<Object?, AppFailure>(2);
        },
      );

      final run = runner.runOrResume(task, context);
      await started.future;
      token.cancel('mid-flight');
      gate.complete();

      final outcome = await run;
      final failure = outcome.errorOrNull!;
      expect(failure, isA<CancelledFailure>());
      expect(failure.message, contains('mid-flight'));
      expect(
        (await storage.loadTask(task.taskId))!.status,
        ZfaTaskStatus.aborted,
      );
      expect(log, <String>['only-pending']);
    });

    test(
      'an in-phase abort during encodeOutput settles aborted and compensates',
      () async {
        final storage = InMemoryTaskStorage();
        final runner = ZfaTaskRunner(storage: storage, ownerId: _owner);
        final log = <String>[];
        final task = _task(
          'abort-in-encode',
          compensatePending: (_, _) async {
            log.add('only-pending');
            return const Ok<void, AppFailure>(null);
          },
          body: (_) async => const Ok<Object?, AppFailure>(2),
          encodeOutput: (output) => throw ZfaContextAbortedException(
            CancelledFailure.fromTrusted(
              message: 'codec aborted mid-flight',
              isRetryable: false,
            ),
          ),
        );

        final outcome = await runner.runOrResume(task, ZfaContext.root());

        final failure = outcome.errorOrNull!;
        expect(failure, isA<CancelledFailure>());
        expect(failure.message, contains('codec aborted mid-flight'));
        expect(
          (await storage.loadTask(task.taskId))!.status,
          ZfaTaskStatus.aborted,
        );
        expect(log, <String>['only-pending']);
      },
    );

    test('a live execute abort with a failing compensation surfaces the compensation failure', () async {
      Future<Result<Object?, AppFailure>> ok(Object? v) async =>
          Ok<Object?, AppFailure>(v);
      final task = ZfaTask<_Intent, int>(
        name: 'live-abort-failing-comp',
        version: 1,
        input: const _Intent('i'),
        extractIdentity: (intent) => <String, Object?>{'id': intent.id},
        encodeInitialInput: (intent) => <String, Object?>{
          'n': 0,
          'id': intent.id,
        },
        decodeFinalOutput: (wire) => wire['n']! as int,
        phases: <ZfaTaskPhase<Object?, Object?>>[
          ZfaTaskPhase<Object?, Object?>(
            name: 'A',
            decodeInput: (wire) => wire['n'],
            encodeInput: (i) => <String, Object?>{'n': i},
            decodeOutput: (wire) => wire['n'],
            encodeOutput: (o) => <String, Object?>{'n': o, 'stage': 'A'},
            execute: (_, _) async => ok(1),
            compensate: (output, _) async => throw StateError('refund failed'),
          ),
          ZfaTaskPhase<Object?, Object?>(
            name: 'B',
            decodeInput: (wire) => wire['n'],
            encodeInput: (i) => <String, Object?>{'n': i},
            decodeOutput: (wire) => wire['n'],
            encodeOutput: (o) => <String, Object?>{'n': o},
            execute: (_, _) async => throw ZfaContextAbortedException(
              CancelledFailure.fromTrusted(
                message: 'live execute abort',
                isRetryable: false,
              ),
            ),
          ),
        ],
      );
      final runner = ZfaTaskRunner(
        storage: InMemoryTaskStorage(),
        ownerId: _owner,
      );
      final outcome = await runner.runOrResume(task, ZfaContext.root());
      expect(outcome.isErr, isTrue);
      expect(outcome.errorOrNull, isA<CompositeAbortFailure>());
    });

    test('a live encodeOutput abort with a failing compensation surfaces the compensation failure', () async {
      Future<Result<Object?, AppFailure>> ok(Object? v) async =>
          Ok<Object?, AppFailure>(v);
      final task = ZfaTask<_Intent, int>(
        name: 'live-encode-abort-failing-comp',
        version: 1,
        input: const _Intent('i'),
        extractIdentity: (intent) => <String, Object?>{'id': intent.id},
        encodeInitialInput: (intent) => <String, Object?>{
          'n': 0,
          'id': intent.id,
        },
        decodeFinalOutput: (wire) => wire['n']! as int,
        phases: <ZfaTaskPhase<Object?, Object?>>[
          ZfaTaskPhase<Object?, Object?>(
            name: 'A',
            decodeInput: (wire) => wire['n'],
            encodeInput: (i) => <String, Object?>{'n': i},
            decodeOutput: (wire) => wire['n'],
            encodeOutput: (o) => <String, Object?>{'n': o, 'stage': 'A'},
            execute: (_, _) async => ok(1),
            compensate: (output, _) async => throw StateError('refund failed'),
          ),
          ZfaTaskPhase<Object?, Object?>(
            name: 'B',
            decodeInput: (wire) => wire['n'],
            encodeInput: (i) => <String, Object?>{'n': i},
            decodeOutput: (wire) => wire['n'],
            encodeOutput: (o) => throw ZfaContextAbortedException(
              CancelledFailure.fromTrusted(
                message: 'live codec abort',
                isRetryable: false,
              ),
            ),
            execute: (_, _) async => ok(2),
          ),
        ],
      );
      final runner = ZfaTaskRunner(
        storage: InMemoryTaskStorage(),
        ownerId: _owner,
      );
      final outcome = await runner.runOrResume(task, ZfaContext.root());
      expect(outcome.isErr, isTrue);
      expect(outcome.errorOrNull, isA<CompositeAbortFailure>());
    });
    test(
      'an in-phase abort during execute surfaces the failed compensation',
      () async {
        final storage = InMemoryTaskStorage();
        final runner = ZfaTaskRunner(storage: storage, ownerId: _owner);
        final task = _task(
          'abort-execute-compensation-fails',
          compensatePending: (_, _) async => Err<void, AppFailure>(
            StorageFailure.fromTrusted(
              message: 'pending refund failed',
              isRetryable: false,
            ),
          ),
          body: (_) async => throw ZfaContextAbortedException(
            CancelledFailure.fromTrusted(
              message: 'aborted mid-flight',
              isRetryable: false,
            ),
          ),
        );

        final outcome = await runner.runOrResume(task, ZfaContext.root());

        final failure = outcome.errorOrNull!;
        expect(failure, isA<CompositeAbortFailure>());
        expect(failure.message, 'aborted mid-flight');
        expect(
          (failure as CompositeAbortFailure).failures.single,
          isA<StorageFailure>(),
        );
        expect(
          (await storage.loadTask(task.taskId))!.status,
          ZfaTaskStatus.compensationFailed,
        );
      },
    );

    test(
      'an in-phase abort during encodeOutput surfaces the failed compensation',
      () async {
        final storage = InMemoryTaskStorage();
        final runner = ZfaTaskRunner(storage: storage, ownerId: _owner);
        final task = _task(
          'abort-encode-compensation-fails',
          compensatePending: (_, _) async => Err<void, AppFailure>(
            CancelledFailure.fromTrusted(
              message: 'pending refund failed',
              isRetryable: false,
            ),
          ),
          body: (_) async => const Ok<Object?, AppFailure>(2),
          encodeOutput: (output) => throw ZfaContextAbortedException(
            CancelledFailure.fromTrusted(
              message: 'codec aborted mid-flight',
              isRetryable: false,
            ),
          ),
        );

        final outcome = await runner.runOrResume(task, ZfaContext.root());

        final failure = outcome.errorOrNull!;
        expect(failure, isA<CompositeAbortFailure>());
        expect(failure.message, 'codec aborted mid-flight');
        expect(
          (failure as CompositeAbortFailure).failures.single,
          isA<CancelledFailure>(),
        );
        expect(
          (await storage.loadTask(task.taskId))!.status,
          ZfaTaskStatus.compensationFailed,
        );
      },
    );
  });

  group('ZfaPhaseRuntime', () {
    test(
      'idempotencyKey carries the suffix and memoize caches per phase',
      () async {
        final storage = InMemoryTaskStorage();
        final runner = ZfaTaskRunner(storage: storage, ownerId: _owner);
        final seenKeys = <String>[];
        final computations = <int>[];
        late ZfaPhaseRuntime captured;
        final task = _task(
          'memo',
          body: (runtime) async {
            captured = runtime;
            seenKeys.add(runtime.idempotencyKey());
            seenKeys.add(runtime.idempotencyKey('attempt-2'));
            final a = await runtime.memoize<int>(
              key: 'expensive',
              toWire: (v) => <String, Object?>{'v': v},
              fromWire: (w) => w['v']! as int,
              compute: () async {
                computations.add(1);
                return 11;
              },
            );
            final b = await runtime.memoize<int>(
              key: 'expensive',
              toWire: (v) => <String, Object?>{'v': v},
              fromWire: (w) => w['v']! as int,
              compute: () async {
                computations.add(2);
                return 12;
              },
            );
            return Ok<Object?, AppFailure>(a + b);
          },
        );
        final outcome = await runner.runOrResume(task, ZfaContext.root());
        expect(outcome.valueOrNull, 22);
        expect(computations, <int>[1], reason: 'the second read is memoized');
        expect(seenKeys, <String>[
          '${task.taskId}:only',
          '${task.taskId}:only:attempt-2',
        ]);
        expect(captured.taskId, task.taskId);
        expect(captured.phaseName, 'only');
        expect(captured.context.traceId, isNotEmpty);
      },
    );
  });

  group('ZfaDurableUseCase', () {
    test(
      'toUseCase() throws the typed failure across the ZfaUseCase boundary',
      () async {
        final runner = ZfaTaskRunner(
          storage: InMemoryTaskStorage(),
          ownerId: _owner,
        );
        final durable = _FailingDurable(runner);
        final asUseCase = durable.toUseCase();
        final outcome = await asUseCase.call(
          const _Intent('i'),
          ZfaContext.root(),
        );
        expect(outcome.errorOrNull, isA<PolicyDeniedFailure>());
        // And the durable's own call returns the same Err rather than throwing.
        final direct = await durable.call(
          const _Intent('i'),
          ZfaContext.root(),
        );
        expect(direct.errorOrNull, isA<PolicyDeniedFailure>());
      },
    );
  });

  group('ZfaTaskRunner coalescing and resume shape', () {
    // These four pin behaviour the mutation sweep found unasserted: the
    // in-flight queue at both ends, and the status/lease the candidate record
    // carries when a task is resumed rather than started.

    ZfaTaskRecord recordFor(
      ZfaTask<_Intent, int> task, {
      required ZfaTaskStatus status,
      String owner = 'other-owner',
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

    test('a resume from aborting keeps unwinding', () async {
      final storage = _RecordingTaskStorage(InMemoryTaskStorage());
      final clock = ZfaVirtualClock(1000);

      final task = _task(
        'unwinding',
        body: (_) async => const Ok<Object?, AppFailure>(1),
      );
      await storage.upsertTask(recordFor(task, status: ZfaTaskStatus.aborting));

      await ZfaTaskRunner(
        storage: storage,
        ownerId: _owner,
      ).runOrResume(task, ZfaContext.root(clock: clock));

      expect(
        storage.acquired.single.status,
        ZfaTaskStatus.aborting,
        reason:
            'the candidate the lease installs is what the runner unwinds on: '
            'a running candidate re-runs the phases of an aborting task',
      );
      expect(
        (await storage.loadTask(task.taskId))!.status,
        isNot(ZfaTaskStatus.completed),
      );
    });

    test('a resume from compensationFailed keeps unwinding too', () async {
      final storage = _RecordingTaskStorage(InMemoryTaskStorage());
      final clock = ZfaVirtualClock(1000);

      final task = _task(
        'parked',
        body: (_) async => const Ok<Object?, AppFailure>(1),
      );
      await storage.upsertTask(
        recordFor(task, status: ZfaTaskStatus.compensationFailed),
      );

      await ZfaTaskRunner(
        storage: storage,
        ownerId: _owner,
      ).runOrResume(task, ZfaContext.root(clock: clock));

      expect(
        storage.acquired.single.status,
        ZfaTaskStatus.aborting,
        reason:
            'a parked compensation must resume as a reverse sweep, never as '
            'a fresh forward run',
      );
      expect(
        (await storage.loadTask(task.taskId))!.status,
        isNot(ZfaTaskStatus.completed),
      );
    });

    test('the in-flight entry is released when its run finishes', () async {
      final runner = ZfaTaskRunner(
        storage: InMemoryTaskStorage(),
        ownerId: _owner,
      );
      final task = _task(
        'released',
        body: (_) async => const Ok<Object?, AppFailure>(1),
      );

      expect(runner.inFlightTaskCount, 0);
      await runner.runOrResume(task, ZfaContext.root());
      expect(
        runner.inFlightTaskCount,
        0,
        reason: 'a finished run must leave no queue entry behind',
      );
    });

    test('a finished run releases only its own entry', () async {
      final runner = ZfaTaskRunner(
        storage: InMemoryTaskStorage(),
        ownerId: _owner,
      );
      final gate = Completer<void>();
      final started = Completer<void>();
      final task = _task(
        'coalesced',
        body: (_) async {
          if (!started.isCompleted) started.complete();
          await gate.future;
          return const Ok<Object?, AppFailure>(1);
        },
      );

      final first = runner.runOrResume(task, ZfaContext.root());
      await started.future;
      expect(runner.inFlightTaskCount, 1);

      final second = runner.runOrResume(task, ZfaContext.root());
      expect(
        runner.inFlightTaskCount,
        1,
        reason: 'two calls for one taskId share one queue key',
      );

      gate.complete();
      await first;
      expect(
        runner.inFlightTaskCount,
        1,
        reason: 'the finished run must not release the queued run\'s entry',
      );

      await second;
      expect(runner.inFlightTaskCount, 0);
    });
  });

  group('ZfaTaskRunner.drainAndClose', () {
    test('an idle runner drains at once and refuses new work', () async {
      final runner = ZfaTaskRunner(
        storage: InMemoryTaskStorage(),
        ownerId: _owner,
      );
      expect(
        await runner.drainAndClose(const Duration(seconds: 1)),
        ZfaDrainOutcome.drained,
      );
      final refused = await runner.runOrResume(
        _task(
          'closed',
          body: (runtime) async => Result<Object?, AppFailure>.ok(1),
        ),
        ZfaContext.root(),
      );
      expect(refused.isErr, isTrue);
      expect(refused.errorOrNull, isA<PolicyDeniedFailure>());
      expect(refused.errorOrNull!.code, 'task.runner.closed');
    });

    test('a closed runner reports the refusal as a resume outcome', () async {
      final runner = ZfaTaskRunner(
        storage: InMemoryTaskStorage(),
        ownerId: _owner,
      );
      await runner.drainAndClose(const Duration(seconds: 1));
      final record = ZfaTaskRecord.fromTrusted(
        attemptCount: 0,
        createdAtMillis: 0,
        updatedAtMillis: 0,
        taskId: 'closed@v1#{"id":"i"}',
        taskName: 'closed',
        taskVersion: 1,
        status: ZfaTaskStatus.running,
        initialWireInput: <String, Object?>{'id': 'i'},
        ownerId: _owner,
        leaseExpiresAtMillis: 0,
      );

      final outcome = await runner.resumeOne(record, ZfaContext.root());

      expect(outcome.taskId, record.taskId);
      expect(outcome.taskName, record.taskName);
      expect(outcome.status, ZfaTaskStatus.running);
      expect(outcome.result.errorOrNull, isA<PolicyDeniedFailure>());
      expect(outcome.result.errorOrNull!.code, 'task.runner.closed');
    });

    test('waits for an in-flight task before answering drained', () async {
      final release = Completer<void>();
      final runner = ZfaTaskRunner(
        storage: InMemoryTaskStorage(),
        ownerId: _owner,
      );
      final run = runner.runOrResume(
        _task(
          'slow',
          body: (runtime) async {
            await release.future;
            return Result<Object?, AppFailure>.ok(1);
          },
        ),
        ZfaContext.root(),
      );
      await Future<void>.delayed(Duration.zero);
      expect(runner.inFlightTaskCount, 1);

      var drained = false;
      final drain = runner.drainAndClose(const Duration(seconds: 5)).then((
        outcome,
      ) {
        drained = true;
        return outcome;
      });
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(drained, isFalse, reason: 'the in-flight task has not finished');

      release.complete();
      await run;
      expect(await drain, ZfaDrainOutcome.drained);
    });

    test('a task outliving the budget times out', () async {
      final release = Completer<void>();
      final runner = ZfaTaskRunner(
        storage: InMemoryTaskStorage(),
        ownerId: _owner,
      );
      final run = runner.runOrResume(
        _task(
          'very-slow',
          body: (runtime) async {
            await release.future;
            return Result<Object?, AppFailure>.ok(1);
          },
        ),
        ZfaContext.root(),
      );
      await Future<void>.delayed(Duration.zero);
      expect(
        await runner.drainAndClose(const Duration(milliseconds: 10)),
        ZfaDrainOutcome.timedOut,
      );
      release.complete();
      await run;
    });
  });
  group('ZfaTaskRunner connectivity', () {
    late ZfaContext context;

    setUp(() {
      context = ZfaContext.root(clock: ZfaVirtualClock(1));
    });

    test(
      'an offline link pauses runOrResume before a lease is taken',
      () async {
        final storage = InMemoryTaskStorage();
        final connectivity = ZfaConnectivityService(
          initial: ZfaConnectivityState.offline,
        );
        final runner = ZfaTaskRunner(
          storage: storage,
          ownerId: _owner,
          connectivity: connectivity,
        );
        addTearDown(runner.dispose);

        final result = await runner.runOrResume(
          _task('paused', body: (_) async => const Ok(1)),
          context,
        );

        expect(result.isErr, isTrue);
        expect(result.errorOrNull!.code, 'task_runner_paused_offline');
        expect(
          await storage.loadTask('paused@v1#{"id":"i"}'),
          isNull,
          reason: 'a paused drive must not lease or persist the task',
        );
      },
    );

    test(
      'resumeAll pauses to an empty sweep, even without a registry',
      () async {
        final runner = ZfaTaskRunner(
          storage: InMemoryTaskStorage(),
          ownerId: _owner,
          connectivity: ZfaConnectivityService(
            initial: ZfaConnectivityState.captivePortal,
          ),
        );
        addTearDown(runner.dispose);

        expect(await runner.resumeAll(context), isEmpty);
      },
    );

    test('reconnecting re-drives the sweep an offline pause skipped', () async {
      final storage = InMemoryTaskStorage();
      final registry = ZfaTaskRegistry();
      final connectivity = ZfaConnectivityService(
        initial: ZfaConnectivityState.offline,
      );
      final runner = ZfaTaskRunner(
        storage: storage,
        registry: registry,
        ownerId: _owner,
        connectivity: connectivity,
      );
      addTearDown(runner.dispose);
      registry.register<_Intent, int>(
        taskName: 'flushed',
        decodeInitialInput: (wire) => _Intent(wire['id']! as String),
        buildTask: (input) => _task('flushed', body: (_) async => const Ok(7)),
      );
      await storage.upsertTask(
        ZfaTaskRecord.fromTrusted(
          attemptCount: 0,
          createdAtMillis: 0,
          updatedAtMillis: 0,
          taskId: 'flushed@v1#{"id":"i"}',
          taskName: 'flushed',
          taskVersion: 1,
          status: ZfaTaskStatus.running,
          initialWireInput: <String, Object?>{'id': 'i'},
          ownerId: _owner,
          leaseExpiresAtMillis: 0,
        ),
      );

      expect(await runner.resumeAll(context), isEmpty);
      connectivity.update(ZfaConnectivityState.wifi);
      await pumpEventQueue();

      final settled = await storage.loadTask('flushed@v1#{"id":"i"}');
      expect(settled!.status, ZfaTaskStatus.completed);
    });

    test(
      'a transition to another unusable link leaves the paused work waiting',
      () async {
        // The flush is armed for the RECONNECTION. Offline -> captivePortal is
        // still unusable, so a listener that flushes on "previous is offline OR
        // next is online" would drive work the link cannot carry.
        final storage = InMemoryTaskStorage();
        final registry = ZfaTaskRegistry();
        final connectivity = ZfaConnectivityService(
          initial: ZfaConnectivityState.offline,
        );
        final runner = ZfaTaskRunner(
          storage: storage,
          registry: registry,
          ownerId: _owner,
          connectivity: connectivity,
        );
        addTearDown(runner.dispose);
        registry.register<_Intent, int>(
          taskName: 'still-paused',
          decodeInitialInput: (wire) => _Intent(wire['id']! as String),
          buildTask: (input) =>
              _task('still-paused', body: (_) async => const Ok(1)),
        );
        const taskId = 'still-paused@v1#{"id":"i"}';
        await storage.upsertTask(
          ZfaTaskRecord.fromTrusted(
            attemptCount: 0,
            createdAtMillis: 0,
            updatedAtMillis: 0,
            taskId: taskId,
            taskName: 'still-paused',
            taskVersion: 1,
            status: ZfaTaskStatus.waiting,
            initialWireInput: <String, Object?>{'id': 'i'},
            ownerId: _owner,
            leaseExpiresAtMillis: 0,
            nextAttemptAtMillis: 0,
          ),
        );

        expect(await runner.resumeAll(context), isEmpty);

        connectivity.update(ZfaConnectivityState.captivePortal);
        await pumpEventQueue();

        expect(
          (await storage.loadTask(taskId))!.status,
          ZfaTaskStatus.waiting,
          reason: 'an unusable link must not flush the paused sweep',
        );
      },
    );

    test(
      'resumeDue pauses while offline and flushes on reconnection',
      () async {
        final storage = InMemoryTaskStorage();
        final registry = ZfaTaskRegistry();
        final connectivity = ZfaConnectivityService(
          initial: ZfaConnectivityState.offline,
        );
        final runner = ZfaTaskRunner(
          storage: storage,
          registry: registry,
          ownerId: _owner,
          connectivity: connectivity,
        );
        addTearDown(runner.dispose);
        registry.register<_Intent, int>(
          taskName: 'due',
          decodeInitialInput: (wire) => _Intent(wire['id']! as String),
          buildTask: (input) => _task('due', body: (_) async => const Ok(7)),
        );
        const taskId = 'due@v1#{"id":"i"}';
        await storage.upsertTask(
          ZfaTaskRecord.fromTrusted(
            attemptCount: 0,
            createdAtMillis: 0,
            updatedAtMillis: 0,
            taskId: taskId,
            taskName: 'due',
            taskVersion: 1,
            status: ZfaTaskStatus.waiting,
            initialWireInput: <String, Object?>{'id': 'i'},
            ownerId: _owner,
            leaseExpiresAtMillis: 0,
            nextAttemptAtMillis: 0,
          ),
        );

        expect(await runner.resumeDue(context), isEmpty);
        expect(
          (await storage.loadTask(taskId))!.status,
          ZfaTaskStatus.waiting,
          reason: 'nothing may be driven while the link is unusable',
        );

        connectivity.update(ZfaConnectivityState.wifi);
        await pumpEventQueue();

        expect(
          (await storage.loadTask(taskId))!.status,
          ZfaTaskStatus.completed,
        );
      },
    );

    test('reconnecting re-drives every run an offline pause queued', () async {
      final storage = InMemoryTaskStorage();
      final connectivity = ZfaConnectivityService(
        initial: ZfaConnectivityState.offline,
      );
      final runner = ZfaTaskRunner(
        storage: storage,
        ownerId: _owner,
        connectivity: connectivity,
      );
      addTearDown(runner.dispose);

      final first = await runner.runOrResume(
        _task('first', body: (_) async => const Ok(1)),
        context,
      );
      final second = await runner.runOrResume(
        _task('second', body: (_) async => const Ok(2)),
        context,
      );
      expect(first.isErr, isTrue);
      expect(second.isErr, isTrue);

      connectivity.update(ZfaConnectivityState.wifi);
      await pumpEventQueue();

      final settledFirst = await storage.loadTask('first@v1#{"id":"i"}');
      expect(
        settledFirst,
        isNotNull,
        reason: 'the second pause must not overwrite the first run',
      );
      expect(settledFirst!.status, ZfaTaskStatus.completed);
      final settledSecond = await storage.loadTask('second@v1#{"id":"i"}');
      expect(settledSecond, isNotNull);
      expect(settledSecond!.status, ZfaTaskStatus.completed);
    });

    test('reconnecting re-drives one paused runOrResume', () async {
      final storage = InMemoryTaskStorage();
      final connectivity = ZfaConnectivityService(
        initial: ZfaConnectivityState.offline,
      );
      final runner = ZfaTaskRunner(
        storage: storage,
        ownerId: _owner,
        connectivity: connectivity,
      );
      addTearDown(runner.dispose);

      final paused = await runner.runOrResume(
        _task('single', body: (_) async => const Ok(3)),
        context,
      );
      expect(paused.isErr, isTrue);

      connectivity.update(ZfaConnectivityState.wifi);
      await pumpEventQueue();

      final settled = await storage.loadTask('single@v1#{"id":"i"}');
      expect(settled!.status, ZfaTaskStatus.completed);
    });

    test('dispose drops the reconnection flush', () async {
      final storage = InMemoryTaskStorage();
      final registry = ZfaTaskRegistry();
      final connectivity = ZfaConnectivityService(
        initial: ZfaConnectivityState.offline,
      );
      final runner = ZfaTaskRunner(
        storage: storage,
        registry: registry,
        ownerId: _owner,
        connectivity: connectivity,
      );
      registry.register<_Intent, int>(
        taskName: 'never',
        decodeInitialInput: (wire) => _Intent(wire['id']! as String),
        buildTask: (input) => _task('never', body: (_) async => const Ok(7)),
      );
      await storage.upsertTask(
        ZfaTaskRecord.fromTrusted(
          attemptCount: 0,
          createdAtMillis: 0,
          updatedAtMillis: 0,
          taskId: 'never@v1#{"id":"i"}',
          taskName: 'never',
          taskVersion: 1,
          status: ZfaTaskStatus.running,
          initialWireInput: <String, Object?>{'id': 'i'},
          ownerId: _owner,
          leaseExpiresAtMillis: 0,
        ),
      );

      expect(await runner.resumeAll(context), isEmpty);
      expect(runner.pausedFlushCount, 1);
      runner.dispose();
      expect(runner.pausedFlushCount, 0);
      connectivity.update(ZfaConnectivityState.wifi);
      await pumpEventQueue();

      final settled = await storage.loadTask('never@v1#{"id":"i"}');
      expect(settled!.status, ZfaTaskStatus.running);
    });
  });

  group('ZfaTaskRunner codec boundaries', () {
    test(
      'a throwing encodeOutput settles the phase as a typed failure',
      () async {
        final storage = InMemoryTaskStorage();
        final runner = ZfaTaskRunner(storage: storage, ownerId: _owner);
        final task = _task(
          'encode-output-throws',
          body: (_) async => const Ok(5),
          encodeOutput: (_) => throw StateError('encodeOutput exploded'),
        );

        final outcome = await runner.runOrResume(task, ZfaContext.root());

        final failure = outcome.errorOrNull!;
        expect(failure, isA<UnexpectedFailure>());
        expect(failure.message, contains('encodeOutput'));
        expect(failure.message, contains('encodeOutput exploded'));
        expect(
          (await storage.loadTask(task.taskId))!.status,
          ZfaTaskStatus.failed,
        );
      },
    );

    test(
      'an encodeOutput that throws an AppFailure keeps its variant',
      () async {
        final storage = InMemoryTaskStorage();
        final runner = ZfaTaskRunner(storage: storage, ownerId: _owner);
        final task = _task(
          'encode-output-typed',
          body: (_) async => const Ok(5),
          encodeOutput: (_) => throw AppFailure.timeout(message: 'codec slow'),
        );

        final outcome = await runner.runOrResume(task, ZfaContext.root());

        final failure = outcome.errorOrNull!;
        expect(failure, isA<TimeoutFailure>());
        expect(failure.message, 'codec slow');
        expect(
          (await storage.loadTask(task.taskId))!.status,
          ZfaTaskStatus.failed,
          reason:
              'the runner default is noRetry, so the typed failure settles '
              'the task instead of parking it',
        );
      },
    );

    test(
      'a throwing decodeFinalOutput returns a typed StorageFailure',
      () async {
        final runner = ZfaTaskRunner(
          storage: InMemoryTaskStorage(),
          ownerId: _owner,
        );
        final task = _task(
          'decode-final-throws',
          body: (_) async => const Ok(5),
          decodeFinalOutput: (_) =>
              throw StateError('decodeFinalOutput exploded'),
        );

        final outcome = await runner.runOrResume(task, ZfaContext.root());

        final failure = outcome.errorOrNull!;
        expect(failure, isA<StorageFailure>());
        expect(failure.code, 'corrupt_task_output');
        expect(failure.isRetryable, isFalse);
        expect(failure.message, contains('decodeFinalOutput exploded'));
      },
    );

    test('a completed zero-phase task with a throwing decodeFinalOutput '
        'reports it as StorageFailure', () async {
      final storage = InMemoryTaskStorage();
      final runner = ZfaTaskRunner(storage: storage, ownerId: _owner);
      final task = ZfaTask<_Intent, int>(
        name: 'done-bad-decode',
        version: 1,
        input: const _Intent('i'),
        extractIdentity: (intent) => <String, Object?>{'id': intent.id},
        encodeInitialInput: (_) => const <String, Object?>{'n': 42},
        decodeFinalOutput: (_) => throw StateError('replay decode exploded'),
        phases: const <ZfaTaskPhase<Object?, Object?>>[],
      );
      await storage.upsertTask(
        ZfaTaskRecord.fromTrusted(
          attemptCount: 0,
          createdAtMillis: 0,
          updatedAtMillis: 0,
          taskId: task.taskId,
          taskName: 'done-bad-decode',
          taskVersion: 1,
          status: ZfaTaskStatus.completed,
          initialWireInput: const <String, Object?>{'n': 42},
          ownerId: _owner,
          leaseExpiresAtMillis: 0,
        ),
      );

      final outcome = await runner.runOrResume(task, ZfaContext.root());

      final failure = outcome.errorOrNull!;
      expect(failure, isA<StorageFailure>());
      expect(failure.code, 'corrupt_task_output');
      expect(failure.message, contains('replay decode exploded'));
    });

    test('a completed task with a committed checkpoint reports a throwing '
        'decodeFinalOutput as StorageFailure', () async {
      final storage = InMemoryTaskStorage();
      final runner = ZfaTaskRunner(storage: storage, ownerId: _owner);
      final task = _task(
        'done-bad-decode-cp',
        body: (_) async => const Ok(5),
        decodeFinalOutput: (_) =>
            throw StateError('checkpoint decode exploded'),
      );
      await storage.upsertTask(
        ZfaTaskRecord.fromTrusted(
          attemptCount: 0,
          createdAtMillis: 0,
          updatedAtMillis: 0,
          taskId: task.taskId,
          taskName: 'done-bad-decode-cp',
          taskVersion: 1,
          status: ZfaTaskStatus.completed,
          initialWireInput: task.encodeInitialInput(task.input),
          ownerId: _owner,
          leaseExpiresAtMillis: 0,
        ),
      );
      await storage.saveCheckpoint(
        ZfaTaskCheckpoint.fromTrusted(
          taskId: task.taskId,
          taskName: 'done-bad-decode-cp',
          taskVersion: 1,
          phaseName: 'only',
          phaseIndex: 0,
          status: ZfaCheckpointStatus.committed,
          wireInput: const <String, Object?>{'n': 0},
          wireOutput: const <String, Object?>{'n': 5},
        ),
        ownerId: _owner,
      );

      final outcome = await runner.runOrResume(task, ZfaContext.root());

      final failure = outcome.errorOrNull!;
      expect(failure, isA<StorageFailure>());
      expect(failure.code, 'corrupt_task_output');
      expect(failure.message, contains('checkpoint decode exploded'));
    });
  });

  group('ZfaTaskRunner paused-flush bounds', () {
    ZfaContext freshContext() => ZfaContext.root(clock: ZfaVirtualClock(1));

    test('the constructor bounds paused drives at 1024 by default', () {
      final runner = ZfaTaskRunner(
        storage: InMemoryTaskStorage(),
        ownerId: _owner,
      );
      expect(runner.maxPausedFlushes, 1024);
    });

    test('the constructor rejects a non-positive paused-flush bound', () {
      ZfaTaskRunner runner(int bound) => ZfaTaskRunner(
        storage: InMemoryTaskStorage(),
        ownerId: _owner,
        maxPausedFlushes: bound,
      );

      expect(() => runner(0), throwsA(isA<AssertionError>()));
      expect(() => runner(-1), throwsA(isA<AssertionError>()));
      expect(runner(1).maxPausedFlushes, 1);
    });

    test('repeated offline runOrResume drives deduplicate by taskId', () async {
      final storage = InMemoryTaskStorage();
      final connectivity = ZfaConnectivityService(
        initial: ZfaConnectivityState.offline,
      );
      final runner = ZfaTaskRunner(
        storage: storage,
        ownerId: _owner,
        connectivity: connectivity,
      );
      addTearDown(runner.dispose);
      final context = freshContext();
      var runs = 0;
      final task = _task(
        'deduplicated',
        body: (_) async {
          runs++;
          return const Ok(1);
        },
      );

      for (var i = 0; i < 3; i++) {
        final paused = await runner.runOrResume(task, context);
        expect(paused.errorOrNull!.code, 'task_runner_paused_offline');
      }
      expect(runner.pausedFlushCount, 1);

      connectivity.update(ZfaConnectivityState.wifi);
      await pumpEventQueue();

      expect(runs, 1, reason: 'one re-drive per taskId, not one per pause');
      expect(
        (await storage.loadTask(task.taskId))!.status,
        ZfaTaskStatus.completed,
      );
      expect(runner.pausedFlushCount, 0);
    });

    test('the paused map is capped, evicting the oldest drive', () async {
      final connectivity = ZfaConnectivityService(
        initial: ZfaConnectivityState.offline,
      );
      final runner = ZfaTaskRunner(
        storage: InMemoryTaskStorage(),
        ownerId: _owner,
        connectivity: connectivity,
        maxPausedFlushes: 2,
      );
      addTearDown(runner.dispose);
      final context = freshContext();
      final driven = <String>[];
      ZfaTask<_Intent, int> named(String name) => _task(
        name,
        body: (_) async {
          driven.add(name);
          return const Ok(1);
        },
      );

      for (final name in <String>['first', 'second', 'third']) {
        await runner.runOrResume(named(name), context);
      }
      expect(
        runner.pausedFlushCount,
        2,
        reason: 'the oldest drive is evicted on overflow',
      );

      connectivity.update(ZfaConnectivityState.wifi);
      await pumpEventQueue();

      expect(driven, unorderedEquals(<String>['second', 'third']));
    });

    test('a paused drive whose context is cancelled is skipped on '
        'reconnect', () async {
      final storage = InMemoryTaskStorage();
      final connectivity = ZfaConnectivityService(
        initial: ZfaConnectivityState.offline,
      );
      final runner = ZfaTaskRunner(
        storage: storage,
        ownerId: _owner,
        connectivity: connectivity,
      );
      addTearDown(runner.dispose);
      final token = CancellationToken();
      final cancelledContext = ZfaContext.root(cancellation: token);
      final liveContext = freshContext();

      await runner.runOrResume(
        _task('cancelled-drive', body: (_) async => const Ok(1)),
        cancelledContext,
      );
      await runner.runOrResume(
        _task('live-drive', body: (_) async => const Ok(1)),
        liveContext,
      );
      token.cancel('operator stopped it');

      connectivity.update(ZfaConnectivityState.wifi);
      await pumpEventQueue();

      expect(
        await storage.loadTask('cancelled-drive@v1#{"id":"i"}'),
        isNull,
        reason: 'a cancelled context is never re-driven',
      );
      expect(
        (await storage.loadTask('live-drive@v1#{"id":"i"}'))!.status,
        ZfaTaskStatus.completed,
        reason: 'one cancelled drive must not stop the rest',
      );
    });

    test(
      'offline recovery sweeps coalesce into one paused flush each',
      () async {
        final connectivity = ZfaConnectivityService(
          initial: ZfaConnectivityState.offline,
        );
        final runner = ZfaTaskRunner(
          storage: InMemoryTaskStorage(),
          registry: ZfaTaskRegistry(),
          ownerId: _owner,
          connectivity: connectivity,
        );
        addTearDown(runner.dispose);
        final context = freshContext();

        expect(await runner.resumeAll(context), isEmpty);
        expect(await runner.resumeAll(context), isEmpty);
        expect(await runner.resumeDue(context), isEmpty);
        expect(await runner.resumeDue(context), isEmpty);

        expect(
          runner.pausedFlushCount,
          2,
          reason: 'one flush for every resumeAll, one for every resumeDue',
        );
      },
    );

    test('drainAndClose clears the paused drives', () async {
      final connectivity = ZfaConnectivityService(
        initial: ZfaConnectivityState.offline,
      );
      final runner = ZfaTaskRunner(
        storage: InMemoryTaskStorage(),
        ownerId: _owner,
        connectivity: connectivity,
      );
      addTearDown(runner.dispose);
      await runner.runOrResume(
        _task('drained', body: (_) async => const Ok(1)),
        freshContext(),
      );
      expect(runner.pausedFlushCount, 1);

      await runner.drainAndClose(const Duration(seconds: 1));

      expect(runner.pausedFlushCount, 0);
    });
  });
}

final class _FailingDurable extends ZfaDurableUseCase<_Intent, int> {
  _FailingDurable(super.runner);

  @override
  ZfaTask<_Intent, int> buildTask(_Intent input) => _task(
    'failing',
    body: (_) async => throw AppFailure.policyDenied(message: 'denied'),
  );
}

/// Delegates to [inner], recording every candidate [tryAcquire] is handed.
///
/// The candidate is otherwise invisible: the runner decides what to unwind on
/// from the pre-acquisition record, and the stored record is overwritten by
/// the reverse sweep, so an assertion on the outcome cannot tell a correct
/// candidate from a wrong one.
final class _RecordingTaskStorage implements ZfaTaskStorage {
  _RecordingTaskStorage(this.inner);

  final ZfaTaskStorage inner;

  @override
  Future<List<ZfaTaskRecord>> listDueTasks(int nowMillis) =>
      inner.listDueTasks(nowMillis);

  @override
  Future<bool> recordAttempt({
    required String taskId,
    required String ownerId,
    required int attemptCount,
    required int? nextAttemptAtMillis,
    required Map<String, Object?> lastFailure,
    required int updatedAtMillis,
  }) => inner.recordAttempt(
    taskId: taskId,
    ownerId: ownerId,
    attemptCount: attemptCount,
    nextAttemptAtMillis: nextAttemptAtMillis,
    lastFailure: lastFailure,
    updatedAtMillis: updatedAtMillis,
  );
  final List<ZfaTaskRecord> acquired = <ZfaTaskRecord>[];

  @override
  Future<bool> tryAcquire(ZfaTaskRecord candidate, {required int nowMillis}) {
    acquired.add(candidate);
    return inner.tryAcquire(candidate, nowMillis: nowMillis);
  }

  @override
  Future<void> upsertTask(ZfaTaskRecord record) => inner.upsertTask(record);

  @override
  Future<ZfaTaskRecord?> loadTask(String taskId) => inner.loadTask(taskId);

  @override
  Future<bool> renewLease({
    required String taskId,
    required String ownerId,
    required int newLeaseExpiresAtMillis,
  }) => inner.renewLease(
    taskId: taskId,
    ownerId: ownerId,
    newLeaseExpiresAtMillis: newLeaseExpiresAtMillis,
  );

  @override
  Future<bool> updateTaskStatus(
    String taskId,
    ZfaTaskStatus status, {
    required String ownerId,
  }) => inner.updateTaskStatus(taskId, status, ownerId: ownerId);

  @override
  Future<List<ZfaTaskRecord>> listIncompleteTasks() =>
      inner.listIncompleteTasks();

  @override
  Future<bool> saveCheckpoint(
    ZfaTaskCheckpoint checkpoint, {
    required String ownerId,
  }) => inner.saveCheckpoint(checkpoint, ownerId: ownerId);

  @override
  Future<List<ZfaTaskCheckpoint>> loadCheckpoints(String taskId) =>
      inner.loadCheckpoints(taskId);

  @override
  Future<void> compactCompletedBefore(int maxRetainedCompleted) =>
      inner.compactCompletedBefore(maxRetainedCompleted);
}
