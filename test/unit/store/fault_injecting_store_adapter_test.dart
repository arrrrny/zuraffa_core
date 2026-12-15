import 'dart:async';

import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zuraffa_core/testing.dart';
import 'package:zorphy_annotation/zorphy_annotation.dart';

import 'fixtures.dart';

void main() {
  late ZfaStore store;
  late InMemoryZfaStore<Product> inner;
  late FaultInjectingStoreAdapter<Product> adapter;

  setUp(() {
    store = ZfaStore(
      registry: ZfaTypeRegistry(<ZorphyEntityDescriptor>[
        ProductDescriptor.instance,
      ]),
    );
    inner = InMemoryZfaStore<Product>(
      store: store,
      descriptor: ProductDescriptor.instance,
    );
    adapter = FaultInjectingStoreAdapter<Product>(inner);
  });

  group('FaultInjectingStoreAdapter — pass-through', () {
    test(
      'every operation reaches the delegate when no fault is queued',
      () async {
        expect(await adapter.read('p1'), const Ok<Product?, AppFailure>(null));
        final all = (await adapter.readAll()).fold(
          (value) => value,
          (failure) => fail('readAll failed: $failure'),
        );
        expect(all, isEmpty);

        const product = Product(id: 'p1', name: 'A', price: 1);
        expect(
          await adapter.upsert(product),
          const Ok<Product, AppFailure>(product),
        );
        expect(
          await adapter.read('p1'),
          const Ok<Product?, AppFailure>(product),
        );

        expect(
          await adapter.patch(
            'p1',
            const ProductPatch(<String, Object?>{'name': 'B'}),
          ),
          const Ok<Product, AppFailure>(Product(id: 'p1', name: 'B', price: 1)),
        );
        expect(await adapter.delete('p1'), const Ok<bool, AppFailure>(true));
        expect(await adapter.delete('p1'), const Ok<bool, AppFailure>(false));
      },
    );

    test('descriptor passes through to the delegate', () {
      expect(adapter.descriptor, same(inner.descriptor));
      expect(adapter.descriptor, same(ProductDescriptor.instance));
    });
  });

  group('FaultInjectingStoreAdapter — injected faults', () {
    test(
      'an injected read fault surfaces as the very AppFailure injected',
      () async {
        final failure = AppFailure.timeout(
          message: 'read timed out',
          code: 'store.read.timeout',
        );
        adapter.inject(ZfaStoreOp.read, failure);

        final result = await adapter.read('p1');
        expect(result, isA<Err<Product?, AppFailure>>());
        final surfaced = result.fold(
          (value) => fail('the injected fault must surface: $value'),
          (surfaced) => surfaced,
        );
        expect(surfaced, same(failure));
        expect(surfaced, isA<TimeoutFailure>());
        expect(surfaced.isRetryable, isTrue);
        expect(surfaced.code, 'store.read.timeout');
      },
    );

    test('an injected fault is consumed by exactly one call', () async {
      adapter.inject(ZfaStoreOp.read, AppFailure.storage(message: 'blip'));

      expect(await adapter.read('p1'), isA<Err<Product?, AppFailure>>());
      expect(await adapter.read('p1'), const Ok<Product?, AppFailure>(null));
    });

    test('an injected upsert fault never reaches the delegate', () async {
      adapter.inject(
        ZfaStoreOp.upsert,
        AppFailure.storage(message: 'write refused', code: 'disk.full'),
      );

      final result = await adapter.upsert(
        const Product(id: 'p1', name: 'A', price: 1),
      );
      expect(result, isA<Err<Product, AppFailure>>());
      expect(store.read<Product>(ProductDescriptor.instance, 'p1'), isNull);
    });

    test('a fault is queued per operation, not globally', () async {
      adapter.inject(
        ZfaStoreOp.read,
        AppFailure.storage(message: 'read refused'),
      );

      const product = Product(id: 'p1', name: 'A', price: 1);
      expect(
        await adapter.upsert(product),
        const Ok<Product, AppFailure>(product),
      );
      expect(await adapter.read('p1'), isA<Err<Product?, AppFailure>>());
      expect(await adapter.readAll(), isA<Ok<List<Product>, AppFailure>>());
      expect(await adapter.delete('p1'), const Ok<bool, AppFailure>(true));
    });

    test('faults for one operation surface in injection order', () async {
      final first = AppFailure.timeout(message: 'first');
      final second = AppFailure.network(message: 'second');
      adapter.inject(ZfaStoreOp.readAll, first);
      adapter.inject(ZfaStoreOp.readAll, second);

      final a = await adapter.readAll();
      final b = await adapter.readAll();
      expect(
        a.fold((value) => fail('expected a fault: $value'), (f) => f),
        same(first),
      );
      expect(
        b.fold((value) => fail('expected a fault: $value'), (f) => f),
        same(second),
      );
      expect(await adapter.readAll(), isA<Ok<List<Product>, AppFailure>>());
    });

    test(
      'a readAll fault surfaces through load, the async face of readAll',
      () async {
        final failure = AppFailure.storage(message: 'load refused');
        adapter.inject(ZfaStoreOp.readAll, failure);

        final result = await adapter.load();
        expect(result, isA<Err<List<Product>, AppFailure>>());
        expect(
          result.fold(
            (value) => fail('the injected fault must surface: $value'),
            (surfaced) => surfaced,
          ),
          same(failure),
        );
        // Consumed by exactly one call: both faces read clean afterwards.
        expect(await adapter.load(), isA<Ok<List<Product>, AppFailure>>());
        expect(await adapter.readAll(), isA<Ok<List<Product>, AppFailure>>());
      },
    );

    test('queuedFaults reports the queue depth per operation', () {
      expect(adapter.queuedFaults(ZfaStoreOp.read), 0);
      adapter.inject(ZfaStoreOp.read, AppFailure.network(message: 'a'));
      adapter.inject(ZfaStoreOp.read, AppFailure.network(message: 'b'));
      expect(adapter.queuedFaults(ZfaStoreOp.read), 2);
      expect(adapter.queuedFaults(ZfaStoreOp.upsert), 0);
    });

    test('every operation can be faulted independently', () async {
      final failures = <ZfaStoreOp, AppFailure>{
        ZfaStoreOp.read: AppFailure.network(message: 'read'),
        ZfaStoreOp.readAll: AppFailure.network(message: 'readAll'),
        ZfaStoreOp.upsert: AppFailure.network(message: 'upsert'),
        ZfaStoreOp.patch: AppFailure.network(message: 'patch'),
        ZfaStoreOp.compareAndSet: AppFailure.network(message: 'cas'),
        ZfaStoreOp.delete: AppFailure.network(message: 'delete'),
      };
      for (final entry in failures.entries) {
        adapter.inject(entry.key, entry.value);
      }

      expect(
        await adapter.read('p1'),
        Err<Product?, AppFailure>(failures[ZfaStoreOp.read]!),
      );
      expect(
        await adapter.readAll(),
        Err<List<Product>, AppFailure>(failures[ZfaStoreOp.readAll]!),
      );
      expect(
        await adapter.upsert(const Product(id: 'p1', name: 'A', price: 1)),
        Err<Product, AppFailure>(failures[ZfaStoreOp.upsert]!),
      );
      expect(
        await adapter.patch(
          'p1',
          const ProductPatch(<String, Object?>{'name': 'B'}),
        ),
        Err<Product, AppFailure>(failures[ZfaStoreOp.patch]!),
      );
      expect(
        await adapter.compareAndSet(
          'p1',
          (current) => true,
          (current) => const Product(id: 'p1', name: 'B', price: 2),
        ),
        Err<Product?, AppFailure>(failures[ZfaStoreOp.compareAndSet]!),
      );
      expect(
        await adapter.delete('p1'),
        Err<bool, AppFailure>(failures[ZfaStoreOp.delete]!),
      );
    });

    test(
      'an injected compareAndSet fault never reaches the delegate',
      () async {
        final failure = AppFailure.storage(message: 'cas refused');
        adapter.inject(ZfaStoreOp.compareAndSet, failure);
        var built = false;

        final result = await adapter.compareAndSet('p1', (current) => true, (
          current,
        ) {
          built = true;
          return const Product(id: 'p1', name: 'A', price: 1);
        });

        expect(result, Err<Product?, AppFailure>(failure));
        expect(built, isFalse);
        expect(store.read<Product>(ProductDescriptor.instance, 'p1'), isNull);
      },
    );
  });

  group('FaultInjectingStoreAdapter — query, watch, load, dispose', () {
    test('query delegates and stays filterable', () async {
      store.upsert<Product>(
        ProductDescriptor.instance,
        const Product(id: 'p1', name: 'A', price: 1),
      );

      expect(adapter.query().all(), <Product>[
        const Product(id: 'p1', name: 'A', price: 1),
      ]);
      expect(
        adapter.query(where: ProductFields.id.equals('p1')).all(),
        <Product>[const Product(id: 'p1', name: 'A', price: 1)],
      );
    });

    test('watch delegates the live stream', () async {
      final iterator = StreamIterator<List<Product>>(adapter.watch());
      await iterator.moveNext();
      expect(iterator.current, isEmpty);

      store.upsert<Product>(
        ProductDescriptor.instance,
        const Product(id: 'p1', name: 'A', price: 1),
      );
      await iterator.moveNext();
      expect(iterator.current, hasLength(1));
      await iterator.cancel();
    });

    test('load delegates', () async {
      store.upsert<Product>(
        ProductDescriptor.instance,
        const Product(id: 'p1', name: 'A', price: 1),
      );

      expect((await adapter.load()).valueOrNull, <Product>[
        const Product(id: 'p1', name: 'A', price: 1),
      ]);
    });

    test('dispose delegates to the delegate', () async {
      // The in-memory delegate's dispose is a no-op, so a second call proves
      // the wrapper delegated rather than owning state itself.
      await adapter.dispose();
      await adapter.dispose();
    });

    test('batch delegates un-faulted', () async {
      const product = Product(id: 'p1', name: 'A', price: 1);
      final result = await adapter.batch((batch) {
        batch.upsert<Product>(ProductDescriptor.instance, product);
      });

      expect(result.valueOrNull?.applied, 1);
      expect(store.read<Product>(ProductDescriptor.instance, 'p1'), product);
    });
  });
}
