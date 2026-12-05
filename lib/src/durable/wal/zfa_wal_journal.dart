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

/// One write-ahead-log record: a single journaled intent (ZFC-014, ZFC-023).
///
/// A record is the durable unit of the journal. [sequence] is the
/// monotonically increasing position the journal assigned at [ZfaWalJournal.append];
/// [intentName] and [intentDigest] capture the intent's identity so a replay
/// can verify it is re-running the same command (the digest is the same
/// canonical digest the dedupe middleware keys on, ZFC-007); [status] is the
/// record's lifecycle state.
///
/// [wirePayload] is the persisted encoding of the intent (ZFC-023): a restart
/// that cannot reach the original in-process instance rehydrates it from here
/// through a [ZfaIntentRegistry]. [replaySafe] marks whether the command may be
/// re-executed after a crash — [ZfaWalJournal.replayUncommitted] replays the
/// `replaySafe` prefix and halts on the first `unsafe` record rather than
/// double-applying it.
///
/// Records are immutable values with value equality, so two reads of the same
/// journal position compare equal regardless of when they were taken.
@immutable
final class ZfaWalRecord {
  /// Creates a record at [sequence] for an intent of [intentName] /
  /// [intentDigest] in [status] carrying [wirePayload] and [replaySafe].
  const ZfaWalRecord({
    required this.sequence,
    required this.intentName,
    required this.intentDigest,
    required this.status,
    this.wirePayload,
    this.replaySafe = false,
  });

  /// The monotonically increasing position assigned at append time.
  final int sequence;

  /// The journaled intent's runtime type name (or `'null'`).
  final String intentName;

  /// The canonical digest of the intent's meaning (ZFC-007).
  final String intentDigest;

  /// Whether the record is still pending replay or already committed.
  final ZfaWalStatus status;

  /// The persisted encoding of the intent, or `null` when none was captured.
  final Map<String, Object?>? wirePayload;

  /// Whether the command may be re-executed after a crash (ZFC-023).
  final bool replaySafe;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ZfaWalRecord &&
          other.sequence == sequence &&
          other.intentName == intentName &&
          other.intentDigest == intentDigest &&
          other.status == status &&
          other.wirePayload == wirePayload &&
          other.replaySafe == replaySafe;

  @override
  int get hashCode => Object.hash(
    sequence,
    intentName,
    intentDigest,
    status,
    wirePayload,
    replaySafe,
  );

  @override
  String toString() =>
      'ZfaWalRecord(sequence: $sequence, intentName: $intentName, '
      'status: $status, replaySafe: $replaySafe)';
}

/// The storage seam the [ZfaWalJournal] persists records through (ZFC-023).
///
/// The journal is the deterministic replay discipline; the storage is the
/// durable face it writes records behind. An in-memory adapter backs a single
/// process, a disk/wire adapter carries the log across restarts — the journal
/// above it is the same code either way (AGENTS.md rule 1, reflection-free).
abstract interface class ZfaJournalStorage {
  /// The highest [ZfaWalRecord.sequence] ever assigned, or `-1` when empty.
  ///
  /// A restart continues numbering from `maxSequence() + 1`, so two journals
  /// wired to the same storage never reuse a sequence.
  int maxSequence();

  /// Reads the record at [sequence], or `null` when none sits there.
  ZfaWalRecord? read(int sequence);

  /// Appends [record] at the next position.
  void append(ZfaWalRecord record);

  /// Inserts or replaces the record already stored at [record]'s sequence.
  void write(ZfaWalRecord record);

  /// Every record in sequence order.
  List<ZfaWalRecord> readAll();

  /// The still-pending records, in sequence order (the replayable tail).
  List<ZfaWalRecord> readPending();
}

/// An in-memory [ZfaJournalStorage] (ZFC-023).
///
/// The default seam: a single process holds the log in a list. A restart that
/// must replay across processes supplies its own [ZfaJournalStorage]; the
/// journal above it is unchanged.
final class InMemoryZfaJournalStorage implements ZfaJournalStorage {
  final List<ZfaWalRecord> _records = <ZfaWalRecord>[];

  @override
  int maxSequence() => _records.isEmpty ? -1 : _records.last.sequence;

  @override
  ZfaWalRecord? read(int sequence) {
    for (final record in _records) {
      if (record.sequence == sequence) {
        return record;
      }
    }
    return null;
  }

  @override
  void append(ZfaWalRecord record) => _records.add(record);

  @override
  void write(ZfaWalRecord record) {
    for (var i = 0; i < _records.length; i++) {
      if (_records[i].sequence == record.sequence) {
        _records[i] = record;
        return;
      }
    }
  }

  @override
  List<ZfaWalRecord> readAll() => List<ZfaWalRecord>.unmodifiable(_records);

  @override
  List<ZfaWalRecord> readPending() => List<ZfaWalRecord>.unmodifiable(
    _records.where((record) => record.status == ZfaWalStatus.pending),
  );
}

/// Rehydrates a journaled intent from its persisted record after a restart
/// (ZFC-023).
///
/// A same-process replay reads the live intent instance from the journal's
/// in-memory cache; a cross-process replay has no such instance and rebuilds it
/// from [ZfaWalRecord.wirePayload] through this registry. The kernel ships the
/// seam only (AGENTS.md rule 5 — it emits nothing at runtime); a generated
/// adapter maps a record back to its `@ZorphyIntent` leaf.
abstract interface class ZfaIntentRegistry {
  /// Rebuilds the intent [record] stands for, or `null` when it cannot.
  Object? rehydrate(ZfaWalRecord record);
}

/// A deterministic, append-only write-ahead log of intents (ZFC-014, ZFC-023).
///
/// The journal is the durable intent log a supervisor writes before it runs a
/// command: [append] stamps the next monotonic [sequence] and a [pending]
/// record, [commit] flips a record to [committed] once its command succeeded,
/// and [replay] / [recover] read the log back in the SAME order on every
/// host, process and run — that determinism is what makes a restart replay a
/// replay and not a re-execution of an arbitrary subset.
///
/// Records live behind a [ZfaJournalStorage] (default an in-memory one), so a
/// restart over the same storage continues numbering from `maxSequence() + 1`
/// and replays the same set the previous handle did. [intentAt] serves the
/// same-process cache first and falls back to [ZfaIntentRegistry.rehydrate] for
/// a record this process never appended.
///
/// Recovery is **bounded**: [recover] returns at most `maxRecords` of the
/// pending tail, so a crash after a long outage replays a fixed-size window
/// per pass rather than the whole history at once.
///
/// [digest] defaults to the kernel's canonical [intentDigest] (ZFC-007); a
/// caller that keys the log on its own function injects it. The journal is
/// pure-unit (AGENTS.md rule 5 — the kernel emits nothing at runtime); a
/// durability adapter wraps its storage, it does not subclass the journal.
final class ZfaWalJournal {
  /// Creates a journal over [storage] (default a fresh in-memory one) keyed on
  /// [digest] (default [intentDigest]).
  ///
  /// [encode] captures an intent's [ZfaWalRecord.wirePayload] at append time
  /// and [replaySafe] classifies whether it may be re-executed after a crash;
  /// [registry] rehydrates a record this process did not append. All default to
  /// the in-process behaviour (no wire payload, unsafe, cache-only).
  ZfaWalJournal({
    String Function(Object? intent)? digest,
    ZfaJournalStorage? storage,
    ZfaIntentRegistry? registry,
    Map<String, Object?>? Function(Object? intent)? encode,
    bool Function(Object? intent)? replaySafe,
  }) : _digest = digest ?? intentDigest,
       _storage = storage ?? InMemoryZfaJournalStorage(),
       _registry = registry,
       _encode = encode,
       _replaySafe = replaySafe;

  final String Function(Object? intent) _digest;
  final ZfaJournalStorage _storage;
  final ZfaIntentRegistry? _registry;
  final Map<String, Object?>? Function(Object? intent)? _encode;
  final bool Function(Object? intent)? _replaySafe;

  /// The same-process cache of appended intents, keyed by sequence.
  final Map<int, Object?> _intents = <int, Object?>{};

  /// The storage this journal persists records through.
  ZfaJournalStorage get storage => _storage;

  /// Whether the journal holds no record.
  bool get isEmpty => _storage.readAll().isEmpty;

  /// The number of records in the journal.
  int get length => _storage.readAll().length;

  /// The whole log as an unmodifiable snapshot in sequence order.
  List<ZfaWalRecord> get records => _storage.readAll();

  /// The still-pending records, in sequence order (the replayable tail).
  List<ZfaWalRecord> get pending => _storage.readPending();

  /// Appends [intent] as a new [pending] record and returns it.
  ///
  /// The sequence continues from the storage's `maxSequence() + 1`, so a
  /// journal reopened over a non-empty storage never reuses a position.
  ZfaWalRecord append(Object? intent) {
    final record = ZfaWalRecord(
      sequence: _storage.maxSequence() + 1,
      intentName: intent?.runtimeType.toString() ?? 'null',
      intentDigest: _digest(intent),
      status: ZfaWalStatus.pending,
      wirePayload: _encode?.call(intent),
      replaySafe: _replaySafe?.call(intent) ?? false,
    );
    _storage.append(record);
    _intents[record.sequence] = intent;
    return record;
  }

  /// The intent originally appended at [sequence], or `null` when none can be
  /// recovered. Recovery re-runs the handler against this live instance, so a
  /// replay replays the very command that was journaled (ZFC-014).
  ///
  /// The same-process cache is consulted first; a sequence this process never
  /// appended falls back to [ZfaIntentRegistry.rehydrate] (ZFC-023). The `null`
  /// return is deliberately ambiguous: it means EITHER an out-of-range
  /// [sequence] OR a valid record whose appended intent was itself `null`
  /// ([append] accepts `null`). A caller that must tell the two apart checks
  /// [length] / [records] for the sequence first.
  Object? intentAt(int sequence) {
    if (_intents.containsKey(sequence)) {
      return _intents[sequence];
    }
    final record = _storage.read(sequence);
    if (record == null) {
      return null;
    }
    return _registry?.rehydrate(record);
  }

  /// Marks the record at [sequence] [committed], or returns a typed
  /// `wal.notFound` failure when no such record exists (AGENTS.md rule 4).
  Result<ZfaWalRecord, AppFailure> commit(int sequence) {
    final record = _storage.read(sequence);
    if (record == null) {
      return Result<ZfaWalRecord, AppFailure>.err(
        AppFailure.notFound(
          message: 'no WAL record at sequence $sequence',
          code: 'wal.notFound',
        ),
      );
    }
    final committed = ZfaWalRecord(
      sequence: record.sequence,
      intentName: record.intentName,
      intentDigest: record.intentDigest,
      status: ZfaWalStatus.committed,
      wirePayload: record.wirePayload,
      replaySafe: record.replaySafe,
    );
    _storage.write(committed);
    return Result<ZfaWalRecord, AppFailure>.ok(committed);
  }

  /// Visits every record in sequence order — the deterministic replay.
  void replay(void Function(ZfaWalRecord record) visit) {
    for (final record in _storage.readAll()) {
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

  /// Replays the `replaySafe` pending prefix and halts on the first `unsafe`
  /// record (ZFC-023).
  ///
  /// Returns the pending records that are safe to re-execute, in sequence
  /// order. The first pending record whose [ZfaWalRecord.replaySafe] is false
  /// aborts the replay with a non-retryable [InterruptedFailure] (code
  /// `wal_unsafe_intent_interrupted`): re-running an unsafe command after a
  /// crash could double-apply its side effect, so the journal refuses rather
  /// than guess.
  Result<List<ZfaWalRecord>, AppFailure> replayUncommitted() {
    final replayed = <ZfaWalRecord>[];
    for (final record in _storage.readPending()) {
      if (!record.replaySafe) {
        return Result<List<ZfaWalRecord>, AppFailure>.err(
          InterruptedFailure.fromTrusted(
            message:
                'interrupted unsafe WAL intent at sequence ${record.sequence}',
            isRetryable: false,
            code: 'wal_unsafe_intent_interrupted',
          ),
        );
      }
      replayed.add(record);
    }
    return Result<List<ZfaWalRecord>, AppFailure>.ok(
      List<ZfaWalRecord>.unmodifiable(replayed),
    );
  }
}
