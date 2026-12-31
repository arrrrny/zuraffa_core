import 'dart:async';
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

    test('appends at the end, and fsync/close are no-ops', () async {
      final segment = InMemoryJournalSegment(<int>[1]);
      await segment.appendBytes(<int>[2, 3]);
      expect(await segment.readBytes(), <int>[1, 2, 3]);
      await segment.fsync();
      await segment.close();
      expect(await segment.readBytes(), <int>[1, 2, 3]);
    });
  });

  group('JsonlJournalStorage append channel', () {
    test('appends without reading the segment after the first line', () async {
      final segment = _CountingSegment();
      final storage = JsonlJournalStorage(segment);
      await storage.append(_record(1));
      await storage.append(_record(2));
      await storage.append(_record(3));
      // The offset is discovered once; every later append is append-only.
      expect(segment.reads, 1);
      expect(segment.rewrites, 0);
      expect((await storage.readAll()).length, 3);
    });

    test('discards a torn tail once, then appends behind it', () async {
      final segment = _CountingSegment(<int>[0x7B, 0x22]); // a torn '{“'
      final storage = JsonlJournalStorage(segment);
      await storage.append(_record(1));
      expect(segment.reads, 1);
      expect(segment.rewrites, 1, reason: 'the torn tail is dropped once');
      await storage.append(_record(2));
      expect(segment.reads, 1, reason: 'the offset is cached');
      expect(segment.rewrites, 1);
      expect((await storage.readAll()).length, 2);
    });

    test('compaction resets the cached offset', () async {
      final segment = _CountingSegment();
      final storage = JsonlJournalStorage(segment);
      final first = _record(1);
      final second = _record(2, digest: 'e');
      await storage.append(first);
      await storage.append(second);
      // The records compaction drops are committed (#626): a pending one is
      // retained, so the dropped set must be committed.
      await storage.markCommitted(first.recordId);
      await storage.markCommitted(second.recordId);
      // The commits hydrate the index (one read); from here the baseline is
      // settled. Compaction costs one read and the append after it trusts the
      // offset compaction installed (no further read).
      final baseline = segment.reads;
      await storage.compactThrough(1);
      await storage.append(_record(3));
      expect(segment.reads, baseline + 1);
      final records = await storage.readAll();
      expect(records.map((record) => record.sequence), <int>[2, 3]);
    });

    test('raw injection invalidates the cached offset', () async {
      final segment = _CountingSegment();
      final storage = JsonlJournalStorage(segment);
      await storage.append(_record(1));
      await storage.appendRaw(<int>[0x7B]); // '{', not a complete line
      await storage.append(_record(2));
      expect(segment.reads, 2, reason: 'the raw bytes may not end a line');
      expect(segment.rewrites, 1, reason: 'the torn raw tail is dropped');
      expect((await storage.readAll()).length, 2);
    });

    test('fsync and close reach the segment', () async {
      final segment = _CountingSegment();
      final storage = JsonlJournalStorage(segment);
      await storage.fsync();
      await storage.close();
      expect(segment.fsyncs, 1);
      expect(segment.closes, 1);
    });

    test('a journal flush fsyncs and a journal close releases', () async {
      final segment = _CountingSegment();
      final journal = ZfaWalJournal(JsonlJournalStorage(segment));
      await journal.appendWire(
        intentName: 'I',
        wirePayload: const <String, Object?>{'a': 1},
      );
      await journal.flush();
      expect(segment.fsyncs, 1, reason: 'the flush reaches durable media');
      await journal.close();
      expect(segment.closes, 1);
    });

    test('a supervisor drain fsyncs the journal segment', () async {
      final segment = _CountingSegment();
      final supervisor = ZfaSupervisor(storage: JsonlJournalStorage(segment));
      expect(
        await supervisor.drainAndClose(const Duration(seconds: 1)),
        ZfaDrainOutcome.drained,
      );
      expect(segment.fsyncs, 1);
    });
  });

  group('cached index (#433)', () {
    test(
      'journaling and committing 100 records reads the segment twice',
      () async {
        final segment = _CountingSegment();
        final journal = ZfaWalJournal(JsonlJournalStorage(segment));
        final records = <ZfaWalRecord>[];
        for (var index = 1; index <= 100; index += 1) {
          records.add(
            await journal.appendWire(
              intentName: 'TestIntent',
              wirePayload: <String, Object?>{'id': 'i$index'},
            ),
          );
        }
        for (final record in records) {
          await journal.markCommitted(record.recordId);
        }
        // Two one-time reads for the whole run: the index hydration
        // (maxSequence) and the torn-tail check. Neither the 100 appends nor
        // the 100 commits re-read the segment.
        expect(segment.reads, 2);
        final all = await journal.readAll();
        expect(all, hasLength(100));
        expect(
          all.every((record) => record.status == ZfaWalStatus.committed),
          isTrue,
        );
        expect(await journal.storage.maxSequence(), 100);
      },
    );

    test('appendRaw invalidates the cached max and record ids', () async {
      final segment = _CountingSegment();
      final storage = JsonlJournalStorage(segment);
      await storage.append(_record(1));
      expect(await storage.maxSequence(), 1);
      final reads = segment.reads;
      final injected = _record(5, digest: 'e');
      await storage.appendRaw(utf8.encode(_line(_recordLine(injected))));
      expect(
        await storage.maxSequence(),
        5,
        reason: 'the injected record is decoded by a fresh read',
      );
      expect(segment.reads, reads + 1);
      await storage.markCommitted(injected.recordId);
      final all = await storage.readAll();
      expect(
        all.firstWhere((record) => record.recordId == injected.recordId).status,
        ZfaWalStatus.committed,
      );
    });

    test('an append does not guess the max before hydration', () async {
      final segment = InMemoryJournalSegment(
        utf8.encode(_line(_recordLine(_record(9, digest: 'seed')))),
      );
      final storage = JsonlJournalStorage(segment);
      await storage.append(_record(1));
      expect(
        await storage.maxSequence(),
        9,
        reason:
            'an unhydrated index must read the segment, never trust the append',
      );
    });

    test('an append advances the hydrated max and never lowers it', () async {
      final segment = _CountingSegment();
      final storage = JsonlJournalStorage(segment);
      await storage.append(_record(1));
      expect(await storage.maxSequence(), 1);
      await storage.append(_record(4, digest: 'e'));
      final reads = segment.reads;
      expect(await storage.maxSequence(), 4);
      await storage.append(_record(2, digest: 'f'));
      expect(await storage.maxSequence(), 4);
      expect(segment.reads, reads, reason: 'both answers are served cached');
    });

    test('compaction rebuilds the known ids and keeps the max', () async {
      final segment = _CountingSegment();
      final storage = JsonlJournalStorage(segment);
      final first = _record(1);
      final second = _record(2, digest: 'e');
      final third = _record(3, digest: 'f');
      await storage.append(first);
      await storage.append(second);
      await storage.append(third);
      // The records compaction drops are committed (#626): a pending one is
      // retained, so the dropped set must be committed.
      await storage.markCommitted(first.recordId);
      await storage.markCommitted(second.recordId);
      expect(await storage.maxSequence(), 3);
      await storage.compactThrough(2);
      final reads = segment.reads;
      expect(await storage.maxSequence(), 3);
      expect(segment.reads, reads, reason: 'the max survives the compaction');
      final before = await segment.peekBytes();
      await storage.markCommitted(first.recordId);
      expect(
        await segment.peekBytes(),
        before,
        reason: 'a compacted-away id is no longer known',
      );
      await storage.markCommitted(third.recordId);
      final all = await storage.readAll();
      expect(all.single, third.copyWith(status: ZfaWalStatus.committed));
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
        final first = _record(1, status: ZfaWalStatus.committed);
        final second = _record(2, digest: 'e', status: ZfaWalStatus.committed);
        final third = _record(3, digest: 'f', status: ZfaWalStatus.committed);
        await storage.append(first);
        await storage.append(second);
        await storage.append(third);
        // The records compaction drops are committed; a pending one is retained
        // by design (#626), so the dropped set must be committed.
        await storage.markCommitted(first.recordId);
        await storage.markCommitted(second.recordId);
        await storage.markCommitted(third.recordId);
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
        await storage.markCommitted(first.recordId);
        await storage.markCommitted(second.recordId);
        await storage.markCommitted(third.recordId);
        await storage.compactThrough(1);
        // A reopen must still see the retained records committed: compaction
        // rewrites retained records, so their status has to survive the
        // rewrite. r1 is committed and at/below the high-water mark, so it is
        // dropped; r2/r3 are retained and stay committed (#626).
        final reader = JsonlJournalStorage(segment);
        expect(await reader.readAll(), <ZfaWalRecord>[
          second.copyWith(status: ZfaWalStatus.committed),
          third.copyWith(status: ZfaWalStatus.committed),
        ]);
        expect(await reader.readUncommitted(), isEmpty);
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

  group('commit metadata (#483)', () {
    test('markCommitted persists metadata and a reopen replays it', () async {
      final segment = InMemoryJournalSegment();
      final storage = JsonlJournalStorage(segment);
      final record = _record(1);
      await storage.append(record);
      await storage.markCommitted(
        record.recordId,
        commitMetadata: const <String, Object?>{'committedBy': 'supervisor'},
      );
      expect(
        utf8.decode(await segment.readBytes()),
        contains('"commitMetadata":{"committedBy":"supervisor"}'),
      );
      expect(await JsonlJournalStorage(segment).readAll(), <ZfaWalRecord>[
        record.copyWith(status: ZfaWalStatus.committed),
      ]);
    });

    test('a commit without metadata writes the legacy line', () async {
      final segment = InMemoryJournalSegment();
      final storage = JsonlJournalStorage(segment);
      final record = _record(1);
      await storage.append(record);
      await storage.markCommitted(record.recordId);
      expect(
        utf8.decode(await segment.readBytes()),
        isNot(contains('commitMetadata')),
      );
      expect(await JsonlJournalStorage(segment).readAll(), <ZfaWalRecord>[
        record.copyWith(status: ZfaWalStatus.committed),
      ]);
    });

    test('a legacy commit line without metadata still replays', () async {
      final record = _record(1);
      final segment = InMemoryJournalSegment(
        utf8.encode(
          '${_line(_recordLine(record))}'
          '${_line(<String, Object?>{'kind': 'commit', 'recordId': record.recordId})}',
        ),
      );
      expect(await JsonlJournalStorage(segment).readAll(), <ZfaWalRecord>[
        record.copyWith(status: ZfaWalStatus.committed),
      ]);
    });

    test('metadata restored by replay survives a compaction', () async {
      final segment = InMemoryJournalSegment();
      final storage = JsonlJournalStorage(segment);
      final record = _record(1);
      await storage.append(record);
      await storage.markCommitted(
        record.recordId,
        commitMetadata: const <String, Object?>{'committedBy': 'supervisor'},
      );
      // A fresh handle restores the metadata by replaying the commit line, and
      // the compaction it runs must not drop that line from the segment.
      await JsonlJournalStorage(segment).compactThrough(0);
      expect(
        utf8.decode(await segment.readBytes()),
        contains('"commitMetadata":{"committedBy":"supervisor"}'),
      );
      expect(await JsonlJournalStorage(segment).readAll(), <ZfaWalRecord>[
        record.copyWith(status: ZfaWalStatus.committed),
      ]);
    });

    test('a commit line with malformed metadata fails closed', () async {
      final record = _record(1);
      final storage = JsonlJournalStorage(
        InMemoryJournalSegment(
          utf8.encode(
            '${_line(_recordLine(record))}'
            '${_line(<String, Object?>{'kind': 'commit', 'recordId': record.recordId, 'commitMetadata': 5})}',
          ),
        ),
      );
      await expectLater(
        storage.readAll(),
        throwsA(
          isA<StorageFailure>().having(
            (StorageFailure failure) => failure.message,
            'message',
            contains(record.recordId),
          ),
        ),
      );
    });

    test('metadata of a re-appended pending record is not replayed', () async {
      final segment = InMemoryJournalSegment();
      final storage = JsonlJournalStorage(segment);
      final record = _record(1);
      await storage.append(record);
      await storage.markCommitted(
        record.recordId,
        commitMetadata: const <String, Object?>{'committedBy': 'supervisor'},
      );
      await storage.append(record); // the same id, pending again
      await storage.compactThrough(0);
      expect(
        (await storage.readAll()).single.status,
        ZfaWalStatus.pending,
        reason: 'a stale commit line must not re-commit the record',
      );
    });
  });

  group('mutation serialization (#483)', () {
    test('concurrent appends share one tail check', () async {
      final segment = _CountingSegment();
      final storage = JsonlJournalStorage(segment);
      await Future.wait(<Future<void>>[
        storage.append(_record(1)),
        storage.append(_record(2, digest: 'e')),
      ]);
      expect(
        segment.reads,
        1,
        reason: 'the second append queues behind the first',
      );
      expect((await storage.readAll()).length, 2);
    });

    test('a failed mutation does not poison the queue', () async {
      final segment = InMemoryJournalSegment(utf8.encode('not json\n'));
      final storage = JsonlJournalStorage(segment);
      await expectLater(
        storage.compactThrough(0),
        throwsA(isA<StorageFailure>()),
      );
      await storage.append(_record(1));
      expect(
        utf8.decode(await segment.readBytes()),
        endsWith(_line(_recordLine(_record(1)))),
      );
    });

    test('a compaction interleaved with an append keeps the record', () async {
      final segment = _GatedSegment();
      final storage = JsonlJournalStorage(segment);
      await storage.append(_record(1));
      final gate = Completer<void>();
      segment.writeGate = gate;
      final compaction = storage.compactThrough(0);
      await pumpEventQueue();
      final appended = storage.append(_record(2, digest: 'e'));
      await pumpEventQueue();
      gate.complete();
      await compaction;
      await appended;
      expect((await storage.readAll()).map((record) => record.sequence), <int>[
        1,
        2,
      ]);
    });

    test('fsync and close queue behind a pending mutation', () async {
      final segment = _GatedSegment();
      final storage = JsonlJournalStorage(segment);
      await storage.append(_record(1));
      final gate = Completer<void>();
      segment.writeGate = gate;
      final compaction = storage.compactThrough(0);
      await pumpEventQueue();
      final flushed = storage.fsync();
      final closed = storage.close();
      await pumpEventQueue();
      expect(segment.events, <String>[
        'write',
      ], reason: 'flush and close wait for the gated compaction');
      gate.complete();
      await compaction;
      await flushed;
      await closed;
      expect(segment.events, <String>['write', 'written', 'fsync', 'close']);
    });

    test('a commit interleaved with a compaction is not lost', () async {
      final segment = _GatedSegment();
      final storage = JsonlJournalStorage(segment);
      final record = _record(1);
      await storage.append(record);
      final gate = Completer<void>();
      segment.writeGate = gate;
      final compaction = storage.compactThrough(0);
      await pumpEventQueue();
      final commit = storage.markCommitted(record.recordId);
      await pumpEventQueue();
      gate.complete();
      await compaction;
      await commit;
      expect((await storage.readAll()).single.status, ZfaWalStatus.committed);
    });
  });

  group('cache refresh (#483)', () {
    test('a read refreshes the ids and the max from the segment', () async {
      final segment = InMemoryJournalSegment();
      final storage = JsonlJournalStorage(segment);
      await storage.append(_record(1));
      expect(await storage.maxSequence(), 1); // hydrates the cache
      final higher = _record(5, digest: 'x');
      await JsonlJournalStorage(segment).append(higher); // external writer
      await storage.readAll(); // a read must refresh, not trust the cache
      expect(await storage.maxSequence(), 5);
      final before = await segment.readBytes();
      await storage.markCommitted(higher.recordId);
      expect(
        await segment.readBytes(),
        isNot(before),
        reason: 'the externally appended id is known after the refresh',
      );
    });

    test('a read in flight cannot undo an append id', () async {
      final segment = _GatedSegment();
      final storage = JsonlJournalStorage(segment);
      await storage.append(_record(1));
      expect(await storage.maxSequence(), 1); // hydrates the id cache
      final second = _record(2, digest: 'e');
      final gate = Completer<void>();
      segment.readGate = gate;
      final read = storage.readAll(); // holds a pre-append snapshot
      await pumpEventQueue();
      final appended = storage.append(second);
      await pumpEventQueue();
      gate.complete();
      await read;
      await appended;
      final before = await segment.peekBytes();
      await storage.markCommitted(second.recordId);
      expect(
        await segment.peekBytes(),
        isNot(before),
        reason: 'the in-flight read must not overwrite the appended id',
      );
    });

    test(
      'a compaction persists the monotonic max, not the decoded one',
      () async {
        final segment = InMemoryJournalSegment();
        final storage = JsonlJournalStorage(segment);
        await storage.append(_record(5));
        expect(await storage.maxSequence(), 5);
        // An external rewrite lowers the segment's max; the read keeps the
        // cache at 5, so the compaction must persist 5, not the decoded 1.
        await segment.writeBytes(
          utf8.encode(_line(_recordLine(_record(1, digest: 'z')))),
        );
        await storage.readAll();
        await storage.compactThrough(0);
        expect(
          await JsonlJournalStorage(segment).maxSequence(),
          5,
          reason: 'a reopened handle must never reuse a sequence',
        );
      },
    );

    test('a read never lowers the cached max', () async {
      final segment = InMemoryJournalSegment();
      final storage = JsonlJournalStorage(segment);
      await storage.append(_record(5));
      expect(await storage.maxSequence(), 5);
      await segment.writeBytes(
        utf8.encode(_line(_recordLine(_record(1, digest: 'z')))),
      );
      await storage.readAll();
      expect(
        await storage.maxSequence(),
        5,
        reason: 'a sequence is never reused',
      );
    });
  });

  group('pending retention across compaction (#626)', () {
    test('compactThrough(3) retains a pending record below the high-water mark '
        'and drops committed records, across reopen', () async {
      final segment = InMemoryJournalSegment();
      final storage = JsonlJournalStorage(segment);
      final committed1 = _record(
        1,
        digest: 'c1',
        status: ZfaWalStatus.committed,
      );
      final pending2 = _record(2, digest: 'p2'); // pending by default
      final committed3 = _record(
        3,
        digest: 'c3',
        status: ZfaWalStatus.committed,
      );
      await storage.append(committed1);
      await storage.append(pending2);
      await storage.append(committed3);
      expect(await storage.readUncommitted(), <ZfaWalRecord>[pending2]);

      await storage.compactThrough(3);

      // Committed records at or below 3 are gone; the pending record is
      // retained even though its sequence sits below the high-water mark.
      expect(await storage.readAll(), <ZfaWalRecord>[pending2]);
      expect(await storage.readUncommitted(), <ZfaWalRecord>[pending2]);
      expect(
        await storage.maxSequence(),
        greaterThanOrEqualTo(3),
        reason: 'a compacted sequence is never reused',
      );

      // A reopened handle over the same segment still sees the pending record.
      final reopened = JsonlJournalStorage(segment);
      expect(await reopened.readAll(), <ZfaWalRecord>[pending2]);
      expect(await reopened.readUncommitted(), <ZfaWalRecord>[pending2]);
    });

    test(
      'a retained pending record can be committed and then compacted away',
      () async {
        final segment = InMemoryJournalSegment();
        final storage = JsonlJournalStorage(segment);
        final committed1 = _record(
          1,
          digest: 'c1',
          status: ZfaWalStatus.committed,
        );
        final pending2 = _record(2, digest: 'p2');
        final committed3 = _record(
          3,
          digest: 'c3',
          status: ZfaWalStatus.committed,
        );
        await storage.append(committed1);
        await storage.append(pending2);
        await storage.append(committed3);
        await storage.compactThrough(3);
        expect((await storage.readAll()).single.recordId, pending2.recordId);

        // The retained pending id is still known: it can be committed.
        await storage.markCommitted(pending2.recordId);
        expect((await storage.readAll()).single.status, ZfaWalStatus.committed);
        expect(await storage.readUncommitted(), isEmpty);

        // It survives a reopen as committed...
        final reopened = JsonlJournalStorage(segment);
        expect(await reopened.readAll(), <ZfaWalRecord>[
          pending2.copyWith(status: ZfaWalStatus.committed),
        ]);

        // ...and is then compacted away on a subsequent compaction.
        await storage.compactThrough(3);
        expect(await storage.readAll(), isEmpty);
        expect(
          await storage.maxSequence(),
          greaterThanOrEqualTo(3),
          reason: 'the high-water mark survives the second compaction',
        );
      },
    );
  });

  group('a failed append that tears the tail re-checks it (#690)', () {
    test(
      'the next append truncates the partial line instead of fusing with it',
      () async {
        final segment = _PartialTailThrowSegment();
        final storage = JsonlJournalStorage(segment);
        await storage.append(_record(1));

        // The next append fails AFTER the segment persisted a prefix of its
        // line: a torn write the host reported as an error.
        segment.armPartialThrow();
        await expectLater(
          storage.append(_record(2)),
          throwsA(isA<StateError>()),
        );

        // The next append must re-check the tail, drop the partial line and
        // complete the journal. Without the `_tailChecked` reset the partial
        // line fuses with the new record and the journal reads back corrupt.
        await storage.append(_record(3));
        expect(
          (await storage.readAll()).map((record) => record.sequence),
          <int>[1, 3],
        );
      },
    );
  });
}

/// An [InMemoryJournalSegment] whose whole-segment read or write can be held
/// open, so a test can interleave another storage operation with it (#483).
final class _GatedSegment implements ZfaJournalSegment {
  _GatedSegment([List<int> bytes = const <int>[]])
    : _inner = InMemoryJournalSegment(bytes);

  final InMemoryJournalSegment _inner;

  /// The channel events in call order, so a test can assert what ran before
  /// what (`write`, `written`, `fsync`, `close`).
  final List<String> events = <String>[];

  /// When set, the next [writeBytes] waits for it before writing.
  Completer<void>? writeGate;

  /// When set, the next [readBytes] takes its snapshot immediately but returns
  /// it only after this completes — a read holding a pre-append snapshot.
  Completer<void>? readGate;

  /// The persisted bytes WITHOUT recording an event.
  Future<List<int>> peekBytes() => _inner.readBytes();

  @override
  Future<List<int>> readBytes() async {
    final bytes = await _inner.readBytes();
    final gate = readGate;
    readGate = null;
    if (gate != null) {
      await gate.future;
    }
    return bytes;
  }

  @override
  Future<void> writeBytes(List<int> bytes) async {
    events.add('write');
    final gate = writeGate;
    writeGate = null;
    if (gate != null) {
      await gate.future;
    }
    await _inner.writeBytes(bytes);
    events.add('written');
  }

  @override
  Future<void> appendBytes(List<int> bytes) => _inner.appendBytes(bytes);

  @override
  Future<void> fsync() async {
    events.add('fsync');
    await _inner.fsync();
  }

  @override
  Future<void> close() async {
    events.add('close');
    await _inner.close();
  }
}

/// An [InMemoryJournalSegment] that counts how often each channel is used, so
/// the append path's O(1) claim is measured instead of assumed.
final class _CountingSegment implements ZfaJournalSegment {
  _CountingSegment([List<int> bytes = const <int>[]])
    : _inner = InMemoryJournalSegment(bytes);

  final InMemoryJournalSegment _inner;
  int reads = 0;
  int rewrites = 0;
  int fsyncs = 0;
  int closes = 0;

  /// The persisted bytes WITHOUT counting as a storage read, so a test can
  /// compare the segment before/after an operation and still assert exact
  /// [readBytes] counts.
  Future<List<int>> peekBytes() => _inner.readBytes();

  @override
  Future<List<int>> readBytes() {
    reads += 1;
    return _inner.readBytes();
  }

  @override
  Future<void> writeBytes(List<int> bytes) {
    rewrites += 1;
    return _inner.writeBytes(bytes);
  }

  @override
  Future<void> appendBytes(List<int> bytes) => _inner.appendBytes(bytes);

  @override
  Future<void> fsync() {
    fsyncs += 1;
    return _inner.fsync();
  }

  @override
  Future<void> close() {
    closes += 1;
    return _inner.close();
  }
}

/// An [InMemoryJournalSegment] whose next [appendBytes] persists a prefix of
/// the line (no trailing newline) and then fails — a torn write reported as
/// an error, the crash window the journal's tail check exists for.
final class _PartialTailThrowSegment implements ZfaJournalSegment {
  final _inner = InMemoryJournalSegment();
  bool _armPartialThrow = false;

  /// The next [appendBytes] tears the line and fails; later appends succeed.
  void armPartialThrow() => _armPartialThrow = true;

  @override
  Future<List<int>> readBytes() => _inner.readBytes();

  @override
  Future<void> writeBytes(List<int> bytes) => _inner.writeBytes(bytes);

  @override
  Future<void> appendBytes(List<int> bytes) async {
    if (!_armPartialThrow) {
      await _inner.appendBytes(bytes);
      return;
    }
    _armPartialThrow = false;
    // A prefix without the trailing newline: not a complete line, so a correct
    // journal truncates it on the next tail check instead of fusing with it.
    await _inner.appendBytes(bytes.sublist(0, bytes.length - 1));
    throw StateError('simulated torn append');
  }

  @override
  Future<void> fsync() async => _inner.fsync();

  @override
  Future<void> close() async => _inner.close();
}
