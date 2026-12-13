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

/// The intent half of [ZorphyPolymorphicDoubles]: 3.7.0's `ZorphyIntentBase`
/// also declares [intentDigest].
mixin ZorphyIntentDoubles implements ZorphyIntentBase {
  @override
  String intentDigest() => toString();

  @override
  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) =>
      const <String, Object?>{};
}
