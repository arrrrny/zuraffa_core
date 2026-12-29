import 'dart:io';

import 'package:test/test.dart';
import 'package:zuraffa_core/testing.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

import '../unit/store/fixtures.dart';

/// The `package:test` adapter for the shared conformance harness.
const ZfaConformanceHarness harness = ZfaConformanceHarness(
  group: group,
  test: test,
  expectEqual: expect,
  fail: fail,
  addTearDown: addTearDown,
);

Product _product(int seed) =>
    Product(id: 'p-$seed', name: 'product-$seed', price: seed + 0.5);

ZorphyPatch<Product> _productPatch(Product entity) =>
    ProductPatch(<String, Object?>{'name': '${entity.name}-patched'});

ZorphyFilter<Product> _productFilter(Product entity) =>
    ProductFields.id.equals(entity.id);

/// A fresh facade-free adapter over a throwaway WAL directory:
/// [FileWalRows] (the append-only WAL driver) behind [FileWalStoreDataSource]
/// (the rows-backed adapter), over an in-memory [ZfaStore].
FileWalStoreDataSource<Product> _newAdapter(Directory dir) {
  final rows = FileWalRows(directoryPath: dir.path);
  final store = ZfaStore(
    registry: ZfaTypeRegistry([ProductDescriptor.instance]),
  );
  return FileWalStoreDataSource<Product>(
    store,
    ProductDescriptor.instance,
    rows: rows,
  );
}

void main() {
  group('FileWalStoreDataSource — zuraffa_core only (no umbrella facade)', () {
    runStoreAdapterConformanceSuite<Product>(
      harness: harness,
      createAdapter: () {
        final dir = Directory.systemTemp.createTempSync('filewal_conformance_');
        addTearDown(() => dir.deleteSync(recursive: true));
        return _newAdapter(dir);
      },
      buildEntity: _product,
      buildPatch: _productPatch,
      buildFilter: _productFilter,
    );
  });

  test('survives a handle reload — the WAL is durable facade-free', () async {
    final dir = Directory.systemTemp.createTempSync('filewal_reload_');
    addTearDown(() => dir.deleteSync(recursive: true));

    // Write through one handle (WAL append + store mirror).
    final writer = _newAdapter(dir);
    final written = await writer.upsert(_product(1));
    expect(written.isOk, isTrue, reason: 'write failed: $written');

    // Reopen: a brand-new rows driver over the SAME directory and a fresh
    // store, then load() hydrates the mirror from the WAL — the rows must be
    // on disk, not only in the original process RAM.
    final reader = _newAdapter(dir);
    final hydrated = await reader.load();
    expect(hydrated.isOk, isTrue, reason: 'load failed: $hydrated');
    final all = await reader.readAll();
    expect(all.isOk, isTrue);
    final ids = (all.valueOrNull ?? const <Product>[])
        .map((p) => p.id)
        .toList();
    expect(ids, contains('p-1'));
  });
}
