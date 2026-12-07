import 'package:zuraffa_core/runtime.dart';

/// The meter that spends a [CostBudget] (ZFC-003, issue #109).
///
/// A [CostBudget] is an immutable limit: it knows its ceilings and its spend,
/// but nothing in the kernel ever recorded into one, so the budget a
/// [ZfaContext] carried was fixed at construction and the exhaustion branch of
/// [ZfaContext.isDone] was unreachable from inside the kernel. This ledger is
/// the missing half — the meter. It holds the ceilings once, accumulates the
/// spend as work happens, and reports [costSnapshot], the [CostBudget] that
/// spend describes. A context built with `ZfaContext.root(costLedger: …)` reads
/// that snapshot for its [ZfaContext.budget], so recorded spend is what drives
/// `isExhausted` and therefore `isDone`.
///
/// Like [CancellationToken], the ledger is mutable coordination state: it is
/// deliberately not `@immutable`, and a context compares it by identity. It
/// timestamps nothing, so it reads no clock.
final class ZfaCostLedger {
  /// A meter that spends against [limits].
  ///
  /// A dimension with a non-positive ceiling stays unbounded, exactly as
  /// [CostBudget] defines it.
  ZfaCostLedger({required this.limits});

  /// The ceilings this ledger spends against.
  final CostBudget limits;

  int _spentTokens = 0;
  double _spentUsd = 0.0;
  int _spentRequests = 0;

  /// The spend recorded so far, as the immutable [CostBudget] it describes.
  ///
  /// A read is a value: a snapshot held across a later [recordCost] never
  /// changes under the holder.
  CostBudget get costSnapshot => limits.add(
    tokens: _spentTokens,
    usd: _spentUsd,
    requests: _spentRequests,
  );

  /// Records [tokens], [usd] and [requests] of spend and reports the totals.
  ///
  /// The spend is always recorded first — a meter that dropped the overrun
  /// would under-report it — and the result then answers whether the ceilings
  /// still hold: an [Ok] carrying the new [costSnapshot] while the budget is
  /// within them, or an [Err] carrying a non-retryable
  /// [AppFailure.policyDenied] the moment it is exhausted. Callers branch on
  /// the typed failure instead of catching (AGENTS.md rule 4); the totals
  /// travel on [costSnapshot] either way.
  Result<CostBudget, AppFailure> recordCost({
    int tokens = 0,
    double usd = 0.0,
    int requests = 0,
  }) {
    _spentTokens += tokens;
    _spentUsd += usd;
    _spentRequests += requests;
    final budget = costSnapshot;
    if (budget.isExhausted) {
      return Result.err(
        AppFailure.policyDenied(message: 'CostBudget exhausted: $budget'),
      );
    }
    return Result.ok(budget);
  }
}
