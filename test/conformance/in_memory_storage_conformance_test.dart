import 'package:test/test.dart';
import 'package:zuraffa_core/durable.dart';
import 'package:zuraffa_core/testing.dart';
import 'package:zorphy_annotation/zorphy_annotation.dart';

import '../unit/store/fixtures.dart';
import '../unit/store/indexed_fixtures.dart';

/// The `package:test` adapter for the shared conformance harness: registration
/// and assertion delegate straight to the framework, so the suites under
/// `lib/src/testing/` stay free of any test-runner dependency.
const ZfaConformanceHarness harness = ZfaConformanceHarness(
  group: group,
  test: test,
  expectEqual: expect,
  fail: fail,
  addTearDown: addTearDown,
);

void main() {
  // The in-memory stores are the reference implementations every generated
  // backend (JSONL, SQLite) is held to. A handle IS the backing store here, so
  // closing is a no-op and reopening hands back the same instance: the
  // persistence-across-handles cases then pin the reference semantics (state
  // survives a handle cycle) that a real backend must reproduce on disk.
  Future<void> closeHandle(Object handle) async {}

  test(
    'ZfaConformanceHarness.expectNotNull fails through the harness fail hook',
    () {
      String? failedWith;
      final strict = ZfaConformanceHarness(
        group: group,
        test: test,
        expectEqual: expect,
        fail: (message) {
          failedWith = message;
          throw StateError(message);
        },
      );
      // A non-null value passes straight through to expectEqual (no throw).
      strict.expectNotNull('present');
      expect(failedWith, isNull);
      expect(
        () => strict.expectNotNull(null, reason: 'was null'),
        throwsA(
          isA<StateError>().having((e) => e.message, 'message', 'was null'),
        ),
      );
      expect(failedWith, 'was null');
      // Without a reason the default message is used.
      expect(() => strict.expectNotNull(null), throwsA(isA<StateError>()));
      expect(failedWith, 'Expected a non-null value, but received null.');
    },
  );

  group('InMemoryTaskStorage', () {
    runTaskStorageConformanceSuite<InMemoryTaskStorage>(
      harness: harness,
      createBackingStore: () async => InMemoryTaskStorage(),
      openHandle: (storage) async => storage,
      closeHandle: closeHandle,
    );
  });

  group('InMemoryIdempotencyStorage', () {
    runIdempotencyStorageConformanceSuite<InMemoryIdempotencyStorage>(
      harness: harness,
      createBackingStore: () async => InMemoryIdempotencyStorage(),
      openHandle: (storage) async => storage,
      closeHandle: closeHandle,
    );
  });

  group('InMemoryJournalStorage', () {
    runJournalStorageConformanceSuite<InMemoryJournalStorage>(
      harness: harness,
      createBackingStore: () async => InMemoryJournalStorage(),
      openHandle: (storage) async => storage,
      closeHandle: closeHandle,
    );
  });

  group('JsonlJournalStorage', () {
    runJournalStorageConformanceSuite<ZfaJournalSegment>(
      harness: harness,
      createBackingStore: () async => InMemoryJournalSegment(),
      openHandle: (segment) async => JsonlJournalStorage(segment),
      closeHandle: closeHandle,
    );
  });

  group('InMemoryOutboxStorage', () {
    runOutboxStorageConformanceSuite<InMemoryOutboxStorage>(
      harness: harness,
      createBackingStore: () async => InMemoryOutboxStorage(),
      openHandle: (storage) async => storage,
      closeHandle: closeHandle,
    );
  });

  // The store adapter is the failure-carrying face of the same reference
  // store: the suite runs against both the plain adapter and the
  // fault-injecting decorator, so the decorator is held to the contract it
  // wraps rather than only to its own fault queue.
  ZfaStore newStore() => ZfaStore(
    registry: ZfaTypeRegistry(<ZorphyEntityDescriptor>[
      ProductDescriptor.instance,
    ]),
  );
  InMemoryZfaStore<Product> newInMemory() => InMemoryZfaStore<Product>(
    store: newStore(),
    descriptor: ProductDescriptor.instance,
  );
  Product product(int seed) =>
      Product(id: 'p-$seed', name: 'product-$seed', price: seed + 0.5);
  ZorphyPatch<Product> productPatch(Product entity) =>
      ProductPatch(<String, Object?>{'name': '${entity.name}-patched'});
  ZorphyFilter<Product> productFilter(Product entity) =>
      ProductFields.name.equals(entity.name);

  // The same suite over an INDEXED descriptor: the patch stage of the drift
  // case only exposes a stale index when the filter reads a field the patch
  // moves, and this run is what pins that the suite can actually catch it.
  ZfaStoreIndex<Product> productNameIndex() => zfaStoreIndex<Product>(
    fields: <ZorphyField<Product, Object?>>[ProductFields.name.asObject],
  );
  InMemoryZfaStore<Product> newIndexedInMemory() {
    final descriptor = IndexedProductDescriptor(<ZfaStoreIndex<Product>>[
      productNameIndex(),
    ]);
    return InMemoryZfaStore<Product>(
      store: ZfaStore(
        registry: ZfaTypeRegistry(<ZorphyEntityDescriptor>[descriptor]),
      ),
      descriptor: descriptor,
    );
  }

  group('InMemoryZfaStore', () {
    runStoreAdapterConformanceSuite<Product>(
      harness: harness,
      createAdapter: newInMemory,
      buildEntity: product,
      buildPatch: productPatch,
      buildFilter: productFilter,
    );
  });

  group('InMemoryZfaStore (indexed)', () {
    runStoreAdapterConformanceSuite<Product>(
      harness: harness,
      createAdapter: newIndexedInMemory,
      buildEntity: product,
      buildPatch: productPatch,
      buildFilter: productFilter,
    );
  });

  test('a batch on a disposed store throws into the catch (364-365)', () async {
    final store = ZfaStore(
      registry: ZfaTypeRegistry(<ZorphyEntityDescriptor>[
        ProductDescriptor.instance,
      ]),
    );
    final adapter = InMemoryZfaStore<Product>(
      store: store,
      descriptor: ProductDescriptor.instance,
    );
    await adapter.upsert(Product(id: 'p1', name: 'a', price: 1.0));
    store.dispose(); // the next _store.batchResult may raise
    final batched = await adapter.batch((b) {
      b.upsert(
        ProductDescriptor.instance,
        Product(id: 'p2', name: 'b', price: 2.0),
      );
    });
    expect(batched.isErr, isTrue);
  });

  group('FaultInjectingStoreAdapter', () {
    runStoreAdapterConformanceSuite<Product>(
      harness: harness,
      createAdapter: () => FaultInjectingStoreAdapter<Product>(newInMemory()),
      buildEntity: product,
      buildPatch: productPatch,
      buildFilter: productFilter,
    );
  });
}
