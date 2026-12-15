// GENERATED CONTRACT TEST - DO NOT MODIFY BY HAND.
// Kills ==, !=, hashCode, copyWith, toWire/fromWire BoundaryErr and resolvePath mutants in the generated part.

import 'package:test/test.dart';
import 'package:zorphy_annotation/zorphy_annotation.dart';
import 'package:zuraffa_core/src/runtime/config/zfa_feature_flag.dart';

void main() {
  group('ZfaFeatureFlag generated contract', () {
    test('round-trips, compares structurally, and renders every field', () {
      final baseline = ZfaFeatureFlag.fromTrusted(
        key: 'key-alpha-0',
        type: ZfaFeatureFlagType.boolean,
        boolValue: true,
        stringValue: 'stringValue-alpha-3',
        intValue: 104,
        killed: true,
        rolloutPercentage: 106,
        countries: <String>['countriesItem-alpha-8'],
        languages: <String>['languagesItem-alpha-9'],
        minAppVersion: 'minAppVersion-alpha-9',
        maxAppVersion: 'maxAppVersion-alpha-10',
      );
      final clone = ZfaFeatureFlag.fromTrusted(
        key: 'key-alpha-0',
        type: ZfaFeatureFlagType.boolean,
        boolValue: true,
        stringValue: 'stringValue-alpha-3',
        intValue: 104,
        killed: true,
        rolloutPercentage: 106,
        countries: <String>['countriesItem-alpha-8'],
        languages: <String>['languagesItem-alpha-9'],
        minAppVersion: 'minAppVersion-alpha-9',
        maxAppVersion: 'maxAppVersion-alpha-10',
      );
      expect(baseline, equals(clone));
      expect(clone, equals(baseline));
      expect(baseline.hashCode, equals(clone.hashCode));
      expect(baseline, isNot(equals(Object())));
      expect(baseline.copyWith(), equals(baseline));
      final wire = baseline.toWire();
      final decoded = ZfaFeatureFlag.fromWire(Map<String, Object?>.of(wire));
      expect(decoded.isOk, isTrue);
      expect(decoded.valueOrNull, equals(baseline));
      expect(decoded.getOrThrow().hashCode, equals(baseline.hashCode));
      final trusted = ZfaFeatureFlag.fromTrusted(
        key: 'key-alpha-0',
        type: ZfaFeatureFlagType.boolean,
        boolValue: true,
        stringValue: 'stringValue-alpha-0',
        intValue: 100,
        killed: true,
        rolloutPercentage: 100,
        countries: <String>['countriesItem-alpha-1'],
        languages: <String>['languagesItem-alpha-1'],
        minAppVersion: 'minAppVersion-alpha-0',
        maxAppVersion: 'maxAppVersion-alpha-0',
      );
      expect(trusted, isA<ZfaFeatureFlag>());
      final rendered = baseline.toString();
      expect(rendered, contains('ZfaFeatureFlag'));
      expect(rendered, contains('key'));
      expect(rendered, contains('type'));
      expect(rendered, contains('boolValue'));
      expect(rendered, contains('stringValue'));
      expect(rendered, contains('intValue'));
      expect(rendered, contains('killed'));
      expect(rendered, contains('rolloutPercentage'));
      expect(rendered, contains('countries'));
      expect(rendered, contains('languages'));
      expect(rendered, contains('minAppVersion'));
      expect(rendered, contains('maxAppVersion'));
    });
    test('resolves every declared JSON pointer', () {
      final lensKey = ZfaFeatureFlag.resolvePath('/key');
      expect(lensKey, isNotNull);
      expect(lensKey!.path, equals('/key'));
      final lensType = ZfaFeatureFlag.resolvePath('/type');
      expect(lensType, isNotNull);
      expect(lensType!.path, equals('/type'));
      final lensBoolValue = ZfaFeatureFlag.resolvePath('/boolValue');
      expect(lensBoolValue, isNotNull);
      expect(lensBoolValue!.path, equals('/boolValue'));
      final lensStringValue = ZfaFeatureFlag.resolvePath('/stringValue');
      expect(lensStringValue, isNotNull);
      expect(lensStringValue!.path, equals('/stringValue'));
      final lensIntValue = ZfaFeatureFlag.resolvePath('/intValue');
      expect(lensIntValue, isNotNull);
      expect(lensIntValue!.path, equals('/intValue'));
      final lensKilled = ZfaFeatureFlag.resolvePath('/killed');
      expect(lensKilled, isNotNull);
      expect(lensKilled!.path, equals('/killed'));
      final lensRolloutPercentage = ZfaFeatureFlag.resolvePath(
        '/rolloutPercentage',
      );
      expect(lensRolloutPercentage, isNotNull);
      expect(lensRolloutPercentage!.path, equals('/rolloutPercentage'));
      final lensCountries = ZfaFeatureFlag.resolvePath('/countries');
      expect(lensCountries, isNotNull);
      expect(lensCountries!.path, equals('/countries'));
      final lensLanguages = ZfaFeatureFlag.resolvePath('/languages');
      expect(lensLanguages, isNotNull);
      expect(lensLanguages!.path, equals('/languages'));
      final lensMinAppVersion = ZfaFeatureFlag.resolvePath('/minAppVersion');
      expect(lensMinAppVersion, isNotNull);
      expect(lensMinAppVersion!.path, equals('/minAppVersion'));
      final lensMaxAppVersion = ZfaFeatureFlag.resolvePath('/maxAppVersion');
      expect(lensMaxAppVersion, isNotNull);
      expect(lensMaxAppVersion!.path, equals('/maxAppVersion'));
    });
    test('isolates every field in ==, hashCode and copyWith', () {
      final baseline = ZfaFeatureFlag.fromTrusted(
        key: 'key-alpha-0',
        type: ZfaFeatureFlagType.boolean,
        boolValue: true,
        stringValue: 'stringValue-alpha-3',
        intValue: 104,
        killed: true,
        rolloutPercentage: 106,
        countries: <String>['countriesItem-alpha-8'],
        languages: <String>['languagesItem-alpha-9'],
        minAppVersion: 'minAppVersion-alpha-9',
        maxAppVersion: 'maxAppVersion-alpha-10',
      );
      final updated0 = baseline.copyWith(key: 'key-beta-1');
      expect(updated0.key, equals('key-beta-1'));
      expect(updated0, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated0)));
      expect(updated0 != baseline, isTrue);
      expect(baseline != updated0, isTrue);
      expect(updated0.hashCode, isNot(equals(baseline.hashCode)));
      final updated1 = baseline.copyWith(type: ZfaFeatureFlagType.string);
      expect(updated1.type, equals(ZfaFeatureFlagType.string));
      expect(updated1, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated1)));
      expect(updated1 != baseline, isTrue);
      expect(baseline != updated1, isTrue);
      expect(updated1.hashCode, isNot(equals(baseline.hashCode)));
      final updated2 = baseline.copyWith(boolValue: false);
      expect(updated2.boolValue, equals(false));
      expect(updated2, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated2)));
      expect(updated2 != baseline, isTrue);
      expect(baseline != updated2, isTrue);
      expect(updated2.hashCode, isNot(equals(baseline.hashCode)));
      final updated3 = baseline.copyWith(stringValue: 'stringValue-beta-4');
      expect(updated3.stringValue, equals('stringValue-beta-4'));
      expect(updated3, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated3)));
      expect(updated3 != baseline, isTrue);
      expect(baseline != updated3, isTrue);
      expect(updated3.hashCode, isNot(equals(baseline.hashCode)));
      final updated4 = baseline.copyWith(intValue: 204);
      expect(updated4.intValue, equals(204));
      expect(updated4, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated4)));
      expect(updated4 != baseline, isTrue);
      expect(baseline != updated4, isTrue);
      expect(updated4.hashCode, isNot(equals(baseline.hashCode)));
      final updated5 = baseline.copyWith(killed: false);
      expect(updated5.killed, equals(false));
      expect(updated5, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated5)));
      expect(updated5 != baseline, isTrue);
      expect(baseline != updated5, isTrue);
      expect(updated5.hashCode, isNot(equals(baseline.hashCode)));
      final updated6 = baseline.copyWith(rolloutPercentage: 206);
      expect(updated6.rolloutPercentage, equals(206));
      expect(updated6, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated6)));
      expect(updated6 != baseline, isTrue);
      expect(baseline != updated6, isTrue);
      expect(updated6.hashCode, isNot(equals(baseline.hashCode)));
      final updated7 = baseline.copyWith(
        countries: <String>['countriesItem-alpha-8', 'countriesItem-beta-9'],
      );
      expect(
        updated7.countries,
        equals(<String>['countriesItem-alpha-8', 'countriesItem-beta-9']),
      );
      expect(updated7, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated7)));
      expect(updated7 != baseline, isTrue);
      expect(baseline != updated7, isTrue);
      expect(updated7.hashCode, isNot(equals(baseline.hashCode)));
      final updated8 = baseline.copyWith(
        languages: <String>['languagesItem-alpha-9', 'languagesItem-beta-10'],
      );
      expect(
        updated8.languages,
        equals(<String>['languagesItem-alpha-9', 'languagesItem-beta-10']),
      );
      expect(updated8, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated8)));
      expect(updated8 != baseline, isTrue);
      expect(baseline != updated8, isTrue);
      expect(updated8.hashCode, isNot(equals(baseline.hashCode)));
      final updated9 = baseline.copyWith(
        minAppVersion: 'minAppVersion-beta-10',
      );
      expect(updated9.minAppVersion, equals('minAppVersion-beta-10'));
      expect(updated9, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated9)));
      expect(updated9 != baseline, isTrue);
      expect(baseline != updated9, isTrue);
      expect(updated9.hashCode, isNot(equals(baseline.hashCode)));
      final updated10 = baseline.copyWith(
        maxAppVersion: 'maxAppVersion-beta-11',
      );
      expect(updated10.maxAppVersion, equals('maxAppVersion-beta-11'));
      expect(updated10, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated10)));
      expect(updated10 != baseline, isTrue);
      expect(baseline != updated10, isTrue);
      expect(updated10.hashCode, isNot(equals(baseline.hashCode)));
    });
    test('names the offending pointer on a bad wire field', () {
      final baseline = ZfaFeatureFlag.fromTrusted(
        key: 'key-alpha-0',
        type: ZfaFeatureFlagType.boolean,
        boolValue: true,
        stringValue: 'stringValue-alpha-3',
        intValue: 104,
        killed: true,
        rolloutPercentage: 106,
        countries: <String>['countriesItem-alpha-8'],
        languages: <String>['languagesItem-alpha-9'],
        minAppVersion: 'minAppVersion-alpha-9',
        maxAppVersion: 'maxAppVersion-alpha-10',
      );
      final validWire = baseline.toWire();
      final bad0Wire = Map<String, Object?>.of(validWire);
      bad0Wire['key'] = Object();
      final bad0 = ZfaFeatureFlag.fromWire(bad0Wire);
      expect(bad0.isOk, isFalse);
      expect(bad0, isA<BoundaryErr<ZfaFeatureFlag>>());
      expect(
        (bad0 as BoundaryErr<ZfaFeatureFlag>).violations.any(
          (FieldViolation v) =>
              v.path == '/key' && v.expected.isNotEmpty && v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad0.getOrThrow(), throwsStateError);
      final bad1Wire = Map<String, Object?>.of(validWire);
      bad1Wire['type'] = Object();
      final bad1 = ZfaFeatureFlag.fromWire(bad1Wire);
      expect(bad1.isOk, isFalse);
      expect(bad1, isA<BoundaryErr<ZfaFeatureFlag>>());
      expect(
        (bad1 as BoundaryErr<ZfaFeatureFlag>).violations.any(
          (FieldViolation v) =>
              v.path == '/type' && v.expected.isNotEmpty && v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad1.getOrThrow(), throwsStateError);
      final bad2Wire = Map<String, Object?>.of(validWire);
      bad2Wire['boolValue'] = Object();
      final bad2 = ZfaFeatureFlag.fromWire(bad2Wire);
      expect(bad2.isOk, isFalse);
      expect(bad2, isA<BoundaryErr<ZfaFeatureFlag>>());
      expect(
        (bad2 as BoundaryErr<ZfaFeatureFlag>).violations.any(
          (FieldViolation v) =>
              v.path == '/boolValue' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad2.getOrThrow(), throwsStateError);
      final bad3Wire = Map<String, Object?>.of(validWire);
      bad3Wire['stringValue'] = Object();
      final bad3 = ZfaFeatureFlag.fromWire(bad3Wire);
      expect(bad3.isOk, isFalse);
      expect(bad3, isA<BoundaryErr<ZfaFeatureFlag>>());
      expect(
        (bad3 as BoundaryErr<ZfaFeatureFlag>).violations.any(
          (FieldViolation v) =>
              v.path == '/stringValue' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad3.getOrThrow(), throwsStateError);
      final bad4Wire = Map<String, Object?>.of(validWire);
      bad4Wire['intValue'] = Object();
      final bad4 = ZfaFeatureFlag.fromWire(bad4Wire);
      expect(bad4.isOk, isFalse);
      expect(bad4, isA<BoundaryErr<ZfaFeatureFlag>>());
      expect(
        (bad4 as BoundaryErr<ZfaFeatureFlag>).violations.any(
          (FieldViolation v) =>
              v.path == '/intValue' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad4.getOrThrow(), throwsStateError);
      final bad5Wire = Map<String, Object?>.of(validWire);
      bad5Wire['killed'] = Object();
      final bad5 = ZfaFeatureFlag.fromWire(bad5Wire);
      expect(bad5.isOk, isFalse);
      expect(bad5, isA<BoundaryErr<ZfaFeatureFlag>>());
      expect(
        (bad5 as BoundaryErr<ZfaFeatureFlag>).violations.any(
          (FieldViolation v) =>
              v.path == '/killed' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad5.getOrThrow(), throwsStateError);
      final bad6Wire = Map<String, Object?>.of(validWire);
      bad6Wire['rolloutPercentage'] = Object();
      final bad6 = ZfaFeatureFlag.fromWire(bad6Wire);
      expect(bad6.isOk, isFalse);
      expect(bad6, isA<BoundaryErr<ZfaFeatureFlag>>());
      expect(
        (bad6 as BoundaryErr<ZfaFeatureFlag>).violations.any(
          (FieldViolation v) =>
              v.path == '/rolloutPercentage' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad6.getOrThrow(), throwsStateError);
      final bad7Wire = Map<String, Object?>.of(validWire);
      bad7Wire['countries'] = Object();
      final bad7 = ZfaFeatureFlag.fromWire(bad7Wire);
      expect(bad7.isOk, isFalse);
      expect(bad7, isA<BoundaryErr<ZfaFeatureFlag>>());
      expect(
        (bad7 as BoundaryErr<ZfaFeatureFlag>).violations.any(
          (FieldViolation v) =>
              v.path == '/countries' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad7.getOrThrow(), throwsStateError);
      final bad8Wire = Map<String, Object?>.of(validWire);
      bad8Wire['languages'] = Object();
      final bad8 = ZfaFeatureFlag.fromWire(bad8Wire);
      expect(bad8.isOk, isFalse);
      expect(bad8, isA<BoundaryErr<ZfaFeatureFlag>>());
      expect(
        (bad8 as BoundaryErr<ZfaFeatureFlag>).violations.any(
          (FieldViolation v) =>
              v.path == '/languages' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad8.getOrThrow(), throwsStateError);
      final bad9Wire = Map<String, Object?>.of(validWire);
      bad9Wire['minAppVersion'] = Object();
      final bad9 = ZfaFeatureFlag.fromWire(bad9Wire);
      expect(bad9.isOk, isFalse);
      expect(bad9, isA<BoundaryErr<ZfaFeatureFlag>>());
      expect(
        (bad9 as BoundaryErr<ZfaFeatureFlag>).violations.any(
          (FieldViolation v) =>
              v.path == '/minAppVersion' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad9.getOrThrow(), throwsStateError);
      final bad10Wire = Map<String, Object?>.of(validWire);
      bad10Wire['maxAppVersion'] = Object();
      final bad10 = ZfaFeatureFlag.fromWire(bad10Wire);
      expect(bad10.isOk, isFalse);
      expect(bad10, isA<BoundaryErr<ZfaFeatureFlag>>());
      expect(
        (bad10 as BoundaryErr<ZfaFeatureFlag>).violations.any(
          (FieldViolation v) =>
              v.path == '/maxAppVersion' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad10.getOrThrow(), throwsStateError);
    });
    test('describes every field with its own wire key and pointer', () {
      expect(ZfaFeatureFlagFields.key.name, equals('key'));
      expect(ZfaFeatureFlagFields.key.jsonKey, equals('key'));
      expect(ZfaFeatureFlagFields.key.pointer, equals('/key'));
      expect(ZfaFeatureFlagFields.type.name, equals('type'));
      expect(ZfaFeatureFlagFields.type.jsonKey, equals('type'));
      expect(ZfaFeatureFlagFields.type.pointer, equals('/type'));
      expect(ZfaFeatureFlagFields.boolValue.name, equals('boolValue'));
      expect(ZfaFeatureFlagFields.boolValue.jsonKey, equals('boolValue'));
      expect(ZfaFeatureFlagFields.boolValue.pointer, equals('/boolValue'));
      expect(ZfaFeatureFlagFields.stringValue.name, equals('stringValue'));
      expect(ZfaFeatureFlagFields.stringValue.jsonKey, equals('stringValue'));
      expect(ZfaFeatureFlagFields.stringValue.pointer, equals('/stringValue'));
      expect(ZfaFeatureFlagFields.intValue.name, equals('intValue'));
      expect(ZfaFeatureFlagFields.intValue.jsonKey, equals('intValue'));
      expect(ZfaFeatureFlagFields.intValue.pointer, equals('/intValue'));
      expect(ZfaFeatureFlagFields.killed.name, equals('killed'));
      expect(ZfaFeatureFlagFields.killed.jsonKey, equals('killed'));
      expect(ZfaFeatureFlagFields.killed.pointer, equals('/killed'));
      expect(
        ZfaFeatureFlagFields.rolloutPercentage.name,
        equals('rolloutPercentage'),
      );
      expect(
        ZfaFeatureFlagFields.rolloutPercentage.jsonKey,
        equals('rolloutPercentage'),
      );
      expect(
        ZfaFeatureFlagFields.rolloutPercentage.pointer,
        equals('/rolloutPercentage'),
      );
      expect(ZfaFeatureFlagFields.countries.name, equals('countries'));
      expect(ZfaFeatureFlagFields.countries.jsonKey, equals('countries'));
      expect(ZfaFeatureFlagFields.countries.pointer, equals('/countries'));
      expect(ZfaFeatureFlagFields.languages.name, equals('languages'));
      expect(ZfaFeatureFlagFields.languages.jsonKey, equals('languages'));
      expect(ZfaFeatureFlagFields.languages.pointer, equals('/languages'));
      expect(ZfaFeatureFlagFields.minAppVersion.name, equals('minAppVersion'));
      expect(
        ZfaFeatureFlagFields.minAppVersion.jsonKey,
        equals('minAppVersion'),
      );
      expect(
        ZfaFeatureFlagFields.minAppVersion.pointer,
        equals('/minAppVersion'),
      );
      expect(ZfaFeatureFlagFields.maxAppVersion.name, equals('maxAppVersion'));
      expect(
        ZfaFeatureFlagFields.maxAppVersion.jsonKey,
        equals('maxAppVersion'),
      );
      expect(
        ZfaFeatureFlagFields.maxAppVersion.pointer,
        equals('/maxAppVersion'),
      );
      expect(ZfaFeatureFlagFields.all.length, 11);
      expect(ZfaFeatureFlagFields.all.first.name, equals('key'));
      expect(
        ZfaFeatureFlagFields.all.map((f) => f.name).toSet(),
        equals(<String>{
          'key',
          'type',
          'boolValue',
          'stringValue',
          'intValue',
          'killed',
          'rolloutPercentage',
          'countries',
          'languages',
          'minAppVersion',
          'maxAppVersion',
        }),
      );
    });
    test('seeds deterministic, list-agreeing mock fixtures', () {
      final seededOnce = ZfaFeatureFlagMockData.single(seed: 3);
      expect(seededOnce, equals(ZfaFeatureFlagMockData.single(seed: 3)));
      final seededList = ZfaFeatureFlagMockData.list(count: 4);
      expect(seededList.length, 4);
      expect(
        seededList.elementAt(0),
        equals(ZfaFeatureFlagMockData.single(seed: 0)),
      );
      expect(
        seededList.elementAt(1),
        equals(ZfaFeatureFlagMockData.single(seed: 1)),
      );
      expect(
        seededList.elementAt(2),
        equals(ZfaFeatureFlagMockData.single(seed: 2)),
      );
      expect(
        seededList.elementAt(3),
        equals(ZfaFeatureFlagMockData.single(seed: 3)),
      );
      expect(
        ZfaFeatureFlagMockData.single(seed: 3),
        isNot(equals(ZfaFeatureFlagMockData.single(seed: 9))),
      );
    });
  });
}
