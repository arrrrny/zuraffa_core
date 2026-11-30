import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

import '../store/fixtures.dart';

void main() {
  group('ZfaFeatureState<T>', () {
    final descriptor = ProductDescriptor.instance;
    const product = Product(id: 'p1', name: 'Widget', price: 9.99);

    test('is normalized by the descriptor principal key', () {
      final state = ZfaFeatureState<Product>(descriptor: descriptor);
      state.put(
        product,
        AsyncSlice<Product>.ready(data: product, isRefreshing: false),
      );

      // Keyed by the principal key ('p1'), not by the whole entity.
      expect(state.sliceFor(product), isA<AsyncSliceReady<Product>>());
      expect(state.get('p1'), isA<AsyncSliceReady<Product>>());
      expect(state.keys, <String>['p1']);
    });

    test('a missing key reads as null', () {
      final state = ZfaFeatureState<Product>(descriptor: descriptor);
      expect(state.get('missing'), isNull);
      expect(
        state.sliceFor(const Product(id: 'x', name: 'n', price: 0)),
        isNull,
      );
    });

    test('put replaces the slice for a key', () {
      final state = ZfaFeatureState<Product>(descriptor: descriptor);
      state.put(product, AsyncSlice<Product>.loading());
      state.put(
        product,
        AsyncSlice<Product>.failed(
          failure: AppFailure.storage(message: 'full'),
        ),
      );
      expect(state.get('p1'), isA<AsyncSliceFailed<Product>>());
      expect(state.length, 1);
    });

    test('remove drops a key and reports whether one was removed', () {
      final state = ZfaFeatureState<Product>(descriptor: descriptor);
      state.put(
        product,
        AsyncSlice<Product>.ready(data: product, isRefreshing: false),
      );
      expect(state.remove('p1'), isTrue);
      expect(state.remove('p1'), isFalse);
      expect(state.length, 0);
    });

    test('two entities with distinct principal keys coexist', () {
      final state = ZfaFeatureState<Product>(descriptor: descriptor);
      const a = Product(id: 'a', name: 'A', price: 1);
      const b = Product(id: 'b', name: 'B', price: 2);
      state.put(a, AsyncSlice<Product>.ready(data: a, isRefreshing: false));
      state.put(b, AsyncSlice<Product>.ready(data: b, isRefreshing: false));
      expect(state.length, 2);
      expect(state.keys, containsAll(<String>['a', 'b']));
    });
  });

  group('PatchDraft<T>', () {
    test('an empty draft carries no patch', () {
      final draft = PatchDraft<Product>();
      expect(draft.isEmpty, isTrue);
      expect(draft.patch, isNull);
      expect(draft.toWire(), <String, Object?>{});
    });

    test('wraps a patch and renders its wire form', () {
      final draft = PatchDraft<Product>(
        initial: const ProductPatch(<String, Object?>{'name': 'New'}),
      );
      expect(draft.isEmpty, isFalse);
      expect(draft.toWire(), <String, Object?>{'name': 'New'});
    });

    test('merge composes a patch onto the draft', () {
      final draft = PatchDraft<Product>(
        initial: const ProductPatch(<String, Object?>{'name': 'New'}),
      );
      final merged = draft.merge(
        const ProductPatch(<String, Object?>{'price': 19.99}),
      );
      expect(merged.toWire(), <String, Object?>{'price': 19.99});
      // The original draft is untouched (value semantics).
      expect(draft.toWire(), <String, Object?>{'name': 'New'});
    });

    test('merge onto an empty draft adopts the patch', () {
      final draft = PatchDraft<Product>();
      final merged = draft.merge(
        const ProductPatch(<String, Object?>{'name': 'Solo'}),
      );
      expect(merged.toWire(), <String, Object?>{'name': 'Solo'});
    });
  });
}
