import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

void main() {
  group('CostBudget', () {
    test('a fresh budget is not exhausted and has zero spend', () {
      const budget = CostBudget(maxTokens: 100, maxUsd: 1.0, maxRequests: 3);
      expect(budget.isExhausted, isFalse);
      expect(budget.spentTokens, 0);
      expect(budget.spentUsd, 0.0);
      expect(budget.spentRequests, 0);
      expect(budget.throwIfExhausted, returnsNormally);
    });

    test('add accumulates spend and returns a new budget', () {
      const budget = CostBudget(maxTokens: 100, maxUsd: 1.0, maxRequests: 3);
      final spent = budget.add(tokens: 10, usd: 0.5, requests: 1);
      expect(spent.spentTokens, 10);
      expect(spent.spentUsd, 0.5);
      expect(spent.spentRequests, 1);
      expect(budget.spentTokens, 0, reason: 'original is unchanged');
    });

    test('a non-positive ceiling leaves that dimension unbounded', () {
      const budget = CostBudget.unlimited();
      final spent = budget.add(tokens: 1000000, usd: 999.0, requests: 9999);
      expect(spent.isExhausted, isFalse);
    });

    test('isExhausted when tokens reach the ceiling', () {
      const budget = CostBudget(maxTokens: 5, maxUsd: 1.0, maxRequests: 3);
      expect(budget.add(tokens: 5).isExhausted, isTrue);
    });

    test('isExhausted when usd reaches the ceiling', () {
      const budget = CostBudget(maxTokens: 100, maxUsd: 1.0, maxRequests: 3);
      expect(budget.add(usd: 1.0).isExhausted, isTrue);
    });

    test('isExhausted when requests reach the ceiling', () {
      const budget = CostBudget(maxTokens: 100, maxUsd: 1.0, maxRequests: 2);
      expect(budget.add(requests: 2).isExhausted, isTrue);
    });

    test('throwIfExhausted throws a non-retryable AppFailure when spent', () {
      const budget = CostBudget(maxTokens: 5, maxUsd: 1.0, maxRequests: 3);
      final spent = budget.add(tokens: 5);
      expect(
        spent.throwIfExhausted,
        throwsA(
          isA<AppFailure>().having(
            (f) => f.isRetryable,
            'isRetryable',
            isFalse,
          ),
        ),
      );
    });

    test('equality and hashCode reflect ceilings and spend', () {
      const a = CostBudget(maxTokens: 10, maxUsd: 2.0, maxRequests: 4);
      const b = CostBudget(maxTokens: 10, maxUsd: 2.0, maxRequests: 4);
      final spent = a.add(tokens: 1, usd: 0.5, requests: 1);
      final sameSpend = CostBudget(
        maxTokens: 10,
        maxUsd: 2.0,
        maxRequests: 4,
      ).add(tokens: 1, usd: 0.5, requests: 1);
      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(spent, sameSpend);
      expect(spent.hashCode, sameSpend.hashCode);
      expect(a, isNot(a.add(tokens: 1)));
    });

    test('isExhausted when spend exceeds the ceiling, not just reaches it', () {
      const budget = CostBudget(maxTokens: 5, maxUsd: 1.0, maxRequests: 3);
      expect(budget.add(tokens: 6).isExhausted, isTrue);
      expect(budget.add(usd: 2.0).isExhausted, isTrue);
      expect(budget.add(requests: 4).isExhausted, isTrue);
    });

    test(
      'throwIfExhausted message reports each dimension over its ceiling',
      () {
        const budget = CostBudget(maxTokens: 5, maxUsd: 1.0, maxRequests: 3);
        final spent = budget.add(tokens: 5, usd: 1.0, requests: 3);
        expect(
          spent.throwIfExhausted,
          throwsA(
            isA<AppFailure>().having(
              (f) => f.message,
              'message',
              allOf(
                contains('tokens: 5/5'),
                contains('usd: 1.0/1.0'),
                contains('requests: 3/3'),
              ),
            ),
          ),
        );
      },
    );

    test(
      'exhaustedFailure is the one formatter for the exhaustion message',
      () {
        const budget = CostBudget(maxTokens: 5, maxUsd: 1.0, maxRequests: 3);
        final spent = budget.add(tokens: 5, usd: 1.0, requests: 3);

        final failure = spent.exhaustedFailure();

        expect(
          failure.message,
          'CostBudget exhausted: tokens: 5/5, usd: 1.0/1.0, requests: 3/3',
        );
        expect(failure.isRetryable, isFalse);
        expect(
          spent.throwIfExhausted,
          throwsA(
            isA<AppFailure>().having(
              (f) => f.message,
              'message',
              failure.message,
            ),
          ),
        );
      },
    );

    test('toString reports spend over ceilings', () {
      const budget = CostBudget(maxTokens: 10, maxUsd: 2.0, maxRequests: 4);
      expect(
        budget.toString(),
        allOf(
          contains('tokens: 0/10'),
          contains('usd: 0.0/2.0'),
          contains('requests: 0/4'),
        ),
      );
    });

    test('a NaN spend fails closed instead of reading as "not exhausted"', () {
      const budget = CostBudget(maxTokens: 100, maxUsd: 1.0, maxRequests: 3);
      final spent = budget.add(usd: double.nan);
      expect(spent.spentUsd, isNaN);
      expect(spent.isExhausted, isTrue);
      expect(() => spent.throwIfExhausted(), throwsA(isA<AppFailure>()));
    });

    test('an infinite spend fails closed', () {
      const budget = CostBudget(maxTokens: 100, maxUsd: 1.0, maxRequests: 3);
      final spent = budget.add(usd: double.infinity);
      expect(spent.spentUsd, double.infinity);
      expect(spent.isExhausted, isTrue);
    });

    test('a negative spend fails closed instead of unwinding the budget', () {
      const budget = CostBudget(maxTokens: 100, maxUsd: 1.0, maxRequests: 3);
      final spent = budget.add(tokens: -1);
      expect(spent.spentTokens, -1);
      expect(spent.isExhausted, isTrue);
    });

    test(
      'a non-finite ceiling fails closed rather than reading as unlimited',
      () {
        const budget = CostBudget(
          maxTokens: 100,
          maxUsd: double.infinity,
          maxRequests: 3,
        );
        expect(budget.add(tokens: 0).isExhausted, isTrue);
      },
    );

    test('the ledger reports exhausted when its ceiling budget carries a NaN spend', () {
      // The ledger passes the summed spend through CostBudget.exceeds, so a
      // ceiling budget holding a non-finite spend must fail closed there too
      // (issue #685, the ZfaCostLedger path from #625).
      final badLimits = CostBudget(
        maxTokens: 100,
        maxUsd: 1.0,
        maxRequests: 3,
      ).add(usd: double.nan);
      final ledger = ZfaCostLedger(limits: badLimits);
      expect(ledger.isExhausted, isTrue);
    });
  });
}
