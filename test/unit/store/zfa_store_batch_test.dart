import 'package:test/test.dart';
import 'package:zuraffa_core/testing.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

import 'fixtures.dart';
import 'indexed_fixtures.dart';

void main() {
  Product product(String id, {double price = 1}) =>
      Product(id: id, name: 'A', price: price);

  Gadget gadget(String id) => Gadget(id: id, label: 'g$id');

  ZfaStore newStore({bool registerGadget = true}) => ZfaStore(
    registry: ZfaTypeRegistry(<ZorphyEntityDescriptor>[
      ProductDescriptor.instance,
      if (registerGadget) GadgetDescriptor.instance,
    ]),
  );

  List<String> violationCodes(Result<ZfaStoreMutation, AppFailure> result) {
    final failure = result.errorOrNull;
    expect(failure, isA<BoundaryViolationFailure>());
    return (failure! as BoundaryViolationFailure).violations
        .map((violation) => violation.code ?? '')
        .toList();
  }

  group('batch staging', () {
    test('a failed validation applies nothing, notifies nothing and names '
        'the operation', () {
      final store = newStore();
      var notifications = 0;
      store.onChange(() => notifications++);
      final before = store.revision;

      final result = store.batchResult((batch) {
        batch.upsert<Product>(ProductDescriptor.instance, product('p0'));
        batch.upsert<Product>(
          const ProductDescriptor(invalidKey: true),
          product('p1'),
        );
        batch.upsert<Product>(ProductDescriptor.instance, product('p2'));
      });

      expect(result.isErr, isTrue);
      final failure = result.errorOrNull! as BoundaryViolationFailure;
      expect(failure.code, 'store.batch.invalid');
      expect(failure.violations, hasLength(1));
      expect(failure.violations.single.path, '/operations/1/id');
      expect(failure.violations.single.code, 'missing_principal_key');
      expect(store.readAll<Product>(ProductDescriptor.instance), isEmpty);
      expect(store.revision, before);
      expect(notifications, 0);
    });

    test('a patch whose patched entity fails key validation names the '
        'operation', () {
      final store = newStore();
      store.upsert<Product>(ProductDescriptor.instance, product('p1'));

      final result = store.batchResult((batch) {
        batch.patch<Product>(
          const ProductDescriptor(invalidKey: true),
          'p1',
          const ProductPatch(<String, Object?>{'price': 5.0}),
        );
      });

      expect(result.isErr, isTrue);
      final failure = result.errorOrNull! as BoundaryViolationFailure;
      // The patched entity is validated too, so the patch path collects key
      // violations exactly as the upsert path does: dropping that collection
      // lets a patch into an invalid key state commit silently.
      expect(failure.violations.single.path, '/operations/0/id');
      expect(failure.violations.single.code, 'missing_principal_key');
      expect(
        store.read<Product>(ProductDescriptor.instance, 'p1')!.price,
        1,
        reason: 'the rejected patch applied nothing',
      );
    });

    test('an unregistered type is rejected before anything applies', () {
      final store = newStore(registerGadget: false);

      final result = store.batchResult((batch) {
        batch.upsert<Product>(ProductDescriptor.instance, product('p0'));
        batch.upsert<Gadget>(GadgetDescriptor.instance, gadget('g1'));
      });

      expect(violationCodes(result), <String>['type_unregistered']);
      expect(
        (result.errorOrNull! as BoundaryViolationFailure)
            .violations
            .single
            .path,
        '/operations/1',
      );
      expect(store.readAll<Product>(ProductDescriptor.instance), isEmpty);
    });

    test('a patch whose target vanished before commit is rejected', () {
      final store = newStore();
      store.upsert<Product>(ProductDescriptor.instance, product('p1'));

      final result = store.batchResult((batch) {
        batch.patch<Product>(
          ProductDescriptor.instance,
          'p1',
          const ProductPatch(<String, Object?>{'price': 5.0}),
        );
        // A write outside the batch removes the target the staged patch needs.
        store.delete<Product>(ProductDescriptor.instance, 'p1');
      });

      expect(violationCodes(result), <String>['patch_target_missing']);
      // The pointer names the operation by index; `*operations/0` or
      // `/operations*0` would still carry the code, so pin the path itself.
      expect(
        (result.errorOrNull! as BoundaryViolationFailure)
            .violations
            .single
            .path,
        '/operations/0',
      );
      expect(
        store.read<Product>(ProductDescriptor.instance, 'p1'),
        isNull,
        reason: 'the rejected batch applied nothing',
      );
    });

    test('a callback that throws at 150 of 300 leaves the store exactly as '
        'it was', () {
      final store = newStore();
      store.upsert<Product>(ProductDescriptor.instance, product('seed'));
      final before = store.readAll<Product>(ProductDescriptor.instance);
      final revision = store.revision;
      var notifications = 0;
      store.onChange(() => notifications++);

      expect(
        () => store.batch((batch) {
          for (var index = 0; index < 300; index++) {
            if (index == 150) throw StateError('the caller failed mid-batch');
            batch.upsert<Product>(
              ProductDescriptor.instance,
              product('p$index'),
            );
          }
        }),
        throwsStateError,
      );

      expect(store.readAll<Product>(ProductDescriptor.instance), before);
      expect(store.revision, revision);
      expect(notifications, 0);
    });

    test('batchResult folds a throwing callback into Err', () {
      final store = newStore();

      final result = store.batchResult((batch) {
        batch.upsert<Product>(ProductDescriptor.instance, product('p0'));
        throw StateError('the caller failed mid-batch');
      });

      expect(result.isErr, isTrue);
      expect(store.readAll<Product>(ProductDescriptor.instance), isEmpty);
    });

    test('later operations see the earlier staged writes', () {
      final store = newStore();

      final mutation = store.batch((batch) {
        batch.upsert<Product>(ProductDescriptor.instance, product('p1'));
        expect(
          batch
              .patch<Product>(
                ProductDescriptor.instance,
                'p1',
                const ProductPatch(<String, Object?>{'price': 2.0}),
              )
              ?.price,
          2.0,
        );
        expect(batch.delete<Product>(ProductDescriptor.instance, 'p1'), isTrue);
        expect(
          batch.patch<Product>(
            ProductDescriptor.instance,
            'p1',
            const ProductPatch(<String, Object?>{'price': 3.0}),
          ),
          isNull,
          reason: 'a patch after a staged delete misses',
        );
        expect(
          batch.delete<Product>(ProductDescriptor.instance, 'p1'),
          isFalse,
          reason: 'a second delete misses',
        );
      });

      expect(mutation.applied, 3);
      expect(mutation.touchedKeys, 1);
      expect(store.read<Product>(ProductDescriptor.instance, 'p1'), isNull);
    });

    test('a mutation lists every applied write', () {
      final store = newStore();
      store.upsert<Product>(ProductDescriptor.instance, product('p1'));

      final mutation = store.batch((batch) {
        batch.upsert<Product>(ProductDescriptor.instance, product('p2'));
        batch.patch<Product>(
          ProductDescriptor.instance,
          'p1',
          const ProductPatch(<String, Object?>{'price': 5.0}),
        );
        batch.delete<Product>(ProductDescriptor.instance, 'p2');
      });

      expect(mutation.applied, 3);
      expect(mutation.touchedTypes, 1);
      expect(mutation.touchedKeys, 2);
      expect(mutation.entries.map((entry) => entry.kind), <Object>[
        ZfaStoreMutationKind.upsert,
        ZfaStoreMutationKind.patch,
        ZfaStoreMutationKind.delete,
      ]);
      expect(
        mutation.entries.map((entry) => entry.typeName),
        everyElement('Product'),
      );
      expect(mutation.entries.map((entry) => entry.key), <Object>[
        'p2',
        'p1',
        'p2',
      ]);
      expect(mutation.entries[0].entity, product('p2'));
      expect(mutation.entries[1].entity, product('p1', price: 5));
      expect(mutation.entries[2].entity, isNull);
    });

    test('batch throws the validation failure', () {
      final store = newStore(registerGadget: false);

      expect(
        () => store.batch((batch) {
          batch.upsert<Gadget>(GadgetDescriptor.instance, gadget('g1'));
        }),
        throwsA(
          isA<BoundaryViolationFailure>().having(
            (failure) => failure.code,
            'code',
            'store.batch.invalid',
          ),
        ),
      );
      expect(store.readAll<Gadget>(GadgetDescriptor.instance), isEmpty);
    });

    test('a mid-apply abort restores the touched rows', () {
      final store = newStore();
      store.upsert<Product>(ProductDescriptor.instance, product('p1'));
      final before = store.read<Product>(ProductDescriptor.instance, 'p1');
      final revision = store.revision;
      var notifications = 0;
      store.onChange(() => notifications++);

      expect(
        () => store.batch((batch) {
          // Lands before the abort: a key that did not exist...
          batch.upsert<Product>(ProductDescriptor.instance, product('p2'));
          // ...then a patch that passes staging and validation and throws
          // only when the batch applies it.
          batch.patch<Product>(
            ProductDescriptor.instance,
            'p1',
            _ExplodingPatch(),
          );
        }),
        throwsStateError,
      );

      expect(
        store.read<Product>(ProductDescriptor.instance, 'p2'),
        isNull,
        reason: 'the rollback removes a row the aborted batch created',
      );
      expect(
        store.read<Product>(ProductDescriptor.instance, 'p1'),
        before,
        reason: 'the rollback restores a row that existed before the batch',
      );
      expect(store.revision, revision);
      expect(notifications, 0, reason: 'an aborted batch publishes nothing');
    });

    test('a discarded batch cannot be committed', () {
      final store = newStore();
      late ZfaStoreBatch captured;

      expect(
        () => store.batch((batch) {
          captured = batch;
          throw StateError('the caller failed mid-batch');
        }),
        throwsStateError,
      );

      expect(captured.commit, throwsStateError);
    });

    test('an explicit commit settles the batch and is answered once', () {
      final store = newStore();
      late ZfaStoreBatch captured;
      Result<ZfaStoreMutation, AppFailure>? first;

      final mutation = store.batch((batch) {
        captured = batch;
        batch.upsert<Product>(ProductDescriptor.instance, product('p1'));
        first = batch.commit();
        expect(
          batch.commit(),
          same(first),
          reason:
              'a second commit answers '
              'the same result',
        );
        expect(
          () =>
              batch.upsert<Product>(ProductDescriptor.instance, product('p2')),
          throwsStateError,
        );
      });

      expect(first?.isOk, isTrue);
      expect(mutation.applied, 1);
      expect(
        store.read<Product>(ProductDescriptor.instance, 'p1'),
        product('p1'),
      );
      expect(store.read<Product>(ProductDescriptor.instance, 'p2'), isNull);
      expect(captured, isNotNull);
    });

    test('a throw after an explicit commit keeps the committed writes', () {
      final store = newStore();

      expect(
        () => store.batch((batch) {
          batch.upsert<Product>(ProductDescriptor.instance, product('p1'));
          batch.commit();
          throw StateError('the caller failed after committing');
        }),
        throwsStateError,
      );

      expect(
        store.read<Product>(ProductDescriptor.instance, 'p1'),
        product('p1'),
        reason: 'a commit is final: the exception cannot unapply it',
      );
    });

    test('batchResult answers Err but keeps an explicit commit', () {
      final store = newStore();

      final result = store.batchResult((batch) {
        batch.upsert<Product>(ProductDescriptor.instance, product('p1'));
        batch.commit();
        throw StateError('the caller failed after committing');
      });

      expect(result.isErr, isTrue);
      expect(
        store.read<Product>(ProductDescriptor.instance, 'p1'),
        product('p1'),
        reason: 'a commit is final: the Err cannot unapply it',
      );
    });

    test('a patch entry reports the entity the store applied', () {
      final store = newStore();
      store.upsert<Product>(ProductDescriptor.instance, product('p1'));

      final mutation = store.batch((batch) {
        batch.patch<Product>(
          ProductDescriptor.instance,
          'p1',
          const ProductPatch(<String, Object?>{'price': 5.0}),
        );
        // A direct write moves the target after the patch was staged.
        store.upsert<Product>(
          ProductDescriptor.instance,
          Product(id: 'p1', name: 'B', price: 9.0),
        );
      });

      expect(
        mutation.entries.single.entity,
        Product(id: 'p1', name: 'B', price: 5.0),
        reason: 'the entry must name the entity the store wrote',
      );
    });

    test('the mutation report is unmodifiable', () {
      final store = newStore();
      final mutation = store.batch((batch) {
        batch.upsert<Product>(ProductDescriptor.instance, product('p1'));
      });

      expect(
        () => mutation.entries.add(
          const ZfaStoreMutationEntry(
            kind: ZfaStoreMutationKind.upsert,
            typeName: 'Product',
            key: 'p2',
          ),
        ),
        throwsUnsupportedError,
      );
    });
  });

  group('batch commit bookkeeping', () {
    test('a batch bumps the store revision by exactly one', () {
      final store = newStore();
      final before = store.revision;

      store.batch((batch) {
        batch.upsert<Product>(ProductDescriptor.instance, product('p1'));
        batch.upsert<Product>(ProductDescriptor.instance, product('p2'));
      });

      expect(store.revision, before + 1);
    });

    test('a batch flushes the index touches it recorded', () {
      final descriptor = IndexedProductDescriptor(<ZfaStoreIndex<Product>>[
        zfaStoreIndex<Product>(
          fields: <ZorphyField<Product, Object?>>[ProductFields.name.asObject],
        ),
      ]);
      final store = ZfaStore(
        registry: ZfaTypeRegistry(<ZorphyEntityDescriptor>[descriptor]),
      );

      store.batch((batch) {
        batch.upsert<Product>(descriptor, product('p1'));
      });

      expect(
        store
            .query<Product>(descriptor)
            .where(ProductFields.name.equals('A'))
            .all()
            .map((entity) => entity.id),
        <String>['p1'],
      );
    });

    test('a batch publishes its index touches to watchers', () {
      final descriptor = IndexedProductDescriptor(<ZfaStoreIndex<Product>>[
        zfaStoreIndex<Product>(
          fields: <ZorphyField<Product, Object?>>[ProductFields.name.asObject],
        ),
      ]);
      final store = ZfaStore(
        registry: ZfaTypeRegistry(<ZorphyEntityDescriptor>[descriptor]),
      );
      var runs = 0;
      ZfaEffect(Object(), () {
        runs++;
        store.watchPlan(
          store
              .query<Product>(descriptor)
              .where(ProductFields.name.equals('A'))
              .plan,
        );
      });
      final initial = runs;

      store.batch((batch) {
        batch.upsert<Product>(descriptor, product('p1'));
      });

      expect(
        runs,
        initial + 1,
        reason: 'the batch must flush the index scope it touched',
      );
    });
  });

  group('batch rollback', () {
    // An index whose extraction throws for the entity named 'boom': the only
    // way an APPLIED operation fails after validation, which is what the
    // rollback restores.
    final throwingDescriptor = IndexedProductDescriptor(
      <ZfaStoreIndex<Product>>[
        zfaStoreIndex<Product>(
          fields: <ZorphyField<Product, Object?>>[
            ZorphyField<Product, Object?>(
              name: 'name',
              jsonKey: 'name',
              pointer: '/name',
              get: (entity) {
                if (entity.name == 'boom') {
                  throw StateError('index extraction failed');
                }
                return entity.name;
              },
              set: (entity, value) => entity.copyWith(name: value as String),
            ),
          ],
        ),
      ],
    );

    ZfaStore indexedStore() => ZfaStore(
      registry: ZfaTypeRegistry(<ZorphyEntityDescriptor>[throwingDescriptor]),
    );

    test('a throw while applying removes a bucket the batch created', () {
      final store = indexedStore();
      final before = store.revision;
      expect(store.readAll<Product>(throwingDescriptor), isEmpty);

      expect(
        () => store.batch((batch) {
          batch.upsert<Product>(throwingDescriptor, product('p1'));
          batch.upsert<Product>(
            throwingDescriptor,
            const Product(id: 'p2', name: 'boom', price: 1),
          );
        }),
        throwsStateError,
      );

      expect(
        store.readAll<Product>(throwingDescriptor),
        isEmpty,
        reason: 'the bucket the batch created is dropped whole',
      );
      expect(store.revision, before);
    });

    test('a throw while applying an upsert restores the bucket', () {
      final store = indexedStore();
      store.upsert<Product>(throwingDescriptor, product('seed'));
      final before = store.readAll<Product>(throwingDescriptor);
      final revision = store.revision;

      expect(
        () => store.batch((batch) {
          batch.upsert<Product>(throwingDescriptor, product('p1'));
          batch.upsert<Product>(
            throwingDescriptor,
            const Product(id: 'p2', name: 'boom', price: 1),
          );
        }),
        throwsStateError,
      );

      expect(store.readAll<Product>(throwingDescriptor), before);
      expect(store.revision, revision);
    });

    test('a throw while applying a patch restores the previous value', () {
      final store = indexedStore();
      store.upsert<Product>(throwingDescriptor, product('seed'));
      final before = store.readAll<Product>(throwingDescriptor);
      final revision = store.revision;

      expect(
        () => store.batch((batch) {
          batch.upsert<Product>(throwingDescriptor, product('p1'));
          batch.patch<Product>(
            throwingDescriptor,
            'seed',
            const ProductPatch(<String, Object?>{'name': 'boom'}),
          );
        }),
        throwsStateError,
      );

      expect(store.readAll<Product>(throwingDescriptor), before);
      expect(store.revision, revision);
    });

    test(
      'batchResult answers Err(AppFailure) and rolls back when the commit '
      'throws mid-apply',
      () {
        final store = indexedStore();
        final before = store.revision;

        final result = store.batchResult((batch) {
          batch.upsert<Product>(throwingDescriptor, product('p1'));
          batch.upsert<Product>(
            throwingDescriptor,
            const Product(id: 'p2', name: 'boom', price: 1),
          );
        });

        expect(result.isErr, isTrue);
        expect(
          result.errorOrNull,
          isA<AppFailure>(),
          reason: 'a mid-apply throw is folded, not rethrown raw',
        );
        expect(
          result.errorOrNull,
          isNot(isA<BoundaryViolationFailure>()),
          reason: 'the failure is an unexpected error, not a validation one',
        );
        expect(
          store.readAll<Product>(throwingDescriptor),
          isEmpty,
          reason: 'the aborted batch rolled back',
        );
        expect(store.revision, before);
      },
    );
  });

  group('principal-key immutability on patch', () {
    test('a batch patch that moves the principal key is rejected and applies '
        'nothing', () {
      final store = newStore();
      store.upsert<Product>(ProductDescriptor.instance, product('p1'));

      final result = store.batchResult((batch) {
        batch.patch<Product>(
          ProductDescriptor.instance,
          'p1',
          const ProductPatch(<String, Object?>{'id': 'p2'}),
        );
      });

      expect(result.isErr, isTrue);
      final failure = result.errorOrNull! as BoundaryViolationFailure;
      // The batch contract keeps its own code and nests the violation, as the
      // upsert path does (/operations/<index>/<key field>).
      expect(failure.code, 'store.batch.invalid');
      expect(failure.violations.single.path, '/operations/0/id');
      expect(failure.violations.single.code, 'store.patch.key');
      // Atomic: the rejected batch applied nothing — p1 intact, no p2 row.
      expect(
        store.read<Product>(ProductDescriptor.instance, 'p1'),
        product('p1'),
      );
      expect(store.read<Product>(ProductDescriptor.instance, 'p2'), isNull);
    });

    test('a batch patch that keeps the principal key still commits (negative '
        'control)', () {
      final store = newStore();
      store.upsert<Product>(ProductDescriptor.instance, product('p1'));

      final mutation = store.batchResult((batch) {
        batch.patch<Product>(
          ProductDescriptor.instance,
          'p1',
          const ProductPatch(<String, Object?>{'name': 'B'}),
        );
      });

      expect(mutation.isOk, isTrue);
      expect(
        store.read<Product>(ProductDescriptor.instance, 'p1'),
        const Product(id: 'p1', name: 'B', price: 1),
      );
    });
  });

  group('batch commit refuses a disposed store', () {
    test('a staged batch throws StateError instead of committing', () {
      final store = newStore();
      final before = store.revision;

      expect(
        () => store.batch((batch) {
          batch.upsert<Product>(ProductDescriptor.instance, product('p1'));
          store.dispose();
          // The disposed store must refuse the commit: nothing is applied,
          // notified or revision-bumped by it.
          batch.commit();
        }),
        throwsStateError,
      );

      expect(
        store.readAll<Product>(ProductDescriptor.instance),
        isEmpty,
        reason: 'the refused commit wrote nothing',
      );
      expect(
        store.revision,
        before + 1,
        reason: 'only dispose published; the refused commit bumped no revision',
      );
    });

    test(
      'an already committed batch still answers its result after dispose',
      () {
        final store = newStore();
        late ZfaStoreBatch batch;
        store.batch((b) {
          batch = b;
          b.upsert<Product>(ProductDescriptor.instance, product('p1'));
        });
        store.dispose();

        // Re-reading a committed batch is idempotent: the cached result comes
        // back, and the disposed store does not refuse that read.
        expect(() => batch.commit(), returnsNormally);
      },
    );

    test(
      'batchResult on a disposed store answers Err(AppFailure), not a '
        'raw StateError',
        () {
          final store = newStore();
          store.dispose();

          final result = store.batchResult((batch) {
            batch.upsert<Product>(ProductDescriptor.instance, product('p1'));
          });

          expect(result.isErr, isTrue);
          expect(result.errorOrNull, isA<AppFailure>());
        },
      );

      test(
        'batchResult answers Err(AppFailure) when the store is disposed '
        'before the commit',
        () {
          final store = newStore();

          final result = store.batchResult((batch) {
            batch.upsert<Product>(ProductDescriptor.instance, product('p1'));
            store.dispose();
          });

          expect(result.isErr, isTrue);
          expect(result.errorOrNull, isA<AppFailure>());
          expect(
            store.readAll<Product>(ProductDescriptor.instance),
            isEmpty,
            reason: 'the refused commit wrote nothing',
          );
        },
      );
    });

  group('batch telemetry', () {
    ZfaStore instrumentedStore(TelemetryInstrumentation sink) => ZfaStore(
      registry: ZfaTypeRegistry(<ZorphyEntityDescriptor>[
        ProductDescriptor.instance,
      ]),
      telemetry: sink,
    );

    test('a committed batch emits one zfa.store.mutation metric', () {
      final sink = RecordingTelemetrySink();
      final store = instrumentedStore(sink);

      store.batch((batch) {
        batch.upsert<Product>(ProductDescriptor.instance, product('p1'));
        batch.upsert<Product>(ProductDescriptor.instance, product('p2'));
      });

      expect(sink.records, hasLength(1));
      final record = sink.records.single;
      expect(record.name, 'zfa.store.mutation');
      expect(record.kind, TelemetrySignalKind.metric);
      expect(record.metrics, <String, double>{'zfa.store.mutation': 2.0});
      expect(record.attributes, <String, Object?>{
        'batch': true,
        'touchedTypes': 1,
        'touchedKeys': 2,
      });
    });

    test('an empty batch emits no telemetry and commits empty', () {
      final sink = RecordingTelemetrySink();
      final store = instrumentedStore(sink);

      final mutation = store.batch((batch) {
        // nothing staged
      });

      expect(mutation.applied, 0);
      expect(mutation.entries, isEmpty);
      expect(
        sink.records,
        isEmpty,
        reason: 'an empty batch emits no telemetry',
      );
    });
  });

  group('batchResult index rebuild across staging and commit', () {
    test('an index rebuild between staging and commit keeps the live indexes '
        'consistent', () {
      final nameIdx = zfaStoreIndex<Product>(
        fields: <ZorphyField<Product, Object?>>[ProductFields.name.asObject],
      );
      final priceIdx = zfaStoreIndex<Product>(
        fields: <ZorphyField<Product, Object?>>[ProductFields.price.asObject],
      );
      // `wide` carries a FRESH name index so the rebuild is observable through
      // the price dimension; sharing the narrow name index hides it.
      final freshNameIdx = zfaStoreIndex<Product>(
        fields: <ZorphyField<Product, Object?>>[ProductFields.name.asObject],
      );
      final narrow =
          IndexedProductDescriptor(<ZfaStoreIndex<Product>>[nameIdx]);
      final wide =
          IndexedProductDescriptor(<ZfaStoreIndex<Product>>[freshNameIdx, priceIdx]);
      final store = ZfaStore(
        registry: ZfaTypeRegistry(<ZorphyEntityDescriptor>[narrow]),
      );

      // A row committed before the batch, so the bucket has live handles.
      store.upsert<Product>(narrow, product('old', price: 1.0));

      final result = store.batchResult((batch) {
        // Staged while the bucket still holds the pre-batch narrow handles.
        batch.upsert<Product>(narrow, product('new', price: 2.0));
        // Interleave a rebuild: a write through the wider descriptor replaces
        // the bucket's handles and repopulates them from the stored rows.
        store.upsert<Product>(wide, product('mid', price: 3.0));
      });

      expect(result.isOk, isTrue);
      // The interleaved write survives the rebuild...
      expect(
        store.query<Product>(wide).where(ProductFields.price.equals(3.0)).all(),
        hasLength(1),
        reason: 'the interleaved write must survive the rebuild',
      );
      // ...and the batch's own row lands in the live (wide) index, not in
      // handles orphaned by the rebuild.
      expect(
        store.query<Product>(wide).where(ProductFields.price.equals(2.0)).all(),
        hasLength(1),
        reason:
            'the commit must resolve the handles after the rebuild, so the '
            'batch row lands in the live index',
      );
    });

    test('the same writes without a batch keep the index consistent '
        '(negative control)', () {
      final nameIdx = zfaStoreIndex<Product>(
        fields: <ZorphyField<Product, Object?>>[ProductFields.name.asObject],
      );
      final priceIdx = zfaStoreIndex<Product>(
        fields: <ZorphyField<Product, Object?>>[ProductFields.price.asObject],
      );
      final freshNameIdx = zfaStoreIndex<Product>(
        fields: <ZorphyField<Product, Object?>>[ProductFields.name.asObject],
      );
      final narrow =
          IndexedProductDescriptor(<ZfaStoreIndex<Product>>[nameIdx]);
      final wide =
          IndexedProductDescriptor(<ZfaStoreIndex<Product>>[freshNameIdx, priceIdx]);
      final store = ZfaStore(
        registry: ZfaTypeRegistry(<ZorphyEntityDescriptor>[narrow]),
      );

      store.upsert<Product>(narrow, product('old', price: 1.0));
      store.upsert<Product>(wide, product('mid', price: 3.0));
      store.upsert<Product>(wide, product('new', price: 2.0));

      expect(
        store.query<Product>(wide).where(ProductFields.price.equals(1.0)).all(),
        hasLength(1),
        reason: 'old',
      );
      expect(
        store.query<Product>(wide).where(ProductFields.price.equals(3.0)).all(),
        hasLength(1),
        reason: 'mid',
      );
      expect(
        store.query<Product>(wide).where(ProductFields.price.equals(2.0)).all(),
        hasLength(1),
        reason: 'new',
      );
    });
  });
}

/// A patch over [Product] that succeeds while the batch stages and validates
/// it and throws when the batch applies it, so a mid-apply abort (and the
/// rollback behind it) is reachable.
final class _ExplodingPatch implements ZorphyPatch<Product> {
  int _calls = 0;

  @override
  bool get isEmpty => false;

  @override
  bool get isNotEmpty => true;

  @override
  Set<String> get changedPaths => <String>{'/price'};

  @override
  Product apply(Product target) {
    _calls++;
    // staging, then validation, then the apply that aborts
    if (_calls > 2) throw StateError('the apply failed mid-batch');
    return target.copyWith(price: 2);
  }

  @override
  ZorphyPatch<Product> compose(covariant ZorphyPatch<Product> next) => next;

  @override
  ZorphyPatch<Product> invert(Product before) =>
      const ProductPatch(<String, Object?>{});

  @override
  Map<String, Object?> toWire() => <String, Object?>{'price': 2};
}
