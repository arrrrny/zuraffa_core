import 'dart:io';

import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

import '../../unit/store/fixtures.dart';

/// Paired test for `lib/src/persistence/persistent_store_adapter/store_internals.dart`:
/// the private per-adapter state (serialized writes, watch fan-out, patch
/// reconciliation) exercised through the public facade-free adapter.
void main() {
  group('store_internals — serialized state via the facade-free adapter', () {
    late Directory dir;

    setUp(() => dir = Directory.systemTemp.createTempSync('internals_'));
    tearDown(() => dir.deleteSync(recursive: true));

    FileWalStoreDataSource<Product> newAdapter() =>
        FileWalStoreDataSource<Product>(
          ZfaStore(registry: ZfaTypeRegistry([ProductDescriptor.instance])),
          ProductDescriptor.instance,
          rows: FileWalRows(directoryPath: dir.path),
        );

    test(
      'concurrent upserts all land — writes are serialized per adapter',
      () async {
        final adapter = newAdapter();
        final results = await Future.wait(
          List.generate(20, (i) => adapter.upsert(_product(i))),
        );
        expect(results.where((r) => !r.isOk), isEmpty);

        final all = (await adapter.readAll()).valueOrNull ?? const <Product>[];
        expect(all, hasLength(20));
      },
    );

    test('concurrent patches each reconcile against the WAL mirror', () async {
      final adapter = newAdapter();
      await adapter.upsert(_product(1));

      final results = await Future.wait(
        List.generate(
          10,
          (i) => adapter.patch(
            'p-1',
            ProductPatch(<String, Object?>{'name': 'v$i'}),
          ),
        ),
      );
      expect(results.where((r) => !r.isOk), isEmpty);

      final current = (await adapter.read('p-1')).valueOrNull!;
      expect([
        'v0',
        'v1',
        'v2',
        'v3',
        'v4',
        'v5',
        'v6',
        'v7',
        'v8',
        'v9',
      ], contains(current.name));
    });

    test('a delete then re-upsert replays the tombstone and re-append to the live row', () async {
      final adapter = newAdapter();
      await adapter.upsert(_product(1));

      // Delete then re-upsert the same key: the tombstone and the re-append
      // must replay to the live row, not a stale mirror.
      expect((await adapter.delete('p-1')).valueOrNull, isTrue);
      expect((await adapter.upsert(_product(1))).isOk, isTrue);

      final reloaded = newAdapter();
      expect((await reloaded.load()).isOk, isTrue);
      expect((await reloaded.read('p-1')).valueOrNull?.id, 'p-1');
      await reloaded.dispose();
    });

    test(
      'batch passes a BoundaryViolationFailure through instead of rewrapping it',
      () async {
        // A batch op whose descriptor is not in the store's registry fails
        // validation with a BoundaryViolationFailure (code
        // type_unregistered, naming /operations/<i>); the adapter must pass
        // that failure through untouched rather than rewrap it as a
        // StorageFailure (issue #671).
        final store = ZfaStore(registry: ZfaTypeRegistry(<ZorphyEntityDescriptor>[]));
        final adapter = FileWalStoreDataSource<Product>(
          store,
          ProductDescriptor.instance,
          rows: FileWalRows(directoryPath: dir.path),
        );
        final result = await adapter.batch((batch) {
          batch.upsert(ProductDescriptor.instance, _product(1));
        });
        final failure = result.fold(
          (value) => fail('expected a boundary-violation Err: $value'),
          (f) => f,
        );
        expect(failure, isA<BoundaryViolationFailure>());
        await adapter.dispose();
      },
    );

    test('batch on a disposed store answers a typed failure, not a throw',
      () async {
        final store = ZfaStore(
          registry: ZfaTypeRegistry([ProductDescriptor.instance]),
        );
        final adapter = FileWalStoreDataSource<Product>(
          store,
          ProductDescriptor.instance,
          rows: FileWalRows(directoryPath: dir.path),
        );
        store.dispose();
        final result = await adapter.batch((batch) {
          batch.upsert(ProductDescriptor.instance, _product(1));
        });
        expect(result.isErr, isTrue);
        await adapter.dispose();
      },
    );
  });
}

Product _product(int seed) =>
    Product(id: 'p-$seed', name: 'product-$seed', price: seed + 0.5);
