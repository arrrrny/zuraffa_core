import 'package:zorphy_annotation/zorphy_annotation.dart';

part 'zfa_market_context.zorphy.dart';

/// The market a device operates in, decoupled from its language (#347).
///
/// A translation catalog is keyed by **language**, while currency, payment
/// channels, tax rules, number/date formatting, text direction and time zone
/// are properties of the **market**. Coupling the two is what explodes a
/// catalog into a `language × country` matrix (`strings_tr_AU`,
/// `strings_nl_EE`, …): 273 files for a handful of languages. This value keeps
/// the dimensions independent, so a country costs one market row instead of a
/// whole catalog.
///
/// It is a Zorphy value archetype (AGENTS.md rules 7 and 10): equality,
/// `copyWith`, lenses and the wire codec are generated from the fields below,
/// never hand-written.
@ZorphyValue()
@immutable
abstract class $ZfaMarketContext {
  /// The BCP-47 language tag that selects the translation catalog
  /// (`tr`, `zh-Hant`).
  ///
  /// Script and region subtags are allowed; `I18nService` derives the
  /// fallback chain from this tag.
  final String languageTag;

  /// The ISO-3166-1 alpha-2 country code of the market (`TR`, `US`).
  final String countryCode;

  /// The ISO-4217 currency code the market settles in (`TRY`, `USD`, `JPY`).
  final String currencyCode;

  /// The IANA time-zone id of the market (`Europe/Istanbul`).
  final String timeZoneId;

  /// Whether the market's script is written right-to-left.
  ///
  /// Carried explicitly instead of derived: a language can be written in
  /// either direction (`az` in Latin vs Arabic script), so direction is a
  /// market fact, not a language fact.
  final bool isRtl;

  const $ZfaMarketContext({
    required this.languageTag,
    required this.countryCode,
    required this.currencyCode,
    required this.timeZoneId,
    required this.isRtl,
  });
}
