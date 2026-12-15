import 'package:test/test.dart';
import 'package:zuraffa_core/durable.dart';
import 'package:zuraffa_core/runtime.dart';

/// Issue #349 — the [ZfaMediaCacheService] contract and the [CachedAsset]
/// value it serves.
///
/// The contract is an interface: a provider backs it with a disk store. These
/// tests implement it with an in-memory fake and exercise every member, so a
/// signature change is a deliberate edit here, and they pin the metered hints
/// ([CachedAsset.fromCache], [CachedAsset.byteLength]) a connectivity-aware
/// host reads.
void main() {
  group('CachedAsset', () {
    test('carries the asset view and meters its size', () {
      final asset = CachedAsset(
        uri: Uri.parse('https://cdn.example/a.png'),
        bytes: <int>[1, 2, 3],
        fetchedAt: DateTime.utc(2026),
        contentType: 'image/png',
        expiresAt: DateTime.utc(2027),
        fromCache: false,
      );

      expect(asset.uri, Uri.parse('https://cdn.example/a.png'));
      expect(asset.byteLength, 3);
      expect(asset.contentType, 'image/png');
      expect(asset.expiresAt, DateTime.utc(2027));
      expect(asset.fromCache, isFalse);
    });

    test('bytes are an unmodifiable copy', () {
      final source = <int>[1, 2, 3];
      final asset = CachedAsset(
        uri: Uri.parse('https://cdn.example/c.png'),
        bytes: source,
        fetchedAt: DateTime.utc(2026),
      );

      source.add(4);

      expect(asset.byteLength, 3);
      expect(() => asset.bytes.add(5), throwsUnsupportedError);
    });

    test('defaults to a cache hit with no media type or expiry', () {
      final asset = CachedAsset(
        uri: Uri.parse('https://cdn.example/b.png'),
        bytes: const <int>[],
        fetchedAt: DateTime.utc(2026),
      );

      expect(asset.fromCache, isTrue);
      expect(asset.contentType, isNull);
      expect(asset.expiresAt, isNull);
      expect(asset.byteLength, 0);
    });
  });

  group('ZfaMediaCacheService', () {
    final first = Uri.parse('https://cdn.example/1.png');
    final second = Uri.parse('https://cdn.example/2.png');

    test(
      'getOrFetch fetches a miss, stores it and answers a non-cache hit',
      () async {
        final cache = _FakeMediaCache();
        var fetches = 0;

        final result = await cache.getOrFetch(
          first,
          contentType: 'image/png',
          fetch: () async {
            fetches++;
            return const Ok<List<int>, AppFailure>(<int>[1, 2]);
          },
        );

        final asset = result.valueOrNull!;
        expect(fetches, 1);
        expect(asset.fromCache, isFalse);
        expect(asset.contentType, 'image/png');
        expect(asset.byteLength, 2);
        expect(cache.entryCount, 1);
        expect(cache.usedBytes, 2);
      },
    );

    test('getOrFetch serves a fresh hit without fetching', () async {
      final cache = _FakeMediaCache();
      await cache.getOrFetch(
        first,
        fetch: () async => const Ok<List<int>, AppFailure>(<int>[1]),
      );

      final result = await cache.getOrFetch(
        first,
        fetch: () async => fail('a fresh hit must not fetch'),
      );

      expect(result.valueOrNull!.fromCache, isTrue);
    });

    test('getOrFetch refetches an expired entry', () async {
      final clock = _MutableClock(DateTime.utc(2026));
      final cache = _FakeMediaCache(
        ttl: const Duration(minutes: 1),
        now: clock.call,
      );
      await cache.getOrFetch(
        first,
        fetch: () async => const Ok<List<int>, AppFailure>(<int>[1]),
      );
      clock.advance(const Duration(minutes: 2));

      final result = await cache.getOrFetch(
        first,
        fetch: () async => const Ok<List<int>, AppFailure>(<int>[7]),
      );

      expect(result.valueOrNull!.fromCache, isFalse);
      expect(result.valueOrNull!.bytes, <int>[7]);
    });

    test('getOrFetch propagates a fetch failure and stores nothing', () async {
      final cache = _FakeMediaCache();
      final failure = AppFailure.network(message: 'offline');

      final result = await cache.getOrFetch(
        first,
        fetch: () async => Err<List<int>, AppFailure>(failure),
      );

      expect(result.errorOrNull, same(failure));
      expect(cache.entryCount, 0);
    });

    test('getOrFetch observes a done context before fetching', () async {
      final cache = _FakeMediaCache();
      final context = ZfaContext.root(
        cancellation: CancellationToken()..cancel('stop'),
      );

      final result = await cache.getOrFetch(
        first,
        context: context,
        fetch: () async => fail('a done context must not fetch'),
      );

      expect(result.errorOrNull, isA<CancelledFailure>());
    });

    test('prefetch warms only the missing entries and counts them', () async {
      final cache = _FakeMediaCache();
      await cache.getOrFetch(
        first,
        fetch: () async => const Ok<List<int>, AppFailure>(<int>[1]),
      );
      final fetched = <Uri>[];

      final result = await cache.prefetch(
        <Uri>[first, second],
        fetch: (uri) async {
          fetched.add(uri);
          return const Ok<List<int>, AppFailure>(<int>[1]);
        },
      );

      expect(result.valueOrNull, 1);
      expect(fetched, <Uri>[second]);
      expect(cache.entryCount, 2);
    });

    test('prefetch refetches an expired entry', () async {
      final clock = _MutableClock(DateTime.utc(2026));
      final cache = _FakeMediaCache(
        ttl: const Duration(minutes: 1),
        now: clock.call,
      );
      await cache.getOrFetch(
        first,
        fetch: () async => const Ok<List<int>, AppFailure>(<int>[1]),
      );
      clock.advance(const Duration(minutes: 2));
      final fetched = <Uri>[];

      final result = await cache.prefetch(
        <Uri>[first],
        fetch: (uri) async {
          fetched.add(uri);
          return const Ok<List<int>, AppFailure>(<int>[7]);
        },
      );

      expect(result.valueOrNull, 1);
      expect(fetched, <Uri>[first]);
      expect(cache.entries[first]!.bytes, <int>[7]);
    });

    test(
      'prefetch stops at the first failure and keeps what it stored',
      () async {
        final cache = _FakeMediaCache();
        final failure = AppFailure.network(message: 'offline');

        final result = await cache.prefetch(<Uri>[
          first,
          second,
        ], fetch: (uri) async => Err<List<int>, AppFailure>(failure));

        expect(result.errorOrNull, same(failure));
        expect(cache.entryCount, 0);
      },
    );

    test('evictExpired reclaims only expired entries', () async {
      final clock = _MutableClock(DateTime.utc(2026));
      final cache = _FakeMediaCache(
        ttl: const Duration(minutes: 1),
        now: clock.call,
      );
      await cache.getOrFetch(
        first,
        fetch: () async => const Ok<List<int>, AppFailure>(<int>[1]),
      );
      clock.advance(const Duration(minutes: 2));
      await cache.getOrFetch(
        second,
        fetch: () async => const Ok<List<int>, AppFailure>(<int>[1]),
      );

      final result = await cache.evictExpired();

      expect(result.valueOrNull, 1);
      expect(cache.entryCount, 1);
      expect(cache.entries.keys, <Uri>[second]);
    });

    test('evictExpired observes a done context', () async {
      final cache = _FakeMediaCache();
      final context = ZfaContext.root(
        cancellation: CancellationToken()..cancel('stop'),
      );

      final result = await cache.evictExpired(context: context);

      expect(result.errorOrNull, isA<CancelledFailure>());
    });

    test('clear empties the cache and is idempotent', () async {
      final cache = _FakeMediaCache();
      await cache.getOrFetch(
        first,
        fetch: () async => const Ok<List<int>, AppFailure>(<int>[1]),
      );

      expect((await cache.clear()).isOk, isTrue);
      expect(cache.entryCount, 0);
      expect(cache.usedBytes, 0);
      expect((await cache.clear()).isOk, isTrue);
    });

    test('clear observes a done context', () async {
      final cache = _FakeMediaCache();
      final context = ZfaContext.root(
        cancellation: CancellationToken()..cancel('stop'),
      );

      final result = await cache.clear(context: context);

      expect(result.errorOrNull, isA<CancelledFailure>());
    });

    test('the bounds are the contract surface', () {
      final cache = _FakeMediaCache(ttl: const Duration(seconds: 5));

      expect(cache.maxBytes, 8);
      expect(cache.maxEntries, 2);
      expect(cache.ttl, const Duration(seconds: 5));
    });
  });
}

/// An in-memory [ZfaMediaCacheService] used to pin the contract surface.
final class _FakeMediaCache implements ZfaMediaCacheService {
  _FakeMediaCache({this.ttl, DateTime Function()? now})
    : _now = now ?? (() => DateTime.utc(2026));

  final DateTime Function() _now;
  final Map<Uri, CachedAsset> entries = <Uri, CachedAsset>{};

  @override
  final int maxBytes = 8;

  @override
  final int maxEntries = 2;

  @override
  final Duration? ttl;

  @override
  int get usedBytes =>
      entries.values.fold(0, (sum, asset) => sum + asset.byteLength);

  @override
  int get entryCount => entries.length;

  @override
  Future<Result<CachedAsset, AppFailure>> getOrFetch(
    Uri uri, {
    required Future<Result<List<int>, AppFailure>> Function() fetch,
    String? contentType,
    ZfaContext? context,
  }) async {
    final failure = context?.abortFailure;
    if (failure != null) return Err<CachedAsset, AppFailure>(failure);
    final hit = entries[uri];
    if (hit != null && !_expired(hit)) {
      return Ok<CachedAsset, AppFailure>(
        CachedAsset(
          uri: hit.uri,
          bytes: hit.bytes,
          fetchedAt: hit.fetchedAt,
          contentType: hit.contentType,
          expiresAt: hit.expiresAt,
        ),
      );
    }
    final fetched = await fetch();
    switch (fetched) {
      case Ok<List<int>, AppFailure>(:final value):
        final asset = CachedAsset(
          uri: uri,
          bytes: value,
          fetchedAt: _now(),
          contentType: contentType,
          expiresAt: ttl == null ? null : _now().add(ttl!),
          fromCache: false,
        );
        entries[uri] = asset;
        return Ok<CachedAsset, AppFailure>(asset);
      case Err<List<int>, AppFailure>(:final failure):
        return Err<CachedAsset, AppFailure>(failure);
    }
  }

  @override
  Future<Result<int, AppFailure>> prefetch(
    Iterable<Uri> uris, {
    required Future<Result<List<int>, AppFailure>> Function(Uri uri) fetch,
    ZfaContext? context,
  }) async {
    var stored = 0;
    for (final uri in uris) {
      final existing = entries[uri];
      if (existing != null && !_expired(existing)) continue;
      final result = await getOrFetch(
        uri,
        fetch: () => fetch(uri),
        context: context,
      );
      final failure = result.errorOrNull;
      if (failure != null) return Err<int, AppFailure>(failure);
      stored++;
    }
    return Ok<int, AppFailure>(stored);
  }

  @override
  Future<Result<int, AppFailure>> evictExpired({ZfaContext? context}) async {
    final failure = context?.abortFailure;
    if (failure != null) return Err<int, AppFailure>(failure);
    final expired = entries.entries
        .where((entry) => _expired(entry.value))
        .map((entry) => entry.key)
        .toList(growable: false);
    for (final uri in expired) {
      entries.remove(uri);
    }
    return Ok<int, AppFailure>(expired.length);
  }

  @override
  Future<Result<void, AppFailure>> clear({ZfaContext? context}) async {
    final failure = context?.abortFailure;
    if (failure != null) return Err<void, AppFailure>(failure);
    entries.clear();
    return Result<void, AppFailure>.ok(null);
  }

  bool _expired(CachedAsset asset) {
    final expiresAt = asset.expiresAt;
    return expiresAt != null && !_now().isBefore(expiresAt);
  }
}

/// A mutable instant the fake's TTL arithmetic reads.
final class _MutableClock {
  _MutableClock(this._now);

  DateTime _now;

  DateTime call() => _now;

  void advance(Duration by) => _now = _now.add(by);
}
