import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zorphy_annotation/zorphy_annotation.dart';

/// A test-only value intent standing in for a generated `@ZorphyIntent` leaf.
final class _Intent implements ZorphyIntentBase {
  const _Intent(this.id);

  final String id;

  @override
  bool operator ==(Object other) => other is _Intent && other.id == id;

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() => '_Intent($id)';
}

/// Rehydrates an intent from its wire payload after a restart (ZFC-023).
final class _Registry implements ZfaIntentRegistry {
  @override
  Object? rehydrate(ZfaWalRecord record) {
    final payload = record.wirePayload;
    if (payload == null) {
      return null;
    }
    return _Intent(payload['id']! as String);
  }
}

void main() {
  group('ZfaSupervisor over a reopened journal (ZFC-023)', () {
    test(
      'today\'s recovery holds across a restart: commit-on-ok, bounded',
      () async {
        final storage = InMemoryZfaJournalStorage();
        final first = ZfaWalJournal(
          storage: storage,
          encode: (intent) => <String, Object?>{'id': (intent as _Intent).id},
          replaySafe: (_) => true,
        );
        // Two pending records the first process never committed (a crash).
        first.append(const _Intent('a'));
        first.append(const _Intent('b'));

        // A new process over the SAME storage, with a registry to rehydrate.
        final reopened = ZfaWalJournal(storage: storage, registry: _Registry());
        final handled = <String>[];
        final supervisor = ZfaSupervisor(
          handler: (intent, _) async {
            handled.add((intent as _Intent).id);
            return Result<Object?, AppFailure>.ok(intent);
          },
          journal: reopened,
        );

        final recovered = await supervisor.recover(ZfaContext.root());

        expect(recovered, isA<Ok<List<ZfaWalRecord>, AppFailure>>());
        expect(handled, ['a', 'b']);
        expect(reopened.pending, isEmpty);
      },
    );

    test(
      'recovery is bounded by recoveryBound and leaves the rest pending',
      () async {
        final storage = InMemoryZfaJournalStorage();
        final journal = ZfaWalJournal(
          storage: storage,
          replaySafe: (_) => true,
        );
        journal.append(const _Intent('a'));
        journal.append(const _Intent('b'));

        final handled = <String>[];
        final supervisor = ZfaSupervisor(
          handler: (intent, _) async {
            handled.add((intent as _Intent).id);
            return Result<Object?, AppFailure>.ok(intent);
          },
          journal: journal,
          recoveryBound: 1,
        );

        await supervisor.recover(ZfaContext.root());

        expect(handled, ['a']);
        expect(journal.pending, hasLength(1));
      },
    );

    test('a replay that errors stops and leaves the record pending', () async {
      final storage = InMemoryZfaJournalStorage();
      final journal = ZfaWalJournal(storage: storage, replaySafe: (_) => true);
      journal.append(const _Intent('a'));

      final supervisor = ZfaSupervisor(
        handler: (_, _) async =>
            Result<Object?, AppFailure>.err(AppFailure.storage(message: 'x')),
        journal: journal,
      );

      final recovered = await supervisor.recover(ZfaContext.root());

      expect(recovered, isA<Ok<List<ZfaWalRecord>, AppFailure>>());
      expect(journal.pending, hasLength(1));
    });
  });
}
