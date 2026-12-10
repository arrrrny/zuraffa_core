import 'dart:convert';

import 'package:zorphy_annotation/zorphy_annotation.dart';
import 'package:zuraffa_core/runtime.dart';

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

/// The canonical digest of an entity key, as [ZfaOutboxStorage.findByKey]
/// indexes it (ZFC-C1, #153).
///
/// Two wire maps describing the same key produce the same digest whatever
/// their insertion order, because the components are sorted by name — the key
/// index is a *set* comparison, not a map comparison, so a backend can hold one
/// O(1) row per key instead of scanning the whole queue. It is the same
/// canonicalisation [ZfaSyncOutbox] folds into an entry id, so an entry's id and
/// its key row can never disagree about what the key is.
///
/// The encoding is unambiguous: each name and value is a JSON string (or
/// scalar) inside a JSON pair array, never a raw `name=value` joined by `&`, so
/// two different key maps can never render the same digest. A separator-joined
/// form escapes neither side and collides (`{'a': 'x&b=y'}` with
/// `{'a': 'x', 'b': 'y'}`, `{'a=b': 'v'}` with `{'a': 'b=v'}`), and a collision
/// makes [ZfaSyncOutbox.enqueue] compose one entity's patch onto another
/// entity's queued entry.
///
/// `zuraffa_core` owns it rather than each backend because the digest is part
/// of the contract: a generated backend that spelled a key differently from the
/// outbox that wrote it would serve `findByKey` misses for keys that are queued.
String zfaOutboxKeyDigest(Map<String, Object?> keyWire) {
  final keys = keyWire.keys.toList()..sort();
  return jsonEncode(<Object?>[
    for (final key in keys) <Object?>[key, keyWire[key]],
  ]);
}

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
  /// [entityKeyWire] is compared by [zfaOutboxKeyDigest], so key-map order is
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
}

/// Pure-Dart in-memory [ZfaOutboxStorage] for proofs, tests and the
/// in-memory persistence descriptor.
///
/// Pending entries live in one map keyed by entry id, so an [upsert] and a
/// [stampAttempt] are single-entry writes, and a second map indexes
/// `(entityType, keyDigest)` to that entry id, so [findByKey] is a lookup
/// instead of a scan. The written record is the same either way — the index is
/// derived from it, never a second copy of the entry.
final class InMemoryOutboxStorage implements ZfaOutboxStorage {
  final Map<String, ZfaOutboxEntry> _pending = <String, ZfaOutboxEntry>{};

  /// The keyed read index: entity type, then canonical key digest, to the entry
  /// id holding it. Two levels rather than one joined string, so a type and a
  /// key can never alias each other into one row.
  final Map<String, Map<String, String>> _entryIdByKey =
      <String, Map<String, String>>{};

  final Set<String> _delivered = <String>{};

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
      final previousKeys = _entryIdByKey[previous.entityType];
      previousKeys?.remove(zfaOutboxKeyDigest(previous.entityKeyWire));
      if (previousKeys != null && previousKeys.isEmpty) {
        _entryIdByKey.remove(previous.entityType);
      }
    }
    _pending[entry.entryId] = entry;
    final byKey = _entryIdByKey[entry.entityType] ??= <String, String>{};
    byKey[zfaOutboxKeyDigest(entry.entityKeyWire)] = entry.entryId;
  }

  @override
  Future<ZfaOutboxEntry?> findByKey(
    String entityType,
    Map<String, Object?> entityKeyWire,
  ) async {
    final entryId =
        _entryIdByKey[entityType]?[zfaOutboxKeyDigest(entityKeyWire)];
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
        zfaOutboxKeyDigest(entry.entityKeyWire),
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

  /// Any overlapping key set to different values aborts the flush with
  /// `Result.err(ConflictFailure.fromTrusted(...))`; the queue is kept.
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
/// - [decodeKey] undoes [encodeKey] and answers a typed boundary failure when
///   the wire does not decode to a `K` — never a raw cast.
///
/// Pass [keyFromWire] when `K` is a richer key type than the wire carries (a
/// value object, or the composite `(sellerId, sku)` type `arrrrny/zorphy#843`
/// will generate a `decodeKey` for); the default reconstructs a `K` from the
/// canonical wire, which is exact for `String`, `num`, `bool` and a
/// `Map<String, Object?>` composite key.
ZfaOutboxCodec<T, K>
zfaDescriptorOutboxCodec<T extends ZorphyEntityBase<K>, K extends Object>(
  ZorphyEntityDescriptor<T> descriptor, {
  required ZorphyBoundaryResult<ZorphyPatch<T>> Function(
    Map<String, Object?> wire,
  )
  patchFromWire,
  ZorphyBoundaryResult<K> Function(Map<String, Object?> wire)? keyFromWire,
}) => _ZfaDescriptorOutboxCodec<T, K>(
  descriptor,
  patchFromWire: patchFromWire,
  keyFromWire: keyFromWire,
);

/// The [zfaDescriptorOutboxCodec] implementation: every member delegates to the
/// descriptor (or the generated patch decoder it was handed), so there is no
/// per-entity key/patch wire logic in the kernel.
final class _ZfaDescriptorOutboxCodec<
  T extends ZorphyEntityBase<K>,
  K extends Object
>
    implements ZfaOutboxCodec<T, K> {
  const _ZfaDescriptorOutboxCodec(
    this._descriptor, {
    required this._patchFromWire,
    required this._keyFromWire,
  });

  final ZorphyEntityDescriptor<T> _descriptor;
  final ZorphyBoundaryResult<ZorphyPatch<T>> Function(Map<String, Object?> wire)
  _patchFromWire;
  final ZorphyBoundaryResult<K> Function(Map<String, Object?> wire)?
  _keyFromWire;

  @override
  Map<String, Object?> encodeKey(K key) =>
      zfaEncodePrincipalKey(_descriptor, key);

  @override
  Map<String, Object?> encodePatch(ZorphyPatch<T> patch) => patch.toWire();

  @override
  ZorphyBoundaryResult<K> decodeKey(Map<String, Object?> wire) {
    final fromWire = _keyFromWire;
    if (fromWire != null) return fromWire(wire);
    final decoded = zfaDecodePrincipalKey(_descriptor, wire);
    if (decoded is BoundaryOk<Object>) {
      final value = decoded.value;
      if (value is K) return BoundaryOk<K>(value);
    }
    return BoundaryErr<K>(
      targetType: _descriptor.typeName,
      violations: <FieldViolation>[
        FieldViolation(
          path: '',
          expected: '$K',
          actual: ZorphyPatchWire.describe(wire),
        ),
      ],
    );
  }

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

  const ZfaOutboxDrain({required this.patches, required this.entries});

  /// The ids of [entries], in resolve order.
  List<String> get entryIds =>
      List<String>.unmodifiable(<String>[for (final e in entries) e.entryId]);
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
Result<ZorphyPatch<T>, AppFailure> zfaMergeThreeWay<T>({
  required ZorphyPatch<T> local,
  required ZorphyPatch<T> remote,
  ZfaConflictStrategy strategy = ZfaConflictStrategy.failOnConflict,
}) {
  final localWire = local.toWire();
  final remoteWire = remote.toWire();
  // Keep only the overlaps the two sides set to DIFFERENT values; an overlap
  // both sides resolved to the same value is convergent, not a conflict.
  final divergent = <String>{
    for (final pointer in local.conflictingPaths(remote))
      if (localWire[pointer.substring(1)] != remoteWire[pointer.substring(1)])
        pointer,
  };
  if (divergent.isEmpty) {
    return Result<ZorphyPatch<T>, AppFailure>.ok(local.composePatches(remote));
  }
  switch (strategy) {
    case ZfaConflictStrategy.localWins:
      return Result<ZorphyPatch<T>, AppFailure>.ok(
        remote.composePatches(local),
      );
    case ZfaConflictStrategy.remoteWins:
      return Result<ZorphyPatch<T>, AppFailure>.ok(
        local.composePatches(remote),
      );
    case ZfaConflictStrategy.failOnConflict:
      final paths = divergent.toList()..sort();
      return Result<ZorphyPatch<T>, AppFailure>.err(
        ConflictFailure.fromTrusted(
          message: 'Three-way merge conflict on: ${paths.join(', ')}',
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
/// - under [ZfaConflictStrategy.failOnConflict] the first divergent key aborts
///   the flush with the typed conflict and leaves the queue intact, so a
///   later flush retries the whole batch.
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

  /// Three-way merges the queued patches against [remotePatches] and returns
  /// the merged patch per key, marking the flushed entries delivered.
  ///
  /// [remotePatches] maps a key to the patch the server applied since the
  /// shared base; a key absent from it is treated as untouched remotely. The
  /// flush is atomic: the first conflict (or codec boundary error) returns an
  /// `Err` and keeps the whole queue for a later retry.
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
  Future<Result<Map<K, ZorphyPatch<T>>, AppFailure>> flush(
    Map<K, ZorphyPatch<T>> remotePatches, {
    ZfaContext? context,
    int? dueAtMillis,
    int? limit,
  }) async {
    final resolution = await resolve(
      remotePatches,
      dueAtMillis: dueAtMillis,
      limit: limit,
    );
    switch (resolution) {
      case Ok<ZfaOutboxDrain<T, K>, AppFailure>(:final value):
        await retire(value);
        return Result<Map<K, ZorphyPatch<T>>, AppFailure>.ok(value.patches);
      case Err<ZfaOutboxDrain<T, K>, AppFailure>(:final failure):
        return Result<Map<K, ZorphyPatch<T>>, AppFailure>.err(failure);
    }
  }

  /// Three-way merges the due queue against [remotePatches] without retiring
  /// it, so a caller can push the result first and retire it only once the push
  /// was accepted (ZFC-C1, #153).
  ///
  /// The first conflict, boundary error or unreadable backend returns an `Err`
  /// with nothing resolved and, because nothing was retired, the queue intact:
  /// an edit is lost only if it is retired without having been pushed.
  Future<Result<ZfaOutboxDrain<T, K>, AppFailure>> resolve(
    Map<K, ZorphyPatch<T>> remotePatches, {
    ZfaContext? context,
    int? dueAtMillis,
    int? limit,
  }) async {
    final queue = dueAtMillis == null
        ? await _storage.readPending()
        : await _storage.readDue(dueAtMillis, limit: limit);
    final entries = limit == null
        ? queue
        : queue.take(limit).toList(growable: false);
    final merged = <K, ZorphyPatch<T>>{};
    final resolvedEntries = <ZfaOutboxEntry>[];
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
          case Ok<ZorphyPatch<T>, AppFailure>(:final value):
            resolved = value;
          case Err<ZorphyPatch<T>, AppFailure>(:final failure):
            return Result<ZfaOutboxDrain<T, K>, AppFailure>.err(failure);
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
  Future<void> retire(ZfaOutboxDrain<T, K> drain) async {
    final pending = <String, ZfaOutboxEntry>{
      for (final entry in await _storage.readPending()) entry.entryId: entry,
    };
    for (final entry in drain.entries) {
      final queued = pending[entry.entryId];
      if (queued == null || queued != entry) continue;
      await _storage.markDelivered(entry.entryId);
    }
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
  /// The key half is [zfaOutboxKeyDigest], the same canonicalisation the
  /// storage's key index uses, never the key values stringified:
  /// `'${keyWire[k]}'` made an `int` key and the same-looking `String` key one
  /// id, so an edit of the row `1` replaced the queued edit of the row `'1'`.
  /// The digest is injective on the wire, so distinct keys keep distinct ids
  /// and equal keys keep one.
  static String _entryIdFor(String requestId, Map<String, Object?> keyWire) =>
      '$requestId:${zfaOutboxKeyDigest(keyWire)}';
}
