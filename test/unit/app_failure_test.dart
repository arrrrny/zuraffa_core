import 'dart:async';

import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

/// Exhaustive switch over every AppFailure variant with ZERO default arms.
/// This fails to compile if a variant is missing from the sealed union.
String _describe(AppFailure failure) => switch (failure) {
  NetworkFailure(:final message) => 'network:$message',
  TimeoutFailure(:final message) => 'timeout:$message',
  BoundaryViolationFailure(:final violations) =>
    'boundary:${violations.length}',
  CancelledFailure(:final message) => 'cancelled:$message',
  InterruptedFailure(:final message) => 'interrupted:$message',
  ConflictFailure(:final message) => 'conflict:$message',
  NotFoundFailure(:final message) => 'notfound:$message',
  PolicyDeniedFailure(:final message) => 'policy:$message',
  StorageFailure(:final message) => 'storage:$message',
  UnexpectedFailure(:final message) => 'unexpected:$message',
};

void main() {
  group('AppFailure union root factories (dev.10 ZRP-008)', () {
    test('AppFailure.network builds a NetworkFailure via the root factory', () {
      final failure = AppFailure.network(message: 'offline');
      expect(failure, isA<NetworkFailure>());
      expect(failure.message, 'offline');
    });

    test('every variant is reachable through an AppFailure factory', () {
      expect(AppFailure.timeout(message: 't'), isA<TimeoutFailure>());
      expect(
        AppFailure.boundaryViolation(
          message: 'b',
          violations: const [
            FieldViolation(path: '/x', expected: 'int', actual: 'string'),
          ],
        ),
        isA<BoundaryViolationFailure>(),
      );
      expect(AppFailure.cancelled(message: 'c'), isA<CancelledFailure>());
      expect(AppFailure.interrupted(message: 'i'), isA<InterruptedFailure>());
      expect(AppFailure.conflict(message: 'cf'), isA<ConflictFailure>());
      expect(AppFailure.notFound(message: 'nf'), isA<NotFoundFailure>());
      expect(
        AppFailure.policyDenied(message: 'pd'),
        isA<PolicyDeniedFailure>(),
      );
      expect(AppFailure.storage(message: 's'), isA<StorageFailure>());
      expect(AppFailure.unexpected(message: 'u'), isA<UnexpectedFailure>());
    });
  });

  group('AppFailure.from normalization', () {
    test('TimeoutException -> TimeoutFailure (retryable)', () {
      final failure = AppFailure.from(TimeoutException('slow'));
      expect(failure, isA<TimeoutFailure>());
      expect(failure.isRetryable, isTrue);
      expect(failure.message, contains('slow'));
    });

    test('FormatException -> UnexpectedFailure (not retryable)', () {
      final failure = AppFailure.from(FormatException('bad'));
      expect(failure, isA<UnexpectedFailure>());
      expect(failure.isRetryable, isFalse);
    });

    test('StateError -> UnexpectedFailure', () {
      final failure = AppFailure.from(StateError('nope'));
      expect(failure, isA<UnexpectedFailure>());
      expect(failure.message, contains('nope'));
    });

    test('an existing AppFailure passes through unchanged', () {
      final original = AppFailure.network(message: 'offline');
      expect(AppFailure.from(original), same(original));
    });

    test('unknown exception -> UnexpectedFailure', () {
      final failure = AppFailure.from(Exception('mystery'));
      expect(failure, isA<UnexpectedFailure>());
      expect(failure.message, contains('mystery'));
    });
  });

  group('hand-written \$AppFailure.from normalization leaf', () {
    test(
      'the \$-leaf factory normalizes like the generated AppFailure.from',
      () {
        final timeout = $AppFailure.from(TimeoutException('slow'));
        expect(timeout, isA<$TimeoutFailure>());
        expect(timeout.isRetryable, isTrue);
        expect(timeout.message, contains('slow'));

        final unexpected = $AppFailure.from(FormatException('bad'));
        expect(unexpected, isA<$UnexpectedFailure>());
        expect(unexpected.isRetryable, isFalse);

        final passthrough = $NetworkFailure(message: 'm');
        expect($AppFailure.from(passthrough), same(passthrough));
      },
    );
  });

  group(
    'hand-written descriptor leaves (\$-prefixed Zorphy value classes)',
    () {
      test('each \$-leaf constructor builds its fields verbatim', () {
        final leaves = <$AppFailure>[
          $NetworkFailure(
            message: 'm',
            traceId: 't',
            isRetryable: true,
            code: 'c',
          ),
          $TimeoutFailure(
            message: 'm',
            traceId: 't',
            isRetryable: true,
            code: 'c',
          ),
          $BoundaryViolationFailure(
            message: 'm',
            violations: const [
              FieldViolation(path: '/x', expected: 'int', actual: 'null'),
            ],
            traceId: 't',
            isRetryable: false,
            code: 'c',
          ),
          $CancelledFailure(
            message: 'm',
            traceId: 't',
            isRetryable: false,
            code: 'c',
          ),
          $InterruptedFailure(
            message: 'm',
            traceId: 't',
            isRetryable: true,
            code: 'c',
          ),
          $ConflictFailure(
            message: 'm',
            traceId: 't',
            isRetryable: true,
            code: 'c',
          ),
          $NotFoundFailure(
            message: 'm',
            traceId: 't',
            isRetryable: false,
            code: 'c',
          ),
          $PolicyDeniedFailure(
            message: 'm',
            traceId: 't',
            isRetryable: false,
            code: 'c',
          ),
          $StorageFailure(
            message: 'm',
            traceId: 't',
            isRetryable: true,
            code: 'c',
          ),
          $UnexpectedFailure(
            message: 'm',
            traceId: 't',
            isRetryable: false,
            code: 'c',
          ),
        ];
        for (final leaf in leaves) {
          expect(leaf.message, 'm');
          expect(leaf.traceId, 't');
          expect(leaf.code, 'c');
        }
      });
    },
  );

  group('exhaustive switch compiles with zero default arms', () {
    test('every variant maps to a distinct description', () {
      expect(_describe(AppFailure.network(message: 'x')), 'network:x');
      expect(_describe(AppFailure.timeout(message: 'x')), 'timeout:x');
      expect(
        _describe(
          AppFailure.boundaryViolation(
            message: 'x',
            violations: const [
              FieldViolation(path: '/a', expected: 'int', actual: 'null'),
            ],
          ),
        ),
        'boundary:1',
      );
      expect(_describe(AppFailure.cancelled(message: 'x')), 'cancelled:x');
      expect(_describe(AppFailure.interrupted(message: 'x')), 'interrupted:x');
      expect(_describe(AppFailure.conflict(message: 'x')), 'conflict:x');
      expect(_describe(AppFailure.notFound(message: 'x')), 'notfound:x');
      expect(_describe(AppFailure.policyDenied(message: 'x')), 'policy:x');
      expect(_describe(AppFailure.storage(message: 'x')), 'storage:x');
      expect(_describe(AppFailure.unexpected(message: 'x')), 'unexpected:x');
    });
  });
}
