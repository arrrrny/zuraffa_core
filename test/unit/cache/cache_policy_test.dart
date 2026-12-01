import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

/// ZFC-009 — the [CachePolicy] union is a closed set, so a `switch` over it is
/// exhaustive with zero default arms. This helper is that exhaustive switch: it
/// names every variant, and a new variant without a case here fails to compile.
String _label(CachePolicy policy) => switch (policy) {
  NoCachePolicy() => 'no-cache',
  CacheFirstPolicy(:final ttl) => 'cache-first:${ttl?.inMicroseconds ?? '∞'}',
  NetworkFirstPolicy(:final ttl) =>
    'network-first:${ttl?.inMicroseconds ?? '∞'}',
  StaleWhileRevalidatePolicy(:final maxAge) =>
    'stale-while-revalidate:${maxAge.inMicroseconds}',
};

void main() {
  group('CachePolicy exhaustive switch', () {
    test('names every variant with no default arm', () {
      expect(_label(CachePolicy.noCache()), 'no-cache');
      expect(
        _label(CachePolicy.cacheFirst(ttl: const Duration(milliseconds: 5))),
        'cache-first:5000',
      );
      expect(_label(CachePolicy.networkFirst()), 'network-first:∞');
      expect(
        _label(
          CachePolicy.staleWhileRevalidate(maxAge: const Duration(seconds: 1)),
        ),
        'stale-while-revalidate:1000000',
      );
    });

    test('variants are sealed under CachePolicy', () {
      final policies = <CachePolicy>[
        CachePolicy.noCache(),
        CachePolicy.cacheFirst(),
        CachePolicy.networkFirst(),
        CachePolicy.staleWhileRevalidate(maxAge: const Duration(seconds: 1)),
      ];
      for (final policy in policies) {
        expect(policy, isA<CachePolicy>());
      }
    });
  });

  group('hand-written $CachePolicy source leaves', () {
    // The generated `CachePolicy` is the public surface; these `$`-prefixed
    // source leaves are what the generator reads. Constructing them pins their
    // constructors (the same "hand-written leaf" coverage the AppFailure union
    // carries), so the 100% coverage gate sees them exercised.
    test('every source variant constructs', () {
      final leaves = <$CachePolicy>[
        const $NoCachePolicy(),
        const $CacheFirstPolicy(ttl: Duration(seconds: 1)),
        const $NetworkFirstPolicy(),
        const $StaleWhileRevalidatePolicy(maxAge: Duration(seconds: 1)),
      ];
      expect(leaves, hasLength(4));
      for (final leaf in leaves) {
        expect(leaf, isA<$CachePolicy>());
      }
    });
  });

  group('CachePolicy wire round trip', () {
    test('toWire/fromWire round-trips every variant', () {
      final policies = <CachePolicy>[
        CachePolicy.noCache(),
        CachePolicy.cacheFirst(ttl: const Duration(milliseconds: 7)),
        CachePolicy.networkFirst(),
        CachePolicy.staleWhileRevalidate(maxAge: const Duration(seconds: 2)),
      ];
      for (final policy in policies) {
        final wire = policy.toWire();
        final decoded = CachePolicy.fromWire(wire);
        expect(decoded.isOk, isTrue, reason: 'decode of ${policy.runtimeType}');
        expect(decoded.valueOrNull, policy);
      }
    });

    test('value equality holds across variants', () {
      expect(
        CachePolicy.cacheFirst(ttl: const Duration(seconds: 1)),
        CachePolicy.cacheFirst(ttl: const Duration(seconds: 1)),
      );
      expect(
        CachePolicy.cacheFirst(ttl: const Duration(seconds: 1)),
        isNot(CachePolicy.cacheFirst(ttl: const Duration(seconds: 2))),
      );
      expect(CachePolicy.noCache(), isNot(CachePolicy.networkFirst()));
    });
  });
}
