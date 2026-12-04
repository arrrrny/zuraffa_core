import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

void main() {
  group('ZfaContext', () {
    test('root builds a live context with identity and unlimited budget', () {
      final ctx = ZfaContext.root();
      expect(ctx.traceId, isNotEmpty);
      expect(ctx.spanId, isNotEmpty);
      expect(ctx.deadline, isNull);
      expect(ctx.metadata, isEmpty);
      expect(ctx.isDone, isFalse);
      expect(ctx.throwIfDone, returnsNormally);
    });

    test('child shares the trace id and derives a fresh span id', () {
      final root = ZfaContext.root();
      final child = root.child();
      expect(child.traceId, root.traceId);
      expect(child.spanId, isNot(root.spanId));
    });

    test('child merges metadata over the parent', () {
      final root = ZfaContext.root();
      final withMeta = ZfaContext(
        traceId: root.traceId,
        spanId: root.spanId,
        deadline: null,
        cancellation: root.cancellation,
        budget: root.budget,
        metadata: const <String, Object>{'a': 1, 'b': 2},
      );
      final child = withMeta.child(metadata: const <String, Object>{'b': 3});
      expect(child.metadata['a'], 1);
      expect(child.metadata['b'], 3);
    });

    test('cancelling the root makes the child done and throws', () {
      final root = ZfaContext.root();
      final child = root.child();
      root.cancellation.cancel('root-cancel');
      expect(child.isDone, isTrue);
      expect(
        child.throwIfDone,
        throwsA(
          isA<AppFailure>().having(
            (f) => f.message,
            'm',
            contains('root-cancel'),
          ),
        ),
      );
    });

    test('an expired deadline makes the context done and throws a timeout', () {
      final ctx = ZfaContext.root(
        deadline: DateTime.now().subtract(const Duration(seconds: 1)),
      );
      expect(ctx.isExpired(), isTrue);
      expect(ctx.isDone, isTrue);
      expect(
        ctx.throwIfDone,
        throwsA(
          isA<AppFailure>().having((f) => f.message, 'm', contains('Deadline')),
        ),
      );
    });

    test('a future deadline is not expired', () {
      final ctx = ZfaContext.root(
        deadline: DateTime.now().add(const Duration(hours: 1)),
      );
      expect(ctx.isExpired(), isFalse);
      expect(ctx.throwIfDone, returnsNormally);
    });

    test('isExpired honours an explicit now', () {
      final deadline = DateTime(2030, 1, 1);
      final ctx = ZfaContext.root(deadline: deadline);
      expect(ctx.isExpired(DateTime(2029, 1, 1)), isFalse);
      expect(ctx.isExpired(DateTime(2031, 1, 1)), isTrue);
    });

    test('an exhausted budget makes the context done and throws', () {
      final root = ZfaContext.root(
        budget: const CostBudget(maxTokens: 5, maxUsd: 1.0, maxRequests: 3),
      );
      final spent = ZfaContext(
        traceId: root.traceId,
        spanId: root.spanId,
        deadline: null,
        cancellation: root.cancellation,
        budget: root.budget.add(tokens: 5),
      );
      expect(spent.isDone, isTrue);
      expect(spent.throwIfDone, throwsA(isA<AppFailure>()));
    });

    test('child inherits the parent deadline and budget', () {
      final deadline = DateTime.now().add(const Duration(hours: 1));
      final root = ZfaContext.root(
        deadline: deadline,
        budget: const CostBudget(maxTokens: 9, maxUsd: 1.0, maxRequests: 1),
      );
      final child = root.child();
      expect(child.deadline, deadline);
      expect(child.budget, root.budget);
    });

    test('equality and hashCode reflect the carried values', () {
      final a = ZfaContext.root();
      final b = ZfaContext(
        traceId: a.traceId,
        spanId: a.spanId,
        deadline: a.deadline,
        cancellation: a.cancellation,
        budget: a.budget,
      );
      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(a, isNot(a.child()));
    });

    test('equality is false when metadata keys differ', () {
      final base = ZfaContext.root();
      final left = ZfaContext(
        traceId: base.traceId,
        spanId: base.spanId,
        deadline: base.deadline,
        cancellation: base.cancellation,
        budget: base.budget,
        metadata: const <String, Object>{'a': 1},
      );
      final right = ZfaContext(
        traceId: base.traceId,
        spanId: base.spanId,
        deadline: base.deadline,
        cancellation: base.cancellation,
        budget: base.budget,
        metadata: const <String, Object>{'b': 1},
      );
      expect(left, isNot(right));
    });

    test('equality holds when metadata maps are equal', () {
      final base = ZfaContext.root();
      final left = ZfaContext(
        traceId: base.traceId,
        spanId: base.spanId,
        deadline: base.deadline,
        cancellation: base.cancellation,
        budget: base.budget,
        metadata: const <String, Object>{'a': 1, 'b': 2},
      );
      final right = ZfaContext(
        traceId: base.traceId,
        spanId: base.spanId,
        deadline: base.deadline,
        cancellation: base.cancellation,
        budget: base.budget,
        metadata: const <String, Object>{'a': 1, 'b': 2},
      );
      expect(left, right);
    });

    test(
      'equality is false when a metadata value differs under the same key',
      () {
        final base = ZfaContext.root();
        final left = ZfaContext(
          traceId: base.traceId,
          spanId: base.spanId,
          deadline: base.deadline,
          cancellation: base.cancellation,
          budget: base.budget,
          metadata: const <String, Object>{'a': 1},
        );
        final right = ZfaContext(
          traceId: base.traceId,
          spanId: base.spanId,
          deadline: base.deadline,
          cancellation: base.cancellation,
          budget: base.budget,
          metadata: const <String, Object>{'a': 2},
        );
        expect(left, isNot(right));
      },
    );

    test('equality is false when metadata maps differ in length', () {
      final base = ZfaContext.root();
      final left = ZfaContext(
        traceId: base.traceId,
        spanId: base.spanId,
        deadline: base.deadline,
        cancellation: base.cancellation,
        budget: base.budget,
        metadata: const <String, Object>{'a': 1},
      );
      final right = ZfaContext(
        traceId: base.traceId,
        spanId: base.spanId,
        deadline: base.deadline,
        cancellation: base.cancellation,
        budget: base.budget,
        metadata: const <String, Object>{'a': 1, 'b': 2},
      );
      expect(left, isNot(right));
    });

    test('trace and span ids are 16-char hex, span derived from trace', () {
      final ctx = ZfaContext.root();
      expect(ctx.traceId.length, 16);
      expect(ctx.spanId.length, 16);
      int.parse(ctx.traceId, radix: 16);
      int.parse(ctx.spanId, radix: 16);
      // span is _newId(now, 1) right after trace _newId(now, 0): the
      // counter advances by one and the salt by one, so span - trace == 5.
      final delta =
          int.parse(ctx.spanId, radix: 16) - int.parse(ctx.traceId, radix: 16);
      expect(delta, 5);
    });

    test('toString reports trace and span ids', () {
      final ctx = ZfaContext.root();
      expect(ctx.toString(), contains(ctx.traceId));
    });

    test('rapid root constructions produce unique trace and span ids', () {
      final ids = <String>{};
      for (var i = 0; i < 100; i++) {
        final ctx = ZfaContext.root();
        ids.add(ctx.traceId);
        ids.add(ctx.spanId);
      }
      expect(ids.length, 200, reason: 'all 200 ids must be unique');
    });

    test('rapid child constructions produce unique span ids', () {
      final root = ZfaContext.root();
      final spanIds = <String>{};
      for (var i = 0; i < 100; i++) {
        spanIds.add(root.child().spanId);
      }
      expect(spanIds.length, 100, reason: 'all 100 span ids must be unique');
    });
  });

  // zuraffa_core#73 — the one-line abort guard every generated use-case body
  // emits first. The CHECK ORDER is the contract: cancellation, then deadline,
  // then budget. It is deterministic on purpose, so a context that is done in
  // more than one dimension always reports the same, most-specific abort.
  group('ZfaContext.throwIfCancelled', () {
    test('returns normally on a live context', () {
      expect(ZfaContext.root().throwIfCancelled, returnsNormally);
    });

    test('throws CancelledFailure when the token is cancelled', () {
      final ctx = ZfaContext.root();
      ctx.cancellation.cancel('stop');
      expect(
        ctx.throwIfCancelled,
        throwsA(
          isA<CancelledFailure>()
              .having((f) => f.message, 'message', contains('stop'))
              .having((f) => f.isRetryable, 'isRetryable', isFalse),
        ),
      );
    });

    test('throws TimeoutFailure when the deadline has passed', () {
      final ctx = ZfaContext.root(
        deadline: DateTime.now().subtract(const Duration(seconds: 1)),
      );
      expect(
        ctx.throwIfCancelled,
        throwsA(
          isA<TimeoutFailure>()
              .having((f) => f.message, 'message', contains('Deadline'))
              .having((f) => f.isRetryable, 'isRetryable', isTrue),
        ),
      );
    });

    test('throws PolicyDeniedFailure when the budget is exhausted', () {
      final exhausted = const CostBudget(
        maxTokens: 10,
        maxUsd: 0,
        maxRequests: 0,
      ).add(tokens: 10);
      final ctx = ZfaContext.root(budget: exhausted);
      expect(
        ctx.throwIfCancelled,
        throwsA(
          isA<PolicyDeniedFailure>()
              .having((f) => f.message, 'message', contains('CostBudget'))
              .having((f) => f.isRetryable, 'isRetryable', isFalse),
        ),
      );
    });

    test(
      'checks cancellation BEFORE the deadline (order is deterministic)',
      () {
        // Done in two dimensions at once: the cancellation must win.
        final ctx = ZfaContext.root(
          deadline: DateTime.now().subtract(const Duration(seconds: 1)),
        );
        ctx.cancellation.cancel('wins');
        expect(ctx.throwIfCancelled, throwsA(isA<CancelledFailure>()));
      },
    );

    test('checks the deadline BEFORE the budget (order is deterministic)', () {
      // Done in two dimensions at once, with a live token: the deadline wins.
      final exhausted = const CostBudget(
        maxTokens: 10,
        maxUsd: 0,
        maxRequests: 0,
      ).add(tokens: 10);
      final ctx = ZfaContext.root(
        deadline: DateTime.now().subtract(const Duration(seconds: 1)),
        budget: exhausted,
      );
      expect(ctx.throwIfCancelled, throwsA(isA<TimeoutFailure>()));
    });

    test('is the same guard as throwIfDone (the retired spelling)', () {
      // `throwIfDone` stays as the deprecated alias; both must abort with the
      // identical variant for the same context so no caller observes a drift.
      final cancelled = ZfaContext.root();
      cancelled.cancellation.cancel('alias');
      expect(cancelled.throwIfDone, throwsA(isA<CancelledFailure>()));
      expect(cancelled.throwIfCancelled, throwsA(isA<CancelledFailure>()));
    });
  });
}
