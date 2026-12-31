import 'cost_budget.dart';
import '../failure/app_failure.dart';
import '../failure/result.dart';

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

  /// Whether any bounded dimension of [limits] has been reached.
  ///
  /// The same predicate [CostBudget.isExhausted] applies to [costSnapshot], read
  /// through the one helper that encodes it ([CostBudget.exceeds]) instead of
  /// building the snapshot. It counts the same base — the spend [limits] already
  /// carries, plus what this meter recorded — because [costSnapshot] adds the
  /// two together ([CostBudget.add]); a probe counting only its own accumulators
  /// would report a live meter for an exhausted budget, leaving
  /// [ZfaContext.isDone] false while its own `budget.isExhausted` is true.
  /// [ZfaContext.isDone] and its abort probe sit on every cooperative checkpoint
  /// in the kernel, so the meter must not allocate there.
  bool get isExhausted =>
      CostBudget.exceeds(limits.spentTokens + _spentTokens, limits.maxTokens) ||
      CostBudget.exceeds(limits.spentUsd + _spentUsd, limits.maxUsd) ||
      CostBudget.exceeds(
        limits.spentRequests + _spentRequests,
        limits.maxRequests,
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
  ///
  /// Spend is never negative or non-finite: a negative or non-finite
  /// argument is rejected before anything is recorded, so a caller's sign
  /// error — or a "refund the failed call" path — cannot rewind the meter
  /// and un-exhaust a budget the kernel already aborted. [CostBudget] states
  /// consumption as monotonic, and this is where that is enforced.
  Result<CostBudget, AppFailure> recordCost({
    int tokens = 0,
    double usd = 0.0,
    int requests = 0,
  }) {
    if (tokens < 0 || !usd.isFinite || usd < 0 || requests < 0) {
      return Result.err(
        AppFailure.policyDenied(
          message:
              'CostBudget rejects negative or non-finite spend: '
              'tokens=$tokens, usd=$usd, requests=$requests',
        ),
      );
    }
    _spentTokens += tokens;
    _spentUsd += usd;
    _spentRequests += requests;
    final budget = costSnapshot;
    if (budget.isExhausted) {
      return Result.err(budget.exhaustedFailure());
    }
    return Result.ok(budget);
  }
}
