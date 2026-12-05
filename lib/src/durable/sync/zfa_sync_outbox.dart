import 'package:zorphy_annotation/zorphy_annotation.dart';

import '../../runtime/failure/app_failure.dart';
import '../../runtime/failure/result.dart';

/// The signature of a custom conflict-resolution function (ZFC-013, #46).
///
/// It receives the two diverged patches and the wall-clock time each side last
/// wrote the entity, and returns the patch that should win. A [ZfaCustomMerge]
/// delegates to one of these.
typedef ZfaConflictResolver<T> =
    ZorphyPatch<T> Function({
      required ZorphyPatch<T> local,
      required ZorphyPatch<T> remote,
      required DateTime localTime,
      required DateTime remoteTime,
    });

/// A pluggable merge policy for a three-way sync conflict (ZFC-013, #46).
///
/// [zfaMergeThreeWay] auto-resolves only the unambiguous cases (disjoint edits
/// compose, convergent same-value edits agree) and surfaces every genuine
/// divergence as an [AppFailure.conflict]. A [ZfaConflictStrategy] is the
/// caller-supplied policy that decides which side wins once a conflict is
/// declared — the offline-first counterpart to leaving both deltas for a manual
/// resolution.
///
/// The hierarchy is `sealed`, so a `switch` over it is exhaustive (AGENTS.md
/// rule 3). [T] is the entity type the patches apply to. Resolution is pure and
/// reflection-free: it reads only the patches and the two timestamps, so it is
/// valid under AOT (AGENTS.md rule 1).
sealed class ZfaConflictStrategy<T> {
  const ZfaConflictStrategy();

  /// Returns the patch that wins the conflict between [local] and [remote].
  ///
  /// [localTime] / [remoteTime] are the instants each side last wrote the
  /// entity; only [ZfaLastWriteWins] consults them.
  ZorphyPatch<T> resolve({
    required ZorphyPatch<T> local,
    required ZorphyPatch<T> remote,
    required DateTime localTime,
    required DateTime remoteTime,
  });
}

/// Keeps the server's patch, discarding the queued local edit (ZFC-013, #46).
final class ZfaServerWins<T> extends ZfaConflictStrategy<T> {
  const ZfaServerWins();

  @override
  ZorphyPatch<T> resolve({
    required ZorphyPatch<T> local,
    required ZorphyPatch<T> remote,
    required DateTime localTime,
    required DateTime remoteTime,
  }) => remote;
}

/// Keeps the local patch, overwriting the server's change (ZFC-013, #46).
final class ZfaClientWins<T> extends ZfaConflictStrategy<T> {
  const ZfaClientWins();

  @override
  ZorphyPatch<T> resolve({
    required ZorphyPatch<T> local,
    required ZorphyPatch<T> remote,
    required DateTime localTime,
    required DateTime remoteTime,
  }) => local;
}

/// Keeps whichever side wrote the entity most recently (ZFC-013, #46).
///
/// A tie (equal timestamps) resolves to the local patch, a deterministic
/// client-favoured break.
///
/// The break is deterministic per call, not globally convergent: two replicas
/// that see the same conflict have their local/remote roles swapped, so on an
/// exact tie each keeps its own side. Wall-clock skew compounds this, so a
/// caller must not assume [ZfaLastWriteWins] alone guarantees convergence.
final class ZfaLastWriteWins<T> extends ZfaConflictStrategy<T> {
  const ZfaLastWriteWins();

  @override
  ZorphyPatch<T> resolve({
    required ZorphyPatch<T> local,
    required ZorphyPatch<T> remote,
    required DateTime localTime,
    required DateTime remoteTime,
  }) => remoteTime.isAfter(localTime) ? remote : local;
}

/// Delegates conflict resolution to a caller-supplied [merge] function
/// (ZFC-013, #46).
final class ZfaCustomMerge<T> extends ZfaConflictStrategy<T> {
  const ZfaCustomMerge(this.merge);

  /// The function that decides the winning patch.
  final ZfaConflictResolver<T> merge;

  @override
  ZorphyPatch<T> resolve({
    required ZorphyPatch<T> local,
    required ZorphyPatch<T> remote,
    required DateTime localTime,
    required DateTime remoteTime,
  }) => merge(
    local: local,
    remote: remote,
    localTime: localTime,
    remoteTime: remoteTime,
  );
}

/// Three-way merge of two patches that diverged from a common base (ZFC-013).
///
/// [local] and [remote] are the deltas each replica applied since the base
/// both started from. The merge is the offline-first primitive a sync layer
/// runs when a queued local change meets the server's change for the same
/// entity:
///
/// - **Disjoint edits** — [ZorphyPatch.conflictingPaths] returns the empty
///   set, so the two deltas touch different fields. They compose with
///   [ZorphyPatch.composePatches] (`local` first, then `remote`, the
///   left-to-right law `apply(x) == remote.apply(local.apply(x))`) and the
///   combined patch is returned as an [Ok].
/// - **Convergent edits** — both sides changed the same field to the *same*
///   value (an idempotent retry, or two replicas that independently reached
///   the same result). The overlap is not a conflict: the shared value is
///   kept and the merge succeeds. This is resolved without a `base` because
///   equal outcomes are provably convergent regardless of the ancestor.
/// - **Divergent edits** — the conflict set still holds a path the two sides
///   set to *different* values, so both sides changed the same JSON pointer
///   differently. The merge is flagged as an [AppFailure.conflict] (code
///   `sync.conflict`) whose message lists the conflicting pointers in a
///   stable, sorted order; nothing is composed and the caller keeps both
///   deltas for a manual resolution.
///
/// **Limitations (deliberate, conservative):**
/// - **No `base` / tombstone** — delete-vs-edit cannot be told apart from
///   edit-vs-edit, so a delete meeting an edit is surfaced as a divergent
///   conflict rather than silently resolved. A caller that needs true
///   ancestor reconciliation supplies the resolved deltas; this primitive
///   only auto-resolves the unambiguous convergent case.
/// - **Top-level granularity** — [ZorphyPatch.conflictingPaths] intersects
///   [ZorphyPatch.changedPaths], which is the top-level `toWire()` keys. Two
///   patches that both touch `address` but different sub-fields collide on
///   `/address`, and a genuine nested conflict reports `/address` rather than
///   the exact sub-pointer. The deep fix belongs upstream in zorphy's
///   `changedPaths`/`conflictingPaths`; until then this merge inherits the
///   top-level granularity and a same-top-level disjoint edit is reported as
///   a conflict (pinned by a characterization test).
///
/// The merge is pure and reflection-free: it reads only the patches' changed
/// paths, their wire values, and their composition, so it is valid under AOT
/// (AGENTS.md rule 1).
Result<ZorphyPatch<T>, AppFailure> zfaMergeThreeWay<T>({
  required ZorphyPatch<T> local,
  required ZorphyPatch<T> remote,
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
  if (divergent.isNotEmpty) {
    final paths = divergent.toList()..sort();
    return Result<ZorphyPatch<T>, AppFailure>.err(
      AppFailure.conflict(
        message: 'Three-way merge conflict on: ${paths.join(', ')}',
        code: 'sync.conflict',
      ),
    );
  }
  return Result<ZorphyPatch<T>, AppFailure>.ok(local.composePatches(remote));
}

/// The storage seam the [ZfaSyncOutbox] persists its queue and tombstones
/// through (ZFC-023).
///
/// The outbox is the offline-first merge discipline; the storage is the durable
/// face it keeps the pending patches and the delivered-key tombstones behind. An
/// in-memory adapter backs a single process, a disk/wire adapter carries the
/// queue across restarts — the outbox above it is the same code either way
/// (AGENTS.md rule 1, reflection-free).
abstract interface class ZfaOutboxStorage<T extends ZorphyEntityBase<K>, K> {
  /// The queued patch per key, as an unmodifiable snapshot.
  Map<K, ZorphyPatch<T>> readPending();

  /// Replaces the whole pending queue with [pending].
  ///
  /// **Atomicity requirement (ZFC-023):** a durable adapter must make the
  /// read-modify-write pairs the outbox runs (`readPending` then
  /// `writePending`, and the `readTombstones`/`writeTombstones` pair) atomic
  /// with respect to other writers, or serialize all outbox access through a
  /// single owner. The in-memory default is single-threaded and trivially
  /// safe; a disk/wire adapter that lets a concurrent writer interleave an
  /// [enqueue] between a [ZfaSyncOutbox.flush] read and its `markDelivered`
  /// write would otherwise lose that late edit (the flush's `markDelivered`
  /// guards this by removing only keys whose pending patch is unchanged since
  /// the flush, but a fully atomic seam removes the hazard at the source).
  void writePending(Map<K, ZorphyPatch<T>> pending);

  /// The delivered-key tombstones, as an unmodifiable snapshot.
  Set<K> readTombstones();

  /// Replaces the whole tombstone set with [tombstones].
  void writeTombstones(Set<K> tombstones);
}

/// An in-memory [ZfaOutboxStorage] (ZFC-023).
///
/// The default seam: a single process holds the queue and tombstones in maps. A
/// restart that must keep unsynced edits across processes supplies its own
/// [ZfaOutboxStorage]; the outbox above it is unchanged.
final class InMemoryZfaOutboxStorage<T extends ZorphyEntityBase<K>, K>
    implements ZfaOutboxStorage<T, K> {
  Map<K, ZorphyPatch<T>> _pending = <K, ZorphyPatch<T>>{};
  Set<K> _tombstones = <K>{};

  @override
  Map<K, ZorphyPatch<T>> readPending() =>
      Map<K, ZorphyPatch<T>>.unmodifiable(_pending);

  @override
  void writePending(Map<K, ZorphyPatch<T>> pending) =>
      _pending = <K, ZorphyPatch<T>>{...pending};

  @override
  Set<K> readTombstones() => Set<K>.unmodifiable(_tombstones);

  @override
  void writeTombstones(Set<K> tombstones) => _tombstones = <K>{...tombstones};
}

/// The patch-serialization seam a durable [ZfaOutboxStorage] uses (ZFC-023).
///
/// [encodePatch] / [decodePatch] must round-trip **composition**, not just a
/// single apply: a queued patch is the cumulative composition of every edit to
/// its key, so a decode of an encode must reproduce the same `toWire()` map the
/// composed patch carries. [T] is the entity type; [K] its principal-key type.
abstract interface class ZfaOutboxCodec<T extends ZorphyEntityBase<K>, K> {
  /// Encodes [patch] to its wire map.
  Map<String, Object?> encodePatch(ZorphyPatch<T> patch);

  /// Decodes a wire [raw] map back into a patch.
  ZorphyPatch<T> decodePatch(Map<String, Object?> raw);
}

/// An offline-first queue of unsynced entity patches (ZFC-013, ZFC-023).
///
/// While a replica is offline every local edit is [enqueue]d as a patch keyed
/// by the entity's principal key; a second edit to the same key composes onto
/// the first ([ZorphyPatch.composePatches]) so the queue holds one cumulative
/// patch per key. On reconnect [flush] three-way merges each queued patch
/// against the server's patch for the same key ([zfaMergeThreeWay]):
///
/// - a key the server did not touch flushes as the local patch alone;
/// - a key both sides touched flushes only when the edits are disjoint;
/// - the first overlapping key aborts the flush with the typed conflict and
///   leaves the queue intact, so a later flush retries the whole batch.
///
/// The queue and the delivered-key tombstones live behind a [ZfaOutboxStorage]
/// (default an in-memory one). A successful [flush] **tombstones** every
/// delivered key ([markDelivered]) rather than erasing it, so a reopen over the
/// same storage cannot resurrect a delivered edit; [compactDelivered] reclaims
/// the tombstones once the reconnect is durably acknowledged.
///
/// The outbox is the stateful half of the sync primitive; the merge itself is
/// the pure [zfaMergeThreeWay]. [T] is the entity type the queued patches
/// apply to; [K] is that entity's principal-key type
/// ([ZorphyEntityBase] id), so the queue cannot mix keys of different types.
final class ZfaSyncOutbox<T extends ZorphyEntityBase<K>, K> {
  /// Creates an empty outbox for patches over [T] keyed by [K], backed by
  /// [storage] (default a fresh in-memory one).
  ZfaSyncOutbox({ZfaOutboxStorage<T, K>? storage})
    : _storage = storage ?? InMemoryZfaOutboxStorage<T, K>();

  final ZfaOutboxStorage<T, K> _storage;

  /// The storage this outbox persists its queue and tombstones through.
  ZfaOutboxStorage<T, K> get storage => _storage;

  /// Whether the queue holds no unsynced patch.
  bool get isEmpty => _storage.readPending().isEmpty;

  /// The number of keys with an unsynced patch.
  int get pendingCount => _storage.readPending().length;

  /// The keys with an unsynced patch, as an unmodifiable snapshot.
  List<K> get pendingKeys => List<K>.unmodifiable(_storage.readPending().keys);

  /// The delivered-key tombstones, as an unmodifiable snapshot.
  Set<K> get tombstones => _storage.readTombstones();

  /// Queues [patch] for [key], composing onto a patch already queued for it.
  void enqueue(K key, ZorphyPatch<T> patch) {
    final pending = <K, ZorphyPatch<T>>{..._storage.readPending()};
    final existing = pending[key];
    pending[key] = existing == null ? patch : existing.composePatches(patch);
    _storage.writePending(pending);
  }

  /// Three-way merges every queued patch against [remote] and returns the
  /// merged patch per key, tombstoning the delivered keys on success.
  ///
  /// [remote] maps a key to the patch the server applied since the shared
  /// base; a key absent from it is treated as untouched remotely. The flush
  /// is atomic: the first conflict returns an [AppFailure.conflict] and keeps
  /// the whole queue for a later retry (AGENTS.md rule 4 — the failure is
  /// typed, never a raw exception across the wire).
  Result<Map<K, ZorphyPatch<T>>, AppFailure> flush(
    Map<K, ZorphyPatch<T>> remote,
  ) {
    final pending = _storage.readPending();
    final merged = <K, ZorphyPatch<T>>{};
    for (final entry in pending.entries) {
      final theirPatch = remote[entry.key];
      if (theirPatch == null) {
        merged[entry.key] = entry.value;
        continue;
      }
      final outcome = zfaMergeThreeWay(local: entry.value, remote: theirPatch);
      switch (outcome) {
        case Ok(:final value):
          merged[entry.key] = value;
        case Err(:final failure):
          return Result<Map<K, ZorphyPatch<T>>, AppFailure>.err(failure);
      }
    }
    markDelivered(merged.keys.toSet(), delivered: pending);
    return Result<Map<K, ZorphyPatch<T>>, AppFailure>.ok(merged);
  }

  /// Tombstones [keys] as delivered and drops them from the pending queue
  /// (ZFC-023).
  ///
  /// A delivered key is recorded, not erased, so a reopen over the same storage
  /// cannot resurrect it. The tombstone set is left holding exactly its prior
  /// members union [keys].
  ///
  /// When [delivered] is supplied — as [flush] does, with the pending snapshot
  /// it read — a key is dropped from the queue only if its currently-pending
  /// patch is still equal to the one that snapshot held. An edit a concurrent
  /// writer enqueued to a just-delivered key between the flush's read and this
  /// write is therefore preserved (composed-on) rather than silently removed;
  /// the tombstone still records the key as delivered, so the preserved edit
  /// flushes on the next round. With no [delivered] snapshot (a direct caller
  /// explicitly naming the keys to drop) every named key is removed as before.
  void markDelivered(Set<K> keys, {Map<K, ZorphyPatch<T>>? delivered}) {
    final tombstones = <K>{..._storage.readTombstones()}..addAll(keys);
    _storage.writeTombstones(tombstones);
    final pending = <K, ZorphyPatch<T>>{..._storage.readPending()}
      ..removeWhere(
        (key, patch) =>
            keys.contains(key) &&
            (delivered == null || patch == delivered[key]),
      );
    _storage.writePending(pending);
  }

  /// Clears every delivered-key tombstone and returns the set that was cleared
  /// (ZFC-023).
  ///
  /// Called once a reconnect is durably acknowledged: the tombstones have
  /// served their purpose (a delivered edit must not reappear) and the storage
  /// is reclaimed. The pending queue is untouched.
  Set<K> compactDelivered() {
    final cleared = _storage.readTombstones();
    _storage.writeTombstones(<K>{});
    return cleared;
  }

  /// Coalesces the queue to one net patch per key and drops cancelled-out keys
  /// (ZFC-013, #46).
  ///
  /// [enqueue] already composes a repeated edit onto the patch queued for the
  /// same key, so the queue holds at most one cumulative patch per key;
  /// compaction makes that explicit and removes any key whose cumulative patch
  /// carries no change (an edit that net-cancelled to the empty patch). The
  /// queue is left holding exactly the returned entries, and the result is an
  /// unmodifiable snapshot safe to iterate while the outbox keeps working.
  Map<K, ZorphyPatch<T>> compactPendingPatches() {
    final compacted = <K, ZorphyPatch<T>>{};
    for (final entry in _storage.readPending().entries) {
      if (entry.value.isNotEmpty) {
        compacted[entry.key] = entry.value;
      }
    }
    _storage.writePending(compacted);
    return Map<K, ZorphyPatch<T>>.unmodifiable(compacted);
  }
}
