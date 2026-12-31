import 'package:test/test.dart';

import 'package:zuraffa_core/runtime.dart';
import 'package:zuraffa_core/durable.dart';
import 'package:zorphy_annotation/zorphy_annotation.dart';

import '../../../support/zorphy_polymorphic_doubles.dart';

const String _owner = 'boundary-owner';

final class _Intent
    with ZorphyPolymorphicDoubles, ZorphyIntentDoubles
    implements ZorphyIntentBase {
  const _Intent(this.id);

  final String id;
}

void main() {
  group('ZfaTaskRunner boundary conversion (#847)', () {
    test(
      'a raw throw from the initial input encoder becomes a typed failure',
      () async {
        final runner = ZfaTaskRunner(
          storage: InMemoryTaskStorage(),
          ownerId: _owner,
        );
        final task = ZfaTask<_Intent, int>(
          name: 'bad-encode',
          version: 1,
          input: const _Intent('i'),
          extractIdentity: (intent) => <String, Object?>{'id': intent.id},
          encodeInitialInput: (intent) => throw StateError('encode blew up'),
          decodeFinalOutput: (wire) => wire['n']! as int,
          phases: <ZfaTaskPhase<Object?, Object?>>[
            ZfaTaskPhase<Object?, Object?>(
              name: 'only',
              decodeInput: (wire) => wire['n'],
              encodeInput: (input) => <String, Object?>{'n': input},
              decodeOutput: (wire) => wire['n'],
              encodeOutput: (output) => <String, Object?>{'n': output},
              execute: (input, runtime) async => Ok<Object?, AppFailure>(1),
            ),
          ],
        );
        final outcome = await runner.runOrResume(task, ZfaContext.root());
        expect(outcome.isErr, isTrue);
        expect(outcome.errorOrNull, isA<AppFailure>());
      },
    );
  });
}
