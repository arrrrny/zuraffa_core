part of 'zfa_sync_outbox.dart';

/// Persistence contract for pending entity mutations awaiting sync.
///
/// Every read is keyed or bounded, never a whole-queue scan-and-rewrite: an
/// [ZfaSyncOutbox] enqueues one entry per entity edit, so a backend whose
/// [enqueue] or retry stamp costs O(pending) makes a run of edits O(n²)
/// (ZFC-C1, #153). [findByKey] answers the one key an enqueue composes onto,
/// [upsert] writes that one entry, [stampAttempt] moves retry state on the ids
/// it is given, and [readDue] pages the queue by due instant.
abstract interface class ZfaOutboxStorage {
  /// Appends [entry]; an entry with the same [ZfaOutboxEntry.entryId] replaces
  /// the existing one in place (an enqueue is an upsert, never a duplicate).
  Future<void> enqueue(ZfaOutboxEntry entry);

  /// Inserts [entry], or replaces the pending entry with the same
  /// [ZfaOutboxEntry.entryId] — the single write an enqueue performs once it has
  /// found the key it composes onto.
  ///
  /// One entry, one write: a backend appends its record and updates its key
  /// index, and never rewrites the queue it already holds.
  Future<void> upsert(ZfaOutboxEntry entry);

  /// The pending entry keyed by [entityType] and [entityKeyWire], or `null`
  /// when nothing is queued for it.
  ///
  /// [entityKeyWire] is compared by [zfaPrincipalKeyWireDigest], so key-map order is
  /// irrelevant and a backend can serve this from an index in O(1). The entry
  /// type discriminates: two entity types may share a key.
  Future<ZfaOutboxEntry?> findByKey(
    String entityType,
    Map<String, Object?> entityKeyWire,
  );

  /// The pending entries in FIFO order (oldest [ZfaOutboxEntry.createdAtMillis]
  /// first), as an unmodifiable snapshot.
  Future<List<ZfaOutboxEntry>> readPending();

  /// The pending entries that are due at [nowMillis] — those carrying no
  /// [ZfaOutboxEntry.nextRetryAtMillis] or one at or before it — in FIFO order,
  /// capped at [limit] when it is given.
  ///
  /// This is how a drain pages instead of decoding the whole queue: the due
  /// subset, oldest first, at most [limit] of them.
  Future<List<ZfaOutboxEntry>> readDue(int nowMillis, {int? limit});

  /// Marks [entryId] delivered (a tombstone the next [compactDelivered] drops).
  /// Idempotent: marking an unknown or already-delivered id is a no-op.
  Future<void> markDelivered(String entryId);

  /// Stamps a failed drain on the still-pending [entryIds], and on nothing
  /// else: every named entry's [ZfaOutboxEntry.attemptCount] grows by
  /// [attemptDelta], and its [ZfaOutboxEntry.nextRetryAtMillis] and
  /// [ZfaOutboxEntry.lastError] become the arguments.
  ///
  /// An entry an [enqueue] queued after the caller read the pending set is not
  /// named, so it is untouched — the carry-over that [ZfaSyncOutbox]'s stamp
  /// needs is structural here, not a re-read and rewrite of the whole queue. An
  /// unknown or already-delivered id is skipped, so a stamp never resurrects a
  /// delivered entry.
  Future<void> stampAttempt(
    Iterable<String> entryIds, {
    required int attemptDelta,
    required int nextRetryAtMillis,
    required String lastError,
  });

  /// Drops every delivered tombstone. Pending entries are never touched.
  Future<void> compactDelivered();

  /// The base the last committed pull advanced to, or `null` when no pull has
  /// committed a cursor yet (the next pull is full).
  Future<String?> loadCursor();

  /// Commits [cursor] as the base the next pull advances from.
  ///
  /// The worker writes it in the same step as the retire of the batch it
  /// covers, after the push was accepted: a crash before that step leaves the
  /// old cursor and the pending entries, so the next tick re-pushes the same
  /// batch under the same idempotency key and the server answers its stored
  /// result instead of applying it twice.
  Future<void> saveCursor(String cursor);

  /// Clears the stored cursor, so the next pull asks for the whole remote
  /// state.
  ///
  /// A server that answered a [SyncCursorRejectedFailure] no longer holds the
  /// base, and keeping it would reject every future delta.
  Future<void> clearCursor();
}

/// Optional capability: a [ZfaOutboxStorage] that keeps one pull cursor per
/// entity type instead of a single root cursor, so outboxes of different entity
/// types sharing one storage do not overwrite each other's pull cursor
/// (issue #677).
///
/// [ZfaSyncOutbox] uses this when the storage implements it and falls back to
/// the legacy root cursor ([ZfaOutboxStorage.loadCursor] and friends)
/// otherwise. [InMemoryOutboxStorage] implements it; the generated JSONL/SQLite
/// backends do not yet (scoping them needs a zuraffa_codegen regeneration, out
/// of scope and not regenerable in this task) and so keep the legacy root
/// cursor there — a named limitation, not a silent one: the isolation is
/// implemented and tested on [InMemoryOutboxStorage], the backend the outbox
/// suite and conformance use.
abstract interface class ZfaOutboxPerEntityTypeCursors {
  /// The pull cursor committed for [entityType], or `null` when no pull has
  /// committed one for it.
  Future<String?> loadCursorFor(String entityType);

  /// Commits [cursor] as the base the next pull advances from for [entityType].
  Future<void> saveCursorFor(String entityType, String cursor);

  /// Clears the committed cursor for [entityType], so the next pull asks for
  /// the whole remote state.
  Future<void> clearCursorFor(String entityType);
}

/// Pure-Dart in-memory [ZfaOutboxStorage] for proofs, tests and the
/// in-memory persistence descriptor.
///
/// Pending entries live in one map keyed by entry id, so an [upsert] and a
/// [stampAttempt] are single-entry writes, and a second map indexes
/// `(entityType, keyDigest)` to that entry id, so [findByKey] is a lookup
/// instead of a scan. The written record is the same either way — the index is
/// derived from it, never a second copy of the entry.
final class InMemoryOutboxStorage
    implements
        ZfaOutboxStorage,
        ZfaProfileScoped<ZfaOutboxStorage>,
        ZfaOutboxPerEntityTypeCursors {
  InMemoryOutboxStorage({this._profileScope = ZfaProfileScope.root})
    : _states = <ZfaProfileScope, _OutboxState>{},
      _cursorByType = <ZfaProfileScope, Map<String, String>>{},
      _handles = <ZfaProfileScope, InMemoryOutboxStorage>{} {
    _handles[_profileScope] = this;
  }

  InMemoryOutboxStorage._(
    this._states,
    this._profileScope,
    this._handles,
    this._cursorByType,
  ) {
    _handles[_profileScope] = this;
  }

  final Map<ZfaProfileScope, _OutboxState> _states;

  /// Every handle of this storage family, root included: one scope is one
  /// storage instance whichever handle resolves it, so `forProfile(s)` and
  /// `forProfile(other).forProfile(s)` answer the same instance over the same
  /// data (issue #675).
  final Map<ZfaProfileScope, InMemoryOutboxStorage> _handles;

  /// Per-profile, per-entityType pull cursors, on top of the single root
  /// cursor each [_OutboxState] already carries. Shared with the handles
  /// [forProfile] returns, keyed by profile, so profile isolation holds.
  final Map<ZfaProfileScope, Map<String, String>> _cursorByType;
  final ZfaProfileScope _profileScope;

  @override
  ZfaProfileScope get profileScope => _profileScope;

  @override
  ZfaOutboxStorage forProfile(ZfaProfileScope scope) {
    if (scope == _profileScope) return this;
    final cached = _handles[scope];
    if (cached != null) return cached;
    return InMemoryOutboxStorage._(_states, scope, _handles, _cursorByType);
  }

  _OutboxState get _state =>
      _states.putIfAbsent(_profileScope, _OutboxState.new);

  Map<String, ZfaOutboxEntry> get _pending => _state.pending;

  /// The keyed read index: entity type, then canonical key digest, to the entry
  /// id holding it. Two levels rather than one joined string, so a type and a
  /// key can never alias each other into one row.
  Map<String, Map<String, String>> get _entryIdByKey => _state.entryIdByKey;

  Set<String> get _delivered => _state.delivered;

  /// The base the last committed pull advanced to, or `null` for a full pull.
  String? get _cursor => _state.cursor;
  set _cursor(String? value) => _state.cursor = value;

  @override
  Future<String?> loadCursor() async => _cursor;

  @override
  Future<void> saveCursor(String cursor) async {
    _cursor = cursor;
  }

  @override
  Future<void> clearCursor() async {
    _cursor = null;
  }

  @override
  Future<String?> loadCursorFor(String entityType) async =>
      _cursorByType[_profileScope]?[entityType];

  @override
  Future<void> saveCursorFor(String entityType, String cursor) async =>
      (_cursorByType[_profileScope] ??= <String, String>{})[entityType] =
          cursor;

  @override
  Future<void> clearCursorFor(String entityType) async =>
      _cursorByType[_profileScope]?.remove(entityType);

  @override
  Future<void> enqueue(ZfaOutboxEntry entry) => upsert(entry);

  @override
  Future<void> upsert(ZfaOutboxEntry entry) async {
    // The entry this write replaces may be indexed under another key: drop
    // that row first, or findByKey keeps serving the replaced entry for a key
    // that is no longer queued (and, once the entry is delivered, throws on
    // the missing entry behind the stale row).
    final previous = _pending[entry.entryId];
    if (previous != null) {
      // Drop the row this entry was indexed under: the write may re-key it, and
      // a stale row would make findByKey answer an entry that is not queued
      // there any more. An emptied per-type map is deliberately LEFT in place —
      // every read is a two-level lookup, so an empty map and an absent type key
      // answer identically, and the branch that removed it was a mutant nothing
      // could kill (#230 sweep, shard 0).
      _entryIdByKey[previous.entityType]?.remove(
        zfaPrincipalKeyWireDigest(previous.entityKeyWire),
      );
    }
    _pending[entry.entryId] = entry;
    final byKey = _entryIdByKey[entry.entityType] ??= <String, String>{};
    byKey[zfaPrincipalKeyWireDigest(entry.entityKeyWire)] = entry.entryId;
  }

  @override
  Future<ZfaOutboxEntry?> findByKey(
    String entityType,
    Map<String, Object?> entityKeyWire,
  ) async {
    final entryId =
        _entryIdByKey[entityType]?[zfaPrincipalKeyWireDigest(entityKeyWire)];
    if (entryId == null) return null;
    // The index row is dropped together with the entry it names
    // ([markDelivered]), so a row that is present always names a queued entry:
    // the two structures cannot drift, and an index row left behind by a
    // delivery would be a bug here instead of a miss.
    return _pending[entryId]!;
  }

  @override
  Future<List<ZfaOutboxEntry>> readPending() async => _fifo(_pending.values);

  @override
  Future<List<ZfaOutboxEntry>> readDue(int nowMillis, {int? limit}) async =>
      _fifo(
        _pending.values.where((entry) => _isDue(entry, nowMillis)),
        limit: limit,
      );

  @override
  Future<void> markDelivered(String entryId) async {
    _delivered.add(entryId);
    final entry = _pending.remove(entryId);
    if (entry != null) {
      _entryIdByKey[entry.entityType]?.remove(
        zfaPrincipalKeyWireDigest(entry.entityKeyWire),
      );
    }
  }

  @override
  Future<void> stampAttempt(
    Iterable<String> entryIds, {
    required int attemptDelta,
    required int nextRetryAtMillis,
    required String lastError,
  }) async {
    for (final entryId in entryIds) {
      final entry = _pending[entryId];
      if (entry == null) continue;
      _pending[entryId] = entry.copyWith(
        attemptCount: entry.attemptCount + attemptDelta,
        nextRetryAtMillis: nextRetryAtMillis,
        lastError: lastError,
      );
    }
  }

  @override
  Future<void> compactDelivered() async => _delivered.clear();

  /// Whether [entry] is due at [nowMillis]: an entry no drain has failed on is
  /// due immediately, and one a drain failed on is due from its stamped instant
  /// on.
  static bool _isDue(ZfaOutboxEntry entry, int nowMillis) {
    final retryAt = entry.nextRetryAtMillis;
    return retryAt == null || retryAt <= nowMillis;
  }

  /// The entries in FIFO order, capped at [limit] — the cap applies to the
  /// ORDERED queue, so a bounded read takes the oldest entries and a drain pages
  /// forward instead of skipping the head.
  static List<ZfaOutboxEntry> _fifo(
    Iterable<ZfaOutboxEntry> entries, {
    int? limit,
  }) {
    final ordered = entries.toList()
      ..sort((a, b) => a.createdAtMillis.compareTo(b.createdAtMillis));
    return List<ZfaOutboxEntry>.unmodifiable(
      limit == null ? ordered : ordered.take(limit),
    );
  }
}
