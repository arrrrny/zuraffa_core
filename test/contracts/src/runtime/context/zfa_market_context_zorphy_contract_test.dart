// GENERATED CONTRACT TEST - DO NOT MODIFY BY HAND.
// Kills ==, !=, hashCode, copyWith, toWire/fromWire BoundaryErr and resolvePath mutants in the generated part.

import 'package:test/test.dart';
import 'package:zorphy_annotation/zorphy_annotation.dart';
import 'package:zuraffa_core/src/runtime/context/zfa_market_context.dart';

void main() {
  group('ZfaMarketContext generated contract', () {
    test('round-trips, compares structurally, and renders every field', () {
      final baseline = ZfaMarketContext.fromTrusted(
        languageTag: 'languageTag-alpha-0',
        countryCode: 'countryCode-alpha-1',
        currencyCode: 'currencyCode-alpha-2',
        timeZoneId: 'timeZoneId-alpha-3',
        isRtl: true,
      );
      final clone = ZfaMarketContext.fromTrusted(
        languageTag: 'languageTag-alpha-0',
        countryCode: 'countryCode-alpha-1',
        currencyCode: 'currencyCode-alpha-2',
        timeZoneId: 'timeZoneId-alpha-3',
        isRtl: true,
      );
      expect(baseline, equals(clone));
      expect(clone, equals(baseline));
      expect(baseline.hashCode, equals(clone.hashCode));
      expect(baseline, isNot(equals(Object())));
      expect(baseline.copyWith(), equals(baseline));
      final wire = baseline.toWire();
      final decoded = ZfaMarketContext.fromWire(Map<String, Object?>.of(wire));
      expect(decoded.isOk, isTrue);
      expect(decoded.valueOrNull, equals(baseline));
      expect(decoded.getOrThrow().hashCode, equals(baseline.hashCode));
      final trusted = ZfaMarketContext.fromTrusted(
        languageTag: 'languageTag-alpha-0',
        countryCode: 'countryCode-alpha-0',
        currencyCode: 'currencyCode-alpha-0',
        timeZoneId: 'timeZoneId-alpha-0',
        isRtl: true,
      );
      expect(trusted, isA<ZfaMarketContext>());
      final rendered = baseline.toString();
      expect(rendered, contains('ZfaMarketContext'));
      expect(rendered, contains('languageTag'));
      expect(rendered, contains('countryCode'));
      expect(rendered, contains('currencyCode'));
      expect(rendered, contains('timeZoneId'));
      expect(rendered, contains('isRtl'));
    });
    test('resolves every declared JSON pointer', () {
      final lensLanguageTag = ZfaMarketContext.resolvePath('/languageTag');
      expect(lensLanguageTag, isNotNull);
      expect(lensLanguageTag!.path, equals('/languageTag'));
      final lensCountryCode = ZfaMarketContext.resolvePath('/countryCode');
      expect(lensCountryCode, isNotNull);
      expect(lensCountryCode!.path, equals('/countryCode'));
      final lensCurrencyCode = ZfaMarketContext.resolvePath('/currencyCode');
      expect(lensCurrencyCode, isNotNull);
      expect(lensCurrencyCode!.path, equals('/currencyCode'));
      final lensTimeZoneId = ZfaMarketContext.resolvePath('/timeZoneId');
      expect(lensTimeZoneId, isNotNull);
      expect(lensTimeZoneId!.path, equals('/timeZoneId'));
      final lensIsRtl = ZfaMarketContext.resolvePath('/isRtl');
      expect(lensIsRtl, isNotNull);
      expect(lensIsRtl!.path, equals('/isRtl'));
    });
    test('isolates every field in ==, hashCode and copyWith', () {
      final baseline = ZfaMarketContext.fromTrusted(
        languageTag: 'languageTag-alpha-0',
        countryCode: 'countryCode-alpha-1',
        currencyCode: 'currencyCode-alpha-2',
        timeZoneId: 'timeZoneId-alpha-3',
        isRtl: true,
      );
      final updated0 = baseline.copyWith(languageTag: 'languageTag-beta-1');
      expect(updated0.languageTag, equals('languageTag-beta-1'));
      expect(updated0, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated0)));
      expect(updated0 != baseline, isTrue);
      expect(baseline != updated0, isTrue);
      expect(updated0.hashCode, isNot(equals(baseline.hashCode)));
      final updated1 = baseline.copyWith(countryCode: 'countryCode-beta-2');
      expect(updated1.countryCode, equals('countryCode-beta-2'));
      expect(updated1, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated1)));
      expect(updated1 != baseline, isTrue);
      expect(baseline != updated1, isTrue);
      expect(updated1.hashCode, isNot(equals(baseline.hashCode)));
      final updated2 = baseline.copyWith(currencyCode: 'currencyCode-beta-3');
      expect(updated2.currencyCode, equals('currencyCode-beta-3'));
      expect(updated2, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated2)));
      expect(updated2 != baseline, isTrue);
      expect(baseline != updated2, isTrue);
      expect(updated2.hashCode, isNot(equals(baseline.hashCode)));
      final updated3 = baseline.copyWith(timeZoneId: 'timeZoneId-beta-4');
      expect(updated3.timeZoneId, equals('timeZoneId-beta-4'));
      expect(updated3, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated3)));
      expect(updated3 != baseline, isTrue);
      expect(baseline != updated3, isTrue);
      expect(updated3.hashCode, isNot(equals(baseline.hashCode)));
      final updated4 = baseline.copyWith(isRtl: false);
      expect(updated4.isRtl, equals(false));
      expect(updated4, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated4)));
      expect(updated4 != baseline, isTrue);
      expect(baseline != updated4, isTrue);
      expect(updated4.hashCode, isNot(equals(baseline.hashCode)));
    });
    test('names the offending pointer on a bad wire field', () {
      final baseline = ZfaMarketContext.fromTrusted(
        languageTag: 'languageTag-alpha-0',
        countryCode: 'countryCode-alpha-1',
        currencyCode: 'currencyCode-alpha-2',
        timeZoneId: 'timeZoneId-alpha-3',
        isRtl: true,
      );
      final validWire = baseline.toWire();
      final bad0Wire = Map<String, Object?>.of(validWire);
      bad0Wire['languageTag'] = Object();
      final bad0 = ZfaMarketContext.fromWire(bad0Wire);
      expect(bad0.isOk, isFalse);
      expect(bad0, isA<BoundaryErr<ZfaMarketContext>>());
      expect(
        (bad0 as BoundaryErr<ZfaMarketContext>).violations.any(
          (FieldViolation v) =>
              v.path == '/languageTag' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad0.getOrThrow(), throwsStateError);
      final bad1Wire = Map<String, Object?>.of(validWire);
      bad1Wire['countryCode'] = Object();
      final bad1 = ZfaMarketContext.fromWire(bad1Wire);
      expect(bad1.isOk, isFalse);
      expect(bad1, isA<BoundaryErr<ZfaMarketContext>>());
      expect(
        (bad1 as BoundaryErr<ZfaMarketContext>).violations.any(
          (FieldViolation v) =>
              v.path == '/countryCode' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad1.getOrThrow(), throwsStateError);
      final bad2Wire = Map<String, Object?>.of(validWire);
      bad2Wire['currencyCode'] = Object();
      final bad2 = ZfaMarketContext.fromWire(bad2Wire);
      expect(bad2.isOk, isFalse);
      expect(bad2, isA<BoundaryErr<ZfaMarketContext>>());
      expect(
        (bad2 as BoundaryErr<ZfaMarketContext>).violations.any(
          (FieldViolation v) =>
              v.path == '/currencyCode' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad2.getOrThrow(), throwsStateError);
      final bad3Wire = Map<String, Object?>.of(validWire);
      bad3Wire['timeZoneId'] = Object();
      final bad3 = ZfaMarketContext.fromWire(bad3Wire);
      expect(bad3.isOk, isFalse);
      expect(bad3, isA<BoundaryErr<ZfaMarketContext>>());
      expect(
        (bad3 as BoundaryErr<ZfaMarketContext>).violations.any(
          (FieldViolation v) =>
              v.path == '/timeZoneId' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad3.getOrThrow(), throwsStateError);
      final bad4Wire = Map<String, Object?>.of(validWire);
      bad4Wire['isRtl'] = Object();
      final bad4 = ZfaMarketContext.fromWire(bad4Wire);
      expect(bad4.isOk, isFalse);
      expect(bad4, isA<BoundaryErr<ZfaMarketContext>>());
      expect(
        (bad4 as BoundaryErr<ZfaMarketContext>).violations.any(
          (FieldViolation v) =>
              v.path == '/isRtl' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad4.getOrThrow(), throwsStateError);
    });
    test('describes every field with its own wire key and pointer', () {
      expect(ZfaMarketContextFields.languageTag.name, equals('languageTag'));
      expect(ZfaMarketContextFields.languageTag.jsonKey, equals('languageTag'));
      expect(
        ZfaMarketContextFields.languageTag.pointer,
        equals('/languageTag'),
      );
      expect(ZfaMarketContextFields.countryCode.name, equals('countryCode'));
      expect(ZfaMarketContextFields.countryCode.jsonKey, equals('countryCode'));
      expect(
        ZfaMarketContextFields.countryCode.pointer,
        equals('/countryCode'),
      );
      expect(ZfaMarketContextFields.currencyCode.name, equals('currencyCode'));
      expect(
        ZfaMarketContextFields.currencyCode.jsonKey,
        equals('currencyCode'),
      );
      expect(
        ZfaMarketContextFields.currencyCode.pointer,
        equals('/currencyCode'),
      );
      expect(ZfaMarketContextFields.timeZoneId.name, equals('timeZoneId'));
      expect(ZfaMarketContextFields.timeZoneId.jsonKey, equals('timeZoneId'));
      expect(ZfaMarketContextFields.timeZoneId.pointer, equals('/timeZoneId'));
      expect(ZfaMarketContextFields.isRtl.name, equals('isRtl'));
      expect(ZfaMarketContextFields.isRtl.jsonKey, equals('isRtl'));
      expect(ZfaMarketContextFields.isRtl.pointer, equals('/isRtl'));
      expect(ZfaMarketContextFields.all.length, 5);
      expect(ZfaMarketContextFields.all.first.name, equals('languageTag'));
      expect(
        ZfaMarketContextFields.all.map((f) => f.name).toSet(),
        equals(<String>{
          'languageTag',
          'countryCode',
          'currencyCode',
          'timeZoneId',
          'isRtl',
        }),
      );
    });
    test('seeds deterministic, list-agreeing mock fixtures', () {
      final seededOnce = ZfaMarketContextMockData.single(seed: 3);
      expect(seededOnce, equals(ZfaMarketContextMockData.single(seed: 3)));
      final seededList = ZfaMarketContextMockData.list(count: 4);
      expect(seededList.length, 4);
      expect(
        seededList.elementAt(0),
        equals(ZfaMarketContextMockData.single(seed: 0)),
      );
      expect(
        seededList.elementAt(1),
        equals(ZfaMarketContextMockData.single(seed: 1)),
      );
      expect(
        seededList.elementAt(2),
        equals(ZfaMarketContextMockData.single(seed: 2)),
      );
      expect(
        seededList.elementAt(3),
        equals(ZfaMarketContextMockData.single(seed: 3)),
      );
      expect(
        ZfaMarketContextMockData.single(seed: 3),
        isNot(equals(ZfaMarketContextMockData.single(seed: 9))),
      );
    });
  });
}
