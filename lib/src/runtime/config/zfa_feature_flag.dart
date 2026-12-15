import 'package:zorphy_annotation/zorphy_annotation.dart';

part 'zfa_feature_flag.zorphy.dart';

/// The payload a [ZfaFeatureFlag] carries (zuraffa_core#350).
///
/// A flag is typed once, in the remote config, and read through the matching
/// evaluator (`boolFlag`, `stringFlag`, `intFlag`): a typed read of a flag of
/// another type is a configuration mistake, and answers the caller's default
/// instead of a silently coerced value.
enum ZfaFeatureFlagType { boolean, string, integer }

/// One feature flag as served by remote config (zuraffa_core#350).
///
/// The flag carries its payload ([boolValue] / [stringValue] / [intValue]),
/// its targeting rules ([countries], [languages], [minAppVersion],
/// [maxAppVersion]) and its staged rollout ([rolloutPercentage]) beside the
/// [killed] kill-switch. `FeatureFlagService` is the only evaluator: it decides
/// whether this flag applies to a market and a device, so the rules stay in
/// one place instead of being re-derived by every app.
///
/// It is a Zorphy value archetype (AGENTS.md rules 7 and 10): equality,
/// `copyWith`, lenses and the wire codec are generated from the fields below,
/// never hand-written. Remote config crosses a wire, so this value carries the
/// generated codec rather than a hand-rolled one.
@ZorphyValue()
@immutable
abstract class $ZfaFeatureFlag {
  /// The flag's stable remote-config key (`checkout.v2`).
  final String key;

  /// The payload type of this flag.
  final ZfaFeatureFlagType type;

  /// The boolean payload, read when [type] is [ZfaFeatureFlagType.boolean].
  final bool boolValue;

  /// The string payload, read when [type] is [ZfaFeatureFlagType.string].
  final String stringValue;

  /// The integer payload, read when [type] is [ZfaFeatureFlagType.integer].
  final int intValue;

  /// The instant kill-switch: a killed flag never applies, whatever the
  /// targeting and rollout say.
  final bool killed;

  /// The staged rollout percentage, `0..100`, of the eligible cohort.
  ///
  /// A value at or above `100` applies to every eligible device; anything
  /// lower is bucketed deterministically by the device's cohort id.
  final int rolloutPercentage;

  /// The ISO-3166-1 alpha-2 markets this flag is limited to.
  ///
  /// Empty means every market. Matching is case-insensitive.
  final List<String> countries;

  /// The BCP-47 language prefixes this flag is limited to (`tr`, `zh-Hant`).
  ///
  /// Empty means every language. A market's tag matches when it equals a
  /// prefix or starts with it plus a `-` (`tr-TR` matches `tr`).
  final List<String> languages;

  /// The inclusive minimum app version; empty means no floor.
  final String minAppVersion;

  /// The inclusive maximum app version; empty means no ceiling.
  final String maxAppVersion;

  const $ZfaFeatureFlag({
    required this.key,
    this.type = ZfaFeatureFlagType.boolean,
    this.boolValue = false,
    this.stringValue = '',
    this.intValue = 0,
    this.killed = false,
    this.rolloutPercentage = 100,
    this.countries = const <String>[],
    this.languages = const <String>[],
    this.minAppVersion = '',
    this.maxAppVersion = '',
  });
}
