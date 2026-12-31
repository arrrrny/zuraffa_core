/// JSON-value safety for the failure vocabulary's one untyped map.
///
/// `InterruptedFailure.partialOutput` is the single `Map<String, Object?>` in
/// the failure vocabulary. Its values must survive canonical-JSON persistence
/// (`zfaCanonicalJson`), which lives in the durable tier; the runtime tier may
/// not import it (the effect-domain boundary is one-directional), so this
/// predicate states the same value space locally and
/// `test/durable/canonical/json_value_guard_agreement_test.dart` pins the two
/// definitions together: every value accepted here MUST be encodable there.
library;

/// The maximum container nesting the guard accepts.
///
/// It matches the wire codecs' default `maxDepth` (64), so a value accepted
/// here is one the boundary decoder can also walk; deeper nesting is refused
/// with the same fail-fast contract instead of risking a stack overflow.
const int _maxJsonDepth = 64;

/// Whether [value] is a JSON value the canonical encoder can persist:
/// `null`, a `bool`, a `String`, a finite `num`, a `List` of JSON values, or a
/// `Map` with `String` keys and JSON values.
///
/// Deliberately stricter than `jsonEncode` in three ways:
///
/// - a non-finite double is rejected — JSON has no `NaN`/`Infinity` literal,
///   so a persisted identity carrying one could never be decoded back;
/// - a non-`String` map key is rejected — the canonical encoder stringifies
///   the key, so `1` and `'1'` would collapse onto one persisted key and the
///   original key could not be recovered;
/// - nesting deeper than 64 container levels is rejected — the recursive walk
///   (and every recursive encoder downstream) would otherwise overflow the
///   stack instead of failing fast.
///
/// A self-referential list or map is rejected too: the walk tracks the
/// containers on the current path by identity, so a cycle fails fast exactly
/// as `jsonEncode` rejects one.
bool zfaIsJsonValue(Object? value) => zfaJsonValueViolation(value) == null;

/// The first non-JSON entry under [path], as its RFC 6901 pointer and the
/// reason it was rejected, or `null` when [value] is a JSON value.
///
/// Internal to the failure vocabulary: [zfaCheckJsonValue] turns it into an
/// [ArgumentError], and the wire-decode wrapper turns it into a
/// `FieldViolation` without parsing a message.
({String path, String reason})? zfaJsonValueViolation(
  Object? value, {
  String path = '',
}) => _jsonViolation(value, path.isEmpty ? '/' : path);

/// Throws an [ArgumentError] when [value] is not a JSON value.
///
/// The message names the first offending [path] (an RFC 6901 JSON pointer,
/// e.g. `/partialOutput/user/when`) and its runtime type, so a caller learns
/// which entry must be converted instead of only that the map was rejected.
/// [invalidValue] on the thrown error is [value] itself.
void zfaCheckJsonValue(Object? value, {String path = ''}) {
  final violation = zfaJsonValueViolation(value, path: path);
  if (violation != null) {
    throw ArgumentError.value(
      value,
      path.isEmpty ? 'value' : path,
      '${violation.path}: ${violation.reason}',
    );
  }
}

/// The first non-JSON entry under [path].
///
/// [ancestors] holds the containers on the current path (by identity); an
/// entry already there is a cycle. It is removed again on the way out, so a
/// shared (acyclic) substructure reached twice is accepted both times.
({String path, String reason})? _jsonViolation(
  Object? value,
  String path, [
  int depth = 0,
  Set<Object>? ancestors,
]) {
  // The implicit root is reported as '/', so its children must not repeat the
  // slash: prefix '' turns the root's children into '/0' and '/key' instead
  // of '//0' and '//key' (issue #685).
  final prefix = path == '/' ? '' : path;
  if (value == null || value is bool || value is String) return null;
  if (value is num) {
    return value.isFinite
        ? null
        : (
            path: path,
            reason: 'the non-finite number $value cannot be persisted as JSON',
          );
  }
  final seen = ancestors ?? Set<Object>.identity();
  if (value is List) {
    final guard = _containerGuard(value, path, depth, seen);
    if (guard != null) return guard;
    try {
      for (var index = 0; index < value.length; index++) {
        final violation = _jsonViolation(
          value[index],
          '$prefix/$index',
          depth + 1,
          seen,
        );
        if (violation != null) return violation;
      }
      return null;
    } finally {
      seen.remove(value);
    }
  }
  if (value is Map) {
    final guard = _containerGuard(value, path, depth, seen);
    if (guard != null) return guard;
    try {
      for (final entry in value.entries) {
        final key = entry.key;
        if (key is! String) {
          return (
            path: path,
            reason: 'the map key ${key.runtimeType} ($key) is not a String',
          );
        }
        final violation = _jsonViolation(
          entry.value,
          '$prefix/${_jsonPointerSegment(key)}',
          depth + 1,
          seen,
        );
        if (violation != null) return violation;
      }
      return null;
    } finally {
      seen.remove(value);
    }
  }
  return (path: path, reason: '${value.runtimeType} is not a JSON value');
}

/// The depth/cycle rejection for a container, or `null` when it may descend.
///
/// On `null` the container is recorded in [seen] and the caller MUST remove it
/// in a `finally` once the descent is done.
({String path, String reason})? _containerGuard(
  Object container,
  String path,
  int depth,
  Set<Object> seen,
) {
  if (depth + 1 > _maxJsonDepth) {
    return (
      path: path,
      reason:
          'nesting is deeper than $_maxJsonDepth levels and cannot be '
          'persisted as JSON',
    );
  }
  if (!seen.add(container)) {
    return (
      path: path,
      reason:
          'the value is cyclic (it contains itself) and cannot be '
          'persisted as JSON',
    );
  }
  return null;
}

/// Escapes one RFC 6901 pointer segment: `~` becomes `~0`, then `/` becomes
/// `~1` (the order matters, or the `~` of `~1` would be escaped twice).
String _jsonPointerSegment(String segment) =>
    segment.replaceAll('~', '~0').replaceAll('/', '~1');
