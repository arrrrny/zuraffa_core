import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

import 'fixtures.dart';

void main() {
  late ZfaStore store;
  final owner = Object();

  setUp(() {
    store = ZfaStore(
      registry: ZfaTypeRegistry(<ZorphyEntityDescriptor>[
        ProductDescriptor.instance,
      ]),
      owner: owner,
    );
  });

  group('ZfaDocument', () {
    test('value is null before the entity exists and exists is false', () {
      final doc = store.document<Product>(ProductDescriptor.instance, 'p1');
      expect(doc.value, isNull);
      expect(doc.exists, isFalse);
    });

    test('exposes its key', () {
      final doc = store.document<Product>(ProductDescriptor.instance, 'p1');
      expect(doc.key, 'p1');
    });

    test('value reflects an upsert and exists becomes true', () {
      final doc = store.document<Product>(ProductDescriptor.instance, 'p1');
      store.upsert<Product>(
        ProductDescriptor.instance,
        const Product(id: 'p1', name: 'A', price: 1),
      );
      expect(doc.value, const Product(id: 'p1', name: 'A', price: 1));
      expect(doc.exists, isTrue);
    });

    test('patch mutates the underlying entity', () {
      store.upsert<Product>(
        ProductDescriptor.instance,
        const Product(id: 'p1', name: 'A', price: 1),
      );
      final doc = store.document<Product>(ProductDescriptor.instance, 'p1');
      doc.patch(const ProductPatch(<String, Object?>{'price': 5.0}));
      expect(doc.value, const Product(id: 'p1', name: 'A', price: 5));
    });

    test('update writes a new value through the store', () {
      final doc = store.document<Product>(ProductDescriptor.instance, 'p1');
      doc.update(const Product(id: 'p1', name: 'C', price: 3));
      expect(doc.value, const Product(id: 'p1', name: 'C', price: 3));
    });

    test('delete clears the document', () {
      store.upsert<Product>(
        ProductDescriptor.instance,
        const Product(id: 'p1', name: 'A', price: 1),
      );
      final doc = store.document<Product>(ProductDescriptor.instance, 'p1');
      doc.delete();
      expect(doc.value, isNull);
      expect(doc.exists, isFalse);
    });

    test('re-runs an effect when the entity changes', () {
      final doc = store.document<Product>(ProductDescriptor.instance, 'p1');
      var runs = 0;
      ZfaEffect(owner, () {
        doc.value;
        runs++;
      });
      expect(runs, 1);
      store.upsert<Product>(
        ProductDescriptor.instance,
        const Product(id: 'p1', name: 'A', price: 1),
      );
      expect(runs, 2);
    });

    test('value is key-scoped: a sibling key does not recompute it', () {
      store.upsert<Product>(
        ProductDescriptor.instance,
        const Product(id: 'p1', name: 'A', price: 1),
      );
      store.upsert<Product>(
        ProductDescriptor.instance,
        const Product(id: 'p2', name: 'B', price: 2),
      );
      final doc = store.document<Product>(ProductDescriptor.instance, 'p1');
      var recomputes = 0;
      ZfaEffect(owner, () {
        doc.value;
        recomputes++;
      });
      expect(recomputes, 1);

      store.patch<Product>(
        ProductDescriptor.instance,
        'p2',
        const ProductPatch(<String, Object?>{'price': 9.0}),
      );
      expect(recomputes, 1, reason: 'a sibling key must not recompute');

      doc.patch(const ProductPatch(<String, Object?>{'price': 3.0}));
      expect(recomputes, 2);
      expect(doc.value, const Product(id: 'p1', name: 'A', price: 3));
    });

    test('signal is the push view of the same key, minted once', () {
      final doc = store.document<Product>(ProductDescriptor.instance, 'p1');
      final signal = doc.signal;
      expect(signal.value, isNull);
      expect(doc.signal, same(signal));

      doc.update(const Product(id: 'p1', name: 'C', price: 3));
      expect(signal.value, const Product(id: 'p1', name: 'C', price: 3));

      store.upsert<Product>(
        ProductDescriptor.instance,
        const Product(id: 'p2', name: 'B', price: 2),
      );
      store.patch<Product>(
        ProductDescriptor.instance,
        'p2',
        const ProductPatch(<String, Object?>{'price': 9.0}),
      );
      expect(signal.value, const Product(id: 'p1', name: 'C', price: 3));

      doc.patch(const ProductPatch(<String, Object?>{'price': 4.0}));
      expect(signal.value, const Product(id: 'p1', name: 'C', price: 4));
      expect(doc.value, const Product(id: 'p1', name: 'C', price: 4));
    });
  });

  group('principal-key immutability on update', () {
    test('update with an entity keyed elsewhere throws store.patch.key and '
        'writes nothing', () {
      store.upsert<Product>(
        ProductDescriptor.instance,
        const Product(id: 'p1', name: 'A', price: 1),
      );
      final doc = store.document<Product>(ProductDescriptor.instance, 'p1');

      expect(
        () => doc.update(const Product(id: 'p2', name: 'B', price: 2)),
        throwsA(
          isA<BoundaryViolationFailure>().having(
            (failure) => failure.code,
            'code',
            'store.patch.key',
          ),
        ),
      );

      // The document still reads p1 and no p2 row was created: the old
      // behaviour upserted the foreign entity under its own key, leaving a
      // second entity behind.
      expect(doc.value, const Product(id: 'p1', name: 'A', price: 1));
      expect(store.read<Product>(ProductDescriptor.instance, 'p2'), isNull);
    });

    test('update with the same key still replaces the entity (negative '
        'control)', () {
      store.upsert<Product>(
        ProductDescriptor.instance,
        const Product(id: 'p1', name: 'A', price: 1),
      );
      final doc = store.document<Product>(ProductDescriptor.instance, 'p1');

      doc.update(const Product(id: 'p1', name: 'C', price: 3));

      expect(doc.value, const Product(id: 'p1', name: 'C', price: 3));
    });
  });
}
