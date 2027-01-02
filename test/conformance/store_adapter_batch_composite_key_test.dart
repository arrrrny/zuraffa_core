import 'dart:convert';

import 'package:test/test.dart';
import 'package:zuraffa_core/testing.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

import '../unit/store/composite_key_fixtures.dart';

/// The `package:test` adapter for the shared conformance harness.
const ZfaConformanceHarness harness = ZfaConformanceHarness(
  group: group,
  test: test,
  expectEqual: expect,
  fail: fail,
  addTearDown: addTearDown,
);

/// A [Keyed] whose principal key is a MAP: two keys with equal content built
/// from different `Map` instances are equal in content but not identical, and
/// `Map` does not override `==`, so a lookup that compares principal keys with
/// `==` misses the read-back. This is the exact false negative #918 reports.
Keyed _keyed(int seed) => Keyed(
  key: <String, Object?>{'sellerId': 's-$seed', 'sku': 'a-$seed'},
  label: 'l-$seed',
);

KeyedPatch _keyedPatch(Keyed entity) =>
    KeyedPatch(<String, Object?>{'label': '${entity.label}-patched'});

/// Matches on the scalar `label` field: the batch case under test does not
/// filter, and the query/watch cases need a filter that matches a freshly
/// built entity without touching the Map principal key.
final ZorphyField<Keyed, String> _labelField = ZorphyField<Keyed, String>(
  name: 'label',
  jsonKey: 'label',
  pointer: '/label',
  get: (entity) => entity.label,
  set: (entity, value) => entity.copyWith(label: value),
);

ZorphyFilter<Keyed> _keyedFilter(Keyed entity) =>
    _labelField.equals(entity.label);

/// A store that ROUND-TRIPS every read through the wire (JSON), modelling a
/// persisting store: the read-back entity carries a fresh `Map` key with equal
/// content, not the original `Map` instance. This is the facade's real failing
/// condition — an adapter that reconstructs keys on read — expressed as a real
/// serialization boundary, not a mask of it.
class _WireReconstructingAdapter implements ZfaStoreAdapter<Keyed> {
  _WireReconstructingAdapter(this._inner);

  final InMemoryZfaStore<Keyed> _inner;

  Future<Keyed> _roundTrip(Keyed entity) async {
    final wire = KeyedDescriptor.instance.toWire(entity);
    final raw = jsonDecode(jsonEncode(wire)) as Map<String, Object?>;
    final decoded = await _inner.decode(raw);
    if (decoded.isErr) {
      throw StateError('round-trip failed: ${decoded.errorOrNull}');
    }
    return decoded.valueOrNull!;
  }

  @override
  ZorphyEntityDescriptor<Keyed> get descriptor => _inner.descriptor;

  @override
  Future<Result<Keyed?, AppFailure>> read(Object key) async {
    final read = await _inner.read(key);
    if (read.isErr) return read;
    final entity = read.valueOrNull;
    final roundTripped = entity == null ? null : await _roundTrip(entity);
    return Result<Keyed?, AppFailure>.ok(roundTripped);
  }

  @override
  Future<Result<List<Keyed>, AppFailure>> readAll() async {
    final read = await _inner.readAll();
    if (read.isErr) return read;
    final entities = read.valueOrNull ?? const <Keyed>[];
    return Result<List<Keyed>, AppFailure>.ok(
      await Future.wait(entities.map(_roundTrip)),
    );
  }

  @override
  Future<Result<Keyed, AppFailure>> decode(
    Map<String, Object?> raw, {
    ZfaComputePool? computePool,
  }) => _inner.decode(raw, computePool: computePool);

  @override
  Future<Result<Keyed, AppFailure>> upsert(Keyed entity) =>
      _inner.upsert(entity);

  @override
  Future<Result<Keyed, AppFailure>> patch(
    Object key,
    ZorphyPatch<Keyed> patch,
  ) => _inner.patch(key, patch);

  @override
  Future<Result<Keyed?, AppFailure>> compareAndSet(
    Object key,
    bool Function(Keyed? current) predicate,
    Keyed Function(Keyed? current) next,
  ) => _inner.compareAndSet(key, predicate, next);

  @override
  Future<Result<bool, AppFailure>> delete(Object key) => _inner.delete(key);

  @override
  Future<Result<ZfaStoreMutation, AppFailure>> batch(
    void Function(ZfaStoreBatch batch) mutations,
  ) => _inner.batch(mutations);

  @override
  ZfaQuery<Keyed> query({ZorphyFilter<Keyed>? where}) =>
      _inner.query(where: where);

  @override
  Stream<List<Keyed>> watch({ZorphyFilter<Keyed>? where}) =>
      _inner.watch(where: where);

  @override
  Stream<List<Keyed>> watchQuery(
    ZfaQuery<Keyed> query, {
    Duration debounce = Duration.zero,
  }) => _inner.watchQuery(query, debounce: debounce);

  @override
  Future<Result<List<Keyed>, AppFailure>> load() async {
    final loaded = await _inner.load();
    if (loaded.isErr) return loaded;
    final entities = loaded.valueOrNull ?? const <Keyed>[];
    return Result<List<Keyed>, AppFailure>.ok(
      await Future.wait(entities.map(_roundTrip)),
    );
  }

  @override
  Future<void> dispose() => _inner.dispose();
}

/// A facade-free adapter over an in-memory store that reconstructs every read
/// through the wire, so the read-back keys are fresh `Map` instances.
InMemoryZfaStore<Keyed> _newAdapter() {
  final store = ZfaStore(
    registry: ZfaTypeRegistry(<ZorphyEntityDescriptor>[
      KeyedDescriptor.instance,
    ]),
  );
  return InMemoryZfaStore<Keyed>(
    store: store,
    descriptor: KeyedDescriptor.instance,
  );
}

void main() {
  group('WireReconstructingAdapter — composite (Map) principal key (#918)', () {
    runStoreAdapterConformanceSuite<Keyed>(
      harness: harness,
      createAdapter: () => _WireReconstructingAdapter(_newAdapter()),
      buildEntity: _keyed,
      buildPatch: _keyedPatch,
      buildFilter: _keyedFilter,
    );
  });
}
