import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zuraffa_core/testing.dart';

import 'fixtures.dart';
import '../../support/single_key_descriptor_doubles.dart';

/// Issue #44 — the store + persistent-adapter schema-migration seam.
///
/// A persisted payload whose `schemaVersion` is behind the descriptor's current
/// version must be upcast through `ZorphyEntityDescriptor.migrateWire` BEFORE
/// `fromWire`, without data loss. These tests pin that contract at the three
/// consumption points the issue names: [ZfaStore], [InMemoryZfaStore] and
/// [FaultInjectingStoreAdapter].
void main() {
  group('ZfaStore.decode — schema migration before fromWire', () {
    test('a v1 payload (no schemaVersion, legacy field) decodes through a v2 '
        'entity without data loss', () {
      final store = ZfaStore(registry: ZfaTypeRegistry());
      // A persisted v1 record: no 'schemaVersion' key, legacy 'title' field.
      final v1 = <String, Object?>{'id': 'p1', 'title': 'Widget', 'price': 9.5};

      final result = store.decode<Product>(
        _MigratingProductDescriptor.instance,
        v1,
      );

      final product = _expectOk(result);
      expect(product.id, 'p1');
      expect(product.name, 'Widget'); // migrated from 'title' without loss
      expect(product.price, 9.5);
      // The caller's raw map is never mutated by decode.
      expect(v1['title'], 'Widget');
      expect(v1.containsKey('schemaVersion'), isFalse);
    });

    test('a current v2 payload passes straight through to fromWire', () {
      final store = ZfaStore(registry: ZfaTypeRegistry());
      final v2 = <String, Object?>{
        'schemaVersion': 2,
        'id': 'p2',
        'name': 'Gadget',
        'price': 1.0,
      };

      final product = _expectOk(
        store.decode<Product>(_MigratingProductDescriptor.instance, v2),
      );
      expect(product, const Product(id: 'p2', name: 'Gadget', price: 1.0));
    });

    test(
      'a behind-version payload with no upcaster passes through unchanged',
      () {
        final store = ZfaStore(registry: ZfaTypeRegistry());
        // No 'schemaVersion' (v1) but the descriptor declares v2 and has NO
        // migrateWire: decode must not fabricate an upcast, it defers to fromWire.
        final raw = <String, Object?>{
          'id': 'p3',
          'name': 'Plain',
          'price': 2.0,
        };

        final product = _expectOk(
          store.decode<Product>(_NoMigrateV2Descriptor.instance, raw),
        );
        expect(product, const Product(id: 'p3', name: 'Plain', price: 2.0));
      },
    );

    test('a current-version payload is NOT passed through the upcaster', () {
      final store = ZfaStore(registry: ZfaTypeRegistry());
      // The descriptor's upcaster would wreck the payload if invoked, so this
      // only decodes cleanly when `decode` leaves a current-version map alone
      // (pins the strict `fromVersion < current` boundary).
      final v2 = <String, Object?>{
        'schemaVersion': 2,
        'id': 'p7',
        'name': 'Intact',
        'price': 7.0,
      };

      final product = _expectOk(
        store.decode<Product>(_DamagingMigrateV2Descriptor.instance, v2),
      );
      expect(product, const Product(id: 'p7', name: 'Intact', price: 7.0));
    });

    test('an undeclared key is ignored by default (tolerant transport)', () {
      final store = ZfaStore(registry: ZfaTypeRegistry());
      final drifted = <String, Object?>{
        'schemaVersion': 2,
        'id': 'p10',
        'name': 'Drifted',
        'price': 10.0,
        'legacyExtra': 'x',
      };

      final product = _expectOk(
        store.decode<Product>(_MigratingProductDescriptor.instance, drifted),
      );
      expect(product, const Product(id: 'p10', name: 'Drifted', price: 10.0));
    });

    test('strict rejects an undeclared key on a current-version payload', () {
      final store = ZfaStore(registry: ZfaTypeRegistry());
      final drifted = <String, Object?>{
        'schemaVersion': 2,
        'id': 'p11',
        'name': 'Drifted',
        'price': 11.0,
        'legacyExtra': 'x',
      };

      final result = store.decode<Product>(
        _MigratingProductDescriptor.instance,
        drifted,
        mode: ZorphyWireMode.strict,
      );

      expect(result, isA<Err<Product, AppFailure>>());
      final failure = result.fold((_) => null, (error) => error);
      expect(failure, isA<BoundaryViolationFailure>());
      expect(
        (failure! as BoundaryViolationFailure).violations.any(
          (violation) =>
              violation.code == 'unknown_field' &&
              violation.path == '/legacyExtra',
        ),
        isTrue,
      );
    });

    test('strict migrates a behind-version payload before validating', () {
      final store = ZfaStore(registry: ZfaTypeRegistry());
      // 'title' is undeclared on v2: strict would reject it if the raw map
      // reached fromWire. The upcast runs first, so the migrated key passes.
      final v1 = <String, Object?>{
        'id': 'p12',
        'title': 'Legacy',
        'price': 12.0,
      };

      final product = _expectOk(
        store.decode<Product>(
          _MigratingProductDescriptor.instance,
          v1,
          mode: ZorphyWireMode.strict,
        ),
      );
      expect(product, const Product(id: 'p12', name: 'Legacy', price: 12.0));
    });

    test('a malformed payload becomes a typed AppFailure, never a throw', () {
      final store = ZfaStore(registry: ZfaTypeRegistry());
      final bad = <String, Object?>{
        'schemaVersion': 2,
        'id': 'p4',
        'price': 3.0, // 'name' missing
      };

      final result = store.decode<Product>(
        _MigratingProductDescriptor.instance,
        bad,
      );
      expect(result, isA<Err<Product, AppFailure>>());
      final failure = result.fold((_) => null, (error) => error);
      expect(failure, isA<AppFailure>());
    });

    test('a future-version payload (schemaVersion > current) becomes a typed '
        'AppFailure', () {
      final store = ZfaStore(registry: ZfaTypeRegistry());
      // schemaVersion 3 against a v2 descriptor: fromWire raises a field
      // violation for persistedVersion > schemaVersion, which decode must
      // surface as a typed AppFailure rather than a silent pass-through.
      final future = <String, Object?>{
        'schemaVersion': 3,
        'id': 'p8',
        'name': 'Future',
        'price': 8.0,
      };

      final result = store.decode<Product>(
        _StrictVersionV2Descriptor.instance,
        future,
      );
      expect(result, isA<Err<Product, AppFailure>>());
      expect(result.fold((_) => null, (error) => error), isA<AppFailure>());
    });

    test('a throwing migrateWire becomes a typed AppFailure, never a throw', () {
      final store = ZfaStore(registry: ZfaTypeRegistry());
      // A v1 payload (no schemaVersion) routed through an upcaster that throws:
      // the raw exception must be caught at the decode seam.
      final result = store.decode<Product>(
        _ThrowingMigrateV2Descriptor.instance,
        <String, Object?>{'id': 'p9', 'title': 'Boom', 'price': 9.0},
      );
      expect(result, isA<Err<Product, AppFailure>>());
      final failure = result.fold((_) => null, (error) => error);
      expect(failure, isA<AppFailure>());
      expect(failure!.message, contains('migrateWire threw'));
    });

    test('a non-int schemaVersion is rejected before migrateWire runs and '
        'never coerced to v1 (issue #703)', () {
      final store = ZfaStore(registry: ZfaTypeRegistry());
      final descriptor = _CountingMigrateV2Descriptor();
      // 'bad' is neither an int nor a valid version: the upcaster must not run
      // and the payload must fail closed with a /schemaVersion violation.
      final raw = <String, Object?>{
        'schemaVersion': 'bad',
        'id': 'p20',
        'title': 'Corrupt', // a v1 upcast would rename this to 'name'
        'price': 20.0,
      };

      final result = store.decode<Product>(descriptor, raw);

      expect(result, isA<Err<Product, AppFailure>>());
      final failure = result.fold((_) => null, (error) => error);
      expect(failure, isA<BoundaryViolationFailure>());
      expect(failure!.message, contains('/schemaVersion'));
      expect(
        (failure as BoundaryViolationFailure).violations.any(
          (violation) => violation.path == '/schemaVersion',
        ),
        isTrue,
      );
      // The upcaster never ran: no coercion to v1, no rewrite with `current`.
      expect(descriptor.migrateCalls, 0);
      // The caller's map is untouched.
      expect(raw['schemaVersion'], 'bad');
      expect(raw.containsKey('title'), isTrue);
    });

    test('an explicit v1 integer schemaVersion still migrates to current', () {
      final store = ZfaStore(registry: ZfaTypeRegistry());
      final v1 = <String, Object?>{
        'schemaVersion': 1,
        'id': 'p21',
        'title': 'Legacy',
        'price': 21.0,
      };

      final product = _expectOk(
        store.decode<Product>(_MigratingProductDescriptor.instance, v1),
      );
      expect(product, const Product(id: 'p21', name: 'Legacy', price: 21.0));
      // The caller's map is not mutated by the migration.
      expect(v1['schemaVersion'], 1);
      expect(v1['title'], 'Legacy');
    });
  });

  group('InMemoryZfaStore.decode — delegates to the store seam', () {
    test('decodes a v1 payload through the in-memory adapter', () async {
      final store = ZfaStore(registry: ZfaTypeRegistry());
      final adapter = InMemoryZfaStore<Product>(
        store: store,
        descriptor: _MigratingProductDescriptor.instance,
      );

      final result = await adapter.decode(<String, Object?>{
        'id': 'p5',
        'title': 'Seam',
        'price': 4.0,
      });
      expect(_expectOk(result).name, 'Seam');
    });

    test(
      'the persistence adapter requests strict: an undeclared key is Err',
      () async {
        final store = ZfaStore(registry: ZfaTypeRegistry());
        final adapter = InMemoryZfaStore<Product>(
          store: store,
          descriptor: _MigratingProductDescriptor.instance,
        );

        final result = await adapter.decode(<String, Object?>{
          'schemaVersion': 2,
          'id': 'p13',
          'name': 'Stored',
          'price': 13.0,
          'legacyExtra': 'x',
        });

        expect(result, isA<Err<Product, AppFailure>>());
      },
    );

    test('a compute pool runs the decode and keeps the same outcome', () async {
      final store = ZfaStore(registry: ZfaTypeRegistry());
      final adapter = InMemoryZfaStore<Product>(
        store: store,
        descriptor: _MigratingProductDescriptor.instance,
      );

      final result = await adapter.decode(<String, Object?>{
        'id': 'p7',
        'title': 'Pooled',
        'price': 7.0,
      }, computePool: const InlineComputePool());

      expect(_expectOk(result).name, 'Pooled');
    });

    test('a compute pool keeps an inner decode failure', () async {
      final store = ZfaStore(registry: ZfaTypeRegistry());
      final adapter = InMemoryZfaStore<Product>(
        store: store,
        descriptor: _MigratingProductDescriptor.instance,
      );

      final result = await adapter.decode(<String, Object?>{
        'id': 'p7',
        'undeclared': true,
      }, computePool: const InlineComputePool());

      expect(result, isA<Err<Product, AppFailure>>());
    });

    test('a failing compute pool answers its typed failure', () async {
      final store = ZfaStore(registry: ZfaTypeRegistry());
      final adapter = InMemoryZfaStore<Product>(
        store: store,
        descriptor: _MigratingProductDescriptor.instance,
      );
      final failure = AppFailure.network(message: 'offline');

      final result = await adapter.decode(<String, Object?>{
        'id': 'p7',
      }, computePool: _FailingComputePool(failure));

      expect(result.errorOrNull, same(failure));
    });
  });

  group('FaultInjectingStoreAdapter.decode — fault seam', () {
    test('an injected decode fault surfaces instead of the delegate', () async {
      final store = ZfaStore(registry: ZfaTypeRegistry());
      final inner = InMemoryZfaStore<Product>(
        store: store,
        descriptor: _MigratingProductDescriptor.instance,
      );
      final injecting = FaultInjectingStoreAdapter<Product>(inner);
      final boom = AppFailure.network(message: 'boom');
      injecting.inject(ZfaStoreOp.decode, boom);

      final result = await injecting.decode(<String, Object?>{'id': 'x'});
      expect(result.fold((_) => null, (error) => error), same(boom));
      expect(injecting.queuedFaults(ZfaStoreOp.decode), 0);
    });

    test('with no fault queued it delegates to the wrapped adapter', () async {
      final store = ZfaStore(registry: ZfaTypeRegistry());
      final inner = InMemoryZfaStore<Product>(
        store: store,
        descriptor: _MigratingProductDescriptor.instance,
      );
      final injecting = FaultInjectingStoreAdapter<Product>(inner);

      final result = await injecting.decode(<String, Object?>{
        'id': 'p6',
        'title': 'Through',
        'price': 5.0,
      });
      expect(_expectOk(result).name, 'Through');
    });

    test('the compute pool is forwarded to the wrapped adapter', () async {
      final store = ZfaStore(registry: ZfaTypeRegistry());
      final inner = InMemoryZfaStore<Product>(
        store: store,
        descriptor: _MigratingProductDescriptor.instance,
      );
      final injecting = FaultInjectingStoreAdapter<Product>(inner);
      final failure = AppFailure.network(message: 'offline');

      final result = await injecting.decode(<String, Object?>{
        'id': 'p8',
        'title': 'X',
        'price': 1.0,
      }, computePool: _FailingComputePool(failure));

      expect(result.errorOrNull, same(failure));
    });
  });
}

/// A [ZfaComputePool] that answers [failure] without running its work, so a
/// caller can prove the pool reached it.
final class _FailingComputePool implements ZfaComputePool {
  _FailingComputePool(this.failure);

  final AppFailure failure;

  @override
  Future<Result<O, AppFailure>> run<I, O>(
    I input,
    O Function(I) work, {
    ZfaContext? context,
  }) async => Err<O, AppFailure>(failure);
}

/// Asserts [result] is an [Ok] and returns its value, failing loudly otherwise.
T _expectOk<T>(Result<T, AppFailure> result) => result.fold(
  (value) => value,
  (failure) => throw StateError('expected Ok but got ${failure.message}'),
);

/// A v2 [Product] descriptor whose `fromWire` reproduces the generated boundary
/// envelope (zorphy#542): read the persisted `schemaVersion` (absent => 1),
/// upcast once when behind, strip the envelope key, then extract fields.
///
/// This is the load-bearing detail of the test: because `fromWire` re-migrates
/// any payload whose `schemaVersion` is behind, a `decode` that upcast but
/// forgot to stamp `schemaVersion = current` would migrate a SECOND time and
/// drop the migrated field — failing the "without data loss" assertion.
final class _MigratingProductDescriptor
    with SingleKeyDescriptorDoubles<Product>
    implements ZorphyEntityDescriptor<Product> {
  const _MigratingProductDescriptor();

  static const _MigratingProductDescriptor instance =
      _MigratingProductDescriptor();

  static const int _current = 2;

  static Map<String, Object?> _migrate(
    Map<String, Object?> raw,
    int fromVersion,
  ) {
    if (fromVersion == 1) {
      return <String, Object?>{
        'id': raw['id'],
        'name': raw['title'],
        'price': raw['price'],
      };
    }
    return raw;
  }

  @override
  String get typeName => 'Product';

  @override
  int get schemaVersion => _current;

  @override
  Map<String, Object?> Function(Map<String, Object?> _, int _)?
  get migrateWire => _migrate;

  @override
  ZorphyDescriptorField<Product, Object?> get principalKeyField =>
      ProductDescriptor.instance.principalKeyField;

  @override
  List<ZorphyDescriptorField<Product, Object?>> get fields =>
      ProductDescriptor.instance.fields;

  @override
  ZorphyPatch<Product> diff(Product previous, Product next) =>
      ProductDescriptor.instance.diff(previous, next);

  @override
  Product applyPatch(Product entity, ZorphyPatch<Product> patch) =>
      patch.apply(entity);

  @override
  Map<String, Object?> toWire(Product entity) => <String, Object?>{
    'id': entity.id,
    'name': entity.name,
    'price': entity.price,
    'schemaVersion': _current,
  };

  @override
  ZorphyBoundaryResult<Product> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
  }) {
    var map = raw;
    final persisted = map['schemaVersion'] ?? 1;
    if (persisted is int && persisted < _current) {
      map = _migrate(map, persisted);
    }
    if (map.containsKey('schemaVersion')) {
      map = Map<String, Object?>.of(map)..remove('schemaVersion');
    }
    if (mode == ZorphyWireMode.strict) {
      final unknown = map.keys.where(
        (key) => key != 'id' && key != 'name' && key != 'price',
      );
      if (unknown.isNotEmpty) {
        return BoundaryErr<Product>(
          targetType: 'Product',
          violations: <FieldViolation>[
            for (final key in unknown)
              FieldViolation(
                path: '/$key',
                expected: 'a declared field',
                actual: 'unknown key',
                code: 'unknown_field',
              ),
          ],
        );
      }
    }
    final id = map['id'];
    final name = map['name'];
    final price = map['price'];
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
  ZorphyDescriptorField<Product, Object?>? fieldByPath(String jsonPointer) =>
      ProductDescriptor.instance.fieldByPath(jsonPointer);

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

/// A v2 [Product] descriptor whose `migrateWire` counts every invocation.
///
/// The #703 regression test needs an exact "was NOT called" assertion: a
/// counting upcaster makes the absence of a call observable instead of being
/// inferred from the decoded value.
final class _CountingMigrateV2Descriptor
    with SingleKeyDescriptorDoubles<Product>
    implements ZorphyEntityDescriptor<Product> {
  _CountingMigrateV2Descriptor();

  int migrateCalls = 0;

  Map<String, Object?> _migrate(Map<String, Object?> raw, int fromVersion) {
    migrateCalls++;
    if (fromVersion == 1) {
      return <String, Object?>{
        'id': raw['id'],
        'name': raw['title'],
        'price': raw['price'],
      };
    }
    return raw;
  }

  @override
  String get typeName => 'Product';

  @override
  int get schemaVersion => 2;

  @override
  Map<String, Object?> Function(Map<String, Object?> _, int _)?
  get migrateWire => _migrate;

  @override
  ZorphyDescriptorField<Product, Object?> get principalKeyField =>
      ProductDescriptor.instance.principalKeyField;

  @override
  List<ZorphyDescriptorField<Product, Object?>> get fields =>
      ProductDescriptor.instance.fields;

  @override
  ZorphyPatch<Product> diff(Product previous, Product next) =>
      ProductDescriptor.instance.diff(previous, next);

  @override
  Product applyPatch(Product entity, ZorphyPatch<Product> patch) =>
      patch.apply(entity);

  @override
  Map<String, Object?> toWire(Product entity) => <String, Object?>{
    'id': entity.id,
    'name': entity.name,
    'price': entity.price,
    'schemaVersion': 2,
  };

  @override
  ZorphyBoundaryResult<Product> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
  }) => ProductDescriptor.instance.fromWire(raw, mode: mode);

  @override
  Object principalKeyOf(Product entity) => entity.id;

  @override
  ZorphyDescriptorField<Product, Object?>? fieldByPath(String jsonPointer) =>
      ProductDescriptor.instance.fieldByPath(jsonPointer);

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

/// A v2 [Product] descriptor whose upcaster THROWS — pins that `decode` catches
/// a throwing `migrateWire` at the seam instead of letting the raw exception
/// escape (the "never a raw exception" promise, AGENTS.md rule 4).
final class _ThrowingMigrateV2Descriptor
    with SingleKeyDescriptorDoubles<Product>
    implements ZorphyEntityDescriptor<Product> {
  const _ThrowingMigrateV2Descriptor();

  static const _ThrowingMigrateV2Descriptor instance =
      _ThrowingMigrateV2Descriptor();

  static Map<String, Object?> _throw(Map<String, Object?> _, int _) =>
      throw StateError('hand-written upcaster blew up');

  @override
  String get typeName => 'Product';

  @override
  int get schemaVersion => 2;

  @override
  Map<String, Object?> Function(Map<String, Object?> _, int _)?
  get migrateWire => _throw;

  @override
  ZorphyDescriptorField<Product, Object?> get principalKeyField =>
      ProductDescriptor.instance.principalKeyField;

  @override
  List<ZorphyDescriptorField<Product, Object?>> get fields =>
      ProductDescriptor.instance.fields;

  @override
  ZorphyPatch<Product> diff(Product previous, Product next) =>
      ProductDescriptor.instance.diff(previous, next);

  @override
  Product applyPatch(Product entity, ZorphyPatch<Product> patch) =>
      patch.apply(entity);

  @override
  Map<String, Object?> toWire(Product entity) =>
      ProductDescriptor.instance.toWire(entity);

  @override
  ZorphyBoundaryResult<Product> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
  }) => ProductDescriptor.instance.fromWire(raw, mode: mode);

  @override
  Object principalKeyOf(Product entity) => entity.id;

  @override
  ZorphyDescriptorField<Product, Object?>? fieldByPath(String jsonPointer) =>
      ProductDescriptor.instance.fieldByPath(jsonPointer);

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

/// A v2 [Product] descriptor whose `fromWire` reproduces the generated
/// future-version guard: a persisted `schemaVersion` AHEAD of the descriptor's
/// current version yields a [FieldViolation] rather than a silent pass-through.
final class _StrictVersionV2Descriptor
    with SingleKeyDescriptorDoubles<Product>
    implements ZorphyEntityDescriptor<Product> {
  const _StrictVersionV2Descriptor();

  static const _StrictVersionV2Descriptor instance =
      _StrictVersionV2Descriptor();

  static const int _current = 2;

  @override
  String get typeName => 'Product';

  @override
  int get schemaVersion => _current;

  @override
  Map<String, Object?> Function(Map<String, Object?> _, int _)?
  get migrateWire => null;

  @override
  ZorphyDescriptorField<Product, Object?> get principalKeyField =>
      ProductDescriptor.instance.principalKeyField;

  @override
  List<ZorphyDescriptorField<Product, Object?>> get fields =>
      ProductDescriptor.instance.fields;

  @override
  ZorphyPatch<Product> diff(Product previous, Product next) =>
      ProductDescriptor.instance.diff(previous, next);

  @override
  Product applyPatch(Product entity, ZorphyPatch<Product> patch) =>
      patch.apply(entity);

  @override
  Map<String, Object?> toWire(Product entity) =>
      ProductDescriptor.instance.toWire(entity);

  @override
  ZorphyBoundaryResult<Product> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
  }) {
    final persisted = raw['schemaVersion'];
    if (persisted is int && persisted > _current) {
      return BoundaryErr<Product>(
        targetType: 'Product',
        violations: const <FieldViolation>[],
      );
    }
    return ProductDescriptor.instance.fromWire(raw);
  }

  @override
  Object principalKeyOf(Product entity) => entity.id;

  @override
  ZorphyDescriptorField<Product, Object?>? fieldByPath(String jsonPointer) =>
      ProductDescriptor.instance.fieldByPath(jsonPointer);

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

final class _NoMigrateV2Descriptor
    with SingleKeyDescriptorDoubles<Product>
    implements ZorphyEntityDescriptor<Product> {
  const _NoMigrateV2Descriptor();

  static const _NoMigrateV2Descriptor instance = _NoMigrateV2Descriptor();

  @override
  String get typeName => 'Product';

  @override
  int get schemaVersion => 2;

  @override
  Map<String, Object?> Function(Map<String, Object?> _, int _)?
  get migrateWire => null;

  @override
  ZorphyDescriptorField<Product, Object?> get principalKeyField =>
      ProductDescriptor.instance.principalKeyField;

  @override
  List<ZorphyDescriptorField<Product, Object?>> get fields =>
      ProductDescriptor.instance.fields;

  @override
  ZorphyPatch<Product> diff(Product previous, Product next) =>
      ProductDescriptor.instance.diff(previous, next);

  @override
  Product applyPatch(Product entity, ZorphyPatch<Product> patch) =>
      patch.apply(entity);

  @override
  Map<String, Object?> toWire(Product entity) =>
      ProductDescriptor.instance.toWire(entity);

  @override
  ZorphyBoundaryResult<Product> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
  }) => ProductDescriptor.instance.fromWire(raw, mode: mode);

  @override
  Object principalKeyOf(Product entity) => entity.id;

  @override
  ZorphyDescriptorField<Product, Object?>? fieldByPath(String jsonPointer) =>
      ProductDescriptor.instance.fieldByPath(jsonPointer);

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

/// A v2 [Product] descriptor whose upcaster WRECKS any payload it is handed.
///
/// It exists to kill the `fromVersion < current` boundary mutant: if `decode`
/// wrongly upcast a current-version payload (a `<=` instead of `<`), this
/// descriptor's upcaster would empty the map and the decode would fail — so a
/// passing "current-version payload is intact" test proves the boundary is
/// strict.
final class _DamagingMigrateV2Descriptor
    with SingleKeyDescriptorDoubles<Product>
    implements ZorphyEntityDescriptor<Product> {
  const _DamagingMigrateV2Descriptor();

  static const _DamagingMigrateV2Descriptor instance =
      _DamagingMigrateV2Descriptor();

  static Map<String, Object?> _wreck(Map<String, Object?> _, int _) =>
      <String, Object?>{};

  @override
  String get typeName => 'Product';

  @override
  int get schemaVersion => 2;

  @override
  Map<String, Object?> Function(Map<String, Object?> _, int _)?
  get migrateWire => _wreck;

  @override
  ZorphyDescriptorField<Product, Object?> get principalKeyField =>
      ProductDescriptor.instance.principalKeyField;

  @override
  List<ZorphyDescriptorField<Product, Object?>> get fields =>
      ProductDescriptor.instance.fields;

  @override
  ZorphyPatch<Product> diff(Product previous, Product next) =>
      ProductDescriptor.instance.diff(previous, next);

  @override
  Product applyPatch(Product entity, ZorphyPatch<Product> patch) =>
      patch.apply(entity);

  @override
  Map<String, Object?> toWire(Product entity) =>
      ProductDescriptor.instance.toWire(entity);

  @override
  ZorphyBoundaryResult<Product> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
  }) => ProductDescriptor.instance.fromWire(raw, mode: mode);

  @override
  Object principalKeyOf(Product entity) => entity.id;

  @override
  ZorphyDescriptorField<Product, Object?>? fieldByPath(String jsonPointer) =>
      ProductDescriptor.instance.fieldByPath(jsonPointer);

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
