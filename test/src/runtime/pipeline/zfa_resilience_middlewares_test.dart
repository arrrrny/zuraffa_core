import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

/// TDD2 (issue #718) — direct mirrored unit tests for the top unmirrored core
/// runtime modules.
///
/// `lib/src/runtime/pipeline/zfa_middlewares.dart` ([RetryMiddleware]) and
/// `lib/src/runtime/pipeline/zfa_resilience_middlewares.dart`
/// ([CircuitBreakerMiddleware]) are the resilience onion; these tests drive the
/// real boundaries with a [ZfaVirtualClock] so every wait is deterministic.
void main() {
  group('RetryMiddleware', () {
    test('retry middleware obeys maxAttempts + backoff and short-circuits on non-retryable Failure', () async {
      final clock = ZfaVirtualClock(1);

      // maxAttempts = 3, backoff(n) = n seconds: two transient retryable
      // failures then success. Three attempts, total wait 1s + 2s = 3s.
      final retry = RetryMiddleware<String, String>(
        maxAttempts: 3,
        backoff: (attempt) => Duration(seconds: attempt),
        clock: clock,
      );
      final context = ZfaContext.root(clock: clock);
      var attempts = 0;
      Future<Result<String, AppFailure>> flaky(
        String input,
        ZfaContext _,
      ) async {
        attempts++;
        if (attempts < 3) return Err<String, AppFailure>(_retryable());
        return Ok<String, AppFailure>('ok:$input');
      }

      final result = await retry.intercept('x', context, flaky);
      expect(result.valueOrNull, 'ok:x');
      expect(attempts, 3, reason: 'maxAttempts bounds the retries');
      expect(
        clock.elapsed,
        const Duration(seconds: 3),
        reason: 'backoff(1) + backoff(2) is waited between attempts',
      );

      // A non-retryable failure short-circuits: one attempt, no wait, the
      // original failure comes back untouched.
      final permanent = RetryMiddleware<String, String>(
        maxAttempts: 5,
        backoff: (attempt) => Duration(seconds: attempt),
        clock: clock,
      );
      var permanentAttempts = 0;
      Future<Result<String, AppFailure>> denies(
        String input,
        ZfaContext _,
      ) async {
        permanentAttempts++;
        return Err<String, AppFailure>(
          AppFailure.policyDenied(message: 'nope'),
        );
      }

      final denied = await permanent.intercept('x', context, denies);
      expect(denied.isErr, isTrue);
      expect(
        permanentAttempts,
        1,
        reason: 'a non-retryable failure is never retried',
      );
      expect(
        denied.errorOrNull!.isRetryable,
        isFalse,
        reason:
            'the short-circuited failure is the original, not a retry wrapper',
      );
      expect(
        denied.errorOrNull!.message,
        contains('nope'),
        reason: 'the original policy denial comes back untouched',
      );
      expect(
        clock.elapsed,
        const Duration(seconds: 3),
        reason: 'the short-circuit added no wait',
      );
    });
  });

  group('CircuitBreakerMiddleware', () {
    test('circuit breaker opens after threshold failures and half-opens after cooldown', () async {
      final clock = ZfaVirtualClock(1);
      final breaker = CircuitBreakerMiddleware<String, String>(
        clock: clock,
        failureThreshold: 2,
        resetTimeout: const Duration(seconds: 10),
        channel: 'api',
      );
      final context = ZfaContext.root(clock: clock);

      Future<Result<String, AppFailure>> failing(
        String input,
        ZfaContext _,
      ) async => Err<String, AppFailure>(_retryable());
      Future<Result<String, AppFailure>> healthy(
        String input,
        ZfaContext _,
      ) async => Ok<String, AppFailure>('ok:$input');

      // Below the threshold: closed, calls pass through and count.
      await breaker.intercept('a', context, failing);
      expect(breaker.state, ZfaCircuitState.closed);
      expect(breaker.consecutiveFailures, 1);

      // At the threshold: opens.
      await breaker.intercept('a', context, failing);
      expect(breaker.state, ZfaCircuitState.open);
      expect(breaker.consecutiveFailures, 2);

      // Open before the cooldown: fails fast without calling next.
      var reached = 0;
      Future<Result<String, AppFailure>> counting(
        String input,
        ZfaContext ctx,
      ) async {
        reached++;
        return healthy(input, ctx);
      }

      final fast = await breaker.intercept('a', context, counting);
      expect(fast.errorOrNull!.code, 'circuit_open');
      expect(reached, 0, reason: 'an open breaker never reaches next');

      // Cooldown elapses: the next call is the half-open probe, not a fast
      // fail. A successful probe closes the breaker.
      clock.advance(const Duration(seconds: 10));
      expect(
        breaker.state,
        ZfaCircuitState.open,
        reason: 'the raw state waits for a call',
      );
      final probe = await breaker.intercept('a', context, counting);
      expect(probe.valueOrNull, 'ok:a');
      expect(reached, 1, reason: 'the half-open probe reached next once');
      expect(breaker.state, ZfaCircuitState.closed);
      expect(breaker.consecutiveFailures, 0);
    });
  });
}

AppFailure _retryable([String message = 'boom']) =>
    AppFailure.network(message: message);
