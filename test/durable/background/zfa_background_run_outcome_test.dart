import 'package:test/test.dart';
import 'package:zuraffa_core/durable.dart';

void main() {
  group('ZfaBackgroundRunOutcome two-tier checkpoint semantics', () {
    test('completed releases the checkpoint and the retry budget', () {
      expect(ZfaBackgroundRunOutcome.completed.preservesCheckpoint, isFalse);
      expect(ZfaBackgroundRunOutcome.completed.consumesRetryBudget, isFalse);
      expect(ZfaBackgroundRunOutcome.completed.parksForForeground, isFalse);
    });

    test('checkpointedForForeground parks without burning a retry', () {
      const outcome = ZfaBackgroundRunOutcome.checkpointedForForeground;
      expect(outcome.preservesCheckpoint, isTrue);
      expect(outcome.consumesRetryBudget, isFalse);
      expect(outcome.parksForForeground, isTrue);
    });

    test('requiresUserAuth parks without burning a retry', () {
      const outcome = ZfaBackgroundRunOutcome.requiresUserAuth;
      expect(outcome.preservesCheckpoint, isTrue);
      expect(outcome.consumesRetryBudget, isFalse);
      expect(outcome.parksForForeground, isTrue);
    });

    test('failedRetryable keeps the checkpoint and burns one retry', () {
      const outcome = ZfaBackgroundRunOutcome.failedRetryable;
      expect(outcome.preservesCheckpoint, isTrue);
      expect(outcome.consumesRetryBudget, isTrue);
      expect(outcome.parksForForeground, isFalse);
    });

    test('exactly the two parking outcomes preserve a checkpoint without a '
        'retry', () {
      final parking = ZfaBackgroundRunOutcome.values
          .where((outcome) => outcome.parksForForeground)
          .toSet();
      expect(parking, <ZfaBackgroundRunOutcome>{
        ZfaBackgroundRunOutcome.checkpointedForForeground,
        ZfaBackgroundRunOutcome.requiresUserAuth,
      });
      expect(parking.every((outcome) => outcome.preservesCheckpoint), isTrue);
      expect(parking.any((outcome) => outcome.consumesRetryBudget), isFalse);
    });
  });
}
