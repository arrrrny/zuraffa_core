import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

void main() {
  group('AsyncSlice generated morphing (changeTo*)', () {
    test('idle morphs to loading / ready / failed', () {
      const idle = AsyncSliceIdle<int>();

      final loading = idle.changeToAsyncSliceLoading();
      expect(loading, isA<AsyncSliceLoading<int>>());

      final ready = idle.changeToAsyncSliceReady(data: 3, isRefreshing: true);
      expect(ready, isA<AsyncSliceReady<int>>());
      expect(ready.data, 3);
      expect(ready.isRefreshing, isTrue);

      final failure = AppFailure.timeout(message: 't');
      final failed = idle.changeToAsyncSliceFailed(
        failure: failure,
        staleData: 9,
      );
      expect(failed, isA<AsyncSliceFailed<int>>());
      expect(failed.staleData, 9);
      expect(failed.failure, same(failure));
    });

    test('loading morphs to idle / ready / failed', () {
      const loading = AsyncSliceLoading<int>();

      expect(loading.changeToAsyncSliceIdle(), isA<AsyncSliceIdle<int>>());

      final ready = loading.changeToAsyncSliceReady(
        data: 4,
        isRefreshing: false,
      );
      expect(ready.data, 4);

      final failure = AppFailure.network(message: 'n');
      final failed = loading.changeToAsyncSliceFailed(failure: failure);
      expect(failed, isA<AsyncSliceFailed<int>>());
      expect(failed.staleData, isNull);
    });

    test('ready morphs to idle / loading / failed', () {
      final ready =
          AsyncSlice<int>.ready(data: 5, isRefreshing: false)
              as AsyncSliceReady<int>;

      expect(ready.changeToAsyncSliceIdle(), isA<AsyncSliceIdle<int>>());
      expect(ready.changeToAsyncSliceLoading(), isA<AsyncSliceLoading<int>>());

      final failure = AppFailure.storage(message: 's');
      final failed = ready.changeToAsyncSliceFailed(
        failure: failure,
        staleData: 5,
      );
      expect(failed, isA<AsyncSliceFailed<int>>());
      expect(failed.staleData, 5);
    });

    test('failed morphs to idle / loading / ready', () {
      final failed =
          AsyncSlice<int>.failed(
                failure: AppFailure.conflict(message: 'c'),
                staleData: 6,
              )
              as AsyncSliceFailed<int>;

      expect(failed.changeToAsyncSliceIdle(), isA<AsyncSliceIdle<int>>());
      expect(failed.changeToAsyncSliceLoading(), isA<AsyncSliceLoading<int>>());

      final ready = failed.changeToAsyncSliceReady(data: 6, isRefreshing: true);
      expect(ready, isA<AsyncSliceReady<int>>());
      expect(ready.isRefreshing, isTrue);
    });
  });

  group('AsyncSlice generated copyWith', () {
    test('idle / loading copyWith reproduce the leaf', () {
      expect(
        const AsyncSliceIdle<int>().copyWith(),
        isA<AsyncSliceIdle<int>>(),
      );
      expect(
        const AsyncSliceLoading<int>().copyWith(),
        isA<AsyncSliceLoading<int>>(),
      );
    });

    test('ready copyWith replaces / preserves fields', () {
      final ready =
          AsyncSlice<int>.ready(data: 1, isRefreshing: false)
              as AsyncSliceReady<int>;

      final same = ready.copyWith();
      expect(same.data, 1);
      expect(same.isRefreshing, isFalse);

      final replaced = ready.copyWith(data: 2, isRefreshing: true);
      expect(replaced.data, 2);
      expect(replaced.isRefreshing, isTrue);
    });

    test('failed copyWith replaces failure and clears / sets staleData', () {
      final failed =
          AsyncSlice<int>.failed(
                failure: AppFailure.network(message: 'x'),
                staleData: 5,
              )
              as AsyncSliceFailed<int>;

      final preserved = failed.copyWith();
      expect(preserved.staleData, 5);

      final cleared = failed.copyWith(staleData: null);
      expect(cleared.staleData, isNull);

      final other = AppFailure.unexpected(message: 'boom');
      final replaced = failed.copyWith(failure: other, staleData: 7);
      expect(replaced.failure, same(other));
      expect(replaced.staleData, 7);
    });
  });

  group('AsyncSlice maybeWhen dispatches on every present callback', () {
    test('each variant uses its own callback when supplied', () {
      String label(AsyncSlice<int> slice) => slice.maybeWhen(
        asyncSliceIdle: (_) => 'idle',
        asyncSliceLoading: (_) => 'loading',
        asyncSliceReady: (r) => 'ready:${r.data}',
        asyncSliceFailed: (f) => 'failed:${f.failure.message}',
        orElse: () => 'other',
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

    test('a missing callback falls through to orElse per variant', () {
      String label(AsyncSlice<int> slice) => slice.maybeWhen(
        asyncSliceReady: (r) => 'ready:${r.data}',
        orElse: () => 'other',
      );

      expect(label(AsyncSlice<int>.idle()), 'other');
      expect(label(AsyncSlice<int>.loading()), 'other');
      expect(
        label(
          AsyncSlice<int>.failed(failure: AppFailure.notFound(message: 'n')),
        ),
        'other',
      );
    });
  });
}
