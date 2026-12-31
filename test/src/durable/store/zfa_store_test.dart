import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

import '../../../unit/store/fixtures.dart';

/// TDD2 (issue #718) — direct mirrored unit test for
/// `lib/src/durable/store/zfa_store.dart`'s watch surface
/// (`_StoreWatches.watchDocument` → `ZfaWatch` over a `ZfaSignal`).
///
/// The watch is a push-style view: it publishes the current snapshot and, being
/// backed by a `ZfaSignal`, deduplicates an update whose value compares equal.
void main() {
  final owner = Object();

  late ZfaStore store;

  setUp(() {
    store = ZfaStore(
      registry: ZfaTypeRegistry(<ZorphyEntityDescriptor>[
        ProductDescriptor.instance,
      ]),
      owner: owner,
    );
  });

  group('watchDocument', () {
    test(
      'store watch emits initial snapshot and deduplicates identical updates',
      () {
        // Initial snapshot: the watch publishes what is stored under the key.
        store.upsert<Product>(
          ProductDescriptor.instance,
          Product(id: 'p1', name: 'A', price: 1),
        );
        final watch = store.watchDocument<Product>(
          ProductDescriptor.instance,
          'p1',
        );
        expect(watch.value, isNotNull);
        expect(watch.value!.id, 'p1');

        // A live reader of the watch value, counting re-emissions.
        var emissions = 0;
        ZfaEffect(owner, () {
          watch.value; // subscribe to the watch's signal
          emissions++;
        });
        expect(emissions, 1, reason: 'the initial subscription runs once');

        // An identical update (equal value, new instance) is deduplicated: the
        // signal's `==` write is a no-op, so the reader does not re-emit.
        store.upsert<Product>(
          ProductDescriptor.instance,
          Product(id: 'p1', name: 'A', price: 1), // equal to the stored one
        );
        expect(watch.value, isNotNull);
        expect(watch.value!.id, 'p1');
        expect(
          emissions,
          1,
          reason: 'an identical update does not re-emit (deduplicated)',
        );

        // A genuinely different update re-emits with the new snapshot.
        store.upsert<Product>(
          ProductDescriptor.instance,
          Product(id: 'p1', name: 'B', price: 2),
        );
        expect(watch.value!.name, 'B');
        expect(emissions, 2, reason: 'a different update re-emits');
      },
    );
  });
}
