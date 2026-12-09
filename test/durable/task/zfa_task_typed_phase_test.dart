import 'package:test/test.dart';

import 'package:zuraffa_core/durable.dart';
import 'package:zuraffa_core/runtime.dart';

/// The owner these fixtures lease their tasks as.
const String _owner = 'runner-owner';

/// A typed `ZfaTaskPhase<I, O>` must be first-class: its `execute`,
/// `compensate` and `compensatePending` callbacks run with the phase's own
/// argument types once the phase is stored in `ZfaTask.phases`.
///
/// Regression: `ZfaTask.phases` used to be `List<ZfaTaskPhase<Object?, Object?>>`,
/// so a typed phase was accepted at compile time and then threw a runtime
/// `TypeError` on the first callback invocation — `execute` on a fresh run,
/// and the whole recovery sweep on resume.
void main() {
  group('ZfaTask with typed phases', () {
    test('runs each typed phase execute with its decoded input', () async {
      final storage = InMemoryTaskStorage();
      final runner = ZfaTaskRunner(storage: storage, ownerId: _owner);
      final log = <String>[];

      final task = ZfaTask<int, String>(
        name: 'Typed',
        version: 1,
        input: 7,
        extractIdentity: (input) => <String, Object?>{'i': input},
        encodeInitialInput: (input) => <String, Object?>{'i': input},
        decodeFinalOutput: (wire) => wire['out']! as String,
        phases: <ZfaTaskPhase<Object?, Object?>>[
          ZfaTaskPhase<int, int>(
            name: 'double',
            decodeInput: (wire) {
              log.add('decodeInput');
              return wire['i']! as int;
            },
            encodeInput: (input) => <String, Object?>{'i': input},
            decodeOutput: (wire) => wire['v']! as int,
            encodeOutput: (output) => <String, Object?>{'v': output},
            execute: (input, runtime) async {
              log.add('execute:$input');
              return Result<int, AppFailure>.ok(input * 2);
            },
          ),
          ZfaTaskPhase<int, String>(
            name: 'label',
            decodeInput: (wire) => wire['v']! as int,
            encodeInput: (input) => <String, Object?>{'v': input},
            decodeOutput: (wire) => wire['out']! as String,
            encodeOutput: (output) => <String, Object?>{'out': output},
            execute: (input, runtime) async {
              log.add('execute:$input');
              return Result<String, AppFailure>.ok('n=$input');
            },
          ),
        ],
      );

      final outcome = await runner.runOrResume(task, ZfaContext.root());

      expect(outcome.valueOrNull, 'n=14');
      expect(log, <String>['decodeInput', 'execute:7', 'execute:14']);

      // The stored phases are the erased views: every callback stays callable
      // through the wire-level `Object?` shape, with the typed one underneath.
      final erased = task.phases.first;
      expect(erased.encodeInput(21), <String, Object?>{'i': 21});
      expect(erased.decodeOutput(<String, Object?>{'v': 5}), 5);
      expect(erased.encodeOutput(6), <String, Object?>{'v': 6});
      expect(erased.decodeInput(<String, Object?>{'i': 4}), 4);
    });

    test(
      'compensates a committed typed phase with its decoded output',
      () async {
        final storage = InMemoryTaskStorage();
        final runner = ZfaTaskRunner(storage: storage, ownerId: _owner);
        final log = <String>[];

        final task = ZfaTask<int, int>(
          name: 'TypedAbort',
          version: 1,
          input: 3,
          extractIdentity: (input) => <String, Object?>{'i': input},
          encodeInitialInput: (input) => <String, Object?>{'i': input},
          decodeFinalOutput: (wire) => wire['v']! as int,
          phases: <ZfaTaskPhase<Object?, Object?>>[
            ZfaTaskPhase<int, int>(
              name: 'commit',
              decodeInput: (wire) => wire['i']! as int,
              encodeInput: (input) => <String, Object?>{'i': input},
              decodeOutput: (wire) => wire['v']! as int,
              encodeOutput: (output) => <String, Object?>{'v': output},
              execute: (input, runtime) async =>
                  Result<int, AppFailure>.ok(input * 10),
              compensate: (output, runtime) async {
                log.add('compensate:$output');
                return const Result<void, AppFailure>.ok(null);
              },
            ),
            ZfaTaskPhase<int, int>(
              name: 'fail',
              decodeInput: (wire) => wire['v']! as int,
              encodeInput: (input) => <String, Object?>{'v': input},
              decodeOutput: (wire) => wire['v']! as int,
              encodeOutput: (output) => <String, Object?>{'v': output},
              execute: (input, runtime) async => Result<int, AppFailure>.err(
                NetworkFailure.fromTrusted(
                  message: 'downstream unavailable',
                  isRetryable: true,
                ),
              ),
              compensatePending: (pendingInput, runtime) async {
                log.add('compensatePending:$pendingInput');
                return const Result<void, AppFailure>.ok(null);
              },
            ),
          ],
        );

        final outcome = await runner.runOrResume(task, ZfaContext.root());

        expect(outcome.isErr, isTrue);
        expect(outcome.errorOrNull, isA<NetworkFailure>());
        // Reverse compensation: the failed phase's pending undo runs first,
        // then the earlier committed phase's undo walks backwards.
        expect(log, <String>['compensatePending:30', 'compensate:30']);
        expect(
          (await storage.loadTask(task.taskId))!.status,
          ZfaTaskStatus.failed,
        );
      },
    );
  });
}
