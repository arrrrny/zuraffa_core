import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zorphy_annotation/zorphy_annotation.dart';

void main() {
  final intCodec = ZfaCodec<int>(
    encode: (value) => value,
    decode: (raw) => raw is int
        ? BoundaryOk<int>(raw)
        : const BoundaryErr<int>(
            targetType: 'int',
            violations: <FieldViolation>[],
          ),
  );

  group('AsyncSlice wire violation details', () {
    test(
      'a non-bool isRefreshing reports /isRefreshing with the actual type',
      () {
        final back = asyncSliceFromWire<int>(<String, Object?>{
          'kind': 'async_slice_ready',
          'data': 1,
          'isRefreshing': 'yes',
        }, codec: intCodec);
        final err = back as BoundaryErr<AsyncSlice<int>>;
        final violation = err.violations.single;
        expect(violation.path, '/isRefreshing');
        expect(violation.expected, 'bool');
        expect(violation.actual, 'String');
      },
    );

    test('a non-map failure reports /failure with the actual type', () {
      final back = asyncSliceFromWire<int>(<String, Object?>{
        'kind': 'async_slice_failed',
        'failure': 'not-a-map',
      }, codec: intCodec);
      final err = back as BoundaryErr<AsyncSlice<int>>;
      final violation = err.violations.single;
      expect(violation.path, '/failure');
      expect(violation.expected, 'object');
      expect(violation.actual, 'String');
    });

    test('an unknown kind reports /kind with the actual type', () {
      final back = asyncSliceFromWire<int>(<String, Object?>{
        'kind': 'nope',
      }, codec: intCodec);
      final err = back as BoundaryErr<AsyncSlice<int>>;
      final violation = err.violations.single;
      expect(violation.path, '/kind');
      expect(violation.actual, 'String');
      expect(violation.expected, contains('async_slice_idle'));
    });

    test('fromWire past maxDepth reports a max_depth_exceeded violation', () {
      final back = asyncSliceFromWire<int>(
        <String, Object?>{'kind': 'async_slice_idle'},
        codec: intCodec,
        depth: 65,
      );
      final err = back as BoundaryErr<AsyncSlice<int>>;
      expect(err.violations, isNotEmpty);
      final violation = err.violations.single;
      expect(violation.code, 'max_depth_exceeded');
      expect(violation.expected, 'depth <= 64');
      expect(violation.actual, 'depth 65');
    });
  });

  group('AsyncSlice wire depth increment into the failure', () {
    test('toWireWith calls failure.toWire at depth + 1 (throws at the boundary)', () {
      final failed = AsyncSlice<int>.failed(
        failure: AppFailure.network(message: 'x'),
        staleData: 1,
      );
      // The outer guard (`depth > maxDepth`) passes at depth == maxDepth; the
      // nested failure.toWire is invoked at depth + 1 == maxDepth + 1 and must
      // throw. A `depth - 1` mutant would keep the inner call in range and not
      // throw.
      expect(
        () => failed.toWireWith(codec: intCodec, depth: 64),
        throwsStateError,
      );
    });

    test(
      'fromWire calls AppFailure.fromWire at depth + 1 (errs at the boundary)',
      () {
        final failureWire = AppFailure.network(message: 'x').toWire();
        final back = asyncSliceFromWire<int>(
          <String, Object?>{
            'kind': 'async_slice_failed',
            'failure': failureWire,
          },
          codec: intCodec,
          depth: 64,
        );
        final err = back as BoundaryErr<AsyncSlice<int>>;
        expect(err.violations.single.code, 'max_depth_exceeded');
      },
    );
  });
}
