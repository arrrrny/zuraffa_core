import 'dart:collection';

import 'package:zorphy_annotation/zorphy_annotation.dart';

import 'zfa_index.dart';
import 'zfa_principal_key.dart';
import 'zfa_store_access.dart';
import 'zfa_watch.dart';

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
///   .limit(20)
///   .all();
/// ```
///
/// [where], [orderBy], [limit], [offset] and [after] return a NEW query
/// (queries are immutable builders), so a base query can branch into several
/// refined ones. [all] reads through [ZfaStore.readAll], so inside a
/// [ZfaComputed] / [ZfaEffect] the result recomputes when the store changes.
///
/// ## Planning
///
/// When the descriptor declares indexes (`ZorphyEntityDescriptor.indexes`), [plan]
/// picks the most selective one for the filter and evaluation runs the filter
/// and the sorts only over that index's candidates. A query with no usable
/// index keeps the full scan, and [ZfaQueryPlan.describe] says so.
///
/// ## Windowing and aggregates
///
/// [limit] / [offset] bound the result, [after] is a keyset cursor, and
/// [firstOrNull] / [count] / [exists] summarize it without materializing an
/// ordered result ([watchFirst] / [watchCount] / [watchExists] are their
/// reactive forms). A query that applies an order (it has a sort or a cursor)
/// is a total order: the principal key is appended as the final tiebreaker
/// when no sort already names it, so two pages can neither overlap nor skip a
/// row. A bare [limit] with no order streams the store's candidates and stops
/// as soon as its window is full.
final class ZfaQuery<T extends ZorphyEntityBase<Object?>> {
  /// Creates a query over [descriptor] in [store], optionally pre-filtered by
  /// [_filter], ordered by [sorts] (applied in order) and windowed by
  /// [_limit] / [_offset] / [_after].
  ZfaQuery(
    ZfaStoreAccess store,
    ZorphyEntityDescriptor<T> descriptor, {
    this._filter,
    List<ZorphySort<T>> sorts = const [],
    this._limit,
    this._offset = 0,
    this._after,
  }) : _store = store,
       _descriptor = descriptor,
       _sorts = List<ZorphySort<T>>.unmodifiable(sorts) {
    final limit = _limit;
    if (limit != null && limit < 0) {
      throw ArgumentError.value(limit, 'limit', 'must not be negative');
    }
    if (_offset < 0) {
      throw ArgumentError.value(_offset, 'offset', 'must not be negative');
    }
  }

  final ZfaStoreAccess _store;
  final ZorphyEntityDescriptor<T> _descriptor;
  final ZorphyFilter<T>? _filter;
  final List<ZorphySort<T>> _sorts;
  final int? _limit;
  final int _offset;
  final T? _after;

  /// A new query that additionally requires [filter] to match.
  ZfaQuery<T> where(ZorphyFilter<T> filter) {
    final existing = _filter;
    return _copy(filter: existing == null ? filter : existing.and(filter));
  }

  /// A new query ordered by [sort] as the final (primary) sort key.
  ZfaQuery<T> orderBy(ZorphySort<T> sort) =>
      _copy(sorts: <ZorphySort<T>>[..._sorts, sort]);

  /// A new query returning at most [count] entities.
  ZfaQuery<T> limit(int count) => _copy(limit: count);

  /// A new query skipping the first [count] matching entities.
  ///
  /// With no order a window is streamed, so it costs O(offset + limit); an
  /// ordered window keeps a bounded top-k buffer of `offset + limit` instead.
  ZfaQuery<T> offset(int count) => _copy(offset: count);

  /// A new query resuming strictly after [cursor].
  ///
  /// Keyset pagination: the position is the cursor entity's sort tuple, not a
  /// row count, so rows upserted before it between two pages cannot shift the
  /// window (unlike [offset]). The cursor is the last entity of the previous
  /// page; a query with a cursor always applies a total order.
  ZfaQuery<T> after(T cursor) => _copy(after: cursor);

  ZfaQuery<T> _copy({
    ZorphyFilter<T>? filter,
    List<ZorphySort<T>>? sorts,
    int? limit,
    int? offset,
    T? after,
  }) => ZfaQuery<T>(
    _store,
    _descriptor,
    filter: filter ?? _filter,
    sorts: sorts ?? _sorts,
    limit: limit ?? _limit,
    offset: offset ?? _offset,
    after: after ?? _after,
  );

  /// How this query will be evaluated: the index it uses, or a scan.
  ///
  /// [describe] names the index (`index seller, sku (equality)`) or states
  /// `scan`, so a query that silently lost its index is visible.
  ZfaQueryPlan<T> get plan => zfaPlanQuery<T>(_descriptor, _filter);

  /// The sort keys this query applies, in priority order: the caller's sorts
  /// (last `orderBy` first, the repo's established precedence) and, when the
  /// query applies an order, the principal key as the final tiebreaker
  /// (unless a sort already names it).
  ///
  /// A limited query with no order applies no sort at all and answers empty.
  List<String> get sortKeys {
    if (!_ordered) return const <String>[];
    final principal = _principalPointer;
    return List<String>.unmodifiable(<String>[
      for (final sort in _sorts.reversed) sort.field.pointer,
      if (!_sorts.any((sort) => sort.field.pointer == principal)) principal,
    ]);
  }

  /// The matching entities, filtered, ordered and windowed, as an unmodifiable
  /// list.
  ///
  /// Reads through the store-wide revision, so inside a [ZfaComputed] /
  /// [ZfaEffect] the result subscribes to it. Use [allScoped] to subscribe to
  /// the query's own type only.
  List<T> all() {
    _store.revision;
    return _collect(_store.candidatesOf<T>(plan));
  }

  /// The matching entities, filtered, ordered and windowed, subscribing the
  /// reading node to the query's **type** only.
  List<T> allScoped() {
    _store.subscribeType<T>(_descriptor);
    return _collect(_store.candidatesOf<T>(plan));
  }

  /// The matching entities, subscribing the reading node only to the scopes a
  /// mutation of which can change the result (the plan's index scope and its
  /// candidate keys) — the read [ZfaStore.watchQuery] evaluates with.
  List<T> watched() => _collect(_store.watchPlan<T>(plan));

  /// The first matching entity in the effective order, or `null`.
  ///
  /// Streams and stops at the first match when the query applies no order; an
  /// ordered query keeps a bounded top-k buffer of `offset + 1` instead of
  /// sorting the candidate set.
  T? firstOrNull() {
    _store.revision;
    return _firstOf(_store.candidatesOf<T>(plan));
  }

  /// How many entities the window holds, without building it.
  ///
  /// Equivalent to `all().length`, but it never sorts and never allocates a
  /// result list: with an index plan it walks that index's candidates.
  int count() {
    _store.revision;
    return _countOf(_store.candidatesOf<T>(plan));
  }

  /// Whether the window holds at least one entity, without building it.
  ///
  /// Stops at the first entity past [offset]; `limit(0)` is empty by
  /// definition.
  bool exists() {
    _store.revision;
    return _existsOf(_store.candidatesOf<T>(plan));
  }

  /// A cancellable watch over [firstOrNull], recomputed only when a change can
  /// alter it.
  ZfaWatch<T?> watchFirst() =>
      _store.watchValue<T?>(firstOrNull, _watchedFirst);

  /// A cancellable watch over [count], recomputed only when a change can alter
  /// it.
  ZfaWatch<int> watchCount() => _store.watchValue<int>(count, _watchedCount);

  /// A cancellable watch over [exists], recomputed only when a change can
  /// alter it.
  ZfaWatch<bool> watchExists() =>
      _store.watchValue<bool>(exists, _watchedExists);

  T? _watchedFirst() => _firstOf(_store.watchCandidates<T>(plan));

  int _watchedCount() => _countOf(_store.watchCandidates<T>(plan));

  bool _watchedExists() => _existsOf(_store.watchCandidates<T>(plan));

  /// Whether this query applies an order at all: an explicit sort or a keyset
  /// cursor (which needs one to position itself).
  bool get _ordered => _sorts.isNotEmpty || _after != null;

  /// The JSON pointer of the principal key's first field.
  ///
  /// A principal key may be composite: this is the component [sortKeys]
  /// reports as the tiebreaker, not the whole identity.
  String get _principalPointer => '/${_descriptor.zfaPrincipalKeyField.name}';

  /// The canonical text of [entity]'s principal key, the total-order
  /// tiebreaker: stable across processes and replicas.
  ///
  /// Injective within one bucket, but a scan spans every bucket of a
  /// [typeName][ZorphyEntityDescriptor.typeName] and two descriptors of that
  /// type can key on different fields, so two distinct rows can render the
  /// same text. [_topK] breaks that tie by insertion order.
  String _principalOrder(T entity) =>
      zfaCanonicalKeyText(_descriptor.zfaPrincipalKeyOf(entity));

  /// The effective order of two sort entries: the caller's sorts (last
  /// `orderBy` first), then the principal key. Returns 0 when the rows tie on
  /// all of them; the top-k set breaks that residual tie by insertion sequence.
  int _compareEntries(_SortEntry<T> a, _SortEntry<T> b) {
    for (final sort in _sorts.reversed) {
      final order = sort.compare(a.entity, b.entity);
      if (order != 0) return order;
    }
    return a.principal.compareTo(b.principal);
  }

  /// The effective order of two raw entities, for the aggregate/stream paths
  /// that hold no entries: each principal is computed on the spot. Those paths
  /// do not sort, so caching would buy nothing; the ordering is identical to
  /// the old inline comparison.
  int _compare(T a, T b) => _compareEntries(
    _SortEntry<T>(a, _principalOrder, 0),
    _SortEntry<T>(b, _principalOrder, 0),
  );

  /// Whether [entity] passes the filter. The cursor is decided separately by
  /// [_matches] / the entry path, where the principal is already cached.
  bool _passesFilter(T entity) {
    final filter = _filter;
    return filter == null || filter.matches(entity);
  }

  /// Whether [entity] is in the window before ordering: it passes the filter
  /// and lies strictly after the cursor.
  bool _matches(T entity) {
    if (!_passesFilter(entity)) return false;
    final after = _after;
    if (after != null && _compare(entity, after) <= 0) return false;
    return true;
  }

  /// The windowed result over [candidates].
  List<T> _collect(Iterable<T> candidates) {
    final limit = _limit;
    if (limit == 0) return List<T>.empty();
    if (!_ordered) return _stream(candidates);
    final sorted = _topK(candidates, limit == null ? null : _offset + limit);
    // `sorted` holds at most offset + limit, so skipping the offset IS the
    // window (and a skip past the end is the documented empty answer).
    return List<T>.unmodifiable(sorted.skip(_offset).toList(growable: false));
  }

  /// The first `offset..offset+limit` matches in candidate order, stopping as
  /// soon as the window is full.
  List<T> _stream(Iterable<T> candidates) {
    final limit = _limit;
    final window = _window(candidates);
    return List<T>.unmodifiable(limit == null ? window : window.take(limit));
  }

  /// Every match past [offset], in candidate order, lazily.
  Iterable<T> _window(Iterable<T> candidates) sync* {
    var skipped = 0;
    for (final entity in candidates) {
      if (!_matches(entity)) continue;
      if (skipped < _offset) {
        skipped++;
        continue;
      }
      yield entity;
    }
  }

  /// The first [capacity] matches in effective order (every match when
  /// [capacity] is `null`), ascending.
  ///
  /// With a capacity this is a bounded top-k: the ordered buffer never holds
  /// more than [capacity] entities, so the work is O(n log capacity) rather
  /// than the O(n log n) of sorting the candidate set.
  ///
  /// Candidates are held as [_SortEntry]s, so the principal-key tiebreaker
  /// runs at most once per entity (issue #714) instead of once per comparison.
  /// The buffer is keyed by `(entry, insertion sequence)`: [_compareEntries]
  /// can tie two distinct rows that render the same principal text, and a bare
  /// set would silently drop the second one.
  List<T> _topK(Iterable<T> candidates, int? capacity) {
    final after = _after;
    final cursor = after == null
        ? null
        : _SortEntry<T>(after, _principalOrder, -1);
    if (capacity == null) {
      final entries = <_SortEntry<T>>[];
      var sequence = 0;
      for (final entity in candidates) {
        if (!_passesFilter(entity)) continue;
        final entry = _SortEntry<T>(entity, _principalOrder, sequence++);
        if (cursor != null && _compareEntries(entry, cursor) <= 0) continue;
        entries.add(entry);
      }
      entries.sort(_compareEntries);
      return <T>[for (final entry in entries) entry.entity];
    }
    final top = SplayTreeSet<_SortEntry<T>>((a, b) {
      final order = _compareEntries(a, b);
      return order != 0 ? order : a.sequence.compareTo(b.sequence);
    });
    var sequence = 0;
    for (final entity in candidates) {
      if (!_passesFilter(entity)) continue;
      final entry = _SortEntry<T>(entity, _principalOrder, sequence++);
      if (cursor != null && _compareEntries(entry, cursor) <= 0) continue;
      top.add(entry);
      if (top.length > capacity) top.remove(top.last);
    }
    return <T>[for (final entry in top) entry.entity];
  }

  T? _firstOf(Iterable<T> candidates) {
    final limit = _limit;
    if (limit == 0) return null;
    if (!_ordered) {
      for (final entity in _window(candidates)) {
        return entity;
      }
      return null;
    }
    final top = _topK(candidates, _offset + 1);
    return top.length > _offset ? top[_offset] : null;
  }

  int _countOf(Iterable<T> candidates) {
    final limit = _limit;
    if (limit == 0) return 0;
    final window = _window(candidates);
    return (limit == null ? window : window.take(limit)).length;
  }

  bool _existsOf(Iterable<T> candidates) {
    if (_limit == 0) return false;
    return _window(candidates).isNotEmpty;
  }
}

/// A candidate entity paired with its canonical principal key, computed
/// lazily on the first tie-break and cached per entry (issue #714).
///
/// The cache is per entry, not per `==` identity: two distinct rows that
/// render the same principal text are two entries with two caches, and the
/// insertion sequence keeps them distinct in the top-k set instead of a bare
/// set dropping the second one.
class _SortEntry<T> {
  _SortEntry(this._entity, this._principalOf, this._sequence);

  final T _entity;
  final int _sequence;
  final String Function(T) _principalOf;
  String? _cachedPrincipal;

  T get entity => _entity;

  /// The insertion order among the entries of one pass; the top-k set's final
  /// tiebreak when two rows render the same principal text.
  int get sequence => _sequence;

  /// The canonical principal key, computed at most once per entry.
  String get principal => _cachedPrincipal ??= _principalOf(_entity);
}
