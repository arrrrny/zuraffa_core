import 'dart:async';

import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zuraffa_core/testing.dart';
import 'package:zorphy_annotation/zorphy_annotation.dart';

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
}

/// A decoder that always succeeds — the cache tests never exercise ingress.
ZorphyBoundaryResult<String> _okDecoder(
  Map<String, Object?> _,
  ZorphyWireMode _,
) => const BoundaryOk<String>('decoded');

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
  });
}
