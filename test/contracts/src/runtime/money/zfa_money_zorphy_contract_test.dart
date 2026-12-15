// GENERATED CONTRACT TEST - DO NOT MODIFY BY HAND.
// Kills ==, !=, hashCode, copyWith, toWire/fromWire BoundaryErr and resolvePath mutants in the generated part.

import 'package:test/test.dart';
import 'package:zorphy_annotation/zorphy_annotation.dart';
import 'package:zuraffa_core/src/runtime/money/zfa_money.dart';

void main() {
  group('ZfaMoney generated contract', () {
    test('round-trips, compares structurally, and renders every field', () {
      final baseline = ZfaMoney.fromTrusted(
        amountMinor: 100,
        currencyCode: 'currencyCode-alpha-1',
      );
      final clone = ZfaMoney.fromTrusted(
        amountMinor: 100,
        currencyCode: 'currencyCode-alpha-1',
      );
      expect(baseline, equals(clone));
      expect(clone, equals(baseline));
      expect(baseline.hashCode, equals(clone.hashCode));
      expect(baseline, isNot(equals(Object())));
      expect(baseline.copyWith(), equals(baseline));
      final wire = baseline.toWire();
      final decoded = ZfaMoney.fromWire(Map<String, Object?>.of(wire));
      expect(decoded.isOk, isTrue);
      expect(decoded.valueOrNull, equals(baseline));
      expect(decoded.getOrThrow().hashCode, equals(baseline.hashCode));
      final trusted = ZfaMoney.fromTrusted(
        amountMinor: 100,
        currencyCode: 'currencyCode-alpha-0',
      );
      expect(trusted, isA<ZfaMoney>());
      final rendered = baseline.toString();
      expect(rendered, contains('ZfaMoney'));
      expect(rendered, contains('amountMinor'));
      expect(rendered, contains('currencyCode'));
    });
    test('resolves every declared JSON pointer', () {
      final lensAmountMinor = ZfaMoney.resolvePath('/amountMinor');
      expect(lensAmountMinor, isNotNull);
      expect(lensAmountMinor!.path, equals('/amountMinor'));
      final lensCurrencyCode = ZfaMoney.resolvePath('/currencyCode');
      expect(lensCurrencyCode, isNotNull);
      expect(lensCurrencyCode!.path, equals('/currencyCode'));
    });
    test('isolates every field in ==, hashCode and copyWith', () {
      final baseline = ZfaMoney.fromTrusted(
        amountMinor: 100,
        currencyCode: 'currencyCode-alpha-1',
      );
      final updated0 = baseline.copyWith(amountMinor: 200);
      expect(updated0.amountMinor, equals(200));
      expect(updated0, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated0)));
      expect(updated0 != baseline, isTrue);
      expect(baseline != updated0, isTrue);
      expect(updated0.hashCode, isNot(equals(baseline.hashCode)));
      final updated1 = baseline.copyWith(currencyCode: 'currencyCode-beta-2');
      expect(updated1.currencyCode, equals('currencyCode-beta-2'));
      expect(updated1, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated1)));
      expect(updated1 != baseline, isTrue);
      expect(baseline != updated1, isTrue);
      expect(updated1.hashCode, isNot(equals(baseline.hashCode)));
    });
    test('names the offending pointer on a bad wire field', () {
      final baseline = ZfaMoney.fromTrusted(
        amountMinor: 100,
        currencyCode: 'currencyCode-alpha-1',
      );
      final validWire = baseline.toWire();
      final bad0Wire = Map<String, Object?>.of(validWire);
      bad0Wire['amountMinor'] = Object();
      final bad0 = ZfaMoney.fromWire(bad0Wire);
      expect(bad0.isOk, isFalse);
      expect(bad0, isA<BoundaryErr<ZfaMoney>>());
      expect(
        (bad0 as BoundaryErr<ZfaMoney>).violations.any(
          (FieldViolation v) =>
              v.path == '/amountMinor' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad0.getOrThrow(), throwsStateError);
      final bad1Wire = Map<String, Object?>.of(validWire);
      bad1Wire['currencyCode'] = Object();
      final bad1 = ZfaMoney.fromWire(bad1Wire);
      expect(bad1.isOk, isFalse);
      expect(bad1, isA<BoundaryErr<ZfaMoney>>());
      expect(
        (bad1 as BoundaryErr<ZfaMoney>).violations.any(
          (FieldViolation v) =>
              v.path == '/currencyCode' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad1.getOrThrow(), throwsStateError);
    });
    test('describes every field with its own wire key and pointer', () {
      expect(ZfaMoneyFields.amountMinor.name, equals('amountMinor'));
      expect(ZfaMoneyFields.amountMinor.jsonKey, equals('amountMinor'));
      expect(ZfaMoneyFields.amountMinor.pointer, equals('/amountMinor'));
      expect(ZfaMoneyFields.currencyCode.name, equals('currencyCode'));
      expect(ZfaMoneyFields.currencyCode.jsonKey, equals('currencyCode'));
      expect(ZfaMoneyFields.currencyCode.pointer, equals('/currencyCode'));
      expect(ZfaMoneyFields.all.length, 2);
      expect(ZfaMoneyFields.all.first.name, equals('amountMinor'));
      expect(
        ZfaMoneyFields.all.map((f) => f.name).toSet(),
        equals(<String>{'amountMinor', 'currencyCode'}),
      );
    });
    test('seeds deterministic, list-agreeing mock fixtures', () {
      final seededOnce = ZfaMoneyMockData.single(seed: 3);
      expect(seededOnce, equals(ZfaMoneyMockData.single(seed: 3)));
      final seededList = ZfaMoneyMockData.list(count: 4);
      expect(seededList.length, 4);
      expect(seededList.elementAt(0), equals(ZfaMoneyMockData.single(seed: 0)));
      expect(seededList.elementAt(1), equals(ZfaMoneyMockData.single(seed: 1)));
      expect(seededList.elementAt(2), equals(ZfaMoneyMockData.single(seed: 2)));
      expect(seededList.elementAt(3), equals(ZfaMoneyMockData.single(seed: 3)));
      expect(
        ZfaMoneyMockData.single(seed: 3),
        isNot(equals(ZfaMoneyMockData.single(seed: 9))),
      );
    });
  });
  group('ZfaFxRate generated contract', () {
    test('round-trips, compares structurally, and renders every field', () {
      final baseline = ZfaFxRate.fromTrusted(numerator: 100, denominator: 101);
      final clone = ZfaFxRate.fromTrusted(numerator: 100, denominator: 101);
      expect(baseline, equals(clone));
      expect(clone, equals(baseline));
      expect(baseline.hashCode, equals(clone.hashCode));
      expect(baseline, isNot(equals(Object())));
      expect(baseline.copyWith(), equals(baseline));
      final wire = baseline.toWire();
      final decoded = ZfaFxRate.fromWire(Map<String, Object?>.of(wire));
      expect(decoded.isOk, isTrue);
      expect(decoded.valueOrNull, equals(baseline));
      expect(decoded.getOrThrow().hashCode, equals(baseline.hashCode));
      final trusted = ZfaFxRate.fromTrusted(numerator: 100, denominator: 100);
      expect(trusted, isA<ZfaFxRate>());
      final rendered = baseline.toString();
      expect(rendered, contains('ZfaFxRate'));
      expect(rendered, contains('numerator'));
      expect(rendered, contains('denominator'));
    });
    test('resolves every declared JSON pointer', () {
      final lensNumerator = ZfaFxRate.resolvePath('/numerator');
      expect(lensNumerator, isNotNull);
      expect(lensNumerator!.path, equals('/numerator'));
      final lensDenominator = ZfaFxRate.resolvePath('/denominator');
      expect(lensDenominator, isNotNull);
      expect(lensDenominator!.path, equals('/denominator'));
    });
    test('isolates every field in ==, hashCode and copyWith', () {
      final baseline = ZfaFxRate.fromTrusted(numerator: 100, denominator: 101);
      final updated0 = baseline.copyWith(numerator: 200);
      expect(updated0.numerator, equals(200));
      expect(updated0, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated0)));
      expect(updated0 != baseline, isTrue);
      expect(baseline != updated0, isTrue);
      expect(updated0.hashCode, isNot(equals(baseline.hashCode)));
      final updated1 = baseline.copyWith(denominator: 201);
      expect(updated1.denominator, equals(201));
      expect(updated1, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated1)));
      expect(updated1 != baseline, isTrue);
      expect(baseline != updated1, isTrue);
      expect(updated1.hashCode, isNot(equals(baseline.hashCode)));
    });
    test('names the offending pointer on a bad wire field', () {
      final baseline = ZfaFxRate.fromTrusted(numerator: 100, denominator: 101);
      final validWire = baseline.toWire();
      final bad0Wire = Map<String, Object?>.of(validWire);
      bad0Wire['numerator'] = Object();
      final bad0 = ZfaFxRate.fromWire(bad0Wire);
      expect(bad0.isOk, isFalse);
      expect(bad0, isA<BoundaryErr<ZfaFxRate>>());
      expect(
        (bad0 as BoundaryErr<ZfaFxRate>).violations.any(
          (FieldViolation v) =>
              v.path == '/numerator' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad0.getOrThrow(), throwsStateError);
      final bad1Wire = Map<String, Object?>.of(validWire);
      bad1Wire['denominator'] = Object();
      final bad1 = ZfaFxRate.fromWire(bad1Wire);
      expect(bad1.isOk, isFalse);
      expect(bad1, isA<BoundaryErr<ZfaFxRate>>());
      expect(
        (bad1 as BoundaryErr<ZfaFxRate>).violations.any(
          (FieldViolation v) =>
              v.path == '/denominator' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad1.getOrThrow(), throwsStateError);
    });
    test('describes every field with its own wire key and pointer', () {
      expect(ZfaFxRateFields.numerator.name, equals('numerator'));
      expect(ZfaFxRateFields.numerator.jsonKey, equals('numerator'));
      expect(ZfaFxRateFields.numerator.pointer, equals('/numerator'));
      expect(ZfaFxRateFields.denominator.name, equals('denominator'));
      expect(ZfaFxRateFields.denominator.jsonKey, equals('denominator'));
      expect(ZfaFxRateFields.denominator.pointer, equals('/denominator'));
      expect(ZfaFxRateFields.all.length, 2);
      expect(ZfaFxRateFields.all.first.name, equals('numerator'));
      expect(
        ZfaFxRateFields.all.map((f) => f.name).toSet(),
        equals(<String>{'numerator', 'denominator'}),
      );
    });
    test('seeds deterministic, list-agreeing mock fixtures', () {
      final seededOnce = ZfaFxRateMockData.single(seed: 3);
      expect(seededOnce, equals(ZfaFxRateMockData.single(seed: 3)));
      final seededList = ZfaFxRateMockData.list(count: 4);
      expect(seededList.length, 4);
      expect(
        seededList.elementAt(0),
        equals(ZfaFxRateMockData.single(seed: 0)),
      );
      expect(
        seededList.elementAt(1),
        equals(ZfaFxRateMockData.single(seed: 1)),
      );
      expect(
        seededList.elementAt(2),
        equals(ZfaFxRateMockData.single(seed: 2)),
      );
      expect(
        seededList.elementAt(3),
        equals(ZfaFxRateMockData.single(seed: 3)),
      );
      expect(
        ZfaFxRateMockData.single(seed: 3),
        isNot(equals(ZfaFxRateMockData.single(seed: 9))),
      );
    });
  });
}
