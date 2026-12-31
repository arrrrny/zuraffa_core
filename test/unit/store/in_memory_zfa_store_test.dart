import 'dart:async';

import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zorphy_annotation/zorphy_annotation.dart'
    show Field, BoundaryErr, FieldViolation, ZorphyBoundaryResult;

import 'fixtures.dart';
import 'indexed_fixtures.dart';
import '../../support/single_key_descriptor_doubles.dart';

/// An error whose string form throws, driving the boundary's normalization
/// failure path (a raw throw that cannot be printed still yields a Result).
final class _UnprintableError {
  const _UnprintableError();

  @override
  String toString() => throw StateError('unprintable');
}

/// The `<Entity>MockData` test double — the shape the zorphy generator emits
/// for a `@ZorphyEntity` (ZFC-012): a static namespace whose `single` builder
/// takes only an optional `seed`, and whose `list` builder walks it.
abstract final class _ProductMockData {
  static Product single({int seed = 0}) =>
      Product(id: 'p-$seed', name: 'product-$seed', price: seed + 0.5);
}

void main() {
  late ZfaStore store;
  late InMemoryZfaStore<Product> adapter;

  setUp(() {
    store = ZfaStore(
      registry: ZfaTypeRegistry(<ZorphyEntityDescriptor>[
        ProductDescriptor.instance,
      ]),
    );
    adapter = InMemoryZfaStore<Product>(
      store: store,
      descriptor: ProductDescriptor.instance,
    );
  });

  group('InMemoryZfaStore — seeding from <Entity>MockData', () {
    test('seedMocks seeds `count` entities from MockData.single', () async {
      final result = await adapter.seedMocks(_ProductMockData.single, count: 3);

      final seeded = result.fold(
        (value) => value,
        (failure) => fail('seeding failed: $failure'),
      );
      expect(seeded, <Product>[
        const Product(id: 'p-0', name: 'product-0', price: 0.5),
        const Product(id: 'p-1', name: 'product-1', price: 1.5),
        const Product(id: 'p-2', name: 'product-2', price: 2.5),
      ]);
    });

    test('seedMocks writes every seeded entity into the store', () async {
      await adapter.seedMocks(_ProductMockData.single, count: 3);

      expect(store.readAll<Product>(ProductDescriptor.instance), hasLength(3));
      final read = await adapter.read('p-1');
      expect(
        read,
        const Ok<Product?, AppFailure>(
          Product(id: 'p-1', name: 'product-1', price: 1.5),
        ),
      );
    });

    test('seedMocks defaults to 10 entities when no count is given', () async {
      final result = await adapter.seedMocks(_ProductMockData.single);

      final seeded = result.fold(
        (value) => value,
        (failure) => fail('seeding failed: $failure'),
      );
      expect(seeded, hasLength(10));
      expect(store.readAll<Product>(ProductDescriptor.instance), hasLength(10));
    });

    test(
      'seedMocks with count 0 seeds nothing and reports an empty list',
      () async {
        final result = await adapter.seedMocks(
          _ProductMockData.single,
          count: 0,
        );

        final seeded = result.fold(
          (value) => value,
          (failure) => fail('seeding failed: $failure'),
        );
        expect(seeded, isEmpty);
        expect(store.readAll<Product>(ProductDescriptor.instance), isEmpty);
      },
    );

    test(
      'seedMocks refuses a negative count with a typed storage failure',
      () async {
        final result = await adapter.seedMocks(
          _ProductMockData.single,
          count: -1,
        );

        final failure = result.fold(
          (value) => fail('a negative count must not seed: $value'),
          (failure) => failure,
        );
        expect(failure, isA<StorageFailure>());
        expect(failure.code, 'store.seed.invalid');
        expect(store.readAll<Product>(ProductDescriptor.instance), isEmpty);
      },
    );

    test(
      'a mock whose descriptor cannot key it is refused, not stored',
      () async {
        final unkeyable = InMemoryZfaStore<Product>(
          store: store,
          descriptor: _UnkeyableProductDescriptor.instance,
        );

        final result = await unkeyable.seedMocks(
          _ProductMockData.single,
          count: 1,
        );

        final failure = result.fold(
          (value) => fail('an unkeyable mock must not seed: $value'),
          (failure) => failure,
        );
        expect(failure, isA<StorageFailure>());
        expect(failure.code, 'store.seed.unsupported');
        expect(store.readAll<Product>(ProductDescriptor.instance), isEmpty);
      },
    );

    test('re-seeding the same seeds replaces, never duplicates', () async {
      await adapter.seedMocks(_ProductMockData.single, count: 2);
      await adapter.seedMocks(_ProductMockData.single, count: 2);

      expect(store.readAll<Product>(ProductDescriptor.instance), hasLength(2));
    });

    test(
      'a mock builder that throws on seed k writes nothing (atomic seed)',
      () async {
        Product build({int seed = 0}) {
          if (seed == 2) throw StateError('boom');
          return _ProductMockData.single(seed: seed);
        }

        final result = await adapter.seedMocks(build, count: 5);

        final failure = result.fold(
          (value) => fail('a throwing builder must not seed: $value'),
          (failure) => failure,
        );
        expect(failure, isA<StorageFailure>());
        expect(failure.code, 'store.seed.invalid');
        // The doc comment promises "before anything is written": seeds 0 and 1
        // built fine and must still not be in the store.
        expect(store.readAll<Product>(ProductDescriptor.instance), isEmpty);
        expect(store.revision, 0);
      },
    );

    test(
      'an unkeyable seed later in the batch writes nothing either',
      () async {
        final unkeyable = InMemoryZfaStore<Product>(
          store: store,
          descriptor: _UnkeyableProductDescriptor.instance,
        );

        final result = await unkeyable.seedMocks(
          _ProductMockData.single,
          count: 3,
        );

        expect(
          result.fold(
            (value) => fail('an unkeyable mock must not seed: $value'),
            (failure) => failure,
          ),
          isA<StorageFailure>(),
        );
        expect(store.revision, 0);
      },
    );

    test('seedMocks commits one batch: one revision bump and one onCommit event with every key', () async {
      final commits = <ZfaStoreCommit>[];
      store.onCommit((commit) => commits.add(commit));

      final result = await adapter.seedMocks(_ProductMockData.single, count: 5);
      expect(
        result.isOk,
        isTrue,
        reason: 'seeding five valid mocks must commit',
      );
      await pumpEventQueue();

      expect(
        store.revision,
        1,
        reason: 'one batch bumps the revision once, not once per seed',
      );
      expect(
        commits,
        hasLength(1),
        reason: 'one commit event for the whole batch, not one per seed',
      );
      expect(commits.single.keys, hasLength(5));
      expect(commits.single.keys.map((key) => key.principalKey), <Object>[
        'p-0',
        'p-1',
        'p-2',
        'p-3',
        'p-4',
      ]);
      expect(
        commits.single.keys.map((key) => key.kind),
        everyElement(ZfaStoreMutationKind.upsert),
      );
      expect(commits.single.revision, 1);
    });

    test('seedMocks refuses a batch whose seed 2 fails validateKey and commits nothing', () async {
      final validating = InMemoryZfaStore<Product>(
        store: store,
        descriptor: _ValidateKeyFailingProductDescriptor.instance,
      );

      final result = await validating.seedMocks(
        _ProductMockData.single,
        count: 5,
      );

      final failure = result.fold(
        (value) => fail('a batch that fails validation must refuse: $value'),
        (failure) => failure,
      );
      expect(failure, isA<StorageFailure>());
      expect(failure.code, 'store.seed.invalid');
      // All-or-nothing: seeds 0..4 never committed, not just 0..1.
      expect(store.readAll<Product>(ProductDescriptor.instance), isEmpty);
      expect(store.revision, 0);
    });

    test(
      'seedMocks with count 0 is Ok([]) and leaves the revision untouched',
      () async {
        final result = await adapter.seedMocks(
          _ProductMockData.single,
          count: 0,
        );
        expect(result.isOk, isTrue);
        expect(result.valueOrNull, isEmpty);
        expect(store.revision, 0);
      },
    );

    test(
      'a real generated <Entity>MockData.single tear-off is the seam',
      () async {
        // `CachePolicy` is not a store entity, but its generated
        // `CachePolicyMockData.single` is the exact static-namespace shape
        // `ZfaMockSeedBuilder<T>` describes. Binding the tear-off here fails to
        // compile if the generator drifts from `T Function({int seed})`.
        final ZfaMockSeedBuilder<CachePolicy> seam = CachePolicyMockData.single;

        ZfaMockSeedBuilder<T> bind<T>(ZfaMockSeedBuilder<T> builder) => builder;

        expect(bind<CachePolicy>(seam), same(seam));
        expect(seam(seed: 1), isA<CacheFirstPolicy>());
        expect(seam(seed: 2), isA<NetworkFirstPolicy>());
      },
    );
  });

  group('InMemoryZfaStore — adapter operations', () {
    test('read returns the stored entity for a present key', () async {
      store.upsert<Product>(
        ProductDescriptor.instance,
        const Product(id: 'p1', name: 'A', price: 1),
      );

      expect(
        await adapter.read('p1'),
        const Ok<Product?, AppFailure>(Product(id: 'p1', name: 'A', price: 1)),
      );
    });

    test('read reports an absent key as Ok(null)', () async {
      expect(await adapter.read('nope'), isA<Ok<Product?, AppFailure>>());
      expect(await adapter.read('nope'), const Ok<Product?, AppFailure>(null));
    });

    test('readAll returns every entity of the type', () async {
      store.upsert<Product>(
        ProductDescriptor.instance,
        const Product(id: 'p1', name: 'A', price: 1),
      );
      store.upsert<Product>(
        ProductDescriptor.instance,
        const Product(id: 'p2', name: 'B', price: 2),
      );

      final result = await adapter.readAll();
      final all = result.fold(
        (value) => value,
        (failure) => fail('readAll failed: $failure'),
      );
      expect(all, hasLength(2));
    });

    test('readAll is empty for an empty store', () async {
      final result = await adapter.readAll();
      final all = result.fold(
        (value) => value,
        (failure) => fail('readAll failed: $failure'),
      );
      expect(all, isEmpty);
    });

    test('readAll hands back an unmodifiable list', () async {
      store.upsert<Product>(
        ProductDescriptor.instance,
        const Product(id: 'p1', name: 'A', price: 1),
      );

      final result = await adapter.readAll();
      final all = result.fold(
        (value) => value,
        (failure) => fail('readAll failed: $failure'),
      );
      expect(
        () => all.add(const Product(id: 'p2', name: 'B', price: 2)),
        throwsUnsupportedError,
      );
    });

    test('upsert stores the entity and reports it', () async {
      const product = Product(id: 'p1', name: 'A', price: 1);

      expect(
        await adapter.upsert(product),
        const Ok<Product, AppFailure>(product),
      );
      expect(await adapter.read('p1'), const Ok<Product?, AppFailure>(product));
    });

    test(
      'upsert replaces an entity already stored under the same key',
      () async {
        await adapter.upsert(const Product(id: 'p1', name: 'A', price: 1));
        await adapter.upsert(const Product(id: 'p1', name: 'B', price: 2));

        expect(
          store.readAll<Product>(ProductDescriptor.instance),
          hasLength(1),
        );
        expect(
          await adapter.read('p1'),
          const Ok<Product?, AppFailure>(
            Product(id: 'p1', name: 'B', price: 2),
          ),
        );
      },
    );

    test('patch applies the patch and reports the patched entity', () async {
      store.upsert<Product>(
        ProductDescriptor.instance,
        const Product(id: 'p1', name: 'A', price: 1),
      );

      final result = await adapter.patch(
        'p1',
        const ProductPatch(<String, Object?>{'name': 'B'}),
      );
      expect(
        result,
        const Ok<Product, AppFailure>(Product(id: 'p1', name: 'B', price: 1)),
      );
      expect(
        store.read<Product>(ProductDescriptor.instance, 'p1'),
        const Product(id: 'p1', name: 'B', price: 1),
      );
    });

    test('patch on an absent key is a typed NotFoundFailure', () async {
      final result = await adapter.patch(
        'nope',
        const ProductPatch(<String, Object?>{'name': 'B'}),
      );

      final failure = result.fold(
        (value) => fail('patching an absent key must fail: $value'),
        (failure) => failure,
      );
      expect(failure, isA<NotFoundFailure>());
      expect(failure.code, 'store.missing');
    });

    test('delete removes a present entity and reports true', () async {
      store.upsert<Product>(
        ProductDescriptor.instance,
        const Product(id: 'p1', name: 'A', price: 1),
      );

      expect(await adapter.delete('p1'), const Ok<bool, AppFailure>(true));
      expect(await adapter.read('p1'), const Ok<Product?, AppFailure>(null));
    });

    test('delete reports an absent key as Ok(false)', () async {
      expect(await adapter.delete('nope'), const Ok<bool, AppFailure>(false));
    });

    test(
      'read answers a typed failure, never a throw, for an unaddressable key',
      () async {
        store.upsert<Product>(
          ProductDescriptor.instance,
          const Product(id: 'p1', name: 'A', price: 1),
        );

        // A Uri has no principal-key wire form; digesting it throws inside
        // ZfaStore, and the adapter must convert that to an Err.
        final result = await adapter.read(Uri.parse('https://example.com/x'));

        final failure = result.fold(
          (value) => fail('an unaddressable read must not succeed: $value'),
          (failure) => failure,
        );
        expect(failure, isA<StorageFailure>());
        expect(failure.code, 'store.read.unsupported');
      },
    );

    test(
      'delete answers a typed failure, never a throw, for an unaddressable key',
      () async {
        store.upsert<Product>(
          ProductDescriptor.instance,
          const Product(id: 'p1', name: 'A', price: 1),
        );

        final result = await adapter.delete(Uri.parse('https://example.com/x'));

        final failure = result.fold(
          (value) => fail('an unaddressable delete must not succeed: $value'),
          (failure) => failure,
        );
        expect(failure, isA<StorageFailure>());
        expect(failure.code, 'store.delete.unsupported');
      },
    );

    test('descriptor is the one the adapter was built over', () {
      expect(adapter.descriptor, same(ProductDescriptor.instance));
    });

    test(
      'upsert answers a typed failure when the descriptor cannot key',
      () async {
        final unkeyable = InMemoryZfaStore<Product>(
          store: store,
          descriptor: _UnkeyableProductDescriptor.instance,
        );

        final result = await unkeyable.upsert(
          const Product(id: 'p1', name: 'A', price: 1),
        );

        final failure = result.fold(
          (value) => fail('an unkeyable upsert must not succeed: $value'),
          (failure) => failure,
        );
        expect(failure, isA<StorageFailure>());
        expect(failure.code, 'store.upsert.unsupported');
        expect(store.readAll<Product>(ProductDescriptor.instance), isEmpty);
        expect(store.revision, 0);
      },
    );

    test('patch answers a typed failure for a wire-shaped bad value', () async {
      store.upsert<Product>(
        ProductDescriptor.instance,
        const Product(id: 'p1', name: 'A', price: 1),
      );

      // `ProductPatch.apply` casts `changes['price']` to `num?`, so a decoded
      // `String` throws a `TypeError` inside `descriptor.applyPatch`.
      final result = await adapter.patch(
        'p1',
        const ProductPatch(<String, Object?>{'price': 'not-a-number'}),
      );

      final failure = result.fold(
        (value) => fail('a type-mismatched patch must not succeed: $value'),
        (failure) => failure,
      );
      expect(failure, isA<StorageFailure>());
      expect(failure.code, 'store.patch.invalid');
      expect(
        store.read<Product>(ProductDescriptor.instance, 'p1'),
        const Product(id: 'p1', name: 'A', price: 1),
      );
    });

    test('batch commits the staged writes as one store change', () async {
      final result = await adapter.batch((batch) {
        batch.upsert<Product>(
          ProductDescriptor.instance,
          const Product(id: 'p1', name: 'A', price: 1),
        );
        batch.upsert<Product>(
          ProductDescriptor.instance,
          const Product(id: 'p2', name: 'B', price: 2),
        );
      });

      final mutation = result.fold(
        (value) => value,
        (failure) => fail('batch failed: $failure'),
      );
      expect(mutation.applied, 2);
      expect(mutation.entries.map((entry) => entry.key), <Object>['p1', 'p2']);
      expect(store.readAll<Product>(ProductDescriptor.instance), hasLength(2));
      expect(store.revision, 1, reason: 'one bump for the whole batch');
    });

    test(
      'batch applies nothing when a staged operation fails validation',
      () async {
        final result = await adapter.batch((batch) {
          batch.upsert<Product>(
            ProductDescriptor.instance,
            const Product(id: 'p1', name: 'A', price: 1),
          );
          batch.upsert<Product>(
            const ProductDescriptor(invalidKey: true),
            const Product(id: 'p2', name: 'B', price: 2),
          );
        });

        expect(result.isErr, isTrue);
        expect(result.errorOrNull?.code, 'store.batch.invalid');
        expect(store.readAll<Product>(ProductDescriptor.instance), isEmpty);
        expect(store.revision, 0);
      },
    );

    test(
      'batch answers a typed failure, never a throw, on a disposed store',
      () async {
        store.dispose();

        final result = await adapter.batch((batch) {
          batch.upsert<Product>(
            ProductDescriptor.instance,
            const Product(id: 'p1', name: 'A', price: 1),
          );
        });

        final failure = result.fold(
          (value) => fail('a disposed store must not accept a batch: $value'),
          (failure) => failure,
        );
        expect(failure, isA<StorageFailure>());
        expect(failure.code, 'store.batch.failed');
      },
    );

    test('batch answers a StorageFailure when the callback throws an '
        'unprintable error', () async {
      final result = await adapter.batch((batch) {
        throw const _UnprintableError();
      });

      final failure = result.fold(
        (value) => fail('an unprintable error must not succeed: $value'),
        (failure) => failure,
      );
      expect(failure, isA<StorageFailure>());
      expect(failure.code, 'store.batch.failed');
    });
  });

  group('InMemoryZfaStore — compareAndSet', () {
    const original = Product(id: 'p1', name: 'A', price: 1);
    const claimed = Product(id: 'p1', name: 'A-claimed', price: 1);

    test('inserts when the predicate accepts an absent key', () async {
      final result = await adapter.compareAndSet(
        'p1',
        (current) => current == null,
        (current) => original,
      );

      expect(result, const Ok<Product?, AppFailure>(original));
      expect(store.read<Product>(ProductDescriptor.instance, 'p1'), original);
    });

    test(
      'replaces the entity the predicate accepts, handing both callbacks the '
      'current value',
      () async {
        await adapter.upsert(original);
        Product? predicateSaw;
        Product? nextSaw;

        final result = await adapter.compareAndSet(
          'p1',
          (current) {
            predicateSaw = current;
            return current == original;
          },
          (current) {
            nextSaw = current;
            return claimed;
          },
        );

        expect(result, const Ok<Product?, AppFailure>(claimed));
        expect(predicateSaw, original);
        expect(nextSaw, original);
        expect(store.read<Product>(ProductDescriptor.instance, 'p1'), claimed);
      },
    );

    test('refuses without writing and without building a next value', () async {
      await adapter.upsert(original);
      var built = false;

      final result = await adapter.compareAndSet('p1', (current) => false, (
        current,
      ) {
        built = true;
        return claimed;
      });

      expect(result, const Ok<Product?, AppFailure>(null));
      expect(built, isFalse);
      expect(store.read<Product>(ProductDescriptor.instance, 'p1'), original);
      expect(store.revision, 1, reason: 'a refusal is not a mutation');
    });

    test(
      'folds a throwing predicate into a typed failure and writes nothing',
      () async {
        await adapter.upsert(original);

        final result = await adapter.compareAndSet(
          'p1',
          (current) => throw StateError('predicate refused'),
          (current) => claimed,
        );

        final failure = result.fold(
          (value) => fail('a throwing predicate must not succeed: $value'),
          (failure) => failure,
        );
        expect(failure, isA<StorageFailure>());
        expect(failure.code, 'store.cas.invalid');
        expect(store.read<Product>(ProductDescriptor.instance, 'p1'), original);
      },
    );

    test(
      'folds a throwing next builder into a typed failure and writes nothing',
      () async {
        await adapter.upsert(original);

        final result = await adapter.compareAndSet(
          'p1',
          (current) => true,
          (current) => throw StateError('builder refused'),
        );

        final failure = result.fold(
          (value) => fail('a throwing next must not succeed: $value'),
          (failure) => failure,
        );
        expect(failure, isA<StorageFailure>());
        expect(failure.code, 'store.cas.invalid');
        expect(store.read<Product>(ProductDescriptor.instance, 'p1'), original);
      },
    );

    test('refuses a next value keyed elsewhere and writes nothing', () async {
      await adapter.upsert(original);

      final result = await adapter.compareAndSet(
        'p1',
        (current) => true,
        (current) => const Product(id: 'p2', name: 'other', price: 2),
      );

      final failure = result.fold(
        (value) => fail('a key-drifting next must not succeed: $value'),
        (failure) => failure,
      );
      expect(failure, isA<StorageFailure>());
      expect(failure.code, 'store.cas.key');
      expect(store.read<Product>(ProductDescriptor.instance, 'p1'), original);
      expect(store.read<Product>(ProductDescriptor.instance, 'p2'), isNull);
    });

    test(
      'answers a typed failure, never a throw, for an unaddressable key',
      () async {
        final result = await adapter.compareAndSet(
          Uri.parse('https://example.com/x'),
          (current) => true,
          (current) => original,
        );

        final failure = result.fold(
          (value) => fail('an unaddressable compare must not succeed: $value'),
          (failure) => failure,
        );
        expect(failure, isA<StorageFailure>());
        expect(failure.code, 'store.cas.unsupported');
      },
    );

    test('lets exactly one of many racing claims win', () async {
      await adapter.upsert(original);

      final results = await Future.wait(<Future<Result<Product?, AppFailure>>>[
        for (var attempt = 0; attempt < 8; attempt++)
          adapter.compareAndSet(
            'p1',
            (current) => current == original,
            (current) => claimed,
          ),
      ]);

      final winners = results
          .where((result) => result.isOk && result.valueOrNull != null)
          .length;
      expect(winners, 1, reason: 'the check and the write must not interleave');
      expect(store.read<Product>(ProductDescriptor.instance, 'p1'), claimed);
    });

    test(
      'does not subscribe the calling node to the read it performs',
      () async {
        var evaluations = 0;
        final effect = ZfaEffect(store, () {
          evaluations++;
          unawaited(
            adapter.compareAndSet(
              'p1',
              (current) => false,
              (current) => original,
            ),
          );
        });
        await pumpEventQueue();
        final before = evaluations;

        store.upsert<Product>(ProductDescriptor.instance, original);
        await pumpEventQueue();

        expect(
          evaluations,
          before,
          reason: 'a conditional write must not track its own read',
        );
        effect.dispose();
      },
    );
  });

  group('InMemoryZfaStore — query, watch, load and dispose', () {
    setUp(() {
      store.upsert<Product>(
        ProductDescriptor.instance,
        const Product(id: 'p1', name: 'A', price: 1),
      );
      store.upsert<Product>(
        ProductDescriptor.instance,
        const Product(id: 'p2', name: 'B', price: 2),
      );
    });

    test('readCandidates materializes the plan selection', () {
      final plan = ZfaQueryPlan<Product>.scan(ProductDescriptor.instance);
      expect(store.readCandidates(plan), <Product>[
        const Product(id: 'p1', name: 'A', price: 1),
        const Product(id: 'p2', name: 'B', price: 2),
      ]);
    });

    test('query with no filter returns every entity of the type', () {
      expect(adapter.query().all(), <Product>[
        const Product(id: 'p1', name: 'A', price: 1),
        const Product(id: 'p2', name: 'B', price: 2),
      ]);
    });

    test('query with a where filter returns only matching entities', () {
      final filter = ProductFields.id.equals('p2');
      expect(adapter.query(where: filter).all(), <Product>[
        const Product(id: 'p2', name: 'B', price: 2),
      ]);
    });

    test('query with a filter matching nothing returns an empty result (coverage guard)', () {
      // Guards the InMemoryZfaStore.query ternary (the lines the coverage gate
      // reported): the non-null branch applies the filter (empty result here)
      // and the null branch returns the base query.
      expect(
        adapter.query(where: ProductFields.id.equals('no-such-id')).all(),
        isEmpty,
      );
      expect(adapter.query().all(), hasLength(2));
    });

    test('watch emits the current entities on listen', () async {
      final iterator = StreamIterator<List<Product>>(adapter.watch());
      await iterator.moveNext();
      expect(iterator.current, <Product>[
        const Product(id: 'p1', name: 'A', price: 1),
        const Product(id: 'p2', name: 'B', price: 2),
      ]);
      await iterator.cancel();
    });

    test('watch emits again after every store mutation', () async {
      final iterator = StreamIterator<List<Product>>(adapter.watch());
      await iterator.moveNext();

      store.upsert<Product>(
        ProductDescriptor.instance,
        const Product(id: 'p3', name: 'C', price: 3),
      );
      await iterator.moveNext();
      expect(iterator.current, hasLength(3));

      store.delete<Product>(ProductDescriptor.instance, 'p1');
      await iterator.moveNext();
      expect(iterator.current, <Product>[
        const Product(id: 'p2', name: 'B', price: 2),
        const Product(id: 'p3', name: 'C', price: 3),
      ]);
      await iterator.cancel();
    });

    test('watch applies the where filter to every emission', () async {
      final filter = ProductFields.id.equals('p1');
      final iterator = StreamIterator<List<Product>>(
        adapter.watch(where: filter),
      );
      await iterator.moveNext();
      expect(iterator.current, <Product>[
        const Product(id: 'p1', name: 'A', price: 1),
      ]);

      store.upsert<Product>(
        ProductDescriptor.instance,
        const Product(id: 'p1', name: 'A2', price: 10),
      );
      await iterator.moveNext();
      expect(iterator.current, <Product>[
        const Product(id: 'p1', name: 'A2', price: 10),
      ]);
      await iterator.cancel();
    });

    test('cancelling a watch detaches it from the store', () async {
      final events = <List<Product>>[];
      final subscription = adapter.watch().listen(events.add);
      await pumpEventQueue();
      expect(events, hasLength(1));

      await subscription.cancel();
      store.upsert<Product>(
        ProductDescriptor.instance,
        const Product(id: 'p3', name: 'C', price: 3),
      );
      await pumpEventQueue();
      expect(events, hasLength(1));
    });

    test('cancelling a watch closes its controller', () async {
      final events = <List<Product>>[];
      final errors = <Object>[];
      late StreamSubscription<List<Product>> subscription;
      var cancelNext = false;
      // The store dispatches over a snapshot of its listeners, so a listener
      // that cancels the watch mid-dispatch is removed from the live list
      // while the watch's emit still runs from that snapshot. The controller
      // must be closed by then: the in-flight add is refused instead of
      // buffered on a stream nobody can listen to again.
      store.onChange(() {
        if (!cancelNext) return;
        cancelNext = false;
        unawaited(subscription.cancel());
      });
      subscription = adapter.watch().listen(events.add);
      await pumpEventQueue();
      expect(events, hasLength(1));

      cancelNext = true;
      runZonedGuarded(() {
        store.upsert<Product>(
          ProductDescriptor.instance,
          const Product(id: 'p3', name: 'C', price: 3),
        );
      }, (error, _) => errors.add(error));
      await pumpEventQueue();

      expect(events, hasLength(1));
      expect(errors, <Object>[isA<StateError>()]);
    });

    test('a watch stream is single-subscription', () async {
      final stream = adapter.watch();
      final first = stream.listen((_) {});
      expect(() => stream.listen((_) {}), throwsStateError);
      await first.cancel();
    });

    test(
      'cancelling a debounced watchQuery cancels its pending timer',
      () async {
        final events = <List<Product>>[];
        final subscription = adapter
            .watchQuery(
              adapter.query(),
              debounce: const Duration(milliseconds: 100),
            )
            .listen(events.add);
        await pumpEventQueue();
        expect(events, hasLength(1), reason: 'the initial window is emitted');

        store.upsert<Product>(
          ProductDescriptor.instance,
          const Product(id: 'p3', name: 'C', price: 3),
        );
        // The mutation scheduled the debounce timer; cancel before it fires. A
        // timer left pending would fire emit() on a detached watch (null).
        await subscription.cancel();
        await Future<void>.delayed(const Duration(milliseconds: 150));
        expect(events, hasLength(1), reason: 'a cancelled watch emits nothing');
      },
    );

    test(
      'mid-dispatch cancel of a zero-debounce watchQuery throws no TypeError',
      () async {
        final events = <List<Product>>[];
        final errors = <Object>[];
        final subscription = adapter
            .watchQuery(adapter.query())
            .listen(events.add);
        await pumpEventQueue();
        expect(events, hasLength(1), reason: 'the initial window is emitted');

        // Cancel from a store change listener: the store dispatches over a
        // snapshot, so the cancelled watch's own schedule still runs from that
        // snapshot after onCancel detached it. That must not reach for the
        // disposed watch (`watch!.value` on null) nor emit.
        var cancelNext = false;
        store.onChange(() {
          if (!cancelNext) return;
          cancelNext = false;
          unawaited(subscription.cancel());
        });

        cancelNext = true;
        runZonedGuarded(() {
          store.upsert<Product>(
            ProductDescriptor.instance,
            const Product(id: 'p3', name: 'C', price: 3),
          );
        }, (error, _) => errors.add(error));
        await pumpEventQueue();

        expect(
          errors,
          isEmpty,
          reason: 'a mid-dispatch cancel must not throw through the watch',
        );

        // The subscription is detached: a later mutation emits nothing.
        final afterCancel = events.length;
        store.upsert<Product>(
          ProductDescriptor.instance,
          const Product(id: 'p4', name: 'D', price: 4),
        );
        await pumpEventQueue();
        expect(
          events.length,
          afterCancel,
          reason: 'a cancelled watchQuery must not emit again',
        );
      },
    );

    test('mid-dispatch cancel of a debounced watchQuery throws no TypeError '
        'and arms no zombie timer', () async {
      final events = <List<Product>>[];
      final errors = <Object>[];
      final subscription = adapter
          .watchQuery(
            adapter.query(),
            debounce: const Duration(milliseconds: 100),
          )
          .listen(events.add);
      await pumpEventQueue();
      expect(events, hasLength(1), reason: 'the initial window is emitted');

      var cancelNext = false;
      store.onChange(() {
        if (!cancelNext) return;
        cancelNext = false;
        unawaited(subscription.cancel());
      });

      cancelNext = true;
      runZonedGuarded(() {
        store.upsert<Product>(
          ProductDescriptor.instance,
          const Product(id: 'p3', name: 'C', price: 3),
        );
      }, (error, _) => errors.add(error));

      // The dispatch has settled; 250ms is past the 100ms debounce window,
      // so a timer re-armed by the cancelled watch would have fired and
      // thrown on the detached watch here.
      await Future<void>.delayed(const Duration(milliseconds: 250));
      await pumpEventQueue();

      expect(
        errors,
        isEmpty,
        reason: 'a cancelled debounced watchQuery must not throw',
      );
      expect(
        events,
        hasLength(1),
        reason:
            'a cancelled debounced watchQuery emits nothing, not even '
            'from a zombie timer',
      );
      await subscription.cancel();
    });

    test('an unrelated entity type mutation does not reset the watchQuery '
        'debounce', () async {
      // A store holding two entity types: the watchQuery is on Product, the
      // unrelated mutation is a Gadget write. The bug drove the debounce
      // from a global `_store.onChange`, so the Gadget write restarted the
      // timer; the fix drives it from a query-scoped effect on the watch.
      final twoTypeStore = ZfaStore(
        registry: ZfaTypeRegistry(<ZorphyEntityDescriptor>[
          ProductDescriptor.instance,
          GadgetDescriptor.instance,
        ]),
      );
      final twoTypeAdapter = InMemoryZfaStore<Product>(
        store: twoTypeStore,
        descriptor: ProductDescriptor.instance,
      );
      twoTypeStore.upsert<Product>(
        ProductDescriptor.instance,
        const Product(id: 'p1', name: 'A', price: 1),
      );

      final events = <List<Product>>[];
      final subscription = twoTypeAdapter
          .watchQuery(
            twoTypeAdapter.query(where: ProductFields.name.equals('A')),
            debounce: const Duration(milliseconds: 800),
          )
          .listen(events.add);
      await pumpEventQueue();
      expect(events, hasLength(1), reason: 'the initial window is emitted');

      // A scoped change schedules an emission 800ms out (t=0 -> t=800).
      twoTypeStore.upsert<Product>(
        ProductDescriptor.instance,
        const Product(id: 'p1', name: 'A', price: 99),
      );
      // Inside the window, an unrelated Gadget write. The old global
      // onChange restarted the debounce (emission would land t=1100); the
      // query-scoped effect must leave the t=800 schedule intact.
      await Future<void>.delayed(const Duration(milliseconds: 300));
      twoTypeStore.upsert<Gadget>(
        GadgetDescriptor.instance,
        const Gadget(id: 'g1', label: 'gadget'),
      );

      // t=950: the fixed code emitted at t=800, the buggy one not until
      // t=1100. The scoped emission must already have landed.
      await Future<void>.delayed(const Duration(milliseconds: 650));
      await pumpEventQueue();
      expect(
        events,
        hasLength(2),
        reason:
            'an unrelated entity type mutation must not reset the '
            'watchQuery debounce',
      );
      await subscription.cancel();
    });

    test('a paused watchQuery defers emissions and flushes the pending window '
        'on resume', () async {
      // Pins the paused/pending path of the refactored onResume/emit: a
      // window change while paused sets the single pending flag and emits
      // nothing, and resume flushes the pending window once.
      final events = <List<Product>>[];
      final subscription = adapter
          .watchQuery(adapter.query())
          .listen(events.add);
      await pumpEventQueue();
      expect(events, hasLength(1), reason: 'the initial window is emitted');

      subscription.pause();
      store.upsert<Product>(
        ProductDescriptor.instance,
        const Product(id: 'p3', name: 'C', price: 3),
      );
      await pumpEventQueue();
      expect(
        events,
        hasLength(1),
        reason: 'a paused watchQuery emits nothing while paused',
      );

      subscription.resume();
      await pumpEventQueue();
      expect(
        events,
        hasLength(2),
        reason: 'resume flushes the pending window exactly once',
      );
      expect(events.last, hasLength(3));
      await subscription.cancel();
    });

    test('load returns every entity like readAll', () async {
      final loaded = await adapter.load();
      final all = await adapter.readAll();
      expect(loaded.valueOrNull, all.valueOrNull);
    });

    test('dispose completes and is idempotent', () async {
      await adapter.dispose();
      await adapter.dispose();
    });

    test('dispose detaches each watch listener from the store', () async {
      final events = <List<Product>>[];
      adapter.watch().listen(events.add);
      await pumpEventQueue();
      expect(events, hasLength(1));

      await adapter.dispose();
      // The watch's store listener was stopped: a mutation after dispose
      // never reaches the closed controller.
      store.upsert<Product>(
        ProductDescriptor.instance,
        const Product(id: 'p4', name: 'D', price: 4),
      );
      await pumpEventQueue();
      expect(events, hasLength(1));
    });

    test('a watch created after dispose is already done', () async {
      await adapter.dispose();
      final events = <List<Product>>[];
      final done = Completer<void>();
      adapter.watch().listen(events.add, onDone: done.complete);
      await done.future.timeout(const Duration(seconds: 5));
      expect(events, isEmpty);
    });

    test('cancelling a watch stops the store listener', () async {
      final evaluations = <int>[0];
      final filter = countingNameField(evaluations).equals('A');
      final subscription = adapter.watch(where: filter).listen((_) {});
      await pumpEventQueue();
      final before = evaluations[0];
      expect(before, greaterThan(0));

      await subscription.cancel();
      store.upsert<Product>(
        ProductDescriptor.instance,
        const Product(id: 'p3', name: 'A', price: 3),
      );
      await pumpEventQueue();
      expect(
        evaluations[0],
        before,
        reason: 'a cancelled watch must not keep evaluating its filter',
      );
    });

    test('cancelling a watchQuery stops the store listener', () async {
      final evaluations = <int>[0];
      final filter = countingNameField(evaluations).equals('A');
      final subscription = adapter
          .watchQuery(adapter.query(where: filter))
          .listen((_) {});
      await pumpEventQueue();
      final before = evaluations[0];
      expect(before, greaterThan(0));

      await subscription.cancel();
      store.upsert<Product>(
        ProductDescriptor.instance,
        const Product(id: 'p3', name: 'A', price: 3),
      );
      await pumpEventQueue();
      expect(
        evaluations[0],
        before,
        reason: 'a cancelled watchQuery must not keep evaluating its query',
      );
    });

    test('dispose completes every live watch stream', () async {
      final done = Completer<void>();
      adapter.watch().listen((_) {}, onDone: done.complete);
      await pumpEventQueue();

      await adapter.dispose();
      await done.future.timeout(const Duration(seconds: 5));
    });
  });
}

/// A descriptor that delegates every member to [ProductDescriptor] but throws
/// when asked for an entity's principal key — the shape of a mis-wired
/// generated descriptor. It pins ZFC-012's fail-closed seeding: a mock the
/// descriptor cannot key is refused with a typed failure, never stored under a
/// bogus slot.
final class _UnkeyableProductDescriptor
    with SingleKeyDescriptorDoubles<Product>
    implements ZorphyEntityDescriptor<Product> {
  const _UnkeyableProductDescriptor();

  static const _UnkeyableProductDescriptor instance =
      _UnkeyableProductDescriptor();

  static const ProductDescriptor _inner = ProductDescriptor.instance;

  @override
  String get typeName => _inner.typeName;

  @override
  int get schemaVersion => _inner.schemaVersion;

  @override
  Map<String, Object?> Function(Map<String, Object?> _, int _)?
  get migrateWire => _inner.migrateWire;

  @override
  Field<Product, Object?> get principalKeyField => _inner.principalKeyField;

  @override
  List<Field<Product, Object?>> get fields => _inner.fields;

  @override
  ZorphyPatch<Product> diff(Product previous, Product next) =>
      _inner.diff(previous, next);

  @override
  Product applyPatch(Product entity, ZorphyPatch<Product> patch) =>
      _inner.applyPatch(entity, patch);

  @override
  Map<String, Object?> toWire(Product entity) => _inner.toWire(entity);

  @override
  ZorphyBoundaryResult<Product> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
  }) => _inner.fromWire(raw, mode: mode);

  @override
  Object principalKeyOf(Product entity) =>
      throw StateError('principal key is not resolvable');

  @override
  Field<Product, Object?>? fieldByPath(String jsonPointer) =>
      _inner.fieldByPath(jsonPointer);

  @override
  Set<String> conflictingPaths(
    ZorphyPatch<Product> a,
    ZorphyPatch<Product> b,
  ) => _inner.conflictingPaths(a, b);

  @override
  ZorphyPatch<Product> composePatches(
    ZorphyPatch<Product> base,
    ZorphyPatch<Product> next,
  ) => _inner.composePatches(base, next);
}

/// A descriptor that delegates every member to [ProductDescriptor] but refuses
/// to key the entity `id: 'p-2'`: the shape of a seed that passes the
/// pre-write principal-key resolution but fails `validateKey`, which is the
/// mid-batch refusal [InMemoryZfaStore.seedMocks] must turn into a typed
/// failure with zero rows committed.
final class _ValidateKeyFailingProductDescriptor
    with SingleKeyDescriptorDoubles<Product>
    implements ZorphyEntityDescriptor<Product> {
  const _ValidateKeyFailingProductDescriptor();

  static const _ValidateKeyFailingProductDescriptor instance =
      _ValidateKeyFailingProductDescriptor();

  static const ProductDescriptor _inner = ProductDescriptor.instance;

  @override
  String get typeName => _inner.typeName;

  @override
  int get schemaVersion => _inner.schemaVersion;

  @override
  Map<String, Object?> Function(Map<String, Object?> _, int _)?
  get migrateWire => _inner.migrateWire;

  @override
  Field<Product, Object?> get principalKeyField => _inner.principalKeyField;

  @override
  List<Field<Product, Object?>> get fields => _inner.fields;

  @override
  ZorphyPatch<Product> diff(Product previous, Product next) =>
      _inner.diff(previous, next);

  @override
  Product applyPatch(Product entity, ZorphyPatch<Product> patch) =>
      _inner.applyPatch(entity, patch);

  @override
  Map<String, Object?> toWire(Product entity) => _inner.toWire(entity);

  @override
  ZorphyBoundaryResult<Product> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
  }) => _inner.fromWire(raw, mode: mode);

  @override
  Object principalKeyOf(Product entity) => _inner.principalKeyOf(entity);

  @override
  Field<Product, Object?>? fieldByPath(String jsonPointer) =>
      _inner.fieldByPath(jsonPointer);

  @override
  Set<String> conflictingPaths(
    ZorphyPatch<Product> a,
    ZorphyPatch<Product> b,
  ) => _inner.conflictingPaths(a, b);

  @override
  ZorphyPatch<Product> composePatches(
    ZorphyPatch<Product> base,
    ZorphyPatch<Product> next,
  ) => _inner.composePatches(base, next);

  @override
  ZorphyBoundaryResult<void> validateKey(Product entity) => entity.id == 'p-2'
      ? BoundaryErr<void>(
          targetType: _inner.typeName,
          violations: <FieldViolation>[
            FieldViolation(
              path: '/id',
              expected: 'a key the descriptor accepts',
              actual: entity.id,
              code: 'rejected_principal_key',
            ),
          ],
        )
      : const BoundaryOk<void>(null);
}
