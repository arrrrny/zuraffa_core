import 'package:meta/meta.dart';

import 'cancellation_token.dart';
import 'cost_budget.dart';
import 'cost_ledger.dart';
import 'zfa_clock.dart';
import 'zfa_market_context.dart';
import 'zfa_principal.dart';
import '../failure/app_failure.dart';
import '../service/zfa_services.dart';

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
/// a fresh span id from the same [idSource], the same trace id, an inherited
/// (never extended) deadline, a child cancellation token, and the same budget
/// (through the same ledger). This is the value that flows through the runtime
/// so cancellation, deadlines and budget are enforced at async boundaries.
///
/// Identity never aliases across levels: a root [spanId] is always distinct
/// from its [traceId] (a root span is a span), and every derived child mints a
/// fresh span from [idSource].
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
    this.market,
    this.clock = const ZfaSystemClock(),
    this.ids,
    this.principal = const ZfaPrincipal(),
  }) : _fixedBudget = budget;

  /// A fresh root context.
  ///
  /// Every dimension is optional: [traceId] pins the trace identity, [ids]
  /// supplies the identity generator (defaults to one bound to [clock]),
  /// [cancellation] supplies a pre-built token tree, [clock] pins the time
  /// source (proofs pass a [ZfaVirtualClock]), and [deadline] / [budget] bound
  /// the work. [costLedger] supplies the meter the work spends through: when
  /// given, it owns [budget] — a [budget] passed beside it is only the fixed
  /// value this context compares by, not the limit enforced. Omitted
  /// dimensions are minted fresh: a new trace id, a fresh span id that never
  /// equals it, no deadline, a fresh root cancellation token, an unlimited
  /// budget, the system clock, empty metadata and an anonymous [principal].
  ///
  /// Identity is a function of [clock] and [ids] — never of the wall clock —
  /// so two roots built under the same pinned virtual clock and the same id
  /// source mint identical ids, which is what makes a proof reproducible
  /// (zuraffa_core#155).
  ///
  /// **Uniqueness is the clock's, not the kernel's.** With no [ids], the
  /// default source derives each id from `[clock].now` alone, so two roots
  /// constructed in the same clock tick share one identity. A caller that
  /// needs guaranteed-unique roots — a fan-out, a per-request handler —
  /// supplies a [RandomIdService], the same host-owned provider that carries
  /// cross-isolate uniqueness.
  factory ZfaContext.root({
    String? traceId,
    DateTime? deadline,
    CancellationToken? cancellation,
    CostBudget? budget,
    ZfaCostLedger? costLedger,
    ZfaClock? clock,
    RandomIdService? ids,
    Map<String, Object>? metadata,
    ZfaMarketContext? market,
    ZfaPrincipal? principal,
  }) {
    final resolvedClock = clock ?? const ZfaSystemClock();
    // The identity source is bound to the SAME clock the context carries, so a
    // proof under a virtual clock mints reproducible ids and the wall clock is
    // never consulted for identity (zuraffa_core#155).
    final resolvedIds = ids ?? _ClockSequenceIds(resolvedClock);
    final resolvedTraceId = traceId ?? resolvedIds.nextId();
    return ZfaContext(
      traceId: resolvedTraceId,
      spanId: _freshSpanId(resolvedIds, resolvedTraceId),
      deadline: deadline,
      cancellation: cancellation ?? CancellationToken(),
      budget: budget ?? costLedger?.limits ?? const CostBudget.unlimited(),
      costLedger: costLedger,
      clock: resolvedClock,
      ids: resolvedIds,
      metadata: Map<String, Object>.unmodifiable(
        metadata ?? const <String, Object>{},
      ),
      market: market,
      principal: principal ?? const ZfaPrincipal(),
    );
  }

  /// The trace identity this context belongs to.
  ///
  /// Opaque: the default source mints 16-character hex, and a supplied
  /// [RandomIdService] defines its own shape.
  final String traceId;

  /// The span identity within [traceId].
  ///
  /// Opaque like [traceId], and always distinct from it: a root span is a
  /// span, never a copy of the trace it belongs to (zuraffa_core#155).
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

  /// The market this context runs in (#347), or `null` when the host supplies
  /// none.
  ///
  /// Language, country, currency, time zone and text direction arrive as one
  /// decoupled value ([ZfaMarketContext]) instead of being inferred from each
  /// other: a translation catalog is keyed by language while settlement and
  /// formatting are keyed by market.
  final ZfaMarketContext? market;

  /// Who this context acts for (zuraffa_core#346).
  ///
  /// Anonymous by default; a child scope may replace it ([child]'s
  /// `principal`), which is how a profile switch or a service identity is
  /// applied to one branch of the context tree without touching its siblings.
  final ZfaPrincipal principal;

  /// Deterministic time source observed at this context boundary.
  final ZfaClock clock;

  /// The generator this context mints identities from, or `null` when it was
  /// constructed without one.
  ///
  /// [ZfaContext.root] always supplies one — bound to the [clock] it was given
  /// — so every identity derived from a root is reproducible under a pinned
  /// clock. A directly constructed context may leave it `null` and mint from
  /// the isolate default instead.
  final RandomIdService? ids;

  /// The generator [child] and [ZfaContext.root] mint identities from.
  ///
  /// A conforming [RandomIdService] never issues the same id twice, so sibling
  /// spans stay distinct without any isolate-global counter; cross-isolate
  /// uniqueness is the host's by supplying the provider (a Layer 3
  /// implementation of [RandomIdService]).
  RandomIdService get idSource => ids ?? _isolateIdSource;

  /// The isolate-wide source a directly constructed context falls back to.
  ///
  /// One instance, not one per context, so two contexts built from the same
  /// dimensions stay equal (equality compares the source by identity) while
  /// their child spans still advance through one sequence.
  static final RandomIdService _isolateIdSource = _ClockSequenceIds(
    const ZfaSystemClock(),
  );

  /// Derives a child context: a fresh [spanId] under the same [traceId], the
  /// same (never extended) [deadline], a child of [cancellation], the same
  /// [costLedger] — and therefore the same [budget] — [metadata] merged over the
  /// parent's, the same [market], the same [clock], and [principal] when given
  /// (the parent's otherwise).
  ZfaContext child({Map<String, Object>? metadata, ZfaPrincipal? principal}) {
    return ZfaContext(
      traceId: traceId,
      spanId: _freshSpanId(idSource, traceId),
      deadline: deadline,
      cancellation: cancellation.newChild(),
      budget: _fixedBudget,
      costLedger: costLedger,
      metadata: Map<String, Object>.unmodifiable(<String, Object>{
        ...this.metadata,
        ...?metadata,
      }),
      market: market,
      clock: clock,
      ids: ids,
      principal: principal ?? this.principal,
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
      throw ZfaContextAbortedException(failure, stackTrace: StackTrace.current);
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
  /// poisoning from the parent. Identity, metadata, market and clock are
  /// preserved; compensation gets a fresh cancellation token, no ledger,
  /// unlimited budget and a bounded 30-second deadline.
  ZfaContext withoutCancellation() => ZfaContext(
    traceId: traceId,
    spanId: spanId,
    deadline: clock.now.add(const Duration(seconds: 30)),
    cancellation: CancellationToken(),
    budget: const CostBudget.unlimited(),
    metadata: metadata,
    market: market,
    clock: clock,
    ids: ids,
    principal: principal,
  );

  /// A fresh span id that never aliases its [traceId].
  ///
  /// A conforming [RandomIdService] issues each id at most once, so the guard
  /// only fires for a degenerate source — but even then a root span is a span,
  /// never a copy of the trace it belongs to (zuraffa_core#155).
  static String _freshSpanId(RandomIdService source, String traceId) {
    final next = source.nextId();
    return next == traceId ? 'span-$next' : next;
  }

  /// Equality is value-based for all dimensions **except** [cancellation],
  /// [costLedger], [clock] and [idSource], which compare by identity.
  /// [cancellation] and [costLedger] are mutable coordination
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
          other.market == market &&
          identical(other.clock, clock) &&
          identical(other.idSource, idSource) &&
          other.principal == principal &&
          _mapsEqual(other.metadata, metadata);

  @override
  int get hashCode => Object.hash(
    traceId,
    spanId,
    deadline,
    cancellation,
    costLedger,
    _fixedBudget,
    market,
    clock,
    idSource,
    principal,
    Object.hashAllUnordered(
      metadata.entries.map((entry) => Object.hash(entry.key, entry.value)),
    ),
  );

  @override
  String toString() =>
      'ZfaContext(traceId: $traceId, spanId: $spanId, '
      'deadline: $deadline, metadata: $metadata, market: $market)';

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

/// The kernel's default [RandomIdService]: ids derived from a [ZfaClock].
///
/// The derivation is pure integer arithmetic over the clock instant plus a
/// per-instance slot, so two contexts under one pinned instant mint identical
/// ids — the reproducibility a proof needs — while contexts built as real time
/// advances mint distinct ones. Nothing here reads the wall clock directly, and
/// nothing depends on isolate-global mutable state: uniqueness across isolates
/// is a host concern, supplied through [ZfaContext.ids].
final class _ClockSequenceIds implements RandomIdService {
  _ClockSequenceIds(this._clock);

  final ZfaClock _clock;
  int _issued = 0;

  @override
  String nextId() =>
      (BigInt.from(_clock.now.microsecondsSinceEpoch) * BigInt.from(8) +
              BigInt.from(_issued++))
          .toRadixString(16)
          .padLeft(16, '0');
}
