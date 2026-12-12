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

/// Whether [value] is a JSON value the canonical encoder can persist:
/// `null`, a `bool`, a `String`, a finite `num`, a `List` of JSON values, or a
/// `Map` with `String` keys and JSON values.
///
/// Deliberately stricter than `jsonEncode` in two ways:
///
/// - a non-finite double is rejected — JSON has no `NaN`/`Infinity` literal,
///   so a persisted identity carrying one could never be decoded back;
/// - a non-`String` map key is rejected — the canonical encoder stringifies
///   the key, so `1` and `'1'` would collapse onto one persisted key and the
///   original key could not be recovered.
bool zfaIsJsonValue(Object? value) {
  if (value == null || value is bool || value is String) return true;
  if (value is num) return value.isFinite;
  if (value is List) {
    for (final element in value) {
      if (!zfaIsJsonValue(element)) return false;
    }
    return true;
  }
  if (value is Map) {
    for (final entry in value.entries) {
      if (entry.key is! String || !zfaIsJsonValue(entry.value)) return false;
    }
    return true;
  }
  return false;
}

/// Throws an [ArgumentError] when [value] is not a JSON value.
///
/// The message names the first offending [path] (a JSON-pointer-like segment
/// chain, e.g. `/partialOutput/user/when`) and its runtime type, so a caller
/// learns which entry must be converted instead of only that the map was
/// rejected. [invalidValue] on the thrown error is [value] itself.
void zfaCheckJsonValue(Object? value, {String path = ''}) {
  final violation = _jsonViolation(value, path.isEmpty ? '/' : path);
  if (violation != null) {
    throw ArgumentError.value(value, path.isEmpty ? 'value' : path, violation);
  }
}

/// The first non-JSON entry under [path], or `null` when [value] is a JSON
/// value.
String? _jsonViolation(Object? value, String path) {
  if (value == null || value is bool || value is String) return null;
  if (value is num) {
    return value.isFinite
        ? null
        : '$path: the non-finite number $value cannot be persisted as JSON';
  }
  if (value is List) {
    for (var index = 0; index < value.length; index++) {
      final violation = _jsonViolation(value[index], '$path/$index');
      if (violation != null) return violation;
    }
    return null;
  }
  if (value is Map) {
    for (final entry in value.entries) {
      final key = entry.key;
      if (key is! String) {
        return '$path: the map key ${key.runtimeType} ($key) is not a String';
      }
      final violation = _jsonViolation(entry.value, '$path/$key');
      if (violation != null) return violation;
    }
    return null;
  }
  return '$path: ${value.runtimeType} is not a JSON value';
}
