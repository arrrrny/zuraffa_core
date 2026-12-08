import 'dart:convert';

import 'package:zorphy_annotation/zorphy_annotation.dart';
import 'package:zuraffa_core/runtime.dart';

part 'zfa_wal_journal.zorphy.dart';

enum ZfaWalStatus { pending, committed }

/// One write-ahead-log record: an intent's wire payload, journaled before the
/// intent runs so a crash can replay it (ZFC-014, #79 ruling Q14).
///
/// Value equality, `copyWith` and the wire codec come from the `@ZorphyValue`
/// archetype. [recordId] is the storage key every commit / compaction names.
@ZorphyValue()
@immutable
class $ZfaWalRecord {
  final int sequence;
  final String intentName;
  final String intentDigest;
  final Map<String, Object?> wirePayload;
  final bool replaySafe;
  final ZfaWalStatus status;

  const $ZfaWalRecord({
    required this.sequence,
    required this.intentName,
    required this.intentDigest,
    this.wirePayload = const <String, Object?>{},
    this.replaySafe = false,
    required this.status,
  });
}

/// Extension accessors over [ZfaWalRecord] that are DERIVED, never stored: the
/// archetype's field set is exactly the journaled payload, so the storage key
/// lives here instead of on the declaration (a getter on the declaration would
/// be generated as a persisted, wire-encoded field).
extension ZfaWalRecordKey on ZfaWalRecord {
  /// The storage key every commit / compaction names.
  String get recordId => 'wal-${_record.sequence}-${_record.intentDigest}';

  // The receiver is bound to a local before the interpolation: inside an
  // extension the BARE names resolve past the receiver to the generated class's
  // static members, which is how this getter once shipped a
  // `Closure: (Object?) => String` instead of the digest.
  ZfaWalRecord get _record => this;
}

/// Persistence contract for the write-ahead log.
abstract interface class ZfaJournalStorage {
  Future<void> append(ZfaWalRecord record);
  Future<void> markCommitted(
    String recordId, {
    Map<String, Object?>? commitMetadata,
  });
  Future<List<ZfaWalRecord>> readUncommitted();
  Future<List<ZfaWalRecord>> readAll();
  Future<void> compactThrough(int sequenceNumber);
  Future<int> maxSequence();
}

/// In-memory [ZfaJournalStorage] for proofs and tests.
final class InMemoryJournalStorage implements ZfaJournalStorage {
  final List<ZfaWalRecord> _records = <ZfaWalRecord>[];
  // Tracked apart from the live records: compaction drops records, but a WAL
  // sequence must never be reused, so the high-water mark survives it.
  int _highestSequence = 0;

  @override
  Future<void> append(ZfaWalRecord record) async {
    if (record.sequence > _highestSequence) {
      _highestSequence = record.sequence;
    }
    final index = _records.indexWhere(
      (candidate) => candidate.recordId == record.recordId,
    );
    if (index >= 0) {
      _records[index] = record;
    } else {
      _records.add(record);
    }
  }

  @override
  Future<void> markCommitted(
    String recordId, {
    Map<String, Object?>? commitMetadata,
  }) async {
    final index = _records.indexWhere(
      (candidate) => candidate.recordId == recordId,
    );
    if (index >= 0) {
      _records[index] = _records[index].copyWith(
        status: ZfaWalStatus.committed,
      );
    }
  }

  @override
  Future<List<ZfaWalRecord>> readUncommitted() async =>
      List<ZfaWalRecord>.unmodifiable(
        _records.where((record) => record.status == ZfaWalStatus.pending),
      );

  @override
  Future<List<ZfaWalRecord>> readAll() async =>
      List<ZfaWalRecord>.unmodifiable(_records);

  @override
  Future<void> compactThrough(int sequenceNumber) async {
    _records.removeWhere((record) => record.sequence <= sequenceNumber);
  }

  @override
  Future<int> maxSequence() async => _highestSequence;
}

/// The intent decoders a recovery sweep rehydrates journaled payloads with.
final class ZfaIntentRegistry {
  final Map<String, ZorphyIntentBase Function(Map<String, Object?>)> _decoders =
      <String, ZorphyIntentBase Function(Map<String, Object?>)>{};

  /// Registers [decode] for [intentName]; a second registration for the same
  /// name is rejected so a stale decoder can never shadow a live one.
  void register<I extends ZorphyIntentBase>({
    required String intentName,
    required I Function(Map<String, Object?> wire) decode,
  }) {
    if (_decoders.containsKey(intentName)) {
      throw ArgumentError.value(
        intentName,
        'intentName',
        'already registered in ZfaIntentRegistry',
      );
    }
    _decoders[intentName] = decode;
  }

  bool isRegistered(String intentName) => _decoders.containsKey(intentName);

  Result<ZorphyIntentBase, AppFailure> rehydrate(
    String intentName,
    Map<String, Object?> wirePayload,
  ) {
    final decoder = _decoders[intentName];
    if (decoder == null) {
      return Result<ZorphyIntentBase, AppFailure>.err(
        NotFoundFailure.fromTrusted(
          code: 'unregistered_wal_intent',
          isRetryable: false,
          message: 'No WAL intent decoder registered for "$intentName"',
        ),
      );
    }
    try {
      return Result<ZorphyIntentBase, AppFailure>.ok(decoder(wirePayload));
    } on AppFailure catch (failure) {
      return Result<ZorphyIntentBase, AppFailure>.err(failure);
    } catch (error) {
      return Result<ZorphyIntentBase, AppFailure>.err(
        StorageFailure.fromTrusted(
          code: 'corrupt_wal_intent_payload',
          isRetryable: false,
          message: 'Failed to rehydrate WAL intent "$intentName": $error',
        ),
      );
    }
  }
}

/// A write-ahead journal over [ZfaJournalStorage] (ZFC-014, #79 ruling Q9).
///
/// The journal is the durable half of the supervisor: `dispatch` writes a
/// pending record before an intent runs and commits it after, so a crash
/// leaves an uncommitted record `recover` can replay. Only the storage-backed
/// API exists — the legacy synchronous in-process list (`append` / `commit` /
/// `recover` returning records) is gone.
final class ZfaWalJournal {
  /// Creates a journal over [storage]; [registry] is optional so a writer
  /// that never recovers needs no decoders.
  ZfaWalJournal([ZfaJournalStorage? storage, this.registry])
    : storage = storage ?? InMemoryJournalStorage();

  final ZfaJournalStorage storage;
  final ZfaIntentRegistry? registry;

  /// Monotonic sequence allocation: the storage's max + 1, so numbering
  /// survives a reopen without a cached counter drifting.
  Future<int> _allocateSequence() async => (await storage.maxSequence()) + 1;

  /// Journals [wirePayload] for [intentName] as a pending record.
  Future<ZfaWalRecord> appendWire({
    required String intentName,
    required Map<String, Object?> wirePayload,
    bool replaySafe = false,
    String? intentDigest,
  }) async {
    final frozen = Map<String, Object?>.unmodifiable(wirePayload);
    final record = ZfaWalRecord.fromTrusted(
      sequence: await _allocateSequence(),
      intentName: intentName,
      intentDigest: intentDigest ?? computeIntentDigest(frozen),
      wirePayload: frozen,
      replaySafe: replaySafe,
      status: ZfaWalStatus.pending,
    );
    await storage.append(record);
    return record;
  }

  /// Journals [intent] through [encodeWire] under its runtime type name.
  ///
  /// The record's replay decision is the intent's own, read through
  /// [ZfaReplayDeclaringIntent.replaySafeOf] (zuraffa_core#154): an intent that
  /// declares nothing is journaled `replaySafe: false` — the crash-fence
  /// default, so an undeclared intent is never replayed by accident.
  Future<ZfaWalRecord> appendIntent(
    ZorphyIntentBase intent, {
    String? intentName,
    String? intentDigest,
    required Map<String, Object?> Function(ZorphyIntentBase intent) encodeWire,
  }) => appendWire(
    intentName: intentName ?? intent.runtimeType.toString(),
    wirePayload: encodeWire(intent),
    replaySafe: ZfaReplayDeclaringIntent.replaySafeOf(intent),
    intentDigest: intentDigest,
  );

  Future<void> markCommitted(
    String recordId, {
    Map<String, Object?>? commitMetadata,
  }) => storage.markCommitted(recordId, commitMetadata: commitMetadata);

  Future<List<ZfaWalRecord>> readUncommitted() => storage.readUncommitted();
  Future<List<ZfaWalRecord>> readAll() => storage.readAll();
  Future<void> compactThrough(int sequenceNumber) =>
      storage.compactThrough(sequenceNumber);

  /// Rehydrates the intent a pending [record] journaled, through the registry.
  Result<ZorphyIntentBase, AppFailure> resolveIntent(ZfaWalRecord record) {
    final activeRegistry = registry;
    if (activeRegistry == null) {
      return Result<ZorphyIntentBase, AppFailure>.err(
        NotFoundFailure.fromTrusted(
          code: 'missing_wal_intent_registry',
          isRetryable: false,
          message:
              'Cannot rehydrate "${record.intentName}" because ZfaWalJournal has no ZfaIntentRegistry configured',
        ),
      );
    }
    // The digest is what makes a rehydrated payload trustworthy: it was
    // computed over the intent's wire form when the record was journaled, so a
    // payload that no longer hashes to it was corrupted between the append and
    // the replay. Verify BEFORE the decoder runs — a decoder that accepts the
    // tampered payload would otherwise replay it (#114).
    final actualDigest = computeIntentDigest(record.wirePayload);
    if (actualDigest != record.intentDigest) {
      return Result<ZorphyIntentBase, AppFailure>.err(
        StorageFailure.fromTrusted(
          code: 'corrupt_wal_intent_payload',
          isRetryable: false,
          message:
              'WAL record "${record.recordId}" intentDigest mismatch: '
              'stored "${record.intentDigest}" but payload hashes to "$actualDigest"',
        ),
      );
    }
    return activeRegistry.rehydrate(record.intentName, record.wirePayload);
  }

  /// A canonical, order-independent, *stable* digest of a wire payload.
  ///
  /// The digest is persisted into [ZfaWalRecordKey.recordId] and documented as
  /// canonical, so it MUST be reproducible across the process restarts the WAL
  /// exists to survive. `String.hashCode` is per-isolate randomized in Dart and
  /// is therefore unusable here; this is a pure-Dart FNV-1a (64-bit) over the
  /// canonical JSON — no `crypto` dependency (which the Layer 1 dependency
  /// floor forbids), deterministic for the same input on every isolate/run.
  static String computeIntentDigest(Map<String, Object?> wire) {
    final canonical = _canonicalJson(wire);
    var hash = 0xcbf29ce484222325; // FNV offset basis (64-bit).
    const prime = 0x100000001b3; // FNV prime (64-bit).
    const mask = 0xFFFFFFFFFFFFFFFF; // 64-bit wrap.
    for (final unit in canonical.codeUnits) {
      hash ^= unit;
      // Multiply mod 2^64: the product wraps in Dart's 64-bit two's complement
      // representation, which is the modulo the algorithm asks for.
      hash = (hash * prime) & mask;
    }
    // `BigInt.toUnsigned(64)`: Dart's int is 64-bit *signed*, so the wrapped
    // product can be negative and `int.toRadixString` would prefix a '-' (a
    // 17-character digest that is no longer the documented hex key).
    // `int.toUnsigned(64)` cannot help — it is the identity for a 64-bit int —
    // so the two's complement goes through BigInt, and `padLeft` fills the
    // digests whose leading nibbles are zero.
    return BigInt.from(hash).toUnsigned(64).toRadixString(16).padLeft(16, '0');
  }

  static String _canonicalJson(Object? value) {
    if (value is Map) {
      final entries =
          value.entries
              .map(
                (entry) => MapEntry<String, String>(
                  jsonEncode(entry.key.toString()),
                  _canonicalJson(entry.value),
                ),
              )
              .toList()
            ..sort((a, b) => a.key.compareTo(b.key));
      return '{${entries.map((entry) => '${entry.key}:${entry.value}').join(',')}}';
    }
    if (value is List) return '[${value.map(_canonicalJson).join(',')}]';
    return jsonEncode(value);
  }
}
