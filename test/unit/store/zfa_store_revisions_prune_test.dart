import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

import 'fixtures.dart';

/// A live recompute counter: the number of times a reactive node handed to
/// [track] was evaluated. The read runs inside a [ZfaEffect], so every
/// notification is drained eagerly — the count is never a stale lazy read.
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
      GadgetDescriptor.instance,
    ]),
    owner: owner,
  );

  Product product(String id, {String name = 'A', double price = 1}) =>
      Product(id: id, name: name, price: price);

  /// Mints [key]'s per-key revision through a scoped read and then releases
  /// the effect, leaving the revision entry IDLE but still retained — the
  /// memory leak this issue fixes (zuraffa_core#636).
  void _retainIdleKey(String key) {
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
      _retainIdleKey('p1');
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
}