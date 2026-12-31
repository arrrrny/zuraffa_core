import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

void main() {
  group('Result.Ok / Result.Err', () {
    test('Ok carries a value', () {
      final result = Result<int, AppFailure>.ok(42);
      expect(result, isA<Ok<int, AppFailure>>());
      expect(result.getOrElse(() => 0), 42);
    });

    test('Err carries a failure', () {
      final failure = AppFailure.network(message: 'offline');
      final result = Result<int, AppFailure>.err(failure);
      expect(result, isA<Err<int, AppFailure>>());
      expect(result.getOrElse(() => -1), -1);
    });
  });

  group('map', () {
    test('transforms Ok', () {
      final result = Result<int, AppFailure>.ok(2).map((v) => v * 10);
      expect(result.getOrElse(() => 0), 20);
    });

    test('leaves Err untouched', () {
      final failure = AppFailure.notFound(message: 'x');
      final mapped = Result<int, AppFailure>.err(failure).map((v) => v * 10);
      expect(mapped, isA<Err<int, AppFailure>>());
      expect(mapped.getOrElse(() => -1), -1);
    });
  });

  group('flatMap', () {
    test('chains an Ok-returning function', () {
      final result = Result<int, AppFailure>.ok(3)
          .flatMap((v) => Result<int, AppFailure>.ok(v + 1));
      expect(result.getOrElse(() => 0), 4);
    });

    test('short-circuits on Err', () {
      final failure = AppFailure.conflict(message: 'dup');
      final result = Result<int, AppFailure>.err(failure)
          .flatMap((v) => Result<int, AppFailure>.ok(v + 1));
      expect(result, isA<Err<int, AppFailure>>());
    });

    test('propagates an Err produced by the chain', () {
      final failure = AppFailure.storage(message: 'full');
      final result = Result<int, AppFailure>.ok(1)
          .flatMap((_) => Result<int, AppFailure>.err(failure));
      expect(result, isA<Err<int, AppFailure>>());
    });
  });

  group('fold', () {
    test('folds Ok and Err into a common type', () {
      final ok = Result<int, AppFailure>.ok(5)
          .fold((v) => 'ok:$v', (f) => 'err:${f.message}');
      expect(ok, 'ok:5');

      final err = Result<int, AppFailure>.err(AppFailure.timeout(message: 't'))
          .fold((v) => 'ok:$v', (f) => 'err:${f.message}');
      expect(err, 'err:t');
    });
  });

  group('Ok / Err value semantics', () {
    test('== and hashCode compare by carried value/failure', () {
      final okA = Result<int, AppFailure>.ok(1);
      final okB = Result<int, AppFailure>.ok(1);
      final okC = Result<int, AppFailure>.ok(2);
      expect(okA, okB);
      expect(okA.hashCode, okB.hashCode);
      expect(okA == okC, isFalse);

      final errA = Result<int, AppFailure>.err(
        AppFailure.network(message: 'x'),
      );
      final errB = Result<int, AppFailure>.err(
        AppFailure.network(message: 'x'),
      );
      expect(errA, errB);
      expect(errA.hashCode, errB.hashCode);
      expect(okA == errA, isFalse);
    });

    group('runtimeType symmetry (cross-type)', () {
      test('Ok cross-type == is false in both operand orders', () {
        // Ok<int, AppFailure> and Ok<num, AppFailure> carry the same value but
        // differ in T; under covariant generics the directional `is` check used
        // to report one order true and the reverse false (#659).
        final okInt = Ok<int, AppFailure>(1);
        final okNum = Ok<num, AppFailure>(1);
        expect(okInt == okNum, isFalse);
        expect(okNum == okInt, isFalse);
      });

      test('Err cross-type == is false in both operand orders', () {
        final errInt = Err<int, AppFailure>(AppFailure.network(message: 'x'));
        final errNum = Err<num, AppFailure>(AppFailure.network(message: 'x'));
        expect(errInt == errNum, isFalse);
        expect(errNum == errInt, isFalse);
      });
    });

    test('toString renders the shape and payload', () {
      expect(
        Result<int, AppFailure>.ok(1).toString(),
        'Ok<int, AppFailure>(1)',
      );
      expect(
        Result<int, AppFailure>.err(AppFailure.notFound(message: 'x'))
            .toString(),
        contains('Err<int, AppFailure>('),
      );
    });
  });

  group('hand-written slice descriptor leaves (\$-prefixed)', () {
    test('\$AsyncSliceIdle / \$AsyncSliceReady / \$AsyncSliceFailed / \$AsyncSliceLoading construct directly', () {
      const idle = $AsyncSliceIdle<int>();
      expect(idle, isA<$AsyncSlice<int>>());

      const ready = $AsyncSliceReady<int>(data: 5);
      expect(ready.data, 5);
      expect(ready.isRefreshing, isFalse);

      final failed = $AsyncSliceFailed<int>(
        failure: AppFailure.timeout(message: 't'),
        staleData: 3,
      );
      expect(failed.failure, isA<TimeoutFailure>());
      expect(failed.staleData, 3);

      const loading = $AsyncSliceLoading<int>();
      expect(loading, isA<$AsyncSlice<int>>());
    });
  });

  group('toAsyncSlice', () {
    test('Ok becomes an AsyncSliceReady carrying the value', () {
      final slice = Result<int, AppFailure>.ok(7).toAsyncSlice();
      expect(slice, isA<AsyncSliceReady<int>>());
      expect((slice as AsyncSliceReady<int>).data, 7);
    });

    test('Err becomes an AsyncSliceFailed carrying the failure', () {
      final failure = AppFailure.unexpected(message: 'boom');
      final slice = Result<int, AppFailure>.err(failure).toAsyncSlice();
      expect(slice, isA<AsyncSliceFailed<int>>());
      expect((slice as AsyncSliceFailed<int>).failure, same(failure));
    });

    test('errorOrNull is null on Ok and the failure on Err', () {
      final ok = Result<int, AppFailure>.ok(1);
      final failure = AppFailure.unexpected(message: 'x');
      final err = Result<int, AppFailure>.err(failure);
      expect(ok.errorOrNull, isNull);
      expect(err.errorOrNull, same(failure));
    });

    test('valueOrNull is the value on Ok and null on Err', () {
      final ok = Result<int, AppFailure>.ok(7);
      final err = Result<int, AppFailure>.err(
        AppFailure.unexpected(message: 'x'),
      );
      expect(ok.valueOrNull, 7);
      expect(err.valueOrNull, isNull);
    });
  });
}
