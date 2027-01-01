import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

import 'fixtures.dart';
import '../../support/single_key_descriptor_doubles.dart';

/// Issue #566 — the generated xray seam `zfaXraySeedStoreJson` seeds by STORE
/// NAME: it takes the descriptor from `registry.find(storeName)` (the
/// non-generic, base-typed registry view), decodes the record, and calls the
/// generic `store.upsert(descriptor, entity)`. For a single-key descriptor the
/// descriptor's key function has type `(Product) => String`, which is not a
/// subtype of the widened generic `(ZorphyEntityBase<Object?>) => Object?`, so
/// the upsert is instantiated with the widened generic and rejects the
/// single-key key function — a `TypeError` instead of a seed. Composite-key
/// descriptors happen to survive because their key function fits the widened
/// generic; this regression pins the single-key case the issue reports.
///
/// The test mirrors the generated seam statement for statement:
/// `descriptor = registry.find(name)` → `fromWire` → `store.upsert`.
/// A descriptor faithful to the generated one (issue #566): single key `id`,
/// concrete-typed getters, AND a declared index — the generated `Product`
/// carries `@ZorphyIndex` declarations. The mixin default is `indexes => []`,
/// which is why a bare single-key double does not reproduce the collapse; the
/// declared index is what makes the store build concrete-typed index key
/// functions through the widened generic and collapse them.
final class _IndexedProductDescriptor
    with SingleKeyDescriptorDoubles<Product>
    implements ZorphyEntityDescriptor<Product> {
  const _IndexedProductDescriptor();

  static final ZorphyDescriptorField<Product, Object?> _id =
      ZorphyDescriptorField<Product, Object?>(
        'id',
        (entity) => entity.id,
        (entity, value) => entity.copyWith(id: value as String),
      );

  static final ZorphyDescriptorField<Product, Object?> _name =
      ZorphyDescriptorField<Product, Object?>(
        'name',
        (entity) => entity.name,
        (entity, value) => entity.copyWith(name: value as String),
      );

  static final ZorphyDescriptorField<Product, Object?> _price =
      ZorphyDescriptorField<Product, Object?>(
        'price',
        (entity) => entity.price,
        (entity, value) => entity.copyWith(price: (value as num).toDouble()),
      );

  static final ZorphyField<Product, Object?> _nameField =
      ZorphyField<Product, Object?>(
        name: 'name',
        jsonKey: 'name',
        pointer: '/name',
        get: (entity) => entity.name,
        set: (entity, value) => entity.copyWith(name: value as String),
      );

  static final ZorphyIndex<Product> _byName = ZorphyIndex<Product>.define(
    name: 'byName',
    fields: <ZorphyField<Product, Object?>>[_nameField],
  );

  @override
  String get typeName => 'Product';

  @override
  int get schemaVersion => 1;

  @override
  Map<String, Object?> Function(Map<String, Object?> _, int _)?
  get migrateWire => null;

  @override
  ZorphyDescriptorField<Product, Object?> get principalKeyField => _id;

  @override
  List<ZorphyDescriptorField<Product, Object?>> get fields =>
      <ZorphyDescriptorField<Product, Object?>>[_id, _name, _price];

  @override
  List<ZorphyIndex<Product>> get indexes => <ZorphyIndex<Product>>[_byName];

  @override
  ZorphyPatch<Product> diff(Product previous, Product next) => ProductPatch(
    <String, Object?>{'id': next.id, 'name': next.name, 'price': next.price},
  );

  @override
  Product applyPatch(Product entity, ZorphyPatch<Product> patch) =>
      patch.apply(entity);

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

  @override
  Object principalKeyOf(Product entity) => entity.id;

  @override
  ZorphyDescriptorField<Product, Object?>? fieldByPath(String jsonPointer) {
    final name = jsonPointer.replaceFirst('/', '');
    for (final field in fields) {
      if (field.name == name) return field;
    }
    return null;
  }

  @override
  ZorphyBoundaryResult<Product> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.strict,
  }) {
    final id = raw['id'];
    final name = raw['name'];
    final price = raw['price'];
    if (id is! String || name is! String || price is! num) {
      return const BoundaryErr<Product>(
        targetType: 'Product',
        violations: <FieldViolation>[
          FieldViolation(
            path: '/id',
            expected: 'String',
            actual: 'null',
            code: 'missing_principal_key',
          ),
        ],
      );
    }
    return BoundaryOk<Product>(
      Product(id: id, name: name, price: price.toDouble()),
    );
  }

  @override
  Map<String, Object?> toWire(Product entity) => <String, Object?>{
    'id': entity.id,
    'name': entity.name,
    'price': entity.price,
  };

  static const _IndexedProductDescriptor instance = _IndexedProductDescriptor();
}

void main() {
  ({ZfaStore store, ZfaTypeRegistry registry}) newStore() {
    // A descriptor faithful to the generated one: single key `id`, concrete-typed
    // getters, AND a declared index (the generated Product carries
    // @ZorphyIndex declarations). The mixin defaults to indexes => [], which is
    // why a bare single-key double does not reproduce the collapse; the declared
    // index is what makes the store build concrete-typed index key functions
    // through the widened generic.
    final registry = ZfaTypeRegistry(<ZorphyTypeDescriptor>[
      _IndexedProductDescriptor.instance,
    ]);
    return (store: ZfaStore(registry: registry), registry: registry);
  }

  group('by-store-name upsert of a single-key entity (issue #566)', () {
    test('seeds a single-key entity through the base-typed registry descriptor '
        'the generated seam uses', () {
      final (:store, :registry) = newStore();
      // The generated zfaXraySeedStoreJson path, statement for statement:
      final descriptor = registry.find('Product')!;
      final entity = descriptor.fromWire(<String, Object?>{
        'id': 'p1',
        'name': 'lamp',
        'price': 9.99,
      }, mode: ZorphyWireMode.strict).getOrThrow();
      store.upsert(descriptor, entity);
      final read = store.read(ProductDescriptor.instance, 'p1');
      expect(read, isA<Product>());
      expect(read, Product(id: 'p1', name: 'lamp', price: 9.99));
    });

    test('seeds a single-key entity by name and reads it back concrete '
        '(no base collapse)', () {
      final (:store, :registry) = newStore();
      final descriptor = registry.find('Product')!;
      final entity = descriptor.fromWire(<String, Object?>{
        'id': 'p2',
        'name': 'desk',
        'price': 12.5,
      }, mode: ZorphyWireMode.strict).getOrThrow();
      store.upsert(descriptor, entity);
      final read = store.read(ProductDescriptor.instance, 'p2');
      expect(read, isA<Product>());
      expect(read, Product(id: 'p2', name: 'desk', price: 12.5));
    });

    test('widened upsert defers index handles until a concrete query rebuilds '
        'them from the stored rows', () {
      final (:store, :registry) = newStore();
      final descriptor = registry.find('Product')!;
      final entity = descriptor.fromWire(<String, Object?>{
        'id': 'p3',
        'name': 'chair',
        'price': 40.0,
      }, mode: ZorphyWireMode.strict).getOrThrow();
      store.upsert(descriptor, entity);
      final query = store
          .query(_IndexedProductDescriptor.instance)
          .where(ProductFields.name.equals('chair'));
      expect(query.plan.describe(), 'index name (equality)');
      expect(query.all(), <Product>[
        const Product(id: 'p3', name: 'chair', price: 40.0),
      ]);
    });

    test('a widened base-typed query skips the unreadable index and scans', () {
      final (:store, :registry) = newStore();
      final descriptor = registry.find('Product')!;
      final entity = descriptor.fromWire(<String, Object?>{
        'id': 'p4',
        'name': 'chair',
        'price': 55.0,
      }, mode: ZorphyWireMode.strict).getOrThrow();
      store.upsert(descriptor, entity);
      final query = store
          .query(descriptor)
          .where(ProductFields.name.equals('chair'));
      expect(query.plan.describe(), 'scan');
      expect(query.all().length, 1);
    });

    test('a warmed concrete index handle keeps maintaining rows upserted '
        'through the widened descriptor', () {
      final (:store, :registry) = newStore();
      final concrete = _IndexedProductDescriptor.instance;
      store.upsert(
        concrete,
        const Product(id: 'p5', name: 'sofa', price: 100.0),
      );
      expect(
        store.query(concrete).where(ProductFields.name.equals('sofa')).all(),
        hasLength(1),
      );
      final widened = registry.find('Product')!;
      final entity = widened.fromWire(<String, Object?>{
        'id': 'p6',
        'name': 'chair',
        'price': 60.0,
      }, mode: ZorphyWireMode.strict).getOrThrow();
      store.upsert(widened, entity);
      expect(
        store.query(concrete).where(ProductFields.name.equals('chair')).all(),
        <Product>[const Product(id: 'p6', name: 'chair', price: 60.0)],
      );
    });
  });
}
