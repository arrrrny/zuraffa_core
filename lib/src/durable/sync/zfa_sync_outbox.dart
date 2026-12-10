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

/// Persistence contract for pending entity mutations awaiting sync.
abstract interface class ZfaOutboxStorage {
  /// Appends [entry]; an entry with the same [ZfaOutboxEntry.entryId] replaces
  /// the existing one in place (an enqueue is an upsert, never a duplicate).
  Future<void> enqueue(ZfaOutboxEntry entry);

  /// The pending entries in FIFO order (oldest [ZfaOutboxEntry.createdAtMillis]
  /// first), as an unmodifiable snapshot.
  Future<List<ZfaOutboxEntry>> readPending();

  /// Marks [entryId] delivered (a tombstone the next [compactDelivered] drops).
  /// Idempotent: marking an unknown or already-delivered id is a no-op.
  Future<void> markDelivered(String entryId);

  /// Atomically replaces the whole pending set with [entries] — the
  /// coalesced/merged queue a flush wrote back. Delivered tombstones are kept.
  Future<void> replacePending(List<ZfaOutboxEntry> entries);

  /// Drops every delivered tombstone. Pending entries are never touched.
  Future<void> compactDelivered();
}

/// Pure-Dart in-memory [ZfaOutboxStorage] for proofs, tests and the
/// in-memory persistence descriptor.
final class InMemoryOutboxStorage implements ZfaOutboxStorage {
  final List<ZfaOutboxEntry> _pending = <ZfaOutboxEntry>[];
  final Set<String> _delivered = <String>{};

  @override
  Future<void> enqueue(ZfaOutboxEntry entry) async {
    final index = _pending.indexWhere((e) => e.entryId == entry.entryId);
    if (index >= 0) {
      _pending[index] = entry;
    } else {
      _pending.add(entry);
    }
  }

  @override
  Future<List<ZfaOutboxEntry>> readPending() async =>
      List<ZfaOutboxEntry>.unmodifiable(
        _pending.toList()
          ..sort((a, b) => a.createdAtMillis.compareTo(b.createdAtMillis)),
      );

  @override
  Future<void> markDelivered(String entryId) async {
    _delivered.add(entryId);
    _pending.removeWhere((e) => e.entryId == entryId);
  }

  @override
  Future<void> replacePending(List<ZfaOutboxEntry> entries) async {
    _pending
      ..clear()
      ..addAll(entries);
  }

  @override
  Future<void> compactDelivered() async => _delivered.clear();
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
  /// Every write notifies the [onEnqueued] listeners, which is how a
  /// `ZfaSyncDrainPolicy.onEnqueue()` worker drains without a timer.
  Future<void> enqueue(
    K key,
    ZorphyPatch<T> patch, {
    required String requestId,
    ZfaContext? context,
  }) async {
    final keyWire = _codec.encodeKey(key);
    final pending = await _storage.readPending();
    for (final entry in pending) {
      if (zfaSamePrincipalKey(entry.entityKeyWire, keyWire)) {
        final patchOutcome = _decodePatch(entry);
        if (patchOutcome is Err<ZorphyPatch<T>, AppFailure>) {
          // The queued entry for this key is undecodable, so its patch cannot
          // be composed. Overwrite it in place (same [entryId]) with the fresh
          // patch: an enqueue is an upsert, so this replaces the corrupt entry
          // instead of leaving it in `_pending` to block every future atomic
          // flush.
          await _storage.enqueue(
            ZfaOutboxEntry.fromTrusted(
              entryId: entry.entryId,
              entityType: entry.entityType,
              entityKeyWire: keyWire,
              requestId: requestId,
              patchWire: _codec.encodePatch(patch),
              createdAtMillis: entry.createdAtMillis,
              attemptCount: entry.attemptCount,
              nextRetryAtMillis: entry.nextRetryAtMillis,
              lastError: entry.lastError,
            ),
          );
          _notifyEnqueued();
          return;
        }
        final existing = (patchOutcome as Ok<ZorphyPatch<T>, AppFailure>).value;
        final composed = existing.composePatches(patch);
        await _storage.enqueue(
          ZfaOutboxEntry.fromTrusted(
            entryId: entry.entryId,
            entityType: entry.entityType,
            entityKeyWire: keyWire,
            requestId: requestId,
            patchWire: _codec.encodePatch(composed),
            createdAtMillis: entry.createdAtMillis,
            attemptCount: entry.attemptCount,
            nextRetryAtMillis: entry.nextRetryAtMillis,
            lastError: entry.lastError,
          ),
        );
        _notifyEnqueued();
        return;
      }
    }
    await _storage.enqueue(
      ZfaOutboxEntry.fromTrusted(
        entryId: _entryIdFor(requestId, keyWire),
        entityType: _entityTypeName(T),
        entityKeyWire: keyWire,
        requestId: requestId,
        patchWire: _codec.encodePatch(patch),
        createdAtMillis: _nowMillis(),
        attemptCount: 0,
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
  /// The stamp is a read-modify-write, and [enqueue] is one too, so an entry
  /// queued between the two awaits must not be overwritten by the snapshot:
  /// the pending set is re-read immediately before it is replaced and every
  /// entry the snapshot did not know about is carried over. A later
  /// [ZfaOutboxEntry.createdAtMillis] sorts after the stamped ones, so FIFO
  /// order survives the carry.
  Future<void> recordAttempt({
    required AppFailure failure,
    required int nextRetryAtMillis,
  }) async {
    final pending = await _storage.readPending();
    if (pending.isEmpty) return;
    final stamped = <ZfaOutboxEntry>[
      for (final entry in pending)
        entry.copyWith(
          attemptCount: entry.attemptCount + 1,
          nextRetryAtMillis: nextRetryAtMillis,
          lastError: failure.message,
        ),
    ];
    final known = <String>{for (final entry in pending) entry.entryId};
    final arrived = <ZfaOutboxEntry>[
      for (final entry in await _storage.readPending())
        if (!known.contains(entry.entryId)) entry,
    ];
    await _storage.replacePending(<ZfaOutboxEntry>[...stamped, ...arrived]);
  }

  /// Three-way merges every queued patch against [remotePatches] and returns
  /// the merged patch per key, marking the flushed entries delivered.
  ///
  /// [remotePatches] maps a key to the patch the server applied since the
  /// shared base; a key absent from it is treated as untouched remotely. The
  /// flush is atomic: the first conflict (or codec boundary error) returns an
  /// `Err` and keeps the whole queue for a later retry.
  ///
  /// [dueAtMillis] is the one exception to "every queued patch": when it is
  /// given, an entry whose persisted [ZfaOutboxEntry.nextRetryAtMillis] is
  /// still in the future is skipped — left pending, undecoded and unflushed —
  /// so a retry backoff survives a restart and an early drain costs nothing.
  /// `null` (the default) drains everything, due or not.
  Future<Result<Map<K, ZorphyPatch<T>>, AppFailure>> flush(
    Map<K, ZorphyPatch<T>> remotePatches, {
    ZfaContext? context,
    int? dueAtMillis,
  }) async {
    final pending = await _storage.readPending();
    final merged = <K, ZorphyPatch<T>>{};
    final flushedEntryIds = <String>[];
    for (final entry in pending) {
      final retryAt = entry.nextRetryAtMillis;
      if (dueAtMillis != null && retryAt != null && retryAt > dueAtMillis) {
        continue;
      }
      final keyOutcome = _decodeKey(entry);
      if (keyOutcome is Err<K, AppFailure>) {
        return Result<Map<K, ZorphyPatch<T>>, AppFailure>.err(
          keyOutcome.failure,
        );
      }
      final key = (keyOutcome as Ok<K, AppFailure>).value;
      final patchOutcome = _decodePatch(entry);
      if (patchOutcome is Err<ZorphyPatch<T>, AppFailure>) {
        return Result<Map<K, ZorphyPatch<T>>, AppFailure>.err(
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
            return Result<Map<K, ZorphyPatch<T>>, AppFailure>.err(failure);
        }
      }
      // A repeated key (two entries for one entity) composes onto the merged.
      final existing = merged[key];
      merged[key] = existing == null
          ? resolved
          : existing.composePatches(resolved);
      flushedEntryIds.add(entry.entryId);
    }
    // Nothing is marked delivered until every entry has resolved: the flush
    // is atomic, so a failing decode or conflict leaves the queue intact.
    for (final entryId in flushedEntryIds) {
      await _storage.markDelivered(entryId);
    }
    return Result<Map<K, ZorphyPatch<T>>, AppFailure>.ok(merged);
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
  /// The key half is the canonical key digest (#150), not the key values
  /// stringified. `'${keyWire[k]}'` made an `int` key and the same-looking
  /// `String` key one id — so an edit of the row `1` replaced the queued edit of
  /// the row `'1'` — while two equal composite keys built separately would have
  /// to print identically to collide at all. The digest is injective on the wire,
  /// so distinct keys keep distinct ids and equal keys keep one.
  static String _entryIdFor(String requestId, Map<String, Object?> keyWire) =>
      '$requestId:${zfaPrincipalKeyWireDigest(keyWire)}';
}
