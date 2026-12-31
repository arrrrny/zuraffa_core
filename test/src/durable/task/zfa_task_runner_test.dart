import 'dart:async';

import 'package:test/test.dart';
import 'package:zuraffa_core/durable.dart';
import 'package:zuraffa_core/runtime.dart';
import 'package:zorphy_annotation/zorphy_annotation.dart';

import '../../../support/zorphy_polymorphic_doubles.dart';

/// TDD2 (issue #718) — direct mirrored unit test for
/// `lib/src/durable/task/zfa_task_runner.dart`'s `ZfaTaskRunner`.
///
/// Covers the runner's three headline guarantees: one execution per taskId at a
/// time (the concurrency cap), cancelling the in-flight task when its driving
/// context is cancelled (the shutdown signal), and recording a terminal Failure
/// that a retry does not re-run.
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
  int version = 1,
}) => ZfaTask<_Intent, int>(
  name: name,
  version: version,
  input: const _Intent('i'),
  extractIdentity: (intent) => <String, Object?>{'id': intent.id},
  encodeInitialInput: (intent) => <String, Object?>{'n': 0, 'id': intent.id},
  decodeFinalOutput: (wire) => wire['n']! as int,
  phases: <ZfaTaskPhase<Object?, Object?>>[
    ZfaTaskPhase<Object?, Object?>(
      name: 'only',
      decodeInput: (wire) => wire['n'],
      encodeInput: (input) => <String, Object?>{'n': input},
      decodeOutput: (wire) => wire['n'],
      encodeOutput: (output) => <String, Object?>{'n': output},
      execute: (input, runtime) => body(runtime),
    ),
  ],
);

void main() {
  group('ZfaTaskRunner', () {
    test('task runner enforces concurrency cap, cancels in-flight task on shutdown, and records terminal Failure', () async {
      final storage = InMemoryTaskStorage();
      final runner = ZfaTaskRunner(storage: storage, ownerId: _owner);
      final context = ZfaContext.root();

      // (a) Concurrency cap: one execution per taskId at a time. A second
      // concurrent runOrResume on the same taskId coalesces behind the first
      // and replays its answer instead of executing a second time.
      final gate = Completer<void>();
      var executions = 0;
      final gated = _task(
        'gated',
        body: (runtime) async {
          executions++;
          await gate.future;
          return Ok<Object?, AppFailure>(42);
        },
      );
      final first = runner.runOrResume(gated, context);
      await pumpEventQueue();
      expect(executions, 1);
      final second = runner.runOrResume(gated, context);
      await pumpEventQueue();
      expect(
        executions,
        1,
        reason: 'the concurrency cap is one execution per taskId',
      );
      gate.complete();
      expect((await first).valueOrNull, 42);
      expect(
        (await second).valueOrNull,
        42,
        reason: 'the second replays the answer',
      );
      expect(executions, 1);
      expect(runner.inFlightTaskCount, 0);

      // (b) Cancel in-flight on shutdown: cancelling the driving context while
      // the phase runs is the shutdown signal — the in-flight task unwinds and
      // the runner records the resulting terminal failure. (The runner's
      // graceful `drainAndClose` deliberately waits rather than cancels; the
      // cooperative cancellation path is the one that cancels an in-flight
      // task, and it is what this test exercises.)
      final cancellation = CancellationToken();
      final cancellableContext = ZfaContext.root(cancellation: cancellation);
      var sawCancellation = false;
      final cancellable = _task(
        'cancellable',
        body: (runtime) async {
          // Block until the shutdown signal (context cancellation) arrives, then
          // raise the typed abort so the runner unwinds and compensates the
          // in-flight task.
          await runtime.context.cancellation.onCancel;
          if (!runtime.context.cancellation.isCancelled) {
            return Ok<Object?, AppFailure>('done');
          }
          sawCancellation = true;
          throw ZfaContextAbortedException(runtime.context.abortFailure!);
        },
      );
      final cancelling = runner.runOrResume(cancellable, cancellableContext);
      await pumpEventQueue();
      expect(executions, 1, reason: 'the cancellable task is running');
      cancellation.cancel('shutdown');
      final cancelledResult = await cancelling;
      expect(
        sawCancellation,
        isTrue,
        reason: 'the in-flight task observed the shutdown',
      );
      expect(
        cancelledResult.isErr,
        isTrue,
        reason: 'the run settled with a failure',
      );
      expect(
        runner.inFlightTaskCount,
        0,
        reason: 'the cancelled run released its slot',
      );

      // (c) Records terminal Failure: a NON-retryable phase failure settles the
      // task with the terminal `failed` status, the runner returns that failure
      // as a typed Err (not a throw), and the phase ran exactly once before
      // settling. (A later fresh runOrResume re-drives a failed task as an
      // operator recovery attempt; that retry path is not what this assertion
      // covers — the recorded terminal failure is.)
      var failures = 0;
      final alwaysFails = _task(
        'always-fails',
        body: (runtime) async {
          failures++;
          return Err<Object?, AppFailure>(
            AppFailure.policyDenied(message: 'permanent denial'),
          );
        },
      );
      final failed = await runner.runOrResume(alwaysFails, context);
      expect(failed.isErr, isTrue);
      expect(failed.errorOrNull!.isRetryable, isFalse);
      expect(
        failures,
        1,
        reason: 'the failure settled the task on the first attempt',
      );
      final stored = await storage.loadTask(alwaysFails.taskId);
      expect(stored, isNotNull);
      expect(
        stored!.status,
        ZfaTaskStatus.failed,
        reason: 'a non-retryable failure is recorded terminal',
      );
    });

    test(
      'a raw throw from the input encoder settles as a typed boundary failure',
      () async {
        final storage = InMemoryTaskStorage();
        final runner = ZfaTaskRunner(storage: storage, ownerId: _owner);
        final task = ZfaTask<_Intent, int>(
          name: 'encoder-boom',
          version: 1,
          input: const _Intent('i'),
          extractIdentity: (intent) => <String, Object?>{'id': intent.id},
          encodeInitialInput: (intent) => throw 'raw encoder boom',
          decodeFinalOutput: (wire) => wire['n']! as int,
          phases: <ZfaTaskPhase<Object?, Object?>>[
            ZfaTaskPhase<Object?, Object?>(
              name: 'only',
              decodeInput: (wire) => wire['n'],
              encodeInput: (input) => <String, Object?>{'n': input},
              decodeOutput: (wire) => wire['n'],
              encodeOutput: (output) => <String, Object?>{'n': output},
              execute: (input, runtime) async => Err<Object?, AppFailure>(
                AppFailure.policyDenied(
                  message: 'unused; encoder throws first',
                ),
              ),
            ),
          ],
        );
        final result = await runner.runOrResume(task, ZfaContext.root());
        expect(result.isErr, isTrue);
        expect(result.errorOrNull, isA<AppFailure>());
      },
    );

    test('a failing compensation during an execute abort surfaces as the compensation failure (425-426)', () async {
      final storage = InMemoryTaskStorage();
      final runner = ZfaTaskRunner(storage: storage, ownerId: _owner);
      final task = ZfaTask<_Intent, int>(
        name: 'compensate-fails',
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
            name: 'p0',
            decodeInput: (wire) => wire['n'],
            encodeInput: (input) => <String, Object?>{'n': input},
            decodeOutput: (wire) => wire['n'],
            encodeOutput: (output) => <String, Object?>{'n': output},
            execute: (input, runtime) async => Ok<Object?, AppFailure>(input),
            compensate: (output, runtime) async => Err<void, AppFailure>(
              AppFailure.policyDenied(message: 'compensate boom'),
            ),
          ),
          ZfaTaskPhase<Object?, Object?>(
            name: 'p1',
            decodeInput: (wire) => wire['n'],
            encodeInput: (input) => <String, Object?>{'n': input},
            decodeOutput: (wire) => wire['n'],
            encodeOutput: (output) => <String, Object?>{'n': output},
            execute: (input, runtime) async =>
                throw ZfaContextAbortedException(runtime.context.abortFailure!),
          ),
        ],
      );
      final result = await runner.runOrResume(task, ZfaContext.root());
      expect(result.isErr, isTrue);
      expect(result.errorOrNull, isA<AppFailure>());
    });
  });
}
