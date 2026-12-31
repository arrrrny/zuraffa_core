import 'dart:async';

import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

import '../../support/zorphy_polymorphic_doubles.dart';

/// A minimal value intent for the ZFC-007 tests: [ZorphyIntentBase] is a bare
/// marker, so the digest the dedupe layer keys on comes from [toString].
final class _Intent
    with ZorphyPolymorphicDoubles, ZorphyIntentDoubles
    implements ZorphyIntentBase {
  const _Intent(this.id);

  final String id;

  @override
  String toString() => '_Intent($id)';
}

/// An intent with no `toString`/`hashCode` override: its string form is the
/// default `Instance of '...'` and its hash is identity-based. It pins the
/// default digest's guard against coalescing semantically-distinct instances.
final class _BareIntent
    with ZorphyPolymorphicDoubles, ZorphyIntentDoubles
    implements ZorphyIntentBase {
  const _BareIntent(this.id);

  final String id;
}

/// A digestible whose canonical [ZorphyIntentDigestible.intentDigest] is a
/// sentinel that differs from the default `'<toString>@<hashCode>'` pair, so
/// delegation to the interface is observable and the old fallback fails.
final class _DigestibleIntent
    with ZorphyPolymorphicDoubles, ZorphyIntentDoubles
    implements ZorphyIntentBase {
  const _DigestibleIntent(this.id);

  final String id;

  @override
  String toString() => '_DigestibleIntent($id)';

  @override
  String intentDigest() => 'canonical:$id';
}

/// A digestible with no `toString`/`hashCode` override — the generated
/// `@ZorphyIntent` shape — whose canonical digest is likewise a sentinel, so
/// the old fallback (`"Instance of ...@<identity hash>"`) cannot masquerade.
final class _BareDigestibleIntent
    with ZorphyPolymorphicDoubles, ZorphyIntentDoubles
    implements ZorphyIntentBase {
  const _BareDigestibleIntent(this.id);

  final String id;

  @override
  String intentDigest() => 'canonical-bare:$id';
}

/// The typed failure of an [Err], or `null` for an [Ok].
AppFailure? _failureOf(Result<Object?, AppFailure> result) =>
    result.fold((_) => null, (failure) => failure);

/// A [ZfaHandler] over [String] that returns [value] (or fails with [failure]).
ZfaHandler<String, String> _handler(String value, {AppFailure? failure}) {
  return (input, _) async {
    if (failure != null) return Result<String, AppFailure>.err(failure);
    return Result<String, AppFailure>.ok('$value:$input');
  };
}

void main() {
  group('intentDigest', () {
    test('keys an intent by its string form and identity hash', () {
      const intent = _Intent('a');
      expect(intentDigest(intent), '_Intent(a)@${intent.hashCode}');
      expect(intentDigest(null), 'null');
    });

    test('value-equal intents share a digest', () {
      expect(
        intentDigest(const _Intent('same')),
        intentDigest(const _Intent('same')),
      );
      expect(
        intentDigest(const _Intent('a')),
        isNot(intentDigest(const _Intent('b'))),
      );
    });

    test('a toString-less intent keys distinct instances apart', () {
      // No `toString`/`hashCode` override: the string form collapses every
      // instance to "Instance of '_BareIntent'", so only the identity hash
      // keeps two distinct intents from sharing a digest.
      expect(
        intentDigest(_BareIntent('a')),
        isNot(intentDigest(_BareIntent('a'))),
      );
    });

    test('a ZorphyIntentDigestible keys by its canonical digest, not toString@hashCode', () {
      expect(intentDigest(const _DigestibleIntent('a')), 'canonical:a');
    });

    test('a toString-less ZorphyIntentDigestible still keys by its canonical digest', () {
      // No toString/hashCode override: the old fallback would yield
      // "Instance of ...@<identity hash>", never the sentinel.
      expect(
        intentDigest(const _BareDigestibleIntent('a')),
        'canonical-bare:a',
      );
    });
  });

  group('PolicyMiddleware', () {
    test('a denial short-circuits with the policy failure', () async {
      final denial = AppFailure.policyDenied(message: 'nope');
      final pipeline = ZfaPipeline<String, String>(
        middlewares: <ZfaMiddleware<String, String>>[
          PolicyMiddleware<String, String>(decide: (_, _) => denial),
        ],
      );

      var calls = 0;
      final result = await pipeline.run(
        'a',
        ZfaContext.root(),
        handler: (input, _) async {
          calls++;
          return Result<String, AppFailure>.ok(input);
        },
      );

      expect(result, Err<String, AppFailure>(denial));
      expect(calls, 0, reason: 'the inner handler never ran');
    });

    test('an allow delegates to the inner layer', () async {
      final pipeline = ZfaPipeline<String, String>(
        middlewares: <ZfaMiddleware<String, String>>[
          PolicyMiddleware<String, String>(decide: (_, _) => null),
        ],
      );

      final result = await pipeline.run(
        'a',
        ZfaContext.root(),
        handler: _handler('ok'),
      );

      expect(result, Ok<String, AppFailure>('ok:a'));
    });
  });

  group('RetryMiddleware', () {
    test('rejects a non-positive attempt budget', () {
      expect(
        () => RetryMiddleware<String, String>(maxAttempts: 0),
        throwsA(
          isA<ArgumentError>().having(
            (e) => e.message,
            'message',
            contains('must allow at least one attempt'),
          ),
        ),
      );
    });

    test('rejects a jitter outside 0..1 naming the argument and the range', () {
      expect(
        () => RetryMiddleware<String, String>(jitter: 2),
        throwsA(
          isA<ArgumentError>()
              .having((error) => error.name, 'name', 'jitter')
              .having(
                (error) => error.message,
                'message',
                'must be a fraction in 0..1',
              ),
        ),
      );
    });

    test('jitter spreads the backoff by the pinned fraction', () async {
      final clock = ZfaVirtualClock(1);
      final pipeline = ZfaPipeline<String, String>(
        middlewares: <ZfaMiddleware<String, String>>[
          RetryMiddleware<String, String>(
            maxAttempts: 2,
            backoff: (_) => const Duration(microseconds: 1000),
            jitter: 1,
            clock: clock,
          ),
        ],
      );

      await pipeline.run(
        'a',
        ZfaContext.root(clock: clock),
        handler: (_, _) async =>
            Result<String, AppFailure>.err(AppFailure.network(message: 'n')),
      );

      // The seed is now FNV-1a over the intent digest folded with the attempt,
      // masked to 31 bits — the (input, attempt) seed, not the attempt alone.
      // Recomputed here independently so the test pins the formula rather than
      // the implementation: with jitter 1 the delay is 1000us * (1 + (fraction*2-1))
      // = 1000us * 2 * fraction, and both the sign and the divisor are pinned
      // by the value it produces.
      final digest = intentDigest('a');
      var hash = 0x811c9dc5;
      int step(int value) =>
          (value +
              (value << 1) +
              (value << 4) +
              (value << 7) +
              (value << 8) +
              (value << 24)) &
          0x7fffffff;
      for (final unit in digest.codeUnits) {
        hash = step(hash ^ unit);
      }
      hash = step(hash ^ 1);
      final fraction = hash / 0x7fffffff;
      expect(
        clock.elapsed,
        Duration(microseconds: (1000 * 2 * fraction).round()),
        reason: 'the (intent, attempt) seed spreads the pinned backoff',
      );
    });

    test('zero jitter waits exactly the backoff', () async {
      final clock = ZfaVirtualClock(1);
      final pipeline = ZfaPipeline<String, String>(
        middlewares: <ZfaMiddleware<String, String>>[
          RetryMiddleware<String, String>(
            maxAttempts: 2,
            backoff: (_) => const Duration(microseconds: 7),
            clock: clock,
          ),
        ],
      );

      await pipeline.run(
        'a',
        ZfaContext.root(clock: clock),
        handler: (_, _) async =>
            Result<String, AppFailure>.err(AppFailure.network(message: 'n')),
      );

      expect(
        clock.elapsed,
        const Duration(microseconds: 7),
        reason: 'a zero jitter is the identity on the backoff',
      );
    });

    test('does not retry a non-retryable failure', () async {
      var calls = 0;
      final failure = AppFailure.notFound(message: 'missing');
      final pipeline = ZfaPipeline<String, String>(
        middlewares: <ZfaMiddleware<String, String>>[
          RetryMiddleware<String, String>(maxAttempts: 3),
        ],
      );

      final result = await pipeline.run(
        'a',
        ZfaContext.root(),
        handler: (_, _) async {
          calls++;
          return Result<String, AppFailure>.err(failure);
        },
      );

      expect(result, Err<String, AppFailure>(failure));
      expect(calls, 1, reason: 'a non-retryable failure is returned at once');
    });

    test('retries a retryable failure until it succeeds', () async {
      var calls = 0;
      final pipeline = ZfaPipeline<String, String>(
        middlewares: <ZfaMiddleware<String, String>>[
          RetryMiddleware<String, String>(maxAttempts: 3),
        ],
      );

      final result = await pipeline.run(
        'a',
        ZfaContext.root(),
        handler: (_, _) async {
          calls++;
          if (calls < 2) {
            return Result<String, AppFailure>.err(
              AppFailure.network(message: 'flaky'),
            );
          }
          return Result<String, AppFailure>.ok('recovered');
        },
      );

      expect(result, Ok<String, AppFailure>('recovered'));
      expect(calls, 2);
    });

    test('gives up after exhausting the attempt budget', () async {
      var calls = 0;
      final failure = AppFailure.storage(message: 'down');
      final pipeline = ZfaPipeline<String, String>(
        middlewares: <ZfaMiddleware<String, String>>[
          RetryMiddleware<String, String>(maxAttempts: 2),
        ],
      );

      final result = await pipeline.run(
        'a',
        // A deadline bounds a mutant that breaks the attempt counter: the real
        // path exhausts the budget in microseconds, far inside the deadline.
        ZfaContext.root(
          deadline: DateTime.now().add(const Duration(seconds: 2)),
        ),
        handler: (_, _) async {
          calls++;
          return Result<String, AppFailure>.err(failure);
        },
      );

      expect(result, Err<String, AppFailure>(failure));
      expect(calls, 2, reason: 'the budget allows exactly maxAttempts calls');
    });

    test('a context cancelled during the attempt does not wait', () async {
      final clock = ZfaVirtualClock(1);
      final cancellation = CancellationToken();
      final pipeline = ZfaPipeline<String, String>(
        middlewares: <ZfaMiddleware<String, String>>[
          RetryMiddleware<String, String>(
            maxAttempts: 2,
            backoff: (_) => const Duration(seconds: 10),
            clock: clock,
          ),
        ],
      );

      final result = await pipeline.run(
        'a',
        ZfaContext.root(clock: clock, cancellation: cancellation),
        handler: (_, _) async {
          cancellation.cancel();
          return Result<String, AppFailure>.err(
            AppFailure.network(message: 'n'),
          );
        },
      );
      expect(_failureOf(result), isA<CancelledFailure>());
      expect(
        clock.elapsed,
        Duration.zero,
        reason: 'the abort is observed before the backoff',
      );
    });

    test('the wait is capped by the context deadline', () async {
      final clock = ZfaVirtualClock(1);
      final pipeline = ZfaPipeline<String, String>(
        middlewares: <ZfaMiddleware<String, String>>[
          RetryMiddleware<String, String>(
            maxAttempts: 2,
            backoff: (_) => const Duration(seconds: 10),
            clock: clock,
          ),
        ],
      );

      final result = await pipeline.run(
        'a',
        ZfaContext.root(
          clock: clock,
          deadline: clock.now.add(const Duration(seconds: 3)),
        ),
        handler: (_, _) async =>
            Result<String, AppFailure>.err(AppFailure.network(message: 'n')),
      );
      expect(_failureOf(result), isA<TimeoutFailure>());
      expect(
        clock.elapsed,
        const Duration(seconds: 3),
        reason: 'the server-asked backoff is capped by the remaining deadline',
      );
    });

    test('cancelling during the retry sleep wakes at once and runs no further attempt', () async {
      // A real clock is required here: a [ZfaVirtualClock] fast-forwards a sleep
      // to completion instantly, so a real-time cancel could never land mid-sleep.
      // The 2s backoff is cancelled at 300ms, squarely inside the wait, and the
      // 1.5s bound proves the run did not wait out the sleep (the abandoned
      // wall-clock timer is the same bounded pending timer the reaction bus's
      // `_sleepUnlessCancelled` documents).
      final cancellation = CancellationToken();
      var calls = 0;
      final pipeline = ZfaPipeline<String, String>(
        middlewares: <ZfaMiddleware<String, String>>[
          RetryMiddleware<String, String>(
            maxAttempts: 3,
            backoff: (_) => const Duration(seconds: 2),
            jitter: 0,
          ),
        ],
      );

      final run = pipeline.run(
        'a',
        ZfaContext.root(cancellation: cancellation),
        handler: (_, _) async {
          calls++;
          return Result<String, AppFailure>.err(
            AppFailure.network(message: 'n'),
          );
        },
      );

      // Let the first attempt fail and the backoff sleep begin, then abort it.
      await Future<void>.delayed(const Duration(milliseconds: 300));
      cancellation.cancel();

      final result = await run.timeout(
        const Duration(milliseconds: 1500),
        onTimeout: () => fail('the retry sleep did not wake on cancellation'),
      );

      expect(_failureOf(result), isA<CancelledFailure>());
      expect(
        calls,
        1,
        reason: 'no second attempt after the sleep was cancelled',
      );
    });

    test(
      'a NetworkFailure retryAfter overrides the backoff like a rate limit',
      () async {
        final clock = ZfaVirtualClock(1);
        final pipeline = ZfaPipeline<String, String>(
          middlewares: <ZfaMiddleware<String, String>>[
            RetryMiddleware<String, String>(
              maxAttempts: 2,
              backoff: (_) => const Duration(seconds: 100),
              clock: clock,
            ),
          ],
        );

        await pipeline.run(
          'a',
          ZfaContext.root(clock: clock),
          handler: (_, _) async => Result<String, AppFailure>.err(
            NetworkFailure(
              message: 'slow',
              retryAfter: const Duration(seconds: 7),
            ),
          ),
        );

        expect(
          clock.elapsed,
          const Duration(seconds: 7),
          reason: 'the server-asked retryAfter wins over the 100s backoff',
        );
      },
    );

    test(
      'a RateLimitFailure retryAfter still overrides the backoff (parity)',
      () async {
        final clock = ZfaVirtualClock(1);
        final pipeline = ZfaPipeline<String, String>(
          middlewares: <ZfaMiddleware<String, String>>[
            RetryMiddleware<String, String>(
              maxAttempts: 2,
              backoff: (_) => const Duration(seconds: 100),
              clock: clock,
            ),
          ],
        );

        await pipeline.run(
          'a',
          ZfaContext.root(clock: clock),
          handler: (_, _) async => Result<String, AppFailure>.err(
            RateLimitFailure(
              message: 'slow',
              retryAfter: const Duration(seconds: 7),
            ),
          ),
        );

        expect(
          clock.elapsed,
          const Duration(seconds: 7),
          reason: 'the rate-limit retryAfter still wins over the 100s backoff',
        );
      },
    );

    test('jitter spreads by (input, attempt): distinct inputs differ, the same input repeats identically', () async {
      Future<Duration> runJittered(String input) async {
        final clock = ZfaVirtualClock(1);
        final pipeline = ZfaPipeline<String, String>(
          middlewares: <ZfaMiddleware<String, String>>[
            RetryMiddleware<String, String>(
              maxAttempts: 2,
              backoff: (_) => const Duration(milliseconds: 1000),
              jitter: 1,
              clock: clock,
            ),
          ],
        );
        await pipeline.run(
          input,
          ZfaContext.root(clock: clock),
          handler: (_, _) async =>
              Result<String, AppFailure>.err(AppFailure.network(message: 'n')),
        );
        return clock.elapsed;
      }

      final a1 = await runJittered('a');
      final a2 = await runJittered('a');
      final b1 = await runJittered('b');

      expect(a1, a2, reason: 'repeating the same input is deterministic');
      expect(
        a1,
        isNot(b1),
        reason: 'distinct inputs spread to distinct backoff delays',
      );
    });
  });

  group('TelemetryMiddleware', () {
    test('reports start then success for an Ok', () async {
      final events = <String>[];
      final pipeline = ZfaPipeline<String, String>(
        middlewares: <ZfaMiddleware<String, String>>[
          TelemetryMiddleware<String, String>(
            onEvent: (event, _) => events.add(event),
          ),
        ],
      );

      final result = await pipeline.run(
        'a',
        ZfaContext.root(),
        handler: _handler('ok'),
      );

      expect(result, Ok<String, AppFailure>('ok:a'));
      expect(events, <String>['start', 'ok']);
    });

    test('reports start then error for an Err', () async {
      final events = <String>[];
      final failure = AppFailure.unexpected(message: 'boom');
      final pipeline = ZfaPipeline<String, String>(
        middlewares: <ZfaMiddleware<String, String>>[
          TelemetryMiddleware<String, String>(
            onEvent: (event, _) => events.add(event),
          ),
        ],
      );

      final result = await pipeline.run(
        'a',
        ZfaContext.root(),
        handler: _handler('x', failure: failure),
      );

      expect(_failureOf(result), same(failure));
      expect(events, <String>['start', 'error']);
    });

    test('a null observer is a no-op', () async {
      final pipeline = ZfaPipeline<String, String>(
        middlewares: <ZfaMiddleware<String, String>>[
          const TelemetryMiddleware<String, String>(),
        ],
      );

      final result = await pipeline.run(
        'a',
        ZfaContext.root(),
        handler: _handler('ok'),
      );

      expect(result, Ok<String, AppFailure>('ok:a'));
    });
  });

  group('DedupeMiddleware', () {
    test('coalesces concurrent identical intents into one call', () async {
      final gate = Completer<void>();
      var calls = 0;
      final pipeline = ZfaPipeline<String, String>(
        middlewares: <ZfaMiddleware<String, String>>[
          DedupeMiddleware<String, String>(),
        ],
      );

      final first = pipeline.run(
        'same',
        ZfaContext.root(),
        handler: (input, _) {
          calls++;
          return gate.future.then(
            (_) => Result<String, AppFailure>.ok('done:$input'),
          );
        },
      );
      final second = pipeline.run(
        'same',
        ZfaContext.root(),
        handler: (input, _) {
          calls++;
          return gate.future.then(
            (_) => Result<String, AppFailure>.ok('done:$input'),
          );
        },
      );
      gate.complete();

      final results = await Future.wait(<Future<Result<String, AppFailure>>>[
        first,
        second,
      ]);

      expect(
        calls,
        1,
        reason: 'the duplicate collapsed onto the in-flight call',
      );
      expect(results.first, results.last);
      expect(results.first, Ok<String, AppFailure>('done:same'));
    });

    test('re-runs an intent once the prior call has settled', () async {
      var calls = 0;
      final pipeline = ZfaPipeline<String, String>(
        middlewares: <ZfaMiddleware<String, String>>[
          DedupeMiddleware<String, String>(),
        ],
      );

      final first = await pipeline.run(
        'x',
        ZfaContext.root(),
        handler: (input, _) async {
          calls++;
          return Result<String, AppFailure>.ok('$input-$calls');
        },
      );
      final second = await pipeline.run(
        'x',
        ZfaContext.root(),
        handler: (input, _) async {
          calls++;
          return Result<String, AppFailure>.ok('$input-$calls');
        },
      );

      expect(first, Ok<String, AppFailure>('x-1'));
      expect(second, Ok<String, AppFailure>('x-2'));
      expect(calls, 2, reason: 'the settled call no longer dedupes');
    });

    test('distinct intents are not collapsed', () async {
      var calls = 0;
      final pipeline = ZfaPipeline<String, String>(
        middlewares: <ZfaMiddleware<String, String>>[
          DedupeMiddleware<String, String>(),
        ],
      );

      await pipeline.run(
        'a',
        ZfaContext.root(),
        handler: (input, _) async {
          calls++;
          return Result<String, AppFailure>.ok(input);
        },
      );
      await pipeline.run(
        'b',
        ZfaContext.root(),
        handler: (input, _) async {
          calls++;
          return Result<String, AppFailure>.ok(input);
        },
      );

      expect(calls, 2);
    });

    test('honours a custom digest function', () async {
      var calls = 0;
      final pipeline = ZfaPipeline<String, String>(
        middlewares: <ZfaMiddleware<String, String>>[
          DedupeMiddleware<String, String>(
            digest: (intent) => intent.length.toString(),
          ),
        ],
      );
      // 'aa' and 'bb' share length 2, so the custom digest collapses them.
      final gate = Completer<void>();
      final first = pipeline.run(
        'aa',
        ZfaContext.root(),
        handler: (input, _) {
          calls++;
          return gate.future.then((_) => Result<String, AppFailure>.ok(input));
        },
      );
      final second = pipeline.run(
        'bb',
        ZfaContext.root(),
        handler: (input, _) {
          calls++;
          return gate.future.then((_) => Result<String, AppFailure>.ok(input));
        },
      );
      gate.complete();
      await Future.wait(<Future<Result<String, AppFailure>>>[first, second]);

      expect(calls, 1, reason: 'the custom digest keyed both to length 2');
    });

    test(
      'a throwing handler surfaces its Err without an unhandled error',
      () async {
        // The dedupe layer discards the future `whenComplete` returns; without
        // `.ignore()` that derived future re-throws the handler's error with no
        // listener, surfacing an Unhandled exception at the isolate level even
        // though the caller still gets its Err. package:test fails this test on
        // any unhandled async error, so a green run pins the `.ignore()`.
        final failure = AppFailure.network(message: 'boom');
        final pipeline = ZfaPipeline<String, String>(
          middlewares: <ZfaMiddleware<String, String>>[
            DedupeMiddleware<String, String>(),
          ],
        );

        final result = await pipeline.run(
          'x',
          ZfaContext.root(),
          handler: (_, _) async => throw failure,
        );

        expect(result, Err<String, AppFailure>(failure));
      },
    );

    test('a toString-less intent is not collapsed with a distinct one', () async {
      var calls = 0;
      final pipeline = ZfaPipeline<_BareIntent, String>(
        middlewares: <ZfaMiddleware<_BareIntent, String>>[
          DedupeMiddleware<_BareIntent, String>(),
        ],
      );
      // Two distinct (non-const, so not canonicalized) instances share the
      // default `Instance of ...` string form; only the identity-hash component
      // of the default digest keeps them apart.
      final gate = Completer<void>();
      final first = pipeline.run(
        _BareIntent('a'),
        ZfaContext.root(),
        handler: (input, _) {
          calls++;
          return gate.future.then(
            (_) => Result<String, AppFailure>.ok(input.id),
          );
        },
      );
      final second = pipeline.run(
        _BareIntent('a'),
        ZfaContext.root(),
        handler: (input, _) {
          calls++;
          return gate.future.then(
            (_) => Result<String, AppFailure>.ok(input.id),
          );
        },
      );
      gate.complete();
      await Future.wait(<Future<Result<String, AppFailure>>>[first, second]);

      expect(
        calls,
        2,
        reason: 'distinct toString-less intents are not wrongly coalesced',
      );
    });

    test(
      'distinct principals do not coalesce: each principal gets its own run',
      () async {
        final gate = Completer<void>();
        var calls = 0;
        final pipeline = ZfaPipeline<String, String>(
          middlewares: <ZfaMiddleware<String, String>>[
            DedupeMiddleware<String, String>(),
          ],
        );
        final principalA = const ZfaPrincipal(id: 'principal-a');
        final principalB = const ZfaPrincipal(id: 'principal-b');

        Future<Result<String, AppFailure>> handler(
          String input,
          ZfaContext context,
        ) {
          calls++;
          return gate.future.then(
            (_) =>
                Result<String, AppFailure>.ok('${context.principal.id}:$input'),
          );
        }

        final first = pipeline.run(
          'same',
          ZfaContext.root(principal: principalA),
          handler: handler,
        );
        final second = pipeline.run(
          'same',
          ZfaContext.root(principal: principalB),
          handler: handler,
        );
        gate.complete();

        final results = await Future.wait<Result<String, AppFailure>>([
          first,
          second,
        ]);

        expect(
          calls,
          2,
          reason: 'two principals issuing the same intent must not coalesce',
        );
        expect(
          results.first,
          Ok<String, AppFailure>('principal-a:same'),
          reason: 'the first caller keeps its own principal result',
        );
        expect(
          results.last,
          Ok<String, AppFailure>('principal-b:same'),
          reason: 'the second caller gets its own principal result',
        );
      },
    );

    test(
      'distinct markets do not coalesce: each market gets its own run',
      () async {
        final gate = Completer<void>();
        var calls = 0;
        final pipeline = ZfaPipeline<String, String>(
          middlewares: <ZfaMiddleware<String, String>>[
            DedupeMiddleware<String, String>(),
          ],
        );
        final marketA = const ZfaMarketContext(
          languageTag: 'tr',
          countryCode: 'TR',
          currencyCode: 'TRY',
          timeZoneId: 'Europe/Istanbul',
          isRtl: true,
        );
        final marketB = const ZfaMarketContext(
          languageTag: 'en-US',
          countryCode: 'US',
          currencyCode: 'USD',
          timeZoneId: 'America/New_York',
          isRtl: false,
        );

        Future<Result<String, AppFailure>> handler(
          String input,
          ZfaContext context,
        ) {
          calls++;
          return gate.future.then(
            (_) => Result<String, AppFailure>.ok(
              '${context.market?.languageTag}:$input',
            ),
          );
        }

        final first = pipeline.run(
          'same',
          ZfaContext.root(market: marketA),
          handler: handler,
        );
        final second = pipeline.run(
          'same',
          ZfaContext.root(market: marketB),
          handler: handler,
        );
        gate.complete();

        final results = await Future.wait<Result<String, AppFailure>>([
          first,
          second,
        ]);

        expect(
          calls,
          2,
          reason: 'two markets issuing the same intent must not coalesce',
        );
        expect(
          results.first,
          Ok<String, AppFailure>('tr:same'),
          reason: 'the first caller keeps its own market result',
        );
        expect(
          results.last,
          Ok<String, AppFailure>('en-US:same'),
          reason: 'the second caller gets its own market result',
        );
      },
    );

    test(
      'equal principal and market still coalesce and re-run after settling',
      () async {
        final gate = Completer<void>();
        var calls = 0;
        final pipeline = ZfaPipeline<String, String>(
          middlewares: <ZfaMiddleware<String, String>>[
            DedupeMiddleware<String, String>(),
          ],
        );
        final market = const ZfaMarketContext(
          languageTag: 'tr',
          countryCode: 'TR',
          currencyCode: 'TRY',
          timeZoneId: 'Europe/Istanbul',
          isRtl: true,
        );
        final principal = const ZfaPrincipal(id: 'shared');

        Future<Result<String, AppFailure>> handler(
          String input,
          ZfaContext context,
        ) {
          calls++;
          return gate.future.then(
            (_) => Result<String, AppFailure>.ok(
              '${context.principal.id}:${context.market?.languageTag}:$input',
            ),
          );
        }

        final first = pipeline.run(
          'same',
          ZfaContext.root(principal: principal, market: market),
          handler: handler,
        );
        final second = pipeline.run(
          'same',
          ZfaContext.root(principal: principal, market: market),
          handler: handler,
        );
        gate.complete();

        final results = await Future.wait<Result<String, AppFailure>>([
          first,
          second,
        ]);

        expect(
          calls,
          1,
          reason: 'an identical scope still coalesces in-flight',
        );
        expect(results.first, results.last);

        final third = await pipeline.run(
          'same',
          ZfaContext.root(principal: principal, market: market),
          handler: handler,
        );

        expect(
          calls,
          2,
          reason:
              'the key was dropped once settled, so a later call runs afresh',
        );
        expect(third, Ok<String, AppFailure>('shared:tr:same'));
      },
    );
  });
}
