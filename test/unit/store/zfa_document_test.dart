import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zorphy_annotation/zorphy_annotation.dart';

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
  });
}
