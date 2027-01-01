import 'package:zorphy_annotation/zorphy_annotation.dart';

import '../failure/app_failure.dart';

/// A descriptor's principal key, on the interface core is generic over.
///
/// `zorphy_annotation` 3.3.3 split [ZorphyEntityDescriptor]: the base carries
/// `principalKeyFields` / `encodeKey` / `keyDigest` and says nothing about how
/// many fields an identity has, while `ZorphySingleKeyDescriptor` keeps the
/// scalar `principalKeyField` / `principalKeyOf` pair. Core's store keys a row
/// by one value, so it derives that value here rather than narrowing a hundred
/// public signatures to the scalar subtype — and a descriptor that declares a
/// composite identity answers [zfaPrincipalKeyOf] with its components map,
/// which is the shape [zfaEncodePrincipalKey] already envelopes and
/// [zfaDecodePrincipalKey] already hands back. Behaviour for a single-field
/// identity is byte-identical to the generated `principalKeyOf`: the one
/// encoded entry's value.
///
/// **The names carry a `zfa` prefix because `zorphy_annotation` up to 3.8.x shipped
/// its own `ZorphyScalarKeyAccess` shim with the unprefixed pair on this same
/// interface.** Two extensions contributing the same member to the same
/// on-type make every call site ambiguous (17 analyzer errors when 3.3.4 met
/// this file). They are not interchangeable either: the shim THROWS
/// `UnsupportedError` on a composite identity, while core's store is
/// composite-safe, so core cannot adopt the shim's members and must name its
/// own distinctly. The shim itself was removed in 3.9.0 (#1027); the prefix stays
/// because renaming public extensions is a break with no benefit.
extension ZfaDescriptorPrincipalKey<T extends ZorphyEntityBase<Object?>>
    on ZorphyEntityDescriptor<T> {
  /// The first identity component — the field a single-key descriptor names
  /// `principalKeyField`, and the component a scalar key wire is wrapped under.
  ///
  /// The wire shape is decided by the descriptor's identity arity, never by the
  /// key's runtime type ([zfaEncodePrincipalKey]), so reading `first` here stays
  /// honest for both shapes.
  ZorphyDescriptorField<T, Object?> get zfaPrincipalKeyField =>
      principalKeyFields.first;

  /// The ordered identity of [entity]: the single component's value when the
  /// descriptor declares one key field, the components map when it declares
  /// several.
  ///
  /// Throws a typed [AppFailure] (code `key.absent`) rather than returning a
  /// key for an entity whose identity is missing — a null scalar, a null
  /// composite component, or an empty composite — so a row with no complete key
  /// must fail at the boundary, never address a partial or empty bucket.
  Object zfaPrincipalKeyOf(T entity) {
    final Map<String, Object?> encoded = encodeKey(entity);
    if (encoded.isEmpty) {
      throw _absentCompositePrincipalKey(typeName);
    }
    if (encoded.length == 1) {
      final Object? value = encoded.values.single;
      if (value != null) return value;
      throw _absentPrincipalKey(typeName, encoded.keys.single);
    }
    // A composite identity with a null component is refused like the scalar
    // case: the missing component must not be addressable as a partial key.
    for (final MapEntry<String, Object?> entry in encoded.entries) {
      if (entry.value == null) {
        throw _absentPrincipalKey(typeName, entry.key);
      }
    }
    return Map<String, Object?>.unmodifiable(encoded);
  }
}

/// The typed failure for an entity whose identity is absent.
AppFailure _absentPrincipalKey(String typeName, String field) =>
    AppFailure.boundaryViolation(
      message: '$typeName has no principal key: `$field` is null',
      violations: <FieldViolation>[
        FieldViolation(
          path: '/$field',
          expected: 'a non-null principal key component',
          actual: 'null',
          code: 'key.absent',
        ),
      ],
      code: 'key.absent',
    );

/// The typed failure for a composite identity that has no components at all.
AppFailure _absentCompositePrincipalKey(String typeName) =>
    AppFailure.boundaryViolation(
      message:
          '$typeName has no principal key: the composite identity is empty',
      violations: <FieldViolation>[
        FieldViolation(
          path: '/',
          expected: 'a non-empty composite principal key',
          actual: '{}',
          code: 'key.absent',
        ),
      ],
      code: 'key.absent',
    );
