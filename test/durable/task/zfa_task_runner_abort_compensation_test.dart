import 'package:test/test.dart';

import 'package:zuraffa_core/runtime.dart';
import 'package:zuraffa_core/durable.dart';
import 'package:zorphy_annotation/zorphy_annotation.dart';

import '../../support/zorphy_polymorphic_doubles.dart';

const String _owner = 'abort-compensation-owner';

final class _Intent
    with ZorphyPolymorphicDoubles, ZorphyIntentDoubles
    implements ZorphyIntentBase {
  const _Intent(this.id);

  final String id;
}

/// A two-phase task: A commits and compensates, B either aborts during
/// execution or while encoding its output. Pins the compensation folds on the
/// abort path (`ZfaTaskRunner`'s `_compensateReverse` branch that reports the
/// compensation failure itself — `zfa_task_runner.dart:423-427` and `:471-475`).
ZfaTask<_Intent, int> _abortCompensatingTask({
  required bool abortDuringExecute,
  required bool abortDuringEncode,
  required Future<Result<void, AppFailure>> Function(Object? output) compensate,
}) {
  Future<Result<Object?, AppFailure>> ok(Object? v) async =>
      Ok<Object?, AppFailure>(v);
  return ZfaTask<_Intent, int>(
    name: 'abort-compensating',
    version: 1,
    input: const _Intent('i'),
    extractIdentity: (intent) => <String, Object?>{'id': intent.id},
    encodeInitialInput: (intent) => <String, Object?>{'n': 0, 'id': intent.id},
    decodeFinalOutput: (wire) => wire['n']! as int,
    phases: <ZfaTaskPhase<Object?, Object?>>[
      ZfaTaskPhase<Object?, Object?>(
        name: 'A',
        decodeInput: (wire) => wire['n'],
        encodeInput: (input) => <String, Object?>{'n': input},
        decodeOutput: (wire) => wire['n'],
        encodeOutput: (output) => <String, Object?>{'n': output},
        execute: (input, runtime) async => ok(1),
        compensate: (output, runtime) => compensate(output),
      ),
      ZfaTaskPhase<Object?, Object?>(
        name: 'B',
        decodeInput: (wire) => wire['n'],
        encodeInput: (input) => <String, Object?>{'n': input},
        decodeOutput: (wire) => wire['n'],
        encodeOutput: (output) {
          if (abortDuringEncode) {
            throw ZfaContextAbortedException(
              AppFailure.cancelled(message: 'encode boom'),
            );
          }
          return <String, Object?>{'n': output};
        },
        execute: (input, runtime) async {
          if (abortDuringExecute) {
            throw ZfaContextAbortedException(
              AppFailure.cancelled(message: 'execute boom'),
            );
          }
          return ok(2);
        },
      ),
    ],
  );
}

void main() {
  group('ZfaTaskRunner compensation on abort (#847)', () {
    test('an execute abort with a succeeding compensation reports the abort '
        '(fold branch 1)', () async {
      final runner = ZfaTaskRunner(
        storage: InMemoryTaskStorage(),
        ownerId: _owner,
      );
      final task = _abortCompensatingTask(
        abortDuringExecute: true,
        abortDuringEncode: false,
        compensate: (output) async => const Ok<void, AppFailure>(null),
      );
      final outcome = await runner.runOrResume(task, ZfaContext.root());
      expect(outcome.isErr, isTrue);
      expect(
        outcome.errorOrNull,
        isA<CancelledFailure>(),
        reason: 'the successful compensation must not replace the abort',
      );
    });

    test(
      'an execute abort with a failing compensation reports the compensation '
      'failure (fold branch 2)',
      () async {
        final runner = ZfaTaskRunner(
          storage: InMemoryTaskStorage(),
          ownerId: _owner,
        );
        final task = _abortCompensatingTask(
          abortDuringExecute: true,
          abortDuringEncode: false,
          compensate: (output) async => const Err<void, AppFailure>(
            NetworkFailure.fromTrusted(
              message: 'refund failed',
              isRetryable: true,
            ),
          ),
        );
        final outcome = await runner.runOrResume(task, ZfaContext.root());
        expect(outcome.isErr, isTrue);
        expect(
          outcome.errorOrNull,
          isA<CompositeAbortFailure>(),
          reason: 'the compensation failure is reported through the composite',
        );
        expect(
          (outcome.errorOrNull! as CompositeAbortFailure).failures.single,
          isA<NetworkFailure>(),
        );
      },
    );

    test('an encode abort with a succeeding compensation reports the abort '
        '(encode fold branch 1)', () async {
      final runner = ZfaTaskRunner(
        storage: InMemoryTaskStorage(),
        ownerId: _owner,
      );
      final task = _abortCompensatingTask(
        abortDuringExecute: false,
        abortDuringEncode: true,
        compensate: (output) async => const Ok<void, AppFailure>(null),
      );
      final outcome = await runner.runOrResume(task, ZfaContext.root());
      expect(outcome.isErr, isTrue);
      expect(outcome.errorOrNull, isA<CancelledFailure>());
    });

    test('an encode abort with a failing compensation reports the compensation '
        'failure (encode fold branch 2)', () async {
      final runner = ZfaTaskRunner(
        storage: InMemoryTaskStorage(),
        ownerId: _owner,
      );
      final task = _abortCompensatingTask(
        abortDuringExecute: false,
        abortDuringEncode: true,
        compensate: (output) async => const Err<void, AppFailure>(
          NetworkFailure.fromTrusted(
            message: 'encode refund failed',
            isRetryable: true,
          ),
        ),
      );
      final outcome = await runner.runOrResume(task, ZfaContext.root());
      expect(outcome.isErr, isTrue);
      expect(
        outcome.errorOrNull,
        isA<CompositeAbortFailure>(),
        reason: 'the compensation failure is reported through the composite',
      );
      expect(
        (outcome.errorOrNull! as CompositeAbortFailure).failures.single,
        isA<NetworkFailure>(),
      );
    });
  });
}
