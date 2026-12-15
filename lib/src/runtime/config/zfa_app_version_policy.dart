import 'package:zorphy_annotation/zorphy_annotation.dart';

part 'zfa_app_version_policy.zorphy.dart';

/// The remote-config policy `AppVersionGateService` evaluates
/// (zuraffa_core#350).
///
/// It is the server's half of the version gate: the oldest version still
/// supported, the current store version, the store URLs per market, and
/// whether a regional maintenance is in effect. The service combines it with
/// the device's version and market to produce an `AppVersionStatus`.
///
/// It is a Zorphy value archetype (AGENTS.md rules 7 and 10): equality,
/// `copyWith`, lenses and the wire codec are generated from the fields below,
/// never hand-written. Remote config crosses a wire, so this value carries the
/// generated codec rather than a hand-rolled one.
@ZorphyValue()
@immutable
abstract class $ZfaAppVersionPolicy {
  /// The oldest app version still supported.
  ///
  /// A device below it must upgrade before the backend will serve it; empty
  /// means no floor.
  final String minimumSupportedVersion;

  /// The current version on the stores.
  ///
  /// A supported device below it is offered a soft upgrade; empty means the
  /// service never advertises one.
  final String latestVersion;

  /// The store URL every market uses unless [storeUrlsByCountry] overrides it.
  final String storeUrl;

  /// Per-market store overrides, keyed by ISO-3166-1 alpha-2 country code.
  ///
  /// A market can have its own listing (a regional store) or its own app id;
  /// an unknown market falls back to [storeUrl].
  final Map<String, String> storeUrlsByCountry;

  /// Whether a maintenance window is in effect for some markets.
  final bool maintenance;

  /// The markets in maintenance; empty means every market while
  /// [maintenance] is set.
  final List<String> maintenanceCountries;

  /// The localized message key for a soft upgrade.
  final String softUpgradeMessageKey;

  /// The localized message key for a forced upgrade.
  final String forceUpgradeMessageKey;

  /// The localized message key for a maintenance window.
  final String maintenanceMessageKey;

  const $ZfaAppVersionPolicy({
    this.minimumSupportedVersion = '',
    this.latestVersion = '',
    this.storeUrl = '',
    this.storeUrlsByCountry = const <String, String>{},
    this.maintenance = false,
    this.maintenanceCountries = const <String>[],
    this.softUpgradeMessageKey = 'app.version.soft_upgrade',
    this.forceUpgradeMessageKey = 'app.version.force_upgrade',
    this.maintenanceMessageKey = 'app.version.maintenance',
  });
}
