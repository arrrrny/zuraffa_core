import 'package:meta/meta.dart';

import 'package:zuraffa_core/runtime.dart';

/// The exception [ZfaContext.throwIfCancelled] raises when a context is done.
///
/// It wraps the typed [failure] the cooperative checkpoint selected
/// ([CancelledFailure] for a cancelled token, [TimeoutFailure] for an elapsed
/// deadline, [PolicyDeniedFailure] for an exhausted budget) and never carries
/// anything else: a raw exception still never crosses a boundary (AGENTS.md
/// rule 4). Wrapping is what keeps a cooperative abort distinguishable from an
/// [AppFailure] *returned* by a use case — `on ZfaContextAbortedException`
/// catches the abort and passes [failure] into compensation, while an
/// `on AppFailure` handler cannot accidentally swallow it (zuraffa_core#79,
/// ruling Q3).
@immutable
final class ZfaContextAbortedException implements Exception {
  /// The typed failure describing why the context is done.
  final AppFailure failure;

  /// The stack trace captured at the checkpoint that raised this abort.
  final StackTrace? stackTrace;

  const ZfaContextAbortedException(this.failure, {this.stackTrace});

  /// The wrapped failure's message (the `Exception.message` contract).
  String get message => failure.message;

  @override
  String toString() =>
      'ZfaContextAbortedException: $failure${stackTrace == null ? '' : '\n$stackTrace'}';
}

/// The ambient execution context carried across an operation (ZFC-003).
///
/// A [ZfaContext] bundles the four cross-cutting concerns every async boundary
/// in the kernel observes: distributed-tracing identity ([traceId] / [spanId]),
/// a [deadline], a cooperative [CancellationToken] tree, and a [CostBudget]. A
/// [costLedger] attaches the meter the work spends through, and then `budget` is
/// read through that ledger, so recorded spend is what [isDone] enforces. It
/// also carries free-form [metadata] for correlation and the [clock] every
/// kernel time read goes through.
///
/// Contexts are immutable and hierarchical: [child] derives a new context with
/// a fresh span id, the same trace id, an inherited (never extended) deadline,
/// a child cancellation token, and the same budget (through the same ledger).
/// This is the value that flows through the runtime so cancellation, deadlines
/// and budget are enforced at async boundaries.
@immutable
class ZfaContext {
  /// A root context with the given identity, deadline, cancellation and budget.
  const ZfaContext({
    required this.traceId,
    required this.spanId,
    required this.deadline,
    required this.cancellation,
    required CostBudget budget,
    this.costLedger,
    this.metadata = const <String, Object>{},
    this.clock = const ZfaSystemClock(),
  }) : _fixedBudget = budget;

  /// A fresh root context.
  ///
  /// Every dimension is optional: [traceId] pins the trace identity (the span
  /// id defaults to it), [cancellation] supplies a pre-built token tree,
  /// [clock] pins the time source (proofs pass a [ZfaVirtualClock]), and
  /// [deadline] / [budget] bound the work. [costLedger] supplies the meter the
  /// work spends through: when given, it owns [budget] — a [budget] passed
  /// beside it is only the fixed value this context compares by, not the limit
  /// enforced. Omitted dimensions are minted fresh: new trace/span ids, no
  /// deadline, a fresh root cancellation token, an unlimited budget, the system
  /// clock and empty metadata.
  factory ZfaContext.root({
    String? traceId,
    DateTime? deadline,
    CancellationToken? cancellation,
    CostBudget? budget,
    ZfaCostLedger? costLedger,
    ZfaClock? clock,
    Map<String, Object>? metadata,
  }) {
    final now = DateTime.now();
    final resolvedTraceId = traceId ?? _newId(now, 0);
    return ZfaContext(
      traceId: resolvedTraceId,
      spanId: traceId == null ? _newId(now, 1) : resolvedTraceId,
      deadline: deadline,
      cancellation: cancellation ?? CancellationToken(),
      budget: budget ?? costLedger?.limits ?? const CostBudget.unlimited(),
      costLedger: costLedger,
      clock: clock ?? const ZfaSystemClock(),
      metadata: metadata ?? const <String, Object>{},
    );
  }

  final String traceId;
  final String spanId;
  final DateTime? deadline;
  final CancellationToken cancellation;

  /// The meter this context spends through, or `null` when it carries a fixed
  /// budget (issue #109).
  ///
  /// When set, [budget] is read from it, so spend recorded on the ledger is
  /// what drives [isDone].
  final ZfaCostLedger? costLedger;

  final CostBudget _fixedBudget;

  /// The budget this context enforces.
  ///
  /// With a [costLedger] attached this is the ledger's live
  /// [ZfaCostLedger.costSnapshot], so [ZfaCostLedger.recordCost] is what can
  /// exhaust it; without one it is the fixed budget the context was built
  /// with.
  CostBudget get budget => costLedger?.costSnapshot ?? _fixedBudget;

  final Map<String, Object> metadata;

  /// Deterministic time source observed at this context boundary.
  final ZfaClock clock;

  /// Derives a child context: a fresh [spanId] under the same [traceId], the
  /// same (never extended) [deadline], a child of [cancellation], the same
  /// [costLedger] — and therefore the same [budget] — [metadata] merged over the
  /// parent's, and the same [clock].
  ZfaContext child({Map<String, Object>? metadata}) {
    return ZfaContext(
      traceId: traceId,
      spanId: _newId(clock.now, 2),
      deadline: deadline,
      cancellation: cancellation.newChild(),
      budget: _fixedBudget,
      costLedger: costLedger,
      metadata: <String, Object>{...this.metadata, ...?metadata},
      clock: clock,
    );
  }

  /// Whether the deadline has passed at [now] (defaults to [clock]'s now).
  bool isExpired([DateTime? now]) {
    final at = now ?? clock.now;
    return deadline != null && !at.isBefore(deadline!);
  }

  /// Whether this context is cancelled, its deadline has passed, or its budget
  /// is exhausted.
  bool get isDone =>
      cancellation.isCancelled || isExpired() || _isBudgetExhausted;

  /// Whether the enforced budget is spent, read without building a snapshot.
  ///
  /// [CostBudget.isExhausted] on the fixed budget, or
  /// [ZfaCostLedger.isExhausted] when a meter owns it — [isDone] is probed at
  /// every cooperative checkpoint, so this path must not allocate.
  bool get _isBudgetExhausted =>
      costLedger?.isExhausted ?? _fixedBudget.isExhausted;

  /// The cooperative checkpoint for an async boundary (ZFC-003).
  ///
  /// Enforces all three dimensions in order — cancellation, then deadline,
  /// then budget — raising a [ZfaContextAbortedException] that wraps the
  /// matching typed [AppFailure]; a bare [AppFailure] never crosses this
  /// checkpoint (AGENTS.md rule 4). Returns normally when the context is live.
  ///
  /// The order is the contract: a context that is done in more than one
  /// dimension always reports the same, most-specific abort, so a caller can
  /// branch on the variant without worrying about which check happened to run
  /// first (zuraffa_core#73).
  void throwIfCancelled() {
    final failure = _abortFailure();
    if (failure != null) {
      throw ZfaContextAbortedException(failure);
    }
  }

  /// The typed failure this context is done with, or `null` when it is live.
  ///
  /// The same ordered probe [throwIfCancelled] uses, as a value: a caller that
  /// wants the variant without the throw reads this instead of catching.
  AppFailure? get abortFailure => _abortFailure();

  AppFailure? _abortFailure() {
    if (cancellation.isCancelled) {
      return AppFailure.cancelled(
        message: cancellation.reason?.toString() ?? 'Operation cancelled',
      );
    }
    if (isExpired()) {
      return AppFailure.timeout(message: 'Deadline exceeded');
    }
    if (_isBudgetExhausted) {
      return budget.exhaustedFailure();
    }
    return null;
  }

  /// Cleanup context that cannot inherit cancellation, deadline, or budget
  /// poisoning from the parent. Identity, metadata and clock are preserved;
  /// compensation gets a fresh cancellation token, no ledger, unlimited budget
  /// and a bounded 30-second deadline.
  ZfaContext withoutCancellation() => ZfaContext(
    traceId: traceId,
    spanId: spanId,
    deadline: clock.now.add(const Duration(seconds: 30)),
    cancellation: CancellationToken(),
    budget: const CostBudget.unlimited(),
    metadata: metadata,
    clock: clock,
  );

  static int _idCounter = 0;

  static String _newId(DateTime seed, int salt) {
    final micros = seed.microsecondsSinceEpoch;
    final counter = _idCounter++;
    return (micros * 8 + salt * 4 + counter).toRadixString(16).padLeft(16, '0');
  }

  /// Equality is value-based for all dimensions **except** [cancellation] and
  /// [costLedger], which compare by identity. Both are mutable coordination
  /// primitives — [CancellationToken] (like a [Completer]) and the
  /// [ZfaCostLedger] meter — so value-based equality over them would be
  /// unsound: two contexts that are equal at one instant diverge the moment
  /// either the token is cancelled or the ledger records more spend. The
  /// budget compared here is the fixed [_fixedBudget] the context was built
  /// with, not the ledger's live [costSnapshot]. Callers that need value
  /// semantics for those dimensions must compare `cancellation.isCancelled` /
  /// `cancellation.reason` and `budget` explicitly.
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ZfaContext &&
          other.traceId == traceId &&
          other.spanId == spanId &&
          other.deadline == deadline &&
          other.cancellation == cancellation &&
          identical(other.costLedger, costLedger) &&
          other._fixedBudget == _fixedBudget &&
          identical(other.clock, clock) &&
          _mapsEqual(other.metadata, metadata);

  @override
  int get hashCode => Object.hash(
    traceId,
    spanId,
    deadline,
    cancellation,
    costLedger,
    _fixedBudget,
    clock,
    Object.hashAllUnordered(metadata.entries),
  );

  @override
  String toString() =>
      'ZfaContext(traceId: $traceId, spanId: $spanId, '
      'deadline: $deadline, metadata: $metadata)';

  static bool _mapsEqual(Map<String, Object> a, Map<String, Object> b) {
    if (identical(a, b)) return true;
    if (a.length != b.length) return false;
    for (final entry in a.entries) {
      if (!b.containsKey(entry.key) || b[entry.key] != entry.value) {
        return false;
      }
    }
    return true;
  }
}
