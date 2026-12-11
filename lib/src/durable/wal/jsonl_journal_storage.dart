import 'dart:convert';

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
abstract interface class ZfaJournalSegment {
  /// The whole segment, exactly as persisted.
  Future<List<int>> readBytes();

  /// Replaces the whole segment with [bytes].
  Future<void> writeBytes(List<int> bytes);
}

/// An in-memory [ZfaJournalSegment] for proofs and tests.
///
/// It keeps the bytes a real file would, so a torn write or a corrupted record
/// can be injected at the byte level and read back by a new storage handle.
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
final class JsonlJournalStorage implements ZfaJournalStorage {
  /// Creates a journal over [segment].
  JsonlJournalStorage(this.segment);

  /// The byte segment this journal persists into.
  final ZfaJournalSegment segment;

  static const int _lineFeed = 0x0A;
  static const String _recordKind = 'record';
  static const String _commitKind = 'commit';
  static const String _metaKind = 'meta';

  /// Appends raw [bytes] to the segment, bypassing the record encoder.
  ///
  /// This is the test seam for byte-level damage: a test can append a partial
  /// line (a torn write) or a malformed one (a corrupted record) and prove how
  /// replay treats it. Production writes go through [append] /
  /// [markCommitted] / [compactThrough].
  @visibleForTesting
  Future<void> appendRaw(List<int> bytes) async {
    final existing = await segment.readBytes();
    await segment.writeBytes(<int>[...existing, ...bytes]);
  }

  @override
  Future<void> append(ZfaWalRecord record) => _appendLine(_recordLine(record));

  @override
  Future<void> markCommitted(
    String recordId, {
    Map<String, Object?>? commitMetadata,
  }) async {
    // A commit names an existing record: an unknown id is a no-op, exactly as
    // InMemoryJournalStorage treats it. Appending the marker anyway would let
    // it commit a DIFFERENT record later appended under the same id.
    final contents = await _read();
    final known = contents.records.any((record) => record.recordId == recordId);
    if (!known) {
      return;
    }
    await _appendLine(<String, Object?>{
      'kind': _commitKind,
      'recordId': recordId,
    });
  }

  @override
  Future<List<ZfaWalRecord>> readAll() async => (await _read()).records;

  @override
  Future<List<ZfaWalRecord>> readUncommitted() async {
    final records = (await _read()).records;
    return List<ZfaWalRecord>.unmodifiable(
      records.where((record) => record.status == ZfaWalStatus.pending),
    );
  }

  @override
  Future<int> maxSequence() async => (await _read()).maxSequence;

  @override
  Future<void> compactThrough(int sequenceNumber) async {
    final contents = await _read();
    final buffer = <int>[
      ..._encodeLine(<String, Object?>{
        'kind': _metaKind,
        'maxSequence': contents.maxSequence,
      }),
    ];
    for (final record in contents.records) {
      if (record.sequence > sequenceNumber) {
        buffer.addAll(_encodeLine(_recordLine(record)));
      }
    }
    await segment.writeBytes(buffer);
  }

  Future<_JournalContents> _read() async => _decode(await segment.readBytes());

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
  Future<void> _appendLine(Map<String, Object?> json) async {
    final existing = await segment.readBytes();
    final lastLineFeed = existing.lastIndexOf(_lineFeed);
    final prefix = lastLineFeed < 0
        ? const <int>[]
        : existing.sublist(0, lastLineFeed + 1);
    await segment.writeBytes(<int>[...prefix, ..._encodeLine(json)]);
  }

  _JournalContents _decode(List<int> bytes) {
    // Everything after the last line feed is an unterminated tail: a torn
    // append has no complete line, so it is discarded and the committed prefix
    // before it replays intact.
    final lastLineFeed = bytes.lastIndexOf(_lineFeed);
    if (lastLineFeed < 0) {
      return const _JournalContents(<ZfaWalRecord>[], 0);
    }
    final text = utf8.decode(
      bytes.sublist(0, lastLineFeed),
      allowMalformed: true,
    );
    final records = <String, ZfaWalRecord>{};
    var maxSequence = 0;
    var lineNumber = 0;
    for (final line in text.split('\n')) {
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
    );
  }

  Object? _tryDecode(String line) {
    try {
      return jsonDecode(line);
    } on FormatException {
      return null;
    }
  }

  /// The record id a line still exposes after its JSON stopped decoding.
  String? _recordIdIn(String line) =>
      RegExp(r'"recordId":"([^"]+)"').firstMatch(line)?.group(1);

  StorageFailure _corrupt(int lineNumber, String? recordId) =>
      StorageFailure.fromTrusted(
        code: 'corrupt_wal_record',
        isRetryable: false,
        message: recordId == null
            ? 'Corrupt WAL journal record at line $lineNumber'
            : 'Corrupt WAL journal record "$recordId" at line $lineNumber',
      );
}

/// The records and sequence high-water mark a JSONL segment holds.
final class _JournalContents {
  const _JournalContents(this.records, this.maxSequence);

  final List<ZfaWalRecord> records;
  final int maxSequence;
}
