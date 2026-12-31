import 'dart:async';

import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

/// The typed failure of an [Err], or `null` for an [Ok].
AppFailure? _failureOf(Result<Object?, AppFailure> result) =>
    result.fold((_) => null, (failure) => failure);

/// A [ZfaHandler] over [String] that returns [value] (or fails with [failure]).
ZfaHandler<String, String> _handler(String value, {AppFailure? failure}) {
  Future<Result<String, AppFailure>> run(String input, ZfaContext _) async {
    if (failure != null) return Result<String, AppFailure>.err(failure);
    return Result<String, AppFailure>.ok('$value:$input');
  }

  return run;
}

/// A mutable clock so TTL/maxAge expiry is deterministic.
final class _Clock {
  _Clock(this._value);

  DateTime _value;

  DateTime now() => _value;

  void advance(Duration by) => _value = _value.add(by);

  void rewind(Duration by) => _value = _value.subtract(by);
}

/// A decoder that always succeeds — the cache tests never exercise ingress.
ZorphyBoundaryResult<String> _okDecoder(
  Map<String, Object?> _,
  ZorphyWireMode _,
) => const BoundaryOk<String>('decoded');

/// Runs [input] once with an ok handler to seed [middleware]'s cache, then
/// again with a handler that fails with [failure] under the same context.
/// Returns the second result and the total handler call count.
///
/// The seed and the failing run share one context, so the second pass hits
/// whatever the first pass stored — which is exactly the slot a missing
/// principal/market in the key would wrongly serve.
Future<({Result<String, AppFailure> second, int calls})> _networkFirstAfterSeed(
  ZfaStoreCacheMiddleware<String, String> middleware,
  ZfaContext context,
  AppFailure failure,
) async {
  final pipeline = ZfaPipeline<String, String>(
    middlewares: <ZfaMiddleware<String, String>>[middleware],
  );
  var calls = 0;
  Future<Result<String, AppFailure>> ok(String _, ZfaContext _) async {
    calls++;
    return Result<String, AppFailure>.ok('v:a');
  }

  await pipeline.run('a', context, handler: ok); // seed the cache
  Future<Result<String, AppFailure>> fail(String _, ZfaContext _) async {
    calls++;
    return Result<String, AppFailure>.err(failure);
  }

  final second = await pipeline.run('a', context, handler: fail);
  return (second: second, calls: calls);
}

void main() {
  group('ZfaStoreCacheMiddleware wire-mode ingress', () {
    test('strict mode rejects an unknown key at ingress', () {
      final middleware = ZfaStoreCacheMiddleware<CachePolicy, String>(
        policy: CachePolicy.noCache(),
        mode: ZorphyWireMode.strict,
        decode: (raw, mode) => CachePolicy.fromWire(raw, mode: mode),
      );

      final wire = <String, Object?>{
        ...CachePolicy.noCache().toWire(),
        'surprise': 1,
      };
      final result = middleware.decodeIngress(wire);

      final failure = _failureOf(result);
      expect(failure, isA<BoundaryViolationFailure>());
      expect((failure! as BoundaryViolationFailure).violations, isNotEmpty);
    });

    test('tolerant mode ignores an unknown key at ingress', () {
      final middleware = ZfaStoreCacheMiddleware<CachePolicy, String>(
        policy: CachePolicy.noCache(),
        mode: ZorphyWireMode.tolerant,
        decode: (raw, mode) => CachePolicy.fromWire(raw, mode: mode),
      );

      final wire = <String, Object?>{
        ...CachePolicy.noCache().toWire(),
        'surprise': 1,
      };
      final result = middleware.decodeIngress(wire);

      expect(result, isA<Ok<CachePolicy, AppFailure>>());
    });
  });

  group('ZfaStoreCacheMiddleware construction', () {
    test('rejects a zero-capacity cache, naming the bound', () {
      expect(
        () => ZfaStoreCacheMiddleware<CachePolicy, String>(
          policy: CachePolicy.noCache(),
          maxEntries: 0,
          decode: (raw, mode) => CachePolicy.fromWire(raw, mode: mode),
        ),
        throwsA(
          isA<ArgumentError>()
              .having((e) => e.name, 'name', 'maxEntries')
              .having((e) => e.message, 'message', contains('zero-capacity')),
        ),
      );
    });
  });

  group('ZfaStoreCacheMiddleware capacity', () {
    test('rejects a maxEntries below one', () {
      // A zero-capacity cache could never serve a hit: every insert would evict
      // the entry it just stored, so the constructor refuses it up front.
      expect(
        () => ZfaStoreCacheMiddleware<String, String>(
          policy: CachePolicy.noCache(),
          decode: _okDecoder,
          maxEntries: 0,
        ),
        throwsA(
          isA<ArgumentError>().having((e) => e.name, 'name', 'maxEntries'),
        ),
      );
    });
  });

  group('ZfaStoreCacheMiddleware cache policies', () {
    test('noCache always runs the handler', () async {
      final clock = _Clock(DateTime(2026));
      var calls = 0;
      final pipeline = ZfaPipeline<String, String>(
        middlewares: <ZfaMiddleware<String, String>>[
          ZfaStoreCacheMiddleware<String, String>(
            policy: CachePolicy.noCache(),
            decode: _okDecoder,
            clock: clock.now,
          ),
        ],
      );

      Future<Result<String, AppFailure>> handler(String input, ZfaContext ctx) {
        calls++;
        return _handler('v')(input, ctx);
      }

      await pipeline.run('a', ZfaContext.root(), handler: handler);
      await pipeline.run('a', ZfaContext.root(), handler: handler);

      expect(calls, 2, reason: 'noCache never reads or writes the cache');
    });

    test('cacheFirst serves a fresh hit and loads on a miss', () async {
      final clock = _Clock(DateTime(2026));
      var calls = 0;
      final pipeline = ZfaPipeline<String, String>(
        middlewares: <ZfaMiddleware<String, String>>[
          ZfaStoreCacheMiddleware<String, String>(
            policy: CachePolicy.cacheFirst(ttl: const Duration(seconds: 10)),
            decode: _okDecoder,
            clock: clock.now,
          ),
        ],
      );

      Future<Result<String, AppFailure>> handler(String input, ZfaContext ctx) {
        calls++;
        return _handler('v')(input, ctx);
      }

      final first = await pipeline.run(
        'a',
        ZfaContext.root(),
        handler: handler,
      );
      final second = await pipeline.run(
        'a',
        ZfaContext.root(),
        handler: handler,
      );

      expect(first, Ok<String, AppFailure>('v:a'));
      expect(second, Ok<String, AppFailure>('v:a'));
      expect(calls, 1, reason: 'the second read is a fresh cache hit');

      clock.advance(const Duration(seconds: 11));
      final third = await pipeline.run(
        'a',
        ZfaContext.root(),
        handler: handler,
      );
      expect(third, Ok<String, AppFailure>('v:a'));
      expect(calls, 2, reason: 'the TTL expired, so the entry reloaded');
    });

    test('cacheFirst treats an entry exactly at its TTL as still fresh', () async {
      final clock = _Clock(DateTime(2026));
      var calls = 0;
      final pipeline = ZfaPipeline<String, String>(
        middlewares: <ZfaMiddleware<String, String>>[
          ZfaStoreCacheMiddleware<String, String>(
            policy: CachePolicy.cacheFirst(ttl: const Duration(seconds: 10)),
            decode: _okDecoder,
            clock: clock.now,
          ),
        ],
      );

      Future<Result<String, AppFailure>> handler(String input, ZfaContext ctx) {
        calls++;
        return _handler('v')(input, ctx);
      }

      await pipeline.run('a', ZfaContext.root(), handler: handler);
      // Advance by EXACTLY the TTL: age == window is still within (<=), so the
      // cached value is served and the handler does not run again.
      clock.advance(const Duration(seconds: 10));
      final hit = await pipeline.run('a', ZfaContext.root(), handler: handler);

      expect(hit, Ok<String, AppFailure>('v:a'));
      expect(calls, 1, reason: 'age == ttl is a fresh hit, not an expiry');
    });

    test(
      'cacheFirst: a clock moved backward past the store instant is not fresh',
      () async {
        // A negative age must not count as inside the TTL window: the old
        // `_within` returned `age <= window`, which is true for a backward
        // clock and kept serving the stale entry forever.
        final clock = _Clock(DateTime(2026));
        var calls = 0;
        final pipeline = ZfaPipeline<String, String>(
          middlewares: <ZfaMiddleware<String, String>>[
            ZfaStoreCacheMiddleware<String, String>(
              policy: CachePolicy.cacheFirst(ttl: const Duration(seconds: 10)),
              decode: _okDecoder,
              clock: clock.now,
            ),
          ],
        );

        Future<Result<String, AppFailure>> handler(
          String input,
          ZfaContext ctx,
        ) {
          calls++;
          return _handler('v$calls')(input, ctx);
        }

        await pipeline.run(
          'a',
          ZfaContext.root(),
          handler: handler,
        ); // stored now
        clock.advance(const Duration(seconds: 5));
        final fresh = await pipeline.run(
          'a',
          ZfaContext.root(),
          handler: handler,
        );
        expect(fresh, Ok<String, AppFailure>('v1:a'));
        expect(calls, 1, reason: 'the entry is fresh five seconds in');

        // The clock jumps backward past the store instant: a miss, not a hit.
        clock.rewind(const Duration(days: 1));
        final reloaded = await pipeline.run(
          'a',
          ZfaContext.root(),
          handler: handler,
        );
        expect(
          reloaded,
          Ok<String, AppFailure>('v2:a'),
          reason:
              'a backward clock invalidates the entry instead of reading '
              'it fresh',
        );
        expect(calls, 2);
      },
    );

    test('cacheFirst does not cache a failed load', () async {
      final clock = _Clock(DateTime(2026));
      var calls = 0;
      final pipeline = ZfaPipeline<String, String>(
        middlewares: <ZfaMiddleware<String, String>>[
          ZfaStoreCacheMiddleware<String, String>(
            policy: CachePolicy.cacheFirst(ttl: const Duration(seconds: 10)),
            decode: _okDecoder,
            clock: clock.now,
          ),
        ],
      );

      final failure = AppFailure.network(message: 'down');
      Future<Result<String, AppFailure>> failHandler(
        String _,
        ZfaContext _,
      ) async {
        calls++;
        return Result<String, AppFailure>.err(failure);
      }

      final first = await pipeline.run(
        'a',
        ZfaContext.root(),
        handler: failHandler,
      );
      final second = await pipeline.run(
        'a',
        ZfaContext.root(),
        handler: failHandler,
      );

      expect(_failureOf(first), same(failure));
      expect(_failureOf(second), same(failure));
      expect(calls, 2, reason: 'a failed load is never cached');
    });

    test(
      'networkFirst loads, then falls back to a fresh cache on error',
      () async {
        final clock = _Clock(DateTime(2026));
        var calls = 0;
        final pipeline = ZfaPipeline<String, String>(
          middlewares: <ZfaMiddleware<String, String>>[
            ZfaStoreCacheMiddleware<String, String>(
              policy: CachePolicy.networkFirst(
                ttl: const Duration(seconds: 10),
              ),
              decode: _okDecoder,
              clock: clock.now,
            ),
          ],
        );

        Future<Result<String, AppFailure>> okHandler(
          String input,
          ZfaContext ctx,
        ) {
          calls++;
          return _handler('v')(input, ctx);
        }

        final ok = await pipeline.run(
          'a',
          ZfaContext.root(),
          handler: okHandler,
        );
        expect(ok, Ok<String, AppFailure>('v:a'));

        final failure = AppFailure.network(message: 'down');
        Future<Result<String, AppFailure>> failHandler(
          String _,
          ZfaContext ctx,
        ) async {
          calls++;
          return Result<String, AppFailure>.err(failure);
        }

        final fallback = await pipeline.run(
          'a',
          ZfaContext.root(),
          handler: failHandler,
        );
        expect(
          fallback,
          Ok<String, AppFailure>('v:a'),
          reason: 'a fresh cache served the fallback',
        );
        expect(calls, 2);
      },
    );

    test('networkFirst returns the error when no cache is available', () async {
      final failure = AppFailure.network(message: 'down');
      final pipeline = ZfaPipeline<String, String>(
        middlewares: <ZfaMiddleware<String, String>>[
          ZfaStoreCacheMiddleware<String, String>(
            policy: CachePolicy.networkFirst(),
            decode: _okDecoder,
          ),
        ],
      );

      final result = await pipeline.run(
        'a',
        ZfaContext.root(),
        handler: _handler('x', failure: failure),
      );
      expect(_failureOf(result), same(failure));
    });

    test('networkFirst returns the error when the cache is stale', () async {
      final clock = _Clock(DateTime(2026));
      final pipeline = ZfaPipeline<String, String>(
        middlewares: <ZfaMiddleware<String, String>>[
          ZfaStoreCacheMiddleware<String, String>(
            policy: CachePolicy.networkFirst(ttl: const Duration(seconds: 10)),
            decode: _okDecoder,
            clock: clock.now,
          ),
        ],
      );

      Future<Result<String, AppFailure>> okHandler(
        String input,
        ZfaContext ctx,
      ) {
        return _handler('v')(input, ctx);
      }

      final ok = await pipeline.run('a', ZfaContext.root(), handler: okHandler);
      expect(ok, isA<Ok<String, AppFailure>>());

      clock.advance(const Duration(seconds: 11));
      final failure = AppFailure.storage(message: 'gone');
      Future<Result<String, AppFailure>> failHandler(
        String _,
        ZfaContext ctx,
      ) async {
        return Result<String, AppFailure>.err(failure);
      }

      final result = await pipeline.run(
        'a',
        ZfaContext.root(),
        handler: failHandler,
      );
      expect(
        _failureOf(result),
        same(failure),
        reason: 'a stale cache does not serve the fallback',
      );
    });

    test('staleWhileRevalidate serves stale and refreshes the cache', () async {
      final clock = _Clock(DateTime(2026));
      var calls = 0;
      final pipeline = ZfaPipeline<String, String>(
        middlewares: <ZfaMiddleware<String, String>>[
          ZfaStoreCacheMiddleware<String, String>(
            policy: CachePolicy.staleWhileRevalidate(
              maxAge: const Duration(seconds: 10),
            ),
            decode: _okDecoder,
            clock: clock.now,
          ),
        ],
      );

      Future<Result<String, AppFailure>> handler(String input, ZfaContext ctx) {
        calls++;
        return _handler('v$calls')(input, ctx);
      }

      final first = await pipeline.run(
        'a',
        ZfaContext.root(),
        handler: handler,
      );
      expect(first, Ok<String, AppFailure>('v1:a'));
      expect(calls, 1);

      // Within maxAge the cached value is served while the cache revalidates.
      final stale = await pipeline.run(
        'a',
        ZfaContext.root(),
        handler: handler,
      );
      expect(
        stale,
        Ok<String, AppFailure>('v1:a'),
        reason: 'the stale value is served first',
      );
      expect(calls, 2, reason: 'revalidation ran the handler');
      // The refresh is unawaited, so let its microtasks settle before the
      // next read observes the refreshed entry.
      await pumpEventQueue();

      // The revalidation refreshed the cache, so the next read serves v2.
      final refreshed = await pipeline.run(
        'a',
        ZfaContext.root(),
        handler: handler,
      );
      expect(refreshed, Ok<String, AppFailure>('v2:a'));
    });

    test('staleWhileRevalidate loads when nothing is cached', () async {
      var calls = 0;
      final pipeline = ZfaPipeline<String, String>(
        middlewares: <ZfaMiddleware<String, String>>[
          ZfaStoreCacheMiddleware<String, String>(
            policy: CachePolicy.staleWhileRevalidate(
              maxAge: const Duration(seconds: 10),
            ),
            decode: _okDecoder,
          ),
        ],
      );

      Future<Result<String, AppFailure>> handler(String input, ZfaContext ctx) {
        calls++;
        return _handler('v')(input, ctx);
      }

      final result = await pipeline.run(
        'a',
        ZfaContext.root(),
        handler: handler,
      );
      expect(result, Ok<String, AppFailure>('v:a'));
      expect(calls, 1);
    });

    test('staleWhileRevalidate reloads beyond maxAge', () async {
      final clock = _Clock(DateTime(2026));
      var calls = 0;
      final pipeline = ZfaPipeline<String, String>(
        middlewares: <ZfaMiddleware<String, String>>[
          ZfaStoreCacheMiddleware<String, String>(
            policy: CachePolicy.staleWhileRevalidate(
              maxAge: const Duration(seconds: 10),
            ),
            decode: _okDecoder,
            clock: clock.now,
          ),
        ],
      );

      Future<Result<String, AppFailure>> handler(String input, ZfaContext ctx) {
        calls++;
        return _handler('v$calls')(input, ctx);
      }

      await pipeline.run('a', ZfaContext.root(), handler: handler);
      clock.advance(const Duration(seconds: 11));
      final reloaded = await pipeline.run(
        'a',
        ZfaContext.root(),
        handler: handler,
      );
      expect(
        reloaded,
        Ok<String, AppFailure>('v2:a'),
        reason: 'beyond maxAge the value is reloaded, not served stale',
      );
      expect(calls, 2);
    });

    test(
      'expiry follows the context clock when no clock is injected',
      () async {
        final clock = ZfaVirtualClock(0);
        final context = ZfaContext.root(clock: clock);
        var calls = 0;
        final pipeline = ZfaPipeline<String, String>(
          middlewares: <ZfaMiddleware<String, String>>[
            ZfaStoreCacheMiddleware<String, String>(
              policy: CachePolicy.cacheFirst(ttl: const Duration(seconds: 10)),
              decode: _okDecoder,
            ),
          ],
        );

        Future<Result<String, AppFailure>> handler(
          String input,
          ZfaContext ctx,
        ) {
          calls++;
          return _handler('v')(input, ctx);
        }

        await pipeline.run('a', context, handler: handler);
        await pipeline.run('a', context, handler: handler);
        expect(calls, 1, reason: 'the entry is fresh under the virtual clock');

        clock.advance(const Duration(seconds: 11));
        await pipeline.run('a', context, handler: handler);
        expect(calls, 2, reason: 'the virtual clock expired the entry');
      },
    );

    test(
      'staleWhileRevalidate returns stale without awaiting the refresh',
      () async {
        final clock = ZfaVirtualClock(0);
        final context = ZfaContext.root(clock: clock);
        final refresh = Completer<Result<String, AppFailure>>();
        final pipeline = ZfaPipeline<String, String>(
          middlewares: <ZfaMiddleware<String, String>>[
            ZfaStoreCacheMiddleware<String, String>(
              policy: CachePolicy.staleWhileRevalidate(
                maxAge: const Duration(seconds: 10),
              ),
              decode: _okDecoder,
            ),
          ],
        );

        Future<Result<String, AppFailure>> load(
          String input,
          ZfaContext ctx,
        ) async => Result<String, AppFailure>.ok('v1:$input');

        await pipeline.run('a', context, handler: load);

        Future<Result<String, AppFailure>> slow(String _, ZfaContext _) =>
            refresh.future;

        final stale = await pipeline
            .run('a', context, handler: slow)
            .timeout(const Duration(seconds: 1));
        expect(stale, Ok<String, AppFailure>('v1:a'));

        refresh.complete(Ok<String, AppFailure>('v2:a'));
        await pumpEventQueue();

        final refreshed = await pipeline.run('a', context, handler: load);
        expect(
          refreshed,
          Ok<String, AppFailure>('v2:a'),
          reason: 'the refresh result replaced the cached entry',
        );
      },
    );

    test('staleWhileRevalidate swallows a throwing refresh', () async {
      final clock = ZfaVirtualClock(0);
      final context = ZfaContext.root(clock: clock);
      final pipeline = ZfaPipeline<String, String>(
        middlewares: <ZfaMiddleware<String, String>>[
          ZfaStoreCacheMiddleware<String, String>(
            policy: CachePolicy.staleWhileRevalidate(
              maxAge: const Duration(seconds: 10),
            ),
            decode: _okDecoder,
          ),
        ],
      );

      Future<Result<String, AppFailure>> load(
        String input,
        ZfaContext ctx,
      ) async => Result<String, AppFailure>.ok('v1:$input');

      await pipeline.run('a', context, handler: load);

      Future<Result<String, AppFailure>> boom(String _, ZfaContext _) async {
        throw StateError('refresh boom');
      }

      final stale = await pipeline.run('a', context, handler: boom);
      expect(stale, Ok<String, AppFailure>('v1:a'));
      // An uncaught refresh error would surface here as a zone error.
      await pumpEventQueue();
    });

    test('staleWhileRevalidate coalesces concurrent refreshes per key', () async {
      final clock = ZfaVirtualClock(0);
      final context = ZfaContext.root(clock: clock);
      final refresh = Completer<Result<String, AppFailure>>();
      var calls = 0;
      final pipeline = ZfaPipeline<String, String>(
        middlewares: <ZfaMiddleware<String, String>>[
          ZfaStoreCacheMiddleware<String, String>(
            policy: CachePolicy.staleWhileRevalidate(
              maxAge: const Duration(seconds: 10),
            ),
            decode: _okDecoder,
          ),
        ],
      );

      Future<Result<String, AppFailure>> load(
        String input,
        ZfaContext ctx,
      ) async {
        calls++;
        return Result<String, AppFailure>.ok('v$calls:$input');
      }

      await pipeline.run('a', context, handler: load);

      Future<Result<String, AppFailure>> slow(String _, ZfaContext _) {
        calls++;
        return refresh.future;
      }

      // Two stale reads while the refresh is in flight: one refresh, not two.
      await pipeline.run('a', context, handler: slow);
      await pipeline.run('a', context, handler: slow);
      expect(calls, 2, reason: 'one in-flight refresh per key');

      refresh.complete(Ok<String, AppFailure>('fresh:a'));
      await pumpEventQueue();

      // The slot is released once the refresh completes, so a later stale read
      // revalidates again.
      await pipeline.run('a', context, handler: slow);
      expect(calls, 3, reason: 'the completed refresh released the key');
    });

    test(
      'staleWhileRevalidate reports a refresh failure to the hook',
      () async {
        final clock = ZfaVirtualClock(0);
        final context = ZfaContext.root(clock: clock);
        final failures = <Object>[];
        final pipeline = ZfaPipeline<String, String>(
          middlewares: <ZfaMiddleware<String, String>>[
            ZfaStoreCacheMiddleware<String, String>(
              policy: CachePolicy.staleWhileRevalidate(
                maxAge: const Duration(seconds: 10),
              ),
              decode: _okDecoder,
              onRefreshError: (error, stack) {
                failures.add(error);
                expect(stack, isA<StackTrace>());
              },
            ),
          ],
        );

        Future<Result<String, AppFailure>> load(
          String input,
          ZfaContext ctx,
        ) async => Result<String, AppFailure>.ok('v1:$input');

        await pipeline.run('a', context, handler: load);

        Future<Result<String, AppFailure>> boom(String _, ZfaContext _) async {
          throw StateError('refresh boom');
        }

        final stale = await pipeline.run('a', context, handler: boom);
        expect(stale, Ok<String, AppFailure>('v1:a'));
        await pumpEventQueue();

        expect(failures.single, isA<StateError>());
      },
    );

    test('staleWhileRevalidate reports a synchronous refresh throw', () async {
      final clock = ZfaVirtualClock(0);
      final context = ZfaContext.root(clock: clock);
      final failures = <Object>[];
      final pipeline = ZfaPipeline<String, String>(
        middlewares: <ZfaMiddleware<String, String>>[
          ZfaStoreCacheMiddleware<String, String>(
            policy: CachePolicy.staleWhileRevalidate(
              maxAge: const Duration(seconds: 10),
            ),
            decode: _okDecoder,
            onRefreshError: (error, stack) => failures.add(error),
          ),
        ],
      );

      Future<Result<String, AppFailure>> load(
        String input,
        ZfaContext ctx,
      ) async => Result<String, AppFailure>.ok('v1:$input');

      await pipeline.run('a', context, handler: load);

      Future<Result<String, AppFailure>> boom(String _, ZfaContext _) {
        throw StateError('sync boom');
      }

      final stale = await pipeline.run('a', context, handler: boom);
      expect(stale, Ok<String, AppFailure>('v1:a'));
      await pumpEventQueue();

      expect(failures.single, isA<StateError>());
    });

    test(
      'cacheFirst evicts the least recently used entry, not the oldest stored',
      () async {
        final clock = _Clock(DateTime(2026));
        var calls = 0;
        final cache = ZfaStoreCacheMiddleware<String, String>(
          policy: CachePolicy.cacheFirst(ttl: const Duration(seconds: 10)),
          decode: _okDecoder,
          clock: clock.now,
          maxEntries: 2,
        );
        final pipeline = ZfaPipeline<String, String>(
          middlewares: <ZfaMiddleware<String, String>>[cache],
        );

        Future<Result<String, AppFailure>> handler(
          String input,
          ZfaContext ctx,
        ) {
          calls++;
          return _handler('v')(input, ctx);
        }

        await pipeline.run('a', ZfaContext.root(), handler: handler);
        await pipeline.run('b', ZfaContext.root(), handler: handler);
        // A hit on 'a' makes it the most recently used entry.
        await pipeline.run('a', ZfaContext.root(), handler: handler);
        expect(calls, 2, reason: "the second read of 'a' is a cache hit");

        // Overflow evicts 'b' (least recently used), never 'a'.
        await pipeline.run('c', ZfaContext.root(), handler: handler);
        expect(calls, 3);

        await pipeline.run('a', ZfaContext.root(), handler: handler);
        expect(
          calls,
          3,
          reason: "a hit refreshed 'a', so it survived the eviction",
        );
        await pipeline.run('b', ZfaContext.root(), handler: handler);
        expect(calls, 4, reason: "'b' was the LRU entry and was evicted");
      },
    );

    test('clear drops a refresh that was in flight', () async {
      final clock = _Clock(DateTime(2026));
      final gate = Completer<void>();
      var calls = 0;
      final cache = ZfaStoreCacheMiddleware<String, String>(
        policy: CachePolicy.staleWhileRevalidate(
          maxAge: const Duration(seconds: 10),
        ),
        decode: _okDecoder,
        clock: clock.now,
      );
      final pipeline = ZfaPipeline<String, String>(
        middlewares: <ZfaMiddleware<String, String>>[cache],
      );

      Future<Result<String, AppFailure>> handler(String input, ZfaContext ctx) {
        calls++;
        if (calls == 2) {
          return gate.future.then(
            (_) => Result<String, AppFailure>.ok('v2:$input'),
          );
        }
        return _handler('v$calls')(input, ctx);
      }

      await pipeline.run('a', ZfaContext.root(), handler: handler);
      // Stale serve: the refresh starts and parks on the gate.
      await pipeline.run('a', ZfaContext.root(), handler: handler);
      expect(calls, 2);

      // Clearing while the refresh is in flight: its result must not
      // re-populate the emptied cache when it lands.
      cache.clear();
      gate.complete();
      await pumpEventQueue();

      final after = await pipeline.run(
        'a',
        ZfaContext.root(),
        handler: handler,
      );
      expect(after, Ok<String, AppFailure>('v3:a'));
      expect(calls, 3, reason: 'the post-clear read reloads from the source');
    });

    test('staleWhileRevalidate: a stale refresh finishing after clear does not '
        'release the newer refresh in-flight slot', () async {
      final clock = _Clock(DateTime(2026));
      final firstGate = Completer<Result<String, AppFailure>>();
      final secondGate = Completer<Result<String, AppFailure>>();
      final cache = ZfaStoreCacheMiddleware<String, String>(
        policy: CachePolicy.staleWhileRevalidate(
          maxAge: const Duration(seconds: 10),
        ),
        decode: _okDecoder,
        clock: clock.now,
      );
      final pipeline = ZfaPipeline<String, String>(
        middlewares: <ZfaMiddleware<String, String>>[cache],
      );

      var calls = 0;
      Future<Result<String, AppFailure>> handler(
        String input,
        ZfaContext ctx,
      ) async {
        calls++;
        if (calls == 1) return Result<String, AppFailure>.ok('v1:$input');
        if (calls == 2) return firstGate.future; // refresh A (pre-clear)
        if (calls == 3) return Result<String, AppFailure>.ok('v3:$input');
        if (calls == 4) return secondGate.future; // refresh B (post-clear)
        return Result<String, AppFailure>.ok('v$calls:$input');
      }

      await pipeline.run('a', ZfaContext.root(), handler: handler); // seed
      // Stale serve A starts and parks; its slot is in _refreshing.
      await pipeline.run('a', ZfaContext.root(), handler: handler);
      expect(calls, 2);

      // Clearing drops _refreshing and bumps the generation out from under A.
      cache.clear();

      // A post-clear reload repopulates the cache, then a stale serve starts
      // refresh B and parks; B owns the slot the generation moved to.
      await pipeline.run('a', ZfaContext.root(), handler: handler);
      expect(calls, 3);
      await pipeline.run('a', ZfaContext.root(), handler: handler);
      expect(calls, 4);

      // The pre-clear refresh A completes: it must not remove the slot B
      // still holds, or the next stale serve would fan out a third refresh.
      firstGate.complete(Result<String, AppFailure>.ok('vA:a'));
      await pumpEventQueue();

      await pipeline.run('a', ZfaContext.root(), handler: handler);
      expect(
        calls,
        4,
        reason:
            'the stale refresh completing after clear must not clear the '
            'newer refresh in-flight slot',
      );

      secondGate.complete(Result<String, AppFailure>.ok('vB:a'));
      await pumpEventQueue();
    });

    test('staleWhileRevalidate: a stale hit moves its entry to the MRU end', () async {
      final clock = _Clock(DateTime(2026));
      final gate = Completer<Result<String, AppFailure>>();
      final cache = ZfaStoreCacheMiddleware<String, String>(
        policy: CachePolicy.staleWhileRevalidate(
          maxAge: const Duration(seconds: 10),
        ),
        decode: _okDecoder,
        clock: clock.now,
        maxEntries: 2,
      );
      final pipeline = ZfaPipeline<String, String>(
        middlewares: <ZfaMiddleware<String, String>>[cache],
      );

      var calls = 0;
      Future<Result<String, AppFailure>> handler(
        String input,
        ZfaContext ctx,
      ) async {
        calls++;
        if (calls == 3) return gate.future; // the parked refresh for 'a'
        return Result<String, AppFailure>.ok('v$calls:$input');
      }

      // Seed 'a' then 'b' at one instant; 'a' is inserted first, so 'a' is
      // the FIFO-oldest entry when the third key arrives.
      await pipeline.run('a', ZfaContext.root(), handler: handler); // call 1
      await pipeline.run('b', ZfaContext.root(), handler: handler); // call 2

      // A stale hit on 'a' should touch it to MRU; the refresh parks.
      final staleA = await pipeline.run(
        'a',
        ZfaContext.root(),
        handler: handler,
      );
      expect(staleA, Ok<String, AppFailure>('v1:a'));
      expect(calls, 3, reason: 'the refresh for a started and parked');

      // Filling the last slot evicts the LRU entry. 'a' was touched by the
      // stale hit, so 'b' is LRU and must be evicted, not 'a'.
      await pipeline.run('c', ZfaContext.root(), handler: handler); // call 4

      // 'a' survived the eviction (it was touched by the stale hit, so 'b' was
      // the LRU entry and got evicted). Read 'a' before reloading 'b', since
      // the reload would itself re-order the map.
      final aRead = await pipeline.run(
        'a',
        ZfaContext.root(),
        handler: handler,
      );
      expect(
        aRead,
        Ok<String, AppFailure>('v1:a'),
        reason: "'a' survived eviction because the stale hit touched it",
      );
      expect(calls, 4, reason: "'a' was a coalesced stale hit, no reload");

      // 'b' was the LRU entry and was evicted: reading it reloads from source.
      final bRead = await pipeline.run(
        'b',
        ZfaContext.root(),
        handler: handler,
      );
      expect(
        bRead,
        Ok<String, AppFailure>('v5:b'),
        reason: "'b' was the LRU entry and was evicted",
      );

      gate.complete(Result<String, AppFailure>.ok('v2:a'));
      await pumpEventQueue();
    });

    test('staleWhileRevalidate: an aborted context gets the abort failure and '
        'starts no refresh', () async {
      final clock = _Clock(DateTime(2026));
      final token = CancellationToken();
      final context = ZfaContext.root(cancellation: token);
      final cache = ZfaStoreCacheMiddleware<String, String>(
        policy: CachePolicy.staleWhileRevalidate(
          maxAge: const Duration(seconds: 10),
        ),
        decode: _okDecoder,
        clock: clock.now,
      );
      final pipeline = ZfaPipeline<String, String>(
        middlewares: <ZfaMiddleware<String, String>>[cache],
      );

      var calls = 0;
      Future<Result<String, AppFailure>> handler(
        String input,
        ZfaContext ctx,
      ) async {
        calls++;
        final abort = ctx.abortFailure;
        if (abort != null) return Result<String, AppFailure>.err(abort);
        return Result<String, AppFailure>.ok('v$calls:$input');
      }

      // Seed 'a' with a live context.
      await pipeline.run('a', ZfaContext.root(), handler: handler);
      expect(calls, 1);

      // The caller's context is cancelled before the pass: the middleware
      // must not serve the stale value as success nor start a refresh with
      // the dead token (issue #688).
      token.cancel();
      final aborted = await pipeline.run('a', context, handler: handler);
      expect(
        aborted,
        isA<Err<String, AppFailure>>(),
        reason: 'an aborted context gets the abort failure, not a stale hit',
      );
      expect(_failureOf(aborted), isA<CancelledFailure>());
      expect(calls, 1, reason: 'no refresh started on the dead token');
    });

    test(
      'staleWhileRevalidate: a refresh survives the originating request being '
      'cancelled mid-refresh',
      () async {
        final clock = _Clock(DateTime(2026));
        final gate = Completer<Result<String, AppFailure>>();
        final token = CancellationToken();
        final context = ZfaContext.root(cancellation: token);
        final cache = ZfaStoreCacheMiddleware<String, String>(
          policy: CachePolicy.staleWhileRevalidate(
            maxAge: const Duration(seconds: 10),
          ),
          decode: _okDecoder,
          clock: clock.now,
        );
        final pipeline = ZfaPipeline<String, String>(
          middlewares: <ZfaMiddleware<String, String>>[cache],
        );

        // Seed 'a' with a live context.
        await pipeline.run(
          'a',
          ZfaContext.root(),
          handler: (String input, ZfaContext _) async =>
              Result<String, AppFailure>.ok('v1:$input'),
        );

        // A stale read starts the background refresh under `context` and parks
        // on the gate; the stale value is served immediately.
        Future<Result<String, AppFailure>> gated(
          String input,
          ZfaContext ctx,
        ) async {
          final result = await gate.future;
          // Observe the request token when the refresh actually completes.
          final abort = ctx.abortFailure;
          if (abort != null) return Result<String, AppFailure>.err(abort);
          return result;
        }

        final stale = await pipeline.run('a', context, handler: gated);
        expect(stale, Ok<String, AppFailure>('v1:a'));

        // The originating request dies while the shared refresh is in flight.
        token.cancel();
        gate.complete(Result<String, AppFailure>.ok('v2:a'));
        await pumpEventQueue();

        // A fresh context must see the refreshed value: the refresh was
        // decoupled from the cancelled token, so it still completed and
        // populated the cache.
        final fresh = await pipeline.run(
          'a',
          ZfaContext.root(),
          handler: (String input, ZfaContext _) async =>
              Result<String, AppFailure>.ok('v3:$input'),
        );
        expect(
          fresh,
          Ok<String, AppFailure>('v2:a'),
          reason: 'the decoupled refresh completed despite the cancelled token',
        );
      },
    );
  });

  group('ZfaStoreCacheMiddleware principal/market isolation', () {
    // The cache key is (principal, market, digest). Two principals — or two
    // markets — sending the same intent through one shared middleware instance
    // must not share a cache slot or an in-flight refresh, or one tenant's
    // value leaks to another (issue #628).

    test('cacheFirst isolates entries per principal', () async {
      final clock = _Clock(DateTime(2026));
      final pipeline = ZfaPipeline<String, String>(
        middlewares: <ZfaMiddleware<String, String>>[
          ZfaStoreCacheMiddleware<String, String>(
            policy: CachePolicy.cacheFirst(ttl: const Duration(seconds: 10)),
            decode: _okDecoder,
            clock: clock.now,
          ),
        ],
      );
      var calls = 0;
      Future<Result<String, AppFailure>> handler(
        String input,
        ZfaContext ctx,
      ) async {
        calls++;
        return Result<String, AppFailure>.ok(
          'v:$input:${ctx.principal.id}:${ctx.market?.countryCode ?? 'none'}',
        );
      }

      const alice = ZfaPrincipal(
        id: 'alice',
        kind: ZfaPrincipalKind.authenticated,
      );
      const bob = ZfaPrincipal(id: 'bob', kind: ZfaPrincipalKind.authenticated);

      final first = await pipeline.run(
        'a',
        ZfaContext.root(principal: alice),
        handler: handler,
      );
      final second = await pipeline.run(
        'a',
        ZfaContext.root(principal: bob),
        handler: handler,
      );

      expect(first, Ok<String, AppFailure>('v:a:alice:none'));
      expect(
        second,
        Ok<String, AppFailure>('v:a:bob:none'),
        reason: 'bob is a distinct cache slot, so it misses and reloads',
      );
      expect(calls, 2, reason: 'the second principal did not hit alice entry');
    });

    test('cacheFirst isolates entries per market', () async {
      final clock = _Clock(DateTime(2026));
      final pipeline = ZfaPipeline<String, String>(
        middlewares: <ZfaMiddleware<String, String>>[
          ZfaStoreCacheMiddleware<String, String>(
            policy: CachePolicy.cacheFirst(ttl: const Duration(seconds: 10)),
            decode: _okDecoder,
            clock: clock.now,
          ),
        ],
      );
      var calls = 0;
      Future<Result<String, AppFailure>> handler(
        String input,
        ZfaContext ctx,
      ) async {
        calls++;
        return Result<String, AppFailure>.ok(
          'v:$input:${ctx.market?.countryCode}',
        );
      }

      const tr = ZfaMarketContext(
        languageTag: 'tr',
        countryCode: 'TR',
        currencyCode: 'TRY',
        timeZoneId: 'Europe/Istanbul',
        isRtl: false,
      );
      const us = ZfaMarketContext(
        languageTag: 'en',
        countryCode: 'US',
        currencyCode: 'USD',
        timeZoneId: 'America/New_York',
        isRtl: false,
      );

      final first = await pipeline.run(
        'a',
        ZfaContext.root(principal: const ZfaPrincipal(), market: tr),
        handler: handler,
      );
      final second = await pipeline.run(
        'a',
        ZfaContext.root(principal: const ZfaPrincipal(), market: us),
        handler: handler,
      );

      expect(first, Ok<String, AppFailure>('v:a:TR'));
      expect(
        second,
        Ok<String, AppFailure>('v:a:US'),
        reason: 'a distinct market is a distinct cache slot',
      );
      expect(calls, 2, reason: 'the US read did not hit the TR entry');
    });

    test('staleWhileRevalidate serves each principal its own entry', () async {
      final clock = _Clock(DateTime(2026));
      final pipeline = ZfaPipeline<String, String>(
        middlewares: <ZfaMiddleware<String, String>>[
          ZfaStoreCacheMiddleware<String, String>(
            policy: CachePolicy.staleWhileRevalidate(
              maxAge: const Duration(seconds: 10),
            ),
            decode: _okDecoder,
            clock: clock.now,
          ),
        ],
      );
      var calls = 0;
      Future<Result<String, AppFailure>> handler(
        String input,
        ZfaContext ctx,
      ) async {
        calls++;
        return Result<String, AppFailure>.ok('v:$input:${ctx.principal.id}');
      }

      const alice = ZfaPrincipal(
        id: 'alice',
        kind: ZfaPrincipalKind.authenticated,
      );
      const bob = ZfaPrincipal(id: 'bob', kind: ZfaPrincipalKind.authenticated);

      final first = await pipeline.run(
        'a',
        ZfaContext.root(principal: alice),
        handler: handler,
      );
      expect(first, Ok<String, AppFailure>('v:a:alice'));

      final second = await pipeline.run(
        'a',
        ZfaContext.root(principal: bob),
        handler: handler,
      );
      expect(
        second,
        Ok<String, AppFailure>('v:a:bob'),
        reason: 'bob gets its own entry, not alice’s cached value',
      );
      expect(calls, 2, reason: 'bob missed and loaded his own value');
    });

    test('staleWhileRevalidate serves each market its own entry', () async {
      final clock = _Clock(DateTime(2026));
      final pipeline = ZfaPipeline<String, String>(
        middlewares: <ZfaMiddleware<String, String>>[
          ZfaStoreCacheMiddleware<String, String>(
            policy: CachePolicy.staleWhileRevalidate(
              maxAge: const Duration(seconds: 10),
            ),
            decode: _okDecoder,
            clock: clock.now,
          ),
        ],
      );
      var calls = 0;
      Future<Result<String, AppFailure>> handler(
        String input,
        ZfaContext ctx,
      ) async {
        calls++;
        return Result<String, AppFailure>.ok(
          'v:$input:${ctx.market?.countryCode}',
        );
      }

      const tr = ZfaMarketContext(
        languageTag: 'tr',
        countryCode: 'TR',
        currencyCode: 'TRY',
        timeZoneId: 'Europe/Istanbul',
        isRtl: false,
      );
      const us = ZfaMarketContext(
        languageTag: 'en',
        countryCode: 'US',
        currencyCode: 'USD',
        timeZoneId: 'America/New_York',
        isRtl: false,
      );

      final first = await pipeline.run(
        'a',
        ZfaContext.root(principal: const ZfaPrincipal(), market: tr),
        handler: handler,
      );
      expect(first, Ok<String, AppFailure>('v:a:TR'));

      final second = await pipeline.run(
        'a',
        ZfaContext.root(principal: const ZfaPrincipal(), market: us),
        handler: handler,
      );
      expect(
        second,
        Ok<String, AppFailure>('v:a:US'),
        reason: 'US gets its own entry, not TR’s cached value',
      );
      expect(calls, 2, reason: 'the US read missed and loaded its own value');
    });
  });

  group('ZfaStoreCacheMiddleware networkFirst non-retryable failures', () {
    // NetworkFirstPolicy must fall back to a fresh cache ONLY for retryable
    // failures. Auth revocation, cancellation, policy denial and boundary
    // violations are non-retryable: serving stale data there would mask the
    // real cause (issue #628).

    const alice = ZfaPrincipal(
      id: 'alice',
      kind: ZfaPrincipalKind.authenticated,
    );

    test(
      'networkFirst does not serve stale on UnauthenticatedFailure',
      () async {
        final middleware = ZfaStoreCacheMiddleware<String, String>(
          policy: CachePolicy.networkFirst(ttl: const Duration(seconds: 10)),
          decode: _okDecoder,
        );
        final result = await _networkFirstAfterSeed(
          middleware,
          ZfaContext.root(principal: alice),
          AppFailure.unauthenticated(message: 'token revoked'),
        );
        expect(
          result.second,
          isA<Err<String, AppFailure>>(),
          reason: 'auth revocation must not be masked by stale cache',
        );
        expect(_failureOf(result.second), isA<UnauthenticatedFailure>());
        expect(result.calls, 2, reason: 'the failing run reached the handler');
      },
    );

    test('networkFirst does not serve stale on CancelledFailure', () async {
      final middleware = ZfaStoreCacheMiddleware<String, String>(
        policy: CachePolicy.networkFirst(ttl: const Duration(seconds: 10)),
        decode: _okDecoder,
      );
      final result = await _networkFirstAfterSeed(
        middleware,
        ZfaContext.root(principal: alice),
        AppFailure.cancelled(message: 'cancelled'),
      );
      expect(result.second, isA<Err<String, AppFailure>>());
      expect(_failureOf(result.second), isA<CancelledFailure>());
      expect(result.calls, 2, reason: 'the failing run reached the handler');
    });

    test('networkFirst does not serve stale on PolicyDeniedFailure', () async {
      final middleware = ZfaStoreCacheMiddleware<String, String>(
        policy: CachePolicy.networkFirst(ttl: const Duration(seconds: 10)),
        decode: _okDecoder,
      );
      final result = await _networkFirstAfterSeed(
        middleware,
        ZfaContext.root(principal: alice),
        AppFailure.policyDenied(message: 'not allowed'),
      );
      expect(result.second, isA<Err<String, AppFailure>>());
      expect(_failureOf(result.second), isA<PolicyDeniedFailure>());
      expect(result.calls, 2, reason: 'the failing run reached the handler');
    });

    test(
      'networkFirst does not serve stale on BoundaryViolationFailure',
      () async {
        final middleware = ZfaStoreCacheMiddleware<String, String>(
          policy: CachePolicy.networkFirst(ttl: const Duration(seconds: 10)),
          decode: _okDecoder,
        );
        final result = await _networkFirstAfterSeed(
          middleware,
          ZfaContext.root(principal: alice),
          AppFailure.boundaryViolation(
            message: 'bad wire',
            violations: const <FieldViolation>[],
          ),
        );
        expect(result.second, isA<Err<String, AppFailure>>());
        expect(_failureOf(result.second), isA<BoundaryViolationFailure>());
        expect(result.calls, 2, reason: 'the failing run reached the handler');
      },
    );

    test(
      'networkFirst still serves a fresh cache on a retryable NetworkFailure',
      () async {
        final middleware = ZfaStoreCacheMiddleware<String, String>(
          policy: CachePolicy.networkFirst(ttl: const Duration(seconds: 10)),
          decode: _okDecoder,
        );
        final result = await _networkFirstAfterSeed(
          middleware,
          ZfaContext.root(principal: alice),
          AppFailure.network(message: 'transient outage'),
        );
        expect(
          result.second,
          Ok<String, AppFailure>('v:a'),
          reason: 'a retryable failure still falls back to the fresh cache',
        );
        expect(result.calls, 2, reason: 'the source was attempted once');
      },
    );

    test(
      'networkFirst still serves a fresh cache on a retryable TimeoutFailure',
      () async {
        final middleware = ZfaStoreCacheMiddleware<String, String>(
          policy: CachePolicy.networkFirst(ttl: const Duration(seconds: 10)),
          decode: _okDecoder,
        );
        final result = await _networkFirstAfterSeed(
          middleware,
          ZfaContext.root(principal: alice),
          AppFailure.timeout(message: 'deadline exceeded'),
        );
        expect(
          result.second,
          Ok<String, AppFailure>('v:a'),
          reason: 'a retryable timeout still falls back to the fresh cache',
        );
        expect(result.calls, 2, reason: 'the source was attempted once');
      },
    );
  });
}
