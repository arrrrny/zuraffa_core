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
/// conflict, so it is excluded here and by every caller. An overlap either
/// side cannot resolve, or resolves to a delete on one side and a value on the
/// other, is divergent: a patch that claims a path it does not carry, or
/// removes what the other still sets, must fail closed rather than converge.
List<String> _divergentPaths<T>(ZorphyPatch<T> local, ZorphyPatch<T> remote) {
  final localWire = local.toWire();
  final remoteWire = remote.toWire();
  return <String>{
    for (final pointer in local.conflictingPaths(remote))
      if (!_resolvedEquals(
        _resolvePointer(localWire, pointer),
        _resolvePointer(remoteWire, pointer),
      ))
        pointer,
  }.toList()..sort();
}

// Sentinels are `final`, not `const`: `const Object()` canonicalizes to a
// single shared instance, so two const sentinels would be identical() and
// never distinguish a delete from an unresolvable pointer.
/// Sentinel for a pointer a patch wire does not carry: the path is in the
/// conflict set but the wire holds no value or op for it, so the merge cannot
/// tell the two sides apart and must diverge (fail closed) instead of reading
/// `null` on both sides as convergence.
final Object _unresolvable = Object();

/// Sentinel for a pointer a delta deletes: a remove is a resolvable fact
/// ("this path is gone"), not an unresolvable one, so remove-vs-remove
/// converges while remove-vs-put diverges.
final Object _deleted = Object();

/// Whether two resolved pointer values are the same edit.
///
/// The sentinels compare by identity — a delete matches only a delete, and an
/// unresolvable side never matches anything — and every other value goes
/// through [zfaDeepEquals] so nested content is compared by structure.
bool _resolvedEquals(Object? local, Object? remote) {
  if (identical(local, _unresolvable) || identical(remote, _unresolvable)) {
    return false;
  }
  if (identical(local, _deleted) || identical(remote, _deleted)) {
    return identical(local, _deleted) && identical(remote, _deleted);
  }
  return zfaDeepEquals(local, remote);
}

/// Resolves a JSON Pointer ([RFC 6901]) against a wire value.
///
/// A pointer names a nested location (`/address/city`), not a top-level map
/// key: reading it as `wire[pointer.substring(1)]` compared `null` with `null`
/// for every nested path and silently declared divergent edits convergent.
///
/// A patch wire also carries collection deltas — a [MapPatchDelta] or
/// [ListPatchDelta] emitted as an op list (`[{'op': ...}]`, the bare step
/// form) or a map wrapper (`{'ops': [{'op': ...}]}`). Those are not navigable
/// as a plain map/list: resolving `/offers/offer-42` as a key into the ops
/// container found `null` on both sides and silently converged divergent
/// edits. A node that is an op container is therefore read as ops
/// ([_resolveToken]): a keyed token matches an op's `key`, a positional token
/// an op's `index`, and a delete resolves to [_deleted]. A container with no
/// op for the token is [_unresolvable] — the patch claims the path but does
/// not carry it, which must fail closed.
Object? _resolvePointer(Object? node, String pointer) {
  if (!pointer.startsWith('/')) return node;
  var current = node;
  for (final raw in pointer.split('/').skip(1)) {
    final token = raw.replaceAll('~1', '/').replaceAll('~0', '~');
    current = _resolveToken(current, token);
    if (identical(current, _unresolvable)) return _unresolvable;
  }
  return current;
}

/// Resolves one token against [node], reading a delta op container as ops and
/// anything else as the plain map/list traversal before it.
Object? _resolveToken(Object? node, String token) {
  final ops = _patchOps(node);
  if (ops != null) {
    for (final op in ops) {
      final key = op['key'];
      if (key != null && key.toString() == token) return _opValue(op);
      final index = op['index'];
      if (index is num && index.toString() == token) return _opValue(op);
    }
    return _unresolvable;
  }
  if (node is Map<String, Object?>) return node[token];
  if (node is List<Object?>) {
    final index = int.tryParse(token);
    if (index == null || index < 0 || index >= node.length) return null;
    return node[index];
  }
  return null;
}

/// The ops a delta op container carries, or null when [node] is not one.
///
/// Handles both spellings zorphy emits: a bare step list (`[{...}]`,
/// `MapPatchDelta.toWireSteps`, and 3.11.7's `toWire`) and the map wrapper
/// (`{'ops': [...]}`, `ListPatchDelta.toWire` and `MapPatchDelta.toWire` in
/// 3.11.8). A list counts as an op container only when every element is an op
/// map with a known op name, so a plain array of data is never mistaken for
/// one and keeps its positional traversal.
List<Map<String, Object?>>? _patchOps(Object? node) {
  final List<Object?>? raw;
  if (node is Map<String, Object?>) {
    final ops = node['ops'];
    if (ops is List<Object?> && _isOpContainer(ops)) {
      raw = ops;
    } else {
      return null;
    }
  } else if (node is List<Object?>) {
    if (!_isOpContainer(node)) return null;
    raw = node;
  } else {
    return null;
  }
  return <Map<String, Object?>>[
    for (final op in raw) op as Map<String, Object?>,
  ];
}

/// The op names zorphy emits, so a data array that happens to hold maps with
/// an `op` key outside this set is not mistaken for a delta.
const Set<String> _opNames = {
  'replaceAll',
  'put',
  'remove',
  'append',
  'removeAt',
  'updateAt',
  'upsert',
};

bool _isOpContainer(List<Object?> ops) =>
    ops.isNotEmpty &&
    ops.every(
      (op) =>
          op is Map<String, Object?> &&
          op['op'] is String &&
          _opNames.contains(op['op']),
    );

/// The group an op name maps to, so [_opValue] can switch on an exhaustive
/// type instead of the open-ended `op['op']` string.
enum _OpKind { remove, put, replaceAll }

/// The total mapping from the [`_opNames`] set to [_OpKind]; a name outside
/// the set is a programmer error and throws rather than falling through.
const Map<String, _OpKind> _opKinds = {
  'remove': _OpKind.remove,
  'removeAt': _OpKind.remove,
  'put': _OpKind.put,
  'upsert': _OpKind.put,
  'updateAt': _OpKind.put,
  'append': _OpKind.put,
  'replaceAll': _OpKind.replaceAll,
};

/// The value an op puts at its path: a delete resolves to [_deleted], a
/// replacement to its carried value (`value`/`item`), and a `replaceAll` to
/// the replacement itself so a deeper pointer can continue into it.
///
/// Switches on [_OpKind] via [_opKinds] — an exhaustive type — rather than on
/// the raw string: a String switch would need a default arm for the analyzer,
/// and that arm is unreachable through the public path (`_patchOps` filters to
/// [_opNames]), which the 100% coverage gate rejects (zuraffa_core#833).
Object? _opValue(Map<String, Object?> op) {
  switch (_opKinds[op['op'] as String]!) {
    case _OpKind.remove:
      return _deleted;
    case _OpKind.put:
      return op['value'] ?? op['item'];
    case _OpKind.replaceAll:
      return op['entries'] ?? op['items'];
  }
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
