import 'dart:io';

import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

import '../unit/store/fixtures.dart';

/// Paired test for `lib/src/persistence/persistent_store_adapter.dart`: the
/// facade-free `PersistentStoreDataSource` interface, exercised through its
/// `FileWalStoreDataSource` implementation.
void main() {
  group('PersistentStoreDataSource — facade-free base interface', () {
    late Directory dir;
    late FileWalStoreDataSource<Product> adapter;

    setUp(() async {
      dir = Directory.systemTemp.createTempSync('adapter_base_');
      adapter = FileWalStoreDataSource<Product>(
        ZfaStore(registry: ZfaTypeRegistry([ProductDescriptor.instance])),
        ProductDescriptor.instance,
        rows: FileWalRows(directoryPath: dir.path),
      );
    });

    tearDown(() => dir.deleteSync(recursive: true));

    test(
      'read/readAll/upsert/patch/delete roundtrip through the base API',
      () async {
        final written = await adapter.upsert(_product(1));
        expect(written.isOk, isTrue);

        expect((await adapter.read('p-1')).valueOrNull?.id, 'p-1');
        expect((await adapter.readAll()).valueOrNull, hasLength(1));

        final patched = await adapter.patch('p-1', _productPatch(_product(1)));
        expect(patched.isOk, isTrue);
        expect(patched.valueOrNull?.name, 'product-1-patched');

        expect((await adapter.delete('p-1')).valueOrNull, isTrue);
        expect((await adapter.read('p-1')).valueOrNull, isNull);
      },
    );

    test('compareAndSet and batch go through the base API', () async {
      await adapter.upsert(_product(1));

      final cas = await adapter.compareAndSet(
        'p-1',
        (current) => current != null,
        (current) => Product(id: 'p-1', name: 'cas-patched', price: 9),
      );
      expect(cas.isOk, isTrue);
      expect(cas.valueOrNull?.name, 'cas-patched');

      final batched = await adapter.batch((batch) {
        batch.upsert(ProductDescriptor.instance, _product(3));
      });
      expect(batched.isOk, isTrue);
      expect((await adapter.readAll()).valueOrNull, hasLength(2));
    });

    test('batch passes a validation failure through untouched and persists nothing', () async {
      final batched = await adapter.batch((batch) {
        batch.upsert(ProductDescriptor.instance, _product(1));
        batch.upsert(const ProductDescriptor(invalidKey: true), _product(2));
      });
      final failure = batched.fold(
        (value) => fail('a validation failure must not succeed: $value'),
        (failure) => failure,
      );
      expect(failure, isA<BoundaryViolationFailure>());
      expect(failure.code, 'store.batch.invalid');
      expect((await adapter.readAll()).valueOrNull, isEmpty);
    });

    test('batch normalizes an unprintable callback error into a typed StorageFailure', () async {
      final batched = await adapter.batch((batch) {
        throw const _UnprintableError();
      });
      final failure = batched.fold(
        (value) => fail('an unprintable error must not succeed: $value'),
        (failure) => failure,
      );
      expect(failure, isA<StorageFailure>());
      expect(failure.code, 'store.batch.failed');
    });

    test('watch emits the current snapshot then updates', () async {
      await adapter.upsert(_product(1));
      final emissions = <List<Product>>[];
      final sub = adapter.watch().listen(emissions.add);
      addTearDown(sub.cancel);

      await adapter.upsert(_product(2));
      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(emissions, isNotEmpty);
      expect(emissions.first, hasLength(1));
      expect(emissions.last, hasLength(2));
    });

    test('load hydrates from the WAL and dispose is clean', () async {
      final writer = FileWalStoreDataSource<Product>(
        ZfaStore(registry: ZfaTypeRegistry([ProductDescriptor.instance])),
        ProductDescriptor.instance,
        rows: FileWalRows(directoryPath: dir.path),
      );
      await writer.upsert(_product(1));
      await writer.dispose();

      final reader = FileWalStoreDataSource<Product>(
        ZfaStore(registry: ZfaTypeRegistry([ProductDescriptor.instance])),
        ProductDescriptor.instance,
        rows: FileWalRows(directoryPath: dir.path),
      );
      expect((await reader.load()).isOk, isTrue);
      expect((await reader.readAll()).valueOrNull, hasLength(1));
      await reader.dispose();
    });

    test('a batch patch that moves the principal key fails validation as a '
        'boundary violation and passes it through (#847)', () async {
      // The batch stages a patch only when its target exists (batch.patch
      // returns null for a miss and stages nothing), so the reachable
      // boundary violation is a patch whose result would move the principal
      // key: it stages against the live entity, then commit rejects it with
      // `store.patch.key` as a BoundaryViolationFailure, which the adapter
      // must pass through untouched (persistent_store_adapter.dart:316).
      await adapter.upsert(_product(1));
      final batched = await adapter.batch((batch) {
        batch.patch(
          ProductDescriptor.instance,
          'p-1',
          ProductPatch(<String, Object?>{'id': 'p-2', 'name': 'moved'}),
        );
      });
      expect(batched.isErr, isTrue);
      expect(
        batched.errorOrNull,
        isA<BoundaryViolationFailure>(),
        reason: 'the adapter passes the store boundary violation through',
      );
    });

    test('a batch flush failure whose best-effort reconcile re-read throws '
        'still answers a storage failure (reconcile catch #847)', () async {
      // The batch commits in memory, then _flush persists via rows.put and
      // throws; the adapter reconciles via _reconcileMirrorToDurable, whose
      // first step is _rows.rows() and throws too, taking its best-effort
      // catch (store_internals.dart:171) before answering the storage failure.
      final adapter = FileWalStoreDataSource<Product>(
        ZfaStore(registry: ZfaTypeRegistry([ProductDescriptor.instance])),
        ProductDescriptor.instance,
        rows: _ThrowingRows(),
      );
      final batched = await adapter.batch((batch) {
        batch.upsert(ProductDescriptor.instance, _product(1));
      });
      expect(batched.isErr, isTrue);
      expect(
        batched.errorOrNull?.code,
        'store.batch.failed',
        reason: 'the flush/reconcile failure surfaces as a storage failure',
      );
    });
  });
}

/// A [PersistentStoreRows] whose every IO throws, so a flush (put) and a
/// reconcile re-read (rows) both fail and drive the adapter's best-effort
/// reconcile catch.
final class _ThrowingRows implements PersistentStoreRows {
  @override
  Future<List<Map<String, Object?>>> rows(String collection) async =>
      throw StateError('reconcile rows boom');

  @override
  Future<void> put(
    String collection,
    Object key,
    Map<String, Object?> row,
  ) async => throw StateError('flush put boom');

  @override
  Future<bool> erase(String collection, Object key) async =>
      throw StateError('erase boom');
}

final class _UnprintableError {
  const _UnprintableError();

  @override
  String toString() => throw StateError('unprintable');
}

Product _product(int seed) =>
    Product(id: 'p-$seed', name: 'product-$seed', price: seed + 0.5);

ZorphyPatch<Product> _productPatch(Product entity) =>
    ProductPatch(<String, Object?>{'name': '${entity.name}-patched'});
