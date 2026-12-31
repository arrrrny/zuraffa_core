import 'dart:async';

import 'package:test/test.dart';
import 'package:zuraffa_core/runtime.dart';

void main() {
  group('ZfaPool configuration', () {
    test('rejects a capacity below one at construction', () {
      // Construction-time misuse is the pool's single allowlisted throw: a
      // pool that cannot admit one resource is a wiring mistake, not a
      // runtime condition, and no `Future` is involved (zuraffa_core#155).
      expect(
        () => ZfaPool(0),
        throwsA(
          isA<ArgumentError>().having(
            (e) => e.message,
            'message',
            contains('must be >= 1'),
          ),
        ),
      );
      expect(() => ZfaPool(-3), throwsA(isA<ArgumentError>()));
    });

    test('the rejection names the argument and the offending capacity', () {
      try {
        ZfaPool(0);
        fail('expected an ArgumentError');
      } on ArgumentError catch (error) {
        expect(error.invalidValue, 0);
        expect(error.name, 'maxAllocated');
      }
    });

    test('accepts a capacity of one', () {
      final pool = ZfaPool(1);
      expect(pool.stats.maxAllocated, 1);
      expect(pool.isClosed, isFalse);
    });
  });

  group('ZfaPoolStats', () {
    test('compares by value and renders a stable summary', () {
      const a = ZfaPoolStats.fromTrusted(
        allocated: 1,
        available: 1,
        queued: 2,
        maxAllocated: 2,
      );
      const b = ZfaPoolStats.fromTrusted(
        allocated: 1,
        available: 1,
        queued: 2,
        maxAllocated: 2,
      );
      expect(a, b);
      expect(a.hashCode, b.hashCode);
      // The counter order is only observable against an explicitly built
      // combination: `Object.hash` is order-sensitive, so a permuted argument
      // list changes this value while an equality assertion moves both sides.
      // Four DISTINCT counters — with duplicates, two permutations of the
      // argument list can collide and the pin would prove nothing.
      const distinct = ZfaPoolStats.fromTrusted(
        allocated: 1,
        available: 3,
        queued: 5,
        maxAllocated: 7,
      );
      expect(distinct.hashCode, Object.hash(1, 3, 5, 7));
      expect(a.toString(), contains('ZfaPoolStats('));
    });

    test('differs when any single counter differs', () {
      const base = ZfaPoolStats.fromTrusted(
        allocated: 1,
        available: 1,
        queued: 0,
        maxAllocated: 2,
      );
      expect(
        base,
        isNot(
          const ZfaPoolStats.fromTrusted(
            allocated: 9,
            available: 1,
            queued: 0,
            maxAllocated: 2,
          ),
        ),
      );
      expect(
        base,
        isNot(
          const ZfaPoolStats.fromTrusted(
            allocated: 1,
            available: 9,
            queued: 0,
            maxAllocated: 2,
          ),
        ),
      );
      expect(
        base,
        isNot(
          const ZfaPoolStats.fromTrusted(
            allocated: 1,
            available: 1,
            queued: 9,
            maxAllocated: 2,
          ),
        ),
      );
      expect(
        base,
        isNot(
          const ZfaPoolStats.fromTrusted(
            allocated: 1,
            available: 1,
            queued: 0,
            maxAllocated: 9,
          ),
        ),
      );
      expect(base, isNot(9));
    });
  });

  group('ZfaPool admission', () {
    test('admits up to the bound and never over-admits', () async {
      final pool = ZfaPool(2);
      var peak = 0;
      var active = 0;

      final first = pool.withResource<int>(() async {
        active++;
        peak = active > peak ? active : peak;
        await Future<void>.delayed(const Duration(milliseconds: 20));
        active--;
        return 1;
      });
      final second = pool.withResource<int>(() async {
        active++;
        peak = active > peak ? active : peak;
        await Future<void>.delayed(const Duration(milliseconds: 20));
        active--;
        return 2;
      });
      final third = pool.withResource<int>(() async {
        active++;
        peak = active > peak ? active : peak;
        await Future<void>.delayed(const Duration(milliseconds: 5));
        active--;
        return 3;
      });

      // Mid-flight: both slots are held and the third call is queued, so the
      // `available == maxAllocated - allocated` invariant holds under load,
      // not just at rest.
      expect(
        pool.stats,
        const ZfaPoolStats.fromTrusted(
          allocated: 2,
          available: 0,
          queued: 1,
          maxAllocated: 2,
        ),
      );
      final results = await Future.wait<Result<int, AppFailure>>([
        first,
        second,
        third,
      ]);
      expect(results.map((result) => result.valueOrNull), <int>[
        1,
        2,
        3,
      ], reason: 'results keep input order');
      expect(results.every((result) => result.isOk), isTrue);
      expect(peak, 2);
      expect(
        pool.stats,
        const ZfaPoolStats.fromTrusted(
          allocated: 0,
          available: 2,
          queued: 0,
          maxAllocated: 2,
        ),
      );
      await pool.close();
    });

    test('admits waiters in FIFO order', () async {
      final pool = ZfaPool(1);
      final order = <String>[];
      final gate = Completer<void>();

      final holder = pool.withResource<void>(() => gate.future);
      await Future<void>.delayed(Duration.zero);

      final a = pool.withResource<void>(() async {
        order.add('A');
      });
      final b = pool.withResource<void>(() async {
        order.add('B');
      });
      final c = pool.withResource<void>(() async {
        order.add('C');
      });

      gate.complete();
      await Future.wait<Result<void, AppFailure>>([holder, a, b, c]);
      expect(order, <String>['A', 'B', 'C']);
      await pool.close();
    });

    test('releases the slot when the callback throws synchronously', () async {
      final pool = ZfaPool(2);
      final result = await pool.withResource<void>(
        () => throw StateError('sync'),
      );
      expect(
        result.errorOrNull,
        isA<UnexpectedFailure>().having(
          (f) => f.message,
          'message',
          contains('sync'),
        ),
      );
      expect(
        pool.stats,
        const ZfaPoolStats.fromTrusted(
          allocated: 0,
          available: 2,
          queued: 0,
          maxAllocated: 2,
        ),
      );
      await pool.close();
    });

    test('releases the slot when the callback throws asynchronously', () async {
      final pool = ZfaPool(2);
      final result = await pool.withResource<void>(
        () async => throw StateError('async'),
      );
      expect(result.isErr, isTrue);
      expect(
        pool.stats,
        const ZfaPoolStats.fromTrusted(
          allocated: 0,
          available: 2,
          queued: 0,
          maxAllocated: 2,
        ),
      );
      await pool.close();
    });

    test('a callback failure keeps the typed failure it threw', () async {
      final pool = ZfaPool(1);
      final failure = AppFailure.notFound(message: 'missing');
      final result = await pool.withResource<int>(() => throw failure);
      expect(result.errorOrNull, same(failure));
      await pool.close();
    });
  });

  group('ZfaPool.withResources', () {
    test(
      'returns results in input order regardless of completion order',
      () async {
        final pool = ZfaPool(2);
        Future<int> delayed(int value, int ms) async {
          await Future<void>.delayed(Duration(milliseconds: ms));
          return value;
        }

        final results = await pool.withResources<int>([
          () => delayed(1, 30),
          () => delayed(2, 10),
          () => delayed(3, 1),
        ]);
        expect(results.valueOrNull, <int>[1, 2, 3]);
        expect(results.isOk, isTrue);
        await pool.close();
      },
    );

    test('completes with an empty list for an empty iterable', () async {
      final pool = ZfaPool(2);
      final results = await pool.withResources<int>(const []);
      expect(results.valueOrNull, <int>[]);
      await pool.close();
    });

    test('answers the first callback failure instead of throwing', () async {
      final pool = ZfaPool(2);
      final results = await pool.withResources<int>([
        () async => 1,
        () async => throw StateError('boom'),
      ]);
      expect(
        results.errorOrNull,
        isA<UnexpectedFailure>().having(
          (f) => f.message,
          'message',
          contains('boom'),
        ),
      );
      await pool.close();
    });

    test('answers the closed failure when the pool already closed', () async {
      final pool = ZfaPool(2);
      await pool.close();
      final results = await pool.withResources<int>([() async => 1]);
      expect(results.errorOrNull, isA<PolicyDeniedFailure>());
      expect(results.errorOrNull?.code, 'pool.closed');
    });
  });

  group('ZfaPool.close', () {
    test('refuses new work once closed with a typed failure', () async {
      final pool = ZfaPool(1);
      await pool.close();
      expect(pool.isClosed, isTrue);
      final result = await pool.withResource<void>(() async {});
      expect(
        result.errorOrNull,
        isA<PolicyDeniedFailure>()
            .having((f) => f.code, 'code', 'pool.closed')
            .having((f) => f.message, 'message', contains('closed')),
      );
    });

    test('a closed pool never runs the callback', () async {
      final pool = ZfaPool(1);
      await pool.close();
      var ran = false;

      final result = await pool.withResource<int>(() {
        ran = true;
        return 1;
      });

      expect(ran, isFalse);
      expect(result.isErr, isTrue);
    });

    test('never throws out of a Future-returning method', () async {
      final pool = ZfaPool(1);
      await pool.close();
      // A consumer written against `Result` must not need a try/catch around
      // the pool: every `Future` it returns completes (zuraffa_core#155).
      await expectLater(pool.withResource<int>(() => 1), completes);
      await expectLater(pool.withResources<int>([() => 1]), completes);
      await expectLater(pool.close(), completes);
    });

    test('waits for in-flight work to drain before completing', () async {
      final pool = ZfaPool(1);
      final gate = Completer<void>();
      var finished = false;

      final work = pool.withResource<void>(() async {
        await gate.future;
        finished = true;
      });
      final closing = pool.close();
      expect(finished, isFalse);

      // `close` waits for the in-flight slot to be RELEASED, not merely for the
      // queue to be empty: a single held slot with nothing queued is still
      // outstanding work, so the completion must not fire yet.
      var closedEarly = false;
      unawaited(closing.then((_) => closedEarly = true));
      await Future<void>.delayed(Duration.zero);
      expect(
        closedEarly,
        isFalse,
        reason: 'close completed while a slot was still held',
      );

      gate.complete();
      await work;
      await closing;
      expect(finished, isTrue);
      expect(closedEarly, isTrue);
      expect(
        pool.stats,
        const ZfaPoolStats.fromTrusted(
          allocated: 0,
          available: 1,
          queued: 0,
          maxAllocated: 1,
        ),
      );
    });

    test('close drains queued waiters via handoff', () async {
      final pool = ZfaPool(1);
      final gate = Completer<void>();
      final events = <String>[];

      final holder = pool.withResource<void>(() => gate.future);
      await Future<void>.delayed(Duration.zero);

      final a = pool.withResource<void>(() async {
        events.add('A');
      });
      final b = pool.withResource<void>(() async {
        events.add('B');
      });
      final closing = pool.close();
      // Recorded as it completes, so the list pins the ORDER: a close that
      // completes during the handoff (before the queued waiters drain) lands
      // 'close' ahead of them, while the correct kernel completes it only after
      // the last release empties the queue.
      unawaited(closing.then((_) => events.add('close')));

      gate.complete();
      await Future.wait<Result<void, AppFailure>>([holder, a, b]);
      await closing;
      expect(events, <String>['A', 'B', 'close']);
      expect(
        pool.stats,
        const ZfaPoolStats.fromTrusted(
          allocated: 0,
          available: 1,
          queued: 0,
          maxAllocated: 1,
        ),
      );
    });

    test('is idempotent and returns the same completion future', () async {
      final pool = ZfaPool(1);
      final first = pool.close();
      final second = pool.close();
      expect(second, same(first));
      await first;
    });
  });

  group('ZfaPool cancellation and saturation', () {
    test('refuses a third waiter once the queue reaches maxQueued', () async {
      final pool = ZfaPool(1, maxQueued: 1);
      final gate = Completer<void>();
      final holder = pool.withResource<void>(() => gate.future);
      await Future<void>.delayed(Duration.zero);

      final second = pool.withResource<void>(() async {});
      await Future<void>.delayed(Duration.zero);
      expect(pool.stats.queued, 1, reason: 'the second waiter is queued');

      var thirdRan = false;
      final thirdResultFuture = pool.withResource<int>(() {
        thirdRan = true;
        return 3;
      });
      await Future<void>.delayed(Duration.zero);
      expect(
        pool.stats.queued,
        1,
        reason: 'the third is refused, not queued behind the second',
      );

      // Release the holder and drain before asserting on the third so a
      // scaffold missing the bound fails on an assertion, not a timeout: the
      // correct implementation refuses the third (Err saturated, never ran).
      gate.complete();
      await Future.wait<Result<void, AppFailure>>([holder, second]);
      final thirdResult = await thirdResultFuture;
      expect(thirdResult.isErr, isTrue);
      expect(thirdResult.errorOrNull, isA<PolicyDeniedFailure>());
      expect(thirdResult.errorOrNull?.code, 'pool.saturated');
      expect(
        thirdRan,
        isFalse,
        reason: 'a saturated waiter must not run its callback',
      );
      await pool.close();
    });

    test(
      'a queued waiter cancelled before admission leaves no slot behind',
      () async {
        final pool = ZfaPool(1);
        final gate = Completer<void>();
        final holder = pool.withResource<void>(() => gate.future);
        await Future<void>.delayed(Duration.zero);

        final token = CancellationToken();
        final queued = pool.withResource<void>(
          () async {},
          cancellationToken: token,
        );
        await Future<void>.delayed(Duration.zero);
        expect(pool.stats.queued, 1);

        token.cancel('test');
        // A scaffold without cancellation still shows the waiter queued here,
        // so this fails on an assertion rather than hanging on the result.
        expect(
          pool.stats.queued,
          0,
          reason: 'the cancelled waiter left the queue',
        );

        gate.complete();
        await holder;
        final result = await queued;
        expect(result.isErr, isTrue);
        expect(result.errorOrNull, isA<CancelledFailure>());
        expect(
          pool.stats.allocated,
          0,
          reason: 'no slot leaked to the dead waiter',
        );
        await pool.close();
      },
    );

    test(
      'cancelling after a queued waiter is admitted does not abort it',
      () async {
        final pool = ZfaPool(1);
        final holderGate = Completer<void>();
        final holder = pool.withResource<void>(() => holderGate.future);
        await Future<void>.delayed(Duration.zero);

        final admissionGate = Completer<void>();
        final started = Completer<void>();
        final token = CancellationToken();
        final running = pool.withResource<int>(() async {
          started.complete();
          await admissionGate.future;
          return 7;
        }, cancellationToken: token);
        await Future<void>.delayed(Duration.zero);
        expect(
          pool.stats.queued,
          1,
          reason: 'the waiter is queued behind the holder',
        );

        holderGate.complete(); // hand the slot over: the waiter is admitted
        await started
            .future; // deterministically running (admitted, holding a slot)
        expect(pool.stats.queued, 0);
        expect(pool.stats.allocated, 1);
        await holder; // the holder finished and released its slot

        token.cancel('too late'); // cancel while it is admitted and running

        admissionGate.complete();
        final result = await running;
        expect(result.isOk, isTrue);
        expect(
          result.valueOrNull,
          7,
          reason: 'a running callback is never aborted by its token',
        );
        expect(pool.stats.allocated, 0);
        await pool.close();
      },
    );

    test(
      'maxQueued 0 refuses every waiter and a negative maxQueued throws',
      () async {
        final full = ZfaPool(1, maxQueued: 0);
        final gate = Completer<void>();
        final holder = full.withResource<void>(() => gate.future);
        await Future<void>.delayed(Duration.zero);

        var ran = false;
        final waiterResult = full.withResource<int>(() {
          ran = true;
          return 1;
        });
        // Release the holder and collect the result: the correct implementation
        // refuses the waiter (Err saturated, never ran); a scaffold missing the
        // bound runs it and fails the assertion below cleanly.
        gate.complete();
        await holder;
        final result = await waiterResult;
        expect(result.isErr, isTrue);
        expect(result.errorOrNull?.code, 'pool.saturated');
        expect(ran, isFalse, reason: 'a maxQueued 0 waiter must not run');

        expect(() => ZfaPool(1, maxQueued: -1), throwsA(isA<ArgumentError>()));
        await full.close();
      },
    );

    test(
      'a token cancelled before admission is refused without running',
      () async {
        final pool = ZfaPool(2);
        final token = CancellationToken()..cancel('pre');
        var ran = false;
        final result = await pool.withResource<int>(() {
          ran = true;
          return 1;
        }, cancellationToken: token);
        expect(result.isErr, isTrue);
        expect(result.errorOrNull, isA<CancelledFailure>());
        expect(ran, isFalse, reason: 'a pre-cancelled token must not run');
        expect(pool.stats.allocated, 0);
        expect(pool.stats.queued, 0);
        await pool.close();
      },
    );

    test('a callback throwing ctx.throwIfCancelled() answers the exact abort '
        'failure, not UnexpectedFailure', () async {
      final pool = ZfaPool(1);
      final cancellation = CancellationToken();
      final context = ZfaContext.root(cancellation: cancellation);

      final result = await pool.withResource<int>(() {
        cancellation.cancel('stop');
        context.throwIfCancelled(); // throws ZfaContextAbortedException
        return 1;
      });

      expect(result.isErr, isTrue);
      expect(result.errorOrNull, isA<CancelledFailure>());
      expect(result.errorOrNull!.message, 'stop');
      expect(
        result.errorOrNull,
        isNot(isA<UnexpectedFailure>()),
        reason:
            'an abort must not be misclassified as a non-retryable '
            'UnexpectedFailure (issue #660)',
      );
      expect(pool.stats.allocated, 0, reason: 'the slot is still released');
      await pool.close();
    });
  });
}
