import 'package:test/test.dart';

import 'package:zuraffa_core/durable.dart';
import 'package:zuraffa_core/runtime.dart';

/// The owner these fixtures lease their tasks as.
const String _owner = 'runner-owner';

/// `ZfaTaskPhase.typed<T>` (issue #216): one codec pair for a phase whose
/// input and output are the same archetype [T], so generated phases carry zero
/// hand-written wire plumbing.
///
/// The contract is that [T]'s wire shape is symmetric (`fromWire` inverts
/// `toWire`): the single decoder serves the committed output a compensation
/// reads, and the single encoder serves the pending input it records.
void main() {
  group('ZfaTaskPhase.typed', () {
    test('derives every wire callback from one decoder and one encoder', () {
      final phase = ZfaTaskPhase.typed<int>(
        name: 'double',
        decodeInput: (wire) => wire['n']! as int,
        encodeOutput: (output) => <String, Object?>{'n': output},
        execute: (input, runtime) async =>
            Result<int, AppFailure>.ok(input * 2),
        compensate: (committed, runtime) async =>
            const Result<void, AppFailure>.ok(null),
        compensatePending: (pending, runtime) async =>
            const Result<void, AppFailure>.ok(null),
      );

      expect(phase.name, 'double');
      expect(phase.decodeInput(<String, Object?>{'n': 3}), 3);
      expect(phase.decodeOutput(<String, Object?>{'n': 5}), 5);
      expect(phase.encodeInput(4), <String, Object?>{'n': 4});
      expect(phase.encodeOutput(6), <String, Object?>{'n': 6});
      expect(phase.compensate, isNotNull);
      expect(phase.compensatePending, isNotNull);
    });

    test('omits compensations a declaration does not name', () {
      final phase = ZfaTaskPhase.typed<int>(
        name: 'plain',
        decodeInput: (wire) => wire['n']! as int,
        encodeOutput: (output) => <String, Object?>{'n': output},
        execute: (input, runtime) async => Result<int, AppFailure>.ok(input),
      );
      expect(phase.compensate, isNull);
      expect(phase.compensatePending, isNull);
    });

    test('runs and compensates as a full phase inside a task', () async {
      final storage = InMemoryTaskStorage();
      final runner = ZfaTaskRunner(storage: storage, ownerId: _owner);
      final log = <String>[];

      final task = ZfaTask<int, int>(
        name: 'TypedFactory',
        version: 1,
        input: 2,
        extractIdentity: (input) => <String, Object?>{'i': input},
        encodeInitialInput: (input) => <String, Object?>{'n': input},
        decodeFinalOutput: (wire) => wire['n']! as int,
        phases: <ZfaTaskPhase<Object?, Object?>>[
          ZfaTaskPhase.typed<int>(
            name: 'commit',
            decodeInput: (wire) => wire['n']! as int,
            encodeOutput: (output) => <String, Object?>{'n': output},
            execute: (input, runtime) async =>
                Result<int, AppFailure>.ok(input * 10),
            compensate: (committed, runtime) async {
              log.add('compensate:$committed');
              return const Result<void, AppFailure>.ok(null);
            },
          ),
          ZfaTaskPhase.typed<int>(
            name: 'fail',
            decodeInput: (wire) => wire['n']! as int,
            encodeOutput: (output) => <String, Object?>{'n': output},
            execute: (input, runtime) async => Result<int, AppFailure>.err(
              NetworkFailure.fromTrusted(
                message: 'downstream unavailable',
                isRetryable: true,
              ),
            ),
            compensatePending: (pending, runtime) async {
              log.add('compensatePending:$pending');
              return const Result<void, AppFailure>.ok(null);
            },
          ),
        ],
      );

      final outcome = await runner.runOrResume(task, ZfaContext.root());

      expect(outcome.isErr, isTrue);
      expect(outcome.errorOrNull, isA<NetworkFailure>());
      // The committed phase's compensation reads its output through the
      // derived decoder; the failed phase's pending undo reads its input
      // through the same one.
      expect(log, <String>['compensatePending:20', 'compensate:20']);
    });
  });
}
