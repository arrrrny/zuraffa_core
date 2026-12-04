import 'package:meta/meta.dart';

import 'package:zuraffa_core/runtime.dart';
import 'zfa_clock.dart';

/// The ambient execution context carried across an operation (ZFC-003).
///
/// A [ZfaContext] bundles the four cross-cutting concerns every async boundary
/// in the kernel observes: distributed-tracing identity ([traceId] / [spanId]),
/// a [deadline], a cooperative [CancellationToken] tree, and a [CostBudget].
/// It also carries free-form [metadata] for correlation.
///
/// Contexts are immutable and hierarchical: [child] derives a new context with
/// a fresh span id, the same trace id, an inherited (never extended) deadline,
/// a child cancellation token, and the same budget. This is the value that
/// flows through the runtime so cancellation, deadlines and budget are enforced
/// at async boundaries.
@immutable
class ZfaContext {
  /// A root context with the given identity, deadline, cancellation and budget.
  const ZfaContext({
    required this.traceId,
    required this.spanId,
    required this.deadline,
    required this.cancellation,
    required this.budget,
    this.metadata = const <String, Object>{},
    this.clock = const ZfaSystemClock(),
  });

  /// A fresh root context: new trace/span ids, no deadline, a fresh root
  /// cancellation token, an unlimited budget and empty metadata.
  factory ZfaContext.root({DateTime? deadline, CostBudget? budget}) {
    final now = DateTime.now();
    return ZfaContext(
      traceId: _newId(now, 0),
      spanId: _newId(now, 1),
      deadline: deadline,
      cancellation: CancellationToken(),
      budget: budget ?? const CostBudget.unlimited(),
      clock: const ZfaSystemClock(),
    );
  }

  final String traceId;
  final String spanId;
  final DateTime? deadline;
  final CancellationToken cancellation;
  final CostBudget budget;
  final Map<String, Object> metadata;

  /// Deterministic time source observed at this context boundary.
  final ZfaClock clock;

  /// Derives a child context: a fresh [spanId] under the same [traceId], the
  /// same (never extended) [deadline], a child of [cancellation], the same
  /// [budget], and [metadata] merged over the parent's.
  ZfaContext child({Map<String, Object>? metadata}) {
    return ZfaContext(
      traceId: traceId,
      spanId: _newId(DateTime.now(), 2),
      deadline: deadline,
      cancellation: cancellation.newChild(),
      budget: budget,
      metadata: <String, Object>{...this.metadata, ...?metadata},
      clock: clock,
    );
  }

  /// Whether the deadline has passed at [now] (defaults to [DateTime.now]).
  bool isExpired([DateTime? now]) {
    final at = now ?? DateTime.now();
    return deadline != null && !at.isBefore(deadline!);
  }

  /// Whether this context is cancelled, its deadline has passed, or its budget
  /// is exhausted.
  bool get isDone =>
      cancellation.isCancelled || isExpired() || budget.isExhausted;

  /// The cooperative checkpoint for an async boundary (ZFC-003).
  ///
  /// Enforces all three dimensions in order — cancellation, then deadline,
  /// then budget — throwing the matching typed [AppFailure] and never a raw
  /// exception (AGENTS.md rule 4). Returns normally when the context is live.
  ///
  /// The order is the contract: a context that is done in more than one
  /// dimension always reports the same, most-specific abort, so a caller can
  /// branch on the variant without worrying about which check happened to run
  /// first (zuraffa_core#73).
  void throwIfCancelled() {
    cancellation.throwIfCancelled();
    if (isExpired()) {
      throw AppFailure.timeout(message: 'Deadline exceeded');
    }
    budget.throwIfExhausted();
  }

  /// The retired spelling of [throwIfCancelled] (zuraffa_core#73).
  ///
  /// Kept as a `@Deprecated` alias so the existing kernel call sites and every
  /// downstream caller keep compiling; it is the identical guard, so the two
  /// spellings can never drift. Prefer [throwIfCancelled] — it is the name the
  /// generated use-case body emits.
  @Deprecated('Use throwIfCancelled instead (zuraffa_core#73).')
  void throwIfDone() => throwIfCancelled();

  /// Cleanup context that cannot inherit cancellation, deadline, or budget
  /// poisoning from the parent. Identity, metadata and clock are preserved;
  /// compensation gets a fresh cancellation token, unlimited budget and a
  /// bounded 30-second deadline.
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

  /// Equality is value-based for all dimensions **except** [cancellation],
  /// which compares by identity. [CancellationToken] is a mutable coordination
  /// primitive (like a [Completer]) — value-based equality over its
  /// `(isCancelled, reason)` would be unsound because two tokens that are
  /// equal at one instant diverge the moment either is cancelled. Callers
  /// that need value semantics for the cancellation dimension must compare
  /// `cancellation.isCancelled` and `cancellation.reason` explicitly.
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ZfaContext &&
          other.traceId == traceId &&
          other.spanId == spanId &&
          other.deadline == deadline &&
          other.cancellation == cancellation &&
          other.budget == budget &&
          identical(other.clock, clock) &&
          _mapsEqual(other.metadata, metadata);

  @override
  int get hashCode => Object.hash(
    traceId,
    spanId,
    deadline,
    cancellation,
    budget,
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
