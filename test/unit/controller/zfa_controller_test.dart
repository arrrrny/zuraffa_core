import 'dart:async';

import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

import '../store/fixtures.dart';
import '../../support/zorphy_polymorphic_doubles.dart';

/// A replay-safe intent that names the product to load (ZFC-015 test double).
final class _LoadProductIntent
    with ZorphyPolymorphicDoubles, ZorphyIntentDoubles
    implements ZorphyIntentBase {
  const _LoadProductIntent(this.id);

  final String id;
}

/// A use case that succeeds, echoing the requested id back as a [Product].
final class _SucceedUseCase extends ZfaUseCase<_LoadProductIntent, Product> {
  const _SucceedUseCase();

  @override
  Future<Product> execute(_LoadProductIntent intent, ZfaContext ctx) async =>
      Product(id: intent.id, name: 'Loaded', price: 1.0);
}

/// A use case that fails with a typed [AppFailure] (ZFC-015 test double).
final class _FailUseCase extends ZfaUseCase<_LoadProductIntent, Product> {
  const _FailUseCase();

  @override
  Future<Product> execute(_LoadProductIntent intent, ZfaContext ctx) async =>
      throw AppFailure.network(message: 'boom');
}

/// A use case that throws a raw (non-[AppFailure]) error (ZFC-015 test double).
final class _ThrowUseCase extends ZfaUseCase<_LoadProductIntent, Product> {
  const _ThrowUseCase();

  @override
  Future<Product> execute(_LoadProductIntent intent, ZfaContext ctx) async =>
      throw StateError('raw boom');
}

/// A use case that succeeds on the first call and fails on the second
/// (ZFC-015 test double for stale-data preservation).
final class _FlakyUseCase extends ZfaUseCase<_LoadProductIntent, Product> {
  _FlakyUseCase();

  int _calls = 0;

  @override
  Future<Product> execute(_LoadProductIntent intent, ZfaContext ctx) async {
    _calls++;
    if (_calls == 1) {
      return Product(id: intent.id, name: 'Loaded', price: 1.0);
    }
    throw AppFailure.network(message: 'refresh failed');
  }
}

/// A use case that suspends until its completer is completed, so a test can
/// dispose the controller while the dispatch is still in flight (issue #662).
final class _GatedUseCase extends ZfaUseCase<_LoadProductIntent, Product> {
  _GatedUseCase(this._completer);

  final Completer<Product> _completer;

  @override
  Future<Product> execute(_LoadProductIntent intent, ZfaContext ctx) =>
      _completer.future;
}

void main() {
  group('ZfaController<D, U>', () {
    final descriptor = ProductDescriptor.instance;

    ZfaDefaultController<Product, _SucceedUseCase> succeedController() =>
        ZfaDefaultController<Product, _SucceedUseCase>(
          descriptor: descriptor,
          useCase: const _SucceedUseCase(),
          owner: Object(),
        );

    test('binds an empty feature state and an idle status signal', () {
      final controller = succeedController();
      expect(controller.state, isA<ZfaSignal<ZfaFeatureState<Product>>>());
      expect(controller.featureState.length, 0);
      expect(controller.status, isA<ZfaSignal<AsyncSlice<Product>>>());
      expect(controller.status.value, isA<AsyncSliceIdle<Product>>());
    });

    test('exposes the descriptor it keys through', () {
      final controller = succeedController();
      expect(controller.featureState.descriptor, same(descriptor));
    });

    test('dispatch drives a loading transition synchronously', () {
      final controller = succeedController();
      final pending = controller.dispatch(
        const _LoadProductIntent('p1'),
        ZfaContext.root(),
      );
      // The loading slice is published before the first await suspends.
      expect(controller.status.value, isA<AsyncSliceLoading<Product>>());
      return pending.then((_) {});
    });

    test(
      'a successful dispatch stores a ready slice keyed by principal key',
      () async {
        final controller = succeedController();
        final result = await controller.dispatch(
          const _LoadProductIntent('p1'),
          ZfaContext.root(),
        );

        expect(result, isA<Ok<Product?, AppFailure>>());
        expect(
          (result as Ok<Product?, AppFailure>).value,
          const Product(id: 'p1', name: 'Loaded', price: 1.0),
        );

        // The feature state is keyed by the entity's principal key ('p1').
        expect(controller.featureState.length, 1);
        expect(
          controller.featureState.get('p1'),
          isA<AsyncSliceReady<Product>>(),
        );
        final slice = controller.status.value;
        expect(slice, isA<AsyncSliceReady<Product>>());
        expect((slice as AsyncSliceReady<Product>).isRefreshing, isFalse);
      },
    );

    test(
      'a failing dispatch records a failed slice and returns an Err',
      () async {
        final controller = ZfaDefaultController<Product, _FailUseCase>(
          descriptor: descriptor,
          useCase: const _FailUseCase(),
          owner: Object(),
        );

        final result = await controller.dispatch(
          const _LoadProductIntent('p1'),
          ZfaContext.root(),
        );

        expect(result, isA<Err<Product?, AppFailure>>());
        // No entity was stored — the failure produced no data.
        expect(controller.featureState.length, 0);
        final slice = controller.status.value;
        expect(slice, isA<AsyncSliceFailed<Product>>());
        expect(
          (slice as AsyncSliceFailed<Product>).failure,
          isA<NetworkFailure>(),
        );
        // No prior success, so there is no stale data to surface.
        expect(slice.staleData, isNull);
      },
    );

    test('a raw error from a use case is normalized into a typed failure', () async {
      final controller = ZfaDefaultController<Product, _ThrowUseCase>(
        descriptor: descriptor,
        useCase: const _ThrowUseCase(),
        owner: Object(),
      );

      final result = await controller.dispatch(
        const _LoadProductIntent('p1'),
        ZfaContext.root(),
      );

      // The raw StateError never escapes — it crosses as an UnexpectedFailure.
      expect(result, isA<Err<Product?, AppFailure>>());
      final slice = controller.status.value;
      expect(slice, isA<AsyncSliceFailed<Product>>());
      expect(
        (slice as AsyncSliceFailed<Product>).failure,
        isA<UnexpectedFailure>(),
      );
    });

    test(
      'a failed refresh surfaces the last good value as staleData',
      () async {
        final controller = ZfaDefaultController<Product, _FlakyUseCase>(
          descriptor: descriptor,
          useCase: _FlakyUseCase(),
          owner: Object(),
        );

        final ok = await controller.dispatch(
          const _LoadProductIntent('p1'),
          ZfaContext.root(),
        );
        expect(ok, isA<Ok<Product?, AppFailure>>());

        final failed = await controller.dispatch(
          const _LoadProductIntent('p1'),
          ZfaContext.root(),
        );
        expect(failed, isA<Err<Product?, AppFailure>>());

        final slice = controller.status.value;
        expect(slice, isA<AsyncSliceFailed<Product>>());
        final failedSlice = slice as AsyncSliceFailed<Product>;
        expect(failedSlice.failure, isA<NetworkFailure>());
        // The last good value is preserved on the failed status.
        expect(
          failedSlice.staleData,
          const Product(id: 'p1', name: 'Loaded', price: 1.0),
        );
      },
    );

    test('a dispatch after dispose answers a policy failure', () async {
      final controller = succeedController();
      controller.dispose();

      final result = await controller.dispatch(
        const _LoadProductIntent('p1'),
        ZfaContext.root(),
      );

      expect(result, isA<Err<Product?, AppFailure>>());
      final failure = (result as Err<Product?, AppFailure>).failure;
      expect(failure, isA<PolicyDeniedFailure>());
      expect(failure.code, 'controller.disposed');
      expect(failure.message, contains('disposed'));
      expect(controller.featureState.length, 0, reason: 'nothing was stored');
    });

    test('a dispose mid-flight does not mutate state or resurrect lastData', () async {
      final completer = Completer<Product>();
      final controller = ZfaDefaultController<Product, _GatedUseCase>(
        descriptor: descriptor,
        useCase: _GatedUseCase(completer),
        owner: Object(),
      );

      final pending = controller.dispatch(
        const _LoadProductIntent('p1'),
        ZfaContext.root(),
      );
      // The load is in flight: the loading slice is published and the use case
      // is suspended.
      expect(controller.status.value, isA<AsyncSliceLoading<Product>>());

      // dispose() while the use case is still in flight.
      controller.dispose();

      // Let the in-flight call complete with data — the window #662 reports.
      completer.complete(const Product(id: 'p1', name: 'Loaded', price: 1.0));
      final result = await pending;

      // The late completion is refused with the typed abort and mutates nothing.
      expect(result, isA<Err<Product?, AppFailure>>());
      expect(
        (result as Err<Product?, AppFailure>).failure.code,
        'controller.disposed',
      );
      expect(
        controller.featureState.length,
        0,
        reason: 'mid-flight dispose must not populate _state or resurrect _lastData',
      );
      expect(
        controller.state.value.length,
        0,
        reason: 'the published state signal must not be re-published with late data',
      );
      expect(
        controller.status.value,
        isA<AsyncSliceLoading<Product>>(),
        reason: 'mid-flight dispose must not notify a Ready/Failed slice',
      );
    });

    test(
      'a throwing Ready subscriber does not flip the status to Failed',
      () async {
        final controller = succeedController();
        final effect = ZfaEffect(Object(), () {
          if (controller.status.value is AsyncSliceReady<Product>) {
            throw StateError('ready subscriber boom');
          }
        });

        final pending = controller.dispatch(
          const _LoadProductIntent('p1'),
          ZfaContext.root(),
        );

        // On the fixed tree the subscriber error surfaces as a thrown dispatch
        // (the Ready commit sits outside the normalization try, so _fail is not
        // invoked); on the unfixed tree it returns a clean Err. Either way the
        // status must not be overwritten to Failed.
        try {
          await pending;
        } catch (_) {
          // expected on the fixed tree: the subscriber error propagates.
        }

        expect(
          controller.status.value,
          isNot(isA<AsyncSliceFailed<Product>>()),
          reason:
              'a throwing Ready subscriber must not flip the status to Failed',
        );
        effect.dispose();
      },
    );

    test('a state effect re-runs after a dispatch (state is live)', () async {
      final controller = succeedController();
      var runs = 0;
      ZfaEffect(Object(), () {
        controller.state.value;
        runs++;
      });
      // The effect runs once on creation.
      expect(runs, 1);

      await controller.dispatch(
        const _LoadProductIntent('p1'),
        ZfaContext.root(),
      );

      // The published snapshot differs from the initial one, so the effect
      // re-runs — the state signal is a real reactive source.
      expect(runs, 2);
      expect(controller.state.value.length, 1);
    });

    test(
      'a failed dispatch does not poison the dispatches queued behind it',
      () async {
        final controller = succeedController();
        // A status subscriber that throws while the dispatch writes its loading
        // slice makes that dispatch's future complete with an error (the write
        // is outside `_dispatchNow`'s try).
        final effect = ZfaEffect(Object(), () {
          if (controller.status.value is AsyncSliceLoading<Product>) {
            throw StateError('subscriber boom');
          }
        });

        final poisoned = controller.dispatch(
          const _LoadProductIntent('p1'),
          ZfaContext.root(),
        );
        final queued = controller.dispatch(
          const _LoadProductIntent('p2'),
          ZfaContext.root(),
        );

        await expectLater(poisoned, throwsA(isA<StateError>()));
        final result = await queued;
        expect(
          result,
          isA<Ok<Product?, AppFailure>>(),
          reason: 'the queued intent still runs after the earlier failure',
        );
        effect.dispose();
      },
    );

    test('the published state is a snapshot, not the live instance', () async {
      final controller = succeedController();

      await controller.dispatch(
        const _LoadProductIntent('p1'),
        ZfaContext.root(),
      );

      final published = controller.state.value;
      // A subscriber holds a frozen copy, never the controller's own state.
      expect(published, isNot(same(controller.featureState)));
      // Mutating the published snapshot cannot reach the controller's state.
      published.put(
        const Product(id: 'intruder', name: 'X', price: 0.0),
        AsyncSlice<Product>.idle(),
      );
      expect(controller.featureState.length, 1);
      expect(controller.featureState.get('intruder'), isNull);
    });
  });
}
