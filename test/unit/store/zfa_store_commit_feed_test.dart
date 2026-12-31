import 'dart:async';

import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

import 'fixtures.dart';

void main() {
  Product product(String id, {double price = 1}) =>
      Product(id: id, name: 'A', price: price);

  Gadget gadget(String id) => Gadget(id: id, label: 'g$id');

  ZfaStore newStore() => ZfaStore(
    registry: ZfaTypeRegistry(<ZorphyEntityDescriptor>[
      ProductDescriptor.instance,
      GadgetDescriptor.instance,
    ]),
  );

  group('ZfaStore.onCommit', () {
    test('reports one upsert with its type, principal key and kind', () {
      final store = newStore();
      final commits = <ZfaStoreCommit>[];
      store.onCommit(commits.add);

      store.upsert<Product>(ProductDescriptor.instance, product('p1'));

      expect(commits, hasLength(1));
      expect(commits.single.revision, 1);
      final ref = commits.single.keys.single;
      expect(ref.typeName, 'Product');
      expect(ref.principalKey, 'p1');
      expect(ref.kind, ZfaStoreMutationKind.upsert);
    });

    test('reports a patch and a delete with their kinds', () {
      final store = newStore();
      store.upsert<Product>(ProductDescriptor.instance, product('p1'));
      final commits = <ZfaStoreCommit>[];
      store.onCommit(commits.add);

      store.patch<Product>(
        ProductDescriptor.instance,
        'p1',
        const ProductPatch(<String, Object?>{'price': 2.0}),
      );
      store.delete<Product>(ProductDescriptor.instance, 'p1');

      expect(commits.map((commit) => commit.keys.single.kind), <Object>[
        ZfaStoreMutationKind.patch,
        ZfaStoreMutationKind.delete,
      ]);
      expect(commits.map((commit) => commit.revision), <int>[2, 3]);
      expect(commits.last.keys.single.principalKey, 'p1');
    });

    test('does not report a no-op patch or an absent delete', () {
      final store = newStore();
      store.upsert<Product>(ProductDescriptor.instance, product('p1'));
      final commits = <ZfaStoreCommit>[];
      store.onCommit(commits.add);

      store.patch<Product>(
        ProductDescriptor.instance,
        'p1',
        const ProductPatch(<String, Object?>{}),
      );
      store.delete<Product>(ProductDescriptor.instance, 'nope');

      expect(commits, isEmpty);
    });

    test('one batch touching 3 keys notifies once with all 3 key refs', () {
      final store = newStore();
      final commits = <ZfaStoreCommit>[];
      store.onCommit(commits.add);

      store.batch((batch) {
        batch.upsert<Product>(ProductDescriptor.instance, product('p1'));
        batch.upsert<Product>(ProductDescriptor.instance, product('p2'));
        batch.upsert<Gadget>(GadgetDescriptor.instance, gadget('g1'));
      });

      expect(commits, hasLength(1));
      expect(commits.single.revision, 1);
      expect(commits.single.keys.map((ref) => ref.typeName), <String>[
        'Product',
        'Product',
        'Gadget',
      ]);
      expect(commits.single.keys.map((ref) => ref.principalKey), <Object>[
        'p1',
        'p2',
        'g1',
      ]);
      expect(
        commits.single.keys.map((ref) => ref.kind),
        everyElement(ZfaStoreMutationKind.upsert),
      );
    });

    test('a batch reports one ref per applied write, in staged order', () {
      final store = newStore();
      final commits = <ZfaStoreCommit>[];
      store.onCommit(commits.add);

      store.batch((batch) {
        batch.upsert<Product>(ProductDescriptor.instance, product('p1'));
        batch.patch<Product>(
          ProductDescriptor.instance,
          'p1',
          const ProductPatch(<String, Object?>{'price': 2.0}),
        );
      });

      expect(commits, hasLength(1));
      expect(commits.single.keys.map((ref) => ref.kind), <Object>[
        ZfaStoreMutationKind.upsert,
        ZfaStoreMutationKind.patch,
      ]);
    });

    test('a batch that applies nothing notifies nothing', () {
      final store = newStore();
      store.upsert<Product>(ProductDescriptor.instance, product('p1'));
      final commits = <ZfaStoreCommit>[];
      store.onCommit(commits.add);

      store.batch((_) {});
      store.batch((batch) {
        batch.patch<Product>(
          ProductDescriptor.instance,
          'p1',
          const ProductPatch(<String, Object?>{}),
        );
      });

      expect(commits, isEmpty);
    });

    test('a failed batch validation notifies nothing', () {
      final store = newStore();
      final commits = <ZfaStoreCommit>[];
      store.onCommit(commits.add);

      final result = store.batchResult((batch) {
        batch.upsert<Product>(
          const ProductDescriptor(invalidKey: true),
          product('p1'),
        );
      });

      expect(result.isErr, isTrue);
      expect(commits, isEmpty);
    });

    test('never fires mid-batch', () {
      final store = newStore();
      var calls = 0;
      store.onCommit((_) => calls++);

      store.batch((batch) {
        batch.upsert<Product>(ProductDescriptor.instance, product('p1'));
        expect(calls, 0, reason: 'staging is not a commit');
        batch.upsert<Product>(ProductDescriptor.instance, product('p2'));
        expect(calls, 0, reason: 'staging is not a commit');
      });

      expect(calls, 1);
    });

    test('fires after the scoped revision ticks drained (S8)', () {
      final store = newStore();
      store.upsert<Product>(ProductDescriptor.instance, product('p1'));
      final watched = store.watchDocument<Product>(
        ProductDescriptor.instance,
        'p1',
      );
      final seen = <Product?>[];
      store.onCommit((_) => seen.add(watched.value));

      store.patch<Product>(
        ProductDescriptor.instance,
        'p1',
        const ProductPatch(<String, Object?>{'price': 7.0}),
      );

      expect(seen, <Product>[
        product('p1', price: 7),
      ], reason: 'the key tick landed before the feed ran');
    });

    test('the unsubscribe closure stops notifications, idempotently', () {
      final store = newStore();
      var calls = 0;
      final remove = store.onCommit((_) => calls++);
      store.upsert<Product>(ProductDescriptor.instance, product('p1'));
      expect(calls, 1);

      remove();
      remove();
      store.upsert<Product>(ProductDescriptor.instance, product('p2'));
      expect(calls, 1);
    });

    test('a listener may remove itself during dispatch', () {
      final store = newStore();
      var calls = 0;
      late void Function() remove;
      remove = store.onCommit((_) {
        calls++;
        remove();
      });
      store.upsert<Product>(ProductDescriptor.instance, product('p1'));
      store.upsert<Product>(ProductDescriptor.instance, product('p2'));
      expect(calls, 1);
    });

    test('listeners run in registration order', () {
      final store = newStore();
      final order = <String>[];
      store.onCommit((_) => order.add('first'));
      store.onCommit((_) => order.add('second'));

      store.upsert<Product>(ProductDescriptor.instance, product('p1'));

      expect(order, <String>['first', 'second']);
    });

    test('a throwing listener is reported and does not abort the others', () {
      final store = newStore();
      final called = <String>[];
      final errors = <Object>[];
      store.onCommit((_) {
        called.add('first');
        throw StateError('listener boom');
      });
      store.onCommit((_) => called.add('second'));

      runZonedGuarded(() {
        store.upsert<Product>(ProductDescriptor.instance, product('p1'));
      }, (error, _) => errors.add(error));

      expect(called, <String>['first', 'second']);
      expect(errors, <Object>[isA<StateError>()]);
      expect(
        store.read<Product>(ProductDescriptor.instance, 'p1'),
        product('p1'),
      );
    });

    test('the commit report is unmodifiable', () {
      final store = newStore();
      final commits = <ZfaStoreCommit>[];
      store.onCommit(commits.add);
      store.upsert<Product>(ProductDescriptor.instance, product('p1'));

      expect(
        () => commits.single.keys.add(
          const ZfaStoreKeyRef(
            kind: ZfaStoreMutationKind.upsert,
            typeName: 'Product',
            principalKey: 'p2',
          ),
        ),
        throwsUnsupportedError,
      );
    });

    test('dispose clears the subscribers', () {
      final store = newStore();
      var calls = 0;
      store.onCommit((_) => calls++);

      late ZfaStoreBatch batch;
      store.batch((b) {
        batch = b;
        b.upsert<Product>(ProductDescriptor.instance, product('p1'));
      });
      expect(calls, 1, reason: 'the commit before dispose notified');

      // dispose drops every subscriber and closes the store: a new batch
      // cannot commit on it, and re-committing the settled batch answers its
      // cached result without notifying anybody.
      store.dispose();

      expect(
        () => store.batch((b) {
          b.upsert<Product>(ProductDescriptor.instance, product('p2'));
        }),
        throwsStateError,
        reason: 'a disposed store refuses a new batch',
      );
      expect(() => batch.commit(), returnsNormally);
      expect(
        calls,
        1,
        reason: 'a re-commit answers the cached result and notifies nobody',
      );
    });
  });
}
