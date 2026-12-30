import 'dart:async';

import 'package:test/test.dart';
import 'package:zuraffa_core/runtime.dart';

ZfaNext<String, String> _next(
  FutureOr<Result<String, AppFailure>> Function(String input) body,
) =>
    (input, _) async => body(input);

ZfaNext<String, String> _ok([String value = 'ok']) =>
    _next((input) => Ok<String, AppFailure>('$value:$input'));

ZfaNext<String, String> _fail(AppFailure failure) =>
    _next((_) => Err<String, AppFailure>(failure));

AppFailure _retryable([String message = 'boom']) =>
    AppFailure.network(message: message);

AppFailure _permanent() => AppFailure.policyDenied(message: 'nope');

/// Matches an [ArgumentError] naming [name] as the offending parameter.
Matcher _argumentError(String name) =>
    throwsA(isA<ArgumentError>().having((error) => error.name, 'name', name));

/// A clock a test can move in either direction, unlike a [ZfaVirtualClock]
/// (which never runs backward by design).
final class _SteppingClock implements ZfaClock {
  _SteppingClock(this._now);

  DateTime _now;

  @override
  DateTime get now => _now;

  @override
  int get nowMillis => _now.millisecondsSinceEpoch;

  @override
  Future<void> sleep(Duration by) async => stepBy(by);

  @override
  Timer createTimer(Duration by, void Function() callback) =>
      Timer(by, callback);

  void stepBy(Duration by) => _now = _now.add(by);
}

/// A clock whose timer fires at once, before its due instant: the deadline
/// guard must still abort a queued waiter instead of waiting forever.
final class _EagerClock implements ZfaClock {
  _EagerClock(this._now);

  final DateTime _now;

  @override
  DateTime get now => _now;

  @override
  int get nowMillis => _now.millisecondsSinceEpoch;

  @override
  Future<void> sleep(Duration by) async {}

  @override
  Timer createTimer(Duration by, void Function() callback) =>
      Timer(Duration.zero, callback);
}

/// A clock that records the timers its owner schedules, so a test can prove an
/// ended wait was cancelled rather than left pending.
final class _RecordingClock implements ZfaClock {
  _RecordingClock(this.inner);

  final ZfaVirtualClock inner;
  final List<Timer> timers = <Timer>[];

  @override
  DateTime get now => inner.now;

  @override
  int get nowMillis => inner.nowMillis;

  @override
  Future<void> sleep(Duration by) => inner.sleep(by);

  @override
  Timer createTimer(Duration by, void Function() callback) {
    final timer = inner.createTimer(by, callback);
    timers.add(timer);
    return timer;
  }
}

void main() {
  group('CircuitBreakerMiddleware', () {
    late ZfaVirtualClock clock;
    late ZfaContext context;

    setUp(() {
      clock = ZfaVirtualClock(1);
      context = ZfaContext.root(clock: clock);
    });

    CircuitBreakerMiddleware<String, String> breaker({
      int failureThreshold = 2,
      Duration resetTimeout = const Duration(seconds: 10),
    }) => CircuitBreakerMiddleware<String, String>(
      clock: clock,
      failureThreshold: failureThreshold,
      resetTimeout: resetTimeout,
      channel: 'api',
    );

    test('rejects a non-positive threshold and a non-positive timeout', () {
      expect(
        () => CircuitBreakerMiddleware<String, String>(
          clock: clock,
          failureThreshold: 0,
        ),
        _argumentError('failureThreshold'),
      );
      expect(
        () => CircuitBreakerMiddleware<String, String>(
          clock: clock,
          resetTimeout: Duration.zero,
        ),
        _argumentError('resetTimeout'),
      );
      expect(
        () => CircuitBreakerMiddleware<String, String>(
          clock: clock,
          resetTimeout: const Duration(seconds: -1),
        ),
        _argumentError('resetTimeout'),
      );
    });

    test('the default reset timeout is a usable thirty seconds', () async {
      final circuit = CircuitBreakerMiddleware<String, String>(clock: clock);
      expect(circuit.resetTimeout, const Duration(seconds: 30));
      expect((await circuit.intercept('a', context, _ok())).isOk, isTrue);
    });

    test('closed passes calls through and an Ok resets the count', () async {
      final circuit = breaker();
      var calls = 0;
      Future<Result<String, AppFailure>> counting(
        String input,
        ZfaContext context,
      ) async {
        calls++;
        return Ok<String, AppFailure>('ok:$input');
      }

      expect(
        (await circuit.intercept('a', context, _fail(_retryable()))).isErr,
        isTrue,
      );
      expect(circuit.consecutiveFailures, 1);
      expect(circuit.state, ZfaCircuitState.closed);

      final recovered = await circuit.intercept('a', context, counting);
      expect(recovered.valueOrNull, 'ok:a');
      expect(calls, 1);
      expect(circuit.consecutiveFailures, 0);
      expect(circuit.state, ZfaCircuitState.closed);
    });

    test(
      'opens at the threshold and fails fast without calling next',
      () async {
        final circuit = breaker();
        var calls = 0;
        Future<Result<String, AppFailure>> failing(
          String input,
          ZfaContext context,
        ) async {
          calls++;
          return Err<String, AppFailure>(_retryable());
        }

        await circuit.intercept('a', context, failing);
        expect(circuit.state, ZfaCircuitState.closed, reason: 'one below');
        await circuit.intercept('a', context, failing);
        expect(circuit.state, ZfaCircuitState.open);
        expect(circuit.consecutiveFailures, 2);

        final fast = await circuit.intercept('a', context, failing);
        expect(calls, 2, reason: 'the open breaker never reaches next');
        expect(fast.errorOrNull, isA<NetworkFailure>());
        expect(fast.errorOrNull!.code, 'circuit_open');
        expect(
          (fast.errorOrNull! as NetworkFailure).retryAfter,
          const Duration(seconds: 10),
        );
      },
    );

    test('retryAfter counts down with the clock', () async {
      final circuit = breaker();
      await circuit.intercept('a', context, _fail(_retryable()));
      await circuit.intercept('a', context, _fail(_retryable()));

      clock.advance(const Duration(seconds: 4));

      final fast = await circuit.intercept('a', context, _ok());
      expect(
        (fast.errorOrNull! as NetworkFailure).retryAfter,
        const Duration(seconds: 6),
      );
    });

    test('a non-retryable failure neither counts nor resets', () async {
      final circuit = breaker();
      await circuit.intercept('a', context, _fail(_retryable()));
      await circuit.intercept('a', context, _fail(_permanent()));
      expect(circuit.consecutiveFailures, 1);
      expect(circuit.state, ZfaCircuitState.closed);

      await circuit.intercept('a', context, _fail(_retryable()));
      expect(circuit.state, ZfaCircuitState.open);
    });

    test('at the reset instant one probe runs and an Ok closes it', () async {
      final circuit = breaker();
      await circuit.intercept('a', context, _fail(_retryable()));
      await circuit.intercept('a', context, _fail(_retryable()));
      expect(circuit.state, ZfaCircuitState.open);

      clock.advance(const Duration(seconds: 10));
      // The raw state stays open until a call asks to be the probe.
      expect(circuit.state, ZfaCircuitState.open);

      final probe = await circuit.intercept('a', context, _ok());
      expect(probe.valueOrNull, 'ok:a');
      expect(circuit.state, ZfaCircuitState.closed);
      expect(circuit.consecutiveFailures, 0);
    });

    test(
      'one microsecond before the reset instant it still fails fast',
      () async {
        final circuit = breaker();
        await circuit.intercept('a', context, _fail(_retryable()));
        await circuit.intercept('a', context, _fail(_retryable()));

        clock.advance(
          const Duration(seconds: 10) - const Duration(microseconds: 1),
        );

        final fast = await circuit.intercept('a', context, _ok());
        expect(fast.isErr, isTrue);
        expect(fast.errorOrNull!.code, 'circuit_open');
      },
    );

    test('a failed probe re-opens with a fresh reset instant', () async {
      final circuit = breaker();
      await circuit.intercept('a', context, _fail(_retryable()));
      await circuit.intercept('a', context, _fail(_retryable()));
      clock.advance(const Duration(seconds: 10));

      final probe = await circuit.intercept('a', context, _fail(_retryable()));
      expect(probe.isErr, isTrue);
      expect(circuit.state, ZfaCircuitState.open);

      final fast = await circuit.intercept('a', context, _ok());
      expect(
        (fast.errorOrNull! as NetworkFailure).retryAfter,
        const Duration(seconds: 10),
        reason: 'the reset instant restarted at the failed probe',
      );
    });

    test('a second call during the probe fails fast', () async {
      final circuit = breaker();
      await circuit.intercept('a', context, _fail(_retryable()));
      await circuit.intercept('a', context, _fail(_retryable()));
      clock.advance(const Duration(seconds: 10));

      final gate = Completer<Result<String, AppFailure>>();
      final probe = circuit.intercept('a', context, (_, _) => gate.future);
      expect(circuit.state, ZfaCircuitState.halfOpen);

      final second = await circuit.intercept('a', context, _ok());
      expect(second.errorOrNull!.code, 'circuit_open');
      expect(
        (second.errorOrNull! as NetworkFailure).retryAfter,
        Duration.zero,
        reason: 'a probe is in flight, so no wait is known',
      );

      gate.complete(Ok<String, AppFailure>('probe'));
      expect((await probe).valueOrNull, 'probe');
      expect(circuit.state, ZfaCircuitState.closed);
    });

    test('an answered probe with a non-retryable failure closes it', () async {
      final circuit = breaker();
      await circuit.intercept('a', context, _fail(_retryable()));
      await circuit.intercept('a', context, _fail(_retryable()));
      clock.advance(const Duration(seconds: 10));

      final probe = await circuit.intercept('a', context, _fail(_permanent()));
      expect(probe.isErr, isTrue);
      expect(
        circuit.state,
        ZfaCircuitState.closed,
        reason: 'the endpoint answered, so the machine resolves',
      );

      final gate = Completer<Result<String, AppFailure>>();
      var entered = 0;
      Future<Result<String, AppFailure>> counting(String _, ZfaContext _) {
        entered++;
        return gate.future;
      }

      final first = circuit.intercept('a', context, counting);
      final second = circuit.intercept('b', context, counting);
      expect(entered, 2, reason: 'no probe serializes the channel');
      gate.complete(Ok<String, AppFailure>('done'));
      await first;
      await second;
    });

    test(
      'a half-open probe returning Err(NotFoundFailure) still closes it',
      () async {
        final circuit = breaker();
        await circuit.intercept('a', context, _fail(_retryable()));
        await circuit.intercept('a', context, _fail(_retryable()));
        expect(circuit.state, ZfaCircuitState.open);
        clock.advance(const Duration(seconds: 10));

        final probe = await circuit.intercept(
          'a',
          context,
          _fail(AppFailure.notFound(message: 'missing')),
        );

        expect(probe.isErr, isTrue);
        expect(
          circuit.state,
          ZfaCircuitState.closed,
          reason: 'the endpoint answered, so the machine resolves',
        );
        expect(circuit.consecutiveFailures, 0);
      },
    );

    test(
      'a returned cancelled failure in a closed breaker stays closed',
      () async {
        final circuit = breaker();
        await circuit.intercept('a', context, _fail(_retryable()));
        expect(circuit.consecutiveFailures, 1);
        expect(circuit.state, ZfaCircuitState.closed);

        final rejected = await circuit.intercept(
          'a',
          context,
          _fail(AppFailure.cancelled(message: 'user left')),
        );

        expect(rejected.isErr, isTrue);
        expect(
          circuit.state,
          ZfaCircuitState.closed,
          reason: 'a caller verdict is not an outage',
        );
        expect(
          circuit.consecutiveFailures,
          1,
          reason: 'and is not counted as an endpoint failure',
        );
      },
    );

    test('a thrown failure is counted like a returned Err', () async {
      final circuit = breaker();
      Future<Result<String, AppFailure>> throwing(
        String _,
        ZfaContext _,
      ) async {
        throw _retryable('thrown');
      }

      await expectLater(
        circuit.intercept('a', context, throwing),
        throwsA(isA<NetworkFailure>()),
      );
      await expectLater(
        circuit.intercept('a', context, throwing),
        throwsA(isA<NetworkFailure>()),
      );

      expect(circuit.state, ZfaCircuitState.open);
      expect(circuit.consecutiveFailures, 2);
    });

    /// A next that runs the context's cooperative checkpoint first.
    ZfaNext<String, String> checkpoint() => (input, ctx) async {
      ctx.throwIfCancelled();
      return Ok<String, AppFailure>('ok:$input');
    };

    ZfaContext cancelledContext(String reason) {
      final cancellation = CancellationToken();
      cancellation.cancel(reason);
      return ZfaContext.root(clock: clock, cancellation: cancellation);
    }

    ZfaContext expiredContext() => ZfaContext.root(
      clock: clock,
      deadline: clock.now.subtract(const Duration(seconds: 1)),
    );

    test('a caller cancellation leaves a closed breaker untouched', () async {
      final circuit = breaker();
      await circuit.intercept('a', context, _fail(_retryable()));
      expect(circuit.consecutiveFailures, 1);

      await expectLater(
        circuit.intercept('a', cancelledContext('user left'), checkpoint()),
        throwsA(isA<ZfaContextAbortedException>()),
      );
      expect(circuit.state, ZfaCircuitState.closed);
      expect(
        circuit.consecutiveFailures,
        1,
        reason: 'a caller abort is not an upstream failure',
      );
    });

    test('a deadline expiry leaves a closed breaker untouched', () async {
      final circuit = breaker();
      await circuit.intercept('a', context, _fail(_retryable()));

      await expectLater(
        circuit.intercept('a', expiredContext(), checkpoint()),
        throwsA(isA<ZfaContextAbortedException>()),
      );
      expect(circuit.state, ZfaCircuitState.closed);
      expect(circuit.consecutiveFailures, 1);
    });

    test('a cancelled half-open probe is rolled back, not answered', () async {
      final circuit = breaker();
      await circuit.intercept('a', context, _fail(_retryable()));
      await circuit.intercept('a', context, _fail(_retryable()));
      expect(circuit.state, ZfaCircuitState.open);
      clock.advance(const Duration(seconds: 10));

      await expectLater(
        circuit.intercept('a', cancelledContext('user left'), checkpoint()),
        throwsA(isA<ZfaContextAbortedException>()),
      );
      expect(
        circuit.state,
        ZfaCircuitState.open,
        reason: 'the probe never answered, so it is not a success',
      );
      expect(
        circuit.consecutiveFailures,
        2,
        reason: 'the trip point admission pre-set is rolled back',
      );

      final probe = await circuit.intercept('a', context, _ok());
      expect(probe.valueOrNull, 'ok:a');
      expect(circuit.state, ZfaCircuitState.closed);
    });

    test(
      'a half-open probe returning Err(CancelledFailure) rolls back to open',
      () async {
        final circuit = breaker();
        await circuit.intercept('a', context, _fail(_retryable()));
        await circuit.intercept('a', context, _fail(_retryable()));
        expect(circuit.state, ZfaCircuitState.open);
        clock.advance(const Duration(seconds: 10));

        final probe = await circuit.intercept(
          'a',
          context,
          _fail(AppFailure.cancelled(message: 'user left')),
        );

        expect(probe.isErr, isTrue);
        expect(probe.errorOrNull, isA<CancelledFailure>());
        expect(
          circuit.state,
          ZfaCircuitState.open,
          reason: 'a cancelled probe proves nothing about endpoint health',
        );
        expect(
          circuit.consecutiveFailures,
          2,
          reason: 'the trip-point admission pre-set is rolled back',
        );

        // The next eligible call probes again and closes on the Ok.
        final retry = await circuit.intercept('a', context, _ok());
        expect(retry.valueOrNull, 'ok:a');
        expect(circuit.state, ZfaCircuitState.closed);
      },
    );

    test(
      'a half-open probe throwing a typed CancelledFailure rolls back to open',
      () async {
        final circuit = breaker();
        await circuit.intercept('a', context, _fail(_retryable()));
        await circuit.intercept('a', context, _fail(_retryable()));
        expect(circuit.state, ZfaCircuitState.open);
        clock.advance(const Duration(seconds: 10));

        Future<Result<String, AppFailure>> throwingCancelled(
          String _,
          ZfaContext _,
        ) async {
          throw AppFailure.cancelled(message: 'user left');
        }

        await expectLater(
          circuit.intercept('a', context, throwingCancelled),
          throwsA(isA<CancelledFailure>()),
        );
        expect(circuit.state, ZfaCircuitState.open);
        expect(circuit.consecutiveFailures, 2);

        final retry = await circuit.intercept('a', context, _ok());
        expect(retry.valueOrNull, 'ok:a');
        expect(circuit.state, ZfaCircuitState.closed);
      },
    );

    test(
      'a half-open probe that outlives its deadline is rolled back too',
      () async {
        final circuit = breaker();
        await circuit.intercept('a', context, _fail(_retryable()));
        await circuit.intercept('a', context, _fail(_retryable()));
        clock.advance(const Duration(seconds: 10));

        await expectLater(
          circuit.intercept('a', expiredContext(), checkpoint()),
          throwsA(isA<ZfaContextAbortedException>()),
        );
        expect(circuit.state, ZfaCircuitState.open);
        expect(circuit.consecutiveFailures, 2);
      },
    );

    test('an aborted probe restores the count a failed probe left', () async {
      final circuit = breaker();
      await circuit.intercept('a', context, _fail(_retryable()));
      await circuit.intercept('a', context, _fail(_retryable()));
      clock.advance(const Duration(seconds: 10));
      await circuit.intercept('a', context, _fail(_retryable()));
      expect(circuit.state, ZfaCircuitState.open);
      expect(circuit.consecutiveFailures, 3);

      clock.advance(const Duration(seconds: 10));
      await expectLater(
        circuit.intercept('a', cancelledContext('user left'), checkpoint()),
        throwsA(isA<ZfaContextAbortedException>()),
      );
      expect(circuit.state, ZfaCircuitState.open);
      expect(
        circuit.consecutiveFailures,
        3,
        reason: 'an unanswered probe changes nothing',
      );
    });

    test('a raw probe error is rolled back like an abort', () async {
      final circuit = breaker();
      await circuit.intercept('a', context, _fail(_retryable()));
      await circuit.intercept('a', context, _fail(_retryable()));
      clock.advance(const Duration(seconds: 10));
      await circuit.intercept('a', context, _fail(_retryable()));
      expect(circuit.state, ZfaCircuitState.open);
      expect(circuit.consecutiveFailures, 3);

      clock.advance(const Duration(seconds: 10));
      await expectLater(
        circuit.intercept(
          'a',
          context,
          (_, _) async => throw StateError('probe exploded'),
        ),
        throwsStateError,
      );
      expect(
        circuit.state,
        ZfaCircuitState.open,
        reason: 'an untyped probe throw never strands half-open',
      );
      expect(
        circuit.consecutiveFailures,
        3,
        reason: 'the unanswered probe is rolled back',
      );

      final probe = await circuit.intercept('a', context, _ok());
      expect(probe.valueOrNull, 'ok:a');
      expect(circuit.state, ZfaCircuitState.closed);
    });

    test('a raw error outside a probe leaves the breaker untouched', () async {
      final circuit = breaker();
      await circuit.intercept('a', context, _fail(_retryable()));

      await expectLater(
        circuit.intercept(
          'a',
          context,
          (_, _) async => throw StateError('local bug'),
        ),
        throwsStateError,
      );
      expect(circuit.state, ZfaCircuitState.closed);
      expect(circuit.consecutiveFailures, 1);
    });
  });

  group('BulkheadMiddleware', () {
    late ZfaVirtualClock clock;
    late ZfaContext context;

    setUp(() {
      clock = ZfaVirtualClock(1);
      context = ZfaContext.root(clock: clock);
    });

    test('rejects a non-positive concurrency and a negative queue', () {
      expect(
        () => BulkheadMiddleware<String, String>(maxConcurrent: 0),
        _argumentError('maxConcurrent'),
      );
      expect(
        () => BulkheadMiddleware<String, String>(maxWaiting: -1),
        _argumentError('maxWaiting'),
      );
    });

    test('a call is rejected only once the queue is full', () async {
      final bulkhead = BulkheadMiddleware<String, String>(
        maxConcurrent: 1,
        maxWaiting: 1,
      );
      final gate = Completer<Result<String, AppFailure>>();
      final first = bulkhead.intercept('a', context, (_, _) => gate.future);
      final second = bulkhead.intercept('b', context, _ok());
      expect(bulkhead.waiting, 1, reason: 'the one queue slot was free');

      final third = await bulkhead.intercept('c', context, _ok());
      expect(third.isErr, isTrue);

      gate.complete(Ok<String, AppFailure>('a'));
      await first;
      await second;
      expect(bulkhead.inFlight, 0);
    });

    test('rejects a call once in-flight and queue are full', () async {
      final bulkhead = BulkheadMiddleware<String, String>(
        maxConcurrent: 1,
        maxWaiting: 0,
        channel: 'scraper',
      );
      final gate = Completer<Result<String, AppFailure>>();
      final first = bulkhead.intercept('a', context, (_, _) => gate.future);

      final rejected = await bulkhead.intercept('b', context, _ok());
      expect(rejected.errorOrNull, isA<RateLimitFailure>());
      expect(rejected.errorOrNull!.message, contains('scraper'));
      expect((rejected.errorOrNull! as RateLimitFailure).scope, 'scraper');

      gate.complete(Ok<String, AppFailure>('first'));
      expect((await first).valueOrNull, 'first');
      expect(bulkhead.inFlight, 0);
    });

    test('a waiter takes the freed slot in FIFO order', () async {
      final bulkhead = BulkheadMiddleware<String, String>(
        maxConcurrent: 1,
        maxWaiting: 2,
      );
      final started = <String>[];
      final gates = <Completer<Result<String, AppFailure>>>[];
      Future<Result<String, AppFailure>> slow(
        String input,
        ZfaContext context,
      ) {
        started.add(input);
        final gate = Completer<Result<String, AppFailure>>();
        gates.add(gate);
        return gate.future;
      }

      final first = bulkhead.intercept('a', context, slow);
      final second = bulkhead.intercept('b', context, slow);
      final third = bulkhead.intercept('c', context, slow);
      await pumpEventQueue();
      expect(bulkhead.inFlight, 1);
      expect(bulkhead.waiting, 2);

      gates[0].complete(Ok<String, AppFailure>('a'));
      await first;
      await pumpEventQueue();
      expect(started, ['a', 'b']);
      expect(bulkhead.inFlight, 1);
      expect(bulkhead.waiting, 1);

      gates[1].complete(Ok<String, AppFailure>('b'));
      await second;
      await pumpEventQueue();
      expect(started, ['a', 'b', 'c']);

      gates[2].complete(Ok<String, AppFailure>('c'));
      await third;
      expect(bulkhead.inFlight, 0);
      expect(bulkhead.waiting, 0);
    });

    test('a throwing call releases its slot', () async {
      final bulkhead = BulkheadMiddleware<String, String>(maxConcurrent: 1);
      final throwing = bulkhead.intercept(
        'a',
        context,
        (_, _) async => throw StateError('handler exploded'),
      );
      await expectLater(throwing, throwsStateError);
      expect(bulkhead.inFlight, 0);

      expect(
        (await bulkhead.intercept('b', context, _ok())).valueOrNull,
        'ok:b',
      );
    });

    test('a cancelled waiter unwinds with its typed abort', () async {
      final bulkhead = BulkheadMiddleware<String, String>(
        maxConcurrent: 1,
        maxWaiting: 1,
      );
      final cancellation = CancellationToken();
      final cancelledContext = ZfaContext.root(
        clock: ZfaVirtualClock(1),
        cancellation: cancellation,
      );
      final gate = Completer<Result<String, AppFailure>>();
      final first = bulkhead.intercept('a', context, (_, _) => gate.future);
      final second = bulkhead.intercept('b', cancelledContext, _ok());
      final expectation = expectLater(
        second,
        throwsA(isA<ZfaContextAbortedException>()),
      );

      cancellation.cancel('user left');
      gate.complete(Ok<String, AppFailure>('first'));
      await first;

      await expectation;
      expect(bulkhead.inFlight, 0);
    });

    test('a queued waiter wakes on cancellation, freeing its slot', () async {
      final bulkhead = BulkheadMiddleware<String, String>(
        maxConcurrent: 1,
        maxWaiting: 1,
      );
      final cancellation = CancellationToken();
      final cancelledContext = ZfaContext.root(
        clock: ZfaVirtualClock(1),
        cancellation: cancellation,
      );
      final gate = Completer<Result<String, AppFailure>>();
      final first = bulkhead.intercept('a', context, (_, _) => gate.future);
      final second = bulkhead.intercept('b', cancelledContext, _ok());
      expect(bulkhead.waiting, 1);

      cancellation.cancel('user left');
      expect(
        bulkhead.waiting,
        0,
        reason: 'the cancelled waiter leaves the queue at once',
      );
      await expectLater(second, throwsA(isA<ZfaContextAbortedException>()));
      expect(bulkhead.inFlight, 1, reason: 'the running call still holds it');

      final third = bulkhead.intercept('c', context, _ok());
      expect(bulkhead.waiting, 1, reason: 'the freed queue slot is reusable');

      gate.complete(Ok<String, AppFailure>('first'));
      await first;
      expect((await third).valueOrNull, 'ok:c');
      expect(bulkhead.inFlight, 0);
    });

    test('a waiter with an expired deadline never queues', () async {
      final bulkhead = BulkheadMiddleware<String, String>(
        maxConcurrent: 1,
        maxWaiting: 1,
      );
      final gate = Completer<Result<String, AppFailure>>();
      final first = bulkhead.intercept('a', context, (_, _) => gate.future);
      final expired = ZfaContext.root(
        clock: context.clock,
        deadline: context.clock.now.subtract(const Duration(seconds: 1)),
      );

      final second = bulkhead.intercept('b', expired, _ok());
      expect(bulkhead.waiting, 0, reason: 'a done context never queues');
      await expectLater(second, throwsA(isA<ZfaContextAbortedException>()));

      gate.complete(Ok<String, AppFailure>('first'));
      await first;
      expect(bulkhead.inFlight, 0);
    });

    test('a queued waiter aborts when its deadline passes', () async {
      final bulkhead = BulkheadMiddleware<String, String>(
        maxConcurrent: 1,
        maxWaiting: 1,
      );
      final gate = Completer<Result<String, AppFailure>>();
      final first = bulkhead.intercept('a', context, (_, _) => gate.future);
      final expiring = ZfaContext.root(
        clock: clock,
        deadline: clock.now.add(const Duration(milliseconds: 50)),
      );

      final second = bulkhead.intercept('b', expiring, _ok());
      expect(bulkhead.waiting, 1);
      clock.advance(const Duration(milliseconds: 50));
      expect(
        expiring.isExpired(),
        isTrue,
        reason: 'the timer runs on the context clock, so the deadline passed',
      );
      await expectLater(
        second,
        throwsA(
          isA<ZfaContextAbortedException>().having(
            (abort) => abort.failure,
            'failure',
            isA<TimeoutFailure>(),
          ),
        ),
      );
      expect(bulkhead.waiting, 0);

      gate.complete(Ok<String, AppFailure>('first'));
      await first;
      expect(bulkhead.inFlight, 0);
    });

    test('a deadline timer that fires early still aborts the waiter', () async {
      final bulkhead = BulkheadMiddleware<String, String>(
        maxConcurrent: 1,
        maxWaiting: 1,
      );
      final gate = Completer<Result<String, AppFailure>>();
      final first = bulkhead.intercept('a', context, (_, _) => gate.future);
      final expiring = ZfaContext.root(
        clock: _EagerClock(clock.now),
        deadline: clock.now.add(const Duration(hours: 1)),
      );

      final second = bulkhead.intercept('b', expiring, _ok());
      expect(bulkhead.waiting, 1);
      await expectLater(
        second,
        throwsA(
          isA<ZfaContextAbortedException>().having(
            (abort) => abort.failure,
            'failure',
            isA<TimeoutFailure>(),
          ),
        ),
      );
      expect(
        expiring.isExpired(),
        isFalse,
        reason: 'the timer fired before the context deadline elapsed',
      );
      expect(bulkhead.waiting, 0);

      gate.complete(Ok<String, AppFailure>('first'));
      await first;
      expect(bulkhead.inFlight, 0);
    });

    test('a served waiter cancels its deadline timer', () async {
      final recording = _RecordingClock(ZfaVirtualClock(1));
      final bulkhead = BulkheadMiddleware<String, String>(
        maxConcurrent: 1,
        maxWaiting: 1,
      );
      final gate = Completer<Result<String, AppFailure>>();
      final first = bulkhead.intercept('a', context, (_, _) => gate.future);
      final waiterContext = ZfaContext.root(
        clock: recording,
        deadline: recording.now.add(const Duration(hours: 1)),
      );
      final second = bulkhead.intercept('b', waiterContext, _ok());
      expect(bulkhead.waiting, 1);
      final timer = recording.timers.single;
      expect(timer.isActive, isTrue);

      gate.complete(Ok<String, AppFailure>('first'));
      await first;
      expect((await second).valueOrNull, 'ok:b');
      expect(
        timer.isActive,
        isFalse,
        reason: 'a served waiter leaves no deadline timer behind',
      );
      expect(
        recording.inner.elapsed,
        Duration.zero,
        reason: 'the deadline never had to pass',
      );
    });

    test('a served waiter detaches its cancellation listener', () async {
      final cancellation = CancellationToken();
      final waiterContext = ZfaContext.root(
        clock: ZfaVirtualClock(1),
        cancellation: cancellation,
      );
      final bulkhead = BulkheadMiddleware<String, String>(
        maxConcurrent: 1,
        maxWaiting: 1,
      );
      final gate = Completer<Result<String, AppFailure>>();
      final first = bulkhead.intercept('a', context, (_, _) => gate.future);
      final second = bulkhead.intercept('b', waiterContext, _ok());
      expect(cancellation.cancelListenerCount, 1);

      gate.complete(Ok<String, AppFailure>('first'));
      await first;
      await second;
      expect(
        cancellation.cancelListenerCount,
        0,
        reason: 'a served waiter stops listening',
      );
    });

    test('a cancellation after the hand-off releases the slot', () async {
      final bulkhead = BulkheadMiddleware<String, String>(
        maxConcurrent: 1,
        maxWaiting: 1,
      );
      final cancellation = CancellationToken();
      final waiterContext = ZfaContext.root(
        clock: ZfaVirtualClock(1),
        cancellation: cancellation,
      );
      final gate = Completer<Result<String, AppFailure>>();
      final first = bulkhead.intercept('a', context, (_, _) => gate.future);
      final second = bulkhead.intercept('b', waiterContext, _ok());
      final expectation = expectLater(
        second,
        throwsA(isA<ZfaContextAbortedException>()),
      );

      gate.complete(Ok<String, AppFailure>('first'));
      // The hand-off runs in the first call's continuation; this microtask
      // runs right after it, while the waiter owns the slot but has not
      // resumed yet.
      await Future<void>.microtask(() => cancellation.cancel('late cancel'));

      await expectation;
      await first;
      expect(bulkhead.inFlight, 0, reason: 'the handed-off slot is released');
    });
  });

  group('RateLimitMiddleware', () {
    late ZfaVirtualClock clock;
    late ZfaContext context;

    setUp(() {
      clock = ZfaVirtualClock(1);
      context = ZfaContext.root(clock: clock);
    });

    RateLimitMiddleware<String, String> bucket({
      int maxTokens = 2,
      Duration refillInterval = const Duration(seconds: 1),
    }) => RateLimitMiddleware<String, String>(
      clock: clock,
      maxTokens: maxTokens,
      refillInterval: refillInterval,
      channel: 'media',
    );

    ZfaContext cancelledContext(String reason) {
      final cancellation = CancellationToken();
      cancellation.cancel(reason);
      return ZfaContext.root(clock: clock, cancellation: cancellation);
    }

    test('rejects a non-positive capacity and a non-positive interval', () {
      expect(
        () => RateLimitMiddleware<String, String>(clock: clock, maxTokens: 0),
        _argumentError('maxTokens'),
      );
      expect(
        () => RateLimitMiddleware<String, String>(
          clock: clock,
          refillInterval: Duration.zero,
        ),
        _argumentError('refillInterval'),
      );
      expect(
        () => RateLimitMiddleware<String, String>(
          clock: clock,
          refillInterval: const Duration(seconds: -1),
        ),
        _argumentError('refillInterval'),
      );
    });

    test('the default bucket holds ten tokens', () {
      final limit = RateLimitMiddleware<String, String>(clock: clock);
      expect(limit.maxTokens, 10);
      expect(limit.availableTokens, 10);
    });

    test('allows the full burst, then fails fast with the wait', () async {
      final limit = bucket();
      expect((await limit.intercept('a', context, _ok())).valueOrNull, 'ok:a');
      expect((await limit.intercept('a', context, _ok())).valueOrNull, 'ok:a');

      final rejected = await limit.intercept('a', context, _ok());
      expect(rejected.errorOrNull, isA<RateLimitFailure>());
      expect(rejected.errorOrNull!.message, contains('media'));
      expect((rejected.errorOrNull! as RateLimitFailure).scope, 'media');
      expect(
        (rejected.errorOrNull! as RateLimitFailure).retryAfter,
        const Duration(seconds: 1),
      );
    });

    test('retryAfter is the remaining fraction of the interval', () async {
      final limit = bucket(maxTokens: 1);
      await limit.intercept('a', context, _ok());

      clock.advance(const Duration(milliseconds: 400));

      final rejected = await limit.intercept('a', context, _ok());
      expect(
        (rejected.errorOrNull! as RateLimitFailure).retryAfter,
        const Duration(milliseconds: 600),
      );
    });

    test('a whole interval refills exactly one token', () async {
      final limit = bucket(maxTokens: 1);
      await limit.intercept('a', context, _ok());
      clock.advance(const Duration(seconds: 1));
      expect((await limit.intercept('a', context, _ok())).isOk, isTrue);
      expect((await limit.intercept('a', context, _ok())).isErr, isTrue);
    });

    test('refill is capped at the capacity', () async {
      final limit = bucket();
      await limit.intercept('a', context, _ok());
      await limit.intercept('a', context, _ok());
      clock.advance(const Duration(seconds: 100));
      expect(limit.availableTokens, 2);
    });

    test('idle time is not banked while the bucket is full', () async {
      final limit = bucket(maxTokens: 1);
      // A hundred intervals pass with the bucket full; the refill cursor
      // still advances, so the token spent now is not instantly replaced.
      clock.advance(const Duration(seconds: 100));
      await limit.intercept('a', context, _ok());

      final rejected = await limit.intercept('a', context, _ok());
      expect(rejected.isErr, isTrue);
      expect(
        (rejected.errorOrNull! as RateLimitFailure).retryAfter,
        const Duration(seconds: 1),
      );
    });

    test('availableTokens applies elapsed refill without spending', () async {
      final limit = bucket(maxTokens: 2);
      expect(limit.availableTokens, 2);
      clock.advance(const Duration(seconds: 1));
      expect(limit.availableTokens, 2, reason: 'capped');
      await limit.intercept('a', context, _ok());
      expect(limit.availableTokens, 1);
    });

    test(
      'a backward clock step rebases the bucket instead of wedging it',
      () async {
        final stepping = _SteppingClock(DateTime.utc(2026, 1, 1, 12));
        final limit = RateLimitMiddleware<String, String>(
          clock: stepping,
          maxTokens: 1,
          refillInterval: const Duration(seconds: 10),
        );
        final steppingContext = ZfaContext.root(clock: stepping);
        await limit.intercept('a', steppingContext, _ok());

        stepping.stepBy(const Duration(hours: -1)); // an NTP correction

        final rejected = await limit.intercept('a', steppingContext, _ok());
        expect(rejected.isErr, isTrue);
        expect(
          (rejected.errorOrNull! as RateLimitFailure).retryAfter,
          const Duration(seconds: 10),
          reason: 'rebased on the new now, not inflated by the backward step',
        );

        stepping.stepBy(const Duration(seconds: 10));
        expect(
          (await limit.intercept('a', steppingContext, _ok())).isOk,
          isTrue,
        );
      },
    );

    test(
      'a cancelled context returns Err(abortFailure) without spending a token',
      () async {
        final limit = bucket(maxTokens: 1);
        var nextCalls = 0;
        Future<Result<String, AppFailure>> counting(
          String input,
          ZfaContext context,
        ) async {
          nextCalls++;
          return Ok<String, AppFailure>('ok:$input');
        }

        final rejected = await limit.intercept(
          'a',
          cancelledContext('user left'),
          counting,
        );

        expect(rejected.errorOrNull, isA<CancelledFailure>());
        expect(nextCalls, 0, reason: 'a done context never reaches next');
        expect(
          limit.availableTokens,
          1,
          reason: 'the abort is answered before the bucket is touched',
        );

        // The token was NOT spent: the next live call still admits.
        expect(
          (await limit.intercept('b', context, counting)).valueOrNull,
          'ok:b',
        );
        expect(nextCalls, 1);
      },
    );

    test(
      'an expired context returns Err(abortFailure) without spending a token',
      () async {
        final limit = bucket(maxTokens: 1);
        final expired = ZfaContext.root(
          clock: clock,
          deadline: clock.now.subtract(const Duration(seconds: 1)),
        );
        var nextCalls = 0;
        Future<Result<String, AppFailure>> counting(
          String input,
          ZfaContext context,
        ) async {
          nextCalls++;
          return Ok<String, AppFailure>('ok:$input');
        }

        final rejected = await limit.intercept('a', expired, counting);

        expect(rejected.errorOrNull, isA<TimeoutFailure>());
        expect(nextCalls, 0, reason: 'a done context never reaches next');
        expect(limit.availableTokens, 1);

        expect(
          (await limit.intercept('b', context, counting)).valueOrNull,
          'ok:b',
        );
      },
    );
  });
}
