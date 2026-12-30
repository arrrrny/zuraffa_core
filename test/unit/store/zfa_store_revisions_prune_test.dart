import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

import 'fixtures.dart';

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
}
