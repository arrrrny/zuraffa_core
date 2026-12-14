import 'package:zorphy_annotation/zorphy_annotation.dart';

/// The wire members `zorphy_annotation` 3.7.0 requires of every double that
/// implements one of its polymorphic base interfaces.
///
/// `ZorphyPolymorphicBase` now extends `ZorphyWireEncodable`, so a class
/// implementing an entity/value/union base must declare `toWire`; an intent
/// base additionally declares `intentDigest` ([ZorphyIntentDoubles]). The
/// generator writes those members per archetype, but a hand-written fixture
/// has no generated payload of its own, and the kernel never encodes one
/// through the base type (its `toWire` calls are on concrete payload types),
/// so one documented default serves every double instead of a hand-copied
/// body per fixture that would drift from the generator.
mixin ZorphyPolymorphicDoubles implements ZorphyWireEncodable {
  @override
  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) =>
      const <String, Object?>{};
}

/// The intent half of [ZorphyPolymorphicDoubles]: the digest is the opt-in
/// [ZorphyIntentDigestible] capability, never a member of the
/// [ZorphyIntentBase] marker (zorphy 3.9.0, #1041).
///
/// Applied on top of [ZorphyPolymorphicDoubles] so the `toWire` default lives
/// in exactly one mixin. The digest repeats the kernel's
/// `intentDigest(Object?)` pair — `'<toString>@<hashCode>'` — so a double
/// collapses exactly when the kernel would collapse it: a value type that
/// gives its instances a value-based `toString` and `hashCode` coalesces,
/// while a type overriding neither keys each instance by identity and is
/// never wrongly coalesced.
mixin ZorphyIntentDoubles on ZorphyPolymorphicDoubles
    implements ZorphyIntentBase, ZorphyIntentDigestible {
  @override
  String intentDigest() => '${toString()}@$hashCode';
}
