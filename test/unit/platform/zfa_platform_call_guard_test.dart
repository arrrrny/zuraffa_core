import 'dart:async';

import 'package:test/test.dart';
import 'package:zuraffa_core/runtime.dart';

final _clock = ZfaVirtualClock.atEpoch(DateTime.utc(2026, 1, 15, 12, 0, 0));

/// A clock whose [createTimer] fails (optionally after cancelling the
/// context), to exercise the guard's post-flight catch containment.
final class _ThrowingClock implements ZfaClock {
  _ThrowingClock({this.cancellation});

  final CancellationToken? cancellation;

  @override
  DateTime get now => DateTime.utc(2026, 1, 15, 12, 0, 0);

  @override
  int get nowMillis => now.millisecondsSinceEpoch;

  @override
  Future<void> sleep(Duration by) => Future<void>.delayed(by);

  @override
  Timer createTimer(Duration by, void Function() callback) {
    cancellation?.cancel('clock failed');
    throw StateError('createTimer failed');
  }
}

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

    test('maps the abort failure when a synchronous invoke throw races a cancellation', () async {
      // invoke() throws synchronously and cancels the context as it does: the
      // sync-throw catch sees the abort failure and returns it (not the raw
      // error), covering the abort branch of that catch.
      final context = ZfaContext.root();
      final result = await guard.run(() {
        context.cancellation.cancel('raced');
        throw StateError('sync boom');
      }, context: context);
      expect(result.errorOrNull, isA<CancelledFailure>());
    });

    test('refuses at the preflight when the context is cancelled before invoking', () async {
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
      'contains a clock failure in the post-flight guard and maps it (no abort)',
      () async {
        // The post-invoke catch (no abort set) maps the thrown clock error
        // instead of letting it escape as a raw throw.
        final context = ZfaContext.root(
          clock: _ThrowingClock(),
          deadline: DateTime.utc(2026, 1, 15, 12, 0, 10),
        );
        final result = await guard.run(() async => 42, context: context);
        expect(result.isErr, isTrue);
        expect(result.errorOrNull, isA<AppFailure>());
      },
    );

    test(
      'the abort supersedes a clock failure in the post-flight guard',
      () async {
        // The same clock failure, but the context was cancelled while the
        // timer was being created: the abort failure wins over the mapped
        // clock error.
        final token = CancellationToken();
        final context = ZfaContext.root(
          clock: _ThrowingClock(cancellation: token),
          deadline: DateTime.utc(2026, 1, 15, 12, 0, 10),
          cancellation: token,
        );
        final result = await guard.run(() async => 42, context: context);
        expect(result.errorOrNull, isA<CancelledFailure>());
      },
    );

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

    test('answers the abort failure when the platform error wins the race but '
        'the context is cancelled by post-flight', () async {
      final context = ZfaContext.root();
      final completer = Completer<int>();
      final pending = guard.run(() => completer.future, context: context);
      // The error lands before the cancel in the same turn: the error
      // handler is registered before the abort handler, so the mapped error
      // wins the race. Post-flight must still discard it for the abort
      // failure — the contract promises the abort for a value OR a mapped
      // error that arrived after the context became done.
      completer.completeError(StateError('native teardown'));
      context.cancellation.cancel();
      final result = await pending;
      expect(result.errorOrNull, isA<CancelledFailure>());
      expect(result.valueOrNull, isNull);
    });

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

    // #664: the in-flight race. The old code awaited `pending` with no
    // cancellation listener and bounded the deadline with a wall-clock
    // `Future.timeout`, so a stalled call never returned on cancel and the
    // deadline did not follow the context clock.
    test(
      'cancelling a stalled call returns CancelledFailure promptly',
      () async {
        final context = ZfaContext.root();
        final stalled = Completer<int>(); // never completed: truly stalled
        final pending = guard.run(() => stalled.future, context: context);
        context.cancellation.cancel();
        final result = await pending.timeout(
          const Duration(seconds: 2),
          onTimeout: () => fail('guard did not return promptly after cancel'),
        );
        expect(result.errorOrNull, isA<CancelledFailure>());
        expect(result.valueOrNull, isNull);
      },
    );

    test(
      'fires the deadline under a virtual clock without wall-time waiting',
      () async {
        final clock = ZfaVirtualClock.atEpoch(DateTime.utc(2026, 1, 1));
        final context = ZfaContext.root(
          clock: clock,
          deadline: clock.now.add(const Duration(seconds: 30)),
        );
        final pending = guard.run(
          () => Completer<int>().future,
          context: context,
        );
        final stopwatch = Stopwatch()..start();
        clock.advance(const Duration(seconds: 31));
        final result = await pending.timeout(
          const Duration(seconds: 2),
          onTimeout: () => fail(
            'deadline did not fire when virtual time crossed it; '
            'the await used a wall-clock timeout instead',
          ),
        );
        stopwatch.stop();
        expect(result.errorOrNull, isA<TimeoutFailure>());
        expect(stopwatch.elapsed, lessThan(const Duration(seconds: 1)));
      },
    );

    test(
      'a call that completes before the virtual deadline still answers Ok',
      () async {
        final clock = ZfaVirtualClock.atEpoch(DateTime.utc(2026, 1, 1));
        final context = ZfaContext.root(
          clock: clock,
          deadline: clock.now.add(const Duration(seconds: 30)),
        );
        final result = await guard.run(() async => 5, context: context);
        expect(result.valueOrNull, 5);
        expect(result.errorOrNull, isNull);
      },
    );

    test(
      'a synchronous throw after cancel answers the abort failure, not the map',
      () async {
        // The `on Object` catch in run()'s sync-throw path (zfa_platform_call_guard.dart:
        // 118-120): once the context is done, the abort supersedes the mapped error.
        final context = ZfaContext.root();
        final result = await guard.run<int>(
          () {
            context.cancellation.cancel(); // sets abortFailure before the throw
            throw StateError('late native');
          },
          context: context,
        );
        expect(result.errorOrNull, isA<CancelledFailure>());
        expect(result.errorOrNull, isNot(isA<UnexpectedFailure>()));
      },
    );

    test(
      'an in-flight fault after cancel answers the abort failure',
      () async {
        // The post-flight catch (zfa_platform_call_guard.dart:118-122): a fault
        // that lands after the context became done returns the abort failure.
        final context = ZfaContext.root();
        final completer = Completer<int>();
        final pending = guard.run<int>(() => completer.future, context: context);
        context.cancellation.cancel();
        completer.completeError(StateError('late'));
        final result = await pending;
        expect(result.errorOrNull, isA<CancelledFailure>());
      },
    );
  });
}
