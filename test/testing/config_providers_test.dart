import 'package:test/test.dart';
import 'package:zuraffa_core/runtime.dart';
import 'package:zuraffa_core/testing.dart';

ZfaFeatureFlag _flag(String key, {bool value = true}) =>
    ZfaFeatureFlag(key: key, boolValue: value);

void main() {
  group('InMemoryFeatureFlagSource', () {
    test('serves the flags it holds', () async {
      final source = InMemoryFeatureFlagSource([_flag('a')]);

      final result = await source.fetch();

      expect(result.isOk, isTrue);
      expect(result.valueOrNull!.single.key, 'a');
      expect(source.fetchCount, 1);
    });

    test('serve replaces the set and clears a failure', () async {
      final source = InMemoryFeatureFlagSource()
        ..fail(AppFailure.network(message: 'offline'));

      expect((await source.fetch()).isErr, isTrue);

      source.serve([_flag('b')]);
      final result = await source.fetch();

      expect(result.isOk, isTrue);
      expect(result.valueOrNull!.single.key, 'b');
      expect(source.fetchCount, 2);
    });

    test('fail makes the next fetch answer that failure', () async {
      final source = InMemoryFeatureFlagSource([_flag('a')]);
      final failure = AppFailure.network(message: 'offline');

      source.fail(failure);
      final result = await source.fetch();

      expect(result.isErr, isTrue);
      expect(result.errorOrNull, same(failure));
      expect(source.served.single.key, 'a');
    });

    test('the served view cannot mutate the source', () {
      final source = InMemoryFeatureFlagSource([_flag('a')]);

      expect(() => source.served.add(_flag('b')), throwsUnsupportedError);
      expect(source.served, hasLength(1));
    });
  });

  group('InMemoryFeatureFlagCache', () {
    test('starts empty', () {
      final cache = InMemoryFeatureFlagCache();

      expect(cache.read(), isNull);
      expect(cache.writeCount, 0);
    });

    test('honours initial contents', () {
      final cache = InMemoryFeatureFlagCache([_flag('a')]);

      expect(cache.read()!.single.key, 'a');
    });

    test('write stores a copy the caller cannot mutate', () {
      final cache = InMemoryFeatureFlagCache();
      final flags = <ZfaFeatureFlag>[_flag('a')];

      cache.write(flags);
      flags.add(_flag('b'));

      expect(cache.read(), hasLength(1));
      expect(cache.writeCount, 1);
    });

    test('the read view cannot mutate the cache', () {
      final cache = InMemoryFeatureFlagCache([_flag('a')]);

      expect(() => cache.read()!.add(_flag('b')), throwsUnsupportedError);
      expect(cache.read(), hasLength(1));
    });
  });

  group('InMemoryAppVersionPolicySource', () {
    test('serves the policy it holds, including none', () async {
      final source = InMemoryAppVersionPolicySource();
      expect((await source.fetch()).valueOrNull, isNull);

      const policy = ZfaAppVersionPolicy(latestVersion: '2.0.0');
      source.serve(policy);
      final result = await source.fetch();

      expect(result.valueOrNull, policy);
      expect(source.fetchCount, 2);
    });

    test('serve clears a failure', () async {
      final source = InMemoryAppVersionPolicySource()
        ..fail(AppFailure.network(message: 'offline'));
      expect((await source.fetch()).isErr, isTrue);

      source.serve(const ZfaAppVersionPolicy());

      expect((await source.fetch()).isOk, isTrue);
    });

    test('fail makes the next fetch answer that failure', () async {
      final source = InMemoryAppVersionPolicySource(
        const ZfaAppVersionPolicy(latestVersion: '9.0.0'),
      );
      final failure = AppFailure.network(message: 'offline');

      source.fail(failure);

      final result = await source.fetch();
      expect(result.isErr, isTrue);
      expect(result.errorOrNull, same(failure));
      expect(source.policy, isNotNull);
    });
  });
}
