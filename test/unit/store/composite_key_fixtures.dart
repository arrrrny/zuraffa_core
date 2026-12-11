import 'package:zorphy_annotation/zorphy_annotation.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

import '../../support/single_key_descriptor_doubles.dart';

/// A test-only entity whose principal key is an ARBITRARY value object.
///
/// It exists to pin the kernel's structural identity rule (#150): a key can be
/// a `String`, an `int`, a `List` or a `Map`, and two keys that print the same
/// must not collide while two *equal* keys built from different object
/// instances must. A generated `@ZorphyEntity` can only name one key field, so
/// the kind axis is exercised here through the value the descriptor reads.
///
/// This is a FIXTURE, not a shipped domain type: nothing here is exported from
/// `zuraffa_core`.
final class Keyed implements ZorphyEntityBase<Object> {
  const Keyed({required this.key, required this.label});

  final Object key;
  final String label;

  Keyed copyWith({Object? key, String? label}) =>
      Keyed(key: key ?? this.key, label: label ?? this.label);

  @override
  bool operator ==(Object other) =>
      other is Keyed && zfaKeyedSame(other.key, key) && other.label == label;

  @override
  int get hashCode => Object.hash(label, zfaCanonicalKeyText(key));

  @override
  String toString() => 'Keyed($key, $label)';
}

/// Structural equality for the fixture's [Keyed.key], so a test that stores two
/// structurally-equal keys can assert which entity won the bucket entry.
bool zfaKeyedSame(Object a, Object b) {
  if (a is Map && b is Map) {
    if (a.length != b.length) return false;
    for (final entry in a.entries) {
      if (!b.containsKey(entry.key)) return false;
      if (!zfaKeyedSame(entry.value!, b[entry.key]!)) return false;
    }
    return true;
  }
  if (a is List && b is List) {
    if (a.length != b.length) return false;
    for (var index = 0; index < a.length; index++) {
      if (!zfaKeyedSame(a[index]!, b[index]!)) return false;
    }
    return true;
  }
  return a == b;
}

/// A patch over [Keyed] — the test double for a generated `<Entity>Patch`.
final class KeyedPatch implements ZorphyPatch<Keyed> {
  const KeyedPatch(this.changes);

  final Map<String, Object?> changes;

  @override
  bool get isEmpty => changes.isEmpty;

  @override
  bool get isNotEmpty => !isEmpty;

  @override
  Set<String> get changedPaths => <String>{
    for (final key in changes.keys) '/$key',
  };

  @override
  Keyed apply(Keyed target) => Keyed(
    key: changes['key'] ?? target.key,
    label: changes['label'] as String? ?? target.label,
  );

  @override
  ZorphyPatch<Keyed> compose(covariant ZorphyPatch<Keyed> next) => next;

  @override
  ZorphyPatch<Keyed> invert(Keyed before) => const KeyedPatch({});

  @override
  Map<String, Object?> toWire() => changes;
}

/// The reflection-free descriptor test double for [Keyed]: its principal key is
/// the whole `key` field, of whatever kind the fixture instance carries.
final class KeyedDescriptor
    with SingleKeyDescriptorDoubles<Keyed>
    implements ZorphyEntityDescriptor<Keyed> {
  const KeyedDescriptor();

  static const KeyedDescriptor instance = KeyedDescriptor();

  static final Field<Keyed, Object?> _key = Field<Keyed, Object?>(
    'key',
    (entity) => entity.key,
    (entity, value) => entity.copyWith(key: value),
  );

  static final Field<Keyed, Object?> _label = Field<Keyed, Object?>(
    'label',
    (entity) => entity.label,
    (entity, value) => entity.copyWith(label: value as String),
  );

  @override
  String get typeName => 'Keyed';

  @override
  int get schemaVersion => 1;

  @override
  Map<String, Object?> Function(Map<String, Object?> _, int _)?
  get migrateWire => null;

  @override
  Field<Keyed, Object?> get principalKeyField => _key;

  @override
  List<Field<Keyed, Object?>> get fields => <Field<Keyed, Object?>>[
    _key,
    _label,
  ];

  @override
  ZorphyPatch<Keyed> diff(Keyed previous, Keyed next) =>
      KeyedPatch(<String, Object?>{'key': next.key, 'label': next.label});

  @override
  Keyed applyPatch(Keyed entity, ZorphyPatch<Keyed> patch) =>
      patch.apply(entity);

  @override
  Map<String, Object?> toWire(Keyed entity) => <String, Object?>{
    'key': entity.key,
    'label': entity.label,
  };

  @override
  ZorphyBoundaryResult<Keyed> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
  }) {
    final key = raw['key'];
    final label = raw['label'];
    if (key != null && label is String) {
      return BoundaryOk<Keyed>(Keyed(key: key, label: label));
    }
    return BoundaryErr<Keyed>(
      targetType: 'Keyed',
      violations: const <FieldViolation>[],
    );
  }

  @override
  Object principalKeyOf(Keyed entity) => entity.key;

  @override
  Field<Keyed, Object?>? fieldByPath(String jsonPointer) {
    final name = jsonPointer.replaceFirst('/', '');
    for (final field in fields) {
      if (field.name == name) return field;
    }
    return null;
  }

  @override
  Set<String> conflictingPaths(ZorphyPatch<Keyed> a, ZorphyPatch<Keyed> b) =>
      a.conflictingPaths(b);

  @override
  ZorphyPatch<Keyed> composePatches(
    ZorphyPatch<Keyed> base,
    ZorphyPatch<Keyed> next,
  ) => base.compose(next);
}

/// A seller-scoped product, the shape the v8 redesign's central identity rule
/// describes (#150): a product is identified by the COMPOSITE
/// `(sellerId, sku)` — one `Map<String, Object?>` key value whose entries are
/// the key components in declaration order.
///
/// `principalKey` is a single field because zorphy 3.3.1 has no multi-field
/// composite key (`arrrrny/zorphy#843`, ZRP-W1); the composite value is the
/// kernel's canonical composite form, so the round-trip this fixture exercises
/// is the one the generated `encodeKey`/`decodeKey` will feed once that lands.
final class SellerProduct implements ZorphyEntityBase<Map<String, Object?>> {
  const SellerProduct({required this.key, required this.title});

  /// `{'sellerId': …, 'sku': …}` — the composite principal key.
  final Map<String, Object?> key;
  final String title;

  SellerProduct copyWith({Map<String, Object?>? key, String? title}) =>
      SellerProduct(key: key ?? this.key, title: title ?? this.title);

  @override
  bool operator ==(Object other) =>
      other is SellerProduct &&
      zfaKeyedSame(other.key, key) &&
      other.title == title;

  @override
  int get hashCode => Object.hash(title, key.length);

  @override
  String toString() => 'SellerProduct($key, $title)';
}

/// A patch over [SellerProduct] — the test double for a generated
/// `<Entity>Patch`, carrying the composite key so a replica can address the row.
final class SellerProductPatch implements ZorphyPatch<SellerProduct> {
  const SellerProductPatch(this.changes);

  final Map<String, Object?> changes;

  @override
  bool get isEmpty => changes.isEmpty;

  @override
  bool get isNotEmpty => !isEmpty;

  @override
  Set<String> get changedPaths => <String>{
    for (final key in changes.keys) '/$key',
  };

  @override
  SellerProduct apply(SellerProduct target) => SellerProduct(
    key: (changes['key'] as Map<String, Object?>?) ?? target.key,
    title: changes['title'] as String? ?? target.title,
  );

  @override
  ZorphyPatch<SellerProduct> compose(
    covariant ZorphyPatch<SellerProduct> next,
  ) {
    final other = next as SellerProductPatch;
    return SellerProductPatch(<String, Object?>{...changes, ...other.changes});
  }

  @override
  ZorphyPatch<SellerProduct> invert(SellerProduct before) =>
      const SellerProductPatch({});

  @override
  Map<String, Object?> toWire() => changes;
}

/// The reflection-free descriptor test double for [SellerProduct].
final class SellerProductDescriptor
    with SingleKeyDescriptorDoubles<SellerProduct>
    implements ZorphyEntityDescriptor<SellerProduct> {
  const SellerProductDescriptor();

  static const SellerProductDescriptor instance = SellerProductDescriptor();

  static final Field<SellerProduct, Object?> _key =
      Field<SellerProduct, Object?>(
        'key',
        (entity) => entity.key,
        (entity, value) => entity.copyWith(key: value as Map<String, Object?>),
      );

  static final Field<SellerProduct, Object?> _title =
      Field<SellerProduct, Object?>(
        'title',
        (entity) => entity.title,
        (entity, value) => entity.copyWith(title: value as String),
      );

  @override
  String get typeName => 'SellerProduct';

  @override
  int get schemaVersion => 1;

  @override
  Map<String, Object?> Function(Map<String, Object?> _, int _)?
  get migrateWire => null;

  @override
  Field<SellerProduct, Object?> get principalKeyField => _key;

  @override
  List<Field<SellerProduct, Object?>> get fields =>
      <Field<SellerProduct, Object?>>[_key, _title];

  @override
  ZorphyPatch<SellerProduct> diff(SellerProduct previous, SellerProduct next) =>
      SellerProductPatch(<String, Object?>{
        'key': next.key,
        'title': next.title,
      });

  @override
  SellerProduct applyPatch(
    SellerProduct entity,
    ZorphyPatch<SellerProduct> patch,
  ) => patch.apply(entity);

  @override
  Map<String, Object?> toWire(SellerProduct entity) => <String, Object?>{
    'key': entity.key,
    'title': entity.title,
  };

  @override
  ZorphyBoundaryResult<SellerProduct> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
  }) {
    final key = raw['key'];
    final title = raw['title'];
    if (key is Map<String, Object?> && title is String) {
      return BoundaryOk<SellerProduct>(SellerProduct(key: key, title: title));
    }
    return BoundaryErr<SellerProduct>(
      targetType: 'SellerProduct',
      violations: const <FieldViolation>[],
    );
  }

  @override
  Object principalKeyOf(SellerProduct entity) => entity.key;

  @override
  Field<SellerProduct, Object?>? fieldByPath(String jsonPointer) {
    final name = jsonPointer.replaceFirst('/', '');
    for (final field in fields) {
      if (field.name == name) return field;
    }
    return null;
  }

  @override
  Set<String> conflictingPaths(
    ZorphyPatch<SellerProduct> a,
    ZorphyPatch<SellerProduct> b,
  ) => a.conflictingPaths(b);

  @override
  ZorphyPatch<SellerProduct> composePatches(
    ZorphyPatch<SellerProduct> base,
    ZorphyPatch<SellerProduct> next,
  ) => base.compose(next);
}
