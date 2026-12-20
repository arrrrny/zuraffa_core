import 'dart:async';

import 'package:zorphy_annotation/zorphy_annotation.dart';

import '../../durable/store/zfa_store_adapter.dart';
import '../../runtime/failure/app_failure.dart';
import '../../runtime/failure/result.dart';
import 'harness.dart';
import '../../durable/store/zfa_principal_key.dart';

part 'store_adapter_suite_entries.dart';
part 'store_adapter_suite_batch.dart';
part 'store_adapter_suite_compare_and_set.dart';
part 'store_adapter_suite_query.dart';
part 'store_adapter_suite_indexes.dart';
part 'store_adapter_suite_watch_query.dart';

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
///  * [buildPatch] builds a non-empty patch over the entity it receives; for
///    the drift case below to expose a stale index after a patch it should
///    change a field [buildFilter] reads;
///  * [buildFilter] builds a filter matching exactly the entity it receives.
///
/// One contract, six phases of an adapter's life. Each phase registers from its
/// own file so no single source carries more mutant mass than a mutation shard
/// can absorb; this entry point is what callers see, and its name, signature
/// and registration order are unchanged.
void runStoreAdapterConformanceSuite<T extends ZorphyEntityBase<Object?>>({
  required ZfaConformanceHarness harness,
  required ZfaStoreAdapter<T> Function() createAdapter,
  required T Function(int seed) buildEntity,
  required ZorphyPatch<T> Function(T entity) buildPatch,
  required ZorphyFilter<T> Function(T entity) buildFilter,
}) {
  harness.group('ZfaStoreAdapter conformance suite', () {
    _registerStoreAdapterEntryTests<T>(
      harness: harness,
      createAdapter: createAdapter,
      buildEntity: buildEntity,
      buildPatch: buildPatch,
      buildFilter: buildFilter,
    );
    _registerStoreAdapterBatchTests<T>(
      harness: harness,
      createAdapter: createAdapter,
      buildEntity: buildEntity,
      buildPatch: buildPatch,
    );
    _registerStoreAdapterCompareAndSetTests<T>(
      harness: harness,
      createAdapter: createAdapter,
      buildEntity: buildEntity,
      buildPatch: buildPatch,
    );
    _registerStoreAdapterQueryTests<T>(
      harness: harness,
      createAdapter: createAdapter,
      buildEntity: buildEntity,
      buildFilter: buildFilter,
    );
    _registerStoreAdapterIndexTests<T>(
      harness: harness,
      createAdapter: createAdapter,
      buildEntity: buildEntity,
      buildPatch: buildPatch,
      buildFilter: buildFilter,
    );
    _registerStoreAdapterWatchQueryTests<T>(
      harness: harness,
      createAdapter: createAdapter,
      buildEntity: buildEntity,
    );
  });
}

/// Builds the adapter under test and, when the runner offers a teardown hook,
/// disposes it after the case: a backend holding real handles must not leak
/// one per test.
ZfaStoreAdapter<T> _createAdapter<T extends ZorphyEntityBase<Object?>>(
  ZfaConformanceHarness harness,
  ZfaStoreAdapter<T> Function() createAdapter,
) {
  final adapter = createAdapter();
  harness.addTearDown?.call(adapter.dispose);
  return adapter;
}

/// The entities ordered by principal key, so two adapters' answers compare
/// regardless of insertion order.
List<T> _sortedByKey<T extends ZorphyEntityBase<Object?>>(
  ZfaStoreAdapter<T> adapter,
  Iterable<T> entities,
) {
  final out = List<T>.of(entities);
  out.sort(
    (a, b) => adapter.descriptor
        .zfaPrincipalKeyOf(a)
        .toString()
        .compareTo(adapter.descriptor.zfaPrincipalKeyOf(b).toString()),
  );
  return out;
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
