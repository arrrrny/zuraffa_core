import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

void main() {
  group('ZfaCostLedger', () {
    const limits = CostBudget(maxTokens: 100, maxUsd: 1.0, maxRequests: 5);

    test('a fresh ledger reports its ceilings with no spend', () {
      final ledger = ZfaCostLedger(limits: limits);

      expect(ledger.limits, limits);

      final snapshot = ledger.costSnapshot;
      expect(snapshot.maxTokens, 100);
      expect(snapshot.maxUsd, 1.0);
      expect(snapshot.maxRequests, 5);
      expect(snapshot.spentTokens, 0);
      expect(snapshot.spentUsd, 0.0);
      expect(snapshot.spentRequests, 0);
      expect(snapshot.isExhausted, isFalse);
    });

    test('recordCost accumulates every dimension across calls', () {
      final ledger = ZfaCostLedger(limits: limits);

      ledger.recordCost(tokens: 10, usd: 0.25, requests: 1);
      final second = ledger.recordCost(tokens: 15, usd: 0.5, requests: 2);

      final snapshot = ledger.costSnapshot;
      expect(snapshot.spentTokens, 25);
      expect(snapshot.spentUsd, 0.75);
      expect(snapshot.spentRequests, 3);
      expect(snapshot.isExhausted, isFalse);
      expect(second.isOk, isTrue);
      expect(second.valueOrNull, snapshot);
      expect(second.errorOrNull, isNull);
    });

    test('recordCost returns a typed policy-denied failure on exhaustion', () {
      final ledger = ZfaCostLedger(
        limits: const CostBudget(maxTokens: 10, maxUsd: 1.0, maxRequests: 5),
      );

      final result = ledger.recordCost(tokens: 10);

      expect(result.isErr, isTrue);
      expect(result.valueOrNull, isNull);
      expect(
        result.errorOrNull,
        isA<PolicyDeniedFailure>()
            .having((f) => f.isRetryable, 'isRetryable', isFalse)
            .having((f) => f.message, 'message', contains('CostBudget')),
      );
    });

    test('the spend that exhausted the budget is still recorded', () {
      // A meter that dropped the overrun would under-report it: the ledger
      // records what was spent, then reports the typed failure.
      final ledger = ZfaCostLedger(
        limits: const CostBudget(maxTokens: 10, maxUsd: 1.0, maxRequests: 5),
      );

      ledger.recordCost(tokens: 12);

      expect(ledger.costSnapshot.spentTokens, 12);
      expect(ledger.costSnapshot.isExhausted, isTrue);
    });

    test('an exhausted ledger keeps reporting the typed failure', () {
      final ledger = ZfaCostLedger(
        limits: const CostBudget(maxTokens: 1, maxUsd: 1.0, maxRequests: 5),
      );
      final first = ledger.recordCost(tokens: 1);
      final second = ledger.recordCost(usd: 0.5);

      expect(first.isErr, isTrue);
      expect(second.isErr, isTrue);
      expect(second.errorOrNull, isA<PolicyDeniedFailure>());
      expect(ledger.costSnapshot.spentUsd, 0.5);
    });

    test('unlimited limits never exhaust, whatever is recorded', () {
      final ledger = ZfaCostLedger(limits: const CostBudget.unlimited());

      final result = ledger.recordCost(
        tokens: 1000000,
        usd: 999.0,
        requests: 999,
      );

      expect(result.isOk, isTrue);
      expect(ledger.costSnapshot.isExhausted, isFalse);
    });

    test('a held snapshot is a value: later spend does not mutate it', () {
      final ledger = ZfaCostLedger(limits: limits);
      ledger.recordCost(tokens: 1);

      final held = ledger.costSnapshot;
      ledger.recordCost(tokens: 99);

      expect(held.spentTokens, 1);
      expect(held.isExhausted, isFalse);
      expect(ledger.costSnapshot.spentTokens, 100);
      expect(ledger.costSnapshot.isExhausted, isTrue);
    });
  });
}
