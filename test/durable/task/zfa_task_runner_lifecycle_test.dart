import 'package:test/test.dart';

import 'package:zuraffa_core/durable.dart';
import 'package:zuraffa_core/runtime.dart';
import 'package:zorphy_annotation/zorphy_annotation.dart';

import '../../support/zorphy_polymorphic_doubles.dart';

final class _Intent
    with ZorphyPolymorphicDoubles, ZorphyIntentDoubles
    implements ZorphyIntentBase {
  const _Intent(this.id);

  final String id;
}

ZfaTask<_Intent, int> _lifecycleTask(_Intent input) => ZfaTask<_Intent, int>(
  name: 'lifecycle',
  version: 1,
  input: input,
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
      execute: (input, _) async => const Ok<Object?, AppFailure>(1),
    ),
  ],
);

void main() {
  group('a closed ZfaTaskRunner resumes nothing', () {
    test('resumeAll and resumeDue answer an empty list after '
        'drainAndClose', () async {
      final clock = ZfaVirtualClock(7);
      final storage = InMemoryTaskStorage();
      final registry = ZfaTaskRegistry();
      registry.register<_Intent, int>(
        taskName: 'lifecycle',
        decodeInitialInput: (wire) => _Intent(wire['id']! as String),
        buildTask: _lifecycleTask,
      );

      // Seed one incomplete task in each resumable state.
      await storage.upsertTask(
        ZfaTaskRecord(
          taskId: 'running-1',
          taskName: 'lifecycle',
          taskVersion: 1,
          status: ZfaTaskStatus.running,
          initialWireInput: const <String, Object?>{'n': 0, 'id': 'i'},
          ownerId: 'owner',
          leaseExpiresAtMillis: clock.nowMillis + 30000,
        ),
      );
      await storage.upsertTask(
        ZfaTaskRecord(
          taskId: 'waiting-1',
          taskName: 'lifecycle',
          taskVersion: 1,
          status: ZfaTaskStatus.waiting,
          initialWireInput: const <String, Object?>{'n': 0, 'id': 'w'},
          ownerId: 'owner',
          leaseExpiresAtMillis: 0,
          nextAttemptAtMillis: clock.nowMillis - 1000,
        ),
      );

      final runner = ZfaTaskRunner(
        storage: storage,
        registry: registry,
        ownerId: 'owner',
      );
      await runner.drainAndClose(const Duration(seconds: 1));

      final all = await runner.resumeAll(ZfaContext.root(clock: clock));
      expect(
        all,
        isEmpty,
        reason:
            'a closed runner accepts no work: resumeAll must not '
            're-drive the seeded incomplete tasks',
      );

      final due = await runner.resumeDue(ZfaContext.root(clock: clock));
      expect(
        due,
        isEmpty,
        reason:
            'a closed runner accepts no work: resumeDue must not '
            'resume the seeded due task',
      );
    });
  });
}
