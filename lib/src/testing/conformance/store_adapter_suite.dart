import 'dart:async';

import 'package:zorphy_annotation/zorphy_annotation.dart';

import '../../durable/store/zfa_store_adapter.dart';
import '../../runtime/failure/app_failure.dart';
import '../../runtime/failure/result.dart';
import 'harness.dart';
import '../../durable/store/zfa_principal_key.dart';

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
void runStoreAdapterConformanceSuite<T extends ZorphyEntityBase<Object?>>({
  required ZfaConformanceHarness harness,
  required ZfaStoreAdapter<T> Function() createAdapter,
  required T Function(int seed) buildEntity,
  required ZorphyPatch<T> Function(T entity) buildPatch,
  required ZorphyFilter<T> Function(T entity) buildFilter,
}) {
  harness.group('ZfaStoreAdapter conformance suite', () {
    /// Builds the adapter under test and, when the runner offers a teardown
    /// hook, disposes it after the case: a backend holding real handles must
    /// not leak one per test.
    ZfaStoreAdapter<T> create() {
      final adapter = createAdapter();
      harness.addTearDown?.call(adapter.dispose);
      return adapter;
    }

    List<T> sorted(ZfaStoreAdapter<T> adapter, Iterable<T> entities) {
      final out = List<T>.of(entities);
      out.sort(
        (a, b) => adapter.descriptor
            .zfaPrincipalKeyOf(a)
            .toString()
            .compareTo(adapter.descriptor.zfaPrincipalKeyOf(b).toString()),
      );
      return out;
    }

    harness.test('read of an absent key is a null success', () async {
      final adapter = create();
      final key = adapter.descriptor.zfaPrincipalKeyOf(buildEntity(0));
      harness.expectNull(
        _value(harness, await adapter.read(key), 'read'),
        reason: 'reading an absent key must answer a null success',
      );
    });

    harness.test('upsert round trips through read and readAll', () async {
      final adapter = create();
      final entity = buildEntity(0);
      final upserted = _value(harness, await adapter.upsert(entity), 'upsert');
      final read = _value(
        harness,
        await adapter.read(adapter.descriptor.zfaPrincipalKeyOf(entity)),
        'read',
      );
      final all = _value(harness, await adapter.readAll(), 'readAll');
      harness.expectEqual(
        <Object?>[upserted, read, all],
        <Object?>[
          entity,
          entity,
          <T>[entity],
        ],
        reason: 'upsert, read and readAll must agree on the stored entity',
      );
    });

    harness.test('patch applies to the stored entity', () async {
      final adapter = create();
      final before = buildEntity(0);
      final patch = buildPatch(before);
      final expected = adapter.descriptor.applyPatch(before, patch);
      await adapter.upsert(before);
      final patched = _value(
        harness,
        await adapter.patch(
          adapter.descriptor.zfaPrincipalKeyOf(before),
          patch,
        ),
        'patch',
      );
      harness.expectEqual(
        patched,
        expected,
        reason: 'patch must answer the patched entity',
      );
    });

    harness.test('delete reports presence and removes the entity', () async {
      final adapter = create();
      final entity = buildEntity(0);
      final key = adapter.descriptor.zfaPrincipalKeyOf(entity);
      await adapter.upsert(entity);
      final removed = _value(harness, await adapter.delete(key), 'delete');
      final again = _value(harness, await adapter.delete(key), 'delete');
      final read = _value(harness, await adapter.read(key), 'read');
      harness.expectEqual(
        <Object?>[removed, again, read],
        <Object?>[true, false, null],
        reason: 'delete must report presence once and remove the entity',
      );
    });

    // One staged write per case, not two in one: a backend that keeps the
    // staged set on a throw is only pinned write-by-write when each case
    // stages exactly the write its assertion is about. With both staged in
    // one case, keeping either one alone is enough to fail it, and the other
    // write's rollback is never observed.
    harness.test(
      'batch rolls back a staged upsert when the callback throws',
      () async {
        final adapter = create();
        final before = _value(harness, await adapter.readAll(), 'readAll');

        final result = await adapter.batch((batch) {
          batch.upsert(adapter.descriptor, buildEntity(1));
          throw StateError('the caller threw inside the batch');
        });

        final failure = result.errorOrNull as AppFailure;
        harness.expectTrue(
          failure.message.contains('the caller threw inside the batch'),
          reason:
              'the callback error is carried into the failure, '
              'got $failure',
        );
        final after = _value(harness, await adapter.readAll(), 'readAll');
        harness.expectEqual(
          sorted(adapter, after),
          sorted(adapter, before),
          reason: 'a throwing callback must leave the store exactly as it was',
        );
      },
    );

    harness.test(
      'batch rolls back a staged patch when the callback throws',
      () async {
        final adapter = create();
        final kept = buildEntity(0);
        _value(harness, await adapter.upsert(kept), 'upsert');
        final before = _value(harness, await adapter.readAll(), 'readAll');

        final result = await adapter.batch((batch) {
          batch.patch(
            adapter.descriptor,
            adapter.descriptor.zfaPrincipalKeyOf(kept),
            buildPatch(kept),
          );
          throw StateError('the caller threw inside the batch');
        });

        final failure = result.errorOrNull as AppFailure;
        harness.expectTrue(
          failure.message.contains('the caller threw inside the batch'),
          reason:
              'the callback error is carried into the failure, '
              'got $failure',
        );
        final after = _value(harness, await adapter.readAll(), 'readAll');
        harness.expectEqual(
          sorted(adapter, after),
          sorted(adapter, before),
          reason: 'a throwing callback must leave the store exactly as it was',
        );
      },
    );

    harness.test(
      'compareAndSet inserts when the predicate accepts an absent key',
      () async {
        final adapter = create();
        final entity = buildEntity(0);
        final key = adapter.descriptor.zfaPrincipalKeyOf(entity);
        T? predicateSaw;
        T? nextSaw;

        final stored = _value(
          harness,
          await adapter.compareAndSet(
            key,
            (current) {
              predicateSaw = current;
              return current == null;
            },
            (current) {
              nextSaw = current;
              return entity;
            },
          ),
          'compareAndSet',
        );

        harness.expectEqual(
          stored,
          entity,
          reason: 'a compareAndSet the predicate accepts stores its next value',
        );
        harness.expectNull(
          predicateSaw,
          reason: 'the predicate must see the absent current value',
        );
        harness.expectNull(
          nextSaw,
          reason: 'next must see the same current value the predicate did',
        );
        harness.expectEqual(
          _value(harness, await adapter.read(key), 'read'),
          entity,
          reason: 'the accepted swap must be readable under its key',
        );
      },
    );

    harness.test(
      'compareAndSet replaces the entity the predicate accepts',
      () async {
        final adapter = create();
        final before = buildEntity(0);
        final patch = buildPatch(before);
        final after = adapter.descriptor.applyPatch(before, patch);
        _value(harness, await adapter.upsert(before), 'upsert');
        final key = adapter.descriptor.zfaPrincipalKeyOf(before);

        final stored = _value(
          harness,
          await adapter.compareAndSet(
            key,
            (current) => current == before,
            (current) => adapter.descriptor.applyPatch(current!, patch),
          ),
          'compareAndSet',
        );

        harness.expectEqual(
          stored,
          after,
          reason: 'the swap must answer the entity it stored',
        );
        harness.expectEqual(
          _value(harness, await adapter.read(key), 'read'),
          after,
          reason: 'the swapped entity must replace the stored one',
        );
      },
    );

    harness.test(
      'compareAndSet refuses without writing and without building a next '
      'value',
      () async {
        final adapter = create();
        final entity = buildEntity(0);
        _value(harness, await adapter.upsert(entity), 'upsert');
        final key = adapter.descriptor.zfaPrincipalKeyOf(entity);
        var built = false;

        final refused = _value(
          harness,
          await adapter.compareAndSet(key, (current) => false, (current) {
            built = true;
            return current!;
          }),
          'compareAndSet',
        );

        harness.expectNull(
          refused,
          reason: 'a refusal answers null, never a value',
        );
        harness.expectFalse(
          built,
          reason: 'next must not run when the predicate refuses',
        );
        harness.expectEqual(
          _value(harness, await adapter.read(key), 'read'),
          entity,
          reason: 'a refusal must not write',
        );
      },
    );

    harness.test(
      'compareAndSet folds a throwing predicate into an Err and writes '
      'nothing',
      () async {
        final adapter = create();
        final entity = buildEntity(0);
        _value(harness, await adapter.upsert(entity), 'upsert');
        final key = adapter.descriptor.zfaPrincipalKeyOf(entity);

        final result = await adapter.compareAndSet(
          key,
          (current) => throw StateError('the predicate threw'),
          (current) => current!,
        );

        harness.expectEqual(
          result.isErr,
          true,
          reason: 'a throwing predicate must answer an Err, got $result',
        );
        harness.expectEqual(
          _value(harness, await adapter.read(key), 'read'),
          entity,
          reason: 'a failed compare must not write',
        );
      },
    );

    harness.test(
      'compareAndSet folds a throwing next builder into an Err and writes '
      'nothing',
      () async {
        final adapter = create();
        final entity = buildEntity(0);
        _value(harness, await adapter.upsert(entity), 'upsert');
        final key = adapter.descriptor.zfaPrincipalKeyOf(entity);

        final result = await adapter.compareAndSet(
          key,
          (current) => true,
          (current) => throw StateError('the builder threw'),
        );

        harness.expectEqual(
          result.isErr,
          true,
          reason: 'a throwing next must answer an Err, got $result',
        );
        harness.expectEqual(
          _value(harness, await adapter.read(key), 'read'),
          entity,
          reason: 'a failed swap must not write',
        );
      },
    );

    harness.test(
      'compareAndSet refuses a next value keyed elsewhere and writes nothing',
      () async {
        final adapter = create();
        final entity = buildEntity(0);
        final other = buildEntity(1);
        _value(harness, await adapter.upsert(entity), 'upsert');
        final key = adapter.descriptor.zfaPrincipalKeyOf(entity);
        final otherKey = adapter.descriptor.zfaPrincipalKeyOf(other);

        final result = await adapter.compareAndSet(
          key,
          (current) => true,
          (current) => other,
        );

        harness.expectEqual(
          result.errorOrNull?.code,
          'store.cas.key',
          reason: 'a next keyed elsewhere must be refused with store.cas.key',
        );
        harness.expectEqual(
          _value(harness, await adapter.read(key), 'read'),
          entity,
          reason: 'the refused swap must leave the row under key untouched',
        );
        harness.expectNull(
          _value(harness, await adapter.read(otherKey), 'read'),
          reason: 'the refused swap must not write the replacement key',
        );
      },
    );

    harness.test(
      'compareAndSet answers an Err, never a throw, for an unaddressable key',
      () async {
        final adapter = create();
        Result<T?, AppFailure>? result;
        try {
          result = await adapter.compareAndSet(
            Uri.parse('https://example.com/unaddressable'),
            (current) => true,
            (current) => buildEntity(0),
          );
        } on Object catch (error) {
          harness.fail(
            'compareAndSet threw "$error" for an unaddressable key; '
            'the adapter contract answers an Err',
          );
        }
        harness.expectEqual(
          result.isErr,
          true,
          reason: 'an unaddressable key must answer an Err, got $result',
        );
      },
    );

    harness.test(
      'compareAndSet lets exactly one of many racing inserts win',
      () async {
        final adapter = create();
        final entity = buildEntity(0);
        final key = adapter.descriptor.zfaPrincipalKeyOf(entity);

        final results = await Future.wait(<Future<Result<T?, AppFailure>>>[
          for (var attempt = 0; attempt < 8; attempt++)
            adapter.compareAndSet(
              key,
              (current) => current == null,
              (current) => entity,
            ),
        ]);

        final winners = results
            .where((result) => result.isOk && result.valueOrNull != null)
            .length;
        harness.expectEqual(
          winners,
          1,
          reason:
              'an atomic compareAndSet must let exactly one racing insert '
              'win',
        );
        harness.expectEqual(
          _value(harness, await adapter.read(key), 'read'),
          entity,
          reason: 'the winner is the one value stored',
        );
      },
    );

    harness.test(
      'compareAndSet lets exactly one of many racing replaces win',
      () async {
        final adapter = create();
        final before = buildEntity(0);
        final patch = buildPatch(before);
        final after = adapter.descriptor.applyPatch(before, patch);
        _value(harness, await adapter.upsert(before), 'upsert');
        final key = adapter.descriptor.zfaPrincipalKeyOf(before);

        final results = await Future.wait(<Future<Result<T?, AppFailure>>>[
          for (var attempt = 0; attempt < 8; attempt++)
            adapter.compareAndSet(
              key,
              (current) => current == before,
              (current) => after,
            ),
        ]);

        final winners = results
            .where((result) => result.isOk && result.valueOrNull != null)
            .length;
        harness.expectEqual(
          winners,
          1,
          reason:
              'an atomic compareAndSet must let exactly one racing replace '
              'win',
        );
        harness.expectEqual(
          _value(harness, await adapter.read(key), 'read'),
          after,
          reason: 'the winner is the one value stored',
        );
      },
    );

    harness.test('load returns the stored entities', () async {
      final adapter = create();
      final first = buildEntity(0);
      final second = buildEntity(1);
      await adapter.upsert(first);
      await adapter.upsert(second);
      final loaded = _value(harness, await adapter.load(), 'load');
      final all = _value(harness, await adapter.readAll(), 'readAll');
      final expected = sorted(adapter, <T>[first, second]);
      harness.expectEqual(
        <Object?>[sorted(adapter, loaded), sorted(adapter, all)],
        <Object?>[expected, expected],
        reason: 'load must return the same entities readAll does',
      );
    });

    harness.test('query returns every entity and honors where', () async {
      final adapter = create();
      final first = buildEntity(0);
      final second = buildEntity(1);
      // Inserted in reverse key order: a query that drops the ordering step
      // (or the sort helper's) is then observable.
      await adapter.upsert(second);
      await adapter.upsert(first);
      final all = adapter.query().all();
      final filtered = adapter.query(where: buildFilter(first)).all();
      harness.expectEqual(
        <Object?>[sorted(adapter, all), filtered],
        <Object?>[
          sorted(adapter, <T>[first, second]),
          <T>[first],
        ],
        reason: 'query must return every entity and where must filter it',
      );
    });

    harness.test('watch emits the current list then every mutation', () async {
      final adapter = create();
      final first = buildEntity(0);
      final second = buildEntity(1);
      await adapter.upsert(first);
      final events = <List<T>>[];
      final subscription = adapter.watch().listen(events.add);
      await adapter.upsert(second);
      await adapter.delete(adapter.descriptor.zfaPrincipalKeyOf(first));
      final _ = await Future<void>.delayed(Duration.zero);
      harness.expectEqual(
        events.map((event) => sorted(adapter, event)).toList(),
        <List<T>>[
          <T>[first],
          sorted(adapter, <T>[first, second]),
          <T>[second],
        ],
        reason: 'watch must emit on listen and after every mutation',
      );
      await subscription.cancel();
    });

    harness.test('watch honors where on every emission', () async {
      final adapter = create();
      final first = buildEntity(0);
      final second = buildEntity(1);
      await adapter.upsert(first);
      await adapter.upsert(second);
      final events = <List<T>>[];
      final subscription = adapter
          .watch(where: buildFilter(first))
          .listen(events.add);
      await adapter.upsert(first);
      final _ = await Future<void>.delayed(Duration.zero);
      harness.expectEqual(events, <List<T>>[
        <T>[first],
        <T>[first],
      ], reason: 'watch must emit the filtered list on listen and on change');
      await subscription.cancel();
    });

    // Index cases (ZFC-A2, #236): a query that is answered from an index the
    // adapter maintains must agree with a plain scan of the same rows, at every
    // mutation. A stale index (a patch that moved a tuple but did not update
    // it, a delete that left its key behind) shows up here as a disagreement,
    // for the in-memory store and for any persisted adapter alike.
    harness.test('query agrees with a scan after patch and delete', () async {
      final adapter = create();
      final first = buildEntity(0);
      final second = buildEntity(1);

      Future<void> assertAgrees(ZorphyFilter<T> filter, String stage) async {
        final all = _value(harness, await adapter.readAll(), 'readAll');
        harness.expectEqual(
          sorted(adapter, adapter.query(where: filter).all()),
          sorted(adapter, all.where(filter.matches)),
          reason: 'the query must agree with a scan at $stage',
        );
      }

      await adapter.upsert(first);
      await adapter.upsert(second);
      await assertAgrees(buildFilter(first), 'seed');

      final key = adapter.descriptor.zfaPrincipalKeyOf(first);
      await adapter.patch(key, buildPatch(first));
      // Re-read the patched entity and query by ITS filter too: a filter built
      // from the pre-patch entity can read a field the patch did not touch, and
      // then the patch stage could never expose a stale index tuple.
      final patched = _value(harness, await adapter.read(key), 'read');
      // `patched!` is the assertion: a backend answering null here throws, and
      // the index cases below then run against a patched entity that exists.
      final patchedEntity = patched!;
      await assertAgrees(buildFilter(first), 'patch');
      await assertAgrees(buildFilter(patchedEntity), 'patch (patched entity)');

      await adapter.delete(key);
      await assertAgrees(buildFilter(first), 'delete');
      await assertAgrees(buildFilter(patchedEntity), 'delete (patched entity)');
    });

    harness.test('watch agrees with a scan across mutations', () async {
      final adapter = create();
      final first = buildEntity(0);
      final second = buildEntity(1);
      final filter = buildFilter(first);
      await adapter.upsert(first);
      await adapter.upsert(second);

      final events = <List<T>>[];
      final subscription = adapter.watch(where: filter).listen(events.add);
      await adapter.patch(
        adapter.descriptor.zfaPrincipalKeyOf(second),
        buildPatch(second),
      );
      await adapter.delete(adapter.descriptor.zfaPrincipalKeyOf(first));
      final _ = await Future<void>.delayed(Duration.zero);

      final all = _value(harness, await adapter.readAll(), 'readAll');
      harness.expectEqual(
        sorted(adapter, events.last),
        sorted(adapter, all.where(filter.matches)),
        reason: 'the last watch emission must agree with the current scan',
      );
      await subscription.cancel();
    });

    // watchQuery (#345): the reactive query stream must emit the current
    // window, coalesce while the consumer is paused (backpressure), fold a
    // burst under debounce, and stay silent when a mutation does not change the
    // window.
    harness.test(
      'watchQuery emits the window and coalesces while paused',
      () async {
        final adapter = create();
        await adapter.upsert(buildEntity(0));
        final events = <List<T>>[];
        final subscription = adapter
            .watchQuery(adapter.query())
            .listen(events.add);
        await Future<void>.delayed(Duration.zero);
        harness.expectEqual(
          events.length,
          1,
          reason: 'watchQuery must emit the current window on listen',
        );
        harness.expectEqual(
          events.single.length,
          1,
          reason: 'the initial window must hold the seeded entity',
        );

        subscription.pause();
        await adapter.upsert(buildEntity(1));
        await adapter.upsert(buildEntity(2));
        await Future<void>.delayed(Duration.zero);
        harness.expectEqual(
          events.length,
          1,
          reason: 'a paused subscription must buffer nothing',
        );

        subscription.resume();
        await Future<void>.delayed(Duration.zero);
        harness.expectEqual(
          events.length,
          2,
          reason: 'resume must flush exactly one pending re-evaluation',
        );
        harness.expectEqual(
          events.last.length,
          3,
          reason: 'the flushed window must hold every entity',
        );
        await subscription.cancel();
      },
    );

    harness.test('watchQuery debounces a burst into one emission', () async {
      final adapter = create();
      final events = <List<T>>[];
      final subscription = adapter
          .watchQuery(
            adapter.query(),
            debounce: const Duration(milliseconds: 10),
          )
          .listen(events.add);
      await Future<void>.delayed(Duration.zero);
      await adapter.upsert(buildEntity(0));
      await adapter.upsert(buildEntity(1));
      await adapter.upsert(buildEntity(2));
      await Future<void>.delayed(const Duration(milliseconds: 50));
      harness.expectEqual(
        events.length,
        2,
        reason: 'a burst inside the debounce window must emit once',
      );
      harness.expectEqual(
        events.last.length,
        3,
        reason: 'the debounced emission must be the final window',
      );
      await subscription.cancel();
    });

    harness.test('watchQuery drops an unchanged re-evaluation', () async {
      final adapter = create();
      final entity = buildEntity(0);
      await adapter.upsert(entity);
      final events = <List<T>>[];
      final subscription = adapter
          .watchQuery(adapter.query())
          .listen(events.add);
      await Future<void>.delayed(Duration.zero);
      await adapter.upsert(entity);
      await Future<void>.delayed(Duration.zero);
      harness.expectEqual(
        events.length,
        1,
        reason: 'a mutation that leaves the window unchanged must not re-emit',
      );
      await subscription.cancel();
    });

    harness.test('watchQuery after dispose completes at once', () async {
      final adapter = create();
      await adapter.dispose();
      var done = false;
      final subscription = adapter
          .watchQuery(adapter.query())
          .listen((_) {}, onDone: () => done = true);
      await Future<void>.delayed(Duration.zero);
      harness.expectEqual(
        done,
        true,
        reason: 'a disposed adapter must complete a new watchQuery',
      );
      await subscription.cancel();
    });

    harness.test('dispose completes and is idempotent', () async {
      final adapter = create();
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
