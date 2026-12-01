import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

void main() {
  group('AsyncSlice variants', () {
    test('idle / loading are nullary markers', () {
      final idle = AsyncSlice<int>.idle();
      final loading = AsyncSlice<int>.loading();
      expect(idle, isA<AsyncSlice<int>>());
      expect(loading, isA<AsyncSlice<int>>());
    });

    test('ready carries data and isRefreshing (default false)', () {
      // dev.10's redirecting-factory codegen drops the `isRefreshing` default
      // (Dart forbids defaults on redirecting factories), so the public
      // factory takes it explicitly; the hand-written descriptor leaf keeps
      // the `= false` default (asserted below).
      final ready =
          AsyncSlice<int>.ready(data: 7, isRefreshing: false)
              as AsyncSliceReady<int>;
      expect(ready.data, 7);
      expect(ready.isRefreshing, isFalse);

      final refreshing =
          AsyncSlice<int>.ready(data: 7, isRefreshing: true)
              as AsyncSliceReady<int>;
      expect(refreshing.isRefreshing, isTrue);

      const descriptorLeaf = $AsyncSliceReady<int>(data: 7);
      expect(descriptorLeaf.isRefreshing, isFalse);
    });

    test('failed carries the failure and optional staleData', () {
      final failure = AppFailure.timeout(message: 't');
      final failed =
          AsyncSlice<int>.failed(failure: failure, staleData: 3)
              as AsyncSliceFailed<int>;
      expect(failed.failure, same(failure));
      expect(failed.staleData, 3);

      final noStale =
          AsyncSlice<int>.failed(failure: failure) as AsyncSliceFailed<int>;
      expect(noStale.staleData, isNull);
    });
  });

  group('AsyncSliceFailed.copyWith three-way sentinel on staleData', () {
    final base =
        AsyncSlice<int>.failed(
              failure: AppFailure.network(message: 'x'),
              staleData: 5,
            )
            as AsyncSliceFailed<int>;

    test('copyWith() with no argument preserves staleData', () {
      final next = base.copyWith();
      expect(next.staleData, 5);
      expect(next.failure, same(base.failure));
    });

    test('copyWith(staleData: null) clears staleData to null', () {
      final next = base.copyWith(staleData: null);
      expect(next.staleData, isNull);
    });

    test('copyWith(staleData: 42) replaces staleData', () {
      final next = base.copyWith(staleData: 42);
      expect(next.staleData, 42);
    });

    test('copyWith(failure: ...) replaces the failure', () {
      final other = AppFailure.storage(message: 'full');
      final next = base.copyWith(failure: other);
      expect(next.failure, same(other));
      expect(next.staleData, 5);
    });
  });

  group('when / maybeWhen', () {
    test('when dispatches on every variant', () {
      String label(AsyncSlice<int> slice) => slice.when(
        asyncSliceIdle: (_) => 'idle',
        asyncSliceLoading: (_) => 'loading',
        asyncSliceReady: (r) => 'ready:${r.data}',
        asyncSliceFailed: (f) => 'failed:${f.failure.message}',
      );

      expect(label(AsyncSlice<int>.idle()), 'idle');
      expect(label(AsyncSlice<int>.loading()), 'loading');
      expect(
        label(AsyncSlice<int>.ready(data: 1, isRefreshing: false)),
        'ready:1',
      );
      expect(
        label(
          AsyncSlice<int>.failed(failure: AppFailure.notFound(message: 'n')),
        ),
        'failed:n',
      );
    });

    test('maybeWhen falls back to orElse', () {
      final result = AsyncSlice<int>.idle().maybeWhen(
        asyncSliceReady: (_) => 'ready',
        orElse: () => 'other',
      );
      expect(result, 'other');
    });
  });

  group('value semantics', () {
    test('== and hashCode compare by carried fields', () {
      final a = AsyncSlice<int>.ready(data: 1, isRefreshing: false);
      final b = AsyncSlice<int>.ready(data: 1, isRefreshing: false);
      final c = AsyncSlice<int>.ready(data: 2, isRefreshing: false);
      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(a == c, isFalse);

      final f1 = AsyncSlice<int>.failed(
        failure: AppFailure.network(message: 'x'),
      );
      final f2 = AsyncSlice<int>.failed(
        failure: AppFailure.network(message: 'x'),
      );
      expect(f1, f2);
      expect(f1.hashCode, f2.hashCode);
    });

    // Regression for the codegen `==`/`hashCode` asymmetry on the nullary
    // leaves (ZFC-010 review finding 🟡): `==` ignores `T` (`other is
    // AsyncSliceIdle`) while `hashCode` is `runtimeType.hashCode` (includes
    // `T`), so two equal nullary slices of different element types get
    // different hashCodes — breaking the `a == b ⟹ a.hashCode == b.hashCode`
    // contract. This is generated output (`async_slice.zorphy.dart`); the fix
    // belongs in zorphy, not a hand-edit here. Skip until it lands upstream.
    test(
      'equal nullary slices of different element types share a hashCode',
      () {
        final idleInt = AsyncSlice<int>.idle();
        final idleString = AsyncSlice<String>.idle();
        expect(idleInt, idleString);
        expect(idleInt.hashCode, idleString.hashCode);

        final loadingInt = AsyncSlice<int>.loading();
        final loadingString = AsyncSlice<String>.loading();
        expect(loadingInt, loadingString);
        expect(loadingInt.hashCode, loadingString.hashCode);
      },
      skip:
          'zorphy dev.10 nullary-leaf ==/hashCode asymmetry — see arrrrny/zorphy#474',
    );
  });
}
