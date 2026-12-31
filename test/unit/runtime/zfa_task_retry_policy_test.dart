import 'package:test/test.dart';
import 'package:zuraffa_core/runtime.dart';

void main() {
  group('ZfaTaskRetryPolicy', () {
    test('noRetry allows exactly one attempt and never waits', () {
      const policy = ZfaTaskRetryPolicy.noRetry();
      expect(policy.maxAttempts, 1);
      expect(policy.delayFor(attempt: 1, taskId: 't'), Duration.zero);
      expect(policy.delayFor(attempt: 3, taskId: 't'), Duration.zero);
    });

    test('linear backoff grows with the attempt and caps at maxDelay', () {
      final policy = ZfaTaskRetryPolicy.linear(
        retryBackoff: const Duration(seconds: 2),
        maxRetryDelay: const Duration(seconds: 5),
      );
      expect(
        policy.delayFor(attempt: 1, taskId: 't'),
        const Duration(seconds: 2),
      );
      expect(
        policy.delayFor(attempt: 2, taskId: 't'),
        const Duration(seconds: 4),
      );
      // 3 * 2s would be 6s: the cap is what answers, not the multiplication.
      expect(
        policy.delayFor(attempt: 3, taskId: 't'),
        const Duration(seconds: 5),
      );
    });

    test('uncapped linear backoff keeps growing', () {
      final policy = ZfaTaskRetryPolicy.linear(
        retryBackoff: const Duration(seconds: 2),
      );
      expect(
        policy.delayFor(attempt: 4, taskId: 't'),
        const Duration(seconds: 8),
      );
    });

    test('a non-positive attempt waits nothing', () {
      final policy = ZfaTaskRetryPolicy.linear(
        retryBackoff: const Duration(seconds: 2),
      );
      expect(policy.delayFor(attempt: 0, taskId: 't'), Duration.zero);
      expect(policy.delayFor(attempt: -3, taskId: 't'), Duration.zero);
    });

    test('a custom backoff function is the schedule', () {
      final policy = ZfaTaskRetryPolicy(
        maxAttempts: 5,
        backoff: (attempt) => Duration(milliseconds: attempt * attempt * 10),
      );
      expect(
        policy.delayFor(attempt: 3, taskId: 't'),
        const Duration(milliseconds: 90),
      );
    });

    test('a cap bounds a custom backoff too', () {
      final policy = ZfaTaskRetryPolicy(
        maxAttempts: 5,
        backoff: (attempt) => Duration(seconds: attempt * 10),
        maxDelay: const Duration(seconds: 15),
      );
      expect(
        policy.delayFor(attempt: 1, taskId: 't'),
        const Duration(seconds: 10),
      );
      expect(
        policy.delayFor(attempt: 2, taskId: 't'),
        const Duration(seconds: 15),
      );
    });

    test('a cap at or above the delay does not shorten it', () {
      final policy = ZfaTaskRetryPolicy(
        maxAttempts: 5,
        backoff: (_) => const Duration(seconds: 10),
        maxDelay: const Duration(seconds: 10),
      );
      expect(
        policy.delayFor(attempt: 1, taskId: 't'),
        const Duration(seconds: 10),
      );
    });

    test(
      'jitter is deterministic per (taskId, attempt) and bounded by its ratio',
      () {
        final policy = ZfaTaskRetryPolicy(
          maxAttempts: 3,
          backoff: (_) => const Duration(seconds: 10),
          jitter: 0.5,
        );
        final first = policy.delayFor(attempt: 1, taskId: 'task-a');
        expect(policy.delayFor(attempt: 1, taskId: 'task-a'), first);
        expect(
          first,
          greaterThanOrEqualTo(const Duration(seconds: 5)),
          reason: 'jitter never pulls the delay below base * (1 - jitter)',
        );
        expect(
          first,
          lessThanOrEqualTo(const Duration(seconds: 15)),
          reason: 'jitter never pushes the delay above base * (1 + jitter)',
        );
        // The attempt and the taskId both feed the derivation.
        expect(policy.delayFor(attempt: 2, taskId: 'task-a'), isNot(first));
        expect(policy.delayFor(attempt: 1, taskId: 'task-b'), isNot(first));
      },
    );

    test('the jitter seed is pinned: identical on the VM and on the web', () {
      // A golden value, not a range. The seed arithmetic must stay inside
      // dart2js's exact-integer range: `task-b`'s seed has the top bit set,
      // the case a plain `hash * prime` rounds on the web. Measured under
      // node 22 against dart2js: both samples answer the same seed there as
      // on the VM, so a change that breaks the cross-platform claim fails
      // here instead of drifting silently.
      final policy = ZfaTaskRetryPolicy(
        maxAttempts: 3,
        backoff: (_) => const Duration(seconds: 10),
        jitter: 0.5,
      );
      expect(
        policy.delayFor(attempt: 1, taskId: 'task-a'),
        const Duration(microseconds: 5906248),
      );
      expect(
        policy.delayFor(attempt: 1, taskId: 'task-b'),
        const Duration(microseconds: 12780488),
      );
    });

    test('a zero base delay is never jittered into a wait', () {
      final policy = ZfaTaskRetryPolicy(
        maxAttempts: 3,
        backoff: (_) => Duration.zero,
        jitter: 0.5,
      );
      expect(policy.delayFor(attempt: 1, taskId: 't'), Duration.zero);
    });

    test('zero jitter leaves the backoff exactly as scheduled', () {
      final policy = ZfaTaskRetryPolicy(
        maxAttempts: 3,
        backoff: (_) => const Duration(seconds: 7),
        jitter: 0,
      );
      expect(
        policy.delayFor(attempt: 2, taskId: 'anything'),
        const Duration(seconds: 7),
      );
    });

    test('zero jitter is exact where a double is not', () {
      // 2^53 + 1 microseconds is the first duration a double cannot hold:
      // routing it through `x * 1.0` rounds it down. Zero jitter must be a
      // no-op on the scheduled duration, never a round trip through a double.
      const scheduled = Duration(microseconds: 9007199254740993);
      final policy = ZfaTaskRetryPolicy(
        maxAttempts: 3,
        backoff: (_) => scheduled,
        jitter: 0,
      );
      expect(policy.delayFor(attempt: 1, taskId: 't'), scheduled);
    });

    group('a Retry-After hint', () {
      test('wins over a shorter scheduled backoff', () {
        final policy = ZfaTaskRetryPolicy.linear(
          retryBackoff: const Duration(seconds: 2),
        );
        expect(
          policy.delayFor(
            attempt: 1,
            taskId: 't',
            retryAfter: const Duration(minutes: 10),
          ),
          const Duration(minutes: 10),
        );
      });

      test('never shortens a longer scheduled backoff', () {
        final policy = ZfaTaskRetryPolicy.linear(
          retryBackoff: const Duration(seconds: 2),
        );
        expect(
          policy.delayFor(
            attempt: 2,
            taskId: 't',
            retryAfter: const Duration(seconds: 1),
          ),
          const Duration(seconds: 4),
        );
      });

      test('is capped at maxDelay', () {
        final policy = ZfaTaskRetryPolicy.linear(
          retryBackoff: const Duration(seconds: 1),
          maxRetryDelay: const Duration(minutes: 5),
        );
        expect(
          policy.delayFor(
            attempt: 1,
            taskId: 't',
            retryAfter: const Duration(minutes: 10),
          ),
          const Duration(minutes: 5),
        );
      });

      test('below the cap is honored exactly', () {
        final policy = ZfaTaskRetryPolicy.linear(
          retryBackoff: const Duration(seconds: 1),
          maxRetryDelay: const Duration(minutes: 5),
        );
        expect(
          policy.delayFor(
            attempt: 1,
            taskId: 't',
            retryAfter: const Duration(minutes: 2),
          ),
          const Duration(minutes: 2),
        );
      });

      test('is ignored by a non-positive attempt', () {
        final policy = ZfaTaskRetryPolicy.linear();
        expect(
          policy.delayFor(
            attempt: 0,
            taskId: 't',
            retryAfter: const Duration(minutes: 10),
          ),
          Duration.zero,
        );
      });

      test('is never jittered below the hint', () {
        // The full ±100% spread of the 1s schedule stays under the hint, so
        // any jittered answer below it would mean the hint was jittered too.
        final policy = ZfaTaskRetryPolicy.linear(
          retryBackoff: const Duration(seconds: 1),
          jitter: 1,
        );
        expect(
          policy.delayFor(
            attempt: 1,
            taskId: 'any-task',
            retryAfter: const Duration(seconds: 10),
          ),
          const Duration(seconds: 10),
        );
      });
    });

    test('jitter outside 0..1 is refused, the boundaries are accepted', () {
      ZfaTaskRetryPolicy withJitter(double jitter) => ZfaTaskRetryPolicy(
        maxAttempts: 1,
        backoff: (_) => Duration.zero,
        jitter: jitter,
      );
      expect(() => withJitter(-0.1), throwsA(isA<AssertionError>()));
      expect(() => withJitter(1.1), throwsA(isA<AssertionError>()));
      expect(withJitter(0).jitter, 0);
      expect(withJitter(1).jitter, 1);
    });

    group('bounds are validated at runtime, not just by assert', () {
      test('linear rejects maxAttempts below 1 with ArgumentError', () {
        expect(
          () => ZfaTaskRetryPolicy.linear(maxAttempts: 0),
          throwsA(isA<ArgumentError>()),
        );
        expect(
          () => ZfaTaskRetryPolicy.linear(maxAttempts: -2),
          throwsA(isA<ArgumentError>()),
        );
      });

      test(
        'linear rejects a jitter outside 0..1, NaN and infinity included',
        () {
          for (final jitter in <double>[
            -0.1,
            1.5,
            double.nan,
            double.infinity,
            double.negativeInfinity,
          ]) {
            expect(
              () => ZfaTaskRetryPolicy.linear(jitter: jitter),
              throwsA(isA<ArgumentError>()),
              reason: 'jitter $jitter',
            );
          }
        },
      );

      test('linear accepts the bound values 1 and 1.0 jitter', () {
        expect(ZfaTaskRetryPolicy.linear(maxAttempts: 1).maxAttempts, 1);
        expect(ZfaTaskRetryPolicy.linear(jitter: 1).jitter, 1);
        expect(ZfaTaskRetryPolicy.linear().maxAttempts, 3);
      });

      test('the const constructor rejects maxAttempts below 1', () {
        expect(
          () =>
              ZfaTaskRetryPolicy(maxAttempts: 0, backoff: (_) => Duration.zero),
          throwsA(isA<AssertionError>()),
        );
      });
    });

    group('overflow is clamped, never wrapped', () {
      test('linear saturates a huge attempt at maxRetryDelay', () {
        final policy = ZfaTaskRetryPolicy.linear(
          retryBackoff: const Duration(days: 1),
          maxRetryDelay: const Duration(hours: 1),
        );
        // 1 << 40 days overflows the microsecond counter: the clamp must
        // answer the cap, not a wrapped negative or a rounded web double.
        expect(policy.backoff(1 << 40), const Duration(hours: 1));
        expect(
          policy.delayFor(attempt: 1 << 40, taskId: 't'),
          const Duration(hours: 1),
        );
      });

      test(
        'linear saturates a huge attempt at 2^53-1 microseconds uncapped',
        () {
          final policy = ZfaTaskRetryPolicy.linear(
            retryBackoff: const Duration(days: 1),
          );
          expect(
            policy.backoff(1 << 40),
            const Duration(microseconds: 9007199254740991),
          );
        },
      );
    });

    group('exponential', () {
      test('yields geometric delays capped at maxRetryDelay', () {
        final policy = ZfaTaskRetryPolicy.exponential(
          initialDelay: const Duration(seconds: 1),
          factor: 2.0,
          maxRetryDelay: const Duration(seconds: 3),
        );
        expect(
          policy.delayFor(attempt: 1, taskId: 't'),
          const Duration(seconds: 1),
        );
        expect(
          policy.delayFor(attempt: 2, taskId: 't'),
          const Duration(seconds: 2),
        );
        // The backoff itself clamps 1s * 2^2 = 4s down to the cap, not just
        // delayFor re-capping it: a mutant dropping the backoff clamp would
        // still pass a delayFor-only assertion, so the field is pinned too.
        expect(policy.backoff(3), const Duration(seconds: 3));
        expect(policy.backoff(10), const Duration(seconds: 3));
      });

      test('without a cap it keeps growing geometrically', () {
        final policy = ZfaTaskRetryPolicy.exponential(
          initialDelay: const Duration(seconds: 1),
          factor: 2.0,
        );
        expect(policy.backoff(1), const Duration(seconds: 1));
        expect(policy.backoff(2), const Duration(seconds: 2));
        expect(policy.backoff(3), const Duration(seconds: 4));
        expect(policy.backoff(4), const Duration(seconds: 8));
      });

      test(
        'rejects a negative initialDelay and a factor below 1 or non-finite',
        () {
          expect(
            () => ZfaTaskRetryPolicy.exponential(
              initialDelay: const Duration(seconds: -1),
            ),
            throwsA(isA<ArgumentError>()),
          );
          expect(
            () => ZfaTaskRetryPolicy.exponential(factor: 0.5),
            throwsA(isA<ArgumentError>()),
          );
          expect(
            () => ZfaTaskRetryPolicy.exponential(factor: double.nan),
            throwsA(isA<ArgumentError>()),
          );
          expect(
            () => ZfaTaskRetryPolicy.exponential(factor: double.infinity),
            throwsA(isA<ArgumentError>()),
          );
        },
      );

      test('accepts factor 1 (constant delay) and the bounds', () {
        final policy = ZfaTaskRetryPolicy.exponential(factor: 1.0, jitter: 1);
        expect(policy.backoff(5), const Duration(seconds: 1));
        expect(policy.maxAttempts, 3);
      });

      test('a non-positive attempt and a zero initial delay wait nothing', () {
        final policy = ZfaTaskRetryPolicy.exponential(
          initialDelay: const Duration(seconds: 1),
          factor: 2.0,
        );
        expect(policy.backoff(0), Duration.zero);
        expect(policy.backoff(-3), Duration.zero);
        // A zero initial delay is zero waits even for an attempt whose
        // factor^exponent would overflow: the zero base short-circuits before
        // the power, so no NaN ever reaches the schedule.
        final zero = ZfaTaskRetryPolicy.exponential(
          initialDelay: Duration.zero,
          factor: 2.0,
        );
        expect(zero.backoff(1 << 40), Duration.zero);
      });
    });
  });
}
