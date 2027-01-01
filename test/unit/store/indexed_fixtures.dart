import 'package:zorphy_annotation/zorphy_annotation.dart';

import '../../support/single_key_descriptor_doubles.dart';
import 'fixtures.dart';

/// The reflection-free descriptor double for [Product] that DECLARES indexes
/// (ZFC-A2, #236) — the shape a generated descriptor takes now that
/// `ZorphyEntityDescriptor.indexes` carries the declaration.
///
/// Every non-index member delegates to [ProductDescriptor], so the entity,
/// its principal key and its patch semantics are the ones the rest of the
/// store tests already pin.
final class IndexedProductDescriptor
    with SingleKeyDescriptorDoubles<Product>
    implements ZorphyEntityDescriptor<Product> {
  const IndexedProductDescriptor(this.indexes);

  @override
  final List<ZorphyIndex<Product>> indexes;

  ProductDescriptor get _base => ProductDescriptor.instance;

  @override
  String get typeName => _base.typeName;

  @override
  int get schemaVersion => _base.schemaVersion;

  @override
  Map<String, Object?> Function(Map<String, Object?> _, int _)?
  get migrateWire => _base.migrateWire;

  @override
  ZorphyDescriptorField<Product, Object?> get principalKeyField =>
      _base.principalKeyField;

  @override
  Object principalKeyOf(Product entity) => _base.principalKeyOf(entity);

  @override
  List<ZorphyDescriptorField<Product, Object?>> get fields => _base.fields;

  @override
  ZorphyPatch<Product> diff(Product previous, Product next) =>
      _base.diff(previous, next);

  @override
  Product applyPatch(Product entity, ZorphyPatch<Product> patch) =>
      _base.applyPatch(entity, patch);

  @override
  Map<String, Object?> toWire(Product entity) => _base.toWire(entity);

  @override
  ZorphyBoundaryResult<Product> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
  }) => _base.fromWire(raw, mode: mode);

  @override
  ZorphyDescriptorField<Product, Object?>? fieldByPath(String jsonPointer) =>
      _base.fieldByPath(jsonPointer);

  @override
  Set<String> conflictingPaths(
    ZorphyPatch<Product> a,
    ZorphyPatch<Product> b,
  ) => _base.conflictingPaths(a, b);

  @override
  ZorphyPatch<Product> composePatches(
    ZorphyPatch<Product> base,
    ZorphyPatch<Product> next,
  ) => _base.composePatches(base, next);
}

/// A [ZorphyField] over `Product.name` that counts every read in [calls]'s
/// first slot.
///
/// It carries the same name and pointer as [ProductFields.name], so a planner
/// resolves it to the same index component, while an index declaration built
/// from the plain field never touches this counter: a test can tell a read
/// made by the filter from one made by index maintenance.
ZorphyField<Product, String> countingNameField(List<int> calls) =>
    ZorphyField<Product, String>(
      name: 'name',
      jsonKey: 'name',
      pointer: '/name',
      get: (entity) {
        calls[0]++;
        return entity.name;
      },
      set: (entity, value) => entity.copyWith(name: value),
    );

/// A [ZorphyField] over `Product.price` that counts every read in [calls]'s
/// first slot (the same seam as [countingNameField]).
ZorphyField<Product, double> countingPriceField(List<int> calls) =>
    ZorphyField<Product, double>(
      name: 'price',
      jsonKey: 'price',
      pointer: '/price',
      get: (entity) {
        calls[0]++;
        return entity.price;
      },
      set: (entity, value) => entity.copyWith(price: value),
    );
