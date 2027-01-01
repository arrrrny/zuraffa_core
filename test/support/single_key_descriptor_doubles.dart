import 'package:zorphy_annotation/zorphy_annotation.dart';

/// The composite-key members [ZorphyEntityDescriptor] gained in
/// `zorphy_annotation` 3.3.3, derived for a test double that keys on one field.
///
/// The generator writes `principalKeyFields`, `encodeKey`, `validateKey`,
/// `keyDigest` and `keyComponent` out per entity. A fixture does not need five
/// hand-copied bodies each, and a hand-copied digest is exactly the kind of
/// drift that makes a fixture disagree with the generated code it stands in
/// for. So the bodies live here once, in the shape the generator emits
/// (`_keySegment`: length-prefixed, order-bound, never `hashCode`), and a
/// fixture mixes this in beside its own [principalKeyField] / [principalKeyOf].
///
/// [encodeKey] answers the field-name → value map for the one key field, which
/// is what `ZfaDescriptorPrincipalKey.principalKeyOf` reads when a descriptor is
/// addressed through the base interface — a double whose principal key is itself
/// a components map (the pre-#843 composite fixtures) therefore keeps answering
/// that map, exactly as before.
mixin SingleKeyDescriptorDoubles<T extends ZorphyEntityBase<Object?>>
    implements ZorphySingleKeyDescriptor<T> {
  /// The one field this double's identity is read from.
  @override
  ZorphyDescriptorField<T, Object?> get principalKeyField;

  /// The descriptor's type name, named by [decodeKey]'s fail-closed diagnostic.
  @override
  String get typeName;

  /// The principal-key value of [entity] — the double's own answer.
  @override
  Object principalKeyOf(T entity);

  @override
  List<ZorphyDescriptorField<T, Object?>> get principalKeyFields =>
      <ZorphyDescriptorField<T, Object?>>[principalKeyField];

  /// No declared index, which is what the generator emits for an entity whose
  /// `@ZorphyEntity` carries no `@ZorphyIndex` (#996).
  @override
  List<ZorphyIndex<T>> get indexes => <ZorphyIndex<T>>[];

  // Every derived body routes through [principalKeyOf], never through the
  // field's getter: a double whose identity is unresolvable throws from
  // `principalKeyOf`, and that is the fail-closed seam a store has to see. A
  // getter read would answer a key for an entity the descriptor cannot key.
  @override
  Map<String, Object?> encodeKey(T entity) => <String, Object?>{
    principalKeyField.name: principalKeyOf(entity),
  };

  /// The inverse of [encodeKey] for a scalar identity: the one component, and a
  /// typed [FieldViolation] naming the pointer when it is absent — the shape the
  /// generator emits (`decodeKey`, zorphy#997).
  @override
  ZorphyBoundaryResult<Object?> decodeKey(Map<String, Object?> key) {
    final value = key[principalKeyField.name];
    if (value == null) {
      return BoundaryErr<Object?>(
        targetType: typeName,
        violations: <FieldViolation>[
          FieldViolation(
            path: '/${principalKeyField.name}',
            expected: principalKeyField.name,
            actual: 'null',
            code: 'missing_principal_key',
          ),
        ],
      );
    }
    return BoundaryOk<Object?>(value);
  }

  @override
  ZorphyBoundaryResult<void> validateKey(T entity) =>
      const BoundaryOk<void>(null);

  @override
  String keyDigest(T entity) =>
      _keySegment(principalKeyField.name, principalKeyOf(entity));

  @override
  Object? keyComponent(T entity, String field) {
    final Map<String, Object?> encoded = encodeKey(entity);
    return encoded.containsKey(field) ? encoded[field] : null;
  }

  /// One identity segment of the generated digest: `name^@tag value`.
  ///
  /// Length-prefixed so `{'ab': 'c'}` and `{'a': 'bc'}` never collide, and
  /// tagged `=` / `~` so a null component cannot collide with the text
  /// `'~null'`. Mirrors the generator's private helper byte for byte.
  static String _keySegment(String field, Object? value) {
    final String text = value == null ? '' : value.toString();
    final String tag = value == null ? '~' : '=';
    return '${field.length}:$field^@$tag${text.length}:$text|';
  }
}
