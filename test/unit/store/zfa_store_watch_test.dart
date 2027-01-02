import 'dart:async';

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

/// Forces a GC by allocating until a probe [WeakReference] is cleared, yielding
/// to the event loop between rounds — the pattern
/// test/unit/signals/signal_leak_detector_test.dart uses (the VM exposes no
/// explicit `System.gc`). Returns whether the probe was actually collected.
Future<bool> _forceGc() async {
  final probe = WeakReference<Object>(Object());
  for (var round = 0; round < 200 && probe.target != null; round++) {
    final sink = <Object>[];
    for (var i = 0; i < 2000; i++) {
      sink.add(Object());
    }
    await Future<void>.delayed(Duration.zero);
  }
  return probe.target == null;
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

  group('#687 watch/index/revision regressions', () {
    ZfaStoreIndex<Product> nameIdx() => zfaStoreIndex<Product>(
      fields: <ZorphyField<Product, Object?>>[ProductFields.name.asObject],
    );

    // (1) ZfaWatch.dispose must release its signal: a disposed watch leaves no
    // strong reference to its entity on the owner's node list.
    test('disposing a watch releases its signal (owner stops retaining the entity)', () async {
      final owner = Object(); // kept alive: the leak is owner -> signal
      final detector = (Object owner) {
        final store = ZfaStore(
          registry: ZfaTypeRegistry(<ZorphyEntityDescriptor>[
            ProductDescriptor.instance,
            GadgetDescriptor.instance,
          ]),
          owner: owner,
        );
        final entity = product('p1');
        store.upsert<Product>(ProductDescriptor.instance, entity);
        final d = ZfaSignalLeakDetector()..watch(entity);
        final watch = store.watchDocument<Product>(
          ProductDescriptor.instance,
          'p1',
        );
        expect(watch.value, entity);
        watch.dispose();
        // store/watch/entity drop when this closure returns; `owner` stays
        // alive (the leak is the owner retaining the watch's signal).
        return d;
      }(owner);

      var collected = false;
      // A single pressure pass can stop at a young-gen collection before a
      // promoted entity is reclaimed, which would be reported as a retained
      // leak. Re-pressure and re-verify within a bound so a GC timing hiccup is
      // not reported as a leak (the detector's contract: a GC hiccup is never a
      // leak); a genuine strong leak survives every round and still fails the
      // assertion below.
      var report = await detector.verify(() async {
        collected = await _forceGc();
      });
      // CI runners under load can promote the entity to old gen before the
      // first pressure pass reclaims it; give GC more rounds so a timing
      // hiccup is not reported as a leak (the detector's contract: a GC
      // hiccup is never a leak); a genuine strong leak survives every round.
      for (var round = 0; round < 10 && report.retained.isNotEmpty; round++) {
        report = await detector.verify(() async {
          collected = await _forceGc();
        });
      }
      expect(
        collected,
        isTrue,
        reason: 'collection pressure did not observe a GC',
      );
      expect(
        report.retained,
        isEmpty,
        reason:
            'a disposed watch must not retain its entity through the '
            'owner (the leaked _signal)',
      );
    });

    // (2) watchQuery's seed must be untracked: minting a watch inside a
    // tracked node must not subscribe that node to the query scopes.
    test(
      'minting a watchQuery inside a tracked node does not subscribe it',
      () {
        final owner = Object();
        final store = ZfaStore(
          registry: ZfaTypeRegistry(<ZorphyEntityDescriptor>[
            ProductDescriptor.instance,
            GadgetDescriptor.instance,
          ]),
          owner: owner,
        );
        store.upsert<Product>(ProductDescriptor.instance, product('p1'));
        store.upsert<Product>(ProductDescriptor.instance, product('p2'));
        final query = store
            .query<Product>(ProductDescriptor.instance)
            .where(ProductFields.price.lessThan(10));

        var runs = 0;
        ZfaEffect(owner, () {
          runs++;
          store.watchQuery<Product>(query); // minted, value not read
        });
        expect(runs, 1, reason: 'the minting effect starts once');

        // A mutation that changes the query's scopes must not re-run the
        // minting node: the seed is untracked; the watch's own effect is
        // owner-scoped, not a subscription of the minting node.
        store.upsert<Product>(
          ProductDescriptor.instance,
          product('p3', price: 1),
        );
        expect(
          runs,
          1,
          reason: 'the minting node is not subscribed by the untracked seed',
        );

        // The watch itself still tracks: a subscriber reading it recomputes.
        final watched = store.watchQuery<Product>(query);
        var watchedRuns = 0;
        ZfaEffect(owner, () {
          watched.value;
          watchedRuns++;
        });
        expect(watchedRuns, 1);
        store.upsert<Product>(
          ProductDescriptor.instance,
          product('p4', price: 5),
        );
        expect(watchedRuns, 2, reason: 'the watch still updates on its own');
      },
    );

    // (4b) a multi-bucket indexed drop: a row held in a sibling bucket (same
    // typeName, different principal-key field) must not be dropped by an
    // index plan that reads the empty own bucket. Both the read and the
    // watched path had the identical drop.
    test('an indexed query does not drop a row in a sibling bucket (read)', () {
      final store = ZfaStore(
        registry: ZfaTypeRegistry(<ZorphyEntityDescriptor>[
          IndexedProductDescriptor([nameIdx()]),
          ProductByNameDescriptor.instance,
        ]),
        owner: Object(),
      );
      // the row lives only in the sibling ('Product','name') bucket
      store.upsert<Product>(
        ProductByNameDescriptor.instance,
        product('x', name: 'Zed'),
      );
      // the query plans on the id-bucketed descriptor's name index; its own
      // bucket ('Product','id') is empty, the sibling holds the row
      final viaId = store
          .query<Product>(IndexedProductDescriptor([nameIdx()]))
          .where(ProductFields.name.equals('Zed'));
      expect(
        viaId.all(),
        hasLength(1),
        reason: 'the sibling row must not be dropped by the index plan',
      );
    });

    test('the watched path does not drop the sibling row either', () {
      final store = ZfaStore(
        registry: ZfaTypeRegistry(<ZorphyEntityDescriptor>[
          IndexedProductDescriptor([nameIdx()]),
          ProductByNameDescriptor.instance,
        ]),
        owner: Object(),
      );
      store.upsert<Product>(
        ProductByNameDescriptor.instance,
        product('x', name: 'Zed'),
      );
      final watched = store.watchQuery<Product>(
        store
            .query<Product>(IndexedProductDescriptor([nameIdx()]))
            .where(ProductFields.name.equals('Zed')),
      );
      expect(
        watched.value,
        hasLength(1),
        reason: 'the watched path must not drop the sibling row',
      );
    });

    // (5a) onCommit deliveries stay ordered when a listener re-enters the
    // store: a nested commit must not overtake the outer commit's delivery.
    test('onCommit deliveries stay ordered when a listener re-enters', () {
      final store = ZfaStore(
        registry: ZfaTypeRegistry(<ZorphyEntityDescriptor>[
          ProductDescriptor.instance,
          GadgetDescriptor.instance,
        ]),
        owner: Object(),
      );
      final seen = <int>[];
      var nested = false;
      store.onCommit((commit) {
        seen.add(commit.revision);
        if (commit.revision == 1 && !nested) {
          nested = true;
          store.upsert<Product>(
            ProductDescriptor.instance,
            product('nested'),
          ); // re-entrant commit 2
        }
      });
      store.onCommit((commit) => seen.add(commit.revision));

      store.upsert<Product>(
        ProductDescriptor.instance,
        product('p1'),
      ); // commit 1; the first listener re-enters -> commit 2

      expect(
        seen,
        [1, 1, 2, 2],
        reason:
            'every commit-1 delivery precedes commit-2 (no re-entrant '
            'onCommit overtaking)',
      );
    });

    // (5b) publishAndClear must clear the scopes even when the final publish
    // throws (a subscriber throws during the disposed-store publish).
    test('publishAndClear clears the scopes when the final publish throws', () {
      final owner = Object();
      final store = ZfaStore(
        registry: ZfaTypeRegistry(<ZorphyEntityDescriptor>[
          ProductDescriptor.instance,
          GadgetDescriptor.instance,
        ]),
        owner: owner,
      );
      store.upsert<Product>(ProductDescriptor.instance, product('p1'));
      var failPublish = false;
      final effect = ZfaEffect(owner, () {
        if (failPublish) throw StateError('publish boom');
        store.readScoped<Product>(ProductDescriptor.instance, 'p1');
      });
      expect(store.keyRevisionCount, 1);

      failPublish = true;
      expect(
        () => store.dispose(),
        throwsStateError,
        reason: 'the final publish throws (the subscriber)',
      );
      // the throwing publish must not skip the cleanup
      expect(
        store.keyRevisionCount,
        0,
        reason:
            'publishAndClear cleared the scopes despite the throwing '
            'publish',
      );
      expect(store.indexRevisionCount, 0);
      effect.dispose(); // idempotent
    });
  });
}
