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
      final result = await guard.run<int>(() {
        context.cancellation.cancel('raced');
        throw StateError('sync boom');
      }, context: context);
      expect(result.errorOrNull, isA<CancelledFailure>());
    });

    test(
      'refuses at the preflight when the context is cancelled before invoking',
      () async {
        final context = ZfaContext.root();
        context.cancellation.cancel();
        var invoked = false;
        final result = await guard.run(() async {
          invoked = true;
          return 1;
        }, context: context);
        expect(invoked, isFalse);
        expect(result.errorOrNull, isA<CancelledFailure>());
      },
    );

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

    test('contains a clock failure in the post-flight guard and maps it (no abort)', () async {
      // The post-invoke catch (no abort set) maps the thrown clock error
      // instead of letting it escape as a raw throw.
      final context = ZfaContext.root(
        clock: _ThrowingClock(),
        deadline: DateTime.utc(2026, 1, 15, 12, 0, 10),
      );
      final result = await guard.run(() async => 42, context: context);
      expect(result.isErr, isTrue);
      expect(result.errorOrNull, isA<AppFailure>());
    });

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

    test('answers the abort failure when a synchronous invoke throws after cancelling', () async {
      // The synchronous invoke throw (line ~78) must honour a context that
      // became aborted DURING the invoke, not only one already aborted at
      // preflight — otherwise the raw error would be mapped instead.
      final context = ZfaContext.root();
      final result = await guard.run<int>(() {
        context.cancellation.cancel();
        throw StateError('sync boom');
      }, context: context);
      expect(result.errorOrNull, isA<CancelledFailure>());
    });

    test(
      'a clock that throws while arming the deadline is mapped, not rethrown',
      () async {
        // The post-invoke catch (line ~117) with an abortable-false context
        // must map the throw instead of letting it escape run().
        final context = ZfaContext.root(
          clock: _ThrowingClock(),
          deadline: DateTime.utc(2026, 1, 15, 12, 0, 30),
        );
        final result = await guard.run<int>(() async => 1, context: context);
        expect(result.isErr, isTrue);
        expect(result.errorOrNull, isA<AppFailure>());
      },
    );

    test(
      'a clock that cancels then throws answers the abort failure',
      () async {
        // The same catch with the context aborted mid-flight must answer the
        // abort failure, not the mapped raw error.
        final cancellation = CancellationToken();
        final context = ZfaContext.root(
          clock: _ThrowingClock(cancellation: cancellation),
          deadline: DateTime.utc(2026, 1, 15, 12, 0, 30),
          cancellation: cancellation,
        );
        final result = await guard.run<int>(() async => 1, context: context);
        expect(result.errorOrNull, isA<CancelledFailure>());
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
      final clock = ZfaVirtualClock.atEpoch(DateTime.utc(2026, 1, 1));
      final context = ZfaContext.root(
        clock: clock,
        deadline: clock.now.add(const Duration(milliseconds: 20)),
      );
      // The guard fires the deadline through the context clock (#664), so the
      // virtual clock must be advanced for the pending call to complete;
      // advancing it makes the bound deterministic without wall-clock waiting.
      final pending = guard.run(
        () => Completer<int>().future,
        context: context,
      );
      clock.advance(const Duration(milliseconds: 21));
      final result = await pending;
      expect(result.errorOrNull, isA<TimeoutFailure>());
    });

    test('answers the abort failure when the invoke throws after cancelling '
        'the context', () async {
      // The preflight saw a live context; the invoke cancelled it and then
      // threw, so the throw must surface as the abort failure, not the
      // mapped platform error (guard lines 78-83).
      final context = ZfaContext.root();
      final result = await guard.run<int>(() {
        context.cancellation.cancel();
        throw StateError('late native failure');
      }, context: context);
      expect(result.errorOrNull, isA<CancelledFailure>());
      expect(result.valueOrNull, isNull);
    });

    test(
      'answers the abort failure when the clock cannot schedule the deadline '
      'on a live context',
      () async {
        // A clock that fails to schedule the deadline hop must not escape as a
        // throw: the guard maps it (guard lines 117-122).
        final result = await guard.run(
          () => Completer<int>().future,
          context: ZfaContext.root(
            clock: _ThrowingClock(),
            deadline: _clock.now.add(const Duration(seconds: 30)),
          ),
        );
        expect(result.isErr, isTrue);
        expect(result.errorOrNull, isA<UnexpectedFailure>());
      },
    );

    test('answers the abort failure when the clock cannot schedule the '
        'deadline after the context was cancelled', () async {
      final context = ZfaContext.root(
        clock: _ThrowingClock(),
        deadline: _clock.now.add(const Duration(seconds: 30)),
      );
      final result = await guard.run(() {
        context.cancellation.cancel();
        return Completer<int>().future;
      }, context: context);
      expect(result.errorOrNull, isA<CancelledFailure>());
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
        final result = await guard.run<int>(() {
          context.cancellation.cancel(); // sets abortFailure before the throw
          throw StateError('late native');
        }, context: context);
        expect(result.errorOrNull, isA<CancelledFailure>());
        expect(result.errorOrNull, isNot(isA<UnexpectedFailure>()));
      },
    );

    test('an in-flight fault after cancel answers the abort failure', () async {
      // The post-flight catch (zfa_platform_call_guard.dart:118-122): a fault
      // that lands after the context became done returns the abort failure.
      final context = ZfaContext.root();
      final completer = Completer<int>();
      final pending = guard.run<int>(() => completer.future, context: context);
      context.cancellation.cancel();
      completer.completeError(StateError('late'));
      final result = await pending;
      expect(result.errorOrNull, isA<CancelledFailure>());
    });

    test(
      'answers the abort failure when a synchronous throw cancels the context '
      'first',
      () async {
        final context = ZfaContext.root();
        final result = await guard.run<int>(() {
          context.cancellation.cancel('cancelled inside invoke');
          throw StateError('native teardown');
        }, context: context);
        expect(result.errorOrNull, isA<CancelledFailure>());
        expect(
          result.errorOrNull!.message,
          contains('cancelled inside invoke'),
        );
      },
    );

    test('maps a throwing clock timer through the failure mapper', () async {
      final clock = _ThrowingTimerClock(DateTime.utc(2026, 1, 1));
      final context = ZfaContext.root(
        clock: clock,
        deadline: clock.now.add(const Duration(seconds: 1)),
      );
      final result = await guard.run<int>(
        () => Completer<int>().future, // never completes
        context: context,
      );
      expect(result.errorOrNull, isA<UnexpectedFailure>());
      expect(result.errorOrNull!.code, zfaPlatformNativeErrorCode);
    });

    test(
      'answers the abort failure when timer setup throws after cancelling the '
      'context',
      () async {
        final clock = _ThrowingTimerClock(DateTime.utc(2026, 1, 1));
        final context = ZfaContext.root(
          clock: clock,
          deadline: clock.now.add(const Duration(seconds: 1)),
        );
        clock.onCreateTimer = () =>
            context.cancellation.cancel('timer setup aborted');
        final result = await guard.run<int>(
          () => Completer<int>().future, // never completes
          context: context,
        );
        expect(result.errorOrNull, isA<CancelledFailure>());
      },
    );
  });
}

/// A clock whose deadline timer setup throws, so the guard's in-flight catch
/// path is exercised.
final class _ThrowingTimerClock implements ZfaClock {
  _ThrowingTimerClock(this._now);

  final DateTime _now;
  void Function()? onCreateTimer;

  @override
  DateTime get now => _now;

  @override
  int get nowMillis => _now.millisecondsSinceEpoch;

  @override
  Future<void> sleep(Duration by) async {}

  @override
  Timer createTimer(Duration by, void Function() callback) {
    onCreateTimer?.call();
    throw StateError('timer setup failed');
  }
}
