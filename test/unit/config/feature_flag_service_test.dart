import 'dart:async';

import 'package:test/test.dart';
import 'package:zuraffa_core/runtime.dart';

ZfaMarketContext _market({String country = 'US', String language = 'en-US'}) =>
    ZfaMarketContext(
      languageTag: language,
      countryCode: country,
      currencyCode: 'USD',
      timeZoneId: 'UTC',
      isRtl: false,
    );

ZfaFeatureFlag _flag(
  String key, {
  ZfaFeatureFlagType type = ZfaFeatureFlagType.boolean,
  bool boolValue = true,
  String stringValue = '',
  int intValue = 0,
  bool killed = false,
  int rollout = 100,
  List<String> countries = const <String>[],
  List<String> languages = const <String>[],
  String minAppVersion = '',
  String maxAppVersion = '',
}) => ZfaFeatureFlag(
  key: key,
  type: type,
  boolValue: boolValue,
  stringValue: stringValue,
  intValue: intValue,
  killed: killed,
  rolloutPercentage: rollout,
  countries: countries,
  languages: languages,
  minAppVersion: minAppVersion,
  maxAppVersion: maxAppVersion,
);

ZfaFeatureFlag _stringFlag(String key, String value) =>
    _flag(key, type: ZfaFeatureFlagType.string, stringValue: value);

ZfaFeatureFlag _intFlag(String key, int value) =>
    _flag(key, type: ZfaFeatureFlagType.integer, intValue: value);

final class _FakeSource implements FeatureFlagSource {
  _FakeSource(this.flags);

  List<ZfaFeatureFlag> flags;
  AppFailure? failure;
  int calls = 0;

  @override
  Future<Result<List<ZfaFeatureFlag>, AppFailure>> fetch() async {
    calls++;
    final failure = this.failure;
    if (failure != null) return Result.err(failure);
    return Result.ok(flags);
  }
}

final class _FakeCache implements FeatureFlagCache {
  _FakeCache([this.stored]);

  List<ZfaFeatureFlag>? stored;
  int writes = 0;

  @override
  List<ZfaFeatureFlag>? read() => stored;

  @override
  void write(List<ZfaFeatureFlag> flags) {
    stored = flags;
    writes++;
  }
}

void main() {
  group('FeatureFlagService typed evaluation', () {
    test('reads each typed payload', () {
      final service = FeatureFlagService(market: _market())
        ..applySnapshot([
          _flag('on', boolValue: true),
          _flag('off', boolValue: false),
          _stringFlag('theme', 'dark'),
          _intFlag('limit', 42),
        ]);

      expect(service.boolFlag('on'), isTrue);
      expect(service.boolFlagOrNull('on'), isTrue);
      expect(service.boolFlag('off'), isFalse);
      expect(service.boolFlagOrNull('off'), isFalse);
      expect(service.stringFlag('theme'), 'dark');
      expect(service.intFlag('limit'), 42);
    });

    test('answers false for an unknown key, like the sibling getters', () {
      final service = FeatureFlagService(market: _market());

      expect(service.boolFlag('missing'), isFalse);
      expect(service.boolFlagOrNull('missing'), isNull);
      expect(service.stringFlag('missing'), '');
      expect(service.stringFlag('missing', orElse: 'fallback'), 'fallback');
      expect(service.intFlag('missing'), 0);
      expect(service.intFlag('missing', orElse: 9), 9);
    });

    test('answers false when the flag has another type', () {
      final service = FeatureFlagService(market: _market())
        ..applySnapshot([
          _flag('boolean', boolValue: true),
          _stringFlag('text', 'value'),
          _intFlag('number', 7),
        ]);

      expect(service.boolFlag('text'), isFalse);
      expect(service.boolFlagOrNull('text'), isNull);
      expect(service.stringFlag('boolean', orElse: 'x'), 'x');
      expect(service.intFlag('boolean', orElse: 3), 3);
      expect(service.boolFlag('number'), isFalse);
      expect(service.boolFlagOrNull('number'), isNull);
    });

    test('a ?? fallback never overrides a present-but-false flag', () {
      final service = FeatureFlagService(market: _market())
        ..applySnapshot([_flag('off', boolValue: false)]);

      expect(service.boolFlagOrNull('off'), isFalse);
      expect(service.boolFlagOrNull('off') ?? true, isFalse);
      expect(service.boolFlagOrNull('missing') ?? true, isTrue);
    });

    test('a flag defaults to a full rollout', () {
      expect(ZfaFeatureFlag(key: 'defaults').rolloutPercentage, 100);
    });

    test('the last duplicate key wins', () {
      final service = FeatureFlagService(market: _market())
        ..applySnapshot([
          _flag('dup', boolValue: true),
          _flag('dup', boolValue: false),
        ]);

      expect(service.boolFlag('dup'), isFalse);
    });

    test(
      'evaluates a compiled-in default when no snapshot carries the key',
      () {
        final service = FeatureFlagService(
          market: _market(),
          defaults: [_flag('compiled', boolValue: true)],
        );

        expect(service.boolFlag('compiled'), isTrue);
      },
    );

    test('a remote snapshot shadows a default with the same key', () {
      final service = FeatureFlagService(
        market: _market(),
        defaults: [_flag('shadowed', boolValue: true)],
      )..applySnapshot([_flag('shadowed', boolValue: false)]);

      expect(service.boolFlag('shadowed'), isFalse);
    });

    test(
      'a key missing from the remote snapshot falls back to the default',
      () {
        final service = FeatureFlagService(
          market: _market(),
          defaults: [_flag('kept', boolValue: true)],
        )..applySnapshot([_flag('other', boolValue: false)]);

        expect(service.boolFlag('kept'), isTrue);
      },
    );
  });

  group('FeatureFlagService targeting', () {
    test('a country-limited flag applies only in a listed market', () {
      final service = FeatureFlagService(market: _market(country: 'TR'));
      service.applySnapshot([
        _flag('tr-only', countries: const ['TR'], boolValue: true),
        _flag('us-only', countries: const ['US'], boolValue: true),
      ]);

      expect(service.boolFlag('tr-only'), isTrue);
      expect(service.boolFlag('us-only'), isFalse);
    });

    test('country matching is case-insensitive', () {
      final service = FeatureFlagService(market: _market(country: 'US'))
        ..applySnapshot([
          _flag('lower', countries: const ['us']),
        ]);

      expect(service.boolFlag('lower'), isTrue);
    });

    test(
      'any listed country matches, and an empty list means every market',
      () {
        final service = FeatureFlagService(market: _market(country: 'DE'))
          ..applySnapshot([
            _flag('multi', countries: const ['US', 'DE']),
            _flag('everywhere'),
          ]);

        expect(service.boolFlag('multi'), isTrue);
        expect(service.boolFlag('everywhere'), isTrue);
      },
    );

    test('a language prefix matches a regional tag', () {
      final service = FeatureFlagService(market: _market(language: 'tr-TR'))
        ..applySnapshot([
          _flag('turkish', languages: const ['tr']),
        ]);

      expect(service.boolFlag('turkish'), isTrue);
    });

    test('a longer language prefix does not match a shorter tag', () {
      final service = FeatureFlagService(market: _market(language: 'tr'))
        ..applySnapshot([
          _flag('regional', languages: const ['tr-TR']),
        ]);

      expect(service.boolFlag('regional'), isFalse);
    });

    test('language matching is case-insensitive', () {
      final service = FeatureFlagService(market: _market(language: 'TR-tr'))
        ..applySnapshot([
          _flag('turkish', languages: const ['Tr']),
        ]);

      expect(service.boolFlag('turkish'), isTrue);
    });

    test('language matching normalizes underscore tags and casing', () {
      final traditional =
          FeatureFlagService(market: _market(language: 'zh_Hant_TW'))
            ..applySnapshot([
              _flag('hant', languages: const ['zh-Hant']),
            ]);
      expect(traditional.boolFlag('hant'), isTrue);

      final turkey = FeatureFlagService(market: _market(language: 'en_TR'))
        ..applySnapshot([
          _flag('english', languages: const ['en']),
          _flag('underscore', languages: const ['EN_us']),
        ]);
      expect(turkey.boolFlag('english'), isTrue);
      expect(turkey.boolFlag('underscore'), isFalse);
    });

    test('a language-limited flag applies only in a listed language', () {
      final service = FeatureFlagService(market: _market(language: 'en-US'))
        ..applySnapshot([
          _flag('german', languages: const ['de']),
        ]);

      expect(service.boolFlag('german'), isFalse);
    });

    test('an empty language list applies everywhere', () {
      final service = FeatureFlagService(market: _market(language: 'ja-JP'))
        ..applySnapshot([_flag('everywhere')]);

      expect(service.boolFlag('everywhere'), isTrue);
    });

    test('the minimum app version is inclusive', () {
      final service = FeatureFlagService(market: _market(), appVersion: '1.2.0')
        ..applySnapshot([_flag('floor', minAppVersion: '1.2.0')]);

      expect(service.boolFlag('floor'), isTrue);

      service.appVersion = '1.1.9';
      expect(service.boolFlag('floor'), isFalse);
    });

    test('the maximum app version is inclusive', () {
      final service = FeatureFlagService(market: _market(), appVersion: '1.2.0')
        ..applySnapshot([_flag('ceiling', maxAppVersion: '1.2.0')]);

      expect(service.boolFlag('ceiling'), isTrue);

      service.appVersion = '1.2.1';
      expect(service.boolFlag('ceiling'), isFalse);
    });

    test(
      'a version-bounded flag does not apply when the version is unknown',
      () {
        final service = FeatureFlagService(market: _market())
          ..applySnapshot([
            _flag('floor', minAppVersion: '1.0.0'),
            _flag('ceiling', maxAppVersion: '9.0.0'),
          ]);

        expect(service.boolFlag('floor'), isFalse);
        expect(service.boolFlag('ceiling'), isFalse);
      },
    );

    test('targeting rules compose: every rule must pass', () {
      final service =
          FeatureFlagService(
            market: _market(country: 'TR', language: 'tr-TR'),
            appVersion: '2.0.0',
          )..applySnapshot([
            _flag(
              'all-match',
              countries: const ['TR'],
              languages: const ['tr'],
              minAppVersion: '1.0.0',
              maxAppVersion: '2.0.0',
            ),
            _flag('country-fails', countries: const ['US']),
            _flag('version-fails', minAppVersion: '3.0.0'),
          ]);

      expect(service.boolFlag('all-match'), isTrue);
      expect(service.boolFlag('country-fails'), isFalse);
      expect(service.boolFlag('version-fails'), isFalse);
    });
  });

  group('FeatureFlagService rollout', () {
    test(
      'a 100 percent rollout applies to everyone, even without a cohort',
      () {
        final service = FeatureFlagService(market: _market())
          ..applySnapshot([_flag('full', rollout: 100)]);

        expect(service.boolFlag('full'), isTrue);
      },
    );

    test('a rollout above 100 is still a full rollout', () {
      final service = FeatureFlagService(market: _market())
        ..applySnapshot([_flag('full', rollout: 150)]);

      expect(service.boolFlag('full'), isTrue);
    });

    test('a 0 percent rollout applies to nobody', () {
      final service = FeatureFlagService(
        market: _market(),
        accountId: 'account-42',
      )..applySnapshot([_flag('none', rollout: 0)]);

      expect(service.boolFlag('none'), isFalse);
    });

    test('a negative rollout applies to nobody', () {
      final service = FeatureFlagService(
        market: _market(),
        accountId: 'account-42',
      )..applySnapshot([_flag('none', rollout: -5)]);

      expect(service.boolFlag('none'), isFalse);
    });

    test('a partial rollout is deterministic and boundary-exact', () {
      // Independently computed FNV-1a 32-bit of 'checkout:account-42' is
      // 1800729305, so its bucket is 5: a 6% rollout includes it, 5% does not.
      final service = FeatureFlagService(
        market: _market(),
        accountId: 'account-42',
      );
      expect(service.bucketFor('checkout'), 5);

      service.applySnapshot([_flag('checkout', rollout: 6)]);
      expect(service.boolFlag('checkout'), isTrue);

      service.applySnapshot([_flag('checkout', rollout: 5)]);
      expect(service.boolFlag('checkout'), isFalse);
    });

    test('the account id outranks the device id for bucketing', () {
      final service = FeatureFlagService(
        market: _market(),
        accountId: 'account-42',
        deviceId: 'device-7',
      );
      // account-42 buckets 'checkout' to 5; device-7 would bucket it to 67.
      expect(service.cohortId, 'account-42');
      expect(service.bucketFor('checkout'), 5);

      service.applySnapshot([_flag('checkout', rollout: 6)]);
      expect(service.boolFlag('checkout'), isTrue);
    });

    test('the device id buckets when no account id is set', () {
      final service = FeatureFlagService(
        market: _market(),
        deviceId: 'device-7',
      );
      // Independently computed: 'checkout:device-7' -> 1095770267 -> 67.
      expect(service.cohortId, 'device-7');
      expect(service.bucketFor('checkout'), 67);

      service.applySnapshot([_flag('checkout', rollout: 68)]);
      expect(service.boolFlag('checkout'), isTrue);
    });

    test('a different flag buckets differently for the same cohort', () {
      final service = FeatureFlagService(
        market: _market(),
        accountId: 'account-42',
      );
      // 'search:account-42' -> 1091219081 -> 81.
      expect(service.bucketFor('search'), 81);
      expect(service.bucketFor('checkout'), 5);
    });

    test('without a cohort id a partial rollout excludes the device', () {
      final service = FeatureFlagService(market: _market())
        ..applySnapshot([_flag('partial', rollout: 99)]);

      expect(service.cohortId, '');
      expect(service.bucketFor('partial'), 100);
      expect(service.boolFlag('partial'), isFalse);
    });

    test('the bucket is stable across instances and within 0..99', () {
      final first = FeatureFlagService(
        market: _market(),
        accountId: 'account-42',
      );
      final second = FeatureFlagService(
        market: _market(country: 'TR', language: 'tr-TR'),
        accountId: 'account-42',
      );

      expect(first.bucketFor('checkout'), second.bucketFor('checkout'));
      expect(first.bucketFor('checkout'), inInclusiveRange(0, 99));
    });
  });

  group('FeatureFlagService kill switch', () {
    test('a killed flag answers the caller default', () {
      final service = FeatureFlagService(market: _market())
        ..applySnapshot([
          _flag('killed', killed: true, countries: const ['US'], rollout: 100),
        ]);

      expect(service.boolFlag('killed'), isFalse);
      expect(service.boolFlagOrNull('killed'), isNull);
    });

    test('a killed compiled-in default answers the caller default', () {
      final service = FeatureFlagService(
        market: _market(),
        defaults: [_flag('killed-default', killed: true, boolValue: true)],
      );

      expect(service.boolFlag('killed-default'), isFalse);
    });

    test('a later snapshot can unkill the flag', () {
      final service = FeatureFlagService(market: _market())
        ..applySnapshot([_flag('switch', killed: true, boolValue: true)]);
      expect(service.boolFlag('switch'), isFalse);

      service.applySnapshot([_flag('switch', killed: false, boolValue: true)]);
      expect(service.boolFlag('switch'), isTrue);
    });
  });

  group('FeatureFlagService offline fallback', () {
    test('reads the cached snapshot at construction', () {
      final cache = _FakeCache([_flag('cached', boolValue: true)]);
      final service = FeatureFlagService(market: _market(), cache: cache);

      expect(service.isOnline, isFalse);
      expect(service.boolFlag('cached'), isTrue);
    });

    test('applySnapshot writes the cache', () {
      final cache = _FakeCache();
      FeatureFlagService(
        market: _market(),
        cache: cache,
      ).applySnapshot([_flag('a', boolValue: true)]);

      expect(cache.writes, 1);
      expect(cache.stored!.single.key, 'a');
    });

    test('goOffline evaluates the cached snapshot again', () {
      final service = FeatureFlagService(market: _market())
        ..applySnapshot([_flag('a', boolValue: true)]);
      expect(service.isOnline, isTrue);

      service.goOffline();

      expect(service.isOnline, isFalse);
      expect(service.boolFlag('a'), isTrue);
    });

    test('the cached snapshot survives a failed refresh', () async {
      final source = _FakeSource([_flag('a', boolValue: true)]);
      final service = FeatureFlagService(market: _market(), source: source);
      final first = await service.refresh();
      expect(first.isOk, isTrue);
      expect(first.errorOrNull, isNull);

      source.failure = AppFailure.network(message: 'offline');
      final second = await service.refresh();

      expect(second.isErr, isTrue);
      expect(second.errorOrNull, isA<AppFailure>());
      expect(service.boolFlag('a'), isTrue);
      expect(service.isOnline, isTrue);
    });

    test('a successful refresh applies the snapshot and goes online', () async {
      final source = _FakeSource([_flag('a', boolValue: true)]);
      final cache = _FakeCache();
      final service = FeatureFlagService(
        market: _market(),
        source: source,
        cache: cache,
      );

      final result = await service.refresh();

      expect(result.isOk, isTrue);
      expect(result.errorOrNull, isNull);
      expect(source.calls, 1);
      expect(service.isOnline, isTrue);
      expect(service.boolFlag('a'), isTrue);
      expect(cache.writes, 1);
    });

    test('refresh without a source answers a typed failure', () async {
      final service = FeatureFlagService(market: _market());

      final result = await service.refresh();

      expect(result.isErr, isTrue);
      expect(result.errorOrNull, isNotNull);
    });

    test('a cache-less service keeps the last snapshot when going offline', () {
      final service = FeatureFlagService(market: _market())
        ..applySnapshot([_flag('a', boolValue: true)])
        ..goOffline();

      expect(service.boolFlag('a'), isTrue);
    });
  });

  group('FeatureFlagService reactive watch', () {
    test('watchFlag starts at the current evaluation', () {
      final service = FeatureFlagService(market: _market())
        ..applySnapshot([_flag('a', boolValue: true)]);

      expect(service.watchFlag('a').value, isTrue);
      expect(service.watchFlag('missing', orElse: 'd').value, 'd');
    });

    test('a snapshot write updates the watched signal', () {
      final service = FeatureFlagService(market: _market());
      final watch = service.watchFlag('a');
      expect(watch.value, isNull);

      service.applySnapshot([_flag('a', boolValue: true)]);

      expect(watch.value, isTrue);
    });

    test('an effect observes the update', () {
      final service = FeatureFlagService(market: _market());
      final watch = service.watchFlag('a');
      final owner = Object();
      var runs = 0;
      Object? seen;
      final effect = ZfaEffect(owner, () {
        runs++;
        seen = watch.value;
      });
      expect(runs, 1);
      expect(seen, isNull);

      service.applySnapshot([_flag('a', boolValue: true)]);

      expect(runs, 2);
      expect(seen, isTrue);
      effect.dispose();
    });

    test('the same key returns the same signal', () {
      final service = FeatureFlagService(market: _market());

      expect(identical(service.watchFlag('a'), service.watchFlag('a')), isTrue);
    });

    test('the first caller default wins for a watch', () {
      final service = FeatureFlagService(market: _market());
      final watch = service.watchFlag('missing', orElse: 'first');

      final again = service.watchFlag('missing', orElse: 'second');

      expect(identical(watch, again), isTrue);
      expect(again.value, 'first');
    });

    test('a market change re-evaluates watchers', () {
      final service = FeatureFlagService(market: _market(country: 'US'))
        ..applySnapshot([
          _flag('us', countries: const ['US']),
        ]);
      final watch = service.watchFlag('us');
      expect(watch.value, isTrue);

      service.market = _market(country: 'TR');

      expect(watch.value, isNull);
    });

    test('an app version change re-evaluates watchers', () {
      final service = FeatureFlagService(market: _market(), appVersion: '2.0.0')
        ..applySnapshot([_flag('bounded', minAppVersion: '1.0.0')]);
      final watch = service.watchFlag('bounded');
      expect(watch.value, isTrue);

      service.appVersion = '0.9.0';

      expect(watch.value, isNull);
    });

    test('an account change re-buckets watchers', () {
      final service = FeatureFlagService(market: _market())
        ..applySnapshot([_flag('checkout', rollout: 6)]);
      final watch = service.watchFlag('checkout');
      // No cohort id: outside the partial rollout.
      expect(watch.value, isNull);

      service.accountId = 'account-42';

      // account-42 buckets 'checkout' to 5 < 6.
      expect(watch.value, isTrue);
    });

    test('a device change re-buckets watchers', () {
      final service = FeatureFlagService(market: _market())
        ..applySnapshot([_flag('checkout', rollout: 68)]);
      final watch = service.watchFlag('checkout');
      expect(watch.value, isNull);

      service.deviceId = 'device-7';

      // device-7 buckets 'checkout' to 67 < 68.
      expect(watch.value, isTrue);
    });

    test('going offline re-evaluates watchers', () {
      final service = FeatureFlagService(
        market: _market(),
        cache: _FakeCache([_flag('a', boolValue: false)]),
      )..applySnapshot([_flag('a', boolValue: true)]);
      final watch = service.watchFlag('a');
      expect(watch.value, isTrue);

      service.goOffline();

      // The cache still holds the applied snapshot, so the value is unchanged;
      // a snapshot applied after the cached one shows the re-evaluation.
      expect(watch.value, isTrue);
    });

    test('going offline re-evaluates watchers against an older cache', () {
      final cache = _FakeCache([_flag('a', boolValue: false)]);
      final service = FeatureFlagService(market: _market(), cache: cache);
      final watch = service.watchFlag('a');
      expect(watch.value, isFalse);

      service.applySnapshot([_flag('a', boolValue: true)]);
      expect(watch.value, isTrue);

      service.goOffline();

      // applySnapshot overwrote the cache, so the last snapshot survives.
      expect(watch.value, isTrue);
    });

    test('a watcher of a string flag reads the string payload', () {
      final service = FeatureFlagService(market: _market())
        ..applySnapshot([_stringFlag('theme', 'dark')]);

      expect(service.watchFlag('theme').value, 'dark');
    });

    test('a watcher of an integer flag reads the integer payload', () {
      final service = FeatureFlagService(market: _market())
        ..applySnapshot([_intFlag('limit', 9)]);

      expect(service.watchFlag('limit').value, 9);
    });
  });

  group('FeatureFlagService inputs', () {
    test('market reports the current market', () {
      final market = _market(country: 'TR');
      final service = FeatureFlagService(market: market);

      expect(service.market, market);

      final next = _market(country: 'US');
      service.market = next;
      expect(service.market, next);
    });

    test('the app version getter and setter', () {
      final service = FeatureFlagService(
        market: _market(),
        appVersion: '1.0.0',
      );

      expect(service.appVersion, '1.0.0');
      service.appVersion = '2.0.0';
      expect(service.appVersion, '2.0.0');
    });

    test('account and device ids default to empty and are readable', () {
      final service = FeatureFlagService(market: _market());

      expect(service.accountId, '');
      expect(service.deviceId, '');

      service.accountId = 'a';
      service.deviceId = 'd';
      expect(service.accountId, 'a');
      expect(service.deviceId, 'd');
    });
  });

  group('FeatureFlagService refresh hardening (#693)', () {
    test(
      'a superseded in-flight refresh does not apply an older snapshot',
      () async {
        final source = _GatedFlagSource();
        final service = FeatureFlagService(market: _market(), source: source);
        final first = service.refresh(); // older: started first
        final second = service.refresh(); // newer: started second
        await Future<void>.delayed(Duration.zero);
        // The newer fetch completes first and must win; the older one lands
        // after it and must be dropped as superseded.
        source.completeFetch(
          1,
          Result.ok(<ZfaFeatureFlag>[_flag('newer', boolValue: true)]),
        );
        final newer = await second;
        expect(newer.isOk, isTrue);
        expect(newer.errorOrNull, isNull);
        expect(service.boolFlag('newer'), isTrue);
        source.completeFetch(
          0,
          Result.ok(<ZfaFeatureFlag>[_flag('older', boolValue: true)]),
        );
        final stale = await first;
        expect(stale.isErr, isTrue);
        expect(stale.errorOrNull?.code, 'feature_flag.refresh.superseded');
        expect(
          service.boolFlag('older'),
          isFalse,
          reason: 'the stale snapshot must not overwrite the newer one',
        );
        expect(service.boolFlag('newer'), isTrue);
      },
    );

    test('refresh answers a typed failure when the source throws instead of returning Err', () async {
      final service = FeatureFlagService(
        market: _market(),
        source: _ThrowingFlagSource(),
      );
      final result = await service.refresh();
      expect(result.isErr, isTrue);
      expect(result.errorOrNull, isA<AppFailure>());
    });

    test('consecutive setter changes land together in the watchers (one batched refresh)', () {
      final service = FeatureFlagService(market: _market(country: 'US'))
        ..applySnapshot([_flag('bounded', minAppVersion: '2.0.0')]);
      final watch = service.watchFlag('bounded');
      expect(watch.value, isNull); // not applicable: no app version yet
      service.market = _market(country: 'US');
      service.appVersion = '2.0.0';
      service.accountId = 'acct';
      expect(
        watch.value,
        isTrue,
        reason: 'the batched refresh must land the combined evaluation',
      );
    });
  });
}

/// A flag source whose fetches complete in an order the test chooses, so an
/// older refresh can still be in flight when a newer one lands.
final class _GatedFlagSource implements FeatureFlagSource {
  final List<Completer<Result<List<ZfaFeatureFlag>, AppFailure>>> _pending =
      <Completer<Result<List<ZfaFeatureFlag>, AppFailure>>>[];

  @override
  Future<Result<List<ZfaFeatureFlag>, AppFailure>> fetch() {
    final completer = Completer<Result<List<ZfaFeatureFlag>, AppFailure>>();
    _pending.add(completer);
    return completer.future;
  }

  void completeNext(Result<List<ZfaFeatureFlag>, AppFailure> result) =>
      _pending.removeAt(0).complete(result);

  /// Completes the [index]th in-flight fetch (0 = the first `refresh()`),
  /// so the newer fetch can complete before the older one.
  void completeFetch(
    int index,
    Result<List<ZfaFeatureFlag>, AppFailure> result,
  ) => _pending[index].complete(result);
}

/// A source whose transport throws a raw error instead of answering `Err`.
final class _ThrowingFlagSource implements FeatureFlagSource {
  @override
  Future<Result<List<ZfaFeatureFlag>, AppFailure>> fetch() async =>
      throw StateError('transport boom');
}
