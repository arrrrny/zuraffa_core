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
    store.upsert<Product>(
      ProductDescriptor.instance,
      const Product(id: 'p1', name: 'Apple', price: 3),
    );
    store.upsert<Product>(
      ProductDescriptor.instance,
      const Product(id: 'p2', name: 'Banana', price: 1),
    );
    store.upsert<Product>(
      ProductDescriptor.instance,
      const Product(id: 'p3', name: 'Cherry', price: 2),
    );
  });

  group('ZfaQuery', () {
    test('all returns every entity when unfiltered', () {
      final query = store.query<Product>(ProductDescriptor.instance);
      expect(query.all(), hasLength(3));
    });

    test('where filters by a typed predicate', () {
      final query = store
          .query<Product>(ProductDescriptor.instance)
          .where(ProductFields.price.lessThan(2));
      expect(query.all().map((p) => p.id), <String>['p2']);
    });

    test('a second where conjoins with the first', () {
      final query = store
          .query<Product>(ProductDescriptor.instance)
          .where(ProductFields.price.greaterThan(1))
          .where(ProductFields.price.lessThan(3));
      // The conjunction keeps only Cherry (2). A replacing `where` would drop
      // the first filter and answer Banana (1).
      expect(query.all().map((p) => p.id), <String>['p3']);
    });

    test('where with a predicate that matches nothing is empty', () {
      final query = store
          .query<Product>(ProductDescriptor.instance)
          .where(ProductFields.price.lessThan(0));
      expect(query.all(), isEmpty);
    });

    test('orderBy sorts ascending by a field', () {
      final query = store
          .query<Product>(ProductDescriptor.instance)
          .orderBy(ProductFields.price.asc());
      expect(query.all().map((p) => p.price), <double>[1, 2, 3]);
    });

    test('orderBy sorts descending by a field', () {
      final query = store
          .query<Product>(ProductDescriptor.instance)
          .orderBy(ProductFields.price.desc());
      expect(query.all().map((p) => p.price), <double>[3, 2, 1]);
    });

    test('where and orderBy compose', () {
      final query = store
          .query<Product>(ProductDescriptor.instance)
          .where(ProductFields.name.startsWith('C'))
          .orderBy(ProductFields.price.desc());
      expect(query.all().map((p) => p.id), <String>['p3']);
    });

    test('multiple orderBy calls apply in sequence', () {
      final query = store
          .query<Product>(ProductDescriptor.instance)
          .orderBy(ProductFields.price.desc())
          .orderBy(ProductFields.name.asc());
      // The last sort (name asc) is the primary ordering.
      expect(query.all().map((p) => p.name), <String>[
        'Apple',
        'Banana',
        'Cherry',
      ]);
    });

    test('all returns an unmodifiable list', () {
      final query = store.query<Product>(ProductDescriptor.instance);
      expect(
        () => query.all().add(const Product(id: 'x', name: 'X', price: 0)),
        throwsUnsupportedError,
      );
    });

    test('re-runs an effect when the store changes', () {
      final query = store
          .query<Product>(ProductDescriptor.instance)
          .where(ProductFields.price.lessThan(2));
      var runs = 0;
      ZfaEffect(owner, () {
        query.all();
        runs++;
      });
      expect(runs, 1);
      store.upsert<Product>(
        ProductDescriptor.instance,
        const Product(id: 'p4', name: 'Date', price: 1),
      );
      expect(runs, 2);
    });
  });
}
