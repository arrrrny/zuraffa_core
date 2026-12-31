import 'dart:async';

import 'package:zorphy_annotation/zorphy_annotation.dart';

import '../../runtime/context/zfa_context.dart';
import '../../runtime/failure/app_failure.dart';
import '../../runtime/failure/result.dart';
import '../../runtime/pipeline/zfa_middleware.dart';
import '../../runtime/pipeline/zfa_middlewares.dart' show intentDigest;
import '../canonical_json.dart';
import 'cache_policy.dart';

/// Decodes untrusted wire data into the intent type [I] under a [ZorphyWireMode].
///
/// A generated union's `fromWire` has exactly this shape (the named `mode`
/// parameter), so `CachePolicy.fromWire` — or any entity codec — can be passed
/// directly as a middleware's [ZfaStoreCacheMiddleware.decode].
typedef ZfaCacheDecoder<I> = ZorphyBoundaryResult<I> Function(
  Map<String, Object?> raw,
  ZorphyWireMode mode,
);

/// A read-through cache layer for a [ZfaStore] pipeline (ZFC-009).
///
/// The middleware applies a [CachePolicy] to every pass and enforces the
/// configured [ZorphyWireMode] at the trust boundary:
///
/// - **Cache policy** — [intercept] runs the onion according to the policy. The
///   `switch` over the policy is exhaustive (zero default arms), so a new
///   [CachePolicy] variant cannot be added without this layer revisiting it.
/// - **Wire-mode ingress** — [decodeIngress] decodes untrusted wire data with
///   the configured [mode]. [ZorphyWireMode.strict] rejects any key the target
///   type does not declare (a `BoundaryViolationFailure`); a
///   [ZorphyWireMode.tolerant] decode ignores the additive unknown key.
///
/// Only successful (`Ok`) results are cached; a failed load is never stored, so
/// a later call retries the source. The cache key is the canonical
/// `(principal, market, intentDigest)` triple — the same value-based intent
/// digest the dedupe layer uses, scoped by the acting principal and market —
/// so value-equal intents from the same principal and market share an entry
/// while a different principal or market never does (no cross-tenant bleed
/// through a shared middleware instance, issue #628).
///
/// The layer is stateful (the cache map) but, like [DedupeMiddleware], mutates
/// it only on the synchronous path before a future settles, so two pipelines
/// built from the same instance share one cache.
final class ZfaStoreCacheMiddleware<I, O> implements ZfaMiddleware<I, O> {
  /// Creates a cache layer over [policy], decoding wire with [decode] under
  /// [mode] (default [ZorphyWireMode.tolerant]).
  ///
  /// [clock] supplies "now" for TTL / maxAge checks when provided; otherwise
  /// each pass reads [ZfaContext.clock], so a virtual clock drives expiry.
  /// [onRefreshError] observes a background revalidation failure; omitted, the
  /// failure stays quiet.
  ZfaStoreCacheMiddleware({
    required this.policy,
    required this.decode,
    this.mode = ZorphyWireMode.tolerant,
    this.clock,
    this.onRefreshError,
    this.maxEntries = 256,
    String Function(I intent)? digest,
  }) : _digest = digest ?? intentDigest {
    if (maxEntries < 1) {
      throw ArgumentError.value(
        maxEntries,
        'maxEntries',
        'must be at least 1: a zero-capacity cache could never serve a hit',
      );
    }
  }

  /// The cache strategy this layer applies.
  final CachePolicy policy;

  /// The wire-decoding function used at ingress.
  final ZfaCacheDecoder<I> decode;

  /// The wire mode enforced at the trust boundary.
  final ZorphyWireMode mode;

  /// An explicitly injected "now" source, or `null` to read the context clock.
  final DateTime Function()? clock;

  /// Observes a background revalidation failure, or `null` to keep it quiet.
  ///
  /// The hook sees the thrown error (a `StateError` from a bad decode, not
  /// only a transport failure), so a permanently failing refresh can be
  /// logged instead of looking exactly like a healthy one.
  final void Function(Object error, StackTrace stack)? onRefreshError;

  final String Function(I intent) _digest;

  /// The maximum number of entries the cache holds; the least recently stored
  /// entry is evicted on overflow, so a long-lived middleware over an unbounded
  /// key space cannot grow without bound.
  final int maxEntries;

  final Map<String, _CacheEntry<O>> _cache = <String, _CacheEntry<O>>{};

  /// Keys with a background revalidation in flight, so concurrent stale reads
  /// of one key share a single refresh instead of fanning out.
  final Set<String> _refreshing = <String>{};

  /// Bumped by [clear]: a refresh that started before the clear must not
  /// store its result into the emptied cache. A final holder keeps the
  /// generation identity stable while the counter moves.
  final _CacheGeneration _generation = _CacheGeneration();

  /// Decodes untrusted [raw] wire data into [I] under the configured [mode].
  ///
  /// A successful decode is an [Ok] carrying the intent; a boundary failure is
  /// an [Err] carrying a [BoundaryViolationFailure] whose violations describe
  /// every field that did not match — so a [ZorphyWireMode.strict] decode
  /// surfaces an unknown key instead of silently dropping it (AGENTS.md rule 4
  /// — the failure is typed, never a raw exception across the wire).
  Result<I, AppFailure> decodeIngress(Map<String, Object?> raw) {
    final decoded = decode(raw, mode);
    return decoded.fold<Result<I, AppFailure>>(
      (value) => Result<I, AppFailure>.ok(value),
      (error) => Result<I, AppFailure>.err(
        AppFailure.boundaryViolation(
          message: 'Cache ingress decode failed for ${error.targetType}',
          violations: error.violations,
        ),
      ),
    );
  }

  /// The cache key for [input] under [context]: the canonical
  /// `(principal, market, intentDigest)` triple, so two principals or two
  /// markets never share a cache slot or an in-flight refresh (issue #628).
  /// Canonical JSON keeps the key unambiguous — no delimiter in a principal or
  /// market id can forge a collision.
  String _cacheKey(I input, ZfaContext context) => zfaCanonicalJson(<Object?>[
    context.principal.toWire(),
    context.market?.toWire(),
    _digest(input),
  ]);

  @override
  Future<Result<O, AppFailure>> intercept(
    I input,
    ZfaContext context,
    ZfaNext<I, O> next,
  ) async {
    final key = _cacheKey(input, context);
    // The instant comes from the context's clock unless one was injected, so a
    // ZfaVirtualClock drives expiry instead of the wall clock.
    DateTime now() => clock?.call() ?? context.clock.now;
    // The exhaustive policy switch (ZFC-009): no default arm.
    switch (policy) {
      case NoCachePolicy():
        return next(input, context);
      case CacheFirstPolicy(:final ttl):
        final hit = _fresh(key, ttl, now());
        if (hit != null) return hit;
        final result = await next(input, context);
        _remember(key, result, now());
        return result;
      case NetworkFirstPolicy(:final ttl):
        final result = await next(input, context);
        switch (result) {
          case Ok<O, AppFailure>():
            _remember(key, result, now());
            return result;
          case Err<O, AppFailure>(:final failure):
            // Only a retryable failure may fall back to stale data; an auth
            // revocation, cancellation, policy denial or boundary violation
            // must surface instead of being masked.
            if (!failure.isRetryable) return result;
            return _fresh(key, ttl, now()) ?? result;
        }
      case StaleWhileRevalidatePolicy(:final maxAge):
        final cached = _cache[key];
        if (cached == null || !_within(cached.storedAt, maxAge, now())) {
          final result = await next(input, context);
          _remember(key, result, now());
          return result;
        }
        // An aborted context must not be served a stale value as success and
        // must not start a refresh on a dead token (issue #688).
        final abort = context.abortFailure;
        if (abort != null) return Result<O, AppFailure>.err(abort);
        // A stale hit is a use: move the entry to the young end so eviction is
        // LRU, not FIFO by store time. The stored instant is kept, so maxAge
        // is not refreshed by a read.
        _cache
          ..remove(key)
          ..[key] = cached;
        // Serve the cached value at once, then revalidate in the background.
        // One refresh per key is in flight at a time, so N concurrent stale
        // reads fan out one refresh, not N. The refresh runs on a context
        // decoupled from this request's cancellation token, so a caller that
        // dies mid-refresh cannot kill a shared revalidation; a failure is
        // routed to [onRefreshError] instead of escaping as an unhandled
        // error, and an Err is not cached, so the stale entry survives.
        if (_refreshing.add(key)) {
          unawaited(
            _refresh(key, input, context.withoutCancellation(), next, now),
          );
        }
        return Ok<O, AppFailure>(cached.value);
    }
  }

  /// Revalidates [key] in the background, then releases its in-flight slot.
  ///
  /// The whole call sits inside the `try`, so a synchronous throw from [next]
  /// is reported like an asynchronous one instead of escaping the stale serve.
  ///
  /// The slot is released only when this refresh still owns the current
  /// generation: a refresh started before a [clear] must not release the slot
  /// of the newer refresh for the same key, or the next stale read would fan
  /// out a third refresh instead of coalescing (issue #688).
  Future<void> _refresh(
    String key,
    I input,
    ZfaContext context,
    ZfaNext<I, O> next,
    DateTime Function() now,
  ) async {
    final generation = _generation.value;
    try {
      final result = await next(input, context);
      if (generation == _generation.value) _remember(key, result, now());
    } on Object catch (error, stack) {
      onRefreshError?.call(error, stack);
    } finally {
      if (generation == _generation.value) _refreshing.remove(key);
    }
  }

  /// A fresh (`Ok`) cache hit for [key], or `null` on a miss / expiry.
  Result<O, AppFailure>? _fresh(String key, Duration? ttl, DateTime now) {
    final entry = _cache[key];
    if (entry == null) return null;
    if (ttl != null && !_within(entry.storedAt, ttl, now)) return null;
    // A hit is a use: move the entry to the young end so eviction is LRU,
    // not FIFO by store time. The stored instant is kept, so the TTL is not
    // refreshed by a read.
    _cache
      ..remove(key)
      ..[key] = entry;
    return Ok<O, AppFailure>(entry.value);
  }

  /// Stores [result]'s value when it is an [Ok]; an [Err] is never cached.
  ///
  /// A stored key moves to the young end, and the oldest entries are evicted
  /// until the cache fits [maxEntries].
  void _remember(String key, Result<O, AppFailure> result, DateTime now) {
    result.fold<void>((value) {
      _cache
        ..remove(key)
        ..[key] = _CacheEntry<O>(value, now);
      while (_cache.length > maxEntries) {
        _cache.remove(_cache.keys.first);
      }
    }, (_) {});
  }

  /// Drops every cached entry and the in-flight refresh slots. A caller that
  /// knows the source changed can force the next pass to reload instead of
  /// serving a stale value; a refresh still in flight at that moment must not
  /// re-populate the cache afterwards, which [_generation] enforces.
  void clear() {
    _cache.clear();
    _refreshing.clear();
    _generation.value++;
  }

  /// Whether [storedAt] is no older than [window] at [now].
  ///
  /// A backward clock ([now] before [storedAt], a negative age) is not within
  /// the window: the old `age <= window` treated a negative age as fresh and
  /// kept serving the entry forever (issue #688).
  bool _within(DateTime storedAt, Duration window, DateTime now) {
    final age = now.difference(storedAt);
    return !age.isNegative && age <= window;
  }
}

/// A cached value paired with the instant it was stored.
///
/// Hand-written rather than a Zorphy value archetype because its payload is an
/// unconstrained type parameter [O], which the archetype surface cannot declare
/// as a field type, and because the emitted contract suite for a part is a
/// SEPARATE library that cannot address a library-private class. The entry is
/// also a transient carrier the middleware never compares, so there is no
/// hand-written equality to hand over to the generator.
@immutable
final class _CacheEntry<O> {
  const _CacheEntry(this.value, this.storedAt);

  final O value;
  final DateTime storedAt;
}

/// The mutable counter behind [ZfaStoreCacheMiddleware.clear].
final class _CacheGeneration {
  int value = 0;
}
