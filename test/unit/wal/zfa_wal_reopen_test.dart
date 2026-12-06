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

/// A test registry that rehydrates an intent from its wire payload (ZFC-023).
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
  group('ZfaWalJournal reopen (ZFC-023)', () {
    test('wirePayload survives a reopen over the same storage', () {
      final storage = InMemoryZfaJournalStorage();
      final first = ZfaWalJournal(
        storage: storage,
        encode: (intent) => <String, Object?>{'id': (intent as _Intent).id},
      );
      final appended = first.append(const _Intent('a'));
      expect(appended.wirePayload, <String, Object?>{'id': 'a'});

      final reopened = ZfaWalJournal(storage: storage);
      expect(reopened.records.single.wirePayload, <String, Object?>{'id': 'a'});
    });

    test('maxSequence continues across a reopen', () {
      final storage = InMemoryZfaJournalStorage();
      final first = ZfaWalJournal(storage: storage);
      first.append(const _Intent('a'));
      first.append(const _Intent('b'));

      final reopened = ZfaWalJournal(storage: storage);
      final next = reopened.append(const _Intent('c'));

      expect(next.sequence, 2);
      expect(reopened.records.map((r) => r.sequence), [0, 1, 2]);
    });

    test('a reopened handle replays the same set the old one did', () {
      final storage = InMemoryZfaJournalStorage();
      final first = ZfaWalJournal(storage: storage);
      first.append(const _Intent('a'));
      first.append(const _Intent('b'));
      first.commit(0);
      first.append(const _Intent('c'));

      final reopened = ZfaWalJournal(storage: storage);

      expect(reopened.records, first.records);
      expect(reopened.pending, first.pending);
    });

    test('intentAt rehydrates a record this process never appended', () {
      final storage = InMemoryZfaJournalStorage();
      final first = ZfaWalJournal(
        storage: storage,
        encode: (intent) => <String, Object?>{'id': (intent as _Intent).id},
      );
      first.append(const _Intent('a'));

      final reopened = ZfaWalJournal(storage: storage, registry: _Registry());
      expect(reopened.intentAt(0), const _Intent('a'));
    });

    test('intentAt is null without a registry for a foreign record', () {
      final storage = InMemoryZfaJournalStorage();
      ZfaWalJournal(storage: storage).append(const _Intent('a'));

      final reopened = ZfaWalJournal(storage: storage);
      expect(reopened.intentAt(0), isNull);
    });
  });

  group('InMemoryZfaJournalStorage (ZFC-023)', () {
    test('write replaces an existing sequence and ignores a missing one', () {
      final storage = InMemoryZfaJournalStorage();
      storage.append(
        ZfaWalRecord.fromTrusted(
          sequence: 0,
          intentName: '_Intent',
          intentDigest: 'd',
          status: ZfaWalStatus.pending,
          replaySafe: false,
        ),
      );
      storage.write(
        ZfaWalRecord.fromTrusted(
          sequence: 0,
          intentName: '_Intent',
          intentDigest: 'd',
          status: ZfaWalStatus.committed,
          replaySafe: false,
        ),
      );
      // A write for a sequence that does not exist is a no-op, not a ghost.
      storage.write(
        ZfaWalRecord.fromTrusted(
          sequence: 9,
          intentName: '_Intent',
          intentDigest: 'd',
          status: ZfaWalStatus.committed,
          replaySafe: false,
        ),
      );

      expect(storage.read(0)!.status, ZfaWalStatus.committed);
      expect(storage.read(9), isNull);
      expect(storage.maxSequence(), 0);
      expect(storage.readAll(), hasLength(1));
    });
  });

  group('ZfaWalJournal.replayUncommitted (ZFC-023)', () {
    test('replays the replaySafe prefix and halts on an unsafe record', () {
      final journal = ZfaWalJournal(
        replaySafe: (intent) => (intent as _Intent).id != 'b',
      );
      journal.append(const _Intent('a'));
      journal.append(const _Intent('b'));
      journal.append(const _Intent('c'));

      final outcome = journal.replayUncommitted();

      switch (outcome) {
        case Ok():
          fail('expected an InterruptedFailure for the unsafe record');
        case Err(:final failure):
          expect(failure, isA<InterruptedFailure>());
          expect(failure.code, 'wal_unsafe_intent_interrupted');
          expect(failure.isRetryable, isFalse);
      }
    });

    test('returns the whole pending set when every record is replaySafe', () {
      final journal = ZfaWalJournal(replaySafe: (_) => true);
      journal.append(const _Intent('a'));
      journal.append(const _Intent('b'));

      final outcome = journal.replayUncommitted();

      final records = outcome.fold((r) => r, (_) => <ZfaWalRecord>[]);
      expect(records.map((r) => r.intentName), ['_Intent', '_Intent']);
      expect(records, hasLength(2));
    });

    test('an empty journal replays to an empty set', () {
      final journal = ZfaWalJournal();
      final outcome = journal.replayUncommitted();
      expect(outcome.fold((r) => r, (_) => <ZfaWalRecord>[]), isEmpty);
    });

    test('exposes the storage seam it persists through', () {
      final journal = ZfaWalJournal();
      expect(journal.storage, same(journal.storage));
      expect(journal.storage, isA<ZfaJournalStorage>());
    });
  });
}
