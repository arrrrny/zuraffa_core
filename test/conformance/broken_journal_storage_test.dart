import 'package:test/test.dart';
import 'package:zuraffa_core/durable.dart';
import 'package:zuraffa_core/testing.dart';

import 'support.dart';

void main() {
  group('the journal suite rejects broken backends', () {
    test('a backend that drops every append is rejected', () async {
      final recorder = RecordingHarness();
      await recorder.run(
        () => runJournalStorageConformanceSuite<void>(
          harness: recorder.harness,
          openHandle: _DroppingAppends.new,
        ),
      );
      expect(
        recorder.failed,
        contains('append places a record at maxSequence + 1 and it reads back'),
      );
    });

    test(
      'a backend that reports maxSequence one too high is rejected',
      () async {
        final recorder = RecordingHarness();
        await recorder.run(
          () => runJournalStorageConformanceSuite<void>(
            harness: recorder.harness,
            openHandle: _OffByOne.new,
          ),
        );
        expect(
          recorder.failed,
          contains(
            'append places a record at maxSequence + 1 and it reads back',
          ),
        );
      },
    );

    test('a backend that returns records newest-first is rejected', () async {
      final recorder = RecordingHarness();
      await recorder.run(
        () => runJournalStorageConformanceSuite<void>(
          harness: recorder.harness,
          openHandle: _Reordering.new,
        ),
      );
      expect(
        recorder.failed,
        contains('readAll returns every record in sequence order'),
      );
    });

    test('a backend whose write does not persist is rejected', () async {
      final recorder = RecordingHarness();
      await recorder.run(
        () => runJournalStorageConformanceSuite<void>(
          harness: recorder.harness,
          openHandle: _WriteNoOp.new,
        ),
      );
      expect(
        recorder.failed,
        contains('write replaces the record at a sequence without reordering'),
      );
    });

    test(
      'a backend that reports committed records as pending is rejected',
      () async {
        final recorder = RecordingHarness();
        await recorder.run(
          () => runJournalStorageConformanceSuite<void>(
            harness: recorder.harness,
            openHandle: _AllPending.new,
          ),
        );
        expect(
          recorder.failed,
          contains('readPending returns only the pending tail in order'),
        );
      },
    );

    test(
      'a backend that reads a different sequence than asked is rejected',
      () async {
        final recorder = RecordingHarness();
        await recorder.run(
          () => runJournalStorageConformanceSuite<void>(
            harness: recorder.harness,
            openHandle: _ShiftingRead.new,
          ),
        );
        expect(
          recorder.failed,
          contains(
            'read returns the record at a sequence and null off the end',
          ),
        );
      },
    );
  });
}

final class _DroppingAppends implements ZfaJournalStorage {
  @override
  int maxSequence() => -1;

  @override
  ZfaWalRecord? read(int sequence) => null;

  @override
  void append(ZfaWalRecord record) {}

  @override
  void write(ZfaWalRecord record) {}

  @override
  List<ZfaWalRecord> readAll() => const <ZfaWalRecord>[];

  @override
  List<ZfaWalRecord> readPending() => const <ZfaWalRecord>[];
}

final class _OffByOne implements ZfaJournalStorage {
  final _real = InMemoryZfaJournalStorage();

  @override
  int maxSequence() => _real.maxSequence() + 1;

  @override
  ZfaWalRecord? read(int sequence) => _real.read(sequence);

  @override
  void append(ZfaWalRecord record) => _real.append(record);

  @override
  void write(ZfaWalRecord record) => _real.write(record);

  @override
  List<ZfaWalRecord> readAll() => _real.readAll();

  @override
  List<ZfaWalRecord> readPending() => _real.readPending();
}

final class _Reordering implements ZfaJournalStorage {
  final _real = InMemoryZfaJournalStorage();

  @override
  int maxSequence() => _real.maxSequence();

  @override
  ZfaWalRecord? read(int sequence) => _real.read(sequence);

  @override
  void append(ZfaWalRecord record) => _real.append(record);

  @override
  void write(ZfaWalRecord record) => _real.write(record);

  @override
  List<ZfaWalRecord> readAll() =>
      _real.readAll().reversed.toList(growable: false);

  @override
  List<ZfaWalRecord> readPending() => _real.readPending();
}

final class _WriteNoOp implements ZfaJournalStorage {
  final _real = InMemoryZfaJournalStorage();

  @override
  int maxSequence() => _real.maxSequence();

  @override
  ZfaWalRecord? read(int sequence) => _real.read(sequence);

  @override
  void append(ZfaWalRecord record) => _real.append(record);

  @override
  void write(ZfaWalRecord record) {}

  @override
  List<ZfaWalRecord> readAll() => _real.readAll();

  @override
  List<ZfaWalRecord> readPending() => _real.readPending();
}

final class _AllPending implements ZfaJournalStorage {
  final _real = InMemoryZfaJournalStorage();

  @override
  int maxSequence() => _real.maxSequence();

  @override
  ZfaWalRecord? read(int sequence) => _real.read(sequence);

  @override
  void append(ZfaWalRecord record) => _real.append(record);

  @override
  void write(ZfaWalRecord record) => _real.write(record);

  @override
  List<ZfaWalRecord> readAll() => _real.readAll();

  @override
  List<ZfaWalRecord> readPending() => _real.readAll();
}

final class _ShiftingRead implements ZfaJournalStorage {
  final _real = InMemoryZfaJournalStorage();

  @override
  int maxSequence() => _real.maxSequence();

  @override
  ZfaWalRecord? read(int sequence) => _real.read(sequence + 1);

  @override
  void append(ZfaWalRecord record) => _real.append(record);

  @override
  void write(ZfaWalRecord record) => _real.write(record);

  @override
  List<ZfaWalRecord> readAll() => _real.readAll();

  @override
  List<ZfaWalRecord> readPending() => _real.readPending();
}
