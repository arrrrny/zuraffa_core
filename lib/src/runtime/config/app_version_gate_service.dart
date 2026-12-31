/// The app version gate for the runtime kernel (zuraffa_core#350).
///
/// A backend deprecates a client long before the stores show it: the gate turns
/// the remote policy into one status an app can render, so a deprecated client
/// shows an upgrade sheet instead of failing every request. It performs no I/O
/// of its own: [refresh] goes through the host-backed [AppVersionPolicySource].
library;

import '../context/zfa_market_context.dart';
import '../failure/app_failure.dart';
import '../failure/result.dart';
import '../signals/zfa_signals.dart';
import 'zfa_app_version.dart';
import 'zfa_app_version_policy.dart';

/// What the app should do about its version (zuraffa_core#350).
///
/// [supported] is the normal state; [softUpgradeAvailable] offers an upgrade;
/// [forceUpgradeRequired] blocks the app until it upgrades; and
/// [regionalMaintenance] blocks it while its market is serviced, with or
/// without an upgrade available.
enum AppVersionStatus {
  supported,
  softUpgradeAvailable,
  forceUpgradeRequired,
  regionalMaintenance,
}

/// The remote-config transport a host backs for the version policy
/// (zuraffa_core#350).
abstract class AppVersionPolicySource {
  /// Fetches the current policy, or `null` when the backend has none.
  ///
  /// A transport failure is an `Err` carrying its typed [AppFailure]; the gate
  /// then keeps the policy it already had.
  Future<Result<ZfaAppVersionPolicy?, AppFailure>> fetch();
}

/// Evaluates [ZfaAppVersionPolicy] for one market and app version
/// (zuraffa_core#350).
///
/// [status] applies the policy in fixed precedence:
///
/// 1. [AppVersionStatus.regionalMaintenance] when maintenance is active for
///    the market;
/// 2. [AppVersionStatus.forceUpgradeRequired] below the minimum supported
///    version;
/// 3. [AppVersionStatus.softUpgradeAvailable] below the latest version;
/// 4. [AppVersionStatus.supported].
///
/// An empty [currentVersion] means unknown, and answers [supported]: a gate
/// that cannot read the device's version must never brick it. [watchStatus]
/// exposes the same verdict as a [ZfaSignal] that updates on every policy,
/// market or version change, and [messageKeyFor] / [storeUrlFor] give the UI
/// its localized copy and listing link.
final class AppVersionGateService {
  /// Creates a gate for [market] and [currentVersion] over [policy].
  ///
  /// [source] is the remote transport [refresh] reads; without one the gate
  /// still evaluates [policy].
  AppVersionGateService({
    required this._market,
    this._currentVersion = '',
    this._policy = const ZfaAppVersionPolicy(),
    this._source,
  }) {
    _status = ZfaSignal<AppVersionStatus>(this, status);
  }

  ZfaMarketContext _market;
  String _currentVersion;
  ZfaAppVersionPolicy _policy;
  final AppVersionPolicySource? _source;
  late final ZfaSignal<AppVersionStatus> _status;

  /// Incremented per [refresh]; a result whose generation is older than the
  /// current one is superseded and must not apply over the newer snapshot
  /// (zuraffa_core#693).
  int _refreshGeneration = 0;

  /// The market the maintenance regions are matched against.
  ZfaMarketContext get market => _market;

  /// Re-evaluates the status, and updates the active watch.
  set market(ZfaMarketContext value) {
    _market = value;
    _refresh();
  }

  /// The running app version; empty means unknown.
  String get currentVersion => _currentVersion;

  /// Re-evaluates the status, and updates the active watch.
  set currentVersion(String value) {
    _currentVersion = value;
    _refresh();
  }

  /// The policy currently evaluated.
  ZfaAppVersionPolicy get policy => _policy;

  /// The verdict right now.
  AppVersionStatus get status {
    if (_isMaintenanceActive) return AppVersionStatus.regionalMaintenance;
    if (_currentVersion.trim().isEmpty) return AppVersionStatus.supported;
    if (_policy.minimumSupportedVersion.isNotEmpty &&
        compareAppVersions(_currentVersion, _policy.minimumSupportedVersion) <
            0) {
      return AppVersionStatus.forceUpgradeRequired;
    }
    if (_policy.latestVersion.isNotEmpty &&
        compareAppVersions(_currentVersion, _policy.latestVersion) < 0) {
      return AppVersionStatus.softUpgradeAvailable;
    }
    return AppVersionStatus.supported;
  }

  /// Whether the status blocks the app: a forced upgrade or a maintenance
  /// window.
  bool get blocksApp =>
      status == AppVersionStatus.forceUpgradeRequired ||
      status == AppVersionStatus.regionalMaintenance;

  /// The status as a reactive signal, owned by this service.
  ///
  /// Repeated calls return the same signal; it updates whenever the policy,
  /// the market or the current version changes.
  ZfaSignal<AppVersionStatus> watchStatus() => _status;

  /// The localized message key for [status], or `null` when the app is
  /// supported.
  String? messageKeyFor(AppVersionStatus status) => switch (status) {
    AppVersionStatus.supported => null,
    AppVersionStatus.softUpgradeAvailable => _policy.softUpgradeMessageKey,
    AppVersionStatus.forceUpgradeRequired => _policy.forceUpgradeMessageKey,
    AppVersionStatus.regionalMaintenance => _policy.maintenanceMessageKey,
  };

  /// The store listing for [status], or `null` when the app is supported or
  /// no URL is configured.
  ///
  /// The market's own override wins over the default [ZfaAppVersionPolicy
  /// .storeUrl]; a market with no (or an empty) override falls back to it.
  String? storeUrlFor(AppVersionStatus status) {
    if (status == AppVersionStatus.supported) return null;
    final countryCode = _market.countryCode.toUpperCase();
    for (final entry in _policy.storeUrlsByCountry.entries) {
      if (entry.key.toUpperCase() == countryCode && entry.value.isNotEmpty) {
        return entry.value;
      }
    }
    return _policy.storeUrl.isEmpty ? null : _policy.storeUrl;
  }

  /// Replaces the policy and re-evaluates.
  void applyPolicy(ZfaAppVersionPolicy policy) {
    _policy = policy;
    _refresh();
  }

  /// Fetches through [source] and applies the policy.
  ///
  /// A failed fetch keeps the current policy and returns the transport's typed
  /// failure. Answers a typed failure when no [AppVersionPolicySource] was
  /// configured.
  Future<Result<void, AppFailure>> refresh() async {
    final source = _source;
    if (source == null) {
      return Result<void, AppFailure>.err(
        AppFailure.unexpected(
          message:
              'AppVersionGateService.refresh needs an AppVersionPolicySource',
        ),
      );
    }
    final generation = ++_refreshGeneration;
    final Result<ZfaAppVersionPolicy?, AppFailure> fetched;
    try {
      fetched = await source.fetch();
    } on Object catch (error, stackTrace) {
      // A transport that throws a raw error instead of answering `Err` must
      // not escape `refresh()` as a throw: the gate answers a typed failure
      // and keeps the policy it had (zuraffa_core#693).
      return Result<void, AppFailure>.err(AppFailure.from(error, stackTrace));
    }
    if (generation != _refreshGeneration) {
      // A newer refresh started after this one: this result is stale and
      // must not apply the older policy over the newer snapshot.
      return Result<void, AppFailure>.err(
        AppFailure.interrupted(
          message: 'app version refresh superseded by a newer refresh',
          code: 'app_version.refresh.superseded',
        ),
      );
    }
    return fetched.fold<Result<void, AppFailure>>((policy) {
      if (policy != null) applyPolicy(policy);
      return Result<void, AppFailure>.ok(null);
    }, (failure) => Result<void, AppFailure>.err(failure));
  }

  bool get _isMaintenanceActive =>
      _policy.maintenance &&
      (_policy.maintenanceCountries.isEmpty ||
          _policy.maintenanceCountries.any(
            (country) =>
                country.toUpperCase() == _market.countryCode.toUpperCase(),
          ));

  void _refresh() {
    _status.value = status;
  }
}
