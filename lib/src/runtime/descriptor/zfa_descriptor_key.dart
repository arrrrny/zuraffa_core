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
/// composite identity answers [principalKeyOf] with its components map, which
/// is the shape [zfaEncodePrincipalKey] already envelopes and
/// [zfaDecodePrincipalKey] already hands back. Behaviour for a single-field
/// identity is byte-identical to the generated `principalKeyOf`: the one
/// encoded entry's value.
extension ZfaDescriptorPrincipalKey<T extends ZorphyEntityBase>
    on ZorphyEntityDescriptor<T> {
  /// The first identity component — the field a single-key descriptor names
  /// `principalKeyField`, and the component a scalar key wire is wrapped under.
  ///
  /// A composite identity never takes the scalar wrap ([zfaEncodePrincipalKey]
  /// checks for a `Map` key first), so reading `first` here stays honest for
  /// both shapes where [principalKeyField] used to be read.
  Field<T, Object?> get principalKeyField => principalKeyFields.first;

  /// The ordered identity of [entity]: the single component's value when the
  /// descriptor declares one key field, the components map when it declares
  /// several.
  ///
  /// Throws a typed [AppFailure] (code `key.absent`) rather than returning
  /// `null` for an entity whose identity is missing — a row with no key must
  /// fail at the boundary, never address the empty bucket.
  Object principalKeyOf(T entity) {
    final Map<String, Object?> encoded = encodeKey(entity);
    if (encoded.length == 1) {
      final Object? value = encoded.values.single;
      if (value != null) return value;
      throw _absentPrincipalKey(typeName, encoded.keys.single);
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
