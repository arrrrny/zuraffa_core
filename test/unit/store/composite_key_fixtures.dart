import 'dart:collection';

import 'package:zuraffa_core/zuraffa_core.dart';

import '../../support/single_key_descriptor_doubles.dart';
import '../../support/zorphy_polymorphic_doubles.dart';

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
final class Keyed
    with ZorphyPolymorphicDoubles
    implements ZorphyEntityBase<Object> {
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
  if (a is Map<Object?, Object?> && b is Map<Object?, Object?>) {
    if (a.length != b.length) return false;
    for (final entry in a.entries) {
      if (!b.containsKey(entry.key)) return false;
      if (!zfaKeyedSame(entry.value!, b[entry.key]!)) return false;
    }
    return true;
  }
  if (a is List<Object?> && b is List<Object?>) {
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

  static final ZorphyDescriptorField<Keyed, Object?> _key =
      ZorphyDescriptorField<Keyed, Object?>(
        'key',
        (entity) => entity.key,
        (entity, value) => entity.copyWith(key: value),
      );

  static final ZorphyDescriptorField<Keyed, Object?> _label =
      ZorphyDescriptorField<Keyed, Object?>(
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
  ZorphyDescriptorField<Keyed, Object?> get principalKeyField => _key;

  @override
  List<ZorphyDescriptorField<Keyed, Object?>> get fields =>
      <ZorphyDescriptorField<Keyed, Object?>>[_key, _label];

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
  ZorphyDescriptorField<Keyed, Object?>? fieldByPath(String jsonPointer) {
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

/// The typed composite identity of [SellerProduct] as a MAP-shaped stand-in.
///
/// It is a `Map<String, Object?>` by construction, so [zfaEncodePrincipalKey]
/// persists it as the composite envelope exactly as it persists the raw
/// components map, while the named getters give callers a real type instead of
/// `Object`. A GENERATED composite key is not this shape: zorphy#997 emits a
/// RECORD (`typedef CatalogItemKey = ({String sellerId, String? sku});`), which
/// does not implement `Map` — [RecordKeyedDescriptor] is the fixture for that.
final class SellerProductKey with MapMixin<String, Object?> {
  const SellerProductKey({required this.sellerId, required this.sku});

  final String sellerId;
  final String sku;

  @override
  Iterable<String> get keys => const <String>['sellerId', 'sku'];

  @override
  Object? operator [](Object? key) => switch (key) {
    'sellerId' => sellerId,
    'sku' => sku,
    _ => null,
  };

  @override
  void operator []=(String key, Object? value) =>
      throw UnsupportedError('SellerProductKey is immutable');

  @override
  int get length => 2;

  @override
  void clear() => throw UnsupportedError('SellerProductKey is immutable');

  @override
  Object? remove(Object? key) =>
      throw UnsupportedError('SellerProductKey is immutable');

  @override
  bool operator ==(Object other) =>
      other is SellerProductKey &&
      other.sellerId == sellerId &&
      other.sku == sku;

  @override
  int get hashCode => Object.hash(sellerId, sku);

  @override
  String toString() => 'SellerProductKey($sellerId, $sku)';
}

/// A seller-scoped product, the shape the v8 redesign's central identity rule
/// describes (#150): a product is identified by the COMPOSITE
/// `(sellerId, sku)`.
///
/// The entity keeps its identity as a components map ([key]) because that is
/// what a patch envelope and an outbox row persist; [SellerProductKey] is the
/// typed value the descriptor decodes it to.
final class SellerProduct
    with ZorphyPolymorphicDoubles
    implements ZorphyEntityBase<SellerProductKey> {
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

/// The reflection-free descriptor test double for [SellerProduct]: a genuine
/// COMPOSITE descriptor over the ordered `(sellerId, sku)` identity.
final class SellerProductDescriptor
    implements ZorphyCompositeKeyDescriptor<SellerProduct, SellerProductKey> {
  const SellerProductDescriptor();

  static const SellerProductDescriptor instance = SellerProductDescriptor();

  static final ZorphyDescriptorField<SellerProduct, Object?> _sellerId =
      ZorphyDescriptorField<SellerProduct, Object?>(
        'sellerId',
        (entity) => entity.key['sellerId'],
        (entity, value) => entity.copyWith(
          key: <String, Object?>{...entity.key, 'sellerId': value},
        ),
      );

  static final ZorphyDescriptorField<SellerProduct, Object?> _sku =
      ZorphyDescriptorField<SellerProduct, Object?>(
        'sku',
        (entity) => entity.key['sku'],
        (entity, value) => entity.copyWith(
          key: <String, Object?>{...entity.key, 'sku': value},
        ),
      );

  static final ZorphyDescriptorField<SellerProduct, Object?> _title =
      ZorphyDescriptorField<SellerProduct, Object?>(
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
  List<ZorphyDescriptorField<SellerProduct, Object?>> get principalKeyFields =>
      <ZorphyDescriptorField<SellerProduct, Object?>>[_sellerId, _sku];

  @override
  List<ZorphyIndex<SellerProduct>> get indexes =>
      const <ZorphyIndex<SellerProduct>>[];

  @override
  List<ZorphyDescriptorField<SellerProduct, Object?>> get fields =>
      <ZorphyDescriptorField<SellerProduct, Object?>>[_sellerId, _sku, _title];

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
  Map<String, Object?> encodeKey(SellerProduct entity) => <String, Object?>{
    'sellerId': entity.key['sellerId'],
    'sku': entity.key['sku'],
  };

  @override
  ZorphyBoundaryResult<void> validateKey(SellerProduct entity) =>
      const BoundaryOk<void>(null);

  @override
  String keyDigest(SellerProduct entity) =>
      '${_keySegment('sellerId', entity.key['sellerId'])}'
      '${_keySegment('sku', entity.key['sku'])}';

  @override
  Object? keyComponent(SellerProduct entity, String field) =>
      principalKeyFields.any((candidate) => candidate.name == field)
      ? encodeKey(entity)[field]
      : null;

  /// The typed inverse of [encodeKey], component-validated like the generated
  /// emitter: every missing or ill-typed component is a violation at its own
  /// pointer, and the key is built only once they all pass.
  @override
  ZorphyBoundaryResult<SellerProductKey> decodeKey(Map<String, Object?> key) {
    final violations = <FieldViolation>[];
    final sellerId = key['sellerId'];
    if (sellerId is! String) {
      violations.add(
        FieldViolation(
          path: '/sellerId',
          expected: 'String',
          actual: sellerId == null ? 'null' : sellerId.runtimeType.toString(),
          code: sellerId == null
              ? 'missing_principal_key'
              : 'invalid_principal_key',
        ),
      );
    }
    final sku = key['sku'];
    if (sku is! String) {
      violations.add(
        FieldViolation(
          path: '/sku',
          expected: 'String',
          actual: sku == null ? 'null' : sku.runtimeType.toString(),
          code: sku == null ? 'missing_principal_key' : 'invalid_principal_key',
        ),
      );
    }
    if (violations.isNotEmpty) {
      return BoundaryErr<SellerProductKey>(
        targetType: 'SellerProduct',
        violations: List<FieldViolation>.unmodifiable(violations),
      );
    }
    return BoundaryOk<SellerProductKey>(
      SellerProductKey(sellerId: sellerId as String, sku: sku as String),
    );
  }

  @override
  ZorphyDescriptorField<SellerProduct, Object?>? fieldByPath(
    String jsonPointer,
  ) {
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

/// One identity segment of the generated digest: `name^@tag value`.
///
/// Length-prefixed so `{'ab': 'c'}` and `{'a': 'bc'}` never collide, and tagged
/// `=` / `~` so a null component cannot collide with the text `'~null'`. Mirrors
/// the generator's private helper byte for byte.
String _keySegment(String field, Object? value) {
  final String text = value == null ? '' : value.toString();
  final String tag = value == null ? '~' : '=';
  return '${field.length}:$field^@$tag${text.length}:$text|';
}

/// A minimal entity whose declared key type is [String].
final class LaxEntity
    with ZorphyPolymorphicDoubles
    implements ZorphyEntityBase<String> {
  const LaxEntity({required this.id});

  final String id;
}

/// A deliberately lax descriptor: [decodeKey] answers a value OUTSIDE
/// [LaxEntity]'s declared key type. The kernel must turn that into a typed
/// boundary violation, never an unchecked cast.
final class LaxDescriptor implements ZorphyEntityDescriptor<LaxEntity> {
  const LaxDescriptor();

  static const LaxDescriptor instance = LaxDescriptor();

  @override
  String get typeName => 'Lax';

  @override
  ZorphyBoundaryResult<Object?> decodeKey(Map<String, Object?> key) =>
      const BoundaryOk<Object?>(7);

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnsupportedError('LaxDescriptor only decodes a key');
}

/// A descriptor whose principal key really is nullable: [decodeKey] answers the
/// null component it was handed, the shape a generated descriptor emits for an
/// entity whose key field is `Object?`.
///
/// It exists to pin the kernel's null-decode outcome: with an erased
/// `K = Object?` the membership guard admits the null, so a nullable key
/// decodes successfully instead of being rejected by the kernel.
final class NullableKeyDescriptor implements ZorphyEntityDescriptor<LaxEntity> {
  const NullableKeyDescriptor();

  static const NullableKeyDescriptor instance = NullableKeyDescriptor();

  @override
  String get typeName => 'NullableKey';

  @override
  ZorphyBoundaryResult<Object?> decodeKey(Map<String, Object?> key) =>
      BoundaryOk<Object?>(key['key']);

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnsupportedError('NullableKeyDescriptor only decodes a key');
}

/// The typed composite identity a GENERATED descriptor emits: a record
/// (zorphy#997), never a `Map`.
typedef RecordKeyedKey = ({String sellerId, String sku});

/// A composite-key entity whose key type is [RecordKeyedKey].
final class RecordKeyed
    with ZorphyPolymorphicDoubles
    implements ZorphyEntityBase<RecordKeyedKey> {
  const RecordKeyed({required this.sellerId, required this.sku});

  final String sellerId;
  final String sku;

  RecordKeyed copyWith({String? sellerId, String? sku}) =>
      RecordKeyed(sellerId: sellerId ?? this.sellerId, sku: sku ?? this.sku);
}

/// A descriptor shaped like the generated composite one: its `decodeKey`
/// answers the key RECORD.
///
/// It exists to pin the asymmetry [zfaEncodePrincipalKey] documents: a record
/// is not a components map, and the kernel has no reflection to read one back,
/// so re-encoding a decoded record is a typed refusal rather than a silent
/// mis-key.
final class RecordKeyedDescriptor
    implements ZorphyEntityDescriptor<RecordKeyed> {
  const RecordKeyedDescriptor();

  static const RecordKeyedDescriptor instance = RecordKeyedDescriptor();

  static final ZorphyDescriptorField<RecordKeyed, Object?> _sellerId =
      ZorphyDescriptorField<RecordKeyed, Object?>(
        'sellerId',
        (entity) => entity.sellerId,
        (entity, value) => entity.copyWith(sellerId: value as String),
      );

  static final ZorphyDescriptorField<RecordKeyed, Object?> _sku =
      ZorphyDescriptorField<RecordKeyed, Object?>(
        'sku',
        (entity) => entity.sku,
        (entity, value) => entity.copyWith(sku: value as String),
      );

  @override
  String get typeName => 'RecordKeyed';

  @override
  List<ZorphyDescriptorField<RecordKeyed, Object?>> get principalKeyFields =>
      <ZorphyDescriptorField<RecordKeyed, Object?>>[_sellerId, _sku];

  @override
  ZorphyBoundaryResult<Object?> decodeKey(Map<String, Object?> key) {
    final sellerId = key['sellerId'];
    final sku = key['sku'];
    if (sellerId is! String || sku is! String) {
      return BoundaryErr<Object?>(
        targetType: typeName,
        violations: <FieldViolation>[
          if (sellerId is! String)
            FieldViolation(
              path: '/sellerId',
              expected: 'String',
              actual: sellerId == null
                  ? 'null'
                  : sellerId.runtimeType.toString(),
            ),
          if (sku is! String)
            FieldViolation(
              path: '/sku',
              expected: 'String',
              actual: sku == null ? 'null' : sku.runtimeType.toString(),
            ),
        ],
      );
    }
    return BoundaryOk<Object?>((sellerId: sellerId, sku: sku));
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnsupportedError('RecordKeyedDescriptor only decodes a key');
}

typedef TripleKeyedKey = ({String sellerId, String sku, String zone});

/// A composite-key entity whose key type is [TripleKeyedKey] — the 3-field
/// sibling of [RecordKeyed], added so the positional-record key path (issue
/// 656) can be exercised at arity 3.
final class TripleKeyed
    with ZorphyPolymorphicDoubles
    implements ZorphyEntityBase<TripleKeyedKey> {
  const TripleKeyed({
    required this.sellerId,
    required this.sku,
    required this.zone,
  });

  final String sellerId;
  final String sku;
  final String zone;

  TripleKeyed copyWith({String? sellerId, String? sku, String? zone}) =>
      TripleKeyed(
        sellerId: sellerId ?? this.sellerId,
        sku: sku ?? this.sku,
        zone: zone ?? this.zone,
      );
}

/// A 3-field composite descriptor shaped like the generated one: its
/// `decodeKey` answers the key RECORD. It exists so the positional-record path
/// is covered at arity 3, mapping each component to its declaration-order field
/// name (issue 656).
final class TripleKeyedDescriptor
    implements ZorphyEntityDescriptor<TripleKeyed> {
  const TripleKeyedDescriptor();

  static const TripleKeyedDescriptor instance = TripleKeyedDescriptor();

  static final ZorphyDescriptorField<TripleKeyed, Object?> _sellerId =
      ZorphyDescriptorField<TripleKeyed, Object?>(
        'sellerId',
        (entity) => entity.sellerId,
        (entity, value) => entity.copyWith(sellerId: value as String),
      );

  static final ZorphyDescriptorField<TripleKeyed, Object?> _sku =
      ZorphyDescriptorField<TripleKeyed, Object?>(
        'sku',
        (entity) => entity.sku,
        (entity, value) => entity.copyWith(sku: value as String),
      );

  static final ZorphyDescriptorField<TripleKeyed, Object?> _zone =
      ZorphyDescriptorField<TripleKeyed, Object?>(
        'zone',
        (entity) => entity.zone,
        (entity, value) => entity.copyWith(zone: value as String),
      );

  @override
  String get typeName => 'TripleKeyed';

  @override
  List<ZorphyDescriptorField<TripleKeyed, Object?>> get principalKeyFields =>
      <ZorphyDescriptorField<TripleKeyed, Object?>>[_sellerId, _sku, _zone];

  @override
  ZorphyBoundaryResult<Object?> decodeKey(Map<String, Object?> key) {
    final sellerId = key['sellerId'];
    final sku = key['sku'];
    final zone = key['zone'];
    if (sellerId is! String || sku is! String || zone is! String) {
      return BoundaryErr<Object?>(
        targetType: typeName,
        violations: <FieldViolation>[
          if (sellerId is! String)
            FieldViolation(
              path: '/sellerId',
              expected: 'String',
              actual: sellerId == null
                  ? 'null'
                  : sellerId.runtimeType.toString(),
            ),
          if (sku is! String)
            FieldViolation(
              path: '/sku',
              expected: 'String',
              actual: sku == null ? 'null' : sku.runtimeType.toString(),
            ),
          if (zone is! String)
            FieldViolation(
              path: '/zone',
              expected: 'String',
              actual: zone == null ? 'null' : zone.runtimeType.toString(),
            ),
        ],
      );
    }
    return BoundaryOk<Object?>((sellerId: sellerId, sku: sku, zone: zone));
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnsupportedError('TripleKeyedDescriptor only decodes a key');
}
