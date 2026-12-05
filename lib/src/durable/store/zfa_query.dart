import 'package:zorphy_annotation/zorphy_annotation.dart';

import 'zfa_store.dart';

/// A typed, chainable query over a [ZfaStore] (ZFC-008).
///
/// A query is built from the generated `<Entity>Fields` descriptors
/// ([ZorphyField]) and [ZorphySort]s — never from reflection — and evaluated
/// in memory against the store's entities of one type:
///
/// ```dart
/// store.query(Product.descriptor)
///   .where(ProductFields.price.lessThan(100))
///   .orderBy(ProductFields.price.desc())
///   .all();
/// ```
///
/// [where] and [orderBy] return a NEW query (queries are immutable builders),
/// so a base query can branch into several refined ones. [all] reads through
/// [ZfaStore.readAll], so inside a [ZfaComputed] / [ZfaEffect] the result
/// recomputes when the store changes.
final class ZfaQuery<T extends ZorphyEntityBase> {
  /// Creates a query over [descriptor] in [store], optionally pre-filtered by
  /// [filter] and ordered by [sorts] (applied in order).
  ZfaQuery(
    ZfaStore store,
    ZorphyEntityDescriptor<T> descriptor, {
    ZorphyFilter<T>? filter,
    List<ZorphySort<T>> sorts = const [],
  }) : _store = store,
       _descriptor = descriptor,
       _filter = filter,
       _sorts = List<ZorphySort<T>>.unmodifiable(sorts);

  final ZfaStore _store;
  final ZorphyEntityDescriptor<T> _descriptor;
  final ZorphyFilter<T>? _filter;
  final List<ZorphySort<T>> _sorts;

  /// A new query that additionally requires [filter] to match.
  ZfaQuery<T> where(ZorphyFilter<T> filter) =>
      ZfaQuery<T>(_store, _descriptor, filter: filter, sorts: _sorts);

  /// A new query ordered by [sort] as the final (primary) sort key.
  ZfaQuery<T> orderBy(ZorphySort<T> sort) => ZfaQuery<T>(
    _store,
    _descriptor,
    filter: _filter,
    sorts: <ZorphySort<T>>[..._sorts, sort],
  );

  /// The matching entities, filtered and ordered, as an unmodifiable list.
  List<T> all() {
    var items = _store.readAll<T>(_descriptor);
    final filter = _filter;
    if (filter != null) {
      items = items.where(filter.matches).toList(growable: false);
    }
    for (final sort in _sorts) {
      items.sort(sort.compare);
    }
    return List<T>.unmodifiable(items);
  }
}
