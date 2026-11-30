import 'dart:async';

import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zorphy_annotation/zorphy_annotation.dart';

/// A minimal value intent for the ZFC-007 tests: [ZorphyIntentBase] is a bare
/// marker, so the digest the dedupe layer keys on comes from [toString].
final class _Intent implements ZorphyIntentBase {
  const _Intent(this.id);

  final String id;

  @override
  String toString() => '_Intent($id)';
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
    test('keys an intent by its string form', () {
      expect(intentDigest(const _Intent('a')), '_Intent(a)');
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
  });
}
