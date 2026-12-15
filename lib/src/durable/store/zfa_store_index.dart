part of 'zfa_store.dart';

/// One index's canonical tuples across a mutation, computed once so the
/// validation pass and the maintenance pass share the work.
final class _IndexUpdate {
  _IndexUpdate(this.index, this.previousTuple, this.nextTuple, this.nextValues);

  final _MaintainedIndex index;

  /// The canonical tuple of the row before the write, or `null` on an insert.
  final String? previousTuple;

  /// The canonical tuple of the row after the write.
  final String nextTuple;

  /// The component values of the row after the write.
  final List<Object?> nextValues;
}

/// One type's maintained index: the declaration, plus the tuple → keys map.
///
/// The declaration is generic over the entity type, but the store holds every
/// index of a bucket in one list, so the handle captures the typed accessors as
/// closures and stays non-generic. The casts inside them are checked at
/// runtime and always hold: a bucket is keyed by `(typeName, principal-key
/// field)`, so every entity written through the descriptor that declared this
/// index IS its `T`.
final class _MaintainedIndex {
  _MaintainedIndex._(this.name, this.paths, this._tupleOf, this._valuesOf);

  static _MaintainedIndex of<T extends ZorphyEntityBase<Object?>>(
    ZfaStoreIndex<T> index,
  ) => _MaintainedIndex._(
    index.name,
    index.paths,
    (entity) => index.tupleOf(entity as T),
    (entity) => index.valuesOf(entity as T),
  );

  final String name;
  final Set<String> paths;
  final String Function(ZorphyEntityBase<Object?> entity) _tupleOf;
  final List<Object?> Function(ZorphyEntityBase<Object?> entity) _valuesOf;
  final Map<String, _IndexEntry> _byTuple = <String, _IndexEntry>{};

  /// The tuple of [entity] as raw component values.
  List<Object?> valuesOf(ZorphyEntityBase<Object?> entity) => _valuesOf(entity);

  /// Adds [key] under [entity]'s tuple, answering the tuple whose key set
  /// changed, or `null` when it already held the key.
  String? record(ZorphyEntityBase<Object?> entity, String key) {
    final values = _valuesOf(entity);
    return recordTuple(zfaIndexTupleKey(values), values, key);
  }

  /// Adds [key] under the canonical [tuple] carrying [values], answering the
  /// tuple whose key set changed, or `null` when it already held the key.
  String? recordTuple(String tuple, List<Object?> values, String key) {
    final entry = _byTuple.putIfAbsent(tuple, () => _IndexEntry(values));
    return entry.keys.add(key) ? tuple : null;
  }

  /// Removes [key] from [entity]'s tuple, answering the tuple whose key set
  /// changed, or `null` when it held none.
  String? forget(ZorphyEntityBase<Object?> entity, String key) =>
      forgetTuple(_tupleOf(entity), key);

  /// Removes [key] from the canonical [tuple], answering it when its key set
  /// changed, or `null` when it held none.
  String? forgetTuple(String tuple, String key) {
    final entry = _byTuple[tuple];
    if (entry == null) return null;
    if (!entry.keys.remove(key)) return null;
    if (entry.keys.isEmpty) _byTuple.remove(tuple);
    return tuple;
  }

  /// The keys stored under exactly [values].
  Set<String> exact(List<Object?> values) =>
      _byTuple[zfaIndexTupleKey(values)]?.keys ?? const <String>{};

  /// The keys stored under any tuple beginning with [values].
  Set<String> prefix(List<Object?> values) {
    final prefix = zfaIndexPrefixKey(values);
    final out = <String>{};
    for (final entry in _byTuple.entries) {
      if (entry.key.startsWith(prefix)) out.addAll(entry.value.keys);
    }
    return out;
  }

  /// The keys whose tuple's first component satisfies [accepts].
  Set<String> range(bool Function(Object? value) accepts) {
    final out = <String>{};
    for (final entry in _byTuple.values) {
      if (accepts(entry.values.first)) out.addAll(entry.keys);
    }
    return out;
  }
}

/// One tuple's row in a [_MaintainedIndex]: the component values (kept for
/// range comparisons, which the canonical text cannot order) and its keys.
final class _IndexEntry {
  _IndexEntry(this.values);

  final List<Object?> values;
  final Set<String> keys = <String>{};
}
