import 'dart:async';

import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zorphy_annotation/zorphy_annotation.dart';

import 'fixtures.dart';

/// A live recompute counter: [count] is the number of times a reactive node
/// that a test handed to [track] was evaluated. The read runs inside a
/// [ZfaEffect], so every notification is drained eagerly — the count is never a
/// stale lazy read a test forgot to trigger.
final class _Evaluations {
  _Evaluations(this.count);

  int count;
}

/// Forces a garbage collection by allocating until a probe [WeakReference] is
/// cleared, yielding to the event loop between rounds (the same supported
/// technique `test/unit/signals/signal_leak_detector_test.dart` uses — the VM
/// exposes no explicit `System.gc`). Returns whether the probe was actually
/// collected; `false` means the runner did not service a GC in time, which is
/// an inconclusive hiccup rather than a leak, so callers skip.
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

/// Mints a reactive node on [owner]'s island, releases the island and drops
/// every strong local reference, so the node is collectible only if the island
/// really let go of it.
WeakReference<Object> _mintAndRelease(Object owner) {
  final signal = ZfaSignal<int>(owner, 0);
  final ref = WeakReference<Object>(signal);
  zfaReleaseIsland(owner);
  return ref;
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

    test('a throwing batch notifies what landed, then rethrows', () {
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

      // There is no rollback: the write that landed is notified once, so the
      // store's data and its reactive graph still agree.
      expect(runs.count, 2);
      expect(
        store.read<Product>(ProductDescriptor.instance, 'p2'),
        product('p2'),
      );
      expect(store.revision, 2);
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
      expect(runs.count, 1);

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
      store.dispose();
      expect(store.dispose, returnsNormally);
    });

    test('an unknown owner has no island to release', () {
      expect(() => zfaReleaseIsland(Object()), returnsNormally);
    });

    test('a released island lets go of the nodes it held', () async {
      final island = Object();
      final released = _mintAndRelease(island);

      // `island` is still strongly reachable: the node can only be collected
      // because `zfaReleaseIsland` dropped the island's own reference to it.
      if (!await _forceGc()) {
        markTestSkipped(
          'GC did not run within the retry budget — inconclusive, not a leak',
        );
        return;
      }
      expect(released.target, isNull);
      expect(island, isNotNull);
    });
  });
}
