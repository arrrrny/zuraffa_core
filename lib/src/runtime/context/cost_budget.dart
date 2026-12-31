import 'package:meta/meta.dart';

import 'package:zuraffa_core/runtime.dart';

/// A monotonic resource budget for an operation (ZFC-003).
///
/// A budget tracks three dimensions — model [tokens], monetary [usd] cost, and
/// the number of [requests] — against fixed ceilings. Consumption is
/// monotonic: [add] only ever increases what has been spent, and the budget is
/// [exhausted] the moment any dimension reaches or passes its ceiling.
///
/// Enforcement is cooperative and explicit: [throwIfExhausted] is the
/// checkpoint a caller places at an async boundary. When any dimension is
/// spent it throws a typed [AppFailure] (AGENTS.md rule 4), so a raw exception
/// never crosses a wire boundary.
@immutable
class CostBudget {
  /// A budget with the given ceilings. A non-positive ceiling means that
  /// dimension is unbounded.
  const CostBudget({
    required this.maxTokens,
    required this.maxUsd,
    required this.maxRequests,
  }) : _spentTokens = 0,
       _spentUsd = 0.0,
       _spentRequests = 0;

  /// A budget with no ceilings — nothing is ever exhausted.
  const CostBudget.unlimited()
    : maxTokens = 0,
      maxUsd = 0.0,
      maxRequests = 0,
      _spentTokens = 0,
      _spentUsd = 0.0,
      _spentRequests = 0;

  final int maxTokens;
  final double maxUsd;
  final int maxRequests;

  /// Adds [tokens], [usd] and [requests] to the running spend and returns the
  /// updated budget.
  ///
  /// A non-positive ceiling leaves that dimension unbounded. The returned
  /// budget reports the new totals; use [isExhausted] / [throwIfExhausted] to
  /// enforce them at a boundary.
  CostBudget add({int tokens = 0, double usd = 0.0, int requests = 0}) {
    return CostBudget._(
      maxTokens: maxTokens,
      maxUsd: maxUsd,
      maxRequests: maxRequests,
      spentTokens: _spentTokens + tokens,
      spentUsd: _spentUsd + usd,
      spentRequests: _spentRequests + requests,
    );
  }

  const CostBudget._({
    required this.maxTokens,
    required this.maxUsd,
    required this.maxRequests,
    required this._spentTokens,
    required this._spentUsd,
    required this._spentRequests,
  });

  final int _spentTokens;
  final double _spentUsd;
  final int _spentRequests;

  /// Tokens spent so far.
  int get spentTokens => _spentTokens;

  /// USD spent so far.
  double get spentUsd => _spentUsd;

  /// Requests made so far.
  int get spentRequests => _spentRequests;

  /// Whether any bounded dimension has reached or passed its ceiling.
  bool get isExhausted =>
      exceeds(_spentTokens, maxTokens) ||
      exceeds(_spentUsd, maxUsd) ||
      exceeds(_spentRequests, maxRequests);

  /// Whether [spent] has reached the ceiling [max] for one dimension.
  ///
  /// The single encoding of "this dimension is spent": [isExhausted] applies it
  /// to this budget's totals, and a meter holding the same ceilings separately
  /// ([ZfaCostLedger]) applies it to its own, so the two cannot drift.
  static bool exceeds(num spent, num max) {
    // A non-positive ceiling leaves the dimension unbounded (documented contract).
    if (max <= 0) return false;
    // Fail closed on an invalid side: a non-finite spend (NaN/Infinity) or
    // ceiling, or a negative spend, never compares safely (NaN >= max is
    // false), so they read as spent past the ceiling instead of silently
    // leaving a budget open.
    if (!spent.isFinite || !max.isFinite || spent < 0) return true;
    return spent >= max;
  }

  /// The typed failure that reports this budget as exhausted.
  ///
  /// The one formatter for the message every exhaustion site reports —
  /// [throwIfExhausted], `ZfaContext.abortFailure` and
  /// `ZfaCostLedger.recordCost` — so a caller that branches on or greps the
  /// text sees a single dialect. It is a non-retryable
  /// [AppFailure.policyDenied] describing which dimension was spent, so callers
  /// can branch on the typed failure without misclassifying exhaustion as a
  /// transient error.
  AppFailure exhaustedFailure() =>
      AppFailure.policyDenied(message: 'CostBudget exhausted: $_spendSummary');

  /// Throws the typed [AppFailure] ([exhaustedFailure]) when the budget is
  /// exhausted; otherwise returns.
  void throwIfExhausted() {
    if (!isExhausted) return;
    throw exhaustedFailure();
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CostBudget &&
          other.maxTokens == maxTokens &&
          other.maxUsd == maxUsd &&
          other.maxRequests == maxRequests &&
          other._spentTokens == _spentTokens &&
          other._spentUsd == _spentUsd &&
          other._spentRequests == _spentRequests;

  @override
  int get hashCode => Object.hash(
    maxTokens,
    maxUsd,
    maxRequests,
    _spentTokens,
    _spentUsd,
    _spentRequests,
  );

  /// This budget's spend over its ceilings, dimension by dimension.
  String get _spendSummary =>
      'tokens: $_spentTokens/$maxTokens, '
      'usd: $_spentUsd/$maxUsd, '
      'requests: $_spentRequests/$maxRequests';

  @override
  String toString() => 'CostBudget($_spendSummary)';
}
