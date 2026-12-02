/// A hand-written stand-in for the `@ZorphyEntity` the generator emits.
///
/// In a generated application this file does not exist: `zuraffa_codegen`
/// emits the entity, its `<Entity>Patch`, its `<Entity>Fields` and its
/// `<Entity>descriptor` together. The example carries the same shapes by hand
/// so it runs — and so the very same kernel calls compile — without a codegen
/// step.
library;

import 'package:zorphy_annotation/zorphy_annotation.dart';

/// The example's domain entity: a product with a price.
final class Product implements ZorphyEntityBase<String> {
  const Product({required this.id, required this.name, required this.price});

  /// The principal key.
  final String id;
  final String name;
  final double price;

  /// The generated `descriptor` static, keyed on [id].
  static const ProductDescriptor descriptor = ProductDescriptor.instance;

  Product copyWith({String? id, String? name, double? price}) => Product(
    id: id ?? this.id,
    name: name ?? this.name,
    price: price ?? this.price,
  );

  @override
  bool operator ==(Object other) =>
      other is Product &&
      other.id == id &&
      other.name == name &&
      other.price == price;

  @override
  int get hashCode => Object.hash(id, name, price);

  @override
  String toString() => 'Product($id, $name, $price)';
}

/// The generated `<Entity>Patch` shape: a field-keyed change set.
final class ProductPatch implements ZorphyPatch<Product> {
  const ProductPatch(this.changes);

  final Map<String, Object?> changes;

  @override
  bool get isEmpty => changes.isEmpty;

  @override
  bool get isNotEmpty => !isEmpty;

  @override
  Product apply(Product target) => Product(
    id: changes['id'] as String? ?? target.id,
    name: changes['name'] as String? ?? target.name,
    price: (changes['price'] as num?)?.toDouble() ?? target.price,
  );

  @override
  ZorphyPatch<Product> compose(covariant ZorphyPatch<Product> next) => next;

  @override
  ZorphyPatch<Product> invert(Product before) =>
      const ProductPatch(<String, Object?>{});

  @override
  Map<String, Object?> toWire() => changes;
}

/// The generated `_<Entity>Descriptor`: the reflection-free seam the store,
/// queries and documents resolve every field through.
final class ProductDescriptor implements ZorphyEntityDescriptor<Product> {
  const ProductDescriptor();

  static const ProductDescriptor instance = ProductDescriptor();

  static final Field<Product, Object?> _id = Field<Product, Object?>(
    'id',
    (entity) => entity.id,
    (entity, value) => entity.copyWith(id: value as String),
  );

  static final Field<Product, Object?> _name = Field<Product, Object?>(
    'name',
    (entity) => entity.name,
    (entity, value) => entity.copyWith(name: value as String),
  );

  static final Field<Product, Object?> _price = Field<Product, Object?>(
    'price',
    (entity) => entity.price,
    (entity, value) => entity.copyWith(price: (value as num).toDouble()),
  );

  @override
  String get typeName => 'Product';

  @override
  int get schemaVersion => 1;

  @override
  Map<String, Object?> Function(Map<String, Object?> _, int _)?
  get migrateWire => null;

  @override
  Field<Product, Object?> get principalKeyField => _id;

  @override
  List<Field<Product, Object?>> get fields => <Field<Product, Object?>>[
    _id,
    _name,
    _price,
  ];

  @override
  ZorphyPatch<Product> diff(Product previous, Product next) => ProductPatch(
    <String, Object?>{'id': next.id, 'name': next.name, 'price': next.price},
  );

  @override
  Product applyPatch(Product entity, ZorphyPatch<Product> patch) =>
      patch.apply(entity);

  @override
  Map<String, Object?> toWire(Product entity) => <String, Object?>{
    'id': entity.id,
    'name': entity.name,
    'price': entity.price,
  };

  @override
  ZorphyBoundaryResult<Product> fromWire(Map<String, Object?> raw) {
    final id = raw['id'];
    final name = raw['name'];
    final price = raw['price'];
    if (id is String && name is String && price is num) {
      return BoundaryOk<Product>(
        Product(id: id, name: name, price: price.toDouble()),
      );
    }
    return BoundaryErr<Product>(
      targetType: 'Product',
      violations: const <FieldViolation>[],
    );
  }

  @override
  Object principalKeyOf(Product entity) => entity.id;

  @override
  Field<Product, Object?>? fieldByPath(String jsonPointer) {
    final name = jsonPointer.replaceFirst('/', '');
    for (final field in fields) {
      if (field.name == name) return field;
    }
    return null;
  }

  @override
  Set<String> conflictingPaths(
    ZorphyPatch<Product> a,
    ZorphyPatch<Product> b,
  ) => a.conflictingPaths(b);

  @override
  ZorphyPatch<Product> composePatches(
    ZorphyPatch<Product> base,
    ZorphyPatch<Product> next,
  ) => base.compose(next);
}

/// The generated `<Entity>Fields` shape: one typed [ZorphyField] per field,
/// which is what `ZfaQuery` builds its predicates and sorts from.
abstract final class ProductFields {
  static const ZorphyField<Product, String> id = ZorphyField<Product, String>(
    name: 'id',
    jsonKey: 'id',
    pointer: '/id',
    get: _id,
    set: _setId,
  );

  static const ZorphyField<Product, String> name = ZorphyField<Product, String>(
    name: 'name',
    jsonKey: 'name',
    pointer: '/name',
    get: _name,
    set: _setName,
  );

  static const ZorphyField<Product, double> price =
      ZorphyField<Product, double>(
        name: 'price',
        jsonKey: 'price',
        pointer: '/price',
        get: _price,
        set: _setPrice,
      );

  /// Every field, for a homogeneous registry read.
  static const List<ZorphyField<Product, Object?>> all =
      <ZorphyField<Product, Object?>>[];

  static String _id(Product entity) => entity.id;
  static Product _setId(Product entity, String value) =>
      entity.copyWith(id: value);
  static String _name(Product entity) => entity.name;
  static Product _setName(Product entity, String value) =>
      entity.copyWith(name: value);
  static double _price(Product entity) => entity.price;
  static Product _setPrice(Product entity, double value) =>
      entity.copyWith(price: value);
}
