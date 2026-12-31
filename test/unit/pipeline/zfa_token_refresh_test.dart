import 'dart:async';

import 'package:test/test.dart';
import 'package:zuraffa_core/runtime.dart';

/// zuraffa_core#346 — the single-flight token holder and the refresh
/// middleware contract.
void main() {
  group('ZfaTokenRefresher', () {
    test('a successful mint becomes the current token', () async {
      final seen = <String?>[];
      final refresher = ZfaTokenRefresher(
        initialToken: 'stale',
        mint: (staleToken) async {
          seen.add(staleToken);
          return const Ok<String, AppFailure>('fresh');
        },
      );
      expect(refresher.currentToken, 'stale');
      expect(refresher.isRefreshing, isFalse);
      final result = await refresher.refresh();
      expect(result.valueOrNull, 'fresh');
      expect(refresher.currentToken, 'fresh');
      expect(refresher.isRefreshing, isFalse);
      expect(seen, <String?>['stale']);
    });

    test('concurrent refreshes share one mint', () async {
      final gate = Completer<Result<String, AppFailure>>();
      var calls = 0;
      final refresher = ZfaTokenRefresher(
        mint: (staleToken) {
          calls++;
          return gate.future;
        },
      );
      final first = refresher.refresh();
      final second = refresher.refresh();
      expect(identical(first, second), isTrue);
      expect(refresher.isRefreshing, isTrue);
      expect(calls, 1);
      gate.complete(const Ok<String, AppFailure>('fresh'));
      expect((await first).valueOrNull, 'fresh');
      expect((await second).valueOrNull, 'fresh');
      expect(refresher.currentToken, 'fresh');
      expect(refresher.isRefreshing, isFalse);
    });

    test('a failed mint keeps the token and allows a later retry', () async {
      var calls = 0;
      final refresher = ZfaTokenRefresher(
        initialToken: 'stale',
        mint: (staleToken) async {
          calls++;
          return calls == 1
              ? const Err<String, AppFailure>(
                  UnexpectedFailure(message: 'offline'),
                )
              : const Ok<String, AppFailure>('fresh');
        },
      );
      final failed = await refresher.refresh();
      expect(failed.isErr, isTrue);
      expect(refresher.currentToken, 'stale');
      expect(refresher.isRefreshing, isFalse);
      final retried = await refresher.refresh();
      expect(retried.valueOrNull, 'fresh');
      expect(refresher.currentToken, 'fresh');
      expect(calls, 2);
    });

    test('adopt mid-flight wins over the in-flight mint', () async {
      final gate = Completer<Result<String, AppFailure>>();
      final seen = <String?>[];
      final refresher = ZfaTokenRefresher(
        initialToken: 'stale',
        mint: (staleToken) {
          seen.add(staleToken);
          return seen.length == 1
              ? gate.future
              : Future<Result<String, AppFailure>>.value(
                  const Ok<String, AppFailure>('fresh'),
                );
        },
      );
      final pending = refresher.refresh();
      refresher.adopt('from-login');
      expect(refresher.currentToken, 'from-login');
      gate.complete(const Ok<String, AppFailure>('minted'));
      expect((await pending).valueOrNull, 'from-login');
      expect(refresher.currentToken, 'from-login');
      expect(refresher.isRefreshing, isFalse);
      expect((await refresher.refresh()).valueOrNull, 'fresh');
      expect(seen, <String?>['stale', 'from-login']);
    });

    test('adopt replaces the token without a mint', () {
      var calls = 0;
      final refresher = ZfaTokenRefresher(
        mint: (staleToken) async {
          calls++;
          return const Ok<String, AppFailure>('minted');
        },
      );
      refresher.adopt('from-login');
      expect(refresher.currentToken, 'from-login');
      expect(calls, 0);
    });

    test(
      'a synchronous throw from mint resolves to Err and allows a retry',
      () async {
        var calls = 0;
        final refresher = ZfaTokenRefresher(
          initialToken: 'stale',
          mint: (staleToken) {
            calls++;
            if (calls == 1) throw StateError('boom-sync');
            return Future<Result<String, AppFailure>>.value(
              const Ok<String, AppFailure>('fresh'),
            );
          },
        );
        final result = await refresher.refresh();
        expect(result.isErr, isTrue);
        expect(result.errorOrNull, isA<UnexpectedFailure>());
        expect(refresher.isRefreshing, isFalse);
        expect(refresher.currentToken, 'stale');
        final retried = await refresher.refresh();
        expect(retried.valueOrNull, 'fresh');
        expect(calls, 2);
      },
    );

    test(
      'an asynchronous throw from mint resolves to Err and allows a retry',
      () async {
        var calls = 0;
        final refresher = ZfaTokenRefresher(
          initialToken: 'stale',
          mint: (staleToken) async {
            calls++;
            if (calls == 1) throw StateError('boom-async');
            return const Ok<String, AppFailure>('fresh');
          },
        );
        final result = await refresher.refresh();
        expect(result.isErr, isTrue);
        expect(result.errorOrNull, isA<UnexpectedFailure>());
        expect(refresher.isRefreshing, isFalse);
        expect(refresher.currentToken, 'stale');
        final retried = await refresher.refresh();
        expect(retried.valueOrNull, 'fresh');
        expect(calls, 2);
      },
    );

    test('clear() during an in-flight mint drops the token and the stale mint cannot resurrect it', () async {
      final gate = Completer<Result<String, AppFailure>>();
      final refresher = ZfaTokenRefresher(
        initialToken: 'stale',
        mint: (staleToken) => gate.future,
      );
      final pending = refresher.refresh();
      refresher.clear();
      expect(refresher.currentToken, isNull);
      expect(refresher.isRefreshing, isFalse);
      gate.complete(const Ok<String, AppFailure>('old-minted'));
      final result = await pending;
      expect(result.isErr, isTrue);
      expect(result.errorOrNull, isA<UnauthenticatedFailure>());
      expect(
        (result.errorOrNull as UnauthenticatedFailure).code,
        'token_refresh.cleared',
      );
      expect(refresher.currentToken, isNull);
      expect(refresher.isRefreshing, isFalse);
    });
  });

  group('TokenRefreshMiddleware', () {
    test('an Ok passes through without refreshing', () async {
      var refreshes = 0;
      final middleware = TokenRefreshMiddleware<int, String>(
        refresher: ZfaTokenRefresher(
          mint: (_) async {
            refreshes++;
            return const Ok<String, AppFailure>('fresh');
          },
        ),
        isUnauthenticated: (_) => true,
        withToken: (context, token) => context,
      );
      final result = await middleware.intercept(
        1,
        ZfaContext.root(),
        (input, context) async => const Ok<String, AppFailure>('done'),
      );
      expect(result.valueOrNull, 'done');
      expect(refreshes, 0);
    });

    test('an unrecognized failure passes through without refreshing', () async {
      var refreshes = 0;
      final middleware = TokenRefreshMiddleware<int, String>(
        refresher: ZfaTokenRefresher(
          mint: (_) async {
            refreshes++;
            return const Ok<String, AppFailure>('fresh');
          },
        ),
        isUnauthenticated: (_) => false,
        withToken: (context, token) => context,
      );
      final failure = UnexpectedFailure(message: 'boom');
      final result = await middleware.intercept(
        1,
        ZfaContext.root(),
        (input, context) async => Err<String, AppFailure>(failure),
      );
      expect(result.errorOrNull, same(failure));
      expect(refreshes, 0);
    });

    test(
      'an unauthenticated failure refreshes once and retries once',
      () async {
        final contexts = <ZfaContext>[];
        final middleware = TokenRefreshMiddleware<int, String>(
          refresher: ZfaTokenRefresher(
            initialToken: 'stale',
            mint: (_) async => const Ok<String, AppFailure>('fresh'),
          ),
          isUnauthenticated: (failure) => failure is UnauthenticatedFailure,
          withToken: (context, token) =>
              context.child(metadata: <String, Object>{'token': token}),
        );
        final context = ZfaContext.root();
        var calls = 0;
        final result = await middleware.intercept(1, context, (
          input,
          ctx,
        ) async {
          calls++;
          contexts.add(ctx);
          return calls == 1
              ? const Err<String, AppFailure>(
                  UnauthenticatedFailure(message: 'expired'),
                )
              : const Ok<String, AppFailure>('done');
        });
        expect(result.valueOrNull, 'done');
        expect(calls, 2);
        expect(contexts.first.metadata['token'], isNull);
        expect(contexts.last.metadata['token'], 'fresh');
        expect(contexts.last, isNot(equals(context)));
      },
    );

    test('a failed refresh is returned and never retried', () async {
      final middleware = TokenRefreshMiddleware<int, String>(
        refresher: ZfaTokenRefresher(
          mint: (_) async => const Err<String, AppFailure>(
            UnexpectedFailure(message: 'offline'),
          ),
        ),
        isUnauthenticated: (failure) => failure is UnauthenticatedFailure,
        withToken: (context, token) => context,
      );
      var calls = 0;
      final result = await middleware.intercept(1, ZfaContext.root(), (
        input,
        ctx,
      ) async {
        calls++;
        return const Err<String, AppFailure>(
          UnauthenticatedFailure(message: 'expired'),
        );
      });
      expect(
        result.errorOrNull,
        isA<UnexpectedFailure>().having(
          (failure) => failure.message,
          'message',
          'offline',
        ),
      );
      expect(calls, 1);
    });

    test(
      'a retry that fails again is returned, not retried a third time',
      () async {
        final middleware = TokenRefreshMiddleware<int, String>(
          refresher: ZfaTokenRefresher(
            mint: (_) async => const Ok<String, AppFailure>('fresh'),
          ),
          isUnauthenticated: (failure) => failure is UnauthenticatedFailure,
          withToken: (context, token) => context,
        );
        var calls = 0;
        final result = await middleware.intercept(1, ZfaContext.root(), (
          input,
          ctx,
        ) async {
          calls++;
          return const Err<String, AppFailure>(
            UnauthenticatedFailure(message: 'still expired'),
          );
        });
        expect(result.errorOrNull, isA<UnauthenticatedFailure>());
        expect(calls, 2);
      },
    );

    test('two concurrent intercepts share one refresh', () async {
      final gate = Completer<Result<String, AppFailure>>();
      var mints = 0;
      final middleware = TokenRefreshMiddleware<int, String>(
        refresher: ZfaTokenRefresher(
          mint: (_) {
            mints++;
            return gate.future;
          },
        ),
        isUnauthenticated: (failure) => failure is UnauthenticatedFailure,
        withToken: (context, token) => context,
      );
      Future<Result<String, AppFailure>> attempt() => middleware.intercept(
        1,
        ZfaContext.root(),
        (input, ctx) async => const Err<String, AppFailure>(
          UnauthenticatedFailure(message: 'expired'),
        ),
      );
      final first = attempt();
      final second = attempt();
      gate.complete(const Ok<String, AppFailure>('fresh'));
      await Future.wait(<Future<Result<String, AppFailure>>>[first, second]);
      expect(mints, 1);
    });

    test('a cancelled context does not refresh or retry', () async {
      var mints = 0;
      final refresher = ZfaTokenRefresher(
        initialToken: 't1',
        mint: (_) async {
          mints++;
          return const Ok<String, AppFailure>('t2');
        },
      );
      final middleware = TokenRefreshMiddleware<int, String>(
        refresher: refresher,
        isUnauthenticated: (failure) => failure is UnauthenticatedFailure,
        withToken: (context, token) => context,
      );
      final context = ZfaContext.root();
      context.cancellation.cancel('test-cancel');
      var calls = 0;
      final result = await middleware.intercept(1, context, (input, ctx) async {
        calls++;
        return const Err<String, AppFailure>(
          UnauthenticatedFailure(message: 'expired'),
        );
      });
      expect(result.isErr, isTrue);
      // The abort, not the 401: a context that is already done must not mint
      // or retry (zuraffa_core#668).
      expect(result.errorOrNull, isNot(isA<UnauthenticatedFailure>()));
      expect(mints, 0);
      expect(calls, 1); // the initial attempt only — no retry
    });

    test('a deadline-expired context does not refresh or retry', () async {
      var mints = 0;
      final refresher = ZfaTokenRefresher(
        initialToken: 't1',
        mint: (_) async {
          mints++;
          return const Ok<String, AppFailure>('t2');
        },
      );
      final middleware = TokenRefreshMiddleware<int, String>(
        refresher: refresher,
        isUnauthenticated: (failure) => failure is UnauthenticatedFailure,
        withToken: (context, token) => context,
      );
      final context = ZfaContext.root(
        deadline: DateTime.now().subtract(const Duration(seconds: 1)),
      );
      var calls = 0;
      final result = await middleware.intercept(1, context, (input, ctx) async {
        calls++;
        return const Err<String, AppFailure>(
          UnauthenticatedFailure(message: 'expired'),
        );
      });
      expect(result.isErr, isTrue);
      expect(result.errorOrNull, isNot(isA<UnauthenticatedFailure>()));
      expect(mints, 0);
      expect(calls, 1);
    });

    test(
      'a context cancelled during refresh answers the abort and does not retry',
      () async {
        final mintGate = Completer<Result<String, AppFailure>>();
        final mintStarted = Completer<void>();
        var mints = 0;
        final refresher = ZfaTokenRefresher(
          initialToken: 't1',
          mint: (_) {
            mints++;
            mintStarted.complete();
            return mintGate.future;
          },
        );
        final middleware = TokenRefreshMiddleware<int, String>(
          refresher: refresher,
          isUnauthenticated: (failure) => failure is UnauthenticatedFailure,
          withToken: (context, token) => context,
        );
        final context = ZfaContext.root();
        var calls = 0;
        final future = middleware.intercept(1, context, (input, ctx) async {
          calls++;
          return input == 1
              ? const Err<String, AppFailure>(
                  UnauthenticatedFailure(message: 'expired'),
                )
              : const Ok<String, AppFailure>('done');
        });
        await mintStarted.future; // the mint is in flight
        context.cancellation.cancel('test-cancel');
        mintGate.complete(
          const Ok<String, AppFailure>('t2'),
        ); // late, superseded
        final result = await future;
        expect(result.isErr, isTrue);
        expect(result.errorOrNull, isNot(isA<UnauthenticatedFailure>()));
        expect(mints, 1); // the mint ran but its result lost to the abort
        expect(calls, 1); // no retry with the minted token
      },
    );

    test(
      'a deadline reached during refresh answers the abort and does not retry',
      () async {
        final clock = ZfaVirtualClock(0);
        final mintGate = Completer<Result<String, AppFailure>>();
        final mintStarted = Completer<void>();
        var mints = 0;
        final refresher = ZfaTokenRefresher(
          initialToken: 't1',
          mint: (_) {
            mints++;
            mintStarted.complete();
            return mintGate.future;
          },
        );
        final middleware = TokenRefreshMiddleware<int, String>(
          refresher: refresher,
          isUnauthenticated: (failure) => failure is UnauthenticatedFailure,
          withToken: (context, token) => context,
        );
        final context = ZfaContext.root(
          clock: clock,
          deadline: clock.now.add(const Duration(milliseconds: 50)),
        );
        var calls = 0;
        final future = middleware.intercept(1, context, (input, ctx) async {
          calls++;
          return input == 1
              ? const Err<String, AppFailure>(
                  UnauthenticatedFailure(message: 'expired'),
                )
              : const Ok<String, AppFailure>('done');
        });
        await mintStarted
            .future; // the mint is in flight under the live deadline
        clock.advance(
          const Duration(milliseconds: 60),
        ); // the deadline fires mid-refresh
        await Future<void>.delayed(
          Duration.zero,
        ); // let the abort settle the race
        mintGate.complete(
          const Ok<String, AppFailure>('t2'),
        ); // late, superseded
        final result = await future;
        expect(result.isErr, isTrue);
        expect(result.errorOrNull, isNot(isA<UnauthenticatedFailure>()));
        expect(mints, 1);
        expect(calls, 1); // no retry
      },
    );

    test('staggered 401s sharing t1 trigger exactly one mint', () async {
      var mints = 0;
      final refresher = ZfaTokenRefresher(
        initialToken: 't1',
        mint: (_) async {
          mints++;
          return Ok<String, AppFailure>(mints == 1 ? 't2' : 't3');
        },
      );
      final middleware = TokenRefreshMiddleware<int, String>(
        refresher: refresher,
        isUnauthenticated: (failure) => failure is UnauthenticatedFailure,
        withToken: (context, token) => context,
      );
      final counts = <int, int>{};
      final bGate = Completer<void>();
      // B captures tokenBefore == t1, then blocks on its 401 until A has
      // rotated t1 -> t2, so B sees a token that changed underneath it.
      Future<Result<String, AppFailure>> next(int input, ZfaContext ctx) async {
        final n = (counts[input] ?? 0) + 1;
        counts[input] = n;
        if (input == 2) {
          await bGate.future;
          return n == 1
              ? const Err<String, AppFailure>(
                  UnauthenticatedFailure(message: 'expired'),
                )
              : const Ok<String, AppFailure>('done-b');
        }
        return n == 1
            ? const Err<String, AppFailure>(
                UnauthenticatedFailure(message: 'expired'),
              )
            : const Ok<String, AppFailure>('done-a');
      }

      // B starts first so it captures tokenBefore t1 before A mints, then
      // blocks on its 401; A rotates t1 -> t2; B is released and must skip
      // its redundant mint and retry with t2.
      final b = middleware.intercept(2, ZfaContext.root(), next);
      final a = middleware.intercept(1, ZfaContext.root(), next);
      while (refresher.currentToken != 't2') {
        await Future<void>.delayed(Duration.zero);
      }
      bGate.complete();
      final results = await Future.wait(<Future<Result<String, AppFailure>>>[
        a,
        b,
      ]);
      expect(
        mints,
        1,
        reason: 'B must skip the redundant mint after A rotated t1->t2',
      );
      expect(results.map((r) => r.isOk ? r.valueOrNull : 'ERR').toList(), [
        'done-a',
        'done-b',
      ]);
    });
  });
}
