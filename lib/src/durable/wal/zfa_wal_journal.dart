import 'package:meta/meta.dart';

import '../../runtime/failure/app_failure.dart';
import '../../runtime/failure/result.dart';
import '../../runtime/pipeline/zfa_middlewares.dart' show intentDigest;

/// The lifecycle state of one journaled intent (ZFC-014).
///
/// A record is born [pending] when the intent is appended and becomes
/// [committed] once the command it stands for has completed successfully. A
/// restart replays the [pending] tail; the [committed] prefix is the durable
/// history the replay must not re-run.
enum ZfaWalStatus { pending, committed }

/// One write-ahead-log record: a single journaled intent (ZFC-014).
///
/// A record is the durable unit of the journal. [sequence] is the
/// monotonically increasing position the journal assigned at [ZfaWalJournal.append];
/// [intentName] and [intentDigest] capture the intent's identity so a replay
/// can verify it is re-running the same command (the digest is the same
/// canonical digest the dedupe middleware keys on, ZFC-007); [status] is the
/// record's lifecycle state.
///
/// Records are immutable values with value equality, so two reads of the same
/// journal position compare equal regardless of when they were taken.
@immutable
final class ZfaWalRecord {
  /// Creates a record at [sequence] for an intent of [intentName] /
  /// [intentDigest] in [status].
  const ZfaWalRecord({
    required this.sequence,
    required this.intentName,
    required this.intentDigest,
    required this.status,
  });

  /// The monotonically increasing position assigned at append time.
  final int sequence;

  /// The journaled intent's runtime type name (or `'null'`).
  final String intentName;

  /// The canonical digest of the intent's meaning (ZFC-007).
  final String intentDigest;

  /// Whether the record is still pending replay or already committed.
  final ZfaWalStatus status;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ZfaWalRecord &&
          other.sequence == sequence &&
          other.intentName == intentName &&
          other.intentDigest == intentDigest &&
          other.status == status;

  @override
  int get hashCode => Object.hash(sequence, intentName, intentDigest, status);

  @override
  String toString() =>
      'ZfaWalRecord(sequence: $sequence, intentName: $intentName, '
      'status: $status)';
}

/// A deterministic, append-only write-ahead log of intents (ZFC-014).
///
/// The journal is the durable intent log a supervisor writes before it runs a
/// command: [append] stamps the next monotonic [sequence] and a [pending]
/// record, [commit] flips a record to [committed] once its command succeeded,
/// and [replay] / [recover] read the log back in the SAME order on every
/// host, process and run — that determinism is what makes a restart replay a
/// replay and not a re-execution of an arbitrary subset.
///
/// Recovery is **bounded**: [recover] returns at most `maxRecords` of the
/// pending tail, so a crash after a long outage replays a fixed-size window
/// per pass rather than the whole history at once.
///
/// [digest] defaults to the kernel's canonical [intentDigest] (ZFC-007); a
/// caller that keys the log on its own function injects it. The journal is
/// in-memory and pure-unit (AGENTS.md rule 5 — the kernel emits nothing at
/// runtime); a durability adapter wraps it, it does not subclass it.
final class ZfaWalJournal {
  /// Creates an empty journal keyed on [digest] (default [intentDigest]).
  ZfaWalJournal({String Function(Object? intent)? digest})
    : _digest = digest ?? intentDigest;

  final String Function(Object? intent) _digest;
  final List<ZfaWalRecord> _records = <ZfaWalRecord>[];
  final List<Object?> _intents = <Object?>[];
  int _nextSequence = 0;

  /// Whether the journal holds no record.
  bool get isEmpty => _records.isEmpty;

  /// The number of records in the journal.
  int get length => _records.length;

  /// The whole log as an unmodifiable snapshot in sequence order.
  List<ZfaWalRecord> get records => List<ZfaWalRecord>.unmodifiable(_records);

  /// The still-pending records, in sequence order (the replayable tail).
  List<ZfaWalRecord> get pending => List<ZfaWalRecord>.unmodifiable(
    _records.where((record) => record.status == ZfaWalStatus.pending),
  );

  /// Appends [intent] as a new [pending] record and returns it.
  ZfaWalRecord append(Object? intent) {
    final record = ZfaWalRecord(
      sequence: _nextSequence,
      intentName: intent?.runtimeType.toString() ?? 'null',
      intentDigest: _digest(intent),
      status: ZfaWalStatus.pending,
    );
    _nextSequence++;
    _records.add(record);
    _intents.add(intent);
    return record;
  }

  /// The intent originally appended at [sequence], or `null` when no record
  /// sits there. Recovery re-runs the handler against this live instance, so a
  /// replay replays the very command that was journaled (ZFC-014).
  ///
  /// The `null` return is deliberately ambiguous: it means EITHER an
  /// out-of-range [sequence] OR a valid record whose appended intent was
  /// itself `null` ([append] accepts `null`). A caller that must tell the two
  /// apart checks [length] / [records] for the sequence first. Recovery never
  /// hits the ambiguity — its loop only visits sequences drawn from [recover],
  /// which are always in range.
  Object? intentAt(int sequence) =>
      sequence >= 0 && sequence < _intents.length ? _intents[sequence] : null;

  /// Marks the record at [sequence] [committed], or returns a typed
  /// `wal.notFound` failure when no such record exists (AGENTS.md rule 4).
  Result<ZfaWalRecord, AppFailure> commit(int sequence) {
    for (var i = 0; i < _records.length; i++) {
      if (_records[i].sequence == sequence) {
        final committed = ZfaWalRecord(
          sequence: _records[i].sequence,
          intentName: _records[i].intentName,
          intentDigest: _records[i].intentDigest,
          status: ZfaWalStatus.committed,
        );
        _records[i] = committed;
        return Result<ZfaWalRecord, AppFailure>.ok(committed);
      }
    }
    return Result<ZfaWalRecord, AppFailure>.err(
      AppFailure.notFound(
        message: 'no WAL record at sequence $sequence',
        code: 'wal.notFound',
      ),
    );
  }

  /// Visits every record in sequence order — the deterministic replay.
  void replay(void Function(ZfaWalRecord record) visit) {
    for (final record in _records) {
      visit(record);
    }
  }

  /// Returns up to [maxRecords] of the pending tail in sequence order.
  ///
  /// A non-positive [maxRecords] is treated as unbounded (the whole pending
  /// tail), so the default [recover] replays everything still pending.
  List<ZfaWalRecord> recover({int maxRecords = 0}) {
    final pending = this.pending;
    if (maxRecords <= 0 || maxRecords >= pending.length) {
      return pending;
    }
    return pending.sublist(0, maxRecords);
  }
}
