import 'package:test/test.dart';
import 'package:zuraffa_core/durable.dart';

// Regression tests for issue #647:
//
// 1. `retryDelay` multiplied `retryBackoff * attemptCount` BEFORE comparing
//    against `maxRetryDelay`. A persisted attempt count large enough to
//    overflow the 64-bit microsecond product wrapped negative on the VM (or
//    past 2^53 on dart2js), so a queue that kept failing was scheduled to
//    retry after a *negative* delay — a tight loop — instead of at the cap.
// 2. There was no exponential schedule; only linear backoff existed.
//
// Both are pinned here before the implementation lands: red on the unfixed
// tree, green once the fix is in.

void main() {
  group('ZfaSyncDrainPolicy.retryDelay overflow saturation (#647)', () {
    test('a huge persisted attempt count saturates at maxRetryDelay instead '
        'of wrapping negative', () {
      // 10s * 2^51 overflows the 64-bit microsecond product on the VM and
      // passes 2^53 on dart2js; the wrapped value is negative, so the old
      // code returned a negative delay — a tight retry loop instead of a
      // minute. (The brief's exact 1<<50 also overflows but wraps positive
      // on the VM, so it cannot red; 1<<51 reproduces deterministically.)
      const policy = ZfaSyncDrainPolicy.interval(
        Duration(seconds: 1),
        retryBackoff: Duration(seconds: 10),
        maxRetryDelay: Duration(minutes: 1),
      );
      expect(policy.retryDelay(1 << 51), const Duration(minutes: 1));
      expect(policy.retryDelay(1 << 50), const Duration(minutes: 1));
    });

    test('an uncapped schedule saturates at _maxSafeMicros instead of '
        'overflowing', () {
      // 1h * 2^40 overflows int64 many times over. The fixed schedule stops
      // at 2^53 - 1 microseconds, the largest value exact on both VM and
      // dart2js — the same bound the brief fixes as the uncapped cap.
      const policy = ZfaSyncDrainPolicy.interval(
        Duration(seconds: 1),
        retryBackoff: Duration(hours: 1),
      );
      expect(
        policy.retryDelay(1 << 40),
        const Duration(microseconds: 9007199254740991),
      );
    });
  });

  group('negative controls: existing linear behavior intact (#647)', () {
    test('a non-positive attempt waits nothing', () {
      const policy = ZfaSyncDrainPolicy.interval(
        Duration(seconds: 1),
        retryBackoff: Duration(seconds: 10),
        maxRetryDelay: Duration(minutes: 1),
      );
      expect(policy.retryDelay(0), Duration.zero);
      expect(policy.retryDelay(-5), Duration.zero);
    });

    test('a zero backoff waits nothing, capped or not', () {
      const capped = ZfaSyncDrainPolicy.interval(
        Duration(seconds: 1),
        retryBackoff: Duration.zero,
        maxRetryDelay: Duration(minutes: 1),
      );
      const uncapped = ZfaSyncDrainPolicy.interval(
        Duration(seconds: 1),
        retryBackoff: Duration.zero,
      );
      expect(capped.retryDelay(1), Duration.zero);
      expect(capped.retryDelay(100000), Duration.zero);
      expect(uncapped.retryDelay(100000), Duration.zero);
    });

    test('linear at the exact cap and one attempt past it', () {
      // 5 * 2s == 10s == cap exactly (not greater, so the linear value
      // survives), and 6 * 2s == 12s is capped. Both answers are unchanged
      // by the fix for counts that do not overflow.
      const policy = ZfaSyncDrainPolicy.interval(
        Duration(seconds: 1),
        retryBackoff: Duration(seconds: 2),
        maxRetryDelay: Duration(seconds: 10),
      );
      expect(policy.retryDelay(1), const Duration(seconds: 2));
      expect(policy.retryDelay(4), const Duration(seconds: 8));
      expect(policy.retryDelay(5), const Duration(seconds: 10));
      expect(policy.retryDelay(6), const Duration(seconds: 10));
    });

    test(
      'manual / onEnqueue / interval value equality and toString intact',
      () {
        expect(ZfaSyncDrainPolicy.manual(), ZfaSyncDrainPolicy.manual());
        expect(
          ZfaSyncDrainPolicy.manual().hashCode,
          ZfaSyncDrainPolicy.manual().hashCode,
        );
        expect(ZfaSyncDrainPolicy.manual().toString(), contains('manual'));
        expect(
          ZfaSyncDrainPolicy.onEnqueue().toString(),
          contains('onEnqueue'),
        );

        const a = ZfaSyncDrainPolicy.interval(
          Duration(seconds: 5),
          retryBackoff: Duration(seconds: 2),
        );
        const b = ZfaSyncDrainPolicy.interval(
          Duration(seconds: 5),
          retryBackoff: Duration(seconds: 2),
        );
        expect(a, b);
        expect(a.hashCode, b.hashCode);
        expect(a.toString(), contains('interval: 0:00:05.000000'));
        expect(a.toString(), isNot(contains('exponential')));
      },
    );
  });

  group('ZfaSyncDrainPolicy.exponential (#647)', () {
    test('doubles the backoff and caps at maxRetryDelay, even at 10000', () {
      const policy = ZfaSyncDrainPolicy.exponential(
        Duration(seconds: 1),
        retryBackoff: Duration(seconds: 1),
        maxRetryDelay: Duration(minutes: 1),
      );
      expect(policy.retryDelay(1), const Duration(seconds: 1));
      expect(policy.retryDelay(2), const Duration(seconds: 2));
      expect(policy.retryDelay(3), const Duration(seconds: 4));
      expect(policy.retryDelay(4), const Duration(seconds: 8));
      expect(policy.retryDelay(5), const Duration(seconds: 16));
      expect(policy.retryDelay(6), const Duration(seconds: 32));
      expect(policy.retryDelay(7), const Duration(minutes: 1)); // 64s capped
      expect(
        policy.retryDelay(10000),
        const Duration(minutes: 1),
      ); // capped, no overflow
    });

    test('an uncapped exponential schedule saturates without overflow', () {
      // 2^9999 is far past int64; the loop must stop at _maxSafeMicros and
      // never build the intermediate product.
      const policy = ZfaSyncDrainPolicy.exponential(
        Duration(seconds: 1),
        retryBackoff: Duration(seconds: 1),
      );
      expect(
        policy.retryDelay(10000),
        const Duration(microseconds: 9007199254740991),
      );
    });

    test('a zero backoff waits nothing', () {
      const policy = ZfaSyncDrainPolicy.exponential(
        Duration(seconds: 1),
        retryBackoff: Duration.zero,
        maxRetryDelay: Duration(minutes: 1),
      );
      expect(policy.retryDelay(1), Duration.zero);
      expect(policy.retryDelay(10000), Duration.zero);
    });
  });
}
