import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

import '../../support/single_key_descriptor_doubles.dart';
import '../../unit/store/fixtures.dart';

/// A descriptor declaring a TWO-component identity over the same entity the
/// single-key fixtures use, so both arities of the extension are exercised
/// against one entity type.
///
/// Everything but the identity forwards to [ProductDescriptor], which is what
/// the extension reads — this is not a second implementation of the descriptor
/// contract, only a different identity declaration.
final class _CompositeProductDescriptor
    with SingleKeyDescriptorDoubles<Product>
    implements ZorphyEntityDescriptor<Product> {
  const _CompositeProductDescriptor();

  static const _CompositeProductDescriptor instance =
      _CompositeProductDescriptor();

  static const ProductDescriptor _inner = ProductDescriptor.instance;

  static final ZorphyDescriptorField<Product, Object?> _id =
      ZorphyDescriptorField<Product, Object?>('id', (entity) => entity.id);

  static final ZorphyDescriptorField<Product, Object?> _name =
      ZorphyDescriptorField<Product, Object?>('name', (entity) => entity.name);

  @override
  List<ZorphyDescriptorField<Product, Object?>> get principalKeyFields =>
      <ZorphyDescriptorField<Product, Object?>>[_id, _name];

  @override
  ZorphyDescriptorField<Product, Object?> get principalKeyField => _id;

  @override
  Object principalKeyOf(Product entity) => <String, Object?>{
    'id': entity.id,
    'name': entity.name,
  };

  @override
  Map<String, Object?> encodeKey(Product entity) => <String, Object?>{
    'id': entity.id,
    'name': entity.name,
  };

  @override
  String get typeName => _inner.typeName;

  @override
  int get schemaVersion => _inner.schemaVersion;

  @override
  Map<String, Object?> Function(Map<String, Object?> _, int _)?
  get migrateWire => _inner.migrateWire;

  @override
  List<ZorphyDescriptorField<Product, Object?>> get fields => _inner.fields;

  @override
  ZorphyPatch<Product> diff(Product previous, Product next) =>
      _inner.diff(previous, next);

  @override
  Product applyPatch(Product entity, ZorphyPatch<Product> patch) =>
      _inner.applyPatch(entity, patch);

  @override
  Map<String, Object?> toWire(Product entity) => _inner.toWire(entity);

  @override
  ZorphyBoundaryResult<Product> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
  }) => _inner.fromWire(raw, mode: mode);

  @override
  ZorphyDescriptorField<Product, Object?>? fieldByPath(String jsonPointer) =>
      _inner.fieldByPath(jsonPointer);

  @override
  Set<String> conflictingPaths(
    ZorphyPatch<Product> first,
    ZorphyPatch<Product> second,
  ) => _inner.conflictingPaths(first, second);

  @override
  ZorphyPatch<Product> composePatches(
    ZorphyPatch<Product> first,
    ZorphyPatch<Product> second,
  ) => _inner.composePatches(first, second);
}

/// A descriptor whose single key component is null for every entity.
final class _NullKeyDescriptor
    with SingleKeyDescriptorDoubles<Product>
    implements ZorphyEntityDescriptor<Product> {
  const _NullKeyDescriptor();

  static const _NullKeyDescriptor instance = _NullKeyDescriptor();

  static final ZorphyDescriptorField<Product, Object?> _id =
      ZorphyDescriptorField<Product, Object?>('id', (_) => null);

  @override
  List<ZorphyDescriptorField<Product, Object?>> get principalKeyFields =>
      <ZorphyDescriptorField<Product, Object?>>[_id];

  @override
  ZorphyDescriptorField<Product, Object?> get principalKeyField => _id;

  @override
  Object principalKeyOf(Product entity) => throw UnimplementedError(
    'the null component is exercised through encodeKey',
  );

  @override
  Map<String, Object?> encodeKey(Product entity) => const <String, Object?>{
    'id': null,
  };

  @override
  String get typeName => 'Product';

  @override
  int get schemaVersion => 1;

  @override
  Map<String, Object?> Function(Map<String, Object?> _, int _)?
  get migrateWire => null;

  @override
  List<ZorphyDescriptorField<Product, Object?>> get fields =>
      <ZorphyDescriptorField<Product, Object?>>[_id];

  @override
  ZorphyPatch<Product> diff(Product previous, Product next) =>
      throw UnimplementedError();

  @override
  Product applyPatch(Product entity, ZorphyPatch<Product> patch) =>
      throw UnimplementedError();

  @override
  Map<String, Object?> toWire(Product entity) => const <String, Object?>{};

  @override
  ZorphyBoundaryResult<Product> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
  }) => throw UnimplementedError();

  @override
  ZorphyDescriptorField<Product, Object?>? fieldByPath(String jsonPointer) =>
      null;

  @override
  Set<String> conflictingPaths(
    ZorphyPatch<Product> first,
    ZorphyPatch<Product> second,
  ) => const <String>{};

  @override
  ZorphyPatch<Product> composePatches(
    ZorphyPatch<Product> first,
    ZorphyPatch<Product> second,
  ) => throw UnimplementedError();
}

/// A composite descriptor whose encoded components can carry a null component
/// (`nullComponent`) or be empty (`empty`), to exercise the composite half of
/// the absent-key refusal: the single-key path already throws `key.absent`, but
/// a composite with a null component — or no components at all — must too.
final class _CompositeKeyVariantDescriptor
    with SingleKeyDescriptorDoubles<Product>
    implements ZorphyEntityDescriptor<Product> {
  const _CompositeKeyVariantDescriptor({
    this.nullComponent = false,
    this.noComponents = false,
  });

  static const _CompositeKeyVariantDescriptor withNullComponent =
      _CompositeKeyVariantDescriptor(nullComponent: true);

  static const _CompositeKeyVariantDescriptor empty =
      _CompositeKeyVariantDescriptor(noComponents: true);

  final bool nullComponent;
  final bool noComponents;

  static const ProductDescriptor _inner = ProductDescriptor.instance;

  static final ZorphyDescriptorField<Product, Object?> _id =
      ZorphyDescriptorField<Product, Object?>('id', (entity) => entity.id);

  static final ZorphyDescriptorField<Product, Object?> _name =
      ZorphyDescriptorField<Product, Object?>('name', (entity) => entity.name);

  @override
  List<ZorphyDescriptorField<Product, Object?>> get principalKeyFields =>
      <ZorphyDescriptorField<Product, Object?>>[_id, _name];

  @override
  ZorphyDescriptorField<Product, Object?> get principalKeyField => _id;

  @override
  Object principalKeyOf(Product entity) => <String, Object?>{
    'id': entity.id,
    'name': entity.name,
  };

  @override
  Map<String, Object?> encodeKey(Product entity) {
    if (noComponents) return const <String, Object?>{};
    return <String, Object?>{
      'id': entity.id,
      'name': nullComponent ? null : entity.name,
    };
  }

  @override
  String get typeName => _inner.typeName;

  @override
  int get schemaVersion => _inner.schemaVersion;

  @override
  Map<String, Object?> Function(Map<String, Object?> _, int _)?
  get migrateWire => _inner.migrateWire;

  @override
  List<ZorphyDescriptorField<Product, Object?>> get fields => _inner.fields;

  @override
  ZorphyPatch<Product> diff(Product previous, Product next) =>
      _inner.diff(previous, next);

  @override
  Product applyPatch(Product entity, ZorphyPatch<Product> patch) =>
      _inner.applyPatch(entity, patch);

  @override
  Map<String, Object?> toWire(Product entity) => _inner.toWire(entity);

  @override
  ZorphyBoundaryResult<Product> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
  }) => _inner.fromWire(raw, mode: mode);

  @override
  ZorphyDescriptorField<Product, Object?>? fieldByPath(String jsonPointer) =>
      _inner.fieldByPath(jsonPointer);

  @override
  Set<String> conflictingPaths(
    ZorphyPatch<Product> first,
    ZorphyPatch<Product> second,
  ) => _inner.conflictingPaths(first, second);

  @override
  ZorphyPatch<Product> composePatches(
    ZorphyPatch<Product> first,
    ZorphyPatch<Product> second,
  ) => _inner.composePatches(first, second);
}

void main() {
  const Product product = Product(id: 'p-1', name: 'A', price: 1.5);

  group('ZfaDescriptorPrincipalKey (zorphy_annotation 3.3.3 split)', () {
    // Every call goes through the BASE interface, which is the only static type
    // core's store holds: on a concrete double the instance member wins and the
    // extension under test would never run.
    test('a single-key descriptor answers the one component value', () {
      const ZorphyEntityDescriptor<Product> descriptor =
          ProductDescriptor.instance;

      expect(descriptor.zfaPrincipalKeyOf(product), 'p-1');
      expect(descriptor.zfaPrincipalKeyField.name, 'id');
      expect(descriptor.principalKeyFields, hasLength(1));
    });

    test('a composite descriptor answers its ordered components map', () {
      const ZorphyEntityDescriptor<Product> descriptor =
          _CompositeProductDescriptor.instance;

      expect(descriptor.principalKeyFields.map((field) => field.name), <String>[
        'id',
        'name',
      ]);
      expect(descriptor.zfaPrincipalKeyOf(product), <String, Object?>{
        'id': 'p-1',
        'name': 'A',
      });
    });

    test('a composite descriptor names its FIRST component as the scalar '
        'field, which a scalar wire wraps under', () {
      const ZorphyEntityDescriptor<Product> descriptor =
          _CompositeProductDescriptor.instance;

      expect(descriptor.zfaPrincipalKeyField.name, 'id');
    });

    test('an absent identity throws a typed failure, never keys an empty '
        'bucket', () {
      const ZorphyEntityDescriptor<Product> descriptor =
          _NullKeyDescriptor.instance;

      // The violation is the whole point of the typed failure: a caller renders
      // it, so the path, the expectation and the list itself are asserted too.
      // Asserting only the code leaves all three sweeping as survivors.
      Object? thrown;
      try {
        descriptor.zfaPrincipalKeyOf(product);
      } on Object catch (error) {
        thrown = error;
      }

      expect(thrown, isA<AppFailure>());
      final failure = thrown! as BoundaryViolationFailure;
      expect(failure.code, 'key.absent');
      expect(failure.violations, hasLength(1));
      expect(failure.violations.single.path, '/id');
      expect(
        failure.violations.single.expected,
        'a non-null principal key component',
      );
    });

    test(
      'a composite with a null component throws key.absent, not a partial key',
      () {
        const ZorphyEntityDescriptor<Product> descriptor =
            _CompositeKeyVariantDescriptor.withNullComponent;

        Object? thrown;
        try {
          descriptor.zfaPrincipalKeyOf(product);
        } on Object catch (error) {
          thrown = error;
        }

        expect(thrown, isA<AppFailure>());
        final failure = thrown! as BoundaryViolationFailure;
        expect(failure.code, 'key.absent');
        // The refusal names the null component, not the whole identity.
        expect(failure.violations.single.path, '/name');
      },
    );

    test('an empty composite throws key.absent, not an empty key', () {
      const ZorphyEntityDescriptor<Product> descriptor =
          _CompositeKeyVariantDescriptor.empty;

      Object? thrown;
      try {
        descriptor.zfaPrincipalKeyOf(product);
      } on Object catch (error) {
        thrown = error;
      }

      expect(thrown, isA<AppFailure>());
      final failure = thrown! as BoundaryViolationFailure;
      expect(failure.code, 'key.absent');
    });

    test('the derived digest is length-prefixed and order-bound', () {
      const ZorphyEntityDescriptor<Product> descriptor =
          ProductDescriptor.instance;

      expect(descriptor.keyDigest(product), '2:id^@=3:p-1|');
      expect(
        descriptor.keyDigest(const Product(id: 'p-2', name: 'A', price: 1.5)),
        isNot(descriptor.keyDigest(product)),
      );
    });

    test('keyComponent answers only the declared component', () {
      const ZorphyEntityDescriptor<Product> descriptor =
          _CompositeProductDescriptor.instance;

      expect(descriptor.keyComponent(product, 'id'), 'p-1');
      expect(descriptor.keyComponent(product, 'name'), 'A');
      expect(descriptor.keyComponent(product, 'price'), isNull);
    });
  });
}
