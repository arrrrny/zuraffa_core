import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zorphy_annotation/zorphy_annotation.dart';

import 'fixtures.dart';
import 'indexed_fixtures.dart';

/// The windowing / aggregate surface of [ZfaQuery] (issue 237): limit, offset,
/// keyset `after`, the appended principal-key tiebreaker, first/count/exists and
/// their watches, plus the bounded top-k path.
void main() {
  final owner = Object();

  ZfaStore newStore() => ZfaStore(
    registry: ZfaTypeRegistry(<ZorphyEntityDescriptor>[
      ProductDescriptor.instance,
      GadgetDescriptor.instance,
    ]),
    owner: owner,
  );

  Product product(String id, {String name = 'A', double price = 1}) =>
      Product(id: id, name: name, price: price);

  ZfaQuery<Product> query(ZfaStore store) =>
      store.query<Product>(ProductDescriptor.instance);

  /// A [ZfaQuery] over one type, seeded with [products] in order.
  ZfaQuery<Product> seeded(ZfaStore store, List<Product> products) {
    for (final entity in products) {
      store.upsert<Product>(ProductDescriptor.instance, entity);
    }
    return query(store);
  }

  /// A price field whose getter counts every read, for the bounded-work
  /// assertions (a sort reads it; a count or a window that never sorts does
  /// not).
  ZorphyField<Product, double> countingPrice(void Function() onRead) =>
      ZorphyField<Product, double>(
        name: 'price',
        jsonKey: 'price',
        pointer: '/price',
        get: (entity) {
          onRead();
          return entity.price;
        },
        set: (entity, value) => entity.copyWith(price: value),
      );

  group('windowing', () {
    test('limit bounds the result', () {
      final store = newStore();
      final base = seeded(store, [product('p1'), product('p2'), product('p3')]);
      expect(base.limit(2).all().map((p) => p.id), <String>['p1', 'p2']);
    });

    test('limit(0) is an empty window in every shape', () {
      final store = newStore();
      final base = seeded(store, [product('p1'), product('p2')]);
      final empty = base.limit(0);
      expect(empty.all(), isEmpty);
      expect(empty.allScoped(), isEmpty);
      expect(empty.watched(), isEmpty);
      expect(empty.count(), 0);
      expect(empty.exists(), isFalse);
      expect(empty.firstOrNull(), isNull);
      expect(
        empty.orderBy(ProductFields.price.asc()).all(),
        isEmpty,
        reason: 'the ordered path returns before touching the heap',
      );
      expect(
        () => empty.all().add(product('p9')),
        throwsUnsupportedError,
        reason: 'an empty window is still an unmodifiable list',
      );
    });

    test('offset skips the first matches', () {
      final store = newStore();
      final base = seeded(store, [product('p1'), product('p2'), product('p3')]);
      expect(base.offset(1).all().map((p) => p.id), <String>['p2', 'p3']);
    });

    test('limit and offset compose', () {
      final store = newStore();
      final base = seeded(store, [
        product('p1'),
        product('p2'),
        product('p3'),
        product('p4'),
      ]);
      expect(base.offset(1).limit(2).all().map((p) => p.id), <String>[
        'p2',
        'p3',
      ]);
    });

    test('an offset past the end is empty', () {
      final store = newStore();
      final base = seeded(store, [product('p1')]);
      final past = base.offset(5);
      expect(past.all(), isEmpty);
      expect(past.count(), 0);
      expect(past.exists(), isFalse);
      expect(past.firstOrNull(), isNull);
    });

    test('a negative limit or offset is an argument error', () {
      final store = newStore();
      final base = query(store);
      expect(
        () => base.limit(-1),
        throwsA(isA<ArgumentError>().having((e) => e.name, 'name', 'limit')),
      );
      expect(
        () => base.offset(-1),
        throwsA(isA<ArgumentError>().having((e) => e.name, 'name', 'offset')),
      );
      // Zero is a legal window, so the bound is strict.
      expect(() => base.limit(0), returnsNormally);
      expect(() => base.offset(0), returnsNormally);
    });

    test('a limited stream stops after its window', () {
      final store = newStore();
      for (var i = 0; i < 100000; i++) {
        store.upsert<Product>(
          ProductDescriptor.instance,
          product('p$i', price: i.toDouble()),
        );
      }
      var evaluations = 0;
      final counting = countingPrice(() => evaluations++);
      final page = query(store)
          .where(counting.greaterThanOrEqual(0))
          .limit(50)
          .all();
      expect(page, hasLength(50));
      expect(
        evaluations,
        50,
        reason: 'the stream stops as soon as the window is full',
      );
    });

    test('a limited query with no order returns the store order', () {
      final store = newStore();
      final base = seeded(store, [
        product('p1', price: 3),
        product('p2', price: 1),
        product('p3', price: 2),
      ]);
      expect(base.limit(2).all().map((p) => p.id), <String>['p1', 'p2']);
    });

    test('the builders carry the window forward', () {
      final store = newStore();
      final base = seeded(store, [
        product('p1', price: 3),
        product('p2', price: 1),
        product('p3', price: 2),
      ]);
      final window = base.offset(1).limit(1);
      // where / orderBy / limit / offset / after each rebuild the query and
      // must not drop the window already set.
      expect(
        window.where(ProductFields.price.greaterThan(0)).all(),
        hasLength(1),
      );
      expect(
        window.orderBy(ProductFields.price.asc()).all().map((p) => p.id),
        <String>['p3'],
      );
      expect(window.limit(2).all(), hasLength(2));
      expect(window.offset(2).all().map((p) => p.id), <String>['p3']);

      final cursor = base.orderBy(ProductFields.price.asc()).all().first;
      expect(window.after(cursor).all(), isEmpty);
    });

    test('allScoped and watched apply the window too', () {
      final store = newStore();
      final base = seeded(store, [product('p1'), product('p2')]);
      expect(base.limit(1).allScoped(), hasLength(1));
      expect(base.limit(1).watched(), hasLength(1));
    });
  });

  group('keyset cursor', () {
    test('after excludes the cursor row and everything before it', () {
      final store = newStore();
      final base = seeded(store, [
        product('p1', price: 1),
        product('p2', price: 2),
        product('p3', price: 3),
      ]);
      final ordered = base.orderBy(ProductFields.price.asc());
      final cursor = ordered.all()[1];
      expect(ordered.after(cursor).all().map((p) => p.id), <String>[
        'p3',
      ], reason: 'strictly after: the cursor itself is not repeated');
    });

    test('consecutive pages cover every row exactly once', () {
      final store = newStore();
      final base = seeded(store, [
        for (var i = 0; i < 10; i++) product('p$i', price: i.toDouble()),
      ]);
      final ordered = base.orderBy(ProductFields.price.asc()).limit(3);
      final seen = <String>[];
      List<Product> page = ordered.all();
      var pages = 0;
      while (page.isNotEmpty) {
        // A cursor that does not advance would loop forever; bound the walk so
        // the failure is an assertion, not a hang.
        expect(pages++, lessThan(10), reason: 'the cursor must advance');
        seen.addAll(page.map((p) => p.id));
        page = ordered.after(page.last).all();
      }
      expect(seen.toSet(), hasLength(10));
      expect(seen, hasLength(10), reason: 'no page overlaps another');
    });

    test('an upsert between pages does not shift the window', () {
      final store = newStore();
      final base = seeded(store, [
        for (var i = 0; i < 6; i++) product('p$i', price: (i * 10).toDouble()),
      ]);
      final first = base.orderBy(ProductFields.price.asc()).limit(2).all();
      final cursor = first.last;

      // A row BEFORE the cursor (offset pagination would shift it) and one
      // after it: the second page must be exactly the rows after the cursor.
      store.upsert<Product>(
        ProductDescriptor.instance,
        product('early', price: -1),
      );
      store.upsert<Product>(
        ProductDescriptor.instance,
        product('late', price: 999),
      );

      final page = base
          .orderBy(ProductFields.price.asc())
          .after(cursor)
          .limit(2)
          .all();
      expect(page.map((p) => p.id), <String>['p2', 'p3']);
      expect(page.map((p) => p.id), isNot(contains('early')));
    });

    test('after with no sort resumes in principal-key order', () {
      final store = newStore();
      final base = seeded(store, [product('p1'), product('p2'), product('p3')]);
      expect(base.after(product('p2')).all().map((p) => p.id), <String>['p3']);
    });

    test('after composes with a filter', () {
      final store = newStore();
      final base = seeded(store, [
        product('p1', price: 1),
        product('p2', price: 2),
        product('p3', price: 3),
        product('p4', price: 4),
      ]);
      final filtered = base
          .where(ProductFields.price.greaterThan(1))
          .orderBy(ProductFields.price.asc())
          .after(product('p2', price: 2));
      expect(filtered.all().map((p) => p.id), <String>['p3', 'p4']);
    });
  });

  group('total order', () {
    test('an ordered query appends the principal key', () {
      final store = newStore();
      final base = seeded(store, [product('p1')]);
      expect(base.orderBy(ProductFields.price.asc()).sortKeys, <String>[
        '/price',
        '/id',
      ]);
      expect(base.after(product('p1')).limit(1).sortKeys, <String>[
        '/id',
      ], reason: 'a keyset window needs a total order too');
    });

    test('an already sorted principal key is not appended twice', () {
      final store = newStore();
      final base = seeded(store, [product('p1')]);
      expect(base.orderBy(ProductFields.id.asc()).sortKeys, <String>['/id']);
    });

    test('an unordered stream applies no sort', () {
      final store = newStore();
      final base = seeded(store, [product('p1')]);
      expect(base.limit(1).sortKeys, isEmpty);
    });

    test('sortKeys is unmodifiable', () {
      final store = newStore();
      final base = seeded(store, [product('p1')]);
      expect(
        () => base.orderBy(ProductFields.price.asc()).sortKeys.add('/x'),
        throwsUnsupportedError,
      );
    });

    test('the appended key breaks ties between equal sort values', () {
      final store = newStore();
      final base = seeded(store, [
        product('b', price: 1),
        product('a', price: 1),
      ]);
      // The canonical principal-key text orders a before b.
      expect(
        base.orderBy(ProductFields.price.asc()).limit(1).all().single.id,
        'a',
      );
      expect(
        base
            .orderBy(ProductFields.price.asc())
            .after(product('a'))
            .limit(1)
            .all()
            .single
            .id,
        'b',
      );
    });

    test('the last orderBy is primary and the first breaks ties', () {
      final store = newStore();
      final base = seeded(store, [
        product('p1', name: 'c', price: 1),
        product('p2', name: 'a', price: 1),
        product('p3', name: 'b', price: 2),
      ]);
      expect(
        base
            .orderBy(ProductFields.price.asc())
            .orderBy(ProductFields.name.asc())
            .all()
            .map((p) => p.id),
        <String>['p2', 'p3', 'p1'],
        reason: 'name is primary, price never decides',
      );
      expect(
        base
            .orderBy(ProductFields.name.asc())
            .orderBy(ProductFields.price.asc())
            .all()
            .map((p) => p.id),
        <String>['p2', 'p1', 'p3'],
        reason: 'price is primary, the earlier name sort breaks its ties',
      );
    });
  });

  group('aggregates', () {
    test('firstOrNull returns the first in the effective order', () {
      final store = newStore();
      final base = seeded(store, [
        product('p1', price: 3),
        product('p2', price: 1),
        product('p3', price: 2),
      ]);
      expect(base.orderBy(ProductFields.price.desc()).firstOrNull()?.id, 'p1');
      expect(base.firstOrNull()?.id, 'p1');
    });

    test('firstOrNull honours offset', () {
      final store = newStore();
      final base = seeded(store, [
        product('p1', price: 1),
        product('p2', price: 2),
        product('p3', price: 3),
      ]);
      expect(
        base.orderBy(ProductFields.price.asc()).offset(1).firstOrNull()?.id,
        'p2',
      );
      expect(
        base.orderBy(ProductFields.price.asc()).offset(9).firstOrNull(),
        isNull,
      );
      // offset == the number of ordered rows: still empty, not an index past
      // the end.
      expect(
        base.orderBy(ProductFields.price.asc()).offset(3).firstOrNull(),
        isNull,
      );
    });

    test('firstOrNull streams and stops at the first match', () {
      final store = newStore();
      final base = seeded(store, [
        product('p1', price: 1),
        product('p2', price: 2),
      ]);
      var evaluations = 0;
      final counting = countingPrice(() => evaluations++);
      expect(base.where(counting.greaterThan(0)).firstOrNull()?.id, 'p1');
      expect(evaluations, 1);
    });

    test('count counts matches after the filter and the cursor', () {
      final store = newStore();
      final base = seeded(store, [
        product('p1', price: 1),
        product('p2', price: 2),
        product('p3', price: 3),
      ]);
      expect(base.count(), 3);
      expect(base.where(ProductFields.price.greaterThan(1)).count(), 2);
      expect(
        base
            .orderBy(ProductFields.price.asc())
            .after(product('p2', price: 2))
            .count(),
        1,
      );
    });

    test('count honours offset and limit', () {
      final store = newStore();
      final base = seeded(store, [product('p1'), product('p2'), product('p3')]);
      expect(base.offset(1).limit(1).count(), 1);
      expect(base.offset(1).limit(5).count(), 2);
      expect(base.offset(1).count(), 2);
      expect(base.offset(9).count(), 0);
    });

    test('exists short-circuits at the first match', () {
      final store = newStore();
      final base = seeded(store, [
        product('p1', price: 1),
        product('p2', price: 2),
      ]);
      var evaluations = 0;
      final counting = countingPrice(() => evaluations++);
      expect(base.where(counting.greaterThan(0)).exists(), isTrue);
      expect(evaluations, 1);
      expect(base.where(ProductFields.price.lessThan(0)).exists(), isFalse);
    });

    test('exists honours offset, limit and the cursor', () {
      final store = newStore();
      final base = seeded(store, [
        product('p1', price: 1),
        product('p2', price: 2),
        product('p3', price: 3),
      ]);
      expect(base.offset(2).exists(), isTrue);
      expect(base.offset(3).exists(), isFalse);
      expect(base.limit(0).exists(), isFalse);
      expect(
        base
            .orderBy(ProductFields.price.asc())
            .after(product('p3', price: 3))
            .exists(),
        isFalse,
      );
    });

    test('count and exists never invoke a sort', () {
      final store = newStore();
      final base = seeded(store, [
        product('p1', price: 3),
        product('p2', price: 1),
      ]);
      var reads = 0;
      final counting = countingPrice(() => reads++);
      final ordered = base.orderBy(counting.desc());
      expect(ordered.count(), 2);
      expect(ordered.exists(), isTrue);
      expect(reads, 0, reason: 'aggregates never build an ordered result');
    });

    test('count and exists subscribe the reading node', () {
      final store = newStore();
      final base = seeded(store, [product('p1')]);
      var runs = 0;
      ZfaEffect(owner, () {
        base.count();
        base.exists();
        runs++;
      });
      expect(runs, 1);
      store.upsert<Product>(ProductDescriptor.instance, product('p2'));
      expect(runs, 2);
      store.upsert<Gadget>(
        GadgetDescriptor.instance,
        Gadget(id: 'g', label: 'g'),
      );
      expect(runs, 3, reason: 'the plain aggregates keep the store-wide scope');
    });
  });

  group('top-k', () {
    test('orderBy(price.desc()).limit(k) returns the k extremes', () {
      final store = newStore();
      final base = seeded(store, [
        for (var i = 0; i < 200; i++) product('p$i', price: i.toDouble()),
      ]);
      final top = base
          .orderBy(ProductFields.price.desc())
          .limit(10)
          .all()
          .map((p) => p.price)
          .toList();
      expect(top, hasLength(10));
      expect(top.first, 199.0);
      expect(top.last, 190.0);
    });

    test('a top-k never sorts the whole candidate set', () {
      final store = newStore();
      const n = 5000;
      for (var i = 0; i < n; i++) {
        store.upsert<Product>(
          ProductDescriptor.instance,
          product('p$i', price: i.toDouble()),
        );
      }
      var reads = 0;
      final counting = countingPrice(() => reads++);
      final top = query(store).orderBy(counting.desc()).limit(10).all();
      expect(top, hasLength(10));
      final topReads = reads;

      // The same comparison set, fully sorted: the bound is not a constant
      // tuned to the implementation, it is "less than the full sort".
      reads = 0;
      query(store).orderBy(counting.desc()).all();
      final fullReads = reads;
      expect(
        topReads,
        lessThan(fullReads),
        reason: 'top-k does O(n log k) work, a full sort O(n log n)',
      );
    });

    test('a top-k honours offset', () {
      final store = newStore();
      final base = seeded(store, [
        for (var i = 0; i < 10; i++) product('p$i', price: i.toDouble()),
      ]);
      final page = base
          .orderBy(ProductFields.price.asc())
          .offset(2)
          .limit(3)
          .all()
          .map((p) => p.price)
          .toList();
      expect(page, <double>[2, 3, 4]);
    });

    test(
      'a top-k keeps two rows whose principal keys render the same text',
      () {
        final store = ZfaStore(
          registry: ZfaTypeRegistry(<ZorphyEntityDescriptor>[
            ProductDescriptor.instance,
            ProductByNameDescriptor.instance,
          ]),
          owner: owner,
        );
        // One typeName, two buckets keyed on different fields: under
        // ProductDescriptor both rows render the principal-key text `s"x"`.
        // The sort ties too, so a bare ordered set would drop the second row.
        store.upsert<Product>(
          ProductDescriptor.instance,
          product('x', name: 'a', price: 7),
        );
        store.upsert<Product>(
          ProductByNameDescriptor.instance,
          product('x', name: 'b', price: 7),
        );
        final page = store
            .query<Product>(ProductDescriptor.instance)
            .orderBy(ProductFields.price.asc())
            .limit(2)
            .all();
        expect(page.map((p) => p.name), <String>['a', 'b']);
      },
    );

    test('a top-k with an index plan still orders', () {
      final descriptor = IndexedProductDescriptor(<ZfaStoreIndex<Product>>[
        zfaStoreIndex<Product>(
          fields: <ZorphyField<Product, Object?>>[ProductFields.name.asObject],
        ),
      ]);
      final store = ZfaStore(
        registry: ZfaTypeRegistry(<ZorphyEntityDescriptor>[descriptor]),
        owner: owner,
      );
      for (var i = 0; i < 6; i++) {
        store.upsert<Product>(
          descriptor,
          product('p$i', name: i.isEven ? 'even' : 'odd', price: i.toDouble()),
        );
      }
      final page = store
          .query<Product>(descriptor)
          .where(ProductFields.name.equals('even'))
          .orderBy(ProductFields.price.desc())
          .limit(2)
          .all();
      expect(page.map((p) => p.price), <double>[4, 2]);
    });
  });

  group('watches', () {
    test('watchValue reads now and tracks in the effect', () {
      final store = newStore();
      final signal = ZfaSignal<int>(owner, 1);
      final watch = store.watchValue<int>(
        () => signal.value,
        () => signal.value,
      );
      expect(watch.value, 1);
      signal.value = 2;
      expect(watch.value, 2);
    });

    test(
      'watchValue reads untracked, so the minting node is not subscribed',
      () {
        final store = newStore();
        seeded(store, [product('p1')]);
        var runs = 0;
        final computed = ZfaComputed<int>(owner, () {
          runs++;
          final watch = store.watchValue<int>(() => store.revision, () => 0);
          watch.dispose();
          return runs;
        });
        expect(computed.value, 1);
        store.upsert<Product>(ProductDescriptor.instance, product('p2'));
        expect(computed.value, 1);
        expect(
          runs,
          1,
          reason: 'the initial read must not subscribe the computed',
        );
      },
    );

    test('watchCount tracks the count and never sorts', () {
      final store = newStore();
      final base = seeded(store, [
        product('p1', price: 3),
        product('p2', price: 1),
      ]);
      var reads = 0;
      final counting = countingPrice(() => reads++);
      final watch = base.orderBy(counting.desc()).watchCount();
      expect(watch.value, 2);
      store.upsert<Product>(ProductDescriptor.instance, product('p3'));
      expect(watch.value, 3);
      store.delete<Product>(ProductDescriptor.instance, 'p1');
      expect(watch.value, 2);
      expect(reads, 0);
    });

    test('watchCount is scoped to its type', () {
      final store = newStore();
      final base = seeded(store, [product('p1')]);
      final watch = base.watchCount();
      var evaluations = 0;
      ZfaEffect(owner, () {
        watch.value;
        evaluations++;
      });
      expect(evaluations, 1);
      store.upsert<Gadget>(
        GadgetDescriptor.instance,
        Gadget(id: 'g', label: 'g'),
      );
      expect(evaluations, 1, reason: 'another type does not notify a scan');
      store.upsert<Product>(ProductDescriptor.instance, product('p2'));
      expect(evaluations, 2);
    });

    test('watchFirst tracks the first in order', () {
      final store = newStore();
      final base = seeded(store, [
        product('p1', price: 2),
        product('p2', price: 1),
      ]);
      final watch = base.orderBy(ProductFields.price.asc()).watchFirst();
      expect(watch.value?.id, 'p2');
      store.upsert<Product>(
        ProductDescriptor.instance,
        product('p0', price: 0),
      );
      expect(watch.value?.id, 'p0');
    });

    test('watchExists tracks existence', () {
      final store = newStore();
      final base = seeded(store, [product('p1', price: 2)]);
      final watch = base.where(ProductFields.price.lessThan(0)).watchExists();
      expect(watch.value, isFalse);
      store.upsert<Product>(
        ProductDescriptor.instance,
        product('p2', price: -1),
      );
      expect(watch.value, isTrue);
    });

    test('a disposed watch stops tracking', () {
      final store = newStore();
      final base = seeded(store, [product('p1')]);
      final watch = base.watchCount();
      expect(watch.value, 1);
      watch.dispose();
      expect(watch.isDisposed, isTrue);
      store.upsert<Product>(ProductDescriptor.instance, product('p2'));
      expect(watch.value, 1);
    });

    test('a watch on a disposed store is refused', () {
      final store = newStore();
      final base = seeded(store, [product('p1')]);
      store.dispose();
      expect(() => store.watchValue<int>(() => 0, () => 0), throwsStateError);
      expect(() => base.watchCount(), throwsStateError);
    });
  });
}
