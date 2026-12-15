import 'package:meta/meta.dart';

import '../../runtime/context/zfa_context.dart';
import '../../runtime/failure/app_failure.dart';
import '../../runtime/failure/result.dart';

/// One media asset served by a [ZfaMediaCacheService] (issue #349).
///
/// The asset is the typed payload of a cache read: [bytes] are the asset's
/// content, [fetchedAt] is when the cache obtained it, and [expiresAt] is the
/// instant its TTL runs out (`null` when the entry never expires).
///
/// [fromCache] and [byteLength] are the metered hints a connectivity-aware
/// host reads: `fromCache: false` means the bytes crossed the network just now
/// (a fetch, not a hit), and [byteLength] is the volume to attribute to it.
@immutable
final class CachedAsset {
  /// Creates one cached asset view.
  ///
  /// [bytes] is stored as an unmodifiable copy: neither the caller nor the
  /// provider that built the asset can change its contents (and with them
  /// [byteLength]) after construction.
  CachedAsset({
    required this.uri,
    required List<int> bytes,
    required this.fetchedAt,
    this.contentType,
    this.expiresAt,
    this.fromCache = true,
  }) : bytes = List<int>.unmodifiable(bytes);

  /// The asset's address.
  final Uri uri;

  /// The asset's content.
  final List<int> bytes;

  /// When the cache obtained [bytes].
  final DateTime fetchedAt;

  /// The media type the source reported, when it reported one.
  final String? contentType;

  /// The instant the entry expires, or `null` when it never does.
  final DateTime? expiresAt;

  /// Whether [bytes] came from the cache (`true`) or from a fetch just now.
  final bool fromCache;

  /// The metered size of the asset, in bytes.
  int get byteLength => bytes.length;
}

/// A disk-bounded LRU media cache seam (issue #349).
///
/// Visual-commerce apps cache thousands of product images, so the cache owns
/// two bounds at once: [maxBytes] (total content size on disk) and
/// [maxEntries] (row count). The least recently used entry is evicted when a
/// write would cross either bound. [ttl] is the freshness window applied to
/// every entry; an entry past it is a miss and is reclaimed by
/// [evictExpired].
///
/// Layer 1 owns the contract only; a provider backs it with the platform's
/// file system or database. Every operation answers a typed [Result], never a
/// raw exception (AGENTS.md rule 4), and every operation observes the
/// [ZfaContext] it is given at its cooperative checkpoints.
abstract interface class ZfaMediaCacheService {
  /// The content-size bound of the cache, in bytes.
  int get maxBytes;

  /// The entry-count bound of the cache.
  int get maxEntries;

  /// The freshness window applied to every entry, or `null` when entries
  /// never expire by time.
  Duration? get ttl;

  /// The content size currently stored, in bytes.
  int get usedBytes;

  /// The number of entries currently stored.
  int get entryCount;

  /// Returns the cached asset addressable as [uri], fetching it through
  /// [fetch] on a miss.
  ///
  /// A fresh hit is answered with `fromCache: true` and never calls [fetch]. A
  /// miss (absent or expired) calls [fetch], stores the answer within the
  /// [maxBytes] / [maxEntries] bounds, evicting the least recently used
  /// entries, and answers it with `fromCache: false`. A failing [fetch]
  /// propagates its typed failure and stores nothing.
  ///
  /// [contentType] labels the stored entry when the source knows the media
  /// type. [context] is observed before the fetch and after it returns.
  Future<Result<CachedAsset, AppFailure>> getOrFetch(
    Uri uri, {
    required Future<Result<List<int>, AppFailure>> Function() fetch,
    String? contentType,
    ZfaContext? context,
  });

  /// Fetches every asset in [uris] that is not already cached, and answers how
  /// many were stored.
  ///
  /// This is the offline-prefetch seam: a caller warms the cache while a
  /// connection is available, and [fetch] is never called for a fresh entry.
  /// The first failure stops the pass and is propagated; the assets fetched
  /// before it stay cached. [context] is observed before every fetch.
  Future<Result<int, AppFailure>> prefetch(
    Iterable<Uri> uris, {
    required Future<Result<List<int>, AppFailure>> Function(Uri uri) fetch,
    ZfaContext? context,
  });

  /// Reclaims every entry past its TTL and answers how many were evicted.
  ///
  /// A cache with no [ttl] evicts nothing. [context] is observed before the
  /// sweep.
  Future<Result<int, AppFailure>> evictExpired({ZfaContext? context});

  /// Removes every entry and answers when the store is empty.
  ///
  /// Idempotent: clearing an empty cache succeeds. [context] is observed
  /// before the wipe, so a caller can cancel a large one.
  Future<Result<void, AppFailure>> clear({ZfaContext? context});
}
