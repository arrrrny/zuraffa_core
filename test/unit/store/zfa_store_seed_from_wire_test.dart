import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

import 'composite_key_fixtures.dart';
import 'fixtures.dart';

/// Issue #558 — the generated `zfaXraySeedStoreJson` seeded through the
/// base-typed registry descriptor and the concrete `(Product) => String` codec
/// collapsed to `(ZorphyEntityBase<Object?>) => Object?`. The core fix is a
/// concrete-aware seeding path: `ZfaStore.seedFromWire` resolves the registered
/// CONCRETE descriptor per store/type name and upserts with it, so the concrete
/// mapper is used without the generated code needing a type parameter.
///
/// These tests seed concrete entities through that path and assert the concrete
/// entity — including its concrete-typed nested field — survives, which is the
/// no-base-collapse contract.
void main() {
  ZfaStore newStore() => ZfaStore(
    registry: ZfaTypeRegistry(<ZorphyEntityDescriptor>[
      ProductDescriptor.instance,
      const NestedOrderDescriptor(),
    ]),
  );

  group('ZfaStore.seedFromWire (issue #558)', () {
    test('seeds a concrete entity and reads it back concrete', () {
      final store = newStore();
      final seeded = store.seedFromWire('Product', [
        <String, Object?>{'id': 'p1', 'name': 'lamp', 'price': 9.99},
      ]);
      expect(seeded, 1);
      final read = store.read(ProductDescriptor.instance, 'p1');
      expect(read, isA<Product>());
      expect(read, Product(id: 'p1', name: 'lamp', price: 9.99));
    });

    test('seeds a nested entity and keeps the concrete nested object (no base '
        'collapse)', () {
      final store = newStore();
      final seeded = store.seedFromWire('NestedOrder', [
        <String, Object?>{'id': 'o1', 'product': 'p1', 'label': 'x'},
      ]);
      expect(seeded, 1);
      final read = store.read(const NestedOrderDescriptor(), 'o1');
      expect(read, isA<NestedOrder>());
      final order = read as NestedOrder;
      // The concrete-typed nested field must stay a concrete NestedProduct —
      // the exact collapse the issue reports.
      expect(order.product, isA<NestedProduct>());
      expect(order.product, NestedProduct(id: 'p1', name: 'n-p1'));
      expect(order.label, 'x');
    });

    test('unknown type name throws a typed notFound and seeds nothing', () {
      final store = newStore();
      expect(
        () => store.seedFromWire('NoSuchType', [
          <String, Object?>{'id': 'x'},
        ]),
        throwsA(
          isA<AppFailure>().having((f) => f.code, 'code', 'registry.missing'),
        ),
      );
      expect(store.readAll(ProductDescriptor.instance), isEmpty);
    });

    test('an invalid wire record throws a typed boundaryViolation and seeds '
        'nothing (all-or-nothing)', () {
      final store = newStore();
      expect(
        () => store.seedFromWire('Product', [
          <String, Object?>{'id': 'p1', 'name': 'lamp', 'price': 1.0},
          <String, Object?>{'id': 'p2', 'name': 42, 'price': 2.0},
        ]),
        throwsA(
          isA<AppFailure>().having((f) => f.code, 'code', 'xray.store.seed'),
        ),
      );
      expect(store.readAll(ProductDescriptor.instance), isEmpty);
    });
  });

  group('ZfaStore.seedFromWire atomicity (issue #686)', () {
    test(
      'a record with a null composite key does not partially seed the store',
      () {
        final store = ZfaStore(
          registry: ZfaTypeRegistry(<ZorphyEntityDescriptor>[
            SellerProductDescriptor.instance,
          ]),
        );
        expect(
          () => store.seedFromWire('SellerProduct', [
            <String, Object?>{
              'key': {'sellerId': 'acme', 'sku': 'A1'},
              'title': 'good',
            },
            <String, Object?>{
              'key': {'sellerId': 'acme', 'sku': null},
              'title': 'bad',
            },
          ]),
          throwsA(isA<AppFailure>()),
        );
        expect(
          store.readAll(SellerProductDescriptor.instance),
          isEmpty,
          reason: 'a batch applies as one change, so the bad key leaves nothing seeded',
        );
      },
    );

    test('a disposed store refuses seedFromWire even with no records', () {
      final store = ZfaStore(
        registry: ZfaTypeRegistry(<ZorphyEntityDescriptor>[
          ProductDescriptor.instance,
        ]),
      );
      store.dispose();
      expect(
        () => store.seedFromWire('Product', []),
        throwsA(isA<StateError>()),
      );
    });
  });
}
