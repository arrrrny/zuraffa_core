import 'package:zorphy_annotation/zorphy_annotation.dart';

import '../failure/app_failure.dart';
import '../failure/result.dart';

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

/// An offline-first queue of unsynced entity patches (ZFC-013).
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
/// The outbox is the stateful half of the sync primitive; the merge itself is
/// the pure [zfaMergeThreeWay]. [T] is the entity type the queued patches
/// apply to; [K] is that entity's principal-key type
/// ([ZorphyEntityBase] id), so the queue cannot mix keys of different types.
final class ZfaSyncOutbox<T extends ZorphyEntityBase<K>, K> {
  /// Creates an empty outbox for patches over [T] keyed by [K].
  ZfaSyncOutbox();

  final Map<K, ZorphyPatch<T>> _pending = <K, ZorphyPatch<T>>{};

  /// Whether the queue holds no unsynced patch.
  bool get isEmpty => _pending.isEmpty;

  /// The number of keys with an unsynced patch.
  int get pendingCount => _pending.length;

  /// The keys with an unsynced patch, as an unmodifiable snapshot.
  List<K> get pendingKeys => List<K>.unmodifiable(_pending.keys);

  /// Queues [patch] for [key], composing onto a patch already queued for it.
  void enqueue(K key, ZorphyPatch<T> patch) {
    final existing = _pending[key];
    _pending[key] = existing == null ? patch : existing.composePatches(patch);
  }

  /// Three-way merges every queued patch against [remote] and returns the
  /// merged patch per key, clearing the queue on success.
  ///
  /// [remote] maps a key to the patch the server applied since the shared
  /// base; a key absent from it is treated as untouched remotely. The flush
  /// is atomic: the first conflict returns an [AppFailure.conflict] and keeps
  /// the whole queue for a later retry (AGENTS.md rule 4 — the failure is
  /// typed, never a raw exception across the wire).
  Result<Map<K, ZorphyPatch<T>>, AppFailure> flush(
    Map<K, ZorphyPatch<T>> remote,
  ) {
    final merged = <K, ZorphyPatch<T>>{};
    for (final entry in _pending.entries) {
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
    _pending.clear();
    return Result<Map<K, ZorphyPatch<T>>, AppFailure>.ok(merged);
  }
}
