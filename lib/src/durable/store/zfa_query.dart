import 'package:zorphy_annotation/zorphy_annotation.dart';

import 'zfa_index.dart';
import 'zfa_store.dart';

/// A typed, chainable query over a [ZfaStore] (ZFC-008, ZFC-A2 #236).
///
/// A query is built from the generated `<Entity>Fields` descriptors
/// ([ZorphyField]) and [ZorphySort]s — never from reflection — and evaluated
/// against the store's entities of one type:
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
///
/// ## Planning
///
/// When the descriptor declares indexes ([ZfaIndexedDescriptor]), [plan]
/// picks the most selective one for the filter and evaluation runs the filter
/// and the sorts only over that index's candidates. A query with no usable
/// index keeps the full scan, and [ZfaQueryPlan.describe] says so.
final class ZfaQuery<T extends ZorphyEntityBase> {
  /// Creates a query over [descriptor] in [store], optionally pre-filtered by
  /// [_filter] and ordered by [sorts] (applied in order).
  ZfaQuery(
    ZfaStore store,
    ZorphyEntityDescriptor<T> descriptor, {
    this._filter,
    List<ZorphySort<T>> sorts = const [],
  }) : _store = store,
       _descriptor = descriptor,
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

  /// How this query will be evaluated: the index it uses, or a scan.
  ///
  /// [describe] names the index (`index seller, sku (equality)`) or states
  /// `scan`, so a query that silently lost its index is visible.
  ZfaQueryPlan<T> get plan => zfaPlanQuery<T>(_descriptor, _filter);

  /// The matching entities, filtered and ordered, as an unmodifiable list.
  ///
  /// Reads through the store-wide revision, so inside a [ZfaComputed] /
  /// [ZfaEffect] the result subscribes to it. Use [allScoped] to subscribe to
  /// the query's own type only.
  List<T> all() {
    _store.revision;
    return _evaluate(_store.readCandidates<T>(plan));
  }

  /// The matching entities, filtered and ordered, subscribing the reading node
  /// to the query's **type** only.
  List<T> allScoped() {
    final plan = this.plan;
    if (plan.isScan) return _evaluate(_store.readAllScoped<T>(_descriptor));
    _store.subscribeType<T>(_descriptor);
    return _evaluate(_store.readCandidates<T>(plan));
  }

  /// The matching entities, subscribing the reading node only to the scopes a
  /// mutation of which can change the result (the plan's index scope and its
  /// candidate keys) — the read [ZfaStore.watchQuery] evaluates with.
  List<T> watched() => _evaluate(_store.watchPlan<T>(plan));

  List<T> _evaluate(List<T> items) {
    var result = items;
    final filter = _filter;
    if (filter != null) {
      result = result.where(filter.matches).toList(growable: false);
    }
    for (final sort in _sorts) {
      result.sort(sort.compare);
    }
    return List<T>.unmodifiable(result);
  }
}
