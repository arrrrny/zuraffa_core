import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

/// Records the onion order into a shared [log] list, and can short-circuit or
/// fail instead of calling the inner layer.
final class _Tracer implements ZfaMiddleware<String, String> {
  _Tracer(this.name, this.log, {this.shortCircuit = false, this.fail = false});

  final String name;
  final List<String> log;
  final bool shortCircuit;
  final bool fail;

  @override
  Future<Result<String, AppFailure>> intercept(
    String input,
    ZfaContext ctx,
    ZfaNext<String, String> next,
  ) async {
    log.add('$name>');
    if (shortCircuit) return Result<String, AppFailure>.ok('$name-short');
    final result = await next(input, ctx);
    log.add('<$name');
    if (fail) {
      return Result<String, AppFailure>.err(
        AppFailure.unexpected(message: 'boom-$name'),
      );
    }
    return result;
  }
}

/// Observes the context the pipeline hands to the outermost layer.
final class _ContextSpy implements ZfaMiddleware<String, String> {
  _ContextSpy(this.seen);

  final List<ZfaContext> seen;

  @override
  Future<Result<String, AppFailure>> intercept(
    String input,
    ZfaContext ctx,
    ZfaNext<String, String> next,
  ) {
    seen.add(ctx);
    return next(input, ctx);
  }
}

/// Throws a typed failure instead of returning one, the way a layer that
/// follows the [ZfaContext.throwIfDone] checkpoint pattern does.
final class _Thrower implements ZfaMiddleware<String, String> {
  _Thrower(this.failure);

  final AppFailure failure;

  @override
  Future<Result<String, AppFailure>> intercept(
    String input,
    ZfaContext ctx,
    ZfaNext<String, String> next,
  ) async {
    throw failure;
  }
}

final class _Import {
  const _Import(this.id);
  final String id;
}

final class _Order {
  const _Order(this.id);
  final String id;
}

final class _CheckPrice {
  const _CheckPrice(this.id);
  final String id;
}

final class _Price {
  const _Price(this.id, this.amount);
  final String id;
  final double amount;
}

final class _Notify {
  const _Notify(this.id, this.amount);
  final String id;
  final double amount;
}

final class _Sent {
  const _Sent(this.id, this.amount);
  final String id;
  final double amount;

  @override
  bool operator ==(Object other) =>
      other is _Sent && other.id == id && other.amount == amount;

  @override
  int get hashCode => Object.hash(id, amount);
}

/// The typed failure of an [Err], or `null` for an [Ok].
AppFailure? _failureOf(Result<ZfaReactionRun, AppFailure> result) =>
    result.fold((run) => run.failure, (failure) => failure);

/// A top-level int→int identity, so the unmodifiable-view test can build a
/// reaction literal without registering one on the bus.
Object? _identityIntent(int n, int _) => n;

/// A [ZfaHandler] that prefixes its input with [prefix], built through the
/// typedef so the test pins the kernel's handler signature.
ZfaHandler<String, String> _handlerFor(String prefix) =>
    (input, _) async => Result<String, AppFailure>.ok('$prefix:$input');

final _fixedClock = ZfaVirtualClock.atEpoch(
  DateTime.utc(2026, 1, 15, 12, 0, 0),
);

void main() {
  group('ZfaHandler', () {
    test('is the terminal arrow of the onion', () async {
      final handler = _handlerFor('done');

      final result = await handler('x', ZfaContext.root());
      expect(result, Ok<String, AppFailure>('done:x'));
    });
  });

  group('ZfaPipeline order', () {
    test('an empty pipeline is the handler alone', () async {
      final pipeline = ZfaPipeline<String, String>(
        middlewares: const <ZfaMiddleware<String, String>>[],
      );
      final result = await pipeline.run(
        'a',
        ZfaContext.root(),
        handler: (input, _) async => Result<String, AppFailure>.ok(input),
      );
      expect(result, Ok<String, AppFailure>('a'));
    });

    test('middlewares wrap the handler in declaration order', () async {
      final log = <String>[];
      final pipeline = ZfaPipeline<String, String>(
        middlewares: <ZfaMiddleware<String, String>>[
          _Tracer('outer', log),
          _Tracer('middle', log),
          _Tracer('inner', log),
        ],
      );

      final result = await pipeline.run(
        'a',
        ZfaContext.root(),
        handler: (input, _) async {
          log.add('handler');
          return Result<String, AppFailure>.ok(input.toUpperCase());
        },
      );

      expect(result, Ok<String, AppFailure>('A'));
      expect(log, <String>[
        'outer>',
        'middle>',
        'inner>',
        'handler',
        '<inner',
        '<middle',
        '<outer',
      ]);
    });

    test('mutating the caller list does not rewire the pipeline', () async {
      final log = <String>[];
      final middlewares = <ZfaMiddleware<String, String>>[
        _Tracer('outer', log),
      ];
      final pipeline = ZfaPipeline<String, String>(middlewares: middlewares);

      middlewares.clear();

      expect(
        pipeline.middlewares,
        hasLength(1),
        reason: 'the pipeline froze its own copy at construction',
      );
      final result = await pipeline.run(
        'a',
        ZfaContext.root(),
        handler: (input, _) async => Result<String, AppFailure>.ok(input),
      );
      expect(result, Ok<String, AppFailure>('a'));
      expect(log, <String>['outer>', '<outer']);
    });

    test('the outermost layer receives the caller context', () async {
      final seen = <ZfaContext>[];
      final ctx = ZfaContext.root();
      final pipeline = ZfaPipeline<String, String>(
        middlewares: <ZfaMiddleware<String, String>>[_ContextSpy(seen)],
      );

      await pipeline.run(
        'a',
        ctx,
        handler: (_, _) async => Result<String, AppFailure>.ok('ok'),
      );

      expect(seen.single, same(ctx));
    });
  });

  group('ZfaPipeline short-circuit', () {
    test('a middleware that does not call next ends the onion', () async {
      final log = <String>[];
      var handlerCalls = 0;
      final pipeline = ZfaPipeline<String, String>(
        middlewares: <ZfaMiddleware<String, String>>[
          _Tracer('outer', log),
          _Tracer('gate', log, shortCircuit: true),
          _Tracer('inner', log),
        ],
      );

      final result = await pipeline.run(
        'a',
        ZfaContext.root(),
        handler: (input, _) async {
          handlerCalls++;
          return Result<String, AppFailure>.ok(input);
        },
      );

      expect(result, Ok<String, AppFailure>('gate-short'));
      expect(handlerCalls, 0, reason: 'the inner layers never ran');
      expect(log, <String>['outer>', 'gate>', '<outer']);
    });
  });

  group('ZfaPipeline failures', () {
    test('an Err from a middleware propagates outward unchanged', () async {
      final log = <String>[];
      final failing = AppFailure.unexpected(message: 'boom-failing');
      final pipeline = ZfaPipeline<String, String>(
        middlewares: <ZfaMiddleware<String, String>>[
          _Tracer('outer', log),
          _Tracer('failing', log, fail: true),
        ],
      );

      final result = await pipeline.run(
        'a',
        ZfaContext.root(),
        handler: (input, _) async => Result<String, AppFailure>.ok(input),
      );

      expect(result, Err<String, AppFailure>(failing));
    });

    test('a thrown AppFailure becomes an Err instead of escaping', () async {
      final failure = AppFailure.cancelled(message: 'stop');
      final log = <String>[];
      final pipeline = ZfaPipeline<String, String>(
        middlewares: <ZfaMiddleware<String, String>>[
          _Tracer('outer', log),
          _Thrower(failure),
        ],
      );

      final result = await pipeline.run(
        'a',
        ZfaContext.root(),
        handler: (input, _) async => Result<String, AppFailure>.ok(input),
      );

      expect(
        result,
        Err<String, AppFailure>(failure),
        reason: 'the outer boundary keeps the typed-failures-only contract',
      );
    });
  });

  group('ZfaReaction', () {
    test('matches only its registered input and output types', () {
      final bus = ZfaReactionBus();
      final reaction = bus.onSuccess<int, String>((n, s) => '$n$s');

      expect(reaction.reactionId, 'reaction-0');
      expect(reaction.matches(1, 'a'), isTrue);
      expect(reaction.matches(1, 2), isFalse, reason: 'output must match');
      expect(reaction.matches('a', 'b'), isFalse, reason: 'input must match');
      expect(reaction.resolve(1, 'a'), '1a');
    });

    test('accepts an explicit reaction id', () {
      final bus = ZfaReactionBus();
      final reaction = bus.onSuccess<int, String>(
        (n, s) => '$n$s',
        reactionId: 'order.import -> price.check',
      );

      expect(reaction.reactionId, 'order.import -> price.check');
    });

    test('the bus exposes an unmodifiable view of its reactions', () {
      final bus = ZfaReactionBus();
      bus.onSuccess<int, String>((n, s) => '$n$s');

      expect(
        () => bus.reactions.add(
          const ZfaReaction<int, int>(
            reactionId: 'intruder',
            toIntent: _identityIntent,
          ),
        ),
        throwsA(isA<UnsupportedError>()),
        reason: 'a caller reads the graph, it never rewires the bus',
      );
      expect(
        bus.reactions,
        hasLength(1),
        reason: 'the failed add registered nothing',
      );
    });
  });

  group('ZfaReactionBus chaining', () {
    test('fires the reaction whose input and output types match', () async {
      final bus = ZfaReactionBus();
      bus.onSuccess<int, String>((n, s) => 'next:$n$s');

      final visited = <Object?>[];
      final result = await bus.run(
        1,
        ZfaContext.root(),
        handler: (input, _) async {
          visited.add(input);
          if (input is int) {
            return Result<Object?, AppFailure>.ok('$input');
          }
          return Result<Object?, AppFailure>.ok(input);
        },
      );

      expect(visited, <Object?>[1, 'next:11']);
      final report = result.valueOrNull!;
      expect(report.output, 'next:11');
      expect(report.failure, isNull);
      expect(report.fired, hasLength(2));
      expect(report.fired.last.reactionId, 'reaction-0');
    });

    test('stops when no reaction matches the handler output', () async {
      final bus = ZfaReactionBus();
      bus.onSuccess<int, String>((n, s) => 'never');

      final result = await bus.run(
        1,
        ZfaContext.root(),
        handler: (input, _) async => Result<Object?, AppFailure>.ok(input),
      );

      expect(result.valueOrNull!.output, 1);
    });

    test(
      'stops at a handler failure instead of feeding it to onSuccess',
      () async {
        final bus = ZfaReactionBus();
        bus.onSuccess<int, String>((n, s) => 'next');

        final failure = AppFailure.notFound(message: 'missing');
        final result = await bus.run(
          1,
          ZfaContext.root(),
          handler: (_, _) async => Result<Object?, AppFailure>.err(failure),
        );

        final report = result.valueOrNull!;
        expect(report.failure, same(failure));
        expect(report.failedIntent, 1);
        expect(report.failedHop, isNotNull);
        expect(report.failedHop!.intent, 1);
        expect(report.failedHop!.failure, same(failure));
      },
    );

    test('composes successive reactions into a chain', () async {
      final bus = ZfaReactionBus();
      // Import -> Price -> Notify: each hop's output feeds the next reaction.
      bus.onSuccess<_Import, _Order>((_, order) => _CheckPrice(order.id));
      bus.onSuccess<_CheckPrice, _Price>(
        (intent, price) => _Notify(intent.id, price.amount),
      );

      final visited = <Object?>[];
      final result = await bus.run(
        const _Import('order-1'),
        ZfaContext.root(),
        handler: (input, _) async {
          visited.add(input.runtimeType);
          return switch (input) {
            _Import(:final id) => Result<Object?, AppFailure>.ok(_Order(id)),
            _CheckPrice(:final id) => Result<Object?, AppFailure>.ok(
              _Price(id, 9.99),
            ),
            _Notify(:final id, :final amount) => Result<Object?, AppFailure>.ok(
              _Sent(id, amount),
            ),
            _ => Result<Object?, AppFailure>.ok(input),
          };
        },
      );

      expect(visited, <Object?>[_Import, _CheckPrice, _Notify]);
      expect(result.valueOrNull!.output, const _Sent('order-1', 9.99));
    });
  });

  group('ZfaReactionBus cycle protection', () {
    test('defaults the cascade guard to 8', () {
      expect(ZfaReactionBus().maxCascadeDepth, 8);
      expect(ZfaReactionBus(maxCascadeDepth: 3).maxCascadeDepth, 3);
    });

    test('halts a self-feeding reaction cycle', () async {
      final bus = ZfaReactionBus();
      // The handler is idempotent: the intent comes back unchanged, so the
      // chain re-enters the state it already occupied. The root carries a
      // deadline so that a mutant which drops the fired-hop bookkeeping (and
      // so defeats both the cycle check and the depth guard at once) ends the
      // chain through the per-hop [ZfaContext.throwIfDone] checkpoint instead
      // of spinning forever; the real path halts on the second firing.
      bus.onSuccess<int, int>((n, out) => n);

      var calls = 0;
      final result = await bus.run(
        0,
        ZfaContext.root(
          clock: _fixedClock,
          deadline: _fixedClock.now.add(const Duration(seconds: 2)),
        ),
        handler: (input, _) async {
          calls++;
          return Result<Object?, AppFailure>.ok(input);
        },
      );

      expect(calls, 2, reason: 'the cycle is detected on the second firing');
      expect(
        _failureOf(result),
        isA<PolicyDeniedFailure>()
            .having((f) => f.code, 'code', 'reaction.cycle')
            .having((f) => f.message, 'message', contains('reaction-0')),
      );
      final report = result.valueOrNull!;
      expect(report.failure, same(_failureOf(result)));
      expect(report.fired, hasLength(2), reason: 'both hops are reported');
      expect(
        report.failedHop,
        isNull,
        reason: 'the guard refused the next hop',
      );
    });

    test('halts a chain that outruns maxCascadeDepth', () async {
      // The single reaction consumes its own output type and feeds a *new*
      // intent, so the graph is cyclic but never re-enters a state; only the
      // depth guard can stop it. The root carries a deadline so that a mutant
      // which disables the depth guard ends the chain through the per-hop
      // [ZfaContext.throwIfDone] checkpoint (a typed timeout) instead of
      // spinning forever and growing the child-token list until the sweep is
      // killed — the real path halts in microseconds, far inside the deadline.
      final bus = ZfaReactionBus(maxCascadeDepth: 1);
      bus.onSuccess<int, int>((n, _) => n + 1);

      var calls = 0;
      final result = await bus.run(
        1,
        ZfaContext.root(
          clock: _fixedClock,
          deadline: _fixedClock.now.add(const Duration(seconds: 2)),
        ),
        handler: (input, _) async {
          calls++;
          return Result<Object?, AppFailure>.ok(input);
        },
      );

      expect(
        calls,
        2,
        reason: 'the guard allows one fired hop; the second is refused',
      );
      expect(
        _failureOf(result),
        isA<PolicyDeniedFailure>().having(
          (f) => f.code,
          'code',
          'reaction.cycleDepth',
        ),
      );
      final report = result.valueOrNull!;
      expect(report.failure, same(_failureOf(result)));
      expect(report.fired, hasLength(2));
    });

    test('rejects a depth guard below one hop', () {
      expect(
        () => ZfaReactionBus(maxCascadeDepth: 0),
        throwsA(
          isA<ArgumentError>().having(
            (e) => e.message,
            'message',
            contains('must allow at least one reaction hop'),
          ),
        ),
        reason: 'a guard of zero would refuse every cascade',
      );
      expect(
        () => ZfaReactionBus(maxCascadeDepth: -1),
        throwsA(
          isA<ArgumentError>().having(
            (e) => e.message,
            'message',
            contains('must allow at least one reaction hop'),
          ),
        ),
        reason: 'a negative guard would silently disable the handler',
      );
    });

    test('a hop that stays within the guard still dispatches', () async {
      final bus = ZfaReactionBus(maxCascadeDepth: 1);
      bus.onSuccess<int, String>((_, _) => 'hop');

      final visited = <Object?>[];
      final result = await bus.run(
        0,
        ZfaContext.root(),
        handler: (input, _) async {
          visited.add(input);
          return Result<Object?, AppFailure>.ok(input is int ? 'out' : input);
        },
      );

      expect(visited, <Object?>[
        0,
        'hop',
      ], reason: 'one hop is allowed at the guard, then the chain ends');
      expect(result.valueOrNull!.output, 'hop');
    });

    test('a terminating recursion is not a cycle', () async {
      // A paging reaction fires for the same reaction many times; each intent
      // is new, so the recursion completes instead of tripping the guard.
      final bus = ZfaReactionBus(maxCascadeDepth: 3);
      bus.onSuccess<int, int>((page, _) => page + 1);

      final result = await bus.run(
        0,
        ZfaContext.root(),
        handler: (page, _) async {
          final current = page! as int;
          if (current >= 3) {
            return Result<Object?, AppFailure>.ok('last:$current');
          }
          return Result<Object?, AppFailure>.ok(page);
        },
      );

      expect(result.valueOrNull!.output, 'last:3');
    });
  });

  // zuraffa_core#155 — a legitimately recursive reaction declares which field
  // makes each attempt distinct, and carries its own hop bound.
  group('ZfaReactionBus retry-style reactions', () {
    test('a retryKey lets a value-equal re-emission recurse to the reaction '
        'depth instead of counting as a cycle', () async {
      final bus = ZfaReactionBus();
      // The intent is re-emitted value-equal every hop — the shape the bus
      // documents as a cycle — while the OUTPUT carries the attempt. The
      // retryKey names that field, so each firing is a distinct attempt.
      final reaction = bus.onSuccess<_RefreshIntent, _RunOutcome>(
        (_, _) => const _RefreshIntent(0),
        reactionId: 'schedule-next-refresh',
        retryKey: (_, output) => output.attempt,
        maxDepth: 3,
      );
      expect(reaction.maxDepth, 3);

      var calls = 0;
      final result = await bus.run(
        const _RefreshIntent(0),
        ZfaContext.root(
          clock: _fixedClock,
          deadline: _fixedClock.now.add(const Duration(seconds: 2)),
        ),
        handler: (_, _) async {
          calls++;
          return Result<Object?, AppFailure>.ok(_RunOutcome(calls - 1));
        },
      );

      expect(
        calls,
        4,
        reason: 'the first dispatch plus three firings of its own maxDepth',
      );
      expect(
        _failureOf(result),
        isA<PolicyDeniedFailure>()
            .having((f) => f.code, 'code', 'reaction.cycleDepth')
            .having(
              (f) => f.message,
              'message',
              allOf(contains('schedule-next-refresh'), contains('3')),
            ),
      );
    });

    test('the same reaction without a retryKey is halted on the second '
        'value-equal firing', () async {
      final bus = ZfaReactionBus();
      bus.onSuccess<_RefreshIntent, _RunOutcome>(
        (_, _) => const _RefreshIntent(0),
        reactionId: 'schedule-next-refresh',
      );

      var calls = 0;
      final result = await bus.run(
        const _RefreshIntent(0),
        ZfaContext.root(
          clock: _fixedClock,
          deadline: _fixedClock.now.add(const Duration(seconds: 2)),
        ),
        handler: (_, _) async {
          calls++;
          return Result<Object?, AppFailure>.ok(_RunOutcome(calls - 1));
        },
      );

      expect(calls, 2, reason: 'the cycle is detected on the second firing');
      expect(
        _failureOf(result),
        isA<PolicyDeniedFailure>().having(
          (f) => f.code,
          'code',
          'reaction.cycle',
        ),
      );
    });

    test('repeating retry keys are still a cycle', () async {
      final bus = ZfaReactionBus();
      bus.onSuccess<_RefreshIntent, _RunOutcome>(
        (_, _) => const _RefreshIntent(0),
        retryKey: (_, output) => output.attempt,
      );

      var calls = 0;
      final result = await bus.run(
        const _RefreshIntent(0),
        ZfaContext.root(
          clock: _fixedClock,
          deadline: _fixedClock.now.add(const Duration(seconds: 2)),
        ),
        handler: (_, _) async {
          calls++;
          // The attempt never advances: the retryKey is the same on every
          // firing, so the bus is right to see a repeat.
          return Result<Object?, AppFailure>.ok(const _RunOutcome(0));
        },
      );

      expect(calls, 2);
      expect(
        _failureOf(result),
        isA<PolicyDeniedFailure>().having(
          (f) => f.code,
          'code',
          'reaction.cycle',
        ),
      );
    });

    test(
      'a reaction depth below the bus bound halts at its own bound',
      () async {
        final bus = ZfaReactionBus(maxCascadeDepth: 8);
        bus.onSuccess<int, int>(
          (n, _) => n + 1,
          reactionId: 'pager',
          maxDepth: 1,
        );

        var calls = 0;
        final result = await bus.run(
          0,
          ZfaContext.root(
            clock: _fixedClock,
            deadline: _fixedClock.now.add(const Duration(seconds: 2)),
          ),
          handler: (input, _) async {
            calls++;
            return Result<Object?, AppFailure>.ok(input);
          },
        );

        expect(
          calls,
          2,
          reason: 'one firing is allowed, the second is refused',
        );
        expect(
          _failureOf(result),
          isA<PolicyDeniedFailure>()
              .having((f) => f.code, 'code', 'reaction.cycleDepth')
              .having((f) => f.message, 'message', contains('pager')),
        );
      },
    );

    test(
      'a reaction depth above the bus bound is still bounded by the chain',
      () async {
        final bus = ZfaReactionBus(maxCascadeDepth: 2);
        bus.onSuccess<int, int>((n, _) => n + 1, maxDepth: 5);

        var calls = 0;
        final result = await bus.run(
          0,
          ZfaContext.root(
            clock: _fixedClock,
            deadline: _fixedClock.now.add(const Duration(seconds: 2)),
          ),
          handler: (input, _) async {
            calls++;
            return Result<Object?, AppFailure>.ok(input);
          },
        );

        expect(calls, 3, reason: 'two chain hops fire, the third is refused');
        expect(
          _failureOf(result),
          isA<PolicyDeniedFailure>()
              .having((f) => f.code, 'code', 'reaction.cycleDepth')
              .having(
                (f) => f.message,
                'message',
                contains('maxCascadeDepth 2'),
              ),
        );
      },
    );

    test('a reaction depth defaults to the bus bound', () async {
      final bus = ZfaReactionBus(maxCascadeDepth: 2);
      final reaction = bus.onSuccess<int, int>((n, _) => n + 1);
      expect(reaction.maxDepth, isNull);
      expect(reaction.retryKey, isNull);
    });

    test('rejects a reaction depth below one hop', () {
      final bus = ZfaReactionBus();
      expect(
        () => bus.onSuccess<int, int>((n, _) => n, maxDepth: 0),
        throwsA(
          isA<ArgumentError>().having(
            (e) => e.message,
            'message',
            contains('must allow at least one reaction hop'),
          ),
        ),
      );
      expect(
        bus.reactions,
        isEmpty,
        reason: 'the failed add registered nothing',
      );
    });
  });

  group('ZfaReactionBus callback normalization', () {
    test('a throwing retryKey answers Err instead of escaping run()', () async {
      final bus = ZfaReactionBus();
      bus.onSuccess<_RefreshIntent, _RunOutcome>(
        (_, _) => const _RefreshIntent(0),
        retryKey: (_, _) => throw StateError('retryKey failed'),
      );

      final result = await bus.run(
        const _RefreshIntent(0),
        ZfaContext.root(
          clock: _fixedClock,
          deadline: _fixedClock.now.add(const Duration(seconds: 2)),
        ),
        handler: (_, _) async =>
            Result<Object?, AppFailure>.ok(const _RunOutcome(0)),
      );

      expect(
        _failureOf(result),
        isA<UnexpectedFailure>().having(
          (f) => f.message,
          'message',
          contains('retryKey failed'),
        ),
      );
    });

    test('a throwing toIntent answers Err instead of escaping run()', () async {
      final bus = ZfaReactionBus();
      bus.onSuccess<int, int>(
        (_, _) => throw AppFailure.policyDenied(
          message: 'toIntent refused',
          code: 'reaction.refused',
        ),
      );

      final result = await bus.run(
        0,
        ZfaContext.root(
          clock: _fixedClock,
          deadline: _fixedClock.now.add(const Duration(seconds: 2)),
        ),
        handler: (input, _) async => Result<Object?, AppFailure>.ok(input),
      );

      expect(
        _failureOf(result),
        isA<PolicyDeniedFailure>().having(
          (f) => f.code,
          'code',
          'reaction.refused',
        ),
      );
    });
  });

  group('ZfaReactionBus context', () {
    test('derives a child context per hop and keeps the trace id', () async {
      final bus = ZfaReactionBus();
      bus.onSuccess<int, int>((_, _) => 1);

      final root = ZfaContext.root();
      final seen = <ZfaContext>[];
      await bus.run(
        0,
        root,
        handler: (input, ctx) async {
          seen.add(ctx);
          return Result<Object?, AppFailure>.ok(input! as int == 0 ? 0 : 'out');
        },
      );

      expect(seen, hasLength(2));
      expect(seen.first, same(root), reason: 'the first hop gets the root');
      expect(seen.last.traceId, root.traceId, reason: 'trace id is preserved');
      expect(seen.last.spanId, isNot(root.spanId), reason: 'fresh span');
      expect(seen.last.metadata['reactionId'], 'reaction-0');
      expect(
        seen.last.cancellation.parent,
        same(root.cancellation),
        reason: 'the child token hangs off the root token',
      );
    });

    test('never dispatches through a cancelled context', () async {
      final bus = ZfaReactionBus();
      bus.onSuccess<int, int>((n, _) => n + 1);

      final root = ZfaContext.root();
      final result = await bus.run(
        0,
        root,
        handler: (input, ctx) async {
          root.cancellation.cancel('stop');
          return Result<Object?, AppFailure>.ok(input);
        },
      );

      expect(
        _failureOf(result),
        isA<CancelledFailure>().having((f) => f.message, 'message', 'stop'),
        reason: 'the cancelled hop unwinds as a typed failure, not a throw',
      );
    });
  });

  group('abort and thrown-failure boundaries', () {
    test(
      'a ZfaContextAbortedException raised inside the onion becomes an Err',
      () async {
        final token = CancellationToken();
        final context = ZfaContext.root(cancellation: token);
        final pipeline = ZfaPipeline<String, String>(
          middlewares: <ZfaMiddleware<String, String>>[_GateOnCancellation()],
        );

        token.cancel('halted');
        final result = await pipeline.run(
          'a',
          context,
          handler: (input, _) async => Result<String, AppFailure>.ok(input),
        );

        expect(
          result,
          isA<Err<String, AppFailure>>().having(
            (e) => e.failure,
            'failure',
            isA<CancelledFailure>().having(
              (f) => f.message,
              'message',
              'halted',
            ),
          ),
          reason: 'the pipeline boundary converts the abort into its failure',
        );
      },
    );

    test(
      'a handler that throws an AppFailure unwinds as that Err on the bus',
      () async {
        final bus = ZfaReactionBus();
        final failure = AppFailure.storage(message: 'disk');
        final result = await bus.run(
          1,
          ZfaContext.root(),
          handler: (_, _) async => throw failure,
        );

        expect(
          _failureOf(result),
          same(failure),
          reason: 'the bus keeps the typed-failures-only contract',
        );
      },
    );

    test(
      'a middleware that throws a non-HTTP Error propagates it as a throw, '
      'not an Err — regression for #2689',
      () async {
        final raw = StateError('raw boom');
        final pipeline = ZfaPipeline<String, String>(
          middlewares: <ZfaMiddleware<String, String>>[_ThrowRaw(raw)],
        );

        await expectLater(
          pipeline.run(
            'a',
            ZfaContext.root(),
            handler: (input, _) async => Result<String, AppFailure>.ok(input),
          ),
          throwsA(same(raw)),
          reason: 'a non-HTTP Error is not converted; it propagates as the '
              'same throw (dev.72 behavior, #2689)',
        );
      },
    );

    test(
      'a handler that throws a non-HTTP Error propagates it as a throw, '
      'not an Err — regression for #2689',
      () async {
        final raw = StateError('raw handler boom');
        final pipeline = ZfaPipeline<String, String>(
          middlewares: <ZfaMiddleware<String, String>>[
            _Tracer('outer', <String>[]),
          ],
        );

        await expectLater(
          pipeline.run(
            'a',
            ZfaContext.root(),
            handler: (input, _) async => throw raw,
          ),
          throwsA(same(raw)),
          reason: 'the pipeline boundary lets through what the innermost layer '
              'throws when it is an Error (#2689)',
        );
      },
    );

    test(
      'a handler that throws any non-HTTP Error propagates it, not just '
      'StateError — regression for #2689',
      () async {
        final raw = _Boom('custom transport bug');
        final pipeline = ZfaPipeline<String, String>(
          middlewares: const <ZfaMiddleware<String, String>>[],
        );

        await expectLater(
          pipeline.run(
            'a',
            ZfaContext.root(),
            handler: (input, _) async => throw raw,
          ),
          throwsA(same(raw)),
          reason: 'the terminal catch lets every non-HTTP Error through, not '
              'only one concrete type (#2689)',
        );
      },
    );

    test(
      'an Exception from the handler is still converted to Err(AppFailure), '
      'so the typed-failures-only contract survives for Exceptions — '
      'regression for #2689',
      () async {
        final pipeline = ZfaPipeline<String, String>(
          middlewares: const <ZfaMiddleware<String, String>>[],
        );

        final result = await pipeline.run(
          'a',
          ZfaContext.root(),
          handler: (input, _) async => throw FormatException('bad input'),
        );

        expect(
          result,
          isA<Err<String, AppFailure>>(),
          reason: 'Exceptions are still converted; only non-HTTP Errors '
              'propagate (#2689)',
        );
        expect(result.errorOrNull, isA<UnexpectedFailure>());
      },
    );
  });
}

/// A middleware that honours the context's cancellation before doing work,
/// the way every generated use case does.
final class _GateOnCancellation implements ZfaMiddleware<String, String> {
  @override
  Future<Result<String, AppFailure>> intercept(
    String input,
    ZfaContext ctx,
    ZfaNext<String, String> next,
  ) async {
    ctx.throwIfCancelled();
    return next(input, ctx);
  }
}

/// Throws a raw (non-typed) exception the way an unwary middleware might.
final class _ThrowRaw implements ZfaMiddleware<String, String> {
  _ThrowRaw(this.error);

  final Object error;

  @override
  Future<Result<String, AppFailure>> intercept(
    String input,
    ZfaContext ctx,
    ZfaNext<String, String> next,
  ) async {
    throw error;
  }
}

/// A refresh/retry intent that is value-equal on every firing — the shape a
/// poll-until-ready reaction re-emits.
final class _RefreshIntent {
  const _RefreshIntent(this.attempt);

  final int attempt;

  @override
  bool operator ==(Object other) =>
      other is _RefreshIntent && other.attempt == attempt;

  @override
  int get hashCode => attempt.hashCode;
}

/// The attempt a refresh hop observed; a `retryKey` reads [attempt].
final class _RunOutcome {
  const _RunOutcome(this.attempt);

  final int attempt;
}

/// A non-HTTP [Error] that is not a [StateError] — proves the terminal catch
/// lets every Error through, not just one concrete type (#2689).
final class _Boom extends Error {
  _Boom(this.message);

  final String message;

  @override
  String toString() => '_Boom($message)';
}
