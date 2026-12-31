import 'package:meta/meta.dart';

/// A technology-agnostic query over a repository or datasource.
///
/// Replaces the v7 query wrappers: [params] is a map of field filters, and
/// [limit]/[offset] page a list query.
///
/// Canonical single definition (issue #598): `zuraffa_notifications` and
/// `zuraffa_permissions` re-export this type instead of shipping their own
/// copies, so importing both barrels resolves to one `EntityQuery` and no
/// `ambiguous_import` arises.
///
/// A value type: two queries with equal [params] (deeply compared, map order
/// insensitive), [limit] and [offset] are equal and share a hashCode, and
/// [toString] renders the query (zuraffa_core#693).
@immutable
final class EntityQuery {
  const EntityQuery({
    this.params = const <String, Object?>{},
    this.limit,
    this.offset,
  });

  /// Field filters: every entry must match the entity's field value.
  final Map<String, Object?> params;

  /// Maximum number of rows for a list query.
  final int? limit;

  /// Number of rows to skip for a list query.
  final int? offset;

  @override
  bool operator ==(Object other) =>
      other is EntityQuery &&
      _deepEquals(params, other.params) &&
      limit == other.limit &&
      offset == other.offset;

  @override
  int get hashCode => Object.hash(_deepHash(params), limit, offset);

  @override
  String toString() =>
      'EntityQuery(params: $params, limit: $limit, offset: $offset)';
}

/// Deep structural equality: maps and sets are unordered collections, lists
/// ordered, and every value compared recursively. Primitives fall back to
/// `==`; identical instances short-circuit (zuraffa_core#693).
bool _deepEquals(Object? a, Object? b) {
  if (identical(a, b)) return true;
  if (a is Map && b is Map) {
    if (a.length != b.length) return false;
    for (final entry in a.entries) {
      if (!b.containsKey(entry.key)) return false;
      if (!_deepEquals(entry.value, b[entry.key])) return false;
    }
    return true;
  }
  if (a is List && b is List) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (!_deepEquals(a[i], b[i])) return false;
    }
    return true;
  }
  if (a is Set && b is Set) {
    if (a.length != b.length) return false;
    for (final element in a) {
      var found = false;
      for (final candidate in b) {
        if (_deepEquals(element, candidate)) {
          found = true;
          break;
        }
      }
      if (!found) return false;
    }
    return true;
  }
  return a == b;
}

/// Hash matching [_deepEquals]: maps and sets combine order-independently
/// (XOR, so insertion order does not change the hash), lists in order, so
/// equal values hash equally (zuraffa_core#693).
int _deepHash(Object? a) {
  if (a is Map) {
    var hash = 0;
    for (final entry in a.entries) {
      hash ^= Object.hash(_deepHash(entry.key), _deepHash(entry.value));
    }
    return Object.hash('<map>', a.length, hash);
  }
  if (a is Set) {
    var hash = 0;
    for (final element in a) {
      hash ^= _deepHash(element);
    }
    return Object.hash('<set>', a.length, hash);
  }
  if (a is List) {
    var hash = Object.hash('<list>', a.length);
    for (final element in a) {
      hash = Object.hash(hash, _deepHash(element));
    }
    return hash;
  }
  return a.hashCode;
}
