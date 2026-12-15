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
///
/// The codes ISO-4217 lists with minor unit "N.A." (`XAU`, `XAG`, `XPD`,
/// `XPT`, `XDR` — the precious metals and the special drawing right) are
/// deliberately absent: they have no fractional unit at all, and treating
/// them as the `2`-decimal default keeps an amount in them representable.
/// A caller that trades them by weight checks the code itself.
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
    if (fxRate.numerator <= 0) {
      return Err(
        AppFailure.unexpected(
          message:
              'FX rate numerator must be positive, '
              'got ${fxRate.numerator}',
        ),
      );
    }
    // The exact product is computed in [BigInt]: `amountMinor × numerator ×
    // 10^digits` exceeds 2^63 for a real ledger, and an `int` product wraps
    // silently on the VM (it is a JS double past 2^53 on the web). BigInt is
    // exact on every target, so the only inexactness left is the final
    // conversion back to `int`, which is guarded below.
    final BigInt numerator =
        BigInt.from(other.amountMinor) *
        BigInt.from(fxRate.numerator) *
        BigInt.from(_minorUnitFactor(minorUnitDigits));
    final BigInt denominator =
        BigInt.from(fxRate.denominator) *
        BigInt.from(_minorUnitFactor(other.minorUnitDigits));
    final BigInt converted = _divideRounded(numerator, denominator);
    // `BigInt.toInt()` clamps at the platform's `int` bound, and a clamped
    // amount is the silent wrong answer the exact math exists to remove.
    if (converted >= _intBound || converted < -_intBound) {
      return Err(
        AppFailure.unexpected(
          message:
              'Converted amount does not fit in int minor units: '
              '$converted',
        ),
      );
    }
    return Ok(converted.toInt());
  }
}

/// The magnitude bound of an `int` minor unit: 2^63 on the VM's 64-bit int.
///
/// On the web an `int` is a double exact only below 2^53, so a web host keeps
/// its amounts below that bound; this guard stops the conversion from
/// clamping instead.
final BigInt _intBound = BigInt.one << 63;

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
BigInt _divideRounded(BigInt numerator, BigInt denominator) {
  final BigInt magnitude = numerator.abs();
  final BigInt quotient = magnitude ~/ denominator;
  final BigInt remainder = magnitude % denominator;
  final BigInt rounded = remainder * BigInt.two >= denominator
      ? quotient + BigInt.one
      : quotient;
  return numerator.isNegative ? -rounded : rounded;
}
