import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zorphy_annotation/zorphy_annotation.dart';

void main() {
  // A generic codec for `T`: how to render a T as wire JSON and how to read it
  // back at the trust boundary. AsyncSlice's wire form delegates the carried
  // `data` / `staleData` to these, so the slice codec works for any T.
  final intCodec = ZfaCodec<int>(
    encode: (value) => value,
    decode: (raw) => raw is int
        ? BoundaryOk<int>(raw)
        : const BoundaryErr<int>(
            targetType: 'int',
            violations: <FieldViolation>[],
          ),
  );

  group('AsyncSlice wire round-trip (generic codec)', () {
    test('idle round-trips', () {
      final slice = AsyncSlice<int>.idle();
      final wire = slice.toWire(codec: intCodec);
      final back = asyncSliceFromWire<int>(wire, codec: intCodec);
      expect(back.getOrThrow(), isA<AsyncSliceIdle<int>>());
    });

    test('loading round-trips', () {
      final slice = AsyncSlice<int>.loading();
      final wire = slice.toWire(codec: intCodec);
      final back = asyncSliceFromWire<int>(wire, codec: intCodec);
      expect(back.getOrThrow(), isA<AsyncSliceLoading<int>>());
    });

    test('ready round-trips data and isRefreshing', () {
      final slice = AsyncSlice<int>.ready(data: 9, isRefreshing: true);
      final wire = slice.toWire(codec: intCodec);
      final back = asyncSliceFromWire<int>(wire, codec: intCodec).getOrThrow();
      expect(back, isA<AsyncSliceReady<int>>());
      final ready = back as AsyncSliceReady<int>;
      expect(ready.data, 9);
      expect(ready.isRefreshing, isTrue);
    });

    test('failed round-trips failure and staleData', () {
      final slice = AsyncSlice<int>.failed(
        failure: AppFailure.conflict(message: 'dup'),
        staleData: 4,
      );
      final wire = slice.toWire(codec: intCodec);
      final back = asyncSliceFromWire<int>(wire, codec: intCodec).getOrThrow();
      expect(back, isA<AsyncSliceFailed<int>>());
      final failed = back as AsyncSliceFailed<int>;
      expect(failed.failure, isA<ConflictFailure>());
      expect(failed.staleData, 4);
    });

    test('failed with null staleData round-trips to null', () {
      final slice = AsyncSlice<int>.failed(
        failure: AppFailure.unexpected(message: 'boom'),
      );
      final wire = slice.toWire(codec: intCodec);
      final back = asyncSliceFromWire<int>(wire, codec: intCodec).getOrThrow();
      final failed = back as AsyncSliceFailed<int>;
      expect(failed.staleData, isNull);
    });

    test('an unknown kind is rejected at the boundary', () {
      final back = asyncSliceFromWire<int>(<String, Object?>{
        'kind': 'nope',
      }, codec: intCodec);
      expect(back.isOk, isFalse);
    });

    test('a malformed ready payload surfaces a violation', () {
      final back = asyncSliceFromWire<int>(<String, Object?>{
        'kind': 'async_slice_ready',
        'data': 'wrong',
      }, codec: intCodec);
      expect(back.isOk, isFalse);
    });
  });
}
