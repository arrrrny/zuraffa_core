part of 'zfa_sync_outbox.dart';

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
