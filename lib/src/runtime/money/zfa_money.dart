import 'package:zorphy_annotation/zorphy_annotation.dart';

part 'zfa_money.zorphy.dart';

/// An exact monetary amount: an integer count of minor units plus the
/// ISO-4217 currency that scales it (#347).
///
/// Money never crosses a boundary as a `double`: `0.1 + 0.2` is not `0.3`, and
/// a settlement that rounds differently on each side of a boundary loses
/// cents. [amountMinor] is the exact integer the currency actually counts
/// (cents for USD, kuruş for TRY, yen for JPY, fils for KWD), and the
/// currency's exponent is resolved through
/// `zfaIso4217MinorUnitDigits` in `zfa_money_extensions.dart`.
///
/// It is a Zorphy value archetype (AGENTS.md rules 7 and 10): equality,
/// `copyWith`, lenses and the canonical wire codec (`toWire` / `fromWire`) are
/// generated from the fields below, never hand-written.
@ZorphyValue()
@immutable
abstract class $ZfaMoney {
  /// The exact amount, counted in the currency's minor unit.
  ///
  /// Negative for a refund, a debit or a balance owed.
  final int amountMinor;

  /// The ISO-4217 currency code ([amountMinor] is expressed in it).
  final String currencyCode;

  const $ZfaMoney({required this.amountMinor, required this.currencyCode});
}

/// An exact foreign-exchange rate, as a rational number (#347).
///
/// A floating-point rate reintroduces exactly the rounding error
/// [ZfaMoney] exists to remove, so the rate is kept as an exact fraction:
/// one major unit of the source currency buys [numerator] / [denominator]
/// major units of the target currency. `ZfaMoney.add` validates that both
/// terms are positive and rounds the converted amount once, at the end, to the
/// target currency's minor unit.
///
/// It is a Zorphy value archetype like [ZfaMoney]: equality, `copyWith` and
/// the wire codec are generated.
@ZorphyValue()
@immutable
abstract class $ZfaFxRate {
  /// Numerator of the exact rate (target major units per source major unit);
  /// must be positive to be usable.
  final int numerator;

  /// Denominator of the exact rate; must be positive to be usable.
  final int denominator;

  const $ZfaFxRate({required this.numerator, required this.denominator});
}
