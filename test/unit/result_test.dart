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
      final result = Result<int, AppFailure>.ok(
        3,
      ).flatMap((v) => Result<int, AppFailure>.ok(v + 1));
      expect(result.getOrElse(() => 0), 4);
    });

    test('short-circuits on Err', () {
      final failure = AppFailure.conflict(message: 'dup');
      final result = Result<int, AppFailure>.err(
        failure,
      ).flatMap((v) => Result<int, AppFailure>.ok(v + 1));
      expect(result, isA<Err<int, AppFailure>>());
    });

    test('propagates an Err produced by the chain', () {
      final failure = AppFailure.storage(message: 'full');
      final result = Result<int, AppFailure>.ok(
        1,
      ).flatMap((_) => Result<int, AppFailure>.err(failure));
      expect(result, isA<Err<int, AppFailure>>());
    });
  });

  group('fold', () {
    test('folds Ok and Err into a common type', () {
      final ok = Result<int, AppFailure>.ok(
        5,
      ).fold((v) => 'ok:$v', (f) => 'err:${f.message}');
      expect(ok, 'ok:5');

      final err = Result<int, AppFailure>.err(
        AppFailure.timeout(message: 't'),
      ).fold((v) => 'ok:$v', (f) => 'err:${f.message}');
      expect(err, 'err:t');
    });
  });

  group('toAsyncSlice', () {
    test('Ok becomes a SliceReady carrying the value', () {
      final slice = Result<int, AppFailure>.ok(7).toAsyncSlice();
      expect(slice, isA<SliceReady<int>>());
      expect((slice as SliceReady<int>).value, 7);
    });

    test('Err becomes a SliceFailed carrying the failure', () {
      final failure = AppFailure.unexpected(message: 'boom');
      final slice = Result<int, AppFailure>.err(failure).toAsyncSlice();
      expect(slice, isA<SliceFailed<int>>());
      expect((slice as SliceFailed<int>).failure, same(failure));
    });
  });
}
