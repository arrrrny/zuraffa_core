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

    test('the jitter seed is pinned: 32-bit-safe arithmetic only', () {
      // dart2js has 53-bit exact integers, so the seed must be built from
      // 32-bit-safe shifts, never a 32-bit hash times a 24-bit prime. These
      // goldens are the contract: a change to the arithmetic that moves a
      // seed is a change to every platform's retry instant.
      final policy = ZfaTaskRetryPolicy(
        maxAttempts: 3,
        backoff: (_) => const Duration(microseconds: 1000000),
        jitter: 1,
      );
      expect(
        policy.delayFor(attempt: 1, taskId: 'task-a').inMicroseconds,
        1090625,
      );
      expect(
        policy.delayFor(attempt: 2, taskId: 'task-a').inMicroseconds,
        1067187,
      );
      expect(
        policy.delayFor(attempt: 1, taskId: 'task-b').inMicroseconds,
        778049,
      );
      expect(
        policy.delayFor(attempt: 2, taskId: 'task-b').inMicroseconds,
        770236,
      );
      expect(
        policy.delayFor(attempt: 1, taskId: 'checkout:42').inMicroseconds,
        852349,
      );
      expect(
        policy.delayFor(attempt: 2, taskId: 'checkout:42').inMicroseconds,
        844537,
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
  });
}
