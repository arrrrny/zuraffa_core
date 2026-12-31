import 'dart:convert';
import 'dart:math' as math;

import 'package:meta/meta.dart';

import '../../runtime/failure/app_failure.dart';
import 'zfa_wal_journal.dart';

/// The byte segment a [JsonlJournalStorage] persists its JSONL journal into.
///
/// The kernel is platform-agnostic (`dart:io` lives only in the link tier), so
/// the file handle is a host concern behind this seam: a host supplies a
/// segment over its own file system, a test supplies [InMemoryJournalSegment].
/// One segment is one journal, and a fresh [JsonlJournalStorage] over the same
/// segment reopens the same journal.
///
/// The journal's crash safety rests on two assumptions a host implementation
/// must keep:
/// - [writeBytes] persists in order: a torn write may leave only a prefix of
///   the new bytes, never a later byte without the earlier ones. Replay
///   discards an unterminated tail on that premise; a non-atomic replace that
///   reorders bytes would lose complete records, not just the tail.
/// - One writer owns a segment at a time. The journal appends and commits with
///   read-modify-write, so a second concurrent writer would lose updates.
///
/// The segment is intentionally whole-file [readBytes] / [writeBytes] pair
/// plus an append channel: a journal that only rewrites the whole segment costs
/// O(n²) bytes copied for n records, so a host appends through [appendBytes]
/// and the journal's write path never reads the segment back.
abstract interface class ZfaJournalSegment {
  /// The whole segment, exactly as persisted.
  Future<List<int>> readBytes();

  /// Replaces the whole segment with [bytes].
  Future<void> writeBytes(List<int> bytes);

  /// Appends [bytes] at the end of the segment.
  ///
  /// The cost is the appended bytes, not the segment: a file-backed host keeps
  /// an append handle open. The same ordering guarantee as [writeBytes]
  /// applies (a torn append leaves a prefix, never a later byte without an
  /// earlier one).
  Future<void> appendBytes(List<int> bytes);

  /// Flushes every written byte to durable storage.
  ///
  /// A no-op is legitimate for a segment that is already durable (the
  /// in-memory one); a file-backed host forwards to `fsync`.
  Future<void> fsync();

  /// Releases the segment's handle. Idempotent.
  Future<void> close();
}

/// An in-memory [ZfaJournalSegment] for proofs and tests.
///
/// It keeps the bytes a real file would, so a torn write or a corrupted record
/// can be injected at the byte level and read back by a new storage handle.
/// It holds no handle: [fsync] and [close] are no-ops.
final class InMemoryJournalSegment implements ZfaJournalSegment {
  InMemoryJournalSegment([List<int> bytes = const <int>[]])
    : _bytes = List<int>.of(bytes);

  List<int> _bytes;

  @override
  Future<List<int>> readBytes() async => List<int>.unmodifiable(_bytes);

  @override
  Future<void> writeBytes(List<int> bytes) async {
    _bytes = List<int>.of(bytes);
  }

  @override
  Future<void> appendBytes(List<int> bytes) async {
    _bytes.addAll(bytes);
  }

  @override
  Future<void> fsync() async {}

  @override
  Future<void> close() async {}
}

/// A [ZfaJournalStorage] over a JSON-lines segment (zuraffa_core#272).
///
/// Each journaled record is one `\n`-terminated JSON line, a commit is an
/// appended commit line naming the record id, and a compaction rewrites the
/// segment with the retained records behind a high-water line. The append-only
/// shape is what makes a torn write safe: a crash mid-append leaves a partial
/// line at the END of the segment, so replay discards it and keeps every
/// complete line before it.
///
/// A complete line that does not decode is corruption, not a torn write, and it
/// fails closed with a [StorageFailure] (`corrupt_wal_record`) carrying the
/// record id when the line still exposes one.
final class JsonlJournalStorage
    implements ZfaJournalStorage, ZfaJournalStorageDurability {
  /// Creates a journal over [segment].
  JsonlJournalStorage(this.segment);

  /// The byte segment this journal persists into.
  final ZfaJournalSegment segment;

  static const int _lineFeed = 0x0A;
  static const String _recordKind = 'record';
  static const String _commitKind = 'commit';
  static const String _metaKind = 'meta';

  /// Matches the record id a line still exposes after its JSON stopped
  /// decoding. Compiled once: the error path must not pay a compile per read.
  static final RegExp _recordIdPattern = RegExp(r'"recordId":"([^"]+)"');

  /// Appends raw [bytes] to the segment, bypassing the record encoder.
  ///
  /// This is the test seam for byte-level damage: a test can append a partial
  /// line (a torn write) or a malformed one (a corrupted record) and prove how
  /// replay treats it. Production writes go through [append] /
  /// [markCommitted] / [compactThrough]. The tail check is invalidated,
  /// since these bytes may not end on a line boundary.
  @visibleForTesting
  Future<void> appendRaw(List<int> bytes) async {
    _tailChecked = false;
    // Injected bytes may hold records the index has never seen (or damage the
    // ones it has): the next read rebuilds it from the segment.
    _cachedMaxSequence = null;
    _knownRecordIds = null;
    await segment.appendBytes(bytes);
  }

  /// Whether the unterminated tail has been checked for this handle
  /// (zuraffa_core#345).
  ///
  /// Every append used to read the whole segment back just to find the last
  /// line feed, which made journaling n records O(n²). The check runs once per
  /// handle: [ZfaJournalSegment.appendBytes] always appends at the end, so the
  /// tail's position is never needed again, and this is a flag rather than a
  /// running offset — an offset nothing reads is arithmetic nothing can grade.
  /// [writeBytes]-based operations ([compactThrough], [appendRaw]) set it.
  bool _tailChecked = false;

  /// The highest sequence this handle has decoded, or `null` before its first
  /// segment read (zuraffa_core#433).
  ///
  /// The append path asks the storage for the max on EVERY record (sequence
  /// allocation is max + 1), and each answer used to decode the whole segment
  /// from byte 0: O(n²) JSON parsing for n records. Refreshed from the segment
  /// by [_read] and advanced monotonically by [append]: a sequence is never
  /// reused, not even after [compactThrough] drops its record, so a read that
  /// decodes a lower max (an external rewrite) never lowers this (zuraffa_core#483).
  int? _cachedMaxSequence;

  /// The record ids this handle has decoded, or `null` before its first
  /// segment read (zuraffa_core#433).
  ///
  /// [markCommitted] only needs to know whether an id exists, and asking the
  /// segment made every commit a full re-read. Rebuilt from the segment by
  /// [_read] (the segment is authoritative: another handle may have written
  /// since the last read), extended by [append], and rebuilt by
  /// [compactThrough] (the ids it dropped are gone).
  Set<String>? _knownRecordIds;

  /// The ordered tail every mutating operation runs behind (zuraffa_core#483).
  ///
  /// The mutations are read-modify-write paths that interleave destructively:
  /// a [compactThrough] that read the segment while an [append] was in flight
  /// rewrote its pre-append snapshot OVER the new record, and a
  /// [markCommitted] racing one could commit a record the compaction was about
  /// to drop. [ZfaWalJournal] serializes the calls it makes, but a direct
  /// caller of this class has no such tail, so the storage keeps its own.
  Future<void> _mutationTail = Future<void>.value();

  /// Queues [operation] behind every mutation already queued.
  ///
  /// The tail swallows failures so one failed operation cannot poison the
  /// operations queued after it; the returned future still reports the
  /// failure to [operation]'s caller.
  Future<T> _serialized<T>(Future<T> Function() operation) {
    final result = _mutationTail.then((_) => operation());
    _mutationTail = result.then<void>((_) {}, onError: (Object _) {});
    return result;
  }

  /// Flushes the segment to durable storage.
  ///
  /// Queued like a mutation: its contract is to flush every written byte, so it
  /// must not run ahead of writes still waiting on the tail.
  @override
  Future<void> fsync() => _serialized(segment.fsync);

  /// Releases the segment's handle.
  ///
  /// Queued like a mutation so it cannot close the handle under a queued write.
  @override
  Future<void> close() => _serialized(segment.close);

  @override
  Future<void> append(ZfaWalRecord record) =>
      _serialized(() => _appendNow(record));

  Future<void> _appendNow(ZfaWalRecord record) async {
    await _appendLine(_recordLine(record));
    // Only an already-hydrated index is advanced: on a fresh handle the max is
    // UNKNOWN (the segment may hold higher sequences than this record), and
    // guessing it from this append would let the next allocation reuse one.
    final cached = _cachedMaxSequence;
    if (cached != null && record.sequence > cached) {
      _cachedMaxSequence = record.sequence;
    }
    _knownRecordIds?.add(record.recordId);
  }

  @override
  Future<void> markCommitted(
    String recordId, {
    Map<String, Object?>? commitMetadata,
  }) => _serialized(
    () => _markCommittedNow(recordId, commitMetadata: commitMetadata),
  );

  Future<void> _markCommittedNow(
    String recordId, {
    Map<String, Object?>? commitMetadata,
  }) async {
    // A commit names an existing record: an unknown id is a no-op, exactly as
    // InMemoryJournalStorage treats it. Appending the marker anyway would let
    // it commit a DIFFERENT record later appended under the same id.
    if (_knownRecordIds == null) {
      await _read();
    }
    if (!_knownRecordIds!.contains(recordId)) {
      return;
    }
    await _appendLine(_commitLine(recordId, commitMetadata));
  }

  Map<String, Object?> _commitLine(
    String recordId,
    Map<String, Object?>? commitMetadata,
  ) => <String, Object?>{
    'kind': _commitKind,
    'recordId': recordId,
    'commitMetadata': ?commitMetadata,
  };

  // The read paths run on the same tail as the mutations: [_read] rebuilds the
  // id and max caches from the segment, so a read interleaved with an append
  // could assign its pre-append snapshot over the id the append just added
  // (#483). Serialized, a read's snapshot and its cache refresh are one step.

  @override
  Future<List<ZfaWalRecord>> readAll() =>
      _serialized(() async => (await _read()).records);

  @override
  Future<List<ZfaWalRecord>> readUncommitted() => _serialized(() async {
    final records = (await _read()).records;
    return List<ZfaWalRecord>.unmodifiable(
      records.where((record) => record.status == ZfaWalStatus.pending),
    );
  });

  @override
  Future<int> maxSequence() => _serialized(() async {
    final cached = _cachedMaxSequence;
    if (cached != null) {
      return cached;
    }
    return (await _read()).maxSequence;
  });

  @override
  Future<void> compactThrough(int sequenceNumber) =>
      _serialized(() => _compactThroughNow(sequenceNumber));

  Future<void> _compactThroughNow(int sequenceNumber) async {
    final contents = await _read();
    final retained = <ZfaWalRecord>[
      for (final record in contents.records)
        if (record.sequence > sequenceNumber ||
            record.status == ZfaWalStatus.pending)
          record,
    ];
    final commitMetadata = contents.commitMetadata;
    final buffer = <int>[
      ..._encodeLine(<String, Object?>{
        'kind': _metaKind,
        // [_read] just ran, so the cache is hydrated and never below the
        // decoded max: persisting the decoded value would let a reopened
        // handle reuse a sequence an earlier read already observed (#483).
        'maxSequence': _cachedMaxSequence ?? contents.maxSequence,
      }),
      for (final record in retained) ...[
        ..._encodeLine(_recordLine(record)),
        // A record's own wire does not carry the commit metadata, so a
        // retained commit keeps its commit line: replay restores the metadata
        // after the compaction (#483). A re-appended pending record has none.
        if (record.status == ZfaWalStatus.committed)
          if (commitMetadata[record.recordId] case final metadata?)
            ..._encodeLine(_commitLine(record.recordId, metadata)),
      ],
    ];
    await segment.writeBytes(buffer);
    _tailChecked = true;
    // The written segment holds exactly the retained records: the compacted
    // ids must stop answering markCommitted, or a commit for a dropped record
    // would be appended under an id that no longer exists. The max is left
    // alone: the meta line keeps it, and it only ever grows.
    _knownRecordIds = <String>{for (final record in retained) record.recordId};
  }

  Future<_JournalContents> _read() async {
    final contents = _decode(await segment.readBytes());
    // The segment is authoritative: another handle may have written (or
    // compacted) since the cache was hydrated, so the ids are rebuilt and the
    // max advances monotonically (a sequence is never reused, zuraffa_core#483).
    _knownRecordIds = <String>{
      for (final record in contents.records) record.recordId,
    };
    _cachedMaxSequence = math.max(
      _cachedMaxSequence ?? 0,
      contents.maxSequence,
    );
    return contents;
  }

  Map<String, Object?> _recordLine(ZfaWalRecord record) => <String, Object?>{
    'kind': _recordKind,
    'recordId': record.recordId,
    'record': record.toWire(),
  };

  List<int> _encodeLine(Map<String, Object?> json) =>
      utf8.encode('${jsonEncode(json)}\n');

  /// Appends one encoded line, first discarding an unterminated tail.
  ///
  /// A torn write leaves partial bytes at the end of the segment; appending
  /// behind them would fuse them with the new line and turn a recoverable
  /// journal into a corrupt one. Replay already ignores that tail, so it is
  /// dropped here rather than carried forward.
  ///
  /// The tail check runs once per handle ([_tailChecked]); after it, an append
  /// is [ZfaJournalSegment.appendBytes] of the new line alone.
  Future<void> _appendLine(Map<String, Object?> json) async {
    await _ensureTailChecked();
    final line = _encodeLine(json);
    try {
      await segment.appendBytes(line);
    } on Object {
      // A failed append may have torn the tail — a prefix of the line
      // persisted before the error. The cached offset is stale until the next
      // append re-checks and truncates it, so invalidate it instead of
      // appending behind the partial line (#690).
      _tailChecked = false;
      rethrow;
    }
  }

  /// Checks the unterminated tail once per handle, truncating it.
  Future<void> _ensureTailChecked() async {
    if (_tailChecked) return;
    final existing = await segment.readBytes();
    final lastLineFeed = existing.lastIndexOf(_lineFeed);
    final valid = lastLineFeed < 0 ? 0 : lastLineFeed + 1;
    if (existing.length != valid) {
      await segment.writeBytes(existing.sublist(0, valid));
    }
    _tailChecked = true;
  }

  _JournalContents _decode(List<int> bytes) {
    // Everything after the last line feed is an unterminated tail: a torn
    // append has no complete line, so it is discarded and the committed prefix
    // before it replays intact.
    final lastLineFeed = bytes.lastIndexOf(_lineFeed);
    if (lastLineFeed < 0) {
      return const _JournalContents(
        <ZfaWalRecord>[],
        0,
        <String, Map<String, Object?>>{},
      );
    }
    final records = <String, ZfaWalRecord>{};
    final commitMetadata = <String, Map<String, Object?>>{};
    var maxSequence = 0;
    var lineNumber = 0;
    for (final line in _decodeLines(bytes, lastLineFeed)) {
      lineNumber += 1;
      if (line.isEmpty) {
        continue;
      }
      final decoded = _tryDecode(line);
      if (decoded is! Map<String, Object?>) {
        throw _corrupt(lineNumber, _recordIdIn(line));
      }
      final kind = decoded['kind'];
      if (kind == _recordKind) {
        final recordId = decoded['recordId'];
        if (recordId is! String) {
          throw _corrupt(lineNumber, null);
        }
        final wire = decoded['record'];
        if (wire is! Map<String, Object?>) {
          throw _corrupt(lineNumber, recordId);
        }
        final record = ZfaWalRecord.fromWire(wire).fold(
          (value) => value,
          (error) => throw _corrupt(lineNumber, recordId),
        );
        records[recordId] = record;
        if (record.sequence > maxSequence) {
          maxSequence = record.sequence;
        }
      } else if (kind == _commitKind) {
        final recordId = decoded['recordId'];
        if (recordId is! String) {
          throw _corrupt(lineNumber, null);
        }
        final metadata = decoded['commitMetadata'];
        if (metadata is Map<String, Object?>) {
          commitMetadata[recordId] = metadata;
        } else if (metadata != null) {
          // Present but malformed is corruption, not a legacy line: dropping
          // it would replay a damaged commit as if it carried no metadata.
          throw _corrupt(lineNumber, recordId);
        }
        final record = records[recordId];
        if (record != null) {
          records[recordId] = record.copyWith(status: ZfaWalStatus.committed);
        }
      } else if (kind == _metaKind) {
        final highWater = decoded['maxSequence'];
        if (highWater is! int) {
          throw _corrupt(lineNumber, null);
        }
        if (highWater > maxSequence) {
          maxSequence = highWater;
        }
      } else {
        throw _corrupt(lineNumber, null);
      }
    }
    return _JournalContents(
      List<ZfaWalRecord>.unmodifiable(records.values),
      maxSequence,
      commitMetadata,
    );
  }

  /// Decodes the complete lines in `bytes[0..end)` strictly.
  ///
  /// A line that is not valid UTF-8 is corruption, not a torn write: decoding
  /// it malformed would let a damaged byte inside a JSON string survive as
  /// U+FFFD and be read back as ALTERED data instead of failing closed. The
  /// first such line throws with its line number and, when the damaged line
  /// still exposes one, its record id.
  List<String> _decodeLines(List<int> bytes, int end) {
    final lines = <String>[];
    var start = 0;
    for (var index = 0; index <= end; index += 1) {
      if (index < end && bytes[index] != _lineFeed) {
        continue;
      }
      final lineBytes = bytes.sublist(start, index);
      try {
        lines.add(utf8.decode(lineBytes));
      } on FormatException {
        throw _corrupt(
          lines.length + 1,
          _recordIdIn(utf8.decode(lineBytes, allowMalformed: true)),
        );
      }
      start = index + 1;
    }
    return lines;
  }

  Object? _tryDecode(String line) {
    try {
      return jsonDecode(line);
    } on FormatException {
      return null;
    }
  }

  /// The record id a line still exposes after its JSON stopped decoding.
  ///
  /// Best effort by design: it assumes the compact encoding `jsonEncode`
  /// emits (`"recordId":"…"`, no spaces) and takes the FIRST match, so a line
  /// whose top-level recordId is missing but whose nested payload carries one
  /// may report the nested id. It only enriches an error message; nothing
  /// keys off it.
  String? _recordIdIn(String line) =>
      _recordIdPattern.firstMatch(line)?.group(1);

  StorageFailure _corrupt(int lineNumber, String? recordId) =>
      StorageFailure.fromTrusted(
        code: 'corrupt_wal_record',
        isRetryable: false,
        message: recordId == null
            ? 'Corrupt WAL journal record at line $lineNumber'
            : 'Corrupt WAL journal record "$recordId" at line $lineNumber',
      );
}

/// The records, sequence high-water mark and commit metadata a JSONL segment
/// holds.
final class _JournalContents {
  const _JournalContents(this.records, this.maxSequence, this.commitMetadata);

  final List<ZfaWalRecord> records;
  final int maxSequence;

  /// The metadata each commit line carried, by record id. It has no home on
  /// [ZfaWalRecord] (the archetype is exactly the journaled payload), so the
  /// decoded journal keeps it here for compaction to re-emit (#483).
  final Map<String, Map<String, Object?>> commitMetadata;
}
