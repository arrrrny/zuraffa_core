import 'dart:convert';

import 'package:test/test.dart';
import 'package:zuraffa_core/durable.dart';
import 'package:zuraffa_core/runtime.dart';

ZfaWalRecord _record(
  int sequence, {
  String digest = 'd',
  ZfaWalStatus status = ZfaWalStatus.pending,
  bool replaySafe = true,
}) => ZfaWalRecord.fromTrusted(
  sequence: sequence,
  intentName: 'TestIntent',
  intentDigest: digest,
  wirePayload: <String, Object?>{'id': 'i$sequence'},
  replaySafe: replaySafe,
  status: status,
);

Map<String, Object?> _recordLine(ZfaWalRecord record) => <String, Object?>{
  'kind': 'record',
  'recordId': record.recordId,
  'record': record.toWire(),
};

String _line(Map<String, Object?> json) => '${jsonEncode(json)}\n';

void main() {
  group('InMemoryJournalSegment', () {
    test('seeds from bytes and replaces them on write', () async {
      final segment = InMemoryJournalSegment(<int>[1, 2]);
      expect(await segment.readBytes(), <int>[1, 2]);
      await segment.writeBytes(<int>[3]);
      expect(await segment.readBytes(), <int>[3]);
    });
  });

  group('JsonlJournalStorage', () {
    test('appends one JSONL line per record and reads them back', () async {
      final segment = InMemoryJournalSegment();
      final storage = JsonlJournalStorage(segment);
      final first = _record(1);
      final second = _record(2, digest: 'e');
      await storage.append(first);
      await storage.append(second);
      expect(await storage.readAll(), <ZfaWalRecord>[first, second]);
      expect(await storage.readUncommitted(), <ZfaWalRecord>[first, second]);
      expect(await storage.maxSequence(), 2);
      final text = utf8.decode(await segment.readBytes());
      expect(text.endsWith('\n'), isTrue);
      expect(text.split('\n').where((line) => line.isNotEmpty), hasLength(2));
    });

    test(
      'markCommitted flips the named record and survives a reopen',
      () async {
        final segment = InMemoryJournalSegment();
        final writer = JsonlJournalStorage(segment);
        final first = _record(1);
        final second = _record(2, digest: 'e');
        await writer.append(first);
        await writer.append(second);
        await writer.markCommitted(first.recordId);
        final reader = JsonlJournalStorage(segment);
        expect(await reader.readAll(), <ZfaWalRecord>[
          first.copyWith(status: ZfaWalStatus.committed),
          second,
        ]);
        expect(await reader.readUncommitted(), <ZfaWalRecord>[second]);
      },
    );

    test('markCommitted of an unknown record id writes nothing', () async {
      final segment = InMemoryJournalSegment();
      final storage = JsonlJournalStorage(segment);
      await storage.append(_record(1));
      final before = await segment.readBytes();
      await storage.markCommitted('wal-9-missing');
      expect(await segment.readBytes(), before);
    });

    test(
      'compactThrough retains later records and preserves the high-water mark',
      () async {
        final segment = InMemoryJournalSegment();
        final storage = JsonlJournalStorage(segment);
        final first = _record(1);
        final second = _record(2, digest: 'e');
        final third = _record(3, digest: 'f');
        await storage.append(first);
        await storage.append(second);
        await storage.append(third);
        await storage.compactThrough(2);
        expect(await storage.readAll(), <ZfaWalRecord>[third]);
        expect(await storage.maxSequence(), 3);
        await storage.compactThrough(3);
        expect(await storage.readAll(), isEmpty);
        expect(
          await storage.maxSequence(),
          3,
          reason: 'a compacted sequence is never reused',
        );
        final journal = ZfaWalJournal(storage);
        final next = await journal.appendWire(
          intentName: 'TestIntent',
          wirePayload: const <String, Object?>{'id': 'next'},
        );
        expect(next.sequence, 4);
      },
    );

    test(
      'replay discards a torn tail and keeps the committed prefix',
      () async {
        final segment = InMemoryJournalSegment();
        final storage = JsonlJournalStorage(segment);
        final first = _record(1);
        final second = _record(2, digest: 'e');
        await storage.append(first);
        await storage.append(second);
        await storage.markCommitted(first.recordId);
        await storage.appendRaw(
          utf8.encode('{"kind":"record","recordId":"wal-3-'),
        );
        expect(await storage.readAll(), <ZfaWalRecord>[
          first.copyWith(status: ZfaWalStatus.committed),
          second,
        ]);
        expect(await storage.maxSequence(), 2);
        // A later append heals the segment: the torn tail is dropped, not fused
        // with the next record into one corrupt line.
        final third = _record(3, digest: 'f');
        await storage.append(third);
        expect(await storage.readAll(), <ZfaWalRecord>[
          first.copyWith(status: ZfaWalStatus.committed),
          second,
          third,
        ]);
      },
    );

    test(
      'a committed record retained by compaction stays committed after reopen',
      () async {
        final segment = InMemoryJournalSegment();
        final storage = JsonlJournalStorage(segment);
        final first = _record(1);
        final second = _record(2, digest: 'e');
        final third = _record(3, digest: 'f');
        await storage.append(first);
        await storage.append(second);
        await storage.append(third);
        await storage.markCommitted(third.recordId);
        await storage.compactThrough(1);
        // A reopen must still see r3 committed: compaction rewrites retained
        // records, so their status has to survive the rewrite.
        final reader = JsonlJournalStorage(segment);
        expect(await reader.readAll(), <ZfaWalRecord>[
          second,
          third.copyWith(status: ZfaWalStatus.committed),
        ]);
        expect(await reader.readUncommitted(), <ZfaWalRecord>[second]);
      },
    );

    test('a segment with no complete line reads as empty', () async {
      final storage = JsonlJournalStorage(
        InMemoryJournalSegment(utf8.encode('{"kind":')),
      );
      expect(await storage.readAll(), isEmpty);
      expect(await storage.maxSequence(), 0);
    });

    test('a corrupted record fails closed with the record id', () async {
      final segment = InMemoryJournalSegment();
      final storage = JsonlJournalStorage(segment);
      await storage.append(_record(1));
      await storage.appendRaw(
        utf8.encode(
          '{"kind":"record","recordId":"wal-2-broken","record":{oops\n',
        ),
      );
      await expectLater(
        storage.readAll(),
        throwsA(
          isA<StorageFailure>()
              .having(
                (StorageFailure failure) => failure.code,
                'code',
                'corrupt_wal_record',
              )
              .having(
                (StorageFailure failure) => failure.isRetryable,
                'isRetryable',
                isFalse,
              )
              .having(
                (StorageFailure failure) => failure.message,
                'message',
                contains('wal-2-broken'),
              )
              .having(
                (StorageFailure failure) => failure.message,
                'message',
                contains('line 2'),
              ),
        ),
      );
    });

    test(
      'a record line that fails boundary validation names the record id',
      () async {
        final storage = JsonlJournalStorage(
          InMemoryJournalSegment(
            utf8.encode(
              _line(<String, Object?>{
                'kind': 'record',
                'recordId': 'wal-1-bad',
                'record': <String, Object?>{'sequence': 1},
              }),
            ),
          ),
        );
        await expectLater(
          storage.readAll(),
          throwsA(
            isA<StorageFailure>().having(
              (StorageFailure failure) => failure.message,
              'message',
              contains('wal-1-bad'),
            ),
          ),
        );
      },
    );

    test(
      'a malformed line without a record id reports its line number',
      () async {
        final storage = JsonlJournalStorage(
          InMemoryJournalSegment(utf8.encode('not json\n')),
        );
        await expectLater(
          storage.readAll(),
          throwsA(
            isA<StorageFailure>()
                .having(
                  (StorageFailure failure) => failure.message,
                  'message',
                  contains('line 1'),
                )
                .having(
                  (StorageFailure failure) => failure.message,
                  'message',
                  'Corrupt WAL journal record at line 1',
                ),
          ),
        );
      },
    );

    test('an unknown line kind fails closed', () async {
      final storage = JsonlJournalStorage(
        InMemoryJournalSegment(utf8.encode('{"kind":"mystery"}\n')),
      );
      await expectLater(storage.readAll(), throwsA(isA<StorageFailure>()));
    });

    test('a record line without a record id fails closed', () async {
      final storage = JsonlJournalStorage(
        InMemoryJournalSegment(
          utf8.encode(
            _line(<String, Object?>{
              'kind': 'record',
              'record': <String, Object?>{},
            }),
          ),
        ),
      );
      await expectLater(
        storage.readAll(),
        throwsA(
          isA<StorageFailure>().having(
            (StorageFailure failure) => failure.message,
            'message',
            'Corrupt WAL journal record at line 1',
          ),
        ),
      );
    });

    test(
      'a record line whose record is not a map names the record id',
      () async {
        final storage = JsonlJournalStorage(
          InMemoryJournalSegment(
            utf8.encode(
              _line(<String, Object?>{
                'kind': 'record',
                'recordId': 'wal-1-shape',
                'record': 'not a map',
              }),
            ),
          ),
        );
        await expectLater(
          storage.readAll(),
          throwsA(
            isA<StorageFailure>().having(
              (StorageFailure failure) => failure.message,
              'message',
              contains('wal-1-shape'),
            ),
          ),
        );
      },
    );

    test('a commit line without a record id fails closed', () async {
      final storage = JsonlJournalStorage(
        InMemoryJournalSegment(utf8.encode('{"kind":"commit"}\n')),
      );
      await expectLater(storage.readAll(), throwsA(isA<StorageFailure>()));
    });

    test('a commit marker for an unknown record is ignored', () async {
      final storage = JsonlJournalStorage(
        InMemoryJournalSegment(
          utf8.encode(
            _line(<String, Object?>{
              'kind': 'commit',
              'recordId': 'wal-9-gone',
            }),
          ),
        ),
      );
      expect(await storage.readAll(), isEmpty);
    });

    test('a meta line raises maxSequence but never lowers it', () async {
      final storage = JsonlJournalStorage(InMemoryJournalSegment());
      await storage.append(_record(5));
      await storage.appendRaw(
        utf8.encode(_line(<String, Object?>{'kind': 'meta', 'maxSequence': 9})),
      );
      expect(await storage.maxSequence(), 9);
      await storage.appendRaw(
        utf8.encode(_line(<String, Object?>{'kind': 'meta', 'maxSequence': 2})),
      );
      expect(await storage.maxSequence(), 9);
    });

    test('maxSequence keeps the highest record, not the last one', () async {
      final storage = JsonlJournalStorage(InMemoryJournalSegment());
      await storage.appendRaw(utf8.encode(_line(_recordLine(_record(5)))));
      await storage.appendRaw(
        utf8.encode(_line(_recordLine(_record(3, digest: 'e')))),
      );
      expect(await storage.maxSequence(), 5);
    });

    test('a meta line without an int high-water fails closed', () async {
      final storage = JsonlJournalStorage(
        InMemoryJournalSegment(
          utf8.encode('{"kind":"meta","maxSequence":"x"}\n'),
        ),
      );
      await expectLater(storage.readAll(), throwsA(isA<StorageFailure>()));
    });

    test('blank lines are skipped', () async {
      final storage = JsonlJournalStorage(
        InMemoryJournalSegment(
          utf8.encode('\n{"kind":"meta","maxSequence":4}\n\n'),
        ),
      );
      expect(await storage.maxSequence(), 4);
    });

    test(
      'invalid UTF-8 in a complete line is corruption, not a crash',
      () async {
        final storage = JsonlJournalStorage(
          InMemoryJournalSegment(<int>[0xFF, 0x0A]),
        );
        await expectLater(storage.readAll(), throwsA(isA<StorageFailure>()));
      },
    );

    test(
      'invalid UTF-8 inside a JSON string is corruption, not altered data',
      () async {
        // 0xFF inside the note string decodes to U+FFFD under allowMalformed,
        // leaving valid JSON: the payload would read back altered instead of
        // failing closed.
        final storage = JsonlJournalStorage(
          InMemoryJournalSegment(<int>[
            ...utf8.encode('{"kind":"meta","maxSequence":1,"note":"'),
            0xFF,
            ...utf8.encode('"}\n'),
          ]),
        );
        await expectLater(
          storage.readAll(),
          throwsA(
            isA<StorageFailure>().having(
              (StorageFailure failure) => failure.message,
              'message',
              contains('line 1'),
            ),
          ),
        );
      },
    );
  });
}
