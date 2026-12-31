/// Structural deep equality over the wire value model (ZFC-016).
///
/// The proof layer compares payloads the world and real lanes return, and a
/// mutant's two variants — values that are routinely nested lists and maps.
/// `==` on a [List] or [Map] is identity, so two structurally-equal
/// collections compare unequal and a correct behavior is misclassified. This
/// helper is the single structural comparison every proof component shares, so
/// the parity gate and the mutant harness cannot drift apart on what "equal"
/// means.
///
/// Two wire contracts are pinned here so they cannot drift from
/// [zfaCanonicalJson]: cyclic structures compare without a [StackOverflowError]
/// (a pair already on the active ancestor stack compares `true`, coinductively),
/// and an `int` never equals a `double` even when their values match (`1` vs
/// `1.0` are distinct wire identities), with `NaN` equal to `NaN`.
bool zfaDeepEquals(Object? a, Object? b) =>
    _zfaDeepEquals(a, b, Map<Object, Set<Object>>.identity());

/// Compares [a] and [b], remembering the pairs still on the active ancestor
/// stack in [activePairs] (identity-keyed, so a hash collision can never
/// produce a false cycle).
bool _zfaDeepEquals(
  Object? a,
  Object? b,
  Map<Object, Set<Object>> activePairs,
) {
  if (identical(a, b)) return true;
  if (a is Map && b is Map) {
    if (a.length != b.length) return false;
    if (_zfaPairActive(activePairs, a, b)) return true;
    _zfaPairPush(activePairs, a, b);
    try {
      for (final key in a.keys) {
        if (!b.containsKey(key)) return false;
        if (!_zfaDeepEquals(a[key], b[key], activePairs)) return false;
      }
      return true;
    } finally {
      _zfaPairPop(activePairs, a, b);
    }
  }
  if (a is List && b is List) {
    if (a.length != b.length) return false;
    if (_zfaPairActive(activePairs, a, b)) return true;
    _zfaPairPush(activePairs, a, b);
    try {
      for (var i = 0; i < a.length; i++) {
        if (!_zfaDeepEquals(a[i], b[i], activePairs)) return false;
      }
      return true;
    } finally {
      _zfaPairPop(activePairs, a, b);
    }
  }
  if (a is num && b is num) {
    // zfaCanonicalJson treats 1 (int) and 1.0 (double) as distinct wire
    // identities, so the structural comparison must not conflate them.
    if (a.runtimeType != b.runtimeType) return false;
    // IEEE-754 says NaN != NaN, but two NaNs on the wire are the same value.
    if (a is double && b is double && a.isNaN && b.isNaN) return true;
    return a == b;
  }
  return a == b;
}

bool _zfaPairActive(Map<Object, Set<Object>> activePairs, Object a, Object b) =>
    activePairs[a]?.contains(b) ?? false;

void _zfaPairPush(Map<Object, Set<Object>> activePairs, Object a, Object b) {
  activePairs.putIfAbsent(a, () => Set<Object>.identity()).add(b);
}

void _zfaPairPop(Map<Object, Set<Object>> activePairs, Object a, Object b) {
  final members = activePairs[a];
  if (members == null) return;
  members.remove(b);
  if (members.isEmpty) activePairs.remove(a);
}
