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
/// The code is upper-cased before the lookup, so the lower-case spelling a
/// platform locale can hand over (`'jpy'`, `'kwd'`) resolves exactly like the
/// canonical one. Returns `2` for a currency the table does not list (the ISO
/// default) and for an unknown code: a code is not validated here, so a caller
/// that must reject unknown currencies checks [zfaIso4217MinorUnits] itself.
int zfaIso4217MinorUnitDigits(String currencyCode) =>
    zfaIso4217MinorUnits[currencyCode.toUpperCase()] ?? 2;

/// The deterministic rounding modes of [ZfaMoneyArithmetic.multiply].
///
/// Every mode is exact and platform-independent: the scaling is computed in
/// arbitrary-precision integers and rounded once, so the same inputs give the
/// same minor units on the VM and on the web.
enum ZfaMoneyRounding {
  /// The nearest integer, a tie away from zero (`5/2 -> 3`, `-5/2 -> -3`).
  halfAwayFromZero,

  /// The nearest integer, a tie to the even neighbour (`5/2 -> 2`,
  /// `7/2 -> 4`, `-5/2 -> -2`).
  halfEven,

  /// The fraction is dropped (`5/2 -> 2`, `-5/2 -> -2`).
  towardZero,

  /// Toward negative infinity (`5/2 -> 2`, `-5/2 -> -3`).
  floor,

  /// Toward positive infinity (`5/2 -> 3`, `-5/2 -> -2`).
  ceiling,
}

/// Exact arithmetic over [ZfaMoney] (#347, #404).
///
/// Every operation stays in integer minor units, so no amount is ever a
/// `double`. Combining two currencies is refused unless the caller states the
/// exchange rate explicitly: there is no ambient rate, because a silent one is
/// how a settlement ends up in the wrong currency.
///
/// Every result is checked against the largest integer exact on every Dart
/// target (2^53 - 1, the JavaScript safe-integer bound): a result past it is
/// an [Err], never a wrapped VM integer or a clamped web double.
extension ZfaMoneyArithmetic on ZfaMoney {
  /// The ISO-4217 minor-unit exponent of this amount's currency.
  int get minorUnitDigits => zfaIso4217MinorUnitDigits(currencyCode);

  /// This amount plus [other], exactly.
  ///
  /// Same currency: the minor units add. Different currency: refused with an
  /// [Err] unless [fxRate] explicitly converts [other] into this currency; the
  /// converted amount is rounded once, half away from zero, to this currency's
  /// minor unit. A sum past the safe integer bound is an [Err].
  Result<ZfaMoney, AppFailure> add(ZfaMoney other, {ZfaFxRate? fxRate}) =>
      _combine(other, fxRate, (BigInt left, BigInt right) => left + right);

  /// This amount minus [other], exactly, with the same currency and bound
  /// rules as [add].
  Result<ZfaMoney, AppFailure> subtract(ZfaMoney other, {ZfaFxRate? fxRate}) =>
      _combine(other, fxRate, (BigInt left, BigInt right) => left - right);

  /// This amount scaled by the exact rational `numerator / denominator`,
  /// rounded once by [rounding].
  ///
  /// The exact product is computed in arbitrary-precision integers, so a
  /// fractional scale (a tax rate, a discount) never accumulates binary
  /// floating-point error before the single rounding step. A negative
  /// [numerator] is a discount; [denominator] must be positive. A result past
  /// the safe integer bound is an [Err].
  Result<ZfaMoney, AppFailure> multiply(
    int numerator, {
    int denominator = 1,
    ZfaMoneyRounding rounding = ZfaMoneyRounding.halfAwayFromZero,
  }) {
    if (denominator <= 0) {
      return Err(
        AppFailure.unexpected(
          message:
              'Multiplier denominator must be positive, '
              'got $denominator',
        ),
      );
    }
    final BigInt product = BigInt.from(amountMinor) * BigInt.from(numerator);
    return _checkedMoney(
      _divideWithRounding(product, BigInt.from(denominator), rounding),
    );
  }

  /// Splits this amount into parts proportional to [ratios].
  ///
  /// Every part keeps this amount's currency, the parts sum back to
  /// [amountMinor] exactly, and the integer remainder left by the proportional
  /// division is distributed one minor unit at a time to the largest
  /// fractional remainders (ties broken by position, lowest index first) — the
  /// deterministic largest-remainder method. A zero ratio receives zero.
  ///
  /// [ratios] must be non-empty, non-negative, and contain at least one
  /// positive value; the amount itself must be within the safe integer bound.
  /// Anything else is an [Err].
  Result<List<ZfaMoney>, AppFailure> allocate(List<int> ratios) {
    if (ratios.isEmpty) {
      return Err(
        AppFailure.unexpected(message: 'Allocation needs at least one ratio'),
      );
    }
    var totalRatio = BigInt.zero;
    for (final int ratio in ratios) {
      if (ratio < 0) {
        return Err(
          AppFailure.unexpected(
            message: 'Allocation ratios must be non-negative, got $ratio',
          ),
        );
      }
      totalRatio += BigInt.from(ratio);
    }
    if (totalRatio == BigInt.zero) {
      return Err(
        AppFailure.unexpected(
          message: 'Allocation needs at least one positive ratio',
        ),
      );
    }
    final BigInt amount = BigInt.from(amountMinor);
    if (amount.abs() > _maxSafe) {
      return Err(_overflow(amount));
    }
    final BigInt magnitude = amount.abs();
    final BigInt ratioTotal = totalRatio;
    final List<BigInt> shares = <BigInt>[];
    final List<BigInt> remainders = <BigInt>[];
    var assigned = BigInt.zero;
    for (final int ratio in ratios) {
      final BigInt product = magnitude * BigInt.from(ratio);
      final BigInt share = product ~/ ratioTotal;
      shares.add(share);
      remainders.add(product % ratioTotal);
      assigned += share;
    }
    final int remainder = (magnitude - assigned).toInt();
    final List<int> order =
        List<int>.generate(ratios.length, (int index) => index)
          ..sort((int a, int b) {
            final int byRemainder = remainders[b].compareTo(remainders[a]);
            return byRemainder != 0 ? byRemainder : a.compareTo(b);
          });
    for (var index = 0; index < remainder; index++) {
      shares[order[index]] += BigInt.one;
    }
    final bool negative = amount.isNegative;
    return Ok(<ZfaMoney>[
      for (final BigInt share in shares)
        ZfaMoney(
          amountMinor: (negative ? -share : share).toInt(),
          currencyCode: currencyCode,
        ),
    ]);
  }

  Result<ZfaMoney, AppFailure> _combine(
    ZfaMoney other,
    ZfaFxRate? fxRate,
    BigInt Function(BigInt left, BigInt right) combine,
  ) {
    return _convertedToThisCurrency(other, fxRate).flatMap((int converted) {
      return _checkedMoney(
        combine(BigInt.from(amountMinor), BigInt.from(converted)),
      );
    });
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
    // ISO-4217 codes are case-insensitive: a platform locale can hand over
    // `'usd'` while the canonical spelling is `'USD'`, and the minor-unit
    // exponent already normalizes case, so the identity check must too.
    if (other.currencyCode.toUpperCase() == currencyCode.toUpperCase()) {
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
    // 10^digits` exceeds 2^53 for a real ledger, and an `int` product wraps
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
    final BigInt converted = _divideWithRounding(
      numerator,
      denominator,
      ZfaMoneyRounding.halfAwayFromZero,
    );
    // `BigInt.toInt()` clamps at the platform's `int` bound, and a clamped
    // amount is the silent wrong answer the exact math exists to remove.
    if (converted.abs() > _maxSafe) {
      return Err(_overflow(converted));
    }
    return Ok(converted.toInt());
  }

  Result<ZfaMoney, AppFailure> _checkedMoney(BigInt amount) {
    if (amount.abs() > _maxSafe) {
      return Err(_overflow(amount));
    }
    return Ok(
      ZfaMoney(amountMinor: amount.toInt(), currencyCode: currencyCode),
    );
  }
}

/// The largest integer exact on every Dart target: 2^53 - 1.
///
/// An `int` is 64 bits on the VM but an IEEE-754 double on the web, exact only
/// up to 2^53 - 1 (the JavaScript safe-integer bound). Checking every result
/// against this one bound keeps the arithmetic identical on both platforms
/// instead of wrapping on one and clamping on the other.
const int _maxSafeMinorUnits = 9007199254740991;

final BigInt _maxSafe = BigInt.from(_maxSafeMinorUnits);

AppFailure _overflow(BigInt amount) => AppFailure.unexpected(
  message:
      'Amount overflows the platform-safe integer range '
      '(±$_maxSafeMinorUnits minor units): $amount',
);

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

/// [numerator] ÷ [denominator] rounded by [rounding]. [denominator] is
/// positive.
BigInt _divideWithRounding(
  BigInt numerator,
  BigInt denominator,
  ZfaMoneyRounding rounding,
) {
  final BigInt quotient = numerator ~/ denominator;
  final BigInt remainder = numerator - quotient * denominator;
  final bool negative = remainder.isNegative;
  final BigInt magnitude = remainder.abs();
  switch (rounding) {
    case ZfaMoneyRounding.towardZero:
      return quotient;
    case ZfaMoneyRounding.floor:
      return negative ? quotient - BigInt.one : quotient;
    case ZfaMoneyRounding.ceiling:
      return remainder > BigInt.zero ? quotient + BigInt.one : quotient;
    case ZfaMoneyRounding.halfAwayFromZero:
      return magnitude * BigInt.two >= denominator
          ? (negative ? quotient - BigInt.one : quotient + BigInt.one)
          : quotient;
    case ZfaMoneyRounding.halfEven:
      final BigInt doubled = magnitude * BigInt.two;
      if (doubled > denominator) {
        return negative ? quotient - BigInt.one : quotient + BigInt.one;
      }
      if (doubled < denominator) return quotient;
      // Exactly half: the even neighbour wins.
      return quotient.isEven
          ? quotient
          : (negative ? quotient - BigInt.one : quotient + BigInt.one);
  }
}
