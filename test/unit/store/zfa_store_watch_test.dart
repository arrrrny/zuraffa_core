import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

import 'fixtures.dart';
import 'indexed_fixtures.dart';

/// A live recompute counter: [count] is the number of times a reactive node
/// that a test handed to [track] was evaluated. The read runs inside a
/// [ZfaEffect], so every notification is drained eagerly — the count is never a
/// stale lazy read a test forgot to trigger.
final class _Evaluations {
  _Evaluations(this.count);

  int count;
}

void main() {
  final owner = Object();
  late ZfaStore store;

  ZfaStore newStore() => ZfaStore(
    registry: ZfaTypeRegistry(<ZorphyEntityDescriptor>[
      ProductDescriptor.instance,
      ProductByNameDescriptor.instance,
      GadgetDescriptor.instance,
    ]),
    owner: owner,
  );

  Product product(String id, {String name = 'A', double price = 1}) =>
      Product(id: id, name: name, price: price);

  Gadget gadget(String id) => Gadget(id: id, label: 'g$id');

  _Evaluations track(void Function() read) {
    final evaluations = _Evaluations(0);
    ZfaEffect(owner, () {
      read();
      evaluations.count++;
    });
    return evaluations;
  }

  setUp(() {
    store = newStore();
  });

  group('read — the store-wide subscription stays the default', () {
    test('a computed over read recomputes on ANY mutation', () {
      store.upsert<Product>(ProductDescriptor.instance, product('p1'));
      final evaluations = _Evaluations(0);
      final read = ZfaComputed<Product?>(owner, () {
        evaluations.count++;
        return store.read<Product>(ProductDescriptor.instance, 'p1');
      });
      ZfaEffect(owner, () => read.value);
      expect(evaluations.count, 1);

      // An unrelated type mutating still dirties the store-wide reader.
      store.upsert<Gadget>(GadgetDescriptor.instance, gadget('g1'));
      expect(evaluations.count, 2);
      expect(read.value, product('p1'));
    });

    test('a computed over readAll recomputes on ANY mutation', () {
      store.upsert<Product>(ProductDescriptor.instance, product('p1'));
      final evaluations = _Evaluations(0);
      final read = ZfaComputed<List<Product>>(owner, () {
        evaluations.count++;
        return store.readAll<Product>(ProductDescriptor.instance);
      });
      ZfaEffect(owner, () => read.value);
      expect(evaluations.count, 1);

      store.upsert<Gadget>(GadgetDescriptor.instance, gadget('g1'));
      expect(evaluations.count, 2);
    });
  });

  group('readScoped', () {
    test('answers the entity under the key', () {
      store.upsert<Product>(ProductDescriptor.instance, product('p1'));
      expect(
        store.readScoped<Product>(ProductDescriptor.instance, 'p1'),
        product('p1'),
      );
    });

    test('answers null for an absent key', () {
      expect(
        store.readScoped<Product>(ProductDescriptor.instance, 'p1'),
        isNull,
      );
    });

    test('a computed over readScoped recomputes ONLY for its own key', () {
      store.upsert<Product>(ProductDescriptor.instance, product('p1'));
      store.upsert<Product>(ProductDescriptor.instance, product('p2'));
      final evaluations = _Evaluations(0);
      final read = ZfaComputed<Product?>(owner, () {
        evaluations.count++;
        return store.readScoped<Product>(ProductDescriptor.instance, 'p1');
      });
      ZfaEffect(owner, () => read.value);
      expect(evaluations.count, 1);

      store.patch<Product>(
        ProductDescriptor.instance,
        'p2',
        const ProductPatch(<String, Object?>{'price': 9.0}),
      );
      expect(evaluations.count, 1, reason: 'another key must not recompute');

      store.upsert<Gadget>(GadgetDescriptor.instance, gadget('g1'));
      expect(evaluations.count, 1, reason: 'another type must not recompute');

      store.patch<Product>(
        ProductDescriptor.instance,
        'p1',
        const ProductPatch(<String, Object?>{'price': 7.0}),
      );
      expect(evaluations.count, 2);
    });

    test('two descriptors sharing a typeName key-scope independently', () {
      store.upsert<Product>(ProductDescriptor.instance, product('shared'));
      final evaluations = _Evaluations(0);
      final read = ZfaComputed<Product?>(owner, () {
        evaluations.count++;
        return store.readScoped<Product>(
          ProductByNameDescriptor.instance,
          'shared',
        );
      });
      ZfaEffect(owner, () => read.value);
      expect(evaluations.count, 1);

      // Same typeName, same key VALUE, different principal-key field: not this
      // descriptor's key, so its reader must not recompute.
      store.patch<Product>(
        ProductDescriptor.instance,
        'shared',
        const ProductPatch(<String, Object?>{'name': 'B'}),
      );
      expect(evaluations.count, 1);

      store.upsert<Product>(
        ProductByNameDescriptor.instance,
        product('x', name: 'shared'),
      );
      expect(evaluations.count, 2);
    });
  });

  group('readAllScoped', () {
    test('aggregates every bucket of the type and skips other types', () {
      store.upsert<Product>(ProductDescriptor.instance, product('p1'));
      store.upsert<Product>(
        ProductByNameDescriptor.instance,
        product('p2', name: 'B'),
      );
      store.upsert<Gadget>(GadgetDescriptor.instance, gadget('g1'));
      expect(
        store.readAllScoped<Product>(ProductDescriptor.instance),
        hasLength(2),
      );
    });

    test('a computed over readAllScoped recomputes ONLY for its own type', () {
      store.upsert<Product>(ProductDescriptor.instance, product('p1'));
      final evaluations = _Evaluations(0);
      final read = ZfaComputed<List<Product>>(owner, () {
        evaluations.count++;
        return store.readAllScoped<Product>(ProductDescriptor.instance);
      });
      ZfaEffect(owner, () => read.value);
      expect(evaluations.count, 1);

      store.upsert<Gadget>(GadgetDescriptor.instance, gadget('g1'));
      expect(evaluations.count, 1, reason: 'another type must not recompute');

      // A different bucket of the SAME typeName is still this type's change.
      store.upsert<Product>(
        ProductByNameDescriptor.instance,
        product('p2', name: 'B'),
      );
      expect(evaluations.count, 2);
    });
  });

  group('watchDocument', () {
    test('carries the current entity and tracks its own key only', () {
      store.upsert<Product>(ProductDescriptor.instance, product('p1'));
      final watched = store.watchDocument<Product>(
        ProductDescriptor.instance,
        'p1',
      );
      expect(watched.value, product('p1'));

      store.patch<Product>(
        ProductDescriptor.instance,
        'p1',
        const ProductPatch(<String, Object?>{'price': 4.0}),
      );
      expect(watched.value, product('p1', price: 4));

      store.patch<Product>(
        ProductDescriptor.instance,
        'p2',
        const ProductPatch(<String, Object?>{'price': 5.0}),
      );
      expect(watched.value, product('p1', price: 4));
    });

    test('starts null for an absent key and follows the first upsert', () {
      final watched = store.watchDocument<Product>(
        ProductDescriptor.instance,
        'p1',
      );
      expect(watched.value, isNull);
      store.upsert<Product>(ProductDescriptor.instance, product('p1'));
      expect(watched.value, product('p1'));
    });

    test(
      'a released watch stops following its key and holds its last value',
      () {
        store.upsert<Product>(ProductDescriptor.instance, product('p1'));
        final watched = store.watchDocument<Product>(
          ProductDescriptor.instance,
          'p1',
        );
        final evaluations = track(() => watched.value);
        expect(evaluations.count, 1);
        expect(watched.isDisposed, isFalse);

        watched.dispose();
        expect(watched.isDisposed, isTrue);
        expect(watched.value, product('p1'), reason: 'the last value is held');

        store.patch<Product>(
          ProductDescriptor.instance,
          'p1',
          const ProductPatch(<String, Object?>{'price': 4.0}),
        );
        expect(evaluations.count, 1, reason: 'a released watch never re-runs');
        expect(watched.dispose, returnsNormally, reason: 'idempotent');
      },
    );

    test('notifies its subscribers once per own-key mutation', () {
      store.upsert<Product>(ProductDescriptor.instance, product('p1'));
      final watched = store.watchDocument<Product>(
        ProductDescriptor.instance,
        'p1',
      );
      final evaluations = track(() => watched.value);
      expect(evaluations.count, 1);

      store.patch<Product>(
        ProductDescriptor.instance,
        'p1',
        const ProductPatch(<String, Object?>{'price': 2.0}),
      );
      expect(evaluations.count, 2);

      store.delete<Product>(ProductDescriptor.instance, 'p1');
      expect(evaluations.count, 3);
      expect(watched.value, isNull);
    });
  });

  group('watchAll', () {
    test('carries every entity of the type and tracks that type only', () {
      store.upsert<Product>(ProductDescriptor.instance, product('p1'));
      final watched = store.watchAll<Product>(ProductDescriptor.instance);
      expect(watched.value, <Product>[product('p1')]);

      store.upsert<Gadget>(GadgetDescriptor.instance, gadget('g1'));
      expect(watched.value, <Product>[product('p1')]);

      store.upsert<Product>(ProductDescriptor.instance, product('p2'));
      expect(watched.value, hasLength(2));
    });

    test('notifies its subscribers once per mutation of its own type', () {
      store.upsert<Product>(ProductDescriptor.instance, product('p1'));
      final watched = store.watchAll<Product>(ProductDescriptor.instance);
      final evaluations = track(() => watched.value);
      expect(evaluations.count, 1);

      store.upsert<Product>(ProductDescriptor.instance, product('p2'));
      expect(evaluations.count, 2);

      store.upsert<Gadget>(GadgetDescriptor.instance, gadget('g1'));
      store.upsert<Product>(ProductDescriptor.instance, product('p3'));
      store.upsert<Product>(ProductDescriptor.instance, product('p4'));
      store.upsert<Product>(ProductDescriptor.instance, product('p5'));
      expect(
        evaluations.count,
        5,
        reason:
            'one per Product write, plus the '
            'initial evaluation; the Gadget write adds nothing',
      );
    });
  });

  group('watchQuery', () {
    test('carries the filtered, ordered result of the query', () {
      store.upsert<Product>(
        ProductDescriptor.instance,
        product('p1', name: 'Apple', price: 3),
      );
      store.upsert<Product>(
        ProductDescriptor.instance,
        product('p2', name: 'Banana', price: 1),
      );
      final query = store
          .query<Product>(ProductDescriptor.instance)
          .where(ProductFields.price.lessThan(3))
          .orderBy(ProductFields.name.desc());
      final watched = store.watchQuery<Product>(query);
      expect(watched.value, <Product>[
        Product(id: 'p2', name: 'Banana', price: 1),
      ]);
    });

    test('re-evaluates membership and order across the filter boundary', () {
      store.upsert<Product>(
        ProductDescriptor.instance,
        product('p1', name: 'A', price: 5),
      );
      store.upsert<Product>(
        ProductDescriptor.instance,
        product('p2', name: 'B', price: 2),
      );
      final query = store
          .query<Product>(ProductDescriptor.instance)
          .where(ProductFields.price.lessThan(3))
          .orderBy(ProductFields.price.asc());
      final watched = store.watchQuery<Product>(query);
      expect(watched.value, <Product>[product('p2', name: 'B', price: 2)]);

      // p1 drops INTO the filter (5 -> 1) and takes the FIRST position: a
      // cached evaluated list would keep returning only p2 here.
      store.patch<Product>(
        ProductDescriptor.instance,
        'p1',
        const ProductPatch(<String, Object?>{'price': 1.0}),
      );
      expect(watched.value, <Product>[
        product('p1', name: 'A', price: 1),
        product('p2', name: 'B', price: 2),
      ]);

      // p2 leaves the filter (2 -> 7), so membership shrinks and the order
      // re-settles around the survivor.
      store.patch<Product>(
        ProductDescriptor.instance,
        'p2',
        const ProductPatch(<String, Object?>{'price': 7.0}),
      );
      expect(watched.value, <Product>[product('p1', name: 'A', price: 1)]);
    });

    test('recomputes ONLY on mutations of the query type', () {
      store.upsert<Product>(ProductDescriptor.instance, product('p1'));
      final watched = store.watchQuery<Product>(
        store.query<Product>(ProductDescriptor.instance),
      );
      final evaluations = track(() => watched.value);
      expect(evaluations.count, 1);

      store.upsert<Gadget>(GadgetDescriptor.instance, gadget('g1'));
      expect(evaluations.count, 1, reason: 'another type must not recompute');

      store.upsert<Product>(ProductDescriptor.instance, product('p2'));
      expect(evaluations.count, 2);
      expect(watched.value, hasLength(2));
    });
  });

  group('notification ordering — one drain per mutation', () {
    test('a throwing store-wide subscriber cannot skip a scoped tick', () {
      store.upsert<Product>(ProductDescriptor.instance, product('p1'));
      final watched = store.watchDocument<Product>(
        ProductDescriptor.instance,
        'p1',
      );
      var runs = 0;
      ZfaEffect(owner, () {
        runs++;
        store.read<Product>(ProductDescriptor.instance, 'p1');
        if (runs > 1) {
          throw StateError('the store-wide reader failed');
        }
      });

      expect(
        () => store.patch<Product>(
          ProductDescriptor.instance,
          'p1',
          const ProductPatch(<String, Object?>{'price': 6.0}),
        ),
        throwsStateError,
      );
      expect(
        watched.value,
        product('p1', price: 6),
        reason: 'the key tick landed before the effect that threw',
      );
    });

    test('a node reading a store-wide read AND a watch recomputes once', () {
      store.upsert<Product>(ProductDescriptor.instance, product('p1'));
      final watched = store.watchAll<Product>(ProductDescriptor.instance);
      final evaluations = track(() {
        store.read<Product>(ProductDescriptor.instance, 'p1');
        watched.value;
      });
      expect(evaluations.count, 1);

      store.upsert<Product>(
        ProductDescriptor.instance,
        product('p1', price: 9),
      );
      expect(
        evaluations.count,
        2,
        reason: 'both ticks land in one drain, so one recompute',
      );
    });
  });

  group('an effect that writes does not re-enter itself (#271)', () {
    test('a write-only effect does not re-run from its own revision bump', () {
      var runs = 0;
      ZfaEffect(owner, () {
        runs++;
        // Bounded: with the defect this re-enters until the guard trips.
        if (runs < 10) {
          store.upsert<Product>(ProductDescriptor.instance, product('p$runs'));
        }
      });
      expect(runs, 1, reason: 'its own write must not re-enter it');
      expect(store.revision, 1);
    });

    test('an effect that reads then writes does not re-enter itself', () {
      store.upsert<Product>(ProductDescriptor.instance, product('p1'));
      var runs = 0;
      ZfaEffect(owner, () {
        runs++;
        store.read<Product>(ProductDescriptor.instance, 'p1');
        // Bounded: with the defect the read subscribes and the write re-enters.
        if (runs < 10) {
          store.upsert<Product>(
            ProductDescriptor.instance,
            product('p1', price: runs.toDouble()),
          );
        }
      });
      expect(runs, 1, reason: 'a write from an effect must not re-enter it');
    });

    test('an effect still re-runs for another writer', () {
      var runs = 0;
      ZfaEffect(owner, () {
        runs++;
        store.read<Product>(ProductDescriptor.instance, 'p1');
      });
      expect(runs, 1);
      store.upsert<Product>(ProductDescriptor.instance, product('p1'));
      expect(runs, 2, reason: 'an external mutation still notifies');
    });

    test('an effect re-runs for a nested writer during its own turn', () {
      store.upsert<Product>(ProductDescriptor.instance, product('p1'));
      var runs = 0;
      var listenerRuns = 0;
      store.onChange(() {
        listenerRuns++;
        // Mutates once, from inside the dispatch of the effect's own write:
        // the effect must observe it, unlike its own bump.
        if (listenerRuns == 1) {
          store.upsert<Product>(
            ProductDescriptor.instance,
            product('p1', price: 2),
          );
        }
      });
      ZfaEffect(owner, () {
        runs++;
        store.read<Product>(ProductDescriptor.instance, 'p1');
        if (runs == 1) {
          store.upsert<Product>(
            ProductDescriptor.instance,
            product('p1', price: 1),
          );
        }
      });
      expect(runs, 2, reason: 'a nested writer is not the effect itself');
      expect(
        store.read<Product>(ProductDescriptor.instance, 'p1')?.price,
        2,
        reason: 'the effect observed the listener mutation',
      );
    });

    test('an effect that commits a batch does not re-enter or stay '
        'subscribed', () {
      var runs = 0;
      ZfaEffect(owner, () {
        runs++;
        // Bounded: with the defect this re-enters until the guard trips.
        if (runs < 10) {
          store.batch((batch) {
            batch.upsert<Product>(
              ProductDescriptor.instance,
              product('b$runs'),
            );
          });
        }
      });
      expect(runs, 1, reason: 'its own commit must not re-enter it');
      expect(store.revision, 1);
      store.upsert<Product>(ProductDescriptor.instance, product('external'));
      expect(
        runs,
        1,
        reason: 'a write-only effect is not subscribed by its commit',
      );
    });
  });

  group('batch', () {
    test('applies upsert, patch and delete and reports the mutation', () {
      store.upsert<Product>(ProductDescriptor.instance, product('p1'));
      final mutation = store.batch((batch) {
        batch.upsert<Product>(ProductDescriptor.instance, product('p2'));
        batch.patch<Product>(
          ProductDescriptor.instance,
          'p1',
          const ProductPatch(<String, Object?>{'price': 8.0}),
        );
        batch.delete<Product>(ProductDescriptor.instance, 'p2');
      });

      expect(mutation.applied, 3);
      expect(mutation.touchedKeys, 2);
      expect(mutation.touchedTypes, 1);
      expect(mutation.revision, 2, reason: 'one store-wide bump for the batch');
      expect(store.revision, 2);
      expect(
        store.read<Product>(ProductDescriptor.instance, 'p1'),
        product('p1', price: 8),
      );
      expect(store.read<Product>(ProductDescriptor.instance, 'p2'), isNull);
    });

    test('counts no application for a patch or delete that misses', () {
      final mutation = store.batch((batch) {
        expect(
          batch.patch<Product>(
            ProductDescriptor.instance,
            'absent',
            const ProductPatch(<String, Object?>{'price': 1.0}),
          ),
          isNull,
        );
        expect(
          batch.delete<Product>(ProductDescriptor.instance, 'absent'),
          isFalse,
        );
      });

      expect(mutation.applied, 0);
      expect(mutation.touchedKeys, 0);
      expect(mutation.touchedTypes, 0);
    });

    test('an empty batch bumps nothing', () {
      store.upsert<Product>(ProductDescriptor.instance, product('p1'));
      final before = store.revision;
      final mutation = store.batch((_) {});
      expect(mutation.revision, before);
      expect(store.revision, before);
      expect(mutation.applied, 0);
    });

    test('a watch is notified once per touched key, not once per write', () {
      store.upsert<Product>(ProductDescriptor.instance, product('p1'));
      store.upsert<Product>(ProductDescriptor.instance, product('p2'));
      final first = store.watchDocument<Product>(
        ProductDescriptor.instance,
        'p1',
      );
      final second = store.watchDocument<Product>(
        ProductDescriptor.instance,
        'p2',
      );
      final all = store.watchAll<Product>(ProductDescriptor.instance);
      final firstRuns = track(() => first.value);
      final secondRuns = track(() => second.value);
      final allRuns = track(() => all.value);

      store.batch((batch) {
        for (var i = 0; i < 500; i++) {
          batch.patch<Product>(
            ProductDescriptor.instance,
            'p1',
            ProductPatch(<String, Object?>{'price': i.toDouble()}),
          );
        }
        batch.patch<Product>(
          ProductDescriptor.instance,
          'p2',
          const ProductPatch(<String, Object?>{'price': 3.0}),
        );
      });

      expect(firstRuns.count, 2, reason: '500 writes, ONE notification');
      expect(secondRuns.count, 2);
      expect(allRuns.count, 2, reason: 'ONE type notification for the batch');
      expect(first.value, product('p1', price: 499));
      expect(store.revision, 3, reason: 'one store-wide bump for the batch');
    });

    test('a valid batch of 300 upserts notifies each type and the revision '
        'once', () {
      final all = store.watchAll<Product>(ProductDescriptor.instance);
      final allRuns = track(() => all.value);
      final one = store.watchDocument<Product>(
        ProductDescriptor.instance,
        'p0',
      );
      final oneRuns = track(() => one.value);
      expect(allRuns.count, 1);
      expect(oneRuns.count, 1);
      final revision = store.revision;

      final mutation = store.batch((batch) {
        for (var index = 0; index < 300; index++) {
          batch.upsert<Product>(ProductDescriptor.instance, product('p$index'));
        }
      });

      expect(mutation.applied, 300);
      expect(mutation.touchedKeys, 300);
      expect(mutation.touchedTypes, 1);
      expect(mutation.revision, revision + 1);
      expect(store.revision, revision + 1);
      expect(allRuns.count, 2, reason: 'ONE type notification for 300 writes');
      expect(oneRuns.count, 2, reason: 'ONE key notification for its write');
      expect(
        store.readAll<Product>(ProductDescriptor.instance),
        hasLength(300),
      );
    });

    test('a delete-only batch notifies the deleted key', () {
      store.upsert<Product>(ProductDescriptor.instance, product('p1'));
      final watched = store.watchDocument<Product>(
        ProductDescriptor.instance,
        'p1',
      );
      final runs = track(() => watched.value);
      expect(runs.count, 1);

      final mutation = store.batch((batch) {
        batch.delete<Product>(ProductDescriptor.instance, 'p1');
      });

      expect(mutation.applied, 1);
      expect(mutation.touchedKeys, 1);
      expect(runs.count, 2);
      expect(watched.value, isNull);
    });

    test('notifies no reader for a type the batch never touched', () {
      store.upsert<Product>(ProductDescriptor.instance, product('p1'));
      final gadgets = store.watchAll<Gadget>(GadgetDescriptor.instance);
      final runs = track(() => gadgets.value);
      expect(runs.count, 1);

      store.batch((batch) {
        batch.upsert<Product>(ProductDescriptor.instance, product('p2'));
      });
      expect(runs.count, 1);
    });

    test('a throwing batch discards every staged write, then rethrows', () {
      store.upsert<Product>(ProductDescriptor.instance, product('p1'));
      final watched = store.watchAll<Product>(ProductDescriptor.instance);
      final runs = track(() => watched.value);
      expect(runs.count, 1);

      expect(
        () => store.batch((batch) {
          batch.upsert<Product>(ProductDescriptor.instance, product('p2'));
          throw StateError('the caller failed mid-batch');
        }),
        throwsStateError,
      );

      // The batch is staged, so the throw discarded the upsert: no write, no
      // notification, and the store's data and reactive graph still agree.
      expect(runs.count, 1);
      expect(store.read<Product>(ProductDescriptor.instance, 'p2'), isNull);
      expect(store.revision, 1);
    });

    test(
      'counts ONE touched type for two descriptors of the same typeName',
      () {
        store.upsert<Product>(ProductDescriptor.instance, product('p1'));
        final all = store.watchAll<Product>(ProductDescriptor.instance);
        final runs = track(() => all.value);
        expect(runs.count, 1);

        final mutation = store.batch((batch) {
          batch.upsert<Product>(ProductDescriptor.instance, product('p2'));
          batch.upsert<Product>(
            ProductByNameDescriptor.instance,
            product('x', name: 'shared'),
          );
        });

        expect(mutation.touchedTypes, 1, reason: 'one typeName, two buckets');
        expect(
          mutation.touchedKeys,
          2,
          reason: 'the buckets key independently',
        );
        expect(runs.count, 2, reason: 'ONE type notification for the batch');
        expect(all.value, hasLength(3));
      },
    );

    test('refuses a write once the store is disposed mid-callback', () {
      expect(
        () => store.batch((batch) {
          store.dispose();
          expect(
            () => batch.upsert<Product>(
              ProductDescriptor.instance,
              product('p1'),
            ),
            throwsStateError,
          );
          expect(
            () => batch.patch<Product>(
              ProductDescriptor.instance,
              'p1',
              const ProductPatch(<String, Object?>{'price': 1.0}),
            ),
            throwsStateError,
          );
          expect(
            () => batch.delete<Product>(ProductDescriptor.instance, 'p1'),
            throwsStateError,
          );
          // The batch itself refuses to commit on the disposed store.
          batch.commit();
        }),
        throwsStateError,
        reason: 'the refused writes left nothing and the commit is refused',
      );
      expect(store.read<Product>(ProductDescriptor.instance, 'p1'), isNull);
    });

    test('a settled batch refuses further writes', () {
      late ZfaStoreBatch settled;
      store.batch((batch) => settled = batch);

      expect(
        () =>
            settled.upsert<Product>(ProductDescriptor.instance, product('p1')),
        throwsStateError,
      );
      expect(
        () => settled.patch<Product>(
          ProductDescriptor.instance,
          'p1',
          const ProductPatch(<String, Object?>{'price': 1.0}),
        ),
        throwsStateError,
      );
      expect(
        () => settled.delete<Product>(ProductDescriptor.instance, 'p1'),
        throwsStateError,
      );
    });
  });

  group('dispose', () {
    test('releases the store: data is gone and mutations are refused', () {
      store.upsert<Product>(ProductDescriptor.instance, product('p1'));
      final watched = store.watchAll<Product>(ProductDescriptor.instance);
      final runs = track(() => watched.value);
      expect(runs.count, 1);

      store.dispose();

      expect(store.readAll<Product>(ProductDescriptor.instance), isEmpty);
      expect(store.read<Product>(ProductDescriptor.instance, 'p1'), isNull);
      expect(runs.count, 2, reason: 'one final publish of the emptied store');
      expect(
        watched.value,
        isEmpty,
        reason: 'no signal keeps a dropped entity alive',
      );

      expect(
        () => store.upsert<Product>(ProductDescriptor.instance, product('p2')),
        throwsStateError,
      );
      expect(
        () => store.delete<Product>(ProductDescriptor.instance, 'p1'),
        throwsStateError,
      );
      expect(
        () => store.patch<Product>(
          ProductDescriptor.instance,
          'p1',
          const ProductPatch(<String, Object?>{'price': 1.0}),
        ),
        throwsStateError,
      );
      expect(() => store.batch((_) {}), throwsStateError);
      expect(
        () => store.watchDocument<Product>(ProductDescriptor.instance, 'p1'),
        throwsStateError,
      );
      expect(
        () => store.watchAll<Product>(ProductDescriptor.instance),
        throwsStateError,
      );
      expect(
        () => store.watchQuery<Product>(
          store.query<Product>(ProductDescriptor.instance),
        ),
        throwsStateError,
      );
    });

    test('is idempotent', () {
      store.upsert<Product>(ProductDescriptor.instance, product('p1'));
      store.dispose();
      final settled = store.revision;
      expect(store.dispose, returnsNormally);
      expect(
        store.revision,
        settled,
        reason: 'a second dispose publishes nothing',
      );
    });

    test('answers empty scoped reads after one final publish', () {
      store.upsert<Product>(ProductDescriptor.instance, product('p1'));
      final tickBefore = store.revision;
      store.dispose();

      expect(
        store.readScoped<Product>(ProductDescriptor.instance, 'p1'),
        isNull,
      );
      expect(store.readAllScoped<Product>(ProductDescriptor.instance), isEmpty);
      expect(
        store.revision,
        tickBefore + 1,
        reason: 'one final publish, then nothing can bump it',
      );
      expect(store.registry.contains('Product'), isTrue);
    });
  });

  group('issue 687 — watch/index/revision regressions', () {
    // A store with an index on `name`, over the same Product type that also
    // has the sibling `ProductByNameDescriptor` bucket (PK = name).
    final indexedByName = IndexedProductDescriptor(<ZorphyIndex<Product>>[
      zfaStoreIndex<Product>(
        fields: <ZorphyField<Product, Object?>>[ProductFields.name.asObject],
      ),
    ]);

    ZfaStore newIndexedStore() => ZfaStore(
      registry: ZfaTypeRegistry(<ZorphyEntityDescriptor>[
        indexedByName,
        ProductByNameDescriptor.instance,
        GadgetDescriptor.instance,
      ]),
      owner: owner,
    );

    test('dispose holds the last value, stops following, and is idempotent '
        '(defect 1: the watch signal is released)', () {
      store.upsert<Product>(ProductDescriptor.instance, product('p1'));
      final watched = store.watchDocument<Product>(
        ProductDescriptor.instance,
        'p1',
      );
      expect(watched.value, product('p1'));

      watched.dispose();
      expect(watched.isDisposed, isTrue);
      // The last value is held after the signal behind the watch is released.
      expect(watched.value, product('p1'));

      // A later mutation of the same key must not move it.
      store.patch<Product>(
        ProductDescriptor.instance,
        'p1',
        const ProductPatch(<String, Object?>{'price': 4.0}),
      );
      expect(
        watched.value,
        product('p1'),
        reason: 'a released watch is frozen',
      );

      // Idempotent, and still holding its value.
      expect(watched.dispose, returnsNormally);
      expect(watched.value, product('p1'));
    });

    test('building a watchQuery inside a tracked node does not subscribe that '
        'node to the query scopes (defect 2: the seed is untracked, not tracked)', () {
      store.upsert<Product>(
        ProductDescriptor.instance,
        product('p1', price: 1),
      );
      store.upsert<Product>(
        ProductDescriptor.instance,
        product('p2', price: 5),
      );
      final query = store
          .query<Product>(ProductDescriptor.instance)
          .where(ProductFields.price.lessThan(3));

      var runs = 0;
      final read = ZfaComputed<int>(owner, () {
        runs++;
        // Constructing the watch inside this tracked node: the eager seed must
        // not subscribe this node to the query's type revision.
        final w = store.watchQuery<Product>(query);
        return w.value.length;
      });
      ZfaEffect(owner, () => read.value);
      expect(runs, 1);
      expect(read.value, 1);

      // A same-type mutation that does NOT change the query result (p2's price
      // rises further, still outside the <3 filter — the result is still [p1])
      // must not recompute the builder: a tracked seed would subscribe this
      // node to the type revision directly and re-run it here.
      store.patch<Product>(
        ProductDescriptor.instance,
        'p2',
        const ProductPatch(<String, Object?>{'price': 9.0}),
      );
      expect(
        runs,
        1,
        reason:
            'an out-of-scope same-type mutation must not recompute the '
            'watch builder (a tracked seed would subscribe it to the type)',
      );
    });

    test('an indexed query includes rows from sibling buckets of the same '
        'typeName (defect 4c: multi-bucket indexed drops)', () {
      final s = newIndexedStore();
      // A row in the id bucket and a row in the sibling name bucket.
      s.upsert<Product>(indexedByName, product('p1', name: 'shared'));
      s.upsert<Product>(
        ProductByNameDescriptor.instance,
        product('p2', name: 'shared'),
      );

      // Indexed query on the id-bucket descriptor, filtered on the indexed
      // `name`: the sibling name-bucket row must not be dropped.
      final query = s
          .query<Product>(indexedByName)
          .where(ProductFields.name.equals('shared'));
      expect(
        query.all().map((p) => p.id).toSet(),
        containsAll(<String>{'p1', 'p2'}),
        reason: 'the index plan must not drop the sibling bucket rows',
      );
    });

    test('a re-entrant effect write reports commits in order 1 then 2 '
        '(defect 5a: onCommit is queued while draining)', () {
      final order = <int>[];
      store.onCommit((commit) => order.add(commit.revision));

      store.upsert<Product>(ProductDescriptor.instance, product('p1'));
      order.clear();

      var armed = false;
      var wrote = false;
      ZfaEffect(owner, () {
        store.readScoped<Product>(ProductDescriptor.instance, 'p1');
        if (armed && !wrote) {
          wrote = true;
          // Re-entrant write while the outer commit is being dispatched.
          store.upsert<Product>(ProductDescriptor.instance, product('p2'));
        }
      });

      armed = true;
      store.patch<Product>(
        ProductDescriptor.instance,
        'p1',
        const ProductPatch(<String, Object?>{'price': 2.0}),
      );

      expect(order, hasLength(2), reason: 'the patch and the re-entrant write');
      // The outer commit must be reported before the re-entrant one: a
      // re-entrant effect write must not emit onCommit(2) before onCommit(1).
      expect(
        order[0] < order[1],
        isTrue,
        reason:
            'commits must dispatch in revision order (outer first, then '
            'the re-entrant write), not re-entrant-first',
      );
      expect(order.last, order.first + 1);
    });

    test('dispose clears revision scopes even when a watch throws during the '
        'final publish (defect 5b: publishAndClear cleans up in finally)', () {
      store.upsert<Product>(ProductDescriptor.instance, product('p1'));
      store.watchDocument<Product>(ProductDescriptor.instance, 'p1');
      expect(store.keyRevisionCount, greaterThan(0));

      var throwOnPublish = false;
      ZfaEffect(owner, () {
        store.readScoped<Product>(ProductDescriptor.instance, 'p1');
        if (throwOnPublish) throw StateError('publish boom');
      });

      throwOnPublish = true;
      expect(() => store.dispose(), throwsStateError);
      // The final publish threw, but the cleanup still ran: the revision maps
      // were dropped, so nothing is retained by the disposed store.
      expect(
        store.keyRevisionCount,
        0,
        reason:
            'publishAndClear must clear the scopes in a finally even when '
            'a subscriber throws during the final publish',
      );
    });
  });
}
