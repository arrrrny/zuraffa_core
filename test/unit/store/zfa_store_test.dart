import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zorphy_annotation/zorphy_annotation.dart';

import 'fixtures.dart';

void main() {
  ZfaStore newStore() => ZfaStore(
    registry: ZfaTypeRegistry(<ZorphyEntityDescriptor>[
      ProductDescriptor.instance,
    ]),
  );

  group('ZfaStore', () {
    test('upsert stores an entity keyed by its principal key', () {
      final store = newStore();
      store.upsert<Product>(
        ProductDescriptor.instance,
        const Product(id: 'p1', name: 'A', price: 1),
      );
      expect(
        store.read<Product>(ProductDescriptor.instance, 'p1'),
        const Product(id: 'p1', name: 'A', price: 1),
      );
    });

    test('upsert replaces an existing entity under the same key', () {
      final store = newStore();
      store.upsert<Product>(
        ProductDescriptor.instance,
        const Product(id: 'p1', name: 'A', price: 1),
      );
      store.upsert<Product>(
        ProductDescriptor.instance,
        const Product(id: 'p1', name: 'B', price: 2),
      );
      expect(
        store.read<Product>(ProductDescriptor.instance, 'p1'),
        const Product(id: 'p1', name: 'B', price: 2),
      );
      expect(store.readAll<Product>(ProductDescriptor.instance), hasLength(1));
    });

    test('read returns null for an unknown type bucket', () {
      final store = newStore();
      expect(store.read<Product>(ProductDescriptor.instance, 'p1'), isNull);
    });

    test('read returns null for an unknown key in a known bucket', () {
      final store = newStore();
      store.upsert<Product>(
        ProductDescriptor.instance,
        const Product(id: 'p1', name: 'A', price: 1),
      );
      expect(store.read<Product>(ProductDescriptor.instance, 'nope'), isNull);
    });

    test('readAll returns an empty list for an unknown type bucket', () {
      final store = newStore();
      expect(store.readAll<Product>(ProductDescriptor.instance), isEmpty);
    });

    test('readAll returns every entity of the type', () {
      final store = newStore();
      store.upsert<Product>(
        ProductDescriptor.instance,
        const Product(id: 'p1', name: 'A', price: 1),
      );
      store.upsert<Product>(
        ProductDescriptor.instance,
        const Product(id: 'p2', name: 'B', price: 2),
      );
      expect(store.readAll<Product>(ProductDescriptor.instance), hasLength(2));
    });

    test('delete removes a present key and reports true', () {
      final store = newStore();
      store.upsert<Product>(
        ProductDescriptor.instance,
        const Product(id: 'p1', name: 'A', price: 1),
      );
      expect(store.delete<Product>(ProductDescriptor.instance, 'p1'), isTrue);
      expect(store.read<Product>(ProductDescriptor.instance, 'p1'), isNull);
    });

    test('delete reports false for an unknown type bucket', () {
      final store = newStore();
      expect(store.delete<Product>(ProductDescriptor.instance, 'p1'), isFalse);
    });

    test('delete reports false for an absent key in a known bucket', () {
      final store = newStore();
      store.upsert<Product>(
        ProductDescriptor.instance,
        const Product(id: 'p1', name: 'A', price: 1),
      );
      expect(
        store.delete<Product>(ProductDescriptor.instance, 'nope'),
        isFalse,
      );
    });

    test('patch applies a patch to a present entity and returns it', () {
      final store = newStore();
      store.upsert<Product>(
        ProductDescriptor.instance,
        const Product(id: 'p1', name: 'A', price: 1),
      );
      final next = store.patch<Product>(
        ProductDescriptor.instance,
        'p1',
        const ProductPatch(<String, Object?>{'name': 'B', 'price': 9.0}),
      );
      expect(next, const Product(id: 'p1', name: 'B', price: 9));
      expect(
        store.read<Product>(ProductDescriptor.instance, 'p1'),
        const Product(id: 'p1', name: 'B', price: 9),
      );
    });

    test('patch returns null for an unknown type bucket', () {
      final store = newStore();
      expect(
        store.patch<Product>(
          ProductDescriptor.instance,
          'p1',
          const ProductPatch(<String, Object?>{'name': 'B'}),
        ),
        isNull,
      );
    });

    test('patch returns null for an absent key in a known bucket', () {
      final store = newStore();
      store.upsert<Product>(
        ProductDescriptor.instance,
        const Product(id: 'p1', name: 'A', price: 1),
      );
      expect(
        store.patch<Product>(
          ProductDescriptor.instance,
          'nope',
          const ProductPatch(<String, Object?>{'name': 'B'}),
        ),
        isNull,
      );
    });

    test('query and document are wired to the store', () {
      final store = newStore();
      store.upsert<Product>(
        ProductDescriptor.instance,
        const Product(id: 'p1', name: 'A', price: 1),
      );
      expect(
        store.query<Product>(ProductDescriptor.instance),
        isA<ZfaQuery<Product>>(),
      );
      final doc = store.document<Product>(ProductDescriptor.instance, 'p1');
      expect(doc, isA<ZfaDocument<Product>>());
      expect(doc.value, const Product(id: 'p1', name: 'A', price: 1));
    });

    test('registry is exposed', () {
      final store = newStore();
      expect(store.registry.contains('Product'), isTrue);
    });

    test(
      'two descriptors sharing a typeName but keying on different fields do not collide',
      () {
        final store = ZfaStore(
          registry: ZfaTypeRegistry(<ZorphyEntityDescriptor>[
            ProductDescriptor.instance,
            ProductByNameDescriptor.instance,
          ]),
        );
        // Same typeName ('Product'); ProductDescriptor keys on `id`,
        // ProductByNameDescriptor keys on `name`. The `id` of one equals the
        // `name` of the other, so a typeName-only bucket would collide.
        store.upsert<Product>(
          ProductDescriptor.instance,
          const Product(id: 'shared', name: 'A', price: 1),
        );
        store.upsert<Product>(
          ProductByNameDescriptor.instance,
          const Product(id: 'B', name: 'shared', price: 2),
        );

        // Each descriptor resolves its own entity under the shared key.
        expect(
          store.read<Product>(ProductDescriptor.instance, 'shared'),
          const Product(id: 'shared', name: 'A', price: 1),
        );
        expect(
          store.read<Product>(ProductByNameDescriptor.instance, 'shared'),
          const Product(id: 'B', name: 'shared', price: 2),
        );

        // readAll aggregates every bucket of the shared typeName.
        expect(
          store.readAll<Product>(ProductDescriptor.instance),
          hasLength(2),
        );

        // delete only removes from the addressed descriptor's bucket.
        expect(
          store.delete<Product>(ProductDescriptor.instance, 'shared'),
          isTrue,
        );
        expect(
          store.read<Product>(ProductDescriptor.instance, 'shared'),
          isNull,
        );
        expect(
          store.read<Product>(ProductByNameDescriptor.instance, 'shared'),
          const Product(id: 'B', name: 'shared', price: 2),
        );
      },
    );

    test(
      'readAll aggregates every bucket of the type and skips other types',
      () {
        final store = ZfaStore(
          registry: ZfaTypeRegistry(<ZorphyEntityDescriptor>[
            ProductDescriptor.instance,
            ProductByNameDescriptor.instance,
            GadgetDescriptor.instance,
          ]),
        );
        store.upsert<Product>(
          ProductDescriptor.instance,
          const Product(id: 'p1', name: 'A', price: 1),
        );
        store.upsert<Product>(
          ProductByNameDescriptor.instance,
          const Product(id: 'p2', name: 'B', price: 2),
        );
        store.upsert<Gadget>(
          GadgetDescriptor.instance,
          const Gadget(id: 'g1', label: 'G'),
        );

        // Both Product buckets are aggregated; the Gadget bucket is skipped.
        final products = store.readAll<Product>(ProductDescriptor.instance);
        expect(products, hasLength(2));
        expect(
          products,
          containsAll(<Product>[
            const Product(id: 'p1', name: 'A', price: 1),
            const Product(id: 'p2', name: 'B', price: 2),
          ]),
        );
        expect(store.readAll<Gadget>(GadgetDescriptor.instance), <Gadget>[
          const Gadget(id: 'g1', label: 'G'),
        ]);
      },
    );

    test('revision increments on every mutation', () {
      final store = newStore();
      expect(store.revision, 0);
      store.upsert<Product>(
        ProductDescriptor.instance,
        const Product(id: 'p1', name: 'A', price: 1),
      );
      expect(store.revision, 1);
      store.upsert<Product>(
        ProductDescriptor.instance,
        const Product(id: 'p1', name: 'B', price: 2),
      );
      expect(store.revision, 2);
      store.delete<Product>(ProductDescriptor.instance, 'p1');
      expect(store.revision, 3);
    });
  });
}
