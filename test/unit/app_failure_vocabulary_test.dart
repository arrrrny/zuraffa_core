import 'dart:io';

import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zuraffa_core/testing.dart';

/// A probe standing in for `package:http`'s `ClientException`.
///
/// The kernel's dependency floor forbids `http`, so it classifies that
/// transport error by its runtime type name; this local type carries the same
/// name so the classification is exercised without the dependency.
final class ClientException implements Exception {
  ClientException(this.message);

  final String message;

  @override
  String toString() => 'ClientException: $message';
}

void main() {
  group('rate-limit and authentication vocabulary', () {
    test('a 429 with Retry-After decodes to a retryable RateLimitFailure', () {
      final result = AppFailure.fromWire(<String, Object?>{
        'kind': 'rate_limit_failure',
        'message': 'slow down',
        'isRetryable': true,
        'retryAfter': const Duration(seconds: 30),
        'scope': 'api.github.com',
      });

      final failure = result.valueOrNull;
      expect(failure, isA<RateLimitFailure>());
      final rateLimit = failure! as RateLimitFailure;
      expect(rateLimit.retryAfter, const Duration(seconds: 30));
      expect(rateLimit.scope, 'api.github.com');
      expect(rateLimit.isRetryable, isTrue);
    });

    test('a 401 decodes to a non-retryable UnauthenticatedFailure and '
        'survives a wire round trip', () {
      final original = UnauthenticatedFailure.fromTrusted(
        message: 'log in again',
        isRetryable: false,
        provider: 'github',
        renewalHint: 'gh auth login',
      );

      final decoded = AppFailure.fromWire(original.toWire()).valueOrNull;
      expect(decoded, isA<UnauthenticatedFailure>());
      expect(decoded, original);
      expect(decoded!.isRetryable, isFalse);
      expect((decoded as UnauthenticatedFailure).provider, 'github');
      expect(decoded.renewalHint, 'gh auth login');
    });

    test('NetworkFailure.fromWire(toWire()) keeps statusCode, retryAfter '
        'and requestUri', () {
      final original = NetworkFailure.fromTrusted(
        message: 'bad gateway',
        isRetryable: true,
        statusCode: 503,
        retryAfter: const Duration(seconds: 12),
        requestUri: Uri.parse('https://api.example.test/items?page=2'),
      );

      final decoded = NetworkFailure.fromWire(original.toWire()).valueOrNull;
      expect(decoded, original);
      expect(decoded!.statusCode, 503);
      expect(decoded.retryAfter, const Duration(seconds: 12));
      expect(
        decoded.requestUri,
        Uri.parse('https://api.example.test/items?page=2'),
      );
    });

    test('a SocketException classifies as a retryable NetworkFailure', () {
      final failure = AppFailure.from(const SocketException('offline'));
      expect(failure, isA<NetworkFailure>());
      expect(failure.isRetryable, isTrue);
    });

    test(
      'an http ClientException classifies as a retryable NetworkFailure',
      () {
        final failure = AppFailure.from(ClientException('connection reset'));
        expect(failure, isA<NetworkFailure>());
        expect(failure.isRetryable, isTrue);
      },
    );

    test('a thrown object without a network type stays UnexpectedFailure', () {
      final failure = AppFailure.from(StateError('boom'));
      expect(failure, isA<UnexpectedFailure>());
      expect(failure.isRetryable, isFalse);
    });
  });

  group('RetryMiddleware waits between attempts', () {
    test('waits the computed backoff on the virtual clock', () async {
      final clock = ZfaVirtualClock(1);
      var calls = 0;
      final pipeline = ZfaPipeline<String, String>(
        middlewares: <ZfaMiddleware<String, String>>[
          RetryMiddleware<String, String>(
            maxAttempts: 3,
            backoff: (attempt) => Duration(milliseconds: 100 * attempt),
          ),
        ],
      );

      final result = await pipeline.run(
        'a',
        ZfaContext.root(clock: clock),
        handler: (_, _) async {
          calls++;
          if (calls < 3) {
            return Err<String, AppFailure>(
              AppFailure.network(message: 'flaky'),
            );
          }
          return const Ok<String, AppFailure>('ok');
        },
      );

      expect(result, const Ok<String, AppFailure>('ok'));
      expect(calls, 3);
      // 100ms after the first failure + 200ms after the second.
      expect(clock.elapsed, const Duration(milliseconds: 300));
    });

    test(
      'a RateLimitFailure retryAfter overrides the computed backoff',
      () async {
        final clock = ZfaVirtualClock(1);
        var calls = 0;
        final pipeline = ZfaPipeline<String, String>(
          middlewares: <ZfaMiddleware<String, String>>[
            RetryMiddleware<String, String>(
              maxAttempts: 2,
              backoff: (_) => const Duration(hours: 1),
            ),
          ],
        );

        final result = await pipeline.run(
          'a',
          ZfaContext.root(clock: clock),
          handler: (_, _) async {
            calls++;
            if (calls == 1) {
              return Err<String, AppFailure>(
                AppFailure.rateLimit(
                  message: 'slow down',
                  retryAfter: const Duration(seconds: 30),
                ),
              );
            }
            return const Ok<String, AppFailure>('ok');
          },
        );

        expect(result, const Ok<String, AppFailure>('ok'));
        expect(clock.elapsed, const Duration(seconds: 30));
      },
    );

    test('retryOn narrows which retryable failures are retried', () async {
      var calls = 0;
      final pipeline = ZfaPipeline<String, String>(
        middlewares: <ZfaMiddleware<String, String>>[
          RetryMiddleware<String, String>(
            maxAttempts: 3,
            retryOn: (failure) => failure is NetworkFailure,
          ),
        ],
      );

      final result = await pipeline.run(
        'a',
        ZfaContext.root(),
        handler: (_, _) async {
          calls++;
          return Err<String, AppFailure>(AppFailure.storage(message: 'down'));
        },
      );

      expect(result, isA<Err<String, AppFailure>>());
      expect(calls, 1, reason: 'storage is retryable but retryOn refuses it');
    });

    test('an explicit clock overrides the context clock', () async {
      final contextClock = ZfaVirtualClock(1);
      final overrideClock = ZfaVirtualClock(2);
      final pipeline = ZfaPipeline<String, String>(
        middlewares: <ZfaMiddleware<String, String>>[
          RetryMiddleware<String, String>(
            maxAttempts: 2,
            backoff: (_) => const Duration(seconds: 5),
            clock: overrideClock,
          ),
        ],
      );

      await pipeline.run(
        'a',
        ZfaContext.root(clock: contextClock),
        handler: (_, _) async =>
            Err<String, AppFailure>(AppFailure.network(message: 'n')),
      );

      expect(overrideClock.elapsed, const Duration(seconds: 5));
      expect(contextClock.elapsed, Duration.zero);
    });

    test(
      'jitter spreads the backoff deterministically within the fraction',
      () async {
        Future<Duration> waited(double jitter) async {
          final clock = ZfaVirtualClock(1);
          final pipeline = ZfaPipeline<String, String>(
            middlewares: <ZfaMiddleware<String, String>>[
              RetryMiddleware<String, String>(
                maxAttempts: 2,
                backoff: (_) => const Duration(seconds: 10),
                jitter: jitter,
                clock: clock,
              ),
            ],
          );
          await pipeline.run(
            'a',
            ZfaContext.root(),
            handler: (_, _) async =>
                Err<String, AppFailure>(AppFailure.network(message: 'n')),
          );
          return clock.elapsed;
        }

        final exact = await waited(0);
        final spread = await waited(0.5);
        final replay = await waited(0.5);

        expect(exact, const Duration(seconds: 10));
        expect(spread, replay, reason: 'jitter is deterministic, never Random');
        expect(spread, greaterThanOrEqualTo(const Duration(seconds: 5)));
        expect(spread, lessThanOrEqualTo(const Duration(seconds: 15)));
      },
    );

    test('rejects a jitter fraction outside 0..1', () {
      expect(
        () => RetryMiddleware<String, String>(jitter: 1.5),
        throwsA(isA<ArgumentError>()),
      );
    });
  });

  group('ZfaVirtualClock.sleep', () {
    test('advances simulated time instead of waiting', () async {
      final clock = ZfaVirtualClock(1);
      await clock.sleep(const Duration(seconds: 2));
      expect(clock.elapsed, const Duration(seconds: 2));
    });
  });

  group('ZfaSystemClock.sleep', () {
    test('waits on the wall clock for a zero duration', () async {
      const clock = ZfaSystemClock();
      await expectLater(clock.sleep(Duration.zero), completes);
    });
  });
}
