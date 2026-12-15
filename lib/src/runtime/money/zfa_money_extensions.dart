import '../failure/app_failure.dart';
import '../failure/result.dart';
import 'zfa_money.dart';

/// The ISO-4217 currencies whose minor unit is **not** two decimal places.
///
/// The overwhelming majority of currencies count 100 minor units per major
/// unit, so the table lists only the exceptions and
/// [zfaIso4217MinorUnitDigits] defaults to `2`. Exponents come from the
/// ISO-4217 list: `0` for the yen/kwon/dong family, `3` for the Gulf dinars
/// and `4` for the Chilean and Uruguayan unit-of-account codes.
const Map<String, int> zfaIso4217MinorUnits = <String, int>{
  // Zero decimal places.
  'BIF': 0,
  'CLP': 0,
  'DJF': 0,
  'GNF': 0,
  'ISK': 0,
  'JPY': 0,
  'KMF': 0,
  'KRW': 0,
  'PYG': 0,
  'RWF': 0,
  'UGX': 0,
  'UYI': 0,
  'VND': 0,
  'VUV': 0,
  'XAF': 0,
  'XOF': 0,
  'XPF': 0,
  // Three decimal places.
  'BHD': 3,
  'IQD': 3,
  'JOD': 3,
  'KWD': 3,
  'LYD': 3,
  'OMR': 3,
  'TND': 3,
  // Four decimal places.
  'CLF': 4,
  'UYW': 4,
};

/// The ISO-4217 minor-unit exponent for [currencyCode].
///
/// Returns `2` for a currency the table does not list (the ISO default) and
/// for an unknown code: a code is not validated here, so a caller that must
/// reject unknown currencies checks [zfaIso4217MinorUnits] itself.
int zfaIso4217MinorUnitDigits(String currencyCode) =>
    zfaIso4217MinorUnits[currencyCode] ?? 2;

/// Exact arithmetic over [ZfaMoney] (#347).
///
/// Every operation stays in integer minor units, so no amount is ever a
/// `double`. Combining two currencies is refused unless the caller states the
/// exchange rate explicitly: there is no ambient rate, because a silent one is
/// how a settlement ends up in the wrong currency.
extension ZfaMoneyArithmetic on ZfaMoney {
  /// The ISO-4217 minor-unit exponent of this amount's currency.
  int get minorUnitDigits => zfaIso4217MinorUnitDigits(currencyCode);

  /// This amount plus [other], exactly.
  ///
  /// Same currency: the minor units add. Different currency: refused with an
  /// [Err] unless [fxRate] explicitly converts [other] into this currency; the
  /// converted amount is rounded once, half away from zero, to this currency's
  /// minor unit.
  Result<ZfaMoney, AppFailure> add(ZfaMoney other, {ZfaFxRate? fxRate}) =>
      _combine(other, fxRate, (int left, int right) => left + right);

  /// This amount minus [other], exactly, with the same currency rule as [add].
  Result<ZfaMoney, AppFailure> subtract(ZfaMoney other, {ZfaFxRate? fxRate}) =>
      _combine(other, fxRate, (int left, int right) => left - right);

  Result<ZfaMoney, AppFailure> _combine(
    ZfaMoney other,
    ZfaFxRate? fxRate,
    int Function(int left, int right) combine,
  ) {
    return _convertedToThisCurrency(other, fxRate).map(
      (int converted) => ZfaMoney(
        amountMinor: combine(amountMinor, converted),
        currencyCode: currencyCode,
      ),
    );
  }

  /// [other]'s amount expressed in this amount's minor unit.
  ///
  /// The conversion is the exact rational
  /// `other.amountMinor × rate × 10^thisDigits / 10^otherDigits`, rounded once
  /// to the nearest integer, half away from zero.
  Result<int, AppFailure> _convertedToThisCurrency(
    ZfaMoney other,
    ZfaFxRate? fxRate,
  ) {
    if (other.currencyCode == currencyCode) {
      return Ok(other.amountMinor);
    }
    if (fxRate == null) {
      return Err(
        AppFailure.unexpected(
          message:
              'Cannot combine ${other.currencyCode} with $currencyCode '
              'without an explicit FX rate',
        ),
      );
    }
    if (fxRate.denominator <= 0) {
      return Err(
        AppFailure.unexpected(
          message:
              'FX rate denominator must be positive, '
              'got ${fxRate.denominator}',
        ),
      );
    }
    final int numerator =
        other.amountMinor *
        fxRate.numerator *
        _minorUnitFactor(minorUnitDigits);
    final int denominator =
        fxRate.denominator * _minorUnitFactor(other.minorUnitDigits);
    return Ok(_divideRounded(numerator, denominator));
  }
}

/// The number of minor units in one major unit for an ISO-4217 exponent.
///
/// Only the exponents the table can produce are named: 0, 3 and 4, with 2
/// (the ISO default) as the fallback. No ISO-4217 currency counts ten minor
/// units per major unit, so exponent 1 has no distinct factor.
int _minorUnitFactor(int exponent) {
  if (exponent == 0) return 1;
  if (exponent == 3) return 1000;
  if (exponent == 4) return 10000;
  return 100;
}

/// [numerator] ÷ [denominator], rounded to the nearest integer, half away from
/// zero. [denominator] is positive.
int _divideRounded(int numerator, int denominator) {
  final int magnitude = numerator.abs();
  final int quotient = magnitude ~/ denominator;
  final int remainder = magnitude % denominator;
  final int rounded = remainder * 2 >= denominator ? quotient + 1 : quotient;
  return numerator.isNegative ? -rounded : rounded;
}
