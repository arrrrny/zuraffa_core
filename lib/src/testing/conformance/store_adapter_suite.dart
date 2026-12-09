import 'dart:async';

import 'package:zorphy_annotation/zorphy_annotation.dart';

import '../../durable/store/zfa_store_adapter.dart';
import '../../runtime/failure/app_failure.dart';
import '../../runtime/failure/result.dart';
import 'harness.dart';

/// Shared contract conformance suite for any [ZfaStoreAdapter] implementation
/// (`InMemoryZfaStore`, the generated `<Mechanism><Entity>StoreAdapter`, ...).
///
/// The caller supplies the adapter factory and the entity vocabulary; every
/// expectation is derived from [ZfaStoreAdapter.descriptor], so the suite runs
/// unchanged against every backend and every entity type:
///
///  * [createAdapter] builds a fresh, empty adapter per test case;
///  * [buildEntity] builds an entity for a seed, distinct seeds being distinct
///    entities (distinct principal keys);
///  * [buildPatch] builds a non-empty patch over the entity it receives;
///  * [buildFilter] builds a filter matching exactly the entity it receives.
void runStoreAdapterConformanceSuite<T extends ZorphyEntityBase>({
  required ZfaConformanceHarness harness,
  required ZfaStoreAdapter<T> Function() createAdapter,
  required T Function(int seed) buildEntity,
  required ZorphyPatch<T> Function(T entity) buildPatch,
  required ZorphyFilter<T> Function(T entity) buildFilter,
}) {
  harness.group('ZfaStoreAdapter conformance suite', () {
    harness.test('read reports an absent key as a null success', () async {
      final adapter = createAdapter();
      final key = adapter.descriptor.principalKeyOf(buildEntity(0));
      harness.expectNull(_value(harness, await adapter.read(key), 'read'));
    });

    harness.test('upsert round-trips through read and readAll', () async {
      final adapter = createAdapter();
      final entity = buildEntity(0);
      harness.expectEqual(
        _value(harness, await adapter.upsert(entity), 'upsert'),
        entity,
      );
      harness.expectEqual(
        _value(
          harness,
          await adapter.read(adapter.descriptor.principalKeyOf(entity)),
          'read',
        ),
        entity,
      );
      harness.expectEqual(
        _value(harness, await adapter.readAll(), 'readAll'),
        <T>[entity],
      );
    });

    harness.test('patch applies to the entity stored under the key', () async {
      final adapter = createAdapter();
      final before = buildEntity(0);
      final patch = buildPatch(before);
      await adapter.upsert(before);
      harness.expectEqual(
        _value(
          harness,
          await adapter.patch(adapter.descriptor.principalKeyOf(before), patch),
          'patch',
        ),
        adapter.descriptor.applyPatch(before, patch),
      );
    });

    harness.test('delete reports presence and removes the entity', () async {
      final adapter = createAdapter();
      final entity = buildEntity(0);
      final key = adapter.descriptor.principalKeyOf(entity);
      await adapter.upsert(entity);
      harness.expectEqual(
        _value(harness, await adapter.delete(key), 'delete'),
        true,
      );
      harness.expectEqual(
        _value(harness, await adapter.delete(key), 'delete'),
        false,
      );
      harness.expectNull(_value(harness, await adapter.read(key), 'read'));
    });

    harness.test('load returns the same entities as readAll', () async {
      final adapter = createAdapter();
      await adapter.upsert(buildEntity(0));
      await adapter.upsert(buildEntity(1));
      final loaded = _value(harness, await adapter.load(), 'load');
      final all = _value(harness, await adapter.readAll(), 'readAll');
      harness.expectHasLength(loaded, 2);
      harness.expectEqual(_sorted(adapter, loaded), _sorted(adapter, all));
    });

    harness.test('query returns every entity and applies where', () async {
      final adapter = createAdapter();
      final first = buildEntity(0);
      final second = buildEntity(1);
      await adapter.upsert(first);
      await adapter.upsert(second);
      harness.expectEqual(
        _sorted(adapter, adapter.query().all()),
        _sorted(adapter, <T>[first, second]),
      );
      final filter = buildFilter(first);
      harness.expectEqual(adapter.query(where: filter).all(), <T>[first]);
    });

    harness.test(
      'watch emits the current entities and again after a mutation',
      () async {
        final adapter = createAdapter();
        final first = buildEntity(0);
        final second = buildEntity(1);
        await adapter.upsert(first);
        final iterator = StreamIterator<List<T>>(adapter.watch());
        await iterator.moveNext();
        harness.expectEqual(iterator.current, <T>[first]);
        await adapter.upsert(second);
        await iterator.moveNext();
        harness.expectEqual(
          _sorted(adapter, iterator.current),
          _sorted(adapter, <T>[first, second]),
        );
        await adapter.delete(adapter.descriptor.principalKeyOf(first));
        await iterator.moveNext();
        harness.expectEqual(iterator.current, <T>[second]);
        await iterator.cancel();
      },
    );

    harness.test('watch applies where', () async {
      final adapter = createAdapter();
      final first = buildEntity(0);
      final second = buildEntity(1);
      await adapter.upsert(first);
      await adapter.upsert(second);
      final filter = buildFilter(first);
      final iterator = StreamIterator<List<T>>(adapter.watch(where: filter));
      await iterator.moveNext();
      harness.expectEqual(iterator.current, <T>[first]);
      await adapter.upsert(first);
      await iterator.moveNext();
      harness.expectEqual(iterator.current, <T>[first]);
      await iterator.cancel();
    });

    harness.test('cancelling a watch stops its emissions', () async {
      final adapter = createAdapter();
      final events = <List<T>>[];
      final subscription = adapter.watch().listen(events.add);
      await Future<void>.delayed(Duration.zero);
      harness.expectHasLength(events, 1);
      await subscription.cancel();
      await adapter.upsert(buildEntity(0));
      await Future<void>.delayed(Duration.zero);
      harness.expectHasLength(events, 1);
    });

    harness.test('dispose completes and is idempotent', () async {
      final adapter = createAdapter();
      await adapter.dispose();
      await adapter.dispose();
    });
  });
}

/// The value of a successful [result], failing the current test with
/// [operation]'s name when it is an [Err].
V _value<V>(
  ZfaConformanceHarness harness,
  Result<V, AppFailure> result,
  String operation,
) {
  harness.expectEqual(
    result.isOk,
    true,
    reason: '$operation must succeed, got ${result.errorOrNull}',
  );
  return result.valueOrNull as V;
}

/// [entities] ordered by principal key, so two adapters that store the same
/// entities in a different order still compare equal.
List<T> _sorted<T extends ZorphyEntityBase>(
  ZfaStoreAdapter<T> adapter,
  Iterable<T> entities,
) {
  final sorted = List<T>.of(entities);
  sorted.sort(
    (a, b) => adapter.descriptor
        .principalKeyOf(a)
        .toString()
        .compareTo(adapter.descriptor.principalKeyOf(b).toString()),
  );
  return sorted;
}
