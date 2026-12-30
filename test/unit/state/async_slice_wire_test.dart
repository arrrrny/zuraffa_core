import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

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
      final wire = slice.toWire();
      final back = asyncSliceFromWire<int>(wire, codec: intCodec);
      expect(back.getOrThrow(), isA<AsyncSliceIdle<int>>());
    });

    test('loading round-trips', () {
      final slice = AsyncSlice<int>.loading();
      final wire = slice.toWire();
      final back = asyncSliceFromWire<int>(wire, codec: intCodec);
      expect(back.getOrThrow(), isA<AsyncSliceLoading<int>>());
    });

    test('ready round-trips data and isRefreshing', () {
      final slice = AsyncSlice<int>.ready(data: 9, isRefreshing: true);
      final wire = slice.toWire();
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
      final wire = slice.toWire();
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
      final wire = slice.toWire();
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

    test('a non-bool isRefreshing surfaces a /isRefreshing violation', () {
      final back = asyncSliceFromWire<int>(<String, Object?>{
        'kind': 'async_slice_ready',
        'data': 1,
        'isRefreshing': 'yes',
      }, codec: intCodec);
      expect(back.isOk, isFalse);
      final err = back as BoundaryErr<AsyncSlice<int>>;
      expect(err.violations.map((v) => v.path), contains('/isRefreshing'));
    });
  });

  group('AsyncSlice wire depth guards', () {
    final intCodec = ZfaCodec<int>(
      encode: (value) => value,
      decode: (raw) => raw is int
          ? BoundaryOk<int>(raw)
          : const BoundaryErr<int>(
              targetType: 'int',
              violations: <FieldViolation>[],
            ),
    );

    test('toWire throws a StateError past maxDepth', () {
      final slice = AsyncSlice<int>.idle();
      expect(() => slice.toWire(depth: 65), throwsStateError);
    });

    test('fromWire returns a BoundaryErr past maxDepth', () {
      final back = asyncSliceFromWire<int>(
        <String, Object?>{'kind': 'async_slice_idle'},
        codec: intCodec,
        depth: 65,
      );
      expect(back.isOk, isFalse);
    });
  });

  group('AsyncSlice failed-arm boundary violations', () {
    final intCodec = ZfaCodec<int>(
      encode: (value) => value,
      decode: (raw) => raw is int
          ? BoundaryOk<int>(raw)
          : const BoundaryErr<int>(
              targetType: 'int',
              violations: <FieldViolation>[],
            ),
    );

    test('a non-map failure surfaces a /failure violation', () {
      final back = asyncSliceFromWire<int>(<String, Object?>{
        'kind': 'async_slice_failed',
        'failure': 'not-a-map',
      }, codec: intCodec);
      expect(back.isOk, isFalse);
      final err = back as BoundaryErr<AsyncSlice<int>>;
      expect(err.violations.map((v) => v.path), contains('/failure'));
    });

    test('a malformed failure map surfaces its violations', () {
      final back = asyncSliceFromWire<int>(<String, Object?>{
        'kind': 'async_slice_failed',
        'failure': <String, Object?>{'kind': 'nope'},
      }, codec: intCodec);
      expect(back.isOk, isFalse);
    });

    test('a malformed staleData surfaces a violation', () {
      final failureWire = AppFailure.network(message: 'x').toWire();
      final back = asyncSliceFromWire<int>(<String, Object?>{
        'kind': 'async_slice_failed',
        'failure': failureWire,
        'staleData': 'wrong',
      }, codec: intCodec);
      expect(back.isOk, isFalse);
    });
  });

  group('generated toWire is the supported wire path', () {
    final intCodec = ZfaCodec<int>(
      encode: (value) => value,
      decode: (raw) => raw is int
          ? BoundaryOk<int>(raw)
          : const BoundaryErr<int>(
              targetType: 'int',
              violations: <FieldViolation>[],
            ),
    );

    test(
      'a failed slice writes the failure wire map, decodable by fromWire',
      () {
        final slice = AsyncSlice<int>.failed(
          failure: AppFailure.unexpected(message: 'boom'),
        );
        final wire = slice.toWire();
        // zorphy 3.9.2+ encodes the nested failure field through its wire codec
        // (arrrrny/zorphy#1115), so the generated encode and asyncSliceFromWire
        // agree about the shape of the same field.
        expect(wire['failure'], isA<Map<String, Object?>>());
        expect(asyncSliceFromWire<int>(wire, codec: intCodec).isOk, isTrue);
      },
    );

    test('a collection payload no longer needs the codec (zorphy 3.8.0)', () {
      // zorphy #1039 made the no-encoder fallback recurse into a collection, so
      // a `List<int>` under a generic `T` encodes codec-free. This used to
      // throw `ArgumentError`, and that expectation — not the encoder — is what
      // moved: the codec path below stays supported and still round-trips.
      final slice = AsyncSlice<List<int>>.ready(
        data: <int>[1, 2],
        isRefreshing: false,
      );
      expect(slice.toWire()['data'], <int>[1, 2]);
      final listCodec = ZfaCodec<List<int>>(
        encode: (value) => value,
        decode: (raw) => raw is List
            ? BoundaryOk<List<int>>(raw.cast<int>())
            : const BoundaryErr<List<int>>(
                targetType: 'List<int>',
                violations: <FieldViolation>[],
              ),
      );
      final back = asyncSliceFromWire<List<int>>(
        slice.toWire(),
        codec: listCodec,
      ).getOrThrow();
      expect(back, isA<AsyncSliceReady<List<int>>>());
      expect((back as AsyncSliceReady<List<int>>).data, <int>[1, 2]);
    });

    test('an unencodable ready payload still needs the codec', () {
      // The fail-closed promise #1039 preserved: the recursion widened what a
      // collection may carry, it did not make an arbitrary object encodable.
      final slice = AsyncSlice<Object>.ready(
        data: Object(),
        isRefreshing: false,
      );
      expect(() => slice.toWire(), throwsArgumentError);
    });
  });

  group('AsyncSlice nested violation paths are prefixed (#693)', () {
    final failingCodec = ZfaCodec<int>(
      encode: (value) => value,
      decode: (raw) => raw is int
          ? BoundaryOk<int>(raw)
          : const BoundaryErr<int>(
              targetType: 'int',
              violations: [
                FieldViolation(
                  path: '/value',
                  expected: 'int',
                  actual: 'String',
                ),
              ],
            ),
    );

    test('a malformed failure map prefixes its violations with /failure', () {
      final back = asyncSliceFromWire<int>({
        'kind': 'async_slice_failed',
        'failure': {'kind': 'nope'},
      }, codec: failingCodec);
      expect(back, isA<BoundaryErr<AsyncSlice<int>>>());
      final paths = (back as BoundaryErr<AsyncSlice<int>>).violations
          .map((v) => v.path)
          .toList();
      expect(paths, contains('/failure/kind'));
    });

    test('bad staleData prefixes its violation with /staleData', () {
      final back = asyncSliceFromWire<int>({
        'kind': 'async_slice_failed',
        'failure': AppFailure.network(message: 'x').toWire(),
        'staleData': 'wrong',
      }, codec: failingCodec);
      expect(back, isA<BoundaryErr<AsyncSlice<int>>>());
      final paths = (back as BoundaryErr<AsyncSlice<int>>).violations
          .map((v) => v.path)
          .toList();
      expect(paths, contains('/staleData/value'));
    });

    test('bad ready data prefixes its violation with /data', () {
      final back = asyncSliceFromWire<int>({
        'kind': 'async_slice_ready',
        'data': 'wrong',
        'isRefreshing': false,
      }, codec: failingCodec);
      expect(back, isA<BoundaryErr<AsyncSlice<int>>>());
      final paths = (back as BoundaryErr<AsyncSlice<int>>).violations
          .map((v) => v.path)
          .toList();
      expect(paths, contains('/data/value'));
    });

    test(
      'a codec violation with an empty or relative path is rooted under /data',
      () {
        BoundaryErr<int> errWith(String path) => BoundaryErr<int>(
          targetType: 'int',
          violations: [
            FieldViolation(path: path, expected: 'int', actual: 'x'),
          ],
        );
        final emptyPathCodec = ZfaCodec<int>(
          encode: (v) => v,
          decode: (raw) => raw is int ? BoundaryOk<int>(raw) : errWith(''),
        );
        final relPathCodec = ZfaCodec<int>(
          encode: (v) => v,
          decode: (raw) => raw is int ? BoundaryOk<int>(raw) : errWith('value'),
        );
        final empty = asyncSliceFromWire<int>({
          'kind': 'async_slice_ready',
          'data': 'wrong',
          'isRefreshing': false,
        }, codec: emptyPathCodec);
        expect(
          (empty as BoundaryErr<AsyncSlice<int>>).violations.map((v) => v.path),
          ['/data'],
        );
        final rel = asyncSliceFromWire<int>({
          'kind': 'async_slice_ready',
          'data': 'wrong',
          'isRefreshing': false,
        }, codec: relPathCodec);
        expect(
          (rel as BoundaryErr<AsyncSlice<int>>).violations.map((v) => v.path),
          ['/data/value'],
        );
      },
    );
  });
}
