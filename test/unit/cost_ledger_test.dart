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

    // A meter's contract is tokens × usd × requests, so every ceiling-reaching
    // case is pinned once per dimension: a refactor that dropped `usd:` from
    // `costSnapshot`'s `limits.add(...)` would otherwise be caught only
    // incidentally, by the accumulation assertions.
    final rows =
        <
          (
            String,
            CostBudget,
            Result<CostBudget, AppFailure> Function(ZfaCostLedger),
          )
        >[
          (
            'tokens',
            const CostBudget(maxTokens: 10, maxUsd: 1.0, maxRequests: 5),
            (ledger) => ledger.recordCost(tokens: 10),
          ),
          (
            'usd',
            const CostBudget(maxTokens: 100, maxUsd: 0.5, maxRequests: 5),
            (ledger) => ledger.recordCost(usd: 0.5),
          ),
          (
            'requests',
            const CostBudget(maxTokens: 100, maxUsd: 1.0, maxRequests: 1),
            (ledger) => ledger.recordCost(requests: 1),
          ),
        ];

    for (final (name, rowLimits, spend) in rows) {
      test('the $name ceiling alone exhausts the ledger', () {
        final ledger = ZfaCostLedger(limits: rowLimits);

        final result = spend(ledger);

        expect(result.isErr, isTrue);
        expect(result.valueOrNull, isNull);
        expect(
          result.errorOrNull,
          isA<PolicyDeniedFailure>()
              .having((f) => f.isRetryable, 'isRetryable', isFalse)
              .having((f) => f.message, 'message', contains('CostBudget')),
        );
        expect(ledger.isExhausted, isTrue);
        expect(ledger.costSnapshot.isExhausted, isTrue);
      });
    }

    // The ceilings can already carry spend (`CostBudget.add` is public) and
    // `costSnapshot` adds this meter's spend on top of it, so the probe has to
    // count the same base. A probe counting only its own accumulators reports
    // a live meter for an exhausted budget — `ZfaContext.isDone` false while
    // its own `budget.isExhausted` is true.
    final preSpentRows = <(String, CostBudget)>[
      (
        'tokens',
        const CostBudget(
          maxTokens: 10,
          maxUsd: 1.0,
          maxRequests: 5,
        ).add(tokens: 10),
      ),
      (
        'usd',
        const CostBudget(
          maxTokens: 100,
          maxUsd: 0.5,
          maxRequests: 5,
        ).add(usd: 0.5),
      ),
      (
        'requests',
        const CostBudget(
          maxTokens: 100,
          maxUsd: 1.0,
          maxRequests: 1,
        ).add(requests: 1),
      ),
    ];

    for (final (name, preSpent) in preSpentRows) {
      test('a pre-spent $name ceiling is exhausted before any spend', () {
        final ledger = ZfaCostLedger(limits: preSpent);

        expect(ledger.isExhausted, ledger.costSnapshot.isExhausted);
        expect(ledger.isExhausted, isTrue);
        expect(ledger.recordCost().isErr, isTrue);
      });
    }

    test('a pre-spent ceiling and this meter add up in the probe', () {
      final ledger = ZfaCostLedger(
        limits: const CostBudget(
          maxTokens: 10,
          maxUsd: 1.0,
          maxRequests: 5,
        ).add(tokens: 6),
      );

      expect(ledger.isExhausted, isFalse);
      expect(ledger.costSnapshot.isExhausted, isFalse);

      final result = ledger.recordCost(tokens: 4);

      expect(result.isErr, isTrue);
      expect(ledger.isExhausted, isTrue);
      expect(ledger.costSnapshot.isExhausted, isTrue);
      expect(ledger.costSnapshot.spentTokens, 10);
    });

    test('isExhausted is false for a meter no dimension has reached', () {
      final ledger = ZfaCostLedger(
        limits: const CostBudget(maxTokens: 10, maxUsd: 1.0, maxRequests: 5),
      );

      ledger.recordCost(tokens: 1, usd: 0.5, requests: 1);

      expect(ledger.isExhausted, isFalse);
      expect(ledger.costSnapshot.isExhausted, isFalse);
    });

    test('negative spend is rejected and never rewinds the meter', () {
      final ledger = ZfaCostLedger(
        limits: const CostBudget(maxTokens: 10, maxUsd: 1.0, maxRequests: 5),
      );
      final spent = ledger.recordCost(tokens: 10);
      expect(spent.isErr, isTrue);

      final rewind = ledger.recordCost(tokens: -10);

      expect(rewind.isErr, isTrue);
      expect(rewind.valueOrNull, isNull);
      expect(
        rewind.errorOrNull,
        isA<PolicyDeniedFailure>()
            .having((f) => f.isRetryable, 'isRetryable', isFalse)
            .having(
              (f) => f.message,
              'message',
              contains('negative or non-finite spend'),
            )
            .having((f) => f.message, 'message', contains('tokens=-10')),
      );
      expect(ledger.costSnapshot.spentTokens, 10);
      expect(ledger.costSnapshot.isExhausted, isTrue);
      expect(ledger.isExhausted, isTrue);
    });

    test('each negative argument alone is rejected, nothing is recorded', () {
      final ledger = ZfaCostLedger(
        limits: const CostBudget(maxTokens: 10, maxUsd: 1.0, maxRequests: 5),
      );

      final usd = ledger.recordCost(usd: -0.5);
      final requests = ledger.recordCost(requests: -1);

      expect(usd.isErr, isTrue);
      expect(usd.errorOrNull?.message, contains('usd=-0.5'));
      expect(requests.isErr, isTrue);
      expect(requests.errorOrNull?.message, contains('requests=-1'));
      expect(ledger.costSnapshot.spentTokens, 0);
      expect(ledger.costSnapshot.spentUsd, 0.0);
      expect(ledger.costSnapshot.spentRequests, 0);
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
      expect(result.valueOrNull, isNotNull);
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

    test(
      'a non-finite usd is rejected and leaves every accumulator untouched',
      () {
        final ledger = ZfaCostLedger(
          limits: const CostBudget(maxTokens: 100, maxUsd: 1.0, maxRequests: 5),
        );

        final nan = ledger.recordCost(usd: double.nan);
        final infinity = ledger.recordCost(usd: double.infinity);
        final negativeInfinity = ledger.recordCost(
          usd: double.negativeInfinity,
        );

        for (final result in [nan, infinity, negativeInfinity]) {
          expect(result.isErr, isTrue);
          expect(result.valueOrNull, isNull);
          expect(
            result.errorOrNull,
            isA<PolicyDeniedFailure>()
                .having((f) => f.isRetryable, 'isRetryable', isFalse)
                .having((f) => f.message, 'message', contains('non-finite')),
          );
        }

        // The rejection must not write the non-finite value into the meter:
        // a recorded NaN would poison spentUsd and disable budget exhaustion
        // forever, so the snapshot must still read 0.0 and not be exhausted.
        expect(ledger.costSnapshot.spentUsd, 0.0);
        expect(ledger.costSnapshot.spentTokens, 0);
        expect(ledger.costSnapshot.spentRequests, 0);
        expect(ledger.isExhausted, isFalse);
      },
    );

    test('after a rejected non-finite usd a valid spend still exhausts', () {
      final ledger = ZfaCostLedger(
        limits: const CostBudget(maxTokens: 100, maxUsd: 1.0, maxRequests: 5),
      );

      final rejected = ledger.recordCost(usd: double.nan);
      expect(rejected.isErr, isTrue);
      expect(ledger.costSnapshot.spentUsd, 0.0);

      final valid = ledger.recordCost(usd: 1.0);

      expect(valid.isErr, isTrue);
      expect(valid.errorOrNull, isA<PolicyDeniedFailure>());
      expect(ledger.isExhausted, isTrue);
      expect(ledger.costSnapshot.spentUsd, 1.0);
    });

    test('a valid positive usd and zero still record', () {
      final ledger = ZfaCostLedger(
        limits: const CostBudget(maxTokens: 100, maxUsd: 1.0, maxRequests: 5),
      );

      final zero = ledger.recordCost(usd: 0.0);
      expect(zero.isOk, isTrue);
      expect(zero.valueOrNull, isNotNull);
      expect(ledger.costSnapshot.spentUsd, 0.0);

      final valid = ledger.recordCost(usd: 0.25, tokens: 2, requests: 1);
      expect(valid.isOk, isTrue);
      expect(valid.valueOrNull, isNotNull);
      expect(ledger.costSnapshot.spentUsd, 0.25);
      expect(ledger.costSnapshot.spentTokens, 2);
      expect(ledger.costSnapshot.spentRequests, 1);
      expect(ledger.isExhausted, isFalse);
    });

    test('negative tokens, usd and requests remain rejected after the guard widens', () {
      final ledger = ZfaCostLedger(
        limits: const CostBudget(maxTokens: 100, maxUsd: 1.0, maxRequests: 5),
      );

      final negativeTokens = ledger.recordCost(tokens: -1);
      final negativeUsd = ledger.recordCost(usd: -0.5);
      final negativeRequests = ledger.recordCost(requests: -1);

      for (final result in [negativeTokens, negativeUsd, negativeRequests]) {
        expect(result.isErr, isTrue);
        expect(result.errorOrNull, isA<PolicyDeniedFailure>());
      }
      expect(ledger.costSnapshot.spentTokens, 0);
      expect(ledger.costSnapshot.spentUsd, 0.0);
      expect(ledger.costSnapshot.spentRequests, 0);
    });
  });
}
