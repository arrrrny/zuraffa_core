import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zorphy_annotation/zorphy_annotation.dart';

/// A test-only value intent standing in for a generated `@ZorphyIntent` leaf
/// so the WAL journal and supervisor (ZFC-014) can be unit-tested without a
/// codegen step. Value equality mirrors what a generated leaf provides.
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

void main() {
  group('ZfaWalJournal', () {
    test('append assigns monotonic sequences from zero as pending', () {
      final journal = ZfaWalJournal();
      expect(journal.isEmpty, isTrue);

      final first = journal.append(const _Intent('a'));
      final second = journal.append(const _Intent('b'));

      expect(first.sequence, 0);
      expect(second.sequence, 1);
      expect(first.status, ZfaWalStatus.pending);
      expect(first.intentName, '_Intent');
      expect(journal.length, 2);
      expect(journal.isEmpty, isFalse);
    });

    test('records are an unmodifiable snapshot in sequence order', () {
      final journal = ZfaWalJournal();
      journal.append(const _Intent('a'));
      journal.append(const _Intent('b'));

      final records = journal.records;
      expect(records.map((r) => r.sequence), [0, 1]);
      expect(() => records.add(firstRecord(journal)), throwsUnsupportedError);
    });

    test('commit marks a record committed and leaves the rest pending', () {
      final journal = ZfaWalJournal();
      final first = journal.append(const _Intent('a'));
      journal.append(const _Intent('b'));

      final outcome = journal.commit(first.sequence);

      expect(outcome, isA<Ok<ZfaWalRecord, AppFailure>>());
      expect(journal.records.first.status, ZfaWalStatus.committed);
      expect(journal.pending, hasLength(1));
      expect(journal.pending.single.sequence, 1);
    });

    test('commit of an unknown sequence is a typed notFound failure', () {
      final journal = ZfaWalJournal();
      final outcome = journal.commit(99);

      switch (outcome) {
        case Ok():
          fail('expected an Err for an unknown sequence');
        case Err(:final failure):
          expect(failure, isA<NotFoundFailure>());
          expect(failure.code, 'wal.notFound');
      }
    });

    test('replay visits every record deterministically in order', () {
      final journal = ZfaWalJournal();
      journal.append(const _Intent('a'));
      journal.append(const _Intent('b'));
      journal.commit(0);
      journal.append(const _Intent('c'));

      final seen = <int>[];
      journal.replay((record) => seen.add(record.sequence));

      expect(seen, [0, 1, 2]);
    });

    test('recover returns pending records in order up to the bound', () {
      final journal = ZfaWalJournal();
      for (var i = 0; i < 5; i++) {
        journal.append(_Intent('$i'));
      }
      journal.commit(0);
      journal.commit(2);

      final recovered = journal.recover(maxRecords: 2);

      // Pending are sequences 1 and 3; the bound of 2 admits both, in order.
      expect(recovered.map((r) => r.sequence), [1, 3]);
    });

    test('recover is bounded and stops before later pending records', () {
      final journal = ZfaWalJournal();
      for (var i = 0; i < 5; i++) {
        journal.append(_Intent('$i'));
      }

      final recovered = journal.recover(maxRecords: 2);

      expect(recovered.map((r) => r.sequence), [0, 1]);
    });

    test('recover defaults to the full pending set when unbounded', () {
      final journal = ZfaWalJournal();
      journal.append(const _Intent('a'));
      journal.append(const _Intent('b'));

      final recovered = journal.recover();

      expect(recovered, hasLength(2));
    });

    test('recover treats a negative bound as unbounded', () {
      final journal = ZfaWalJournal();
      journal.append(const _Intent('a'));
      journal.append(const _Intent('b'));

      final recovered = journal.recover(maxRecords: -1);

      expect(recovered.map((r) => r.sequence), [0, 1]);
    });

    test('recover returns the whole tail when the bound equals its length', () {
      final journal = ZfaWalJournal();
      journal.append(const _Intent('a'));
      journal.append(const _Intent('b'));

      // The equal-bound branch returns the unmodifiable pending tail itself; a
      // `>` mutant falls through to `sublist`, which is growable. The mutability
      // distinguishes the two branches that carry identical content.
      final recovered = journal.recover(maxRecords: 2);

      expect(recovered.map((r) => r.sequence), [0, 1]);
      expect(
        () => recovered.add(journal.records.first),
        throwsUnsupportedError,
      );
    });

    test('a custom digest function keys the journal', () {
      final journal = ZfaWalJournal(digest: (intent) => 'fixed');
      final record = journal.append(const _Intent('a'));
      expect(record.intentDigest, 'fixed');
    });

    test('a null intent journals under the null name and digest', () {
      final journal = ZfaWalJournal();
      final record = journal.append(null);
      expect(record.intentName, 'null');
      expect(record.intentDigest, 'null');
    });

    test('records and pending are equal by value', () {
      final journal = ZfaWalJournal();
      final record = journal.append(const _Intent('a'));
      final copy = ZfaWalRecord.fromTrusted(
        sequence: record.sequence,
        intentName: record.intentName,
        intentDigest: record.intentDigest,
        status: record.status,
        replaySafe: record.replaySafe,
      );
      expect(copy, record);
      expect(copy.hashCode, record.hashCode);
      expect(record.toString(), contains('ZfaWalRecord(sequence: 0'));
    });

    test('intentAt returns the appended intent or null out of range', () {
      final journal = ZfaWalJournal();
      final intent = const _Intent('a');
      journal.append(intent);
      expect(journal.intentAt(0), same(intent));
      expect(journal.intentAt(5), isNull);
      expect(journal.intentAt(-1), isNull);
    });
  });

  group('ZfaSupervisor', () {
    test('run journals a pending record then commits it on success', () async {
      final journal = ZfaWalJournal();
      final supervisor = ZfaSupervisor(
        handler: (intent, _) async => Result<Object?, AppFailure>.ok(intent),
        journal: journal,
      );

      final outcome = await supervisor.run(
        const _Intent('a'),
        ZfaContext.root(),
      );

      expect(outcome, isA<Ok<Object?, AppFailure>>());
      expect(journal.records.single.status, ZfaWalStatus.committed);
    });

    test('run leaves the record pending when the handler fails', () async {
      final journal = ZfaWalJournal();
      final supervisor = ZfaSupervisor(
        handler: (_, _) async =>
            Result<Object?, AppFailure>.err(AppFailure.storage(message: 'x')),
        journal: journal,
      );

      final outcome = await supervisor.run(
        const _Intent('a'),
        ZfaContext.root(),
      );

      expect(outcome, isA<Err<Object?, AppFailure>>());
      expect(journal.pending, hasLength(1));
    });

    test('recover replays pending intents and commits the successes', () async {
      final journal = ZfaWalJournal();
      final handled = <String>[];
      final supervisor = ZfaSupervisor(
        handler: (intent, _) async {
          handled.add((intent as _Intent).id);
          return Result<Object?, AppFailure>.ok(intent);
        },
        journal: journal,
      );

      await supervisor.run(const _Intent('a'), ZfaContext.root());
      await supervisor.run(const _Intent('b'), ZfaContext.root());
      // Force two pending records by appending directly.
      journal.append(const _Intent('c'));
      journal.append(const _Intent('d'));

      final recovered = await supervisor.recover(ZfaContext.root());

      expect(recovered, isA<Ok<List<ZfaWalRecord>, AppFailure>>());
      final records = recovered.fold((v) => v, (_) => <ZfaWalRecord>[]);
      expect(records, hasLength(2));
      expect(journal.pending, isEmpty);
      expect(handled, containsAllInOrder(['c', 'd']));
    });

    test('recover is bounded by the supervisor recovery bound', () async {
      final journal = ZfaWalJournal();
      final handled = <String>[];
      final supervisor = ZfaSupervisor(
        handler: (intent, _) async {
          handled.add((intent as _Intent).id);
          return Result<Object?, AppFailure>.ok(intent);
        },
        journal: journal,
        recoveryBound: 1,
      );

      journal.append(const _Intent('a'));
      journal.append(const _Intent('b'));

      await supervisor.recover(ZfaContext.root());

      expect(handled, ['a']);
      expect(journal.pending, hasLength(1));
    });

    test('recover leaves a record pending when its replay fails', () async {
      final journal = ZfaWalJournal();
      final supervisor = ZfaSupervisor(
        handler: (_, _) async =>
            Result<Object?, AppFailure>.err(AppFailure.storage(message: 'x')),
        journal: journal,
      );
      journal.append(const _Intent('a'));

      final recovered = await supervisor.recover(ZfaContext.root());

      expect(recovered, isA<Ok<List<ZfaWalRecord>, AppFailure>>());
      expect(journal.pending, hasLength(1));
    });

    test('the journal getter exposes the wired journal', () {
      final journal = ZfaWalJournal();
      final supervisor = ZfaSupervisor(
        handler: (intent, _) async => Result<Object?, AppFailure>.ok(intent),
        journal: journal,
      );
      expect(supervisor.journal, same(journal));
    });

    test('recoveryBound defaults to 64', () {
      final supervisor = ZfaSupervisor(
        handler: (intent, _) async => Result<Object?, AppFailure>.ok(intent),
        journal: ZfaWalJournal(),
      );
      expect(supervisor.recoveryBound, 64);
    });
  });
}

ZfaWalRecord firstRecord(ZfaWalJournal journal) => journal.records.first;
