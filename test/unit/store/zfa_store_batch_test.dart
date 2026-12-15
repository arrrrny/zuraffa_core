import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zorphy_annotation/zorphy_annotation.dart';

import 'fixtures.dart';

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
