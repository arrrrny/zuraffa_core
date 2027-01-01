import 'package:zorphy_annotation/zorphy_annotation.dart';
import 'package:zuraffa_core/runtime.dart';

import '../canonical_json.dart';
import '../profile/zfa_profile_scope.dart';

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
/// A [ZfaJournalStorage] that can push its written bytes to durable media.
///
/// [ZfaWalJournal.flush] calls [fsync] once the append tail settles, so a
/// coordinated shutdown leaves nothing of an accepted record in the OS write
/// cache. A storage that does not implement this is either already durable or
/// cannot say, and its flush is the append tail alone.
abstract interface class ZfaJournalStorageDurability {
  /// Flushes every written byte to durable storage.
  Future<void> fsync();

  /// Releases the storage's handle. Idempotent.
  Future<void> close();
}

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
final class InMemoryJournalStorage
    implements ZfaJournalStorage, ZfaProfileScoped<ZfaJournalStorage> {
  InMemoryJournalStorage({this._profileScope = ZfaProfileScope.root})
    : _states = <ZfaProfileScope, _JournalState>{},
      _handles = <ZfaProfileScope, InMemoryJournalStorage>{} {
    _handles[_profileScope] = this;
  }

  InMemoryJournalStorage._(this._states, this._profileScope, this._handles) {
    _handles[_profileScope] = this;
  }

  final Map<ZfaProfileScope, _JournalState> _states;

  /// Every handle of this storage family, root included: one scope is one
  /// storage instance whichever handle resolves it, so `forProfile(s)` and
  /// `forProfile(other).forProfile(s)` answer the same instance over the same
  /// data (issue #675).
  final Map<ZfaProfileScope, InMemoryJournalStorage> _handles;

  final ZfaProfileScope _profileScope;

  @override
  ZfaProfileScope get profileScope => _profileScope;

  @override
  ZfaJournalStorage forProfile(ZfaProfileScope scope) {
    if (scope == _profileScope) return this;
    final cached = _handles[scope];
    if (cached != null) return cached;
    return InMemoryJournalStorage._(_states, scope, _handles);
  }

  _JournalState get _state =>
      _states.putIfAbsent(_profileScope, _JournalState.new);

  List<ZfaWalRecord> get _records => _state.records;
  // Tracked apart from the live records: compaction drops records, but a WAL
  // sequence must never be reused, so the high-water mark survives it.
  int get _highestSequence => _state.highestSequence;
  set _highestSequence(int value) => _state.highestSequence = value;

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
    // #811 / #2335: drop committed records at/below the boundary but RETAIN
    // pending ones (an in-flight intent must not be compacted away).
    _records.removeWhere(
      (record) =>
          record.sequence <= sequenceNumber &&
          record.status != ZfaWalStatus.pending,
    );
  }

  @override
  Future<int> maxSequence() async => _highestSequence;
}

/// One profile's journal inside an [InMemoryJournalStorage].
final class _JournalState {
  final List<ZfaWalRecord> records = <ZfaWalRecord>[];
  int highestSequence = 0;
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
    } on Object catch (error) {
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
final class ZfaWalJournal implements ZfaProfileScoped<ZfaWalJournal> {
  /// Creates a journal over [storage]; [registry] is optional so a writer
  /// that never recovers needs no decoders.
  ZfaWalJournal([ZfaJournalStorage? storage, ZfaIntentRegistry? registry])
    : this._(
        storage ?? InMemoryJournalStorage(),
        registry,
        <ZfaProfileScope, ZfaWalJournal>{},
      );

  ZfaWalJournal._(this.storage, this.registry, this._handles) {
    // Every handle registers itself in the shared cache, root included: one
    // scope is one journal whichever handle resolves it, so `forProfile(s)`
    // and `forProfile(other).forProfile(s)` answer the same instance — which
    // is what serializes concurrent appends behind one tail (issue #675,
    // re-opening #433).
    _handles[profileScope] = this;
  }

  final ZfaJournalStorage storage;
  final ZfaIntentRegistry? registry;

  /// The journals handed out by [forProfile], one per namespace, shared by
  /// every handle of this family (issue #675).
  final Map<ZfaProfileScope, ZfaWalJournal> _handles;

  /// The namespace this journal's storage is bound to (issue #345).
  ///
  /// A storage that is not [ZfaProfileScoped] is one un-namespaced journal, so
  /// it answers [ZfaProfileScope.root].
  @override
  ZfaProfileScope get profileScope =>
      _profiledStorage(storage)?.profileScope ?? ZfaProfileScope.root;

  /// [storage] as a partitionable storage, or `null` when it is not one.
  static ZfaProfileScoped<ZfaJournalStorage>? _profiledStorage(
    ZfaJournalStorage storage,
  ) => storage is ZfaProfileScoped<ZfaJournalStorage>
      ? storage as ZfaProfileScoped<ZfaJournalStorage>
      : null;

  /// The journal for [scope], over the same storage backend (issue #345).
  ///
  /// A storage that cannot be partitioned refuses with an [UnsupportedError]
  /// instead of silently sharing records between profiles: a single JSONL file
  /// segment is one journal by design.
  @override
  ZfaWalJournal forProfile(ZfaProfileScope scope) {
    // The current namespace is a no-op before the partitionability check: a
    // non-partitionable storage is still already in root, and asking for the
    // namespace it is in must not fail.
    if (scope == profileScope) return this;
    final cached = _handles[scope];
    if (cached != null) return cached;
    final current = _profiledStorage(storage);
    if (current == null) {
      throw UnsupportedError(
        'ZfaWalJournal cannot be partitioned by profile: '
        '${storage.runtimeType} does not implement ZfaProfileScoped',
      );
    }
    return ZfaWalJournal._(current.forProfile(scope), registry, _handles);
  }

  /// Monotonic sequence allocation: the storage's max + 1, so numbering
  /// survives a reopen without a cached counter drifting.
  Future<int> _allocateSequence() async => (await storage.maxSequence()) + 1;

  /// The ordered tail every mutating operation runs behind.
  ///
  /// It began as the append tail: the sequence is the storage's max + 1, so
  /// two concurrent appends that both read the max would mint the SAME
  /// sequence and the second would overwrite the first's record. Since #433 it
  /// serializes EVERY mutation, because the storage's read-modify-write paths
  /// interleave destructively: a [compactThrough] that read the segment while
  /// an [appendWire] was in flight rewrote its pre-append snapshot OVER the new
  /// record, losing it, and a [markCommitted] racing one could commit a record
  /// the compaction was about to drop.
  Future<void> _appendTail = Future<void>.value();

  /// Queues [operation] behind every mutation already queued.
  ///
  /// The tail itself swallows failures so one failed operation cannot poison
  /// the operations queued after it; the returned future still reports the
  /// failure to [operation]'s caller.
  Future<T> _serialized<T>(Future<T> Function() operation) {
    final result = _appendTail.then((_) => operation());
    _appendTail = result.then<void>((_) {}, onError: (Object _) {});
    return result;
  }

  /// Journals [wirePayload] for [intentName] as a pending record.
  Future<ZfaWalRecord> appendWire({
    required String intentName,
    required Map<String, Object?> wirePayload,
    bool replaySafe = false,
    String? intentDigest,
  }) => _serialized(
    () => _appendWireNow(
      intentName: intentName,
      wirePayload: wirePayload,
      replaySafe: replaySafe,
      intentDigest: intentDigest,
    ),
  );

  Future<ZfaWalRecord> _appendWireNow({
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
  }) => _serialized(
    () => storage.markCommitted(recordId, commitMetadata: commitMetadata),
  );

  Future<List<ZfaWalRecord>> readUncommitted() => storage.readUncommitted();
  Future<List<ZfaWalRecord>> readAll() => storage.readAll();
  Future<void> compactThrough(int sequenceNumber) =>
      _serialized(() => storage.compactThrough(sequenceNumber));

  /// Waits for every queued mutation to reach the storage, then flushes the
  /// storage to durable media when it can (issue #345).
  ///
  /// The operation tail never completes with an error, so a failed operation
  /// does not make the flush throw: it is the caller's next read that reports
  /// it. A coordinated shutdown flushes before the process goes away, so an
  /// accepted record is neither lost with the pending future nor left in the
  /// OS write cache of a durable segment.
  Future<void> flush() async {
    await _appendTail;
    if (storage case final ZfaJournalStorageDurability durable) {
      await durable.fsync();
    }
  }

  /// Releases the storage's handle when it holds one (issue #345).
  ///
  /// The host calls this when it will not use the journal again; a
  /// coordinated shutdown [flush]es first. Queued on the operation tail like
  /// every other mutation, so an operation requested after it can never run
  /// against the closed handle in parallel with the close. A storage with
  /// nothing to release is a no-op.
  Future<void> close() => _serialized(() async {
    if (storage case final ZfaJournalStorageDurability durable) {
      await durable.close();
    }
  });

  /// Rehydrates the intent a pending [record] journaled, through the registry.
  ///
  /// [registry] is used when this journal has none of its own, so a supervisor
  /// can recover a journal it was handed registry-less through its own
  /// registry (issue #678).
  Result<ZorphyIntentBase, AppFailure> resolveIntent(
    ZfaWalRecord record, {
    ZfaIntentRegistry? registry,
  }) {
    final activeRegistry = this.registry ?? registry;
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
  /// is therefore unusable here; the encoding and the pure-Dart FNV-1a (64-bit)
  /// live with the rest of the canonical-JSON contract in [zfaCanonicalDigest]
  /// (zuraffa_core#152) — this is the WAL's public name for it, so the digest
  /// can never drift from the one `ZfaTask.taskId` is built from.
  static String computeIntentDigest(Map<String, Object?> wire) =>
      zfaCanonicalDigest(wire);
}

/// The profile namespace of any [ZfaJournalStorage] (issue #345).
///
/// A storage that implements [ZfaProfileScoped] partitions its state by
/// namespace; one that does not is a single root namespace and refuses any
/// other profile instead of silently sharing its records.
extension ZfaJournalStorageProfiles on ZfaJournalStorage {
  /// The namespace this storage is bound to, [ZfaProfileScope.root] when it
  /// does not opt into profiles.
  ZfaProfileScope get profileScope =>
      zfaProfiled<ZfaJournalStorage>(this)?.profileScope ??
      ZfaProfileScope.root;

  /// An isolated handle over [scope], or this storage when it does not opt
  /// into profiles.
  ///
  /// Throws an [UnsupportedError] for a non-opting storage asked for a
  /// non-root profile: sharing one record set between two profiles is the
  /// leak this contract exists to prevent.
  ZfaJournalStorage forProfile(ZfaProfileScope scope) {
    final scoped = zfaProfiled<ZfaJournalStorage>(this);
    if (scoped != null) return scoped.forProfile(scope);
    if (scope == ZfaProfileScope.root) return this;
    throw UnsupportedError(
      'ZfaJournalStorage $runtimeType does not support profiles',
    );
  }
}
