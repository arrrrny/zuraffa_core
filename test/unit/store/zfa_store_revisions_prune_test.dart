import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

import 'fixtures.dart';
import 'indexed_fixtures.dart';

/// A `name` index over [Product], mirroring the seed test's `byName` so the
/// planner resolves `name` filters to an index plan (zuraffa_core#636 test
/// seam): an equality plan mints a tuple revision, a prefix plan mints an
/// index revision, and [pruneIdleScopes] must evict both when idle.
final ZorphyField<Product, Object?> _pruneNameField =
    ZorphyField<Product, Object?>(
      name: 'name',
      jsonKey: 'name',
      pointer: '/name',
      get: (entity) => entity.name,
      set: (entity, value) => entity.copyWith(name: value as String),
    );

final ZorphyIndex<Product> _pruneByName = ZorphyIndex<Product>.define(
  name: 'byName',
  fields: <ZorphyField<Product, Object?>>[_pruneNameField],
);

void main() {
  final owner = Object();
  late ZfaStore store;

  ZfaStore newStore() => ZfaStore(
    registry: ZfaTypeRegistry(<ZorphyEntityDescriptor>[
      ProductDescriptor.instance,
      GadgetDescriptor.instance,
    ]),
    owner: owner,
  );

  Product product(String id, {String name = 'A', double price = 1}) =>
      Product(id: id, name: name, price: price);

  /// Mints [key]'s per-key revision through a scoped read and then releases
  /// the effect, leaving the revision entry IDLE but still retained — the
  /// memory leak this issue fixes (zuraffa_core#636).
  void mintIdleKey(String key) {
    final effect = ZfaEffect(
      owner,
      () => store.readScoped<Product>(ProductDescriptor.instance, key),
    );
    effect.dispose(); // drops the subscriber; the entry stays in the map
  }

  setUp(() => store = newStore());

  group('AC1 — deleting an idle key prunes its revision signal', () {
    test('an unsubscribed key revision is disposed and removed on delete', () {
      store.upsert<Product>(ProductDescriptor.instance, product('p1'));

      // Mint the key revision, then drop its only subscriber: the entry is
      // idle but retained by the store (the leak). Without the fix this is 1
      // after the delete too.
      mintIdleKey('p1');
      expect(store.keyRevisionCount, 1);

      expect(store.delete(ProductDescriptor.instance, 'p1'), isTrue);

      // Post-fix: the idle entry was pruned when its subscribers drained, so
      // the map no longer holds it.
      expect(store.keyRevisionCount, 0);
    });
  });

  group('AC2 — a key with an active subscriber is not pruned', () {
    test('a live watcher receives the delete notification and keeps its entry', () {
      store.upsert<Product>(ProductDescriptor.instance, product('p1'));
      final seen = <Product?>[];
      final effect = ZfaEffect(owner, () {
        seen.add(store.readScoped<Product>(ProductDescriptor.instance, 'p1'));
      });

      expect(seen.last, isNotNull); // running, subscribed to p1
      expect(store.keyRevisionCount, 1);

      store.delete(ProductDescriptor.instance, 'p1');

      // The delete notification reached the live subscriber (it re-ran and read
      // null), and the entry was NOT pruned while subscribed.
      expect(seen.last, isNull);
      expect(store.keyRevisionCount, 1);

      // It still observes later writes to the key.
      store.upsert<Product>(
        ProductDescriptor.instance,
        product('p1', name: 'B'),
      );
      expect(seen.last, isNotNull);
      expect(store.keyRevisionCount, 1); // still subscribed, not pruned
      effect.dispose();
    });
  });

  group('pruneIdleScopes — sweeps idle entries across all scopes', () {
    test('releases an idle key and keeps a live one', () {
      store.upsert<Product>(ProductDescriptor.instance, product('p1'));
      store.upsert<Product>(ProductDescriptor.instance, product('p2'));

      // p1 stays subscribed (live); p2 is minted then released (idle).
      final live = ZfaEffect(
        owner,
        () => store.readScoped<Product>(ProductDescriptor.instance, 'p1'),
      );
      mintIdleKey('p2');
      expect(store.keyRevisionCount, 2); // live p1 + idle p2

      final removed = store.pruneIdleScopes();

      expect(removed, 1); // only the idle p2
      expect(store.keyRevisionCount, 1); // live p1 survives
      expect(store.read<Product>(ProductDescriptor.instance, 'p1'), isNotNull);
      live.dispose();
    });
  });

  group('pruneIdleScopes — releases idle index and tuple scopes', () {
    test('releases idle index and tuple scopes while a live tuple survives', () {
      final descriptor = IndexedProductDescriptor(<ZorphyIndex<Product>>[
        _pruneByName,
      ]);
      final indexedStore = ZfaStore(
        registry: ZfaTypeRegistry(<ZorphyTypeDescriptor>[descriptor]),
        owner: owner,
      );
      indexedStore.upsert<Product>(descriptor, product('p1', name: 'Apple'));
      indexedStore.upsert<Product>(descriptor, product('p2', name: 'Apricot'));
      indexedStore.upsert<Product>(descriptor, product('p3', name: 'Banana'));

      // Mint an idle TUPLE scope: an equality watch released by dispose keeps
      // its tuple signal in the map, unsubscribed (zuraffa_core#636).
      final idleTuple = ZfaEffect(
        owner,
        () => indexedStore
            .query<Product>(descriptor)
            .where(ProductFields.name.equals('Apple'))
            .watched(),
      );
      idleTuple.dispose();

      // Mint an idle INDEX scope: a range watch (a non-equality plan on the
      // byName index) is released the same way and leaves its index signal in
      // the map. (`startsWith` plans as a scan here; a range plan is the
      // sargable non-equality that mints the index revision.)
      final idleIndex = ZfaEffect(
        owner,
        () => indexedStore
            .query<Product>(descriptor)
            .where(ProductFields.name.greaterThan('A'))
            .watched(),
      );
      idleIndex.dispose();

      expect(indexedStore.tupleRevisionCount, 1, reason: 'idle tuple Apple');
      expect(indexedStore.indexRevisionCount, 1, reason: 'idle index byName');

      // A LIVE tuple scope must survive the sweep, and keep firing afterwards.
      var liveRuns = 0;
      final liveTuple = ZfaEffect(owner, () {
        liveRuns++;
        indexedStore
            .query<Product>(descriptor)
            .where(ProductFields.name.equals('Banana'))
            .watched();
      });
      expect(liveRuns, 1);
      expect(indexedStore.tupleRevisionCount, 2); // idle Apple + live Banana

      final keysBefore = indexedStore.keyRevisionCount;
      final removed = indexedStore.pruneIdleScopes();

      // The idle tuple and idle index are evicted; the live tuple is not; every
      // idle key is evicted while the live key is kept.
      expect(indexedStore.indexRevisionCount, 0, reason: 'idle index evicted');
      expect(indexedStore.tupleRevisionCount, 1, reason: 'live tuple kept');
      expect(indexedStore.keyRevisionCount, lessThan(keysBefore));
      expect(
        removed,
        2 + (keysBefore - indexedStore.keyRevisionCount),
        reason: 'idle tuple + idle index + idle keys',
      );

      // The live tuple still fires after the sweep.
      indexedStore.patch<Product>(
        descriptor,
        'p3',
        const ProductPatch(<String, Object?>{'price': 4.0}),
      );
      expect(liveRuns, 2, reason: 'live tuple still subscribed after prune');
      liveTuple.dispose();
    });
  });
}
