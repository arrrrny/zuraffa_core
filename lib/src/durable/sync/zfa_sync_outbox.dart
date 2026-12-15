import 'package:zorphy_annotation/zorphy_annotation.dart';
import 'package:zuraffa_core/runtime.dart';

import '../profile/zfa_profile_scope.dart';
import '../store/zfa_principal_key.dart';

part 'zfa_sync_outbox.zorphy.dart';

/// A type-erased, durable sync-outbox entry as the storage seam sees it
/// (ZFC-023, #79 ruling row 3).
///
/// [ZfaOutboxStorage] operates on this non-generic record so one storage
/// backend serves every entity type; the typed [ZfaSyncOutbox] bridges typed
/// keys and `ZorphyPatch<T>` through a [ZfaOutboxCodec] without touching
/// Layer 0's `ZorphyEntityDescriptor`.
///
/// [entityKeyWire] is a map, never a bare scalar, so the wire validation is
/// strict and dynamic-free: a single-field key encodes as
/// `<String, Object?>{'id': k}` through `ZfaOutboxCodec.encodeKey`.
///
/// The retry state (#110) — [attemptCount], [nextRetryAtMillis] and
/// [lastError] — was added after the type was already published on the
/// `8.0.0-dev.N` line, and [attemptCount] is a required wire field. A row a
/// previous release persisted carries none of the three, so decoding it
/// straight through the generated `fromWire` is a `BoundaryErr` and the queued
/// local patches are lost with it; decode through [zfaDecodeOutboxEntry], which
/// reads the absent attempts as `0` (an un-attempted row is due immediately).
@ZorphyValue()
@immutable
class $ZfaOutboxEntry {
  final String entryId;
  final String entityType;
  final Map<String, Object?> entityKeyWire;
  final String requestId;
  final Map<String, Object?> patchWire;
  final int createdAtMillis;
  final int attemptCount;
  final int? nextRetryAtMillis;
  final String? lastError;

  const $ZfaOutboxEntry({
    required this.entryId,
    required this.entityType,
    required this.entityKeyWire,
    required this.requestId,
    required this.patchWire,
    required this.createdAtMillis,
    this.attemptCount = 0,
    this.nextRetryAtMillis,
    this.lastError,
  });
}

/// Decodes one persisted [ZfaOutboxEntry], defaulting the retry state (#110)
/// that a row persisted by an earlier release does not carry.
///
/// `nextRetryAtMillis` and `lastError` are already optional on the wire, but
/// `attemptCount` is required by the generated `fromWire`, so a legacy row (no
/// `attemptCount` key) decodes as `BoundaryErr` — and a backend that answers
/// its `readPending` with that error throws away every patch the row was
/// carrying. A row that records no attempts has attempted zero times: its
/// absent count is `0` and it is due immediately, which is exactly what the
/// defaulting below says.
///
/// A [ZfaOutboxStorage] backend decodes its rows through this function instead
/// of the generated `fromWire`; [InMemoryOutboxStorage] holds objects rather
/// than wire maps and is unaffected.
ZorphyBoundaryResult<ZfaOutboxEntry> zfaDecodeOutboxEntry(
  Map<String, Object?> wire,
) => wire.containsKey('attemptCount')
    ? ZfaOutboxEntry.fromWire(wire)
    : ZfaOutboxEntry.fromWire(<String, Object?>{...wire, 'attemptCount': 0});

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

/// Pure-Dart in-memory [ZfaOutboxStorage] for proofs, tests and the
/// in-memory persistence descriptor.
///
/// Pending entries live in one map keyed by entry id, so an [upsert] and a
/// [stampAttempt] are single-entry writes, and a second map indexes
/// `(entityType, keyDigest)` to that entry id, so [findByKey] is a lookup
/// instead of a scan. The written record is the same either way — the index is
/// derived from it, never a second copy of the entry.
final class InMemoryOutboxStorage
    implements ZfaOutboxStorage, ZfaProfileScoped<ZfaOutboxStorage> {
  InMemoryOutboxStorage({this._profileScope = ZfaProfileScope.root})
    : _states = <ZfaProfileScope, _OutboxState>{};

  InMemoryOutboxStorage._(this._states, this._profileScope);

  final Map<ZfaProfileScope, _OutboxState> _states;
  final ZfaProfileScope _profileScope;

  @override
  ZfaProfileScope get profileScope => _profileScope;

  @override
  ZfaOutboxStorage forProfile(ZfaProfileScope scope) =>
      scope == _profileScope ? this : InMemoryOutboxStorage._(_states, scope);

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

/// How a divergent three-way merge is resolved: which side's value wins the
/// overlapping paths, or whether the flush aborts (ZFC-013, #79 ruling Q10).
enum ZfaConflictStrategy {
  /// Disjoint field changes compose automatically via `ZorphyPatch.compose`
  /// (`remote` first, then `local`, so the local value wins the overlap).
  localWins,

  /// Disjoint field changes compose automatically; the remote value wins the
  /// overlap (`local` first, then `remote`).
  remoteWins,

  /// Any overlapping key set to different values is reported as a
  /// [ZfaSyncConflict] beside the drain and left queued; the other keys still
  /// merge and push.
  failOnConflict,
}

/// Bridges typed entity keys / patches and [ZfaOutboxEntry]'s wire maps
/// (ZFC-023, #79 ruling row 3 / Q19).
///
/// The decoders return zorphy 3.0.3's `ZorphyBoundaryResult<T>` so generated
/// `Patch.fromWire` functions plug in directly without adapter wrappers;
/// inside [ZfaSyncOutbox] a `BoundaryErr` maps to a typed
/// `BoundaryViolationFailure`, never a raw cast.
abstract interface class ZfaOutboxCodec<T extends ZorphyEntityBase<K>, K> {
  Map<String, Object?> encodeKey(K key);
  Map<String, Object?> encodePatch(ZorphyPatch<T> patch);
  ZorphyBoundaryResult<K> decodeKey(Map<String, Object?> wire);
  ZorphyBoundaryResult<ZorphyPatch<T>> decodePatch(Map<String, Object?> wire);
}

/// The kernel's own [ZfaOutboxCodec], derived from the entity's descriptor
/// (#150) — so no consumer ever hand-writes one.
///
/// - [encodeKey] is [zfaEncodePrincipalKey]: a scalar key wrapped under the
///   descriptor's principal-key field name, a composite key inlined in
///   declaration order.
/// - [encodePatch] is the patch's own `toWire()`; [decodePatch] is
///   [patchFromWire], the seam a generated `<Entity>Patch.fromWire` plugs into.
/// - [decodeKey] undoes [encodeKey] through [zfaDecodePrincipalKey] and answers
///   the descriptor's typed key `K` (or a typed boundary failure) — never a raw
///   cast. The descriptor is the single source of the key codec, so no caller
///   supplies a key decoder.
ZfaOutboxCodec<T, K>
zfaDescriptorOutboxCodec<T extends ZorphyEntityBase<K>, K extends Object?>(
  ZorphyEntityDescriptor<T> descriptor, {
  required ZorphyBoundaryResult<ZorphyPatch<T>> Function(
    Map<String, Object?> wire,
  )
  patchFromWire,
}) => _ZfaDescriptorOutboxCodec<T, K>(descriptor, patchFromWire: patchFromWire);

/// The [zfaDescriptorOutboxCodec] implementation: every member delegates to the
/// descriptor (or the generated patch decoder it was handed), so there is no
/// per-entity key/patch wire logic in the kernel.
final class _ZfaDescriptorOutboxCodec<
  T extends ZorphyEntityBase<K>,
  K extends Object?
>
    implements ZfaOutboxCodec<T, K> {
  const _ZfaDescriptorOutboxCodec(
    this._descriptor, {
    required this._patchFromWire,
  });

  final ZorphyEntityDescriptor<T> _descriptor;
  final ZorphyBoundaryResult<ZorphyPatch<T>> Function(Map<String, Object?> wire)
  _patchFromWire;

  @override
  Map<String, Object?> encodeKey(K key) =>
      zfaEncodePrincipalKey(_descriptor, key);

  @override
  Map<String, Object?> encodePatch(ZorphyPatch<T> patch) => patch.toWire();

  @override
  ZorphyBoundaryResult<K> decodeKey(Map<String, Object?> wire) =>
      zfaDecodePrincipalKey<T, K>(_descriptor, wire);

  @override
  ZorphyBoundaryResult<ZorphyPatch<T>> decodePatch(Map<String, Object?> wire) =>
      _patchFromWire(wire);
}

/// One mutation the flush produced: the key it targets, the merged patch to
/// send, and the outbox entry ids it replaces (so a coalesced key can retire
/// several queued entries at once).
///
/// Hand-written because [patch] is a `ZorphyPatch` — a behavior object with
/// `apply`/`compose`/`invert` — which the wire codec cannot encode, so this is
/// not plain data and stays a hand-written value object.
final class ZfaDecodedOutboxMutation {
  final String key;
  final ZorphyPatch<Object?> patch;
  final List<String> replacesEntryIds;

  const ZfaDecodedOutboxMutation({
    required this.key,
    required this.patch,
    required this.replacesEntryIds,
  });
}

/// One key whose queued patch diverged from the remote patch under
/// [ZfaConflictStrategy.failOnConflict] (issue #230).
///
/// It is the payload a conflict used to discard: the key, both patches and the
/// conflicting JSON pointers, so a coordinator can publish a typed conflict
/// reaction instead of parsing a failure message. Hand-written for the same
/// reason as [ZfaOutboxDrain]: [local] and [remote] are `ZorphyPatch`es,
/// behaviour objects the wire codec cannot encode, so the conflict travels
/// through an in-process seam rather than the failure type.
final class ZfaSyncConflict<T extends ZorphyEntityBase<K>, K> {
  /// The entity key both patches apply to.
  final K key;

  /// The queued patch the drain would have pushed.
  final ZorphyPatch<T> local;

  /// The remote patch it diverged from.
  final ZorphyPatch<T> remote;

  /// The overlapping JSON pointers the two sides set to different values, in
  /// stable sorted order.
  final List<String> conflictingPaths;

  const ZfaSyncConflict({
    required this.key,
    required this.local,
    required this.remote,
    required this.conflictingPaths,
  });

  /// The typed failure this conflict reaches the caller as.
  ///
  /// Derived from [conflictingPaths], never parsed back out of a message, so a
  /// caller that still branches on the failure sees the same
  /// `ConflictFailure` the merge produced before the conflict was reported
  /// beside the drain.
  AppFailure get failure => ConflictFailure.fromTrusted(
    message: 'Three-way merge conflict on: ${conflictingPaths.join(', ')}',
    code: 'sync.conflict',
    isRetryable: false,
  );
}

/// One resolved drain of a [ZfaSyncOutbox]: the merged patch per key to push,
/// and the queued entry ids those patches replace (ZFC-C1, #153).
///
/// It is what makes "push, then retire" expressible: the merged patches go to
/// the transport first, and the entries leave the queue only once the transport
/// accepted them — so a failed push leaves every edit queued instead of
/// silently dropped.
///
/// Hand-written for the same reason as [ZfaDecodedOutboxMutation]: [patches]
/// holds `ZorphyPatch`es, behaviour objects the wire codec cannot encode.
final class ZfaOutboxDrain<T extends ZorphyEntityBase<K>, K> {
  /// The merged patches to push, keyed by the entity key they apply to.
  final Map<K, ZorphyPatch<T>> patches;

  /// The entries [patches] came from, as [ZfaSyncOutbox.resolve] read them.
  ///
  /// [ZfaSyncOutbox.retire] marks an entry delivered only while the queue
  /// still holds it unchanged: an [ZfaSyncOutbox.enqueue] that composes onto a
  /// queued entry keeps that entry's id, so the id alone cannot tell an
  /// unchanged entry from one carrying an edit the push never carried.
  final List<ZfaOutboxEntry> entries;

  /// The keys that conflicted under [ZfaConflictStrategy.failOnConflict],
  /// in resolve order.
  ///
  /// A conflicting key is reported here and left queued: it is absent from
  /// [patches] and from [entries], so the rest of the drain still pushes. Empty
  /// under every other strategy, which resolves the overlap instead.
  final List<ZfaSyncConflict<T, K>> conflicts;

  const ZfaOutboxDrain({
    required this.patches,
    required this.entries,
    this.conflicts = const [],
  });

  /// The ids of [entries], in resolve order.
  List<String> get entryIds =>
      List<String>.unmodifiable(<String>[for (final e in entries) e.entryId]);
}

/// The idempotency key of one pushed batch, derived from the queued entries'
/// request ids and the cursor the batch was merged against.
///
/// The key is a canonical text, so it is stable across a process restart and
/// injective over its inputs: a retry after a crash re-sends the same key, and
/// the server answers the stored result of the first attempt instead of
/// applying the patches twice. A batch merged against a different base, or
/// carrying a different edit, is a different key.
///
/// The request ids are sorted first: the queue's drain order is by
/// `createdAtMillis` alone, so equal timestamps can swap entries across a
/// restart or a backend and the same batch would otherwise yield two keys.
String zfaSyncIdempotencyKey(Iterable<String> requestIds, String? cursor) =>
    zfaCanonicalKeyText(<String, Object?>{
      'cursor': cursor,
      'requestIds': requestIds.toList()..sort(),
    });

/// One drained pass: the patches the drain delivered and every conflict it
/// reported.
///
/// A conflict is an outcome with data, not a failure of the drain: an `Ok`
/// carrying [conflicts] says the clean keys moved while the conflicting ones
/// stayed queued. An `Err` from the drain means nothing moved at all.
///
/// Hand-written for the same reason as [ZfaOutboxDrain]: [pushed] holds
/// `ZorphyPatch`es, behaviour objects the wire codec cannot encode.
final class ZfaSyncTick<T extends ZorphyEntityBase<K>, K> {
  /// The merged patches the drain delivered, keyed by the entity key.
  final Map<K, ZorphyPatch<T>> pushed;

  /// The keys that conflicted, in resolve order.
  final List<ZfaSyncConflict<T, K>> conflicts;

  const ZfaSyncTick({required this.pushed, this.conflicts = const []});
}

/// The overlapping pointers [local] and [remote] set to DIFFERENT values, in
/// stable sorted order.
///
/// An overlap both sides resolved to the same value is convergent, not a
/// conflict, so it is excluded here and by every caller.
List<String> _divergentPaths<T>(ZorphyPatch<T> local, ZorphyPatch<T> remote) {
  final localWire = local.toWire();
  final remoteWire = remote.toWire();
  return <String>{
    for (final pointer in local.conflictingPaths(remote))
      if (!_deepEquals(
        _resolvePointer(localWire, pointer),
        _resolvePointer(remoteWire, pointer),
      ))
        pointer,
  }.toList()..sort();
}

/// Resolves a JSON Pointer ([RFC 6901]) against a wire value.
///
/// A pointer names a nested location (`/address/city`), not a top-level map
/// key: reading it as `wire[pointer.substring(1)]` compared `null` with `null`
/// for every nested path and silently declared divergent edits convergent.
Object? _resolvePointer(Object? node, String pointer) {
  if (!pointer.startsWith('/')) return node;
  var current = node;
  for (final raw in pointer.split('/').skip(1)) {
    final token = raw.replaceAll('~1', '/').replaceAll('~0', '~');
    if (current is Map<String, Object?>) {
      current = current[token];
    } else if (current is List<Object?>) {
      final index = int.tryParse(token);
      if (index == null || index < 0 || index >= current.length) return null;
      current = current[index];
    } else {
      return null;
    }
  }
  return current;
}

/// Structural equality for wire values: a `List`/`Map` compares by content,
/// never by identity, so two separately built equal collections are equal.
bool _deepEquals(Object? a, Object? b) {
  if (identical(a, b)) return true;
  if (a is Map && b is Map) {
    if (a.length != b.length) return false;
    for (final key in a.keys) {
      if (!b.containsKey(key) || !_deepEquals(a[key], b[key])) return false;
    }
    return true;
  }
  if (a is List && b is List) {
    if (a.length != b.length) return false;
    for (var index = 0; index < a.length; index++) {
      if (!_deepEquals(a[index], b[index])) return false;
    }
    return true;
  }
  return a == b;
}

/// Three-way merge of two patches that diverged from a common base (ZFC-013).
///
/// [local] and [remote] are the deltas each replica applied since the base
/// both started from:
///
/// - **Disjoint edits** — [ZorphyPatch.conflictingPaths] is empty, so the two
///   deltas touch different fields and compose under every [strategy].
/// - **Convergent edits** — both sides changed the same field to the *same*
///   value; the overlap is not a conflict and the merge succeeds.
/// - **Divergent edits** — the conflict set holds a path the two sides set to
///   *different* values. [strategy] decides: [ZfaConflictStrategy.localWins]
///   applies remote then local, [ZfaConflictStrategy.remoteWins] applies local
///   then remote, and [ZfaConflictStrategy.failOnConflict] returns
///   `Result.err(ConflictFailure(code: 'sync.conflict'))` listing the
///   conflicting pointers in a stable, sorted order.
///
/// The merge is pure and reflection-free: it reads only the patches' changed
/// paths, their wire values, and their composition.
///
/// The failure type is [ConflictFailure], not the wider [AppFailure]: a
/// divergent overlap is the only way this merge can fail, and saying so in the
/// signature means a caller cannot misclassify some future error as a conflict
/// with an empty path list.
Result<ZorphyPatch<T>, ConflictFailure> zfaMergeThreeWay<T>({
  required ZorphyPatch<T> local,
  required ZorphyPatch<T> remote,
  ZfaConflictStrategy strategy = ZfaConflictStrategy.failOnConflict,
}) {
  final divergent = _divergentPaths(local, remote);
  if (divergent.isEmpty) {
    return Result<ZorphyPatch<T>, ConflictFailure>.ok(
      local.composePatches(remote),
    );
  }
  switch (strategy) {
    case ZfaConflictStrategy.localWins:
      return Result<ZorphyPatch<T>, ConflictFailure>.ok(
        remote.composePatches(local),
      );
    case ZfaConflictStrategy.remoteWins:
      return Result<ZorphyPatch<T>, ConflictFailure>.ok(
        local.composePatches(remote),
      );
    case ZfaConflictStrategy.failOnConflict:
      return Result<ZorphyPatch<T>, ConflictFailure>.err(
        ConflictFailure.fromTrusted(
          message: 'Three-way merge conflict on: ${divergent.join(', ')}',
          code: 'sync.conflict',
          isRetryable: false,
        ),
      );
  }
}

/// An offline-first queue of unsynced entity patches backed by
/// [ZfaOutboxStorage] (ZFC-013, #79 ruling Q8).
///
/// While a replica is offline every local edit is [enqueue]d as an
/// [ZfaOutboxEntry] keyed by the entity's principal key; the queue holds one
/// cumulative entry per key (a repeated edit composes onto the queued patch).
/// On reconnect [flush] three-way merges each queued patch against the
/// server's patch for the same key ([zfaMergeThreeWay]) and the
/// [conflictStrategy]:
///
/// - a key the server did not touch flushes as the local patch alone;
/// - a key both sides touched merges when the edits are disjoint or the
///   strategy resolves the overlap;
/// - under [ZfaConflictStrategy.failOnConflict] a divergent key is reported as
///   a [ZfaSyncConflict] and left queued while the other keys still drain, so
///   one conflict neither loses the clean keys nor the conflict's identity.
///
/// [T] is the entity type the queued patches apply to; [K] is that entity's
/// principal-key type, so the queue cannot mix keys of different types. Each
/// entry persists the entity's type name (via [ZfaSyncOutbox]'s `entityTypeName`
/// resolver) so entries for different entity types stay discriminable.
final class ZfaSyncOutbox<T extends ZorphyEntityBase<K>, K> {
  /// Creates an outbox over [_storage] bridged by [_codec]. [entityTypeName]
  /// resolves `T` to the persisted `entityType` discriminator (defaults to
  /// `T.toString()`).
  ZfaSyncOutbox({
    required this._storage,
    required this._codec,
    this._conflictStrategy = ZfaConflictStrategy.failOnConflict,
    int Function()? createdAtMillis,
    String Function(Type entityType)? entityTypeName,
  }) : _nowMillis = createdAtMillis ?? _systemNowMillis,
       _entityTypeName = entityTypeName ?? _defaultEntityTypeName;

  final ZfaOutboxStorage _storage;
  final ZfaOutboxCodec<T, K> _codec;
  final ZfaConflictStrategy _conflictStrategy;
  final int Function() _nowMillis;
  final String Function(Type entityType) _entityTypeName;
  final List<void Function()> _enqueueListeners = <void Function()>[];

  static int _systemNowMillis() => DateTime.now().millisecondsSinceEpoch;

  /// Registers [listener] to be called after every [enqueue] that queued a
  /// patch, and returns the function that removes it.
  ///
  /// This is the seam `ZfaSyncDrainPolicy.onEnqueue()` needs: an entry landing
  /// in the queue is an event the outbox sees and a poller cannot, so a driver
  /// subscribes here and drains on the notification instead of waiting for a
  /// timer. The listener is called synchronously once the write landed, so a
  /// caller that awaits [enqueue] knows the queue grew before it resumes.
  void Function() onEnqueued(void Function() listener) {
    _enqueueListeners.add(listener);
    return () => _enqueueListeners.remove(listener);
  }

  void _notifyEnqueued() {
    // A copy, so a listener that unsubscribes (or subscribes) inside the
    // callback cannot mutate the list being iterated.
    for (final listener in List<void Function()>.of(_enqueueListeners)) {
      listener();
    }
  }

  /// Whether the queue holds no unsynced entry.
  Future<bool> get isEmpty async => (await _storage.readPending()).isEmpty;

  /// The number of pending entries.
  Future<int> get pendingCount async => (await _storage.readPending()).length;

  /// The attempt number the next drain of the queue would be.
  ///
  /// `0` when nothing is queued — there is no attempt to number — and otherwise
  /// one past the highest [ZfaOutboxEntry.attemptCount] the queue carries, the
  /// number [recordAttempt] will stamp. A driver asks for it to size the wait
  /// before the next attempt (`ZfaSyncDrainPolicy.retryDelay`) without reading
  /// the durable entries itself.
  Future<int> get nextAttempt async {
    var highest = -1;
    for (final entry in await _storage.readPending()) {
      if (entry.attemptCount > highest) highest = entry.attemptCount;
    }
    return highest < 0 ? 0 : highest + 1;
  }

  /// The typed keys with a pending entry, as an unmodifiable snapshot.
  Future<List<K>> get pendingKeys async {
    final keys = <K>[];
    for (final entry in await _storage.readPending()) {
      final outcome = _decodeKey(entry);
      if (outcome is Ok<K, AppFailure>) keys.add(outcome.value);
    }
    return List<K>.unmodifiable(keys);
  }

  /// Queues [patch] for [key] under [requestId], composing onto the entry
  /// already queued for that key.
  ///
  /// A fresh entry starts at [ZfaOutboxEntry.attemptCount] `0`, due
  /// immediately ([ZfaOutboxEntry.nextRetryAtMillis] null) and carrying no
  /// error; an entry already queued for the key keeps the retry state a failed
  /// drain stamped on it, so a new local edit does not rewind a backoff.
  ///
  /// The queued entry is found through [ZfaOutboxStorage.findByKey] and the
  /// write is one [ZfaOutboxStorage.upsert] — never a whole-queue read and
  /// rewrite, which would make a run of `n` edits cost O(n²) (ZFC-C1, #153).
  ///
  /// Every write notifies the [onEnqueued] listeners, which is how a
  /// `ZfaSyncDrainPolicy.onEnqueue()` worker drains without a timer.
  Future<void> enqueue(
    K key,
    ZorphyPatch<T> patch, {
    required String requestId,
    ZfaContext? context,
  }) async {
    context?.throwIfCancelled();
    // A no-op patch changes nothing: no entry, no listener wake-up.
    if (patch.isEmpty) return;
    final keyWire = _codec.encodeKey(key);
    final entityType = _entityTypeName(T);
    final queued = await _storage.findByKey(entityType, keyWire);
    if (queued == null) {
      await _storage.upsert(
        ZfaOutboxEntry.fromTrusted(
          entryId: _entryIdFor(requestId, keyWire),
          entityType: entityType,
          entityKeyWire: keyWire,
          requestId: requestId,
          patchWire: _codec.encodePatch(patch),
          createdAtMillis: _nowMillis(),
          attemptCount: 0,
        ),
      );
      _notifyEnqueued();
      return;
    }
    // An undecodable queued patch cannot be composed onto, so the fresh patch
    // replaces it in place: an enqueue is an upsert, so this overwrites the
    // corrupt entry instead of leaving it queued to block every future drain.
    final patchOutcome = _decodePatch(queued);
    final composed = switch (patchOutcome) {
      Ok<ZorphyPatch<T>, AppFailure>(:final value) => value.composePatches(
        patch,
      ),
      Err<ZorphyPatch<T>, AppFailure>() => patch,
    };
    await _storage.upsert(
      queued.copyWith(
        entityKeyWire: keyWire,
        requestId: requestId,
        patchWire: _codec.encodePatch(composed),
      ),
    );
    _notifyEnqueued();
  }

  /// Stamps a failed drain on every still-pending entry and keeps the queue.
  ///
  /// The queue is retried as one atomic batch (a failure leaves it whole), so
  /// the whole batch records the same attempt: each entry's
  /// [ZfaOutboxEntry.attemptCount] grows by one, its
  /// [ZfaOutboxEntry.lastError] becomes [failure]'s message, and its
  /// [ZfaOutboxEntry.nextRetryAtMillis] becomes [nextRetryAtMillis] — the
  /// instant the queue is due again, which a later
  /// [flush]`(…, dueAtMillis: …)` honours.
  ///
  /// Nothing is decoded, composed or dropped here: the patches stay exactly as
  /// queued and only their retry state moves, so a failed drain loses no local
  /// edit.
  ///
  /// The stamp names the ids it read, so an entry [enqueue] queues between the
  /// read and the stamp is not in that set and survives the stamp — the
  /// carry-over falls out of [ZfaOutboxStorage.stampAttempt] touching only the
  /// ids it is given, instead of a re-read racing a whole-queue rewrite.
  Future<void> recordAttempt({
    required AppFailure failure,
    required int nextRetryAtMillis,
  }) async {
    final pending = await _storage.readPending();
    if (pending.isEmpty) return;
    await _storage.stampAttempt(
      <String>[for (final entry in pending) entry.entryId],
      attemptDelta: 1,
      nextRetryAtMillis: nextRetryAtMillis,
      lastError: failure.message,
    );
  }

  /// The base the next pull advances from, or `null` for a full pull.
  ///
  /// Delegates to [ZfaOutboxStorage.loadCursor]: the cursor lives beside the
  /// queue it describes, so "what I pushed" and "the base I pushed from"
  /// survive a restart together.
  Future<String?> loadCursor() => _storage.loadCursor();

  /// Commits [cursor] as the base the next pull advances from.
  Future<void> saveCursor(String cursor) => _storage.saveCursor(cursor);

  /// Clears the committed cursor, so the next pull asks for the whole remote
  /// state.
  Future<void> clearCursor() => _storage.clearCursor();

  /// Three-way merges the queued patches against [remotePatches] and returns
  /// the merged patch per key, marking the flushed entries delivered.
  ///
  /// [remotePatches] maps a key to the patch the server applied since the
  /// shared base; a key absent from it is treated as untouched remotely. A
  /// codec boundary error is atomic: it returns an `Err` and keeps the whole
  /// queue for a later retry. A `failOnConflict` conflict is not: the clean
  /// keys are retired, the conflicting keys stay queued, and every conflict is
  /// reported on the `Ok` beside the delivered patches.
  ///
  /// [dueAtMillis] is the one exception to "every queued patch": when it is
  /// given, only the entries due at that instant are drained — through
  /// [ZfaOutboxStorage.readDue], so an entry behind a retry backoff is never
  /// decoded — so a retry backoff survives a restart and an early drain costs
  /// nothing. `null` (the default) drains everything, due or not.
  ///
  /// [limit] caps the batch at that many entries, the page a caller drains per
  /// pass instead of decoding the whole queue at once.
  ///
  /// This is [resolve] and [retire] in one call, for a caller that holds no
  /// transport: it retires the batch before anything has pushed it, so a caller
  /// whose push can fail must use the two phases instead and retire only after
  /// the push landed.
  Future<Result<ZfaSyncTick<T, K>, AppFailure>> flush(
    Map<K, ZorphyPatch<T>> remotePatches, {
    ZfaContext? context,
    int? dueAtMillis,
    int? limit,
  }) async {
    context?.throwIfCancelled();
    final resolution = await resolve(
      remotePatches,
      dueAtMillis: dueAtMillis,
      limit: limit,
    );
    switch (resolution) {
      case Ok<ZfaOutboxDrain<T, K>, AppFailure>(:final value):
        await retire(value);
        return Result<ZfaSyncTick<T, K>, AppFailure>.ok(
          ZfaSyncTick<T, K>(pushed: value.patches, conflicts: value.conflicts),
        );
      case Err<ZfaOutboxDrain<T, K>, AppFailure>(:final failure):
        return Result<ZfaSyncTick<T, K>, AppFailure>.err(failure);
    }
  }

  /// Three-way merges the due queue against [remotePatches] without retiring
  /// it, so a caller can push the result first and retire it only once the push
  /// was accepted (ZFC-C1, #153).
  ///
  /// A `failOnConflict` conflict does not abort the drain: the conflicting key
  /// is collected into [ZfaOutboxDrain.conflicts] and stays queued, while the
  /// other keys still resolve. A boundary error or an unreadable backend
  /// returns an `Err` with nothing resolved and, because nothing was retired,
  /// the queue intact: an edit is lost only if it is retired without having
  /// been pushed.
  Future<Result<ZfaOutboxDrain<T, K>, AppFailure>> resolve(
    Map<K, ZorphyPatch<T>> remotePatches, {
    ZfaContext? context,
    int? dueAtMillis,
    int? limit,
  }) async {
    context?.throwIfCancelled();
    final queue = dueAtMillis == null
        ? await _storage.readPending()
        : await _storage.readDue(dueAtMillis, limit: limit);
    final entries = limit == null
        ? queue
        : queue.take(limit).toList(growable: false);
    final merged = <K, ZorphyPatch<T>>{};
    final resolvedEntries = <ZfaOutboxEntry>[];
    final conflicts = <ZfaSyncConflict<T, K>>[];
    for (final entry in entries) {
      final retryAt = entry.nextRetryAtMillis;
      if (dueAtMillis != null && retryAt != null && retryAt > dueAtMillis) {
        continue;
      }
      final keyOutcome = _decodeKey(entry);
      if (keyOutcome is Err<K, AppFailure>) {
        return Result<ZfaOutboxDrain<T, K>, AppFailure>.err(keyOutcome.failure);
      }
      final key = (keyOutcome as Ok<K, AppFailure>).value;
      final patchOutcome = _decodePatch(entry);
      if (patchOutcome is Err<ZorphyPatch<T>, AppFailure>) {
        return Result<ZfaOutboxDrain<T, K>, AppFailure>.err(
          patchOutcome.failure,
        );
      }
      final local = (patchOutcome as Ok<ZorphyPatch<T>, AppFailure>).value;
      final theirPatch = remotePatches[key];
      var resolved = local;
      if (theirPatch != null) {
        final outcome = zfaMergeThreeWay<T>(
          local: local,
          remote: theirPatch,
          strategy: _conflictStrategy,
        );
        switch (outcome) {
          case Ok<ZorphyPatch<T>, ConflictFailure>(:final value):
            resolved = value;
          case Err<ZorphyPatch<T>, ConflictFailure>():
            // The merge's only failure is a conflict, and the signature says
            // so, so nothing else can be misreported here: keep the entry
            // queued (it is not added to `resolvedEntries`) and report the
            // conflict beside the drain instead of aborting the batch.
            conflicts.add(
              ZfaSyncConflict<T, K>(
                key: key,
                local: local,
                remote: theirPatch,
                // Recomputed from the two patches: the merge's failure carries
                // the pointers only inside its message, and parsing a message
                // back is exactly what `ZfaSyncConflict` exists to avoid.
                conflictingPaths: List<String>.unmodifiable(
                  _divergentPaths(local, theirPatch),
                ),
              ),
            );
            continue;
        }
      }
      // A repeated key (two entries for one entity) composes onto the merged.
      final existing = merged[key];
      merged[key] = existing == null
          ? resolved
          : existing.composePatches(resolved);
      resolvedEntries.add(entry);
    }
    return Result<ZfaOutboxDrain<T, K>, AppFailure>.ok(
      ZfaOutboxDrain<T, K>(
        patches: Map<K, ZorphyPatch<T>>.unmodifiable(merged),
        entries: List<ZfaOutboxEntry>.unmodifiable(resolvedEntries),
        conflicts: List<ZfaSyncConflict<T, K>>.unmodifiable(conflicts),
      ),
    );
  }

  /// Retires a resolved drain — the second phase of [resolve], to be called
  /// once its patches were accepted.
  ///
  /// An entry is marked delivered only while the queue still holds it exactly
  /// as [resolve] read it. An [enqueue] that lands while the push is in flight
  /// composes onto the queued entry and keeps its id, so retiring by id alone
  /// would delete an edit the push never carried; a changed (or already
  /// delivered) entry is left pending for the next drain instead. The pending
  /// set is read once for the whole drain, so the check costs one read, not one
  /// per entry.
  ///
  /// Answers whether every drained entry was retired. A `false` says an entry
  /// is still pending with an edit the push did not carry, so a caller holding
  /// a cursor must not advance it past a remote delta this entry has not
  /// merged yet.
  Future<bool> retire(ZfaOutboxDrain<T, K> drain) async {
    final pending = <String, ZfaOutboxEntry>{
      for (final entry in await _storage.readPending()) entry.entryId: entry,
    };
    var retiredAll = true;
    for (final entry in drain.entries) {
      final queued = pending[entry.entryId];
      // Already delivered: nothing is left for it to merge.
      if (queued == null) continue;
      if (queued != entry) {
        // An enqueue composed onto it while the push was in flight: keep it
        // pending for the next drain.
        retiredAll = false;
        continue;
      }
      await _storage.markDelivered(entry.entryId);
    }
    return retiredAll;
  }

  Result<K, AppFailure> _decodeKey(ZfaOutboxEntry entry) {
    final result = _codec.decodeKey(entry.entityKeyWire);
    switch (result) {
      case BoundaryOk<K>(:final value):
        return Result<K, AppFailure>.ok(value);
      case BoundaryErr<K>(:final targetType, :final violations):
        return Result<K, AppFailure>.err(
          BoundaryViolationFailure.fromTrusted(
            message:
                'Outbox entry "${entry.entryId}" has an undecodable key '
                '(expected $targetType).',
            violations: violations,
            isRetryable: false,
            code: 'outbox_key_decode_failed',
          ),
        );
    }
  }

  Result<ZorphyPatch<T>, AppFailure> _decodePatch(ZfaOutboxEntry entry) {
    final result = _codec.decodePatch(entry.patchWire);
    switch (result) {
      case BoundaryOk<ZorphyPatch<T>>(:final value):
        return Result<ZorphyPatch<T>, AppFailure>.ok(value);
      case BoundaryErr<ZorphyPatch<T>>(:final targetType, :final violations):
        return Result<ZorphyPatch<T>, AppFailure>.err(
          BoundaryViolationFailure.fromTrusted(
            message:
                'Outbox entry "${entry.entryId}" has an undecodable patch '
                '(expected $targetType).',
            violations: violations,
            isRetryable: false,
            code: 'outbox_patch_decode_failed',
          ),
        );
    }
  }

  /// Resolves the persisted `entityType` discriminator for the queued entity
  /// type. [entityTypeName] maps `T` to its stable type name (Dart has no
  /// const-time `runtimeType`, so the caller supplies the resolver); it defaults
  /// to `T.toString()`. The value is persisted per entry so entries for
  /// different entity types are discriminable, not all the same constant.
  static String _defaultEntityTypeName(Type entityType) =>
      entityType.toString();

  /// The id an enqueue under [requestId] mints for [keyWire].
  ///
  /// The key half is [zfaPrincipalKeyWireDigest], the same canonicalisation the
  /// storage's key index uses, never the key values stringified:
  /// `'${keyWire[k]}'` made an `int` key and the same-looking `String` key one
  /// id, so an edit of the row `1` replaced the queued edit of the row `'1'`.
  /// The digest is injective on the wire, so distinct keys keep distinct ids
  /// and equal keys keep one.
  static String _entryIdFor(String requestId, Map<String, Object?> keyWire) =>
      '$requestId:${zfaPrincipalKeyWireDigest(keyWire)}';
}

/// One profile's queue inside an [InMemoryOutboxStorage].
final class _OutboxState {
  final Map<String, ZfaOutboxEntry> pending = <String, ZfaOutboxEntry>{};
  final Map<String, Map<String, String>> entryIdByKey =
      <String, Map<String, String>>{};
  final Set<String> delivered = <String>{};
  String? cursor;
}

/// The profile namespace of any [ZfaOutboxStorage] (issue #345).
///
/// A storage that implements [ZfaProfileScoped] partitions its state by
/// namespace; one that does not is a single root namespace and refuses any
/// other profile instead of silently sharing its records.
extension ZfaOutboxStorageProfiles on ZfaOutboxStorage {
  /// The namespace this storage is bound to, [ZfaProfileScope.root] when it
  /// does not opt into profiles.
  ZfaProfileScope get profileScope =>
      zfaProfiled<ZfaOutboxStorage>(this)?.profileScope ?? ZfaProfileScope.root;

  /// An isolated handle over [scope], or this storage when it does not opt
  /// into profiles.
  ///
  /// Throws an [UnsupportedError] for a non-opting storage asked for a
  /// non-root profile: sharing one record set between two profiles is the
  /// leak this contract exists to prevent.
  ZfaOutboxStorage forProfile(ZfaProfileScope scope) {
    final scoped = zfaProfiled<ZfaOutboxStorage>(this);
    if (scoped != null) return scoped.forProfile(scope);
    if (scope == ZfaProfileScope.root) return this;
    throw UnsupportedError(
      'ZfaOutboxStorage $runtimeType does not support profiles',
    );
  }
}
