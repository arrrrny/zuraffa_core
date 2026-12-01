/// Structural deep equality over the wire value model (ZFC-016).
///
/// The proof layer compares payloads the world and real lanes return, and a
/// mutant's two variants — values that are routinely nested lists and maps.
/// `==` on a [List] or [Map] is identity, so two structurally-equal
/// collections compare unequal and a correct behavior is misclassified. This
/// helper is the single structural comparison every proof component shares, so
/// the parity gate and the mutant harness cannot drift apart on what "equal"
/// means.
bool zfaDeepEquals(Object? a, Object? b) {
  if (identical(a, b)) return true;
  if (a is Map && b is Map) {
    if (a.length != b.length) return false;
    for (final key in a.keys) {
      if (!b.containsKey(key)) return false;
      if (!zfaDeepEquals(a[key], b[key])) return false;
    }
    return true;
  }
  if (a is List && b is List) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (!zfaDeepEquals(a[i], b[i])) return false;
    }
    return true;
  }
  return a == b;
}
