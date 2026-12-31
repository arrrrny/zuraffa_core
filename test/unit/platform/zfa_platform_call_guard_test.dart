import 'dart:async';

import 'package:test/test.dart';
import 'package:zuraffa_core/runtime.dart';

final _clock = ZfaVirtualClock.atEpoch(DateTime.utc(2026, 1, 15, 12, 0, 0));

void main() {
  const guard = ZfaPlatformCallGuard();

  group('ZfaPlatformCallGuard', () {
    test('answers Ok for a live call', () async {
      final result = await guard.run(
        () async => 42,
        context: ZfaContext.root(),
      );
      expect(result.valueOrNull, 42);
    });

    test('refuses before invoking when the context is cancelled', () async {
      final context = ZfaContext.root();
      context.cancellation.cancel();
      var invoked = false;
      final result = await guard.run(() async {
        invoked = true;
        return 1;
      }, context: context);
      expect(invoked, isFalse);
      expect(result.errorOrNull, isA<CancelledFailure>());
    });

    test('refuses before invoking when the deadline has passed', () async {
      final context = ZfaContext.root(
        clock: _clock,
        deadline: _clock.now.subtract(const Duration(seconds: 1)),
      );
      var invoked = false;
      final result = await guard.run(() async {
        invoked = true;
        return 1;
      }, context: context);
      expect(invoked, isFalse);
      expect(result.errorOrNull, isA<TimeoutFailure>());
    });

    test(
      'answers the abort failure when the context is cancelled mid-flight',
      () async {
        final context = ZfaContext.root();
        final completer = Completer<int>();
        final pending = guard.run(() => completer.future, context: context);
        context.cancellation.cancel();
        completer.complete(7);
        final result = await pending;
        expect(result.errorOrNull, isA<CancelledFailure>());
        expect(result.valueOrNull, isNull);
      },
    );

    test(
      'answers the abort failure when a cancelled call completes with an error',
      () async {
        final context = ZfaContext.root();
        final completer = Completer<int>();
        final pending = guard.run(() => completer.future, context: context);
        context.cancellation.cancel();
        completer.completeError(StateError('native teardown'));
        final result = await pending;
        expect(result.errorOrNull, isA<CancelledFailure>());
      },
    );

    test('bounds the call by the context deadline', () async {
      final context = ZfaContext.root(
        clock: _clock,
        deadline: _clock.now.add(const Duration(milliseconds: 20)),
      );
      final result = await guard.run(
        () => Completer<int>().future,
        context: context,
      );
      expect(result.errorOrNull, isA<TimeoutFailure>());
    });

    test('maps a thrown platform error instead of rethrowing it', () async {
      final result = await guard.run(
        () async => throw StateError('native'),
        context: ZfaContext.root(),
      );
      expect(result.errorOrNull, isA<UnexpectedFailure>());
    });

    test('maps a synchronous throw from the invoke callback', () async {
      final result = await guard.run<int>(
        () => throw ArgumentError('bad args'),
        context: ZfaContext.root(),
      );
      expect(result.errorOrNull, isA<UnexpectedFailure>());
      expect(result.errorOrNull!.code, zfaPlatformNativeErrorCode);
    });
  });
}
