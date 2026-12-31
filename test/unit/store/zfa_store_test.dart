import 'dart:async';

import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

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

    test(
      'an empty patch is a no-op: same entity, no revision bump, no notify',
      () {
        final store = newStore();
        store.upsert<Product>(
          ProductDescriptor.instance,
          const Product(id: 'p1', name: 'A', price: 1),
        );
        var calls = 0;
        store.onChange(() => calls++);
        final revision = store.revision;

        final next = store.patch<Product>(
          ProductDescriptor.instance,
          'p1',
          const ProductPatch(<String, Object?>{}),
        );

        expect(next, const Product(id: 'p1', name: 'A', price: 1));
        expect(store.revision, revision, reason: 'zorphy W4: no revision bump');
        expect(calls, 0, reason: 'nothing changed, so nothing is notified');
      },
    );

    test('an empty patch on an absent key still reads as null', () {
      final store = newStore();
      store.upsert<Product>(
        ProductDescriptor.instance,
        const Product(id: 'p1', name: 'A', price: 1),
      );
      expect(
        store.patch<Product>(
          ProductDescriptor.instance,
          'nope',
          const ProductPatch(<String, Object?>{}),
        ),
        isNull,
      );
    });

    test(
      'an empty patch inside a batch reports applied 0 and never notifies',
      () {
        final store = newStore();
        store.upsert<Product>(
          ProductDescriptor.instance,
          const Product(id: 'p1', name: 'A', price: 1),
        );
        var calls = 0;
        store.onChange(() => calls++);
        final revision = store.revision;

        final mutation = store.batch((batch) {
          final next = batch.patch<Product>(
            ProductDescriptor.instance,
            'p1',
            const ProductPatch(<String, Object?>{}),
          );
          expect(next, const Product(id: 'p1', name: 'A', price: 1));
        });

        expect(mutation.applied, 0);
        expect(mutation.revision, revision);
        expect(store.revision, revision);
        expect(calls, 0);
      },
    );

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

    test('two descriptors sharing a typeName but keying on different fields do not collide', () {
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
      expect(store.readAll<Product>(ProductDescriptor.instance), hasLength(2));

      // delete only removes from the addressed descriptor's bucket.
      expect(
        store.delete<Product>(ProductDescriptor.instance, 'shared'),
        isTrue,
      );
      expect(store.read<Product>(ProductDescriptor.instance, 'shared'), isNull);
      expect(
        store.read<Product>(ProductByNameDescriptor.instance, 'shared'),
        const Product(id: 'B', name: 'shared', price: 2),
      );
    });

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

  group('ZfaStore.onChange', () {
    test('a listener runs after every mutation', () {
      final store = newStore();
      var calls = 0;
      store.onChange(() => calls++);
      expect(calls, 0);
      store.upsert<Product>(
        ProductDescriptor.instance,
        const Product(id: 'p1', name: 'A', price: 1),
      );
      expect(calls, 1);
      store.patch<Product>(
        ProductDescriptor.instance,
        'p1',
        const ProductPatch(<String, Object?>{'name': 'B'}),
      );
      expect(calls, 2);
      store.delete<Product>(ProductDescriptor.instance, 'p1');
      expect(calls, 3);
      // A no-op delete does not bump the revision, so it does not notify.
      store.delete<Product>(ProductDescriptor.instance, 'p1');
      expect(calls, 3);
    });

    test('the returned remover detaches the listener, idempotently', () {
      final store = newStore();
      var calls = 0;
      final remove = store.onChange(() => calls++);
      store.upsert<Product>(
        ProductDescriptor.instance,
        const Product(id: 'p1', name: 'A', price: 1),
      );
      expect(calls, 1);
      remove();
      remove();
      store.upsert<Product>(
        ProductDescriptor.instance,
        const Product(id: 'p2', name: 'B', price: 2),
      );
      expect(calls, 1);
    });

    test('listeners run in registration order', () {
      final store = newStore();
      final order = <String>[];
      store.onChange(() => order.add('first'));
      store.onChange(() => order.add('second'));
      store.upsert<Product>(
        ProductDescriptor.instance,
        const Product(id: 'p1', name: 'A', price: 1),
      );
      expect(order, <String>['first', 'second']);
    });

    test('a listener may remove itself during dispatch', () {
      final store = newStore();
      var calls = 0;
      late void Function() remove;
      remove = store.onChange(() {
        calls++;
        remove();
      });
      store.upsert<Product>(
        ProductDescriptor.instance,
        const Product(id: 'p1', name: 'A', price: 1),
      );
      store.upsert<Product>(
        ProductDescriptor.instance,
        const Product(id: 'p2', name: 'B', price: 2),
      );
      expect(calls, 1);
    });

    test('removing another listener mid-dispatch does not affect this run', () {
      final store = newStore();
      final called = <String>[];
      late void Function() removeSecond;
      store.onChange(() {
        called.add('first');
        removeSecond();
      });
      removeSecond = store.onChange(() => called.add('second'));
      store.upsert<Product>(
        ProductDescriptor.instance,
        const Product(id: 'p1', name: 'A', price: 1),
      );
      // The dispatch snapshot still runs `second` this time...
      expect(called, <String>['first', 'second']);
      // ...but it is gone for the next mutation.
      store.upsert<Product>(
        ProductDescriptor.instance,
        const Product(id: 'p2', name: 'B', price: 2),
      );
      expect(called, <String>['first', 'second', 'first']);
    });

    test('a throwing listener is reported and does not abort dispatch', () {
      final store = newStore();
      final called = <String>[];
      final errors = <Object>[];
      store.onChange(() {
        called.add('first');
        throw StateError('listener boom');
      });
      store.onChange(() => called.add('second'));

      runZonedGuarded(() {
        store.upsert<Product>(
          ProductDescriptor.instance,
          const Product(id: 'p1', name: 'A', price: 1),
        );
      }, (error, _) => errors.add(error));

      // Both listeners ran, the error surfaced through the zone, and the
      // mutation that already applied survived the throwing subscriber.
      expect(called, <String>['first', 'second']);
      expect(errors, <Object>[isA<StateError>()]);
      expect(
        store.read<Product>(ProductDescriptor.instance, 'p1'),
        const Product(id: 'p1', name: 'A', price: 1),
      );
    });
  });

  group('principal-key immutability on patch', () {
    test('a patch that moves the principal key is rejected with '
        'store.patch.key and leaves the store untouched', () {
      final store = newStore();
      store.upsert<Product>(
        ProductDescriptor.instance,
        const Product(id: 'p1', name: 'A', price: 1),
      );

      expect(
        () => store.patch<Product>(
          ProductDescriptor.instance,
          'p1',
          const ProductPatch(<String, Object?>{'id': 'p2'}),
        ),
        throwsA(
          isA<BoundaryViolationFailure>().having(
            (failure) => failure.code,
            'code',
            'store.patch.key',
          ),
        ),
      );

      // Atomic: the original row is unchanged and no duplicate exists under
      // the new key — a silent patch would leave the p1 row holding an entity
      // keyed p2 while a p2 row appeared on the next upsert.
      expect(
        store.read<Product>(ProductDescriptor.instance, 'p1'),
        const Product(id: 'p1', name: 'A', price: 1),
      );
      expect(store.read<Product>(ProductDescriptor.instance, 'p2'), isNull);
    });

    test('a patch that keeps the principal key still applies (negative '
        'control)', () {
      final store = newStore();
      store.upsert<Product>(
        ProductDescriptor.instance,
        const Product(id: 'p1', name: 'A', price: 1),
      );

      final next = store.patch<Product>(
        ProductDescriptor.instance,
        'p1',
        const ProductPatch(<String, Object?>{'name': 'B'}),
      );

      expect(next, const Product(id: 'p1', name: 'B', price: 1));
      expect(
        store.read<Product>(ProductDescriptor.instance, 'p1'),
        const Product(id: 'p1', name: 'B', price: 1),
      );
    });
  });
}
