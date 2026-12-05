import 'package:zorphy_annotation/zorphy_annotation.dart';

part 'cache_policy.zorphy.dart';

/// A closed set of cache strategies for a [ZfaStoreCacheMiddleware] (ZFC-009).
///
/// The union is `sealed` (generated), so a `switch` over it is exhaustive with
/// **zero default arms** — a new policy cannot be added without every consumer
/// revisiting its `switch`. Variants are built through the generated redirecting
/// factories (`CachePolicy.noCache()`, `CachePolicy.cacheFirst(…)`, …).
///
/// The variants model the four standard read-through strategies:
/// - [NoCachePolicy] — never read or write the cache; every call hits the source.
/// - [CacheFirstPolicy] — serve a fresh cached value, otherwise load and cache it.
/// - [NetworkFirstPolicy] — load from the source, falling back to a fresh cached
///   value when the source fails.
/// - [StaleWhileRevalidatePolicy] — serve the cached value (even past its TTL,
///   within [StaleWhileRevalidatePolicy.maxAge]) while the cache revalidates.
@ZorphyUnion()
@immutable
abstract class $CachePolicy {
  /// Bypasses the cache entirely: every read goes to the source.
  factory $CachePolicy.noCache() = $NoCachePolicy;

  /// Serves a fresh cached value, loading and caching it on a miss.
  ///
  /// A `null` [ttl] means the cached value never expires.
  factory $CachePolicy.cacheFirst({Duration? ttl}) = $CacheFirstPolicy;

  /// Loads from the source, falling back to a fresh cached value on failure.
  ///
  /// A `null` [ttl] means the cached value never expires.
  factory $CachePolicy.networkFirst({Duration? ttl}) = $NetworkFirstPolicy;

  /// Serves the cached value within [maxAge] while revalidating the cache.
  ///
  /// The cached value is served even when past its freshness window, as long as
  /// it is no older than [maxAge]; a revalidation runs to refresh the entry for
  /// the next read.
  factory $CachePolicy.staleWhileRevalidate({required Duration maxAge}) =
      $StaleWhileRevalidatePolicy;
}

/// The `noCache` policy: the cache is never consulted (ZFC-009).
@ZorphyValue()
@immutable
class $NoCachePolicy implements $CachePolicy {
  const $NoCachePolicy();
}

/// The `cacheFirst` policy: a fresh hit is served, a miss loads and caches.
///
/// A `null` [ttl] means the entry never expires.
@ZorphyValue()
@immutable
class $CacheFirstPolicy implements $CachePolicy {
  final Duration? ttl;

  const $CacheFirstPolicy({this.ttl});
}

/// The `networkFirst` policy: load, then fall back to a fresh cache on error.
///
/// A `null` [ttl] means the entry never expires.
@ZorphyValue()
@immutable
class $NetworkFirstPolicy implements $CachePolicy {
  final Duration? ttl;

  const $NetworkFirstPolicy({this.ttl});
}

/// The `staleWhileRevalidate` policy: serve stale within [maxAge], revalidate.
@ZorphyValue()
@immutable
class $StaleWhileRevalidatePolicy implements $CachePolicy {
  final Duration maxAge;

  const $StaleWhileRevalidatePolicy({required this.maxAge});
}
