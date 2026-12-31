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

final class _FakePolicySource implements AppVersionPolicySource {
  _FakePolicySource([this.policy]);

  ZfaAppVersionPolicy? policy;
  AppFailure? failure;
  int calls = 0;

  @override
  Future<Result<ZfaAppVersionPolicy?, AppFailure>> fetch() async {
    calls++;
    final failure = this.failure;
    if (failure != null) return Result.err(failure);
    return Result.ok(policy);
  }
}

final class _ThrowingSource implements AppVersionPolicySource {
  @override
  Future<Result<ZfaAppVersionPolicy?, AppFailure>> fetch() async =>
      throw StateError('transport exploded');
}

void main() {
  group('AppVersionGateService status', () {
    test('a device at the minimum supported version is supported', () {
      final service = AppVersionGateService(
        market: _market(),
        currentVersion: '1.0.0',
        policy: const ZfaAppVersionPolicy(
          minimumSupportedVersion: '1.0.0',
          latestVersion: '1.0.0',
        ),
      );

      expect(service.status, AppVersionStatus.supported);
    });

    test('a device below the minimum must force upgrade', () {
      final service = AppVersionGateService(
        market: _market(),
        currentVersion: '0.9.0',
        policy: const ZfaAppVersionPolicy(minimumSupportedVersion: '1.0.0'),
      );

      expect(service.status, AppVersionStatus.forceUpgradeRequired);
    });

    test('a device between the minimum and the latest gets a soft upgrade', () {
      final service = AppVersionGateService(
        market: _market(),
        currentVersion: '1.5.0',
        policy: const ZfaAppVersionPolicy(
          minimumSupportedVersion: '1.0.0',
          latestVersion: '2.0.0',
        ),
      );

      expect(service.status, AppVersionStatus.softUpgradeAvailable);
    });

    test('a device at the latest is supported', () {
      final service = AppVersionGateService(
        market: _market(),
        currentVersion: '2.0.0',
        policy: const ZfaAppVersionPolicy(latestVersion: '2.0.0'),
      );

      expect(service.status, AppVersionStatus.supported);
    });

    test('a device above the latest is supported', () {
      final service = AppVersionGateService(
        market: _market(),
        currentVersion: '2.1.0',
        policy: const ZfaAppVersionPolicy(latestVersion: '2.0.0'),
      );

      expect(service.status, AppVersionStatus.supported);
    });

    test('an empty policy supports every device', () {
      final service = AppVersionGateService(
        market: _market(),
        currentVersion: '0.0.1',
      );

      expect(service.status, AppVersionStatus.supported);
    });

    test('an unknown current version is supported, never bricked', () {
      final service = AppVersionGateService(
        market: _market(),
        policy: const ZfaAppVersionPolicy(
          minimumSupportedVersion: '9.0.0',
          latestVersion: '9.1.0',
        ),
      );

      expect(service.currentVersion, '');
      expect(service.status, AppVersionStatus.supported);
    });

    test('force upgrade outranks the soft upgrade', () {
      final service = AppVersionGateService(
        market: _market(),
        currentVersion: '1.0.0',
        policy: const ZfaAppVersionPolicy(
          minimumSupportedVersion: '2.0.0',
          latestVersion: '3.0.0',
        ),
      );

      expect(service.status, AppVersionStatus.forceUpgradeRequired);
    });

    test('a prerelease is below its release', () {
      final service = AppVersionGateService(
        market: _market(),
        currentVersion: '2.0.0-beta.1',
        policy: const ZfaAppVersionPolicy(latestVersion: '2.0.0'),
      );

      expect(service.status, AppVersionStatus.softUpgradeAvailable);
    });
  });

  group('AppVersionGateService maintenance', () {
    test('an all-market maintenance is regional maintenance', () {
      final service = AppVersionGateService(
        market: _market(),
        policy: const ZfaAppVersionPolicy(maintenance: true),
      );

      expect(service.status, AppVersionStatus.regionalMaintenance);
    });

    test('maintenance applies only in the listed countries', () {
      final service = AppVersionGateService(
        market: _market(country: 'US'),
        policy: const ZfaAppVersionPolicy(
          maintenance: true,
          maintenanceCountries: ['TR'],
        ),
      );

      expect(service.status, AppVersionStatus.supported);
    });

    test('maintenance country matching is case-insensitive', () {
      final service = AppVersionGateService(
        market: _market(country: 'TR'),
        policy: const ZfaAppVersionPolicy(
          maintenance: true,
          maintenanceCountries: ['tr'],
        ),
      );

      expect(service.status, AppVersionStatus.regionalMaintenance);
    });

    test('maintenance outranks the force upgrade', () {
      final service = AppVersionGateService(
        market: _market(country: 'TR'),
        currentVersion: '0.1.0',
        policy: const ZfaAppVersionPolicy(
          minimumSupportedVersion: '9.0.0',
          maintenance: true,
          maintenanceCountries: ['TR'],
        ),
      );

      expect(service.status, AppVersionStatus.regionalMaintenance);
    });

    test('an inactive maintenance is ignored', () {
      final service = AppVersionGateService(
        market: _market(country: 'TR'),
        policy: const ZfaAppVersionPolicy(
          maintenance: false,
          maintenanceCountries: ['TR'],
        ),
      );

      expect(service.status, AppVersionStatus.supported);
    });
  });

  group('AppVersionGateService message keys', () {
    test('each status maps to its policy message key', () {
      final service = AppVersionGateService(
        market: _market(),
        policy: const ZfaAppVersionPolicy(
          softUpgradeMessageKey: 'soft',
          forceUpgradeMessageKey: 'force',
          maintenanceMessageKey: 'maintenance',
        ),
      );

      expect(
        service.messageKeyFor(AppVersionStatus.softUpgradeAvailable),
        'soft',
      );
      expect(
        service.messageKeyFor(AppVersionStatus.forceUpgradeRequired),
        'force',
      );
      expect(
        service.messageKeyFor(AppVersionStatus.regionalMaintenance),
        'maintenance',
      );
    });

    test('a supported app has no message key', () {
      final service = AppVersionGateService(market: _market());

      expect(service.messageKeyFor(AppVersionStatus.supported), isNull);
    });
  });

  group('AppVersionGateService store urls', () {
    test('a supported app has no store url', () {
      final service = AppVersionGateService(
        market: _market(),
        policy: const ZfaAppVersionPolicy(storeUrl: 'https://store'),
      );

      expect(service.storeUrlFor(AppVersionStatus.supported), isNull);
    });

    test('the country override wins', () {
      final service = AppVersionGateService(
        market: _market(country: 'TR'),
        policy: const ZfaAppVersionPolicy(
          storeUrl: 'https://default',
          storeUrlsByCountry: {'TR': 'https://tr'},
        ),
      );

      expect(
        service.storeUrlFor(AppVersionStatus.forceUpgradeRequired),
        'https://tr',
      );
    });

    test('the country override is matched case-insensitively', () {
      final service = AppVersionGateService(
        market: _market(country: 'TR'),
        policy: const ZfaAppVersionPolicy(
          storeUrl: 'https://default',
          storeUrlsByCountry: {'tr': 'https://tr'},
        ),
      );

      expect(
        service.storeUrlFor(AppVersionStatus.softUpgradeAvailable),
        'https://tr',
      );
    });

    test('the default store url is the fallback', () {
      final service = AppVersionGateService(
        market: _market(country: 'US'),
        policy: const ZfaAppVersionPolicy(
          storeUrl: 'https://default',
          storeUrlsByCountry: {'TR': 'https://tr'},
        ),
      );

      expect(
        service.storeUrlFor(AppVersionStatus.forceUpgradeRequired),
        'https://default',
      );
    });

    test('an empty country override falls back to the default', () {
      final service = AppVersionGateService(
        market: _market(country: 'TR'),
        policy: const ZfaAppVersionPolicy(
          storeUrl: 'https://default',
          storeUrlsByCountry: {'TR': ''},
        ),
      );

      expect(
        service.storeUrlFor(AppVersionStatus.forceUpgradeRequired),
        'https://default',
      );
    });

    test('no configured store url answers null', () {
      final service = AppVersionGateService(market: _market());

      expect(
        service.storeUrlFor(AppVersionStatus.forceUpgradeRequired),
        isNull,
      );
    });
  });

  group('AppVersionGateService reactive watch', () {
    test('watchStatus starts at the current status and is stable', () {
      final service = AppVersionGateService(
        market: _market(),
        currentVersion: '0.5.0',
        policy: const ZfaAppVersionPolicy(minimumSupportedVersion: '1.0.0'),
      );

      expect(
        service.watchStatus().value,
        AppVersionStatus.forceUpgradeRequired,
      );
      expect(identical(service.watchStatus(), service.watchStatus()), isTrue);
    });

    test('a policy change updates the signal', () {
      final service = AppVersionGateService(
        market: _market(),
        currentVersion: '1.0.0',
      );
      final watch = service.watchStatus();
      expect(watch.value, AppVersionStatus.supported);

      service.applyPolicy(
        const ZfaAppVersionPolicy(minimumSupportedVersion: '2.0.0'),
      );

      expect(watch.value, AppVersionStatus.forceUpgradeRequired);
    });

    test('a market change updates the signal', () {
      final service = AppVersionGateService(
        market: _market(country: 'US'),
        policy: const ZfaAppVersionPolicy(
          maintenance: true,
          maintenanceCountries: ['TR'],
        ),
      );
      final watch = service.watchStatus();
      expect(watch.value, AppVersionStatus.supported);

      service.market = _market(country: 'TR');

      expect(watch.value, AppVersionStatus.regionalMaintenance);
    });

    test('a version change updates the signal', () {
      final service = AppVersionGateService(
        market: _market(),
        currentVersion: '1.0.0',
        policy: const ZfaAppVersionPolicy(latestVersion: '2.0.0'),
      );
      final watch = service.watchStatus();
      expect(watch.value, AppVersionStatus.softUpgradeAvailable);

      service.currentVersion = '2.0.0';

      expect(watch.value, AppVersionStatus.supported);
    });

    test('an effect observes the change', () {
      final service = AppVersionGateService(
        market: _market(),
        currentVersion: '1.0.0',
      );
      final watch = service.watchStatus();
      final owner = Object();
      var runs = 0;
      AppVersionStatus? seen;
      final effect = ZfaEffect(owner, () {
        runs++;
        seen = watch.value;
      });
      expect(runs, 1);
      expect(seen, AppVersionStatus.supported);

      service.currentVersion = '0.1.0';
      service.applyPolicy(
        const ZfaAppVersionPolicy(minimumSupportedVersion: '1.0.0'),
      );

      expect(runs, greaterThan(1));
      expect(seen, AppVersionStatus.forceUpgradeRequired);
      effect.dispose();
    });
  });

  group('AppVersionGateService refresh', () {
    test('a successful refresh applies the policy', () async {
      final source = _FakePolicySource(
        const ZfaAppVersionPolicy(minimumSupportedVersion: '2.0.0'),
      );
      final service = AppVersionGateService(
        market: _market(),
        currentVersion: '1.0.0',
        source: source,
      );

      final result = await service.refresh();

      expect(result.isOk, isTrue);
      expect(result.errorOrNull, isNull);
      expect(source.calls, 1);
      expect(service.status, AppVersionStatus.forceUpgradeRequired);
    });

    test('a null policy leaves the policy unchanged', () async {
      final source = _FakePolicySource();
      final service = AppVersionGateService(
        market: _market(),
        currentVersion: '1.0.0',
        policy: const ZfaAppVersionPolicy(latestVersion: '2.0.0'),
        source: source,
      );

      final result = await service.refresh();

      expect(result.isOk, isTrue);
      expect(result.errorOrNull, isNull);
      expect(service.status, AppVersionStatus.softUpgradeAvailable);
    });

    test('a failed refresh keeps the policy and answers the failure', () async {
      final source = _FakePolicySource(
        const ZfaAppVersionPolicy(minimumSupportedVersion: '2.0.0'),
      )..failure = AppFailure.network(message: 'offline');
      final service = AppVersionGateService(
        market: _market(),
        currentVersion: '1.0.0',
        source: source,
      );

      final result = await service.refresh();

      expect(result.isErr, isTrue);
      expect(result.errorOrNull, isA<AppFailure>());
      expect(service.status, AppVersionStatus.supported);
    });

    test('a source that throws a raw error answers a typed failure and keeps the policy', () async {
      // The refresh catch (zuraffa_core#693): a transport that throws a raw
      // error instead of answering Err must not escape refresh() as a throw.
      final service = AppVersionGateService(
        market: _market(),
        currentVersion: '1.0.0',
        policy: const ZfaAppVersionPolicy(latestVersion: '3.0.0'),
        source: _ThrowingSource(),
      );

      final result = await service.refresh();

      expect(result.isErr, isTrue);
      expect(result.errorOrNull, isA<AppFailure>());
      expect(service.status, AppVersionStatus.softUpgradeAvailable);
    });

    test('refresh without a source answers a typed failure', () async {
      final service = AppVersionGateService(market: _market());

      final result = await service.refresh();

      expect(result.isErr, isTrue);
      expect(result.errorOrNull, isNotNull);
    });

    test('a source that throws a raw error answers a typed failure', () async {
      // The `on Object` guard in refresh (app_version_gate_service.dart:184): a
      // transport that throws instead of answering `Err` must not escape.
      final service = AppVersionGateService(
        market: _market(),
        currentVersion: '1.0.0',
        source: _ThrowingPolicySource(),
      );

      final result = await service.refresh();

      expect(result.isErr, isTrue);
      expect(result.errorOrNull, isA<AppFailure>());
    });
  });

  group('AppVersionGateService inputs', () {
    test('market and current version are readable and writable', () {
      final market = _market(country: 'TR');
      final service = AppVersionGateService(
        market: market,
        currentVersion: '1.0.0',
      );

      expect(service.market, market);
      expect(service.currentVersion, '1.0.0');

      service.market = _market(country: 'US');
      service.currentVersion = '1.1.0';
      expect(service.market.countryCode, 'US');
      expect(service.currentVersion, '1.1.0');
    });

    test('the policy is readable', () {
      const policy = ZfaAppVersionPolicy(latestVersion: '3.0.0');
      final service = AppVersionGateService(market: _market(), policy: policy);

      expect(service.policy, policy);
    });

    test('blocksApp only for the blocking statuses', () {
      final service = AppVersionGateService(
        market: _market(),
        currentVersion: '1.0.0',
        policy: const ZfaAppVersionPolicy(latestVersion: '2.0.0'),
      );

      expect(service.blocksApp, isFalse); // soft upgrade

      service.applyPolicy(
        const ZfaAppVersionPolicy(minimumSupportedVersion: '2.0.0'),
      );
      expect(service.blocksApp, isTrue); // force upgrade

      service.applyPolicy(const ZfaAppVersionPolicy(maintenance: true));
      expect(service.blocksApp, isTrue); // maintenance

      service.applyPolicy(const ZfaAppVersionPolicy());
      expect(service.blocksApp, isFalse); // supported
    });
  });

  group('AppVersionGateService refresh hardening (#693)', () {
    test(
      'a whitespace-only currentVersion is unknown, not an ancient version',
      () {
        final service = AppVersionGateService(
          market: _market(),
          currentVersion: '   ',
          policy: const ZfaAppVersionPolicy(
            minimumSupportedVersion: '0.1.0',
            latestVersion: '9.9.9',
          ),
        );
        expect(service.status, AppVersionStatus.supported);
      },
    );

    test(
      'a transport that throws a raw error answers a typed failure and keeps '
      'the policy it had (#693)',
      () async {
        final policy = const ZfaAppVersionPolicy(latestVersion: '2.0.0');
        final service = AppVersionGateService(
          market: _market(),
          currentVersion: '1.0.0',
          policy: policy,
          source: _ThrowingPolicySource(),
        );

        final result = await service.refresh();

        expect(result.isErr, isTrue);
        expect(result.errorOrNull, isA<AppFailure>());
        expect(
          service.policy,
          policy,
          reason: 'a throwing transport must not replace the held policy',
        );
      },
    );

    test('a superseded in-flight refresh does not apply an older policy', () async {
      final source = _GatedPolicySource();
      final service = AppVersionGateService(
        market: _market(),
        currentVersion: '1.0.0',
        source: source,
      );
      final first = service.refresh(); // older: started first
      final second = service.refresh(); // newer: started second
      await Future<void>.delayed(Duration.zero);
      // The newer fetch completes first and must win; the older one lands
      // after it and must be dropped as superseded.
      source.completeFetch(
        1,
        Result.ok(const ZfaAppVersionPolicy(latestVersion: '2.0.0')),
      );
      final newer = await second;
      expect(newer.isOk, isTrue);
      expect(newer.errorOrNull, isNull);
      source.completeFetch(
        0,
        Result.ok(const ZfaAppVersionPolicy(latestVersion: '1.0.0')),
      );
      final stale = await first;
      expect(stale.isErr, isTrue);
      expect(stale.errorOrNull?.code, 'app_version.refresh.superseded');
      expect(
        service.policy.latestVersion,
        '2.0.0',
        reason:
            'the newer snapshot must win; the stale one must not overwrite it',
      );
    });

    test(
      'a source that throws a raw error answers a typed failure and keeps the '
      'policy',
      () async {
        final service = AppVersionGateService(
          market: _market(),
          currentVersion: '1.0.0',
          policy: const ZfaAppVersionPolicy(latestVersion: '2.0.0'),
          source: const _ThrowingPolicySource(),
        );

        final result = await service.refresh();

        expect(result.isErr, isTrue);
        expect(result.errorOrNull, isA<UnexpectedFailure>());
        expect(result.errorOrNull!.message, contains('transport exploded'));
        expect(service.policy.latestVersion, '2.0.0');
      },
    );
  });
}

final class _ThrowingPolicySource implements AppVersionPolicySource {
  const _ThrowingPolicySource();

  @override
  Future<Result<ZfaAppVersionPolicy?, AppFailure>> fetch() async =>
      throw StateError('transport exploded');
}

/// A policy source whose fetches complete in an order the test chooses, so an
/// older refresh can still be in flight when a newer one lands.
final class _GatedPolicySource implements AppVersionPolicySource {
  final List<Completer<Result<ZfaAppVersionPolicy?, AppFailure>>> _pending =
      <Completer<Result<ZfaAppVersionPolicy?, AppFailure>>>[];

  @override
  Future<Result<ZfaAppVersionPolicy?, AppFailure>> fetch() {
    final completer = Completer<Result<ZfaAppVersionPolicy?, AppFailure>>();
    _pending.add(completer);
    return completer.future;
  }

  void completeNext(Result<ZfaAppVersionPolicy?, AppFailure> result) =>
      _pending.removeAt(0).complete(result);

  /// Completes the [index]th in-flight fetch (0 = the first `refresh()`),
  /// so the newer fetch can complete before the older one.
  void completeFetch(
    int index,
    Result<ZfaAppVersionPolicy?, AppFailure> result,
  ) => _pending[index].complete(result);
}
