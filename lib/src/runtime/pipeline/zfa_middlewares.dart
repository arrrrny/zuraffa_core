import 'package:meta/meta.dart';

import 'package:zuraffa_core/runtime.dart';

/// A deterministic, value-based digest of [intent] (ZFC-007).
///
/// The dedupe layer ([DedupeMiddleware]) keys collapsed intents on this string.
/// [ZorphyIntentBase] is a bare marker with no fields of its own, so the digest
/// combines the intent's [Object.toString] with its [Object.hashCode]: a value
/// type that gives its instances a value-based `toString` **and** `hashCode`
/// (the same contract its `==` already implies) collapses value-equal intents,
/// while a type that overrides neither keys each instance by its identity
/// [Object.hashCode] and so is never *wrongly* coalesced — the safe direction,
/// since a missed collapse only runs the handler twice whereas a wrong one drops
/// a semantically-distinct intent. A `null` intent digests to `'null'`.
String intentDigest(Object? intent) =>
    intent == null ? 'null' : '${intent.toString()}@${intent.hashCode}';

/// A policy gate that denies an intent before the onion runs (ZFC-007).
///
/// [decide] inspects the intent and the ambient [ZfaContext] and returns the
/// typed [AppFailure] to short-circuit with, or `null` to allow the call to
/// proceed to `next`. A denial never reaches the inner layers: the middleware
/// returns an [Err] carrying the policy failure, so the rest of the onion is
/// skipped exactly as a short-circuiting layer does (ZFC-005).
///
/// The middleware holds no state beyond [decide]; the policy decision is the
/// caller's, which keeps the layer deterministic and rewirable only at
/// construction.
///
/// [decide] is called synchronously and must **not** throw: it is expected to
/// return a typed [AppFailure] denial (or `null` to allow). A raw (non-
/// `AppFailure`, non-[ZfaContextAbortedException]) throw from [decide] is
/// normalized by [ZfaPipeline.run] into an [Err] carrying
/// `AppFailure.from(error, stackTrace)` rather than escaping as a raw
/// exception, so the typed-failures-only contract (AGENTS.md rule 4) holds for
/// a gate that throws too.
@immutable
final class PolicyMiddleware<I, O> implements ZfaMiddleware<I, O> {
  /// Creates a gate that consults [decide] on every pass.
  const PolicyMiddleware({required this.decide});

  /// Returns the denial to short-circuit with, or `null` to allow.
  final AppFailure? Function(I intent, ZfaContext context) decide;

  @override
  Future<Result<O, AppFailure>> intercept(
    I input,
    ZfaContext context,
    ZfaNext<I, O> next,
  ) async {
    final denial = decide(input, context);
    if (denial != null) return Err<O, AppFailure>(denial);
    return next(input, context);
  }
}

/// A retry layer that re-runs `next` only on retryable failures (ZFC-007).
///
/// The gate is [AppFailure.isRetryable], optionally narrowed by [retryOn]: an
/// [Ok] is returned at once, and an [Err] is retried **only** when its failure
/// is retryable and [retryOn] accepts it. A failure that is refused is returned
/// immediately — the layer never re-runs an operation that cannot succeed on a
/// second attempt. Retries are bounded by [maxAttempts] (the total number of
/// calls, the first included): the last failure is returned once the budget is
/// spent.
///
/// Between attempts the layer **waits**: [backoff] maps the attempt that just
/// failed (1-based) to a delay, [jitter] spreads that delay deterministically,
/// and a [RateLimitFailure] carrying a `retryAfter` overrides both with the
/// wait the server asked for. The wait runs on [clock] when one is given, and
/// on [ZfaContext.clock] otherwise, through [ZfaClock.sleep] — so a
/// [ZfaVirtualClock] drives a proof with no real timer.
///
/// The cooperative checkpoint [ZfaContext.throwIfCancelled] runs before every
/// attempt, so a cancelled, past-deadline or out-of-budget context unwinds with
/// its typed failure instead of firing another attempt (AGENTS.md rule 4).
@immutable
final class RetryMiddleware<I, O> implements ZfaMiddleware<I, O> {
  /// Creates a retry layer with the given total attempt [maxAttempts] (default
  /// `3`), an optional [backoff] schedule, jitter fraction, [clock] and
  /// [retryOn] gate.
  ///
  /// A budget below `1` would refuse even the first attempt, which is a wiring
  /// mistake, so it is rejected here rather than silently never calling `next`.
  /// [jitter] is a fraction in `0..1`, rejected outside that range for the same
  /// reason: a spread wider than the delay it spreads is not a jitter.
  RetryMiddleware({
    this.maxAttempts = 3,
    this.backoff,
    this.jitter = 0,
    this.clock,
    this.retryOn,
  }) {
    if (maxAttempts < 1) {
      throw ArgumentError.value(
        maxAttempts,
        'maxAttempts',
        'must allow at least one attempt',
      );
    }
    if (jitter < 0 || jitter > 1) {
      throw ArgumentError.value(jitter, 'jitter', 'must be a fraction in 0..1');
    }
  }

  /// The total number of attempts, the first included.
  final int maxAttempts;

  /// The wait after attempt `n` (1-based) failed, or `null` for no wait.
  final Duration Function(int attempt)? backoff;

  /// How much of the [backoff] delay may be jittered, as a fraction in `0..1`.
  ///
  /// The spread is derived from the attempt number, never from `Random()`, so
  /// two runs of the same schedule wait at the same instants and a proof can
  /// pin them.
  final double jitter;

  /// The clock the wait runs on; [ZfaContext.clock] when `null`.
  final ZfaClock? clock;

  /// An optional narrowing of [AppFailure.isRetryable]: a failure is retried
  /// only when it is retryable **and** this returns `true`.
  final bool Function(AppFailure failure)? retryOn;

  @override
  Future<Result<O, AppFailure>> intercept(
    I input,
    ZfaContext context,
    ZfaNext<I, O> next,
  ) async {
    Result<O, AppFailure>? last;
    for (var attempt = 0; attempt < maxAttempts; attempt++) {
      context.throwIfCancelled();
      final current = await next(input, context);
      last = current;
      switch (current) {
        case Ok<O, AppFailure>():
          return current;
        case Err<O, AppFailure>(:final failure):
          if (!failure.isRetryable) return current;
          final narrowed = retryOn;
          if (narrowed != null && !narrowed(failure)) return current;
          if (attempt + 1 < maxAttempts) {
            context.throwIfCancelled();
            final delay = _delayFor(failure, attempt + 1);
            final deadline = context.deadline;
            final remaining = deadline == null
                ? delay
                : deadline.difference(context.clock.now);
            final wait = remaining < delay ? remaining : delay;
            if (wait > Duration.zero) {
              await (clock ?? context.clock).sleep(wait);
            }
          }
      }
    }
    return last!;
  }

  /// The wait before the next attempt, after [attempt] (1-based) failed.
  ///
  /// A rate limit that names a `retryAfter` wins over the schedule: the server's
  /// answer is the wait. Otherwise [backoff] is asked, then spread by [jitter].
  ///
  /// A zero [jitter] needs no early return: the spread below is exactly `1` then,
  /// so the arithmetic already answers [backoff] unchanged. The branch that used
  /// to short-circuit it was removed under zuraffa_core#311 — no test can
  /// distinguish it from the arithmetic, which made it a permanent mutant.
  Duration _delayFor(AppFailure failure, int attempt) {
    if (failure is RateLimitFailure) {
      final asked = failure.retryAfter;
      if (asked != null) return asked;
    }
    final base = backoff?.call(attempt) ?? Duration.zero;
    final fraction = _jitterFraction(attempt);
    final micros = base.inMicroseconds * (1 + jitter * (fraction * 2 - 1));
    return Duration(microseconds: micros.round());
  }

  /// The largest seed [_jitterSeed] can answer.
  static const int _maxSeed = 0xffffffff;

  /// A stable fraction in `0..1` for [attempt]: 32-bit integer arithmetic, so
  /// it is identical across processes and runs on a runtime.
  ///
  /// On the web `int` is a JS number and the FNV product below exceeds 2^53,
  /// so the product rounds: the seed is still stable there, but not guaranteed
  /// to equal the VM's. The jitter needs stability across runs, which this
  /// keeps; it does not need one seed shared by every platform.
  static double _jitterFraction(int attempt) => _jitterSeed(attempt) / _maxSeed;

  /// A stable 32-bit seed of [attempt] (FNV-1a), the determinism the jitter
  /// needs.
  static int _jitterSeed(int attempt) =>
      ((0x811c9dc5 ^ attempt) * 0x01000193) & _maxSeed;
}

/// A telemetry tap that reports the outcome of every pass (ZFC-007).
///
/// [onEvent] is called with `'start'` before `next` runs, then with `'ok'` when
/// the inner layer produced an [Ok] or `'error'` when it produced an [Err]. The
/// layer is a pure observer: it returns the inner result unchanged and never
/// rewrites it. A `null` [onEvent] (the default) makes the layer a no-op, so an
/// un-instrumented pipeline pays only the indirection.
///
/// [instrumentation] is the structured half (zuraffa_core#346): when given, one
/// OTel span record is emitted per pass with [name], the outcome as status and
/// attributes, the measured duration, and the context's trace/span identity. It
/// is independent of [onEvent], so a host can keep the string tap, the
/// structured span, or both.
@immutable
final class TelemetryMiddleware<I, O> implements ZfaMiddleware<I, O> {
  /// Creates a tap that reports to [onEvent] and [instrumentation], each
  /// optional, naming its span [name].
  const TelemetryMiddleware({
    this.onEvent,
    this.instrumentation,
    this.name = 'pipeline',
  });

  /// Receives `'start'`, then `'ok'` or `'error'`, with the ambient context.
  final void Function(String event, ZfaContext context)? onEvent;

  /// Receives one structured span record per pass, or `null` for none.
  final TelemetryInstrumentation? instrumentation;

  /// The middleware name stamped on the emitted span's attributes.
  final String name;

  @override
  Future<Result<O, AppFailure>> intercept(
    I input,
    ZfaContext context,
    ZfaNext<I, O> next,
  ) async {
    onEvent?.call('start', context);
    final started = context.clock.now;
    try {
      final result = await next(input, context);
      final ok = result is Ok<O, AppFailure>;
      onEvent?.call(ok ? 'ok' : 'error', context);
      instrumentation?.record(
        zfaContextSpanRecord(
          name: 'zfa.pipeline',
          context: context,
          elapsed: context.clock.now.difference(started),
          status: ok ? TelemetryStatus.ok : TelemetryStatus.error,
          attributes: <String, Object?>{
            'middleware': name,
            'outcome': ok ? 'ok' : 'error',
          },
        ),
      );
      return result;
    } on Object {
      // A raw throw from an inner layer (or the handler) is a fault the tap
      // still observes: report it as the error pass it would have produced
      // before it escapes, then rethrow so [ZfaPipeline.run] can normalize it
      // into an [Err] (zuraffa_core#666).
      onEvent?.call('error', context);
      instrumentation?.record(
        zfaContextSpanRecord(
          name: 'zfa.pipeline',
          context: context,
          elapsed: context.clock.now.difference(started),
          status: TelemetryStatus.error,
          attributes: <String, Object?>{'middleware': name, 'outcome': 'error'},
        ),
      );
      rethrow;
    }
  }
}

/// A dedupe layer that collapses concurrent identical intents (ZFC-007).
///
/// The layer keys each pass on [intentDigest] of the intent (or on [digest]
/// when one is supplied). While a call for a key is in flight, a second pass
/// with the same key **coalesces onto that in-flight future** instead of
/// running `next` again — the duplicate is collapsed. The key is dropped once
/// the call settles, so a later, sequential identical intent runs afresh: the
/// guarantee is *in-flight* deduplication, not a permanent result cache.
///
/// The layer is stateful (the in-flight map) but single-keyed per digest, and
/// the map is mutated only on the synchronous path before the future settles,
/// so two pipelines built from the same instance still coalesce by key.
final class DedupeMiddleware<I, O> implements ZfaMiddleware<I, O> {
  /// Creates a dedupe layer keyed on [digest], defaulting to [intentDigest].
  DedupeMiddleware({String Function(I intent)? digest})
    : _digest = digest ?? intentDigest;

  final String Function(I intent) _digest;

  final Map<String, Future<Result<O, AppFailure>>> _inFlight =
      <String, Future<Result<O, AppFailure>>>{};

  @override
  Future<Result<O, AppFailure>> intercept(
    I input,
    ZfaContext context,
    ZfaNext<I, O> next,
  ) {
    final key = _digest(input);
    final existing = _inFlight[key];
    if (existing != null) return existing;
    final future = next(input, context);
    _inFlight[key] = future;
    // `whenComplete` returns a NEW future that re-throws the inner error; if it
    // is discarded, a handler that *throws* (including a typed AppFailure from a
    // throwIfCancelled checkpoint) surfaces an Unhandled exception at the isolate
    // level in addition to the caller's Err. The caller still holds `future`, so
    // mark the derived future's errors handled rather than leaving them unheard.
    future.whenComplete(() => _inFlight.remove(key)).ignore();
    return future;
  }
}
