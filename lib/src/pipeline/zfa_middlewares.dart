import 'package:meta/meta.dart';

import '../context/zfa_context.dart';
import '../failure/app_failure.dart';
import '../failure/result.dart';
import 'zfa_middleware.dart';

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
/// `AppFailure`) throw from [decide] escapes [ZfaPipeline.run]'s `on AppFailure`
/// boundary as a raw exception, breaking the typed-failures-only contract.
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
/// The gate is [AppFailure.isRetryable]: an [Ok] is returned at once, and an
/// [Err] is retried **only** when its failure is retryable. A non-retryable
/// failure is returned immediately — the layer never re-runs an operation that
/// cannot succeed on a second attempt. Retries are bounded by [maxAttempts]
/// (the total number of calls, the first included): the last failure is
/// returned once the budget is spent.
///
/// The cooperative checkpoint [ZfaContext.throwIfCancelled] runs before every
/// attempt, so a cancelled, past-deadline or out-of-budget context unwinds with
/// its typed failure instead of firing another attempt (AGENTS.md rule 4).
@immutable
final class RetryMiddleware<I, O> implements ZfaMiddleware<I, O> {
  /// Creates a retry layer with the given total attempt [maxAttempts] (default
  /// `3`).
  ///
  /// A budget below `1` would refuse even the first attempt, which is a wiring
  /// mistake, so it is rejected here rather than silently never calling `next`.
  RetryMiddleware({this.maxAttempts = 3}) {
    if (maxAttempts < 1) {
      throw ArgumentError.value(
        maxAttempts,
        'maxAttempts',
        'must allow at least one attempt',
      );
    }
  }

  /// The total number of attempts, the first included.
  final int maxAttempts;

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
      }
    }
    return last!;
  }
}

/// A telemetry tap that reports the outcome of every pass (ZFC-007).
///
/// [onEvent] is called with `'start'` before `next` runs, then with `'ok'` when
/// the inner layer produced an [Ok] or `'error'` when it produced an [Err]. The
/// layer is a pure observer: it returns the inner result unchanged and never
/// rewrites it. A `null` [onEvent] (the default) makes the layer a no-op, so an
/// un-instrumented pipeline pays only the indirection.
@immutable
final class TelemetryMiddleware<I, O> implements ZfaMiddleware<I, O> {
  /// Creates a tap that reports to [onEvent], or a no-op when it is `null`.
  const TelemetryMiddleware({this.onEvent});

  /// Receives `'start'`, then `'ok'` or `'error'`, with the ambient context.
  final void Function(String event, ZfaContext context)? onEvent;

  @override
  Future<Result<O, AppFailure>> intercept(
    I input,
    ZfaContext context,
    ZfaNext<I, O> next,
  ) async {
    onEvent?.call('start', context);
    final result = await next(input, context);
    onEvent?.call(result is Ok<O, AppFailure> ? 'ok' : 'error', context);
    return result;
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
@immutable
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
