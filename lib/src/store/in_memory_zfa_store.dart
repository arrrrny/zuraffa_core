import 'package:zorphy_annotation/zorphy_annotation.dart';

import '../failure/app_failure.dart';
import '../failure/result.dart';
import 'zfa_store.dart';
import 'zfa_store_adapter.dart';

/// An in-memory [ZfaStoreAdapter] over one entity type of a [ZfaStore]
/// (ZFC-012).
///
/// The adapter is the failure-carrying face of the kernel's normalized store:
/// every read, write and delete goes through the [ZfaStore] the adapter was
/// built over, so the store's reactivity ([ZfaDocument], [ZfaQuery] and any
/// [ZfaComputed] reading them) still fires on every mutation the adapter
/// performs.
///
/// ## Seeding from `<Entity>MockData`
///
/// [seedMocks] takes a tear-off of the generated `<Entity>MockData.single` and
/// writes `count` deterministic entities into the store — the mock-first
/// consumer's one call from an empty store to a populated one. Generation is
/// deterministic (`single(seed: index)` for `index` in `0..count-1`), so a test
/// that seeds and a test that asserts the same seeds agree without a fixture.
final class InMemoryZfaStore<T extends ZorphyEntityBase>
    implements ZfaStoreAdapter<T> {
  /// Creates an adapter over [store]'s bucket for [descriptor]'s type.
  const InMemoryZfaStore({
    required ZfaStore store,
    required ZorphyEntityDescriptor<T> descriptor,
  }) : _store = store,
       _descriptor = descriptor;

  final ZfaStore _store;
  final ZorphyEntityDescriptor<T> _descriptor;

  /// The store this adapter reads and writes through.
  ZfaStore get store => _store;

  @override
  ZorphyEntityDescriptor<T> get descriptor => _descriptor;

  /// Seeds `count` entities built from [mockSeed] and returns them.
  ///
  /// Entity `index` is `mockSeed(seed: index)`, so the seed sequence is the
  /// deterministic `0, 1, …, count - 1` the generated `<Entity>MockData.single`
  /// and `.list` both walk.
  ///
  /// A negative [count] is a caller bug, not an empty result: it is refused
  /// with an [Err] carrying an [StorageFailure] (code `store.seed.invalid`)
  /// before anything is written, so a bad request can never half-populate a
  /// store. An entity whose principal key the descriptor cannot resolve is
  /// refused the same way (code `store.seed.unsupported`) — the store would
  /// key it under a bogus slot, and a typed refusal beats a silent one.
  Future<Result<List<T>, AppFailure>> seedMocks(
    ZfaMockSeedBuilder<T> mockSeed, {
    int count = 10,
  }) async {
    if (count < 0) {
      return Result<List<T>, AppFailure>.err(
        AppFailure.storage(
          message: 'seedMocks refuses a negative count ($count)',
          code: 'store.seed.invalid',
        ),
      );
    }
    final seeded = <T>[];
    for (var index = 0; index < count; index++) {
      final entity = mockSeed(seed: index);
      try {
        // `upsert` resolves the principal key through the descriptor, so a
        // descriptor that cannot address this entity throws here rather than
        // storing it under a bogus slot.
        _store.upsert<T>(_descriptor, entity);
      } on Object catch (error, stackTrace) {
        return Result<List<T>, AppFailure>.err(
          AppFailure.storage(
            message:
                'seedMocks could not persist seed $index: '
                '${AppFailure.from(error, stackTrace).message}',
            code: 'store.seed.unsupported',
          ),
        );
      }
      seeded.add(entity);
    }
    return Result<List<T>, AppFailure>.ok(List<T>.unmodifiable(seeded));
  }

  @override
  Future<Result<T?, AppFailure>> read(Object key) async =>
      Result<T?, AppFailure>.ok(_store.read<T>(_descriptor, key));

  @override
  Future<Result<List<T>, AppFailure>> readAll() async =>
      Result<List<T>, AppFailure>.ok(
        List<T>.unmodifiable(_store.readAll<T>(_descriptor)),
      );

  @override
  Future<Result<T, AppFailure>> upsert(T entity) async {
    _store.upsert<T>(_descriptor, entity);
    return Result<T, AppFailure>.ok(entity);
  }

  @override
  Future<Result<T, AppFailure>> patch(Object key, ZorphyPatch<T> patch) async {
    final next = _store.patch<T>(_descriptor, key, patch);
    if (next == null) {
      return Result<T, AppFailure>.err(
        AppFailure.notFound(
          message: 'No ${_descriptor.typeName} is stored under "$key"',
          code: 'store.missing',
        ),
      );
    }
    return Result<T, AppFailure>.ok(next);
  }

  @override
  Future<Result<bool, AppFailure>> delete(Object key) async =>
      Result<bool, AppFailure>.ok(_store.delete<T>(_descriptor, key));
}
