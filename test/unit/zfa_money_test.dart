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

    test('normalizes the currency code case', () {
      expect(zfaIso4217MinorUnitDigits('jpy'), 0);
      expect(zfaIso4217MinorUnitDigits('Jpy'), 0);
      expect(zfaIso4217MinorUnitDigits('kwd'), 3);
      expect(zfaIso4217MinorUnitDigits('clf'), 4);
      expect(zfaIso4217MinorUnitDigits('usd'), 2);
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

    test('treats a differently-cased currency code as the same currency', () {
      // ISO-4217 codes are case-insensitive: a platform locale can hand over
      // `'usd'` while the canonical spelling is `'USD'`, and the minor-unit
      // exponent already normalizes case — the identity check must too.
      final lower = ZfaMoney(amountMinor: 100, currencyCode: 'usd');
      final upper = ZfaMoney(amountMinor: 50, currencyCode: 'USD');
      expect(
        lower.add(upper).getOrThrow(),
        ZfaMoney(amountMinor: 150, currencyCode: 'usd'),
      );
      expect(
        upper.add(lower).getOrThrow(),
        ZfaMoney(amountMinor: 150, currencyCode: 'USD'),
      );
      expect(
        lower.subtract(upper).getOrThrow(),
        ZfaMoney(amountMinor: 50, currencyCode: 'usd'),
      );
      expect(
        upper.subtract(lower).getOrThrow(),
        ZfaMoney(amountMinor: -50, currencyCode: 'USD'),
      );
      // A same-currency pair never consults the rate, matching the
      // same-case path.
      expect(
        lower
            .add(upper, fxRate: const ZfaFxRate(numerator: 0, denominator: 0))
            .getOrThrow()
            .amountMinor,
        150,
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

    test('refuses a conversion past the platform-safe integer bound', () {
      // Both currencies are zero-decimal, so the conversion is exactly
      // amountMinor × numerator / denominator and each case lands on a bound.
      final krw = ZfaMoney(amountMinor: 0, currencyCode: 'KRW');
      ZfaMoney jpy(int amount) =>
          ZfaMoney(amountMinor: amount, currencyCode: 'JPY');

      // 2^53 - 1 is the largest integer exact on every Dart target (the
      // JavaScript safe-integer bound): the largest amount that still fits.
      expect(
        krw
            .add(
              jpy(9007199254740991),
              fxRate: const ZfaFxRate(numerator: 1, denominator: 1),
            )
            .getOrThrow()
            .amountMinor,
        9007199254740991,
      );
      // 2^53: one past the bound.
      expect(
        krw
            .add(
              jpy(9007199254740992),
              fxRate: const ZfaFxRate(numerator: 1, denominator: 1),
            )
            .isErr,
        isTrue,
      );
      // -(2^53 - 1) is the negative bound: still representable.
      expect(
        krw
            .add(
              jpy(-9007199254740991),
              fxRate: const ZfaFxRate(numerator: 1, denominator: 1),
            )
            .getOrThrow()
            .amountMinor,
        -9007199254740991,
      );
      // -2^53 is one past it on the negative side.
      expect(
        krw
            .add(
              jpy(-9007199254740992),
              fxRate: const ZfaFxRate(numerator: 1, denominator: 1),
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

    test('add and subtract refuse a result past the safe integer bound', () {
      const int maxSafe = 9007199254740991; // 2^53 - 1
      final max = ZfaMoney(amountMinor: maxSafe, currencyCode: 'USD');
      final one = ZfaMoney(amountMinor: 1, currencyCode: 'USD');

      final overflow = max.add(one);
      expect(overflow.isErr, isTrue);
      expect(overflow.errorOrNull, isA<AppFailure>());

      // The bound itself is still representable.
      expect(
        ZfaMoney(
          amountMinor: maxSafe - 1,
          currencyCode: 'USD',
        ).add(one).getOrThrow().amountMinor,
        maxSafe,
      );

      final min = ZfaMoney(amountMinor: -maxSafe, currencyCode: 'USD');
      expect(min.subtract(one).isErr, isTrue);
      expect(min.add(one).getOrThrow().amountMinor, -maxSafe + 1);
      expect(
        ZfaMoney(
          amountMinor: -maxSafe + 1,
          currencyCode: 'USD',
        ).subtract(one).getOrThrow().amountMinor,
        -maxSafe,
      );
    });

    test('multiply is exact and rounds deterministically', () {
      const int maxSafe = 9007199254740991; // 2^53 - 1
      final amount = ZfaMoney(amountMinor: 1000, currencyCode: 'USD');

      expect(amount.multiply(3).getOrThrow().amountMinor, 3000);
      expect(amount.multiply(8, denominator: 100).getOrThrow().amountMinor, 80);

      final five = ZfaMoney(amountMinor: 5, currencyCode: 'USD');
      expect(five.multiply(1, denominator: 2).getOrThrow().amountMinor, 3);
      expect(
        five
            .multiply(1, denominator: 2, rounding: ZfaMoneyRounding.halfEven)
            .getOrThrow()
            .amountMinor,
        2,
      );
      // 7 / 2 = 3.5: half-even picks the even neighbour, 4.
      expect(
        ZfaMoney(amountMinor: 7, currencyCode: 'USD')
            .multiply(1, denominator: 2, rounding: ZfaMoneyRounding.halfEven)
            .getOrThrow()
            .amountMinor,
        4,
      );
      // -7 / 2 = -3.5: the truncated quotient -3 is odd, so half-even moves
      // away from zero to the even neighbour -4 (never back toward zero).
      expect(
        ZfaMoney(amountMinor: -7, currencyCode: 'USD')
            .multiply(1, denominator: 2, rounding: ZfaMoneyRounding.halfEven)
            .getOrThrow()
            .amountMinor,
        -4,
      );
      // 5 / 3 and -5 / 3 are above half: half-even rounds away from zero on
      // both signs. 4 / 3 is below half and stays.
      expect(
        five
            .multiply(1, denominator: 3, rounding: ZfaMoneyRounding.halfEven)
            .getOrThrow()
            .amountMinor,
        2,
      );
      expect(
        ZfaMoney(amountMinor: 4, currencyCode: 'USD')
            .multiply(1, denominator: 3, rounding: ZfaMoneyRounding.halfEven)
            .getOrThrow()
            .amountMinor,
        1,
      );
      expect(
        ZfaMoney(amountMinor: -5, currencyCode: 'USD')
            .multiply(1, denominator: 3, rounding: ZfaMoneyRounding.halfEven)
            .getOrThrow()
            .amountMinor,
        -2,
      );
      expect(
        five
            .multiply(1, denominator: 2, rounding: ZfaMoneyRounding.towardZero)
            .getOrThrow()
            .amountMinor,
        2,
      );
      expect(
        five
            .multiply(1, denominator: 2, rounding: ZfaMoneyRounding.floor)
            .getOrThrow()
            .amountMinor,
        2,
      );
      expect(
        five
            .multiply(1, denominator: 2, rounding: ZfaMoneyRounding.ceiling)
            .getOrThrow()
            .amountMinor,
        3,
      );

      final minusFive = ZfaMoney(amountMinor: -5, currencyCode: 'USD');
      expect(
        minusFive.multiply(1, denominator: 2).getOrThrow().amountMinor,
        -3,
      );
      expect(
        minusFive
            .multiply(1, denominator: 2, rounding: ZfaMoneyRounding.halfEven)
            .getOrThrow()
            .amountMinor,
        -2,
      );
      expect(
        minusFive
            .multiply(1, denominator: 2, rounding: ZfaMoneyRounding.floor)
            .getOrThrow()
            .amountMinor,
        -3,
      );
      expect(
        minusFive
            .multiply(1, denominator: 2, rounding: ZfaMoneyRounding.ceiling)
            .getOrThrow()
            .amountMinor,
        -2,
      );
      expect(
        minusFive
            .multiply(1, denominator: 2, rounding: ZfaMoneyRounding.towardZero)
            .getOrThrow()
            .amountMinor,
        -2,
      );

      // A negative numerator is a discount.
      expect(amount.multiply(-1).getOrThrow().amountMinor, -1000);

      expect(amount.multiply(1, denominator: 0).isErr, isTrue);
      expect(amount.multiply(1, denominator: -1).isErr, isTrue);

      final max = ZfaMoney(amountMinor: maxSafe, currencyCode: 'USD');
      expect(max.multiply(1).getOrThrow().amountMinor, maxSafe);
      expect(max.multiply(2).isErr, isTrue);
      // The overflow is reported, and names the bound it crossed: a clamped
      // amount must never pass as a plain Err with an unreadable reason.
      expect(
        max.multiply(2).errorOrNull?.message,
        contains('platform-safe integer range'),
      );
      expect(
        ZfaMoney(amountMinor: -maxSafe, currencyCode: 'USD').multiply(2).isErr,
        isTrue,
      );
    });

    test(
      'exact divisions return the quotient unchanged in every rounding mode',
      () {
        // The ceiling bug: the ceiling branch added one even when the remainder
        // was zero, so `100 * 1/1` returned 101, `0 * 1/1` returned 1 and
        // `maxSafe * 1/1` overflowed. An exact division rounds to its quotient
        // in every mode.
        const int maxSafe = 9007199254740991; // 2^53 - 1
        final List<(int amount, int numerator, int denominator, int expected)>
        exactCases = [
          (0, 1, 1, 0),
          (100, 1, 1, 100),
          (-4, 1, 2, -2),
          (maxSafe, 1, 1, maxSafe),
        ];
        for (final ZfaMoneyRounding mode in ZfaMoneyRounding.values) {
          for (final (int amount, int numerator, int denominator, int expected)
              in exactCases) {
            final ZfaMoney money = ZfaMoney(
              amountMinor: amount,
              currencyCode: 'USD',
            );
            expect(
              money
                  .multiply(numerator, denominator: denominator, rounding: mode)
                  .getOrThrow(),
              ZfaMoney(amountMinor: expected, currencyCode: 'USD'),
              reason: '$amount × $numerator/$denominator under $mode',
            );
          }
        }
      },
    );

    test('ceiling rounds non-exact divisions toward +infinity', () {
      expect(
        ZfaMoney(amountMinor: 5, currencyCode: 'USD')
            .multiply(1, denominator: 2, rounding: ZfaMoneyRounding.ceiling)
            .getOrThrow()
            .amountMinor,
        3,
      );
      expect(
        ZfaMoney(amountMinor: -5, currencyCode: 'USD')
            .multiply(1, denominator: 2, rounding: ZfaMoneyRounding.ceiling)
            .getOrThrow()
            .amountMinor,
        -2,
      );
    });

    test('allocate preserves the total and distributes the remainder', () {
      final hundred = ZfaMoney(amountMinor: 100, currencyCode: 'USD');

      expect(
        hundred
            .allocate(<int>[1, 1, 1])
            .getOrThrow()
            .map((ZfaMoney part) => part.amountMinor)
            .toList(),
        <int>[34, 33, 33],
      );
      expect(
        hundred
            .allocate(<int>[1, 2, 3])
            .getOrThrow()
            .map((ZfaMoney part) => part.amountMinor)
            .toList(),
        <int>[17, 33, 50],
      );
      // 100 split 1:2 is 33.33 / 66.66: the single leftover minor unit goes to
      // the larger fractional remainder (index 1), never to the lower index.
      expect(
        hundred
            .allocate(<int>[1, 2])
            .getOrThrow()
            .map((ZfaMoney part) => part.amountMinor)
            .toList(),
        <int>[33, 67],
      );
      // Equal remainders are distributed by position, lowest index first.
      expect(
        ZfaMoney(amountMinor: 10, currencyCode: 'USD')
            .allocate(<int>[1, 1, 1])
            .getOrThrow()
            .map((ZfaMoney part) => part.amountMinor)
            .toList(),
        <int>[4, 3, 3],
      );
      // A zero ratio receives nothing.
      expect(
        hundred
            .allocate(<int>[0, 1])
            .getOrThrow()
            .map((ZfaMoney part) => part.amountMinor)
            .toList(),
        <int>[0, 100],
      );
      // Every part keeps the currency.
      expect(
        hundred
            .allocate(<int>[1, 1])
            .getOrThrow()
            .every((ZfaMoney part) => part.currencyCode == 'USD'),
        isTrue,
      );

      // A negative total still sums back exactly.
      final negative = ZfaMoney(amountMinor: -100, currencyCode: 'USD');
      expect(
        negative
            .allocate(<int>[1, 1, 1])
            .getOrThrow()
            .map((ZfaMoney part) => part.amountMinor)
            .toList(),
        <int>[-34, -33, -33],
      );

      // A ratio total past the signed 64-bit range still splits
      // proportionally instead of wrapping negative.
      expect(
        hundred
            .allocate(<int>[1 << 62, 1 << 62])
            .getOrThrow()
            .map((ZfaMoney part) => part.amountMinor)
            .toList(),
        <int>[50, 50],
      );

      expect(hundred.allocate(<int>[]).isErr, isTrue);
      expect(hundred.allocate(<int>[0, 0]).isErr, isTrue);
      expect(hundred.allocate(<int>[1, -1]).isErr, isTrue);
      // A rejected ratio is named back with the sign that made it invalid.
      expect(
        hundred.allocate(<int>[1, -1]).errorOrNull?.message,
        'Allocation ratios must be non-negative, got -1',
      );
      // The amount itself is checked before it is split.
      expect(
        ZfaMoney(
          amountMinor: 9007199254740992,
          currencyCode: 'USD',
        ).allocate(<int>[1, 1]).isErr,
        isTrue,
      );
    });
  });
}

/// Unwraps an [Ok], failing the test with the carried [AppFailure] otherwise.
extension<T> on Result<T, AppFailure> {
  T getOrThrow() => getOrElse(() => fail('unexpected Err: $errorOrNull'));
}
