import 'dart:typed_data';

import 'package:zorphy_annotation/zorphy_annotation.dart';

import 'zfa_principal_key.dart';

/// Whether [index]'s component getters are readable at the static entity type
/// [T] the store reached it through.
///
/// A generated index is declared at its concrete entity type, while the
/// by-name xray seam reaches the store through a base-typed descriptor
/// (issue #566). Dart checks a generic member's function type at the static
/// instantiation, so reading `get` through the widened [T] raises a
/// [TypeError]: the stored closure is the concrete `(Product) => Object?`,
/// assignable only at its own entity type. Probing here lets index
/// maintenance defer and query planning fall back to a scan instead of
/// crashing on a widened call.
bool zfaStoreIndexReadable<T extends ZorphyEntityBase<Object?>>(
  ZfaStoreIndex<T> index,
) {
  try {
    for (final field in index.fields) {
      final _ = field.get;
    }
    return true;
  } on TypeError {
    return false;
  }
}

/// The kernel's name for one declared index over an entity type (ZFC-A2, #236).
///
/// `zorphy_annotation` 3.4.0 owns the type: `ZorphyEntityDescriptor.indexes`
/// answers [ZorphyIndex] declarations (#996), so the kernel declares no sibling
/// and this alias is the seam a [ZfaStore] and a [ZfaQueryPlan] read them
/// through. The tuple helpers a store needs live on
/// [ZfaStoreIndexTuple].
///
/// A [ZfaStore] maintains every declared index for its type on each mutation,
/// and a [ZfaQuery] plans against them instead of always scanning.
typedef ZfaStoreIndex<T extends ZorphyEntityBase<Object?>> = ZorphyIndex<T>;

/// Declares one index over [fields], in tuple order, named after the joined
/// field pointers and unique when [unique] is set.
///
/// Throws an [ArgumentError] for an empty field list: an index with no
/// component selects nothing, and treating it as "equality on every component"
/// would make it match every entity.
ZorphyIndex<T> zfaStoreIndex<T extends ZorphyEntityBase<Object?>>({
  required List<ZorphyField<T, Object?>> fields,
  bool unique = false,
}) {
  final components = List<ZorphyField<T, Object?>>.unmodifiable(fields);
  if (components.isEmpty) {
    throw ArgumentError.value(
      fields,
      'fields',
      'An index needs at least one field',
    );
  }
  return ZorphyIndex<T>.define(
    name: components.map((field) => field.pointer).join('+'),
    fields: components,
    unique: unique,
  );
}

/// What a [ZfaStore] needs to read off a declared [ZorphyIndex]: the paths it
/// covers, and the tuple of an entity as raw values and as canonical text.
///
/// The tuple is encoded with [zfaCanonicalKeyText] component by component (see
/// [zfaIndexTupleKey]), so it is stable across insertion order and process and
/// a leading-prefix lookup is a plain text-prefix test.
extension ZfaStoreIndexTuple<T extends ZorphyEntityBase<Object?>>
    on ZorphyIndex<T> {
  /// The JSON pointers this index is built from.
  Set<String> get paths => <String>{for (final field in fields) field.pointer};

  /// The tuple of [entity] as raw values, in field order.
  List<Object?> valuesOf(T entity) => <Object?>[
    for (final field in fields) field.get(entity),
  ];

  /// The canonical text of [entity]'s tuple.
  String tupleOf(T entity) => zfaIndexTupleKey(valuesOf(entity));
}

/// The canonical text of one index tuple.
///
/// Each component is rendered by [_zfaIndexComponentText] and the components
/// are joined by a NUL. A canonical text never contains a raw NUL (a string is
/// JSON-encoded, so a NUL in a value is escaped), so the join is injective: two
/// different tuples can never share a text, and a leading-prefix lookup is a
/// plain [String.startsWith] on the [zfaIndexPrefixKey] form.
String zfaIndexTupleKey(List<Object?> values) =>
    values.map(_zfaIndexComponentText).join('\u0000');

/// The canonical text of one index component.
///
/// Numerics share ONE namespace because an index is a candidate NARROW for a
/// filter that compares with `==`, and under `==` `2 == 2.0`: a probe for the
/// int form must find a stored double form (and the reverse), or the index
/// silently drops a row the filter accepts. [zfaCanonicalKeyText] keeps the
/// int/double distinction for principal-key identity, where it is deliberate;
/// every other component form is already coarser than `==` (lists and maps
/// compare structurally), so only numerics need the normalization here.
String _zfaIndexComponentText(Object? value) {
  if (value is int) return 'i$value';
  if (value is double) {
    // A non-finite double has no canonical form: hand it to
    // [zfaCanonicalKeyText] so the refusal stays the one typed failure.
    if (!value.isFinite) return zfaCanonicalKeyText(value);
    // `0.0`, `-0.0` and `0` are one equality class; the integral text is the
    // int form so both numeric types agree.
    if (value == 0) return 'i0';
    if (value == value.truncateToDouble()) {
      return 'i${value.toStringAsFixed(0)}';
    }
    return 'd$value';
  }
  return zfaCanonicalKeyText(value);
}

/// The text every tuple beginning with [values] starts with.
String zfaIndexPrefixKey(List<Object?> values) =>
    '${zfaIndexTupleKey(values)}\u0000';

/// How a query reaches its candidates through an index.
enum ZfaIndexPlanKind {
  /// Every index component is constrained by an equality.
  equality,

  /// A leading run of components is constrained by equalities.
  prefix,

  /// The first component is constrained by a range.
  range,
}

/// How a [ZfaQuery] is evaluated: through an index, or by scanning its type.
///
/// A query with no usable index keeps the scan and says so in [describe], so a
/// missing index is visible rather than merely slow.
final class ZfaQueryPlan<T extends ZorphyEntityBase<Object?>> {
  /// The plan for a query with no usable index: every entity of the type is a
  /// candidate and the filter runs on all of them.
  const ZfaQueryPlan.scan(this.descriptor)
    : index = null,
      kind = null,
      values = const <Object?>[],
      _lower = null,
      _upper = null;

  const ZfaQueryPlan._index(this.descriptor, this.index, this.kind, this.values)
    : _lower = null,
      _upper = null;

  const ZfaQueryPlan._range(
    this.descriptor,
    this.index,
    this._lower,
    this._upper,
  ) : kind = ZfaIndexPlanKind.range,
      values = const <Object?>[];

  /// The descriptor whose type this plan reads.
  final ZorphyEntityDescriptor<T> descriptor;

  /// The index this plan uses, or `null` for a scan.
  final ZfaStoreIndex<T>? index;

  /// The kind of index use, or `null` for a scan.
  final ZfaIndexPlanKind? kind;

  /// The equality values constraining the leading components (a full tuple for
  /// [ZfaIndexPlanKind.equality], the prefix for [ZfaIndexPlanKind.prefix]).
  final List<Object?> values;

  final _Bound? _lower;
  final _Bound? _upper;

  /// Whether this plan falls back to a full scan.
  bool get isScan => index == null;

  /// How selective this plan is; the planner keeps the highest score.
  ///
  /// The kind dominates (a full equality beats a prefix beats a range), then
  /// the number of constrained components, then uniqueness. A scan scores 0:
  /// the scan constructor is public, so this cannot assume an index.
  int get score {
    final used = index;
    if (used == null) return 0;
    final base = switch (kind!) {
      ZfaIndexPlanKind.equality => 300,
      ZfaIndexPlanKind.prefix => 200,
      ZfaIndexPlanKind.range => 100,
    };
    return base + values.length * 10 + (used.unique ? 1 : 0);
  }

  /// A one-line account of the plan, naming the index or stating the scan.
  String describe() {
    final used = index;
    if (used == null) return 'scan';
    final fields = used.fields.map((field) => field.name).join(', ');
    return 'index $fields (${kind!.name})';
  }

  @override
  String toString() => describe();

  /// Whether [value] satisfies this plan's range bounds.
  ///
  /// Always `true` for a non-range plan. An incomparable value never satisfies
  /// a bound, matching [ZorphyFilter]'s ordering semantics (a `null` is
  /// absence, not a value that compares equal to the bound).
  bool acceptsRangeValue(Object? value) {
    final lower = _lower;
    if (lower != null) {
      final order = _compareValues(value, lower.value);
      if (order == null) return false;
      if (lower.inclusive ? order < 0 : order <= 0) return false;
    }
    final upper = _upper;
    if (upper != null) {
      final order = _compareValues(value, upper.value);
      if (order == null) return false;
      if (upper.inclusive ? order > 0 : order >= 0) return false;
    }
    return true;
  }
}

/// Plans [filter] over [descriptor]'s declared indexes.
///
/// The most selective usable index wins: a full equality first, then an
/// equality on a leading prefix, then a range on the first component. With no
/// filter, no declared index or no usable constraint, the answer is a scan.
ZfaQueryPlan<T> zfaPlanQuery<T extends ZorphyEntityBase<Object?>>(
  ZorphyEntityDescriptor<T> descriptor,
  ZorphyFilter<T>? filter,
) {
  final indexes = descriptor.indexes;
  if (filter == null || indexes.isEmpty) {
    return ZfaQueryPlan<T>.scan(descriptor);
  }
  final constraints = _Constraints<T>.of(filter);
  ZfaQueryPlan<T>? best;
  for (final index in indexes) {
    if (!zfaStoreIndexReadable<T>(index)) continue;
    final plan = constraints._planFor(descriptor, index);
    if (plan == null) continue;
    if (best == null || plan.score > best.score) best = plan;
  }
  return best ?? ZfaQueryPlan<T>.scan(descriptor);
}

/// Whether [value] can be encoded in an index tuple — the type set
/// [zfaIndexTupleKey] accepts (null, String, bool, int, finite double,
/// DateTime, Enum, and well-typed List/Map of the same). A non-finite double,
/// a [Uint8List], or any opaque value has no canonical tuple form, so an
/// equality/prefix plan on it is skipped and the query scans, answering
/// through the filter ([] for NaN) instead of throwing key.unsupported
/// (zuraffa_core#687).
///
/// A pure type predicate: it does not encode, so it does not compete with the
/// single canonical encoder (issue #152) in [canonical_json.dart].
bool _zfaHasIndexTupleForm(Object? value) {
  if (value is Uint8List) return false;
  if (value == null) return true;
  if (value is String || value is bool || value is int || value is DateTime) {
    return true;
  }
  if (value is double) return value.isFinite;
  if (value is Enum) return true;
  if (value is List) return value.every(_zfaHasIndexTupleForm);
  if (value is Map<String, Object?>) {
    return value.values.every(_zfaHasIndexTupleForm);
  }
  return false; // opaque objects and any other non-canonical kind
}

/// The equality and range constraints a filter states.
final class _Constraints<T extends ZorphyEntityBase<Object?>> {
  _Constraints(this.equals, this.lower, this.upper);

  factory _Constraints.of(ZorphyFilter<T> filter) {
    final equals = <String, Object?>{};
    final lower = <String, _Bound>{};
    final upper = <String, _Bound>{};
    void walk(ZorphyFilter<T> filter) {
      if (filter is ZorphyAnd<T>) {
        for (final child in filter.filters) {
          walk(child);
        }
      } else if (filter is ZorphyEquals<T, Object?>) {
        equals[filter.field.pointer] = filter.value;
      } else if (filter is ZorphyGreaterThan<T, Object?>) {
        lower[filter.field.pointer] = _Bound(filter.value, inclusive: false);
      } else if (filter is ZorphyGreaterThanOrEqual<T, Object?>) {
        lower[filter.field.pointer] = _Bound(filter.value, inclusive: true);
      } else if (filter is ZorphyLessThan<T, Object?>) {
        upper[filter.field.pointer] = _Bound(filter.value, inclusive: false);
      } else if (filter is ZorphyLessThanOrEqual<T, Object?>) {
        upper[filter.field.pointer] = _Bound(filter.value, inclusive: true);
      }
    }

    walk(filter);
    return _Constraints<T>(equals, lower, upper);
  }

  final Map<String, Object?> equals;
  final Map<String, _Bound> lower;
  final Map<String, _Bound> upper;

  ZfaQueryPlan<T>? _planFor(
    ZorphyEntityDescriptor<T> descriptor,
    ZfaStoreIndex<T> index,
  ) {
    final equalityValues = <Object?>[];
    for (final field in index.fields) {
      if (!equals.containsKey(field.pointer)) break;
      equalityValues.add(equals[field.pointer]);
    }
    if (equalityValues.isNotEmpty) {
      // A non-canonical filter value (NaN/Infinity, or any value with no
      // index tuple form) has no exact tuple to probe; skip this index's
      // equality/prefix plan so the query scans and the filter answers
      // ([] for NaN) instead of throwing key.unsupported (zuraffa_core#687).
      if (equalityValues.any((v) => !_zfaHasIndexTupleForm(v))) return null;
      if (equalityValues.length == index.fields.length) {
        return ZfaQueryPlan<T>._index(
          descriptor,
          index,
          ZfaIndexPlanKind.equality,
          List<Object?>.unmodifiable(equalityValues),
        );
      }
      return ZfaQueryPlan<T>._index(
        descriptor,
        index,
        ZfaIndexPlanKind.prefix,
        List<Object?>.unmodifiable(equalityValues),
      );
    }
    final pointer = index.fields.first.pointer;
    final low = lower[pointer];
    final high = upper[pointer];
    if (low == null && high == null) return null;
    return ZfaQueryPlan<T>._range(descriptor, index, low, high);
  }
}

/// One open or closed end of a range plan.
final class _Bound {
  const _Bound(this.value, {required this.inclusive});

  final Object? value;
  final bool inclusive;
}

/// Both operands Comparable and comparable to each other: their ordering,
/// otherwise `null`.
///
/// A `String` and an `int` are both [Comparable] yet `compareTo` throws on the
/// mismatched pair, so the refusal is caught and answered as "no ordering" —
/// the same meaning [ZorphyFilter] gives a value it cannot order: no match.
int? _compareValues(Object? a, Object? b) {
  if (a is Comparable && b is Comparable) {
    try {
      return a.compareTo(b);
    } on TypeError {
      return null;
    }
  }
  return null;
}
