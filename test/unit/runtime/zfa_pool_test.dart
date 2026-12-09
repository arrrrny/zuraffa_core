import 'dart:async';

import 'package:test/test.dart';
import 'package:zuraffa_core/runtime.dart';

void main() {
  group('ZfaPool configuration', () {
    test('rejects a capacity below one with a typed configuration failure', () {
      expect(() => ZfaPool(0), throwsA(isA<ZfaPoolConfigurationFailure>()));
      expect(() => ZfaPool(-3), throwsA(isA<ZfaPoolConfigurationFailure>()));
    });

    test('a configuration failure carries the offending capacity', () {
      try {
        ZfaPool(0);
        fail('expected ZfaPoolConfigurationFailure');
      } on ZfaPoolConfigurationFailure catch (failure) {
        expect(failure.maxAllocated, 0);
        expect(failure.message, contains('>= 1'));
      }
    });

    test('the typed failures render a runtime-type prefixed message', () {
      expect(
        const ZfaPoolClosedFailure().toString(),
        'ZfaPoolClosedFailure: Cannot acquire a resource from a closed ZfaPool.',
      );
      expect(
        const ZfaPoolConfigurationFailure(7).toString(),
        contains('ZfaPoolConfigurationFailure:'),
      );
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
      expect(await Future.wait<int>([first, second, third]), <int>[1, 2, 3]);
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
      await Future.wait<void>([holder, a, b, c]);
      expect(order, <String>['A', 'B', 'C']);
      await pool.close();
    });

    test('releases the slot when the callback throws synchronously', () async {
      final pool = ZfaPool(2);
      await expectLater(
        pool.withResource<void>(() => throw StateError('sync')),
        throwsA(isA<StateError>()),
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
      await expectLater(
        pool.withResource<void>(() async => throw StateError('async')),
        throwsA(isA<StateError>()),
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
        expect(results, <int>[1, 2, 3]);
        await pool.close();
      },
    );

    test('completes with an empty list for an empty iterable', () async {
      final pool = ZfaPool(2);
      final results = await pool.withResources<int>(const []);
      expect(results, <int>[]);
      await pool.close();
    });

    test('fails when any callback errors', () async {
      final pool = ZfaPool(2);
      await expectLater(
        pool.withResources<int>([
          () async => 1,
          () async => throw StateError('boom'),
        ]),
        throwsA(isA<StateError>()),
      );
      await pool.close();
    });
  });

  group('ZfaPool.close', () {
    test('refuses new work once closed with a typed failure', () async {
      final pool = ZfaPool(1);
      await pool.close();
      expect(pool.isClosed, isTrue);
      await expectLater(
        pool.withResource<void>(() async {}),
        throwsA(isA<ZfaPoolClosedFailure>()),
      );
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
      await Future.wait<void>([holder, a, b]);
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
}
