import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

void main() {
  group('zfaIso4217MinorUnitDigits', () {
    test('pins every zero-decimal currency', () {
      for (final String code in <String>[
        'BIF',
        'CLP',
        'DJF',
        'GNF',
        'ISK',
        'JPY',
        'KMF',
        'KRW',
        'PYG',
        'RWF',
        'UGX',
        'UYI',
        'VND',
        'VUV',
        'XAF',
        'XOF',
        'XPF',
      ]) {
        expect(zfaIso4217MinorUnitDigits(code), 0, reason: code);
      }
    });

    test('pins every three-decimal currency', () {
      for (final String code in <String>[
        'BHD',
        'IQD',
        'JOD',
        'KWD',
        'LYD',
        'OMR',
        'TND',
      ]) {
        expect(zfaIso4217MinorUnitDigits(code), 3, reason: code);
      }
    });

    test('pins every four-decimal currency', () {
      for (final String code in <String>['CLF', 'UYW']) {
        expect(zfaIso4217MinorUnitDigits(code), 4, reason: code);
      }
    });

    test('defaults to two for the usual currencies and unknown codes', () {
      for (final String code in <String>['USD', 'EUR', 'TRY', 'GBP', 'CNY']) {
        expect(zfaIso4217MinorUnitDigits(code), 2, reason: code);
      }
      expect(zfaIso4217MinorUnitDigits('ZZZ'), 2);
      expect(zfaIso4217MinorUnitDigits(''), 2);
    });

    test('treats ISO codes with no minor unit as the two-decimal default', () {
      // ISO-4217 lists these as "N.A.": they have no fractional unit, and the
      // table deliberately leaves them out (see the table's doc).
      for (final String code in <String>['XAU', 'XAG', 'XPD', 'XPT', 'XDR']) {
        expect(zfaIso4217MinorUnitDigits(code), 2, reason: code);
        expect(zfaIso4217MinorUnits.containsKey(code), isFalse, reason: code);
      }
    });

    test('lists only supported exponents under ISO-shaped codes', () {
      zfaIso4217MinorUnits.forEach((String code, int exponent) {
        expect(code, matches(RegExp(r'^[A-Z]{3}$')));
        // _minorUnitFactor names 0, 3 and 4; any other exponent would fall
        // back to 100 and silently mis-scale the currency.
        expect(<int>[0, 3, 4], contains(exponent), reason: code);
      });
    });
  });

  group('ZfaMoney wire', () {
    for (final (String code, int amount) in <(String, int)>[
      ('JPY', 12345),
      ('USD', 1234),
      ('TRY', -99),
      ('KWD', 7),
      ('CLF', 1),
    ]) {
      test('$code round-trips $amount minor units', () {
        final money = ZfaMoney(amountMinor: amount, currencyCode: code);
        final Map<String, Object?> wire = money.toWire();
        expect(wire, <String, Object?>{
          'amountMinor': amount,
          'currencyCode': code,
        });
        final decoded = ZfaMoney.fromWire(wire);
        expect(decoded.isOk, isTrue);
        expect(decoded.getOrThrow(), money);
      });
    }

    test('a malformed wire map is a boundary error', () {
      final decoded = ZfaMoney.fromWire(<String, Object?>{
        'amountMinor': 'not-an-int',
        'currencyCode': 'USD',
      });
      expect(decoded.isOk, isFalse);
    });
  });

  group('ZfaFxRate wire', () {
    test('round-trips its exact rational', () {
      const rate = ZfaFxRate(numerator: 67, denominator: 10000);
      expect(rate.toWire(), <String, Object?>{
        'numerator': 67,
        'denominator': 10000,
      });
      expect(ZfaFxRate.fromWire(rate.toWire()).getOrThrow(), rate);
    });
  });

  group('ZfaMoneyArithmetic', () {
    test('reports the ISO exponent of its currency', () {
      expect(ZfaMoney(amountMinor: 1, currencyCode: 'JPY').minorUnitDigits, 0);
      expect(ZfaMoney(amountMinor: 1, currencyCode: 'TRY').minorUnitDigits, 2);
      expect(ZfaMoney(amountMinor: 1, currencyCode: 'KWD').minorUnitDigits, 3);
      expect(ZfaMoney(amountMinor: 1, currencyCode: 'CLF').minorUnitDigits, 4);
    });

    test('adds and subtracts in the same currency, exactly', () {
      final a = ZfaMoney(amountMinor: 1234, currencyCode: 'USD');
      final b = ZfaMoney(amountMinor: 66, currencyCode: 'USD');
      expect(
        a.add(b).getOrThrow(),
        ZfaMoney(amountMinor: 1300, currencyCode: 'USD'),
      );
      expect(
        a.subtract(b).getOrThrow(),
        ZfaMoney(amountMinor: 1168, currencyCode: 'USD'),
      );
    });

    test('refuses cross-currency arithmetic without an explicit rate', () {
      final usd = ZfaMoney(amountMinor: 100, currencyCode: 'USD');
      final tryMoney = ZfaMoney(amountMinor: 100, currencyCode: 'TRY');
      for (final result in <Result<ZfaMoney, AppFailure>>[
        usd.add(tryMoney),
        usd.subtract(tryMoney),
      ]) {
        expect(result.isErr, isTrue);
        expect(result.errorOrNull, isA<AppFailure>());
      }
    });

    test('refuses a non-positive rate denominator', () {
      final usd = ZfaMoney(amountMinor: 100, currencyCode: 'USD');
      final jpy = ZfaMoney(amountMinor: 100, currencyCode: 'JPY');
      expect(
        usd
            .add(jpy, fxRate: const ZfaFxRate(numerator: 1, denominator: 0))
            .isErr,
        isTrue,
      );
      expect(
        usd
            .add(jpy, fxRate: const ZfaFxRate(numerator: 1, denominator: -200))
            .isErr,
        isTrue,
      );
    });

    test('refuses a non-positive rate numerator', () {
      final usd = ZfaMoney(amountMinor: 100, currencyCode: 'USD');
      final jpy = ZfaMoney(amountMinor: 100, currencyCode: 'JPY');
      for (final int numerator in <int>[0, -1]) {
        expect(
          usd
              .add(jpy, fxRate: ZfaFxRate(numerator: numerator, denominator: 1))
              .isErr,
          isTrue,
          reason: '$numerator',
        );
      }
      expect(
        usd
            .add(jpy, fxRate: const ZfaFxRate(numerator: 1, denominator: 1))
            .isOk,
        isTrue,
      );
    });

    test('keeps the exact product when the intermediate exceeds int', () {
      // 10^17 JPY minor units at 1/1,000,000 into USD cents: the intermediate
      // `amount × numerator × 100` is 10^19, past int.max, while the converted
      // amount (10^13) fits comfortably. An int product would wrap first.
      final jpy = ZfaMoney(
        amountMinor: 100000000000000000,
        currencyCode: 'JPY',
      );
      final usd = ZfaMoney(amountMinor: 0, currencyCode: 'USD');
      expect(
        usd
            .add(
              jpy,
              fxRate: const ZfaFxRate(numerator: 1, denominator: 1000000),
            )
            .getOrThrow()
            .amountMinor,
        10000000000000,
      );
    });

    test('refuses a conversion that does not fit in int minor units', () {
      // Both currencies are zero-decimal, so the conversion is exactly
      // amountMinor × numerator / denominator and each case lands on a bound.
      final krw = ZfaMoney(amountMinor: 0, currencyCode: 'KRW');
      ZfaMoney jpy(int amount) =>
          ZfaMoney(amountMinor: amount, currencyCode: 'JPY');

      // 2^63 - 1 is int.max: the largest amount that still fits.
      expect(
        krw
            .add(
              jpy(9223372036854775807),
              fxRate: const ZfaFxRate(numerator: 1, denominator: 1),
            )
            .getOrThrow()
            .amountMinor,
        9223372036854775807,
      );
      // 2^62 × 2 = 2^63: one past int.max.
      expect(
        krw
            .add(
              jpy(1 << 62),
              fxRate: const ZfaFxRate(numerator: 2, denominator: 1),
            )
            .isErr,
        isTrue,
      );
      // One past 2^63 — not merely equal to it: a bound written as `==` would
      // let 2^63 + 2 through and clamp silently in `toInt()`.
      expect(
        krw
            .add(
              jpy((1 << 62) + 1),
              fxRate: const ZfaFxRate(numerator: 2, denominator: 1),
            )
            .isErr,
        isTrue,
      );
      // -2^63 is int.min: still representable.
      expect(
        krw
            .add(
              jpy(-(1 << 62)),
              fxRate: const ZfaFxRate(numerator: 2, denominator: 1),
            )
            .getOrThrow()
            .amountMinor,
        -9223372036854775808,
      );
      // one past int.min on the negative side.
      expect(
        krw
            .add(
              jpy(-(1 << 62) - 1),
              fxRate: const ZfaFxRate(numerator: 2, denominator: 1),
            )
            .isErr,
        isTrue,
      );
    });

    test('ignores the rate when both amounts share a currency', () {
      final a = ZfaMoney(amountMinor: 5, currencyCode: 'USD');
      final b = ZfaMoney(amountMinor: 7, currencyCode: 'USD');
      final result = a.add(
        b,
        fxRate: const ZfaFxRate(numerator: 0, denominator: 0),
      );
      expect(result.getOrThrow().amountMinor, 12);
    });

    test('applies an explicit exact rate across different minor units', () {
      // 1000 JPY (1000 yen) at 0.0067 USD per JPY is exactly 6.70 USD.
      final jpy = ZfaMoney(amountMinor: 1000, currencyCode: 'JPY');
      final usd = ZfaMoney(amountMinor: 0, currencyCode: 'USD');
      expect(
        usd
            .add(
              jpy,
              fxRate: const ZfaFxRate(numerator: 67, denominator: 10000),
            )
            .getOrThrow(),
        ZfaMoney(amountMinor: 670, currencyCode: 'USD'),
      );
    });

    test('converts toward a zero-decimal currency', () {
      // 250 USD cents ($2.50) at 150 JPY per USD is 375 yen.
      final usd = ZfaMoney(amountMinor: 250, currencyCode: 'USD');
      final jpy = ZfaMoney(amountMinor: 0, currencyCode: 'JPY');
      expect(
        jpy
            .add(usd, fxRate: const ZfaFxRate(numerator: 150, denominator: 1))
            .getOrThrow(),
        ZfaMoney(amountMinor: 375, currencyCode: 'JPY'),
      );
    });

    test('converts from a three-decimal currency', () {
      // 500 KWD fils (0.500 KWD) at 3.25 USD per KWD is 1.625 USD -> 163 cents
      // after one half-away-from-zero rounding step.
      final kwd = ZfaMoney(amountMinor: 500, currencyCode: 'KWD');
      final usd = ZfaMoney(amountMinor: 0, currencyCode: 'USD');
      final result = usd.add(
        kwd,
        fxRate: const ZfaFxRate(numerator: 325, denominator: 100),
      );
      // 500 * 325 * 100 / (100 * 1000) = 162.5 -> 163.
      expect(
        result.getOrThrow(),
        ZfaMoney(amountMinor: 163, currencyCode: 'USD'),
      );
    });

    test('converts from a four-decimal currency', () {
      // 1 CLF (0.0001 CLF) at 1000 USD per CLF is 0.10 USD.
      final clf = ZfaMoney(amountMinor: 1, currencyCode: 'CLF');
      final usd = ZfaMoney(amountMinor: 0, currencyCode: 'USD');
      final result = usd.add(
        clf,
        fxRate: const ZfaFxRate(numerator: 1000, denominator: 1),
      );
      // 1 * 1000 * 100 / (1 * 10000) = 10.
      expect(
        result.getOrThrow(),
        ZfaMoney(amountMinor: 10, currencyCode: 'USD'),
      );
    });

    test('rounds the converted amount once, half away from zero', () {
      final oneYen = ZfaMoney(amountMinor: 1, currencyCode: 'JPY');
      final zeroUsd = ZfaMoney(amountMinor: 0, currencyCode: 'USD');
      // 1 JPY = 0.005 USD: exactly half a cent rounds up.
      expect(
        zeroUsd
            .add(
              oneYen,
              fxRate: const ZfaFxRate(numerator: 1, denominator: 200),
            )
            .getOrThrow()
            .amountMinor,
        1,
      );
      // 1 JPY = 0.0025 USD: below half rounds down.
      expect(
        zeroUsd
            .add(
              oneYen,
              fxRate: const ZfaFxRate(numerator: 1, denominator: 400),
            )
            .getOrThrow()
            .amountMinor,
        0,
      );
      // 1 JPY = 0.0075 USD: above half rounds up.
      expect(
        zeroUsd
            .add(
              oneYen,
              fxRate: const ZfaFxRate(numerator: 3, denominator: 400),
            )
            .getOrThrow()
            .amountMinor,
        1,
      );
      // A negative amount rounds away from zero on the same half.
      final minusOneYen = ZfaMoney(amountMinor: -1, currencyCode: 'JPY');
      expect(
        zeroUsd
            .add(
              minusOneYen,
              fxRate: const ZfaFxRate(numerator: 1, denominator: 200),
            )
            .getOrThrow()
            .amountMinor,
        -1,
      );
    });
  });
}

/// Unwraps an [Ok], failing the test with the carried [AppFailure] otherwise.
extension<T> on Result<T, AppFailure> {
  T getOrThrow() => getOrElse(() => fail('unexpected Err: $errorOrNull'));
}
