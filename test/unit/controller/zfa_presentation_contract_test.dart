import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zorphy_annotation/zorphy_annotation.dart';

import '../store/fixtures.dart';
import '../../support/zorphy_polymorphic_doubles.dart';

/// A replay-safe intent that names the product to load (ZFC-021 test double).
final class _LoadIntent
    with ZorphyPolymorphicDoubles, ZorphyIntentDoubles
    implements ZorphyIntentBase {
  const _LoadIntent(this.id);

  final String id;
}

/// A use case that echoes the requested id back as a [Product] (ZFC-021).
final class _LoadUseCase extends ZfaUseCase<_LoadIntent, Product> {
  const _LoadUseCase();

  @override
  Future<Product> execute(_LoadIntent intent, ZfaContext ctx) async =>
      Product(id: intent.id, name: 'Loaded', price: 1.0);
}

/// A use case that fails with a typed [AppFailure] (ZFC-021).
final class _FailUseCase extends ZfaUseCase<_LoadIntent, Product> {
  const _FailUseCase();

  @override
  Future<Product> execute(_LoadIntent intent, ZfaContext ctx) async =>
      throw AppFailure.network(message: 'boom');
}

/// A minimal presenter that maps a [ZfaFeatureState] to a count — the smallest
/// thing that satisfies [ZfaPresenter] (ZFC-021 test double).
final class _CountPresenter
    implements ZfaPresenter<ZfaFeatureState<Product>, int> {
  const _CountPresenter();

  @override
  int present(ZfaFeatureState<Product> state) => state.length;
}

void main() {
  group('ZFC-021 presentation-tier contract', () {
    test('ZfaPresenter projects state into a view model', () {
      const presenter = _CountPresenter();
      final state = ZfaFeatureState<Product>(
        descriptor: ProductDescriptor.instance,
      );
      expect(presenter.present(state), 0);
    });

    test(
      'ZfaDefaultController is a ZfaController a caller can hold by contract',
      () {
        final ZfaController<ZfaFeatureState<Product>, ZorphyIntentBase, Product>
        controller = ZfaDefaultController<Product, _LoadUseCase>(
          descriptor: ProductDescriptor.instance,
          useCase: const _LoadUseCase(),
          owner: Object(),
        );
        expect(controller.state, isA<ZfaSignal<ZfaFeatureState<Product>>>());
        controller.dispose();
      },
    );

    test('dispatch stores the entity and publishes the state signal', () async {
      final controller = ZfaDefaultController<Product, _LoadUseCase>(
        descriptor: ProductDescriptor.instance,
        useCase: const _LoadUseCase(),
        owner: Object(),
      );
      final result = await controller.dispatch(
        const _LoadIntent('p1'),
        ZfaContext.root(),
      );
      expect(result, isA<Ok<Product?, AppFailure>>());
      expect(controller.featureState.length, 1);
      controller.dispose();
    });

    test('a typed failure returns an Err and leaves the state empty', () async {
      final controller = ZfaDefaultController<Product, _FailUseCase>(
        descriptor: ProductDescriptor.instance,
        useCase: const _FailUseCase(),
        owner: Object(),
      );
      final result = await controller.dispatch(
        const _LoadIntent('p1'),
        ZfaContext.root(),
      );
      expect(result, isA<Err<Product?, AppFailure>>());
      expect(controller.featureState.length, 0);
      controller.dispose();
    });
  });
}
