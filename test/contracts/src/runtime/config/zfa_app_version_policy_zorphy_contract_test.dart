// GENERATED CONTRACT TEST - DO NOT MODIFY BY HAND.
// Kills ==, !=, hashCode, copyWith, toWire/fromWire BoundaryErr and resolvePath mutants in the generated part.

import 'package:test/test.dart';
import 'package:zorphy_annotation/zorphy_annotation.dart';
import 'package:zuraffa_core/src/runtime/config/zfa_app_version_policy.dart';

void main() {
  group('ZfaAppVersionPolicy generated contract', () {
    test('round-trips, compares structurally, and renders every field', () {
      final baseline = ZfaAppVersionPolicy.fromTrusted(
        minimumSupportedVersion: 'minimumSupportedVersion-alpha-0',
        latestVersion: 'latestVersion-alpha-1',
        storeUrl: 'storeUrl-alpha-2',
        storeUrlsByCountry: <String, String>{
          'storeUrlsByCountryKey-alpha-4': 'storeUrlsByCountryValue-alpha-5',
        },
        maintenance: true,
        maintenanceCountries: <String>['maintenanceCountriesItem-alpha-6'],
        softUpgradeMessageKey: 'softUpgradeMessageKey-alpha-6',
        forceUpgradeMessageKey: 'forceUpgradeMessageKey-alpha-7',
        maintenanceMessageKey: 'maintenanceMessageKey-alpha-8',
      );
      final clone = ZfaAppVersionPolicy.fromTrusted(
        minimumSupportedVersion: 'minimumSupportedVersion-alpha-0',
        latestVersion: 'latestVersion-alpha-1',
        storeUrl: 'storeUrl-alpha-2',
        storeUrlsByCountry: <String, String>{
          'storeUrlsByCountryKey-alpha-4': 'storeUrlsByCountryValue-alpha-5',
        },
        maintenance: true,
        maintenanceCountries: <String>['maintenanceCountriesItem-alpha-6'],
        softUpgradeMessageKey: 'softUpgradeMessageKey-alpha-6',
        forceUpgradeMessageKey: 'forceUpgradeMessageKey-alpha-7',
        maintenanceMessageKey: 'maintenanceMessageKey-alpha-8',
      );
      expect(baseline, equals(clone));
      expect(clone, equals(baseline));
      expect(baseline.hashCode, equals(clone.hashCode));
      expect(baseline, isNot(equals(Object())));
      expect(baseline.copyWith(), equals(baseline));
      final wire = baseline.toWire();
      final decoded = ZfaAppVersionPolicy.fromWire(
        Map<String, Object?>.of(wire),
      );
      expect(decoded.isOk, isTrue);
      expect(decoded.valueOrNull, equals(baseline));
      expect(decoded.getOrThrow().hashCode, equals(baseline.hashCode));
      final trusted = ZfaAppVersionPolicy.fromTrusted(
        minimumSupportedVersion: 'minimumSupportedVersion-alpha-0',
        latestVersion: 'latestVersion-alpha-0',
        storeUrl: 'storeUrl-alpha-0',
        storeUrlsByCountry: <String, String>{
          'storeUrlsByCountryKey-alpha-1': 'storeUrlsByCountryValue-alpha-2',
        },
        maintenance: true,
        maintenanceCountries: <String>['maintenanceCountriesItem-alpha-1'],
        softUpgradeMessageKey: 'softUpgradeMessageKey-alpha-0',
        forceUpgradeMessageKey: 'forceUpgradeMessageKey-alpha-0',
        maintenanceMessageKey: 'maintenanceMessageKey-alpha-0',
      );
      expect(trusted, isA<ZfaAppVersionPolicy>());
      final rendered = baseline.toString();
      expect(rendered, contains('ZfaAppVersionPolicy'));
      expect(rendered, contains('minimumSupportedVersion'));
      expect(rendered, contains('latestVersion'));
      expect(rendered, contains('storeUrl'));
      expect(rendered, contains('storeUrlsByCountry'));
      expect(rendered, contains('maintenance'));
      expect(rendered, contains('maintenanceCountries'));
      expect(rendered, contains('softUpgradeMessageKey'));
      expect(rendered, contains('forceUpgradeMessageKey'));
      expect(rendered, contains('maintenanceMessageKey'));
    });
    test('resolves every declared JSON pointer', () {
      final lensMinimumSupportedVersion = ZfaAppVersionPolicy.resolvePath(
        '/minimumSupportedVersion',
      );
      expect(lensMinimumSupportedVersion, isNotNull);
      expect(
        lensMinimumSupportedVersion!.path,
        equals('/minimumSupportedVersion'),
      );
      final lensLatestVersion = ZfaAppVersionPolicy.resolvePath(
        '/latestVersion',
      );
      expect(lensLatestVersion, isNotNull);
      expect(lensLatestVersion!.path, equals('/latestVersion'));
      final lensStoreUrl = ZfaAppVersionPolicy.resolvePath('/storeUrl');
      expect(lensStoreUrl, isNotNull);
      expect(lensStoreUrl!.path, equals('/storeUrl'));
      final lensStoreUrlsByCountry = ZfaAppVersionPolicy.resolvePath(
        '/storeUrlsByCountry',
      );
      expect(lensStoreUrlsByCountry, isNotNull);
      expect(lensStoreUrlsByCountry!.path, equals('/storeUrlsByCountry'));
      final lensMaintenance = ZfaAppVersionPolicy.resolvePath('/maintenance');
      expect(lensMaintenance, isNotNull);
      expect(lensMaintenance!.path, equals('/maintenance'));
      final lensMaintenanceCountries = ZfaAppVersionPolicy.resolvePath(
        '/maintenanceCountries',
      );
      expect(lensMaintenanceCountries, isNotNull);
      expect(lensMaintenanceCountries!.path, equals('/maintenanceCountries'));
      final lensSoftUpgradeMessageKey = ZfaAppVersionPolicy.resolvePath(
        '/softUpgradeMessageKey',
      );
      expect(lensSoftUpgradeMessageKey, isNotNull);
      expect(lensSoftUpgradeMessageKey!.path, equals('/softUpgradeMessageKey'));
      final lensForceUpgradeMessageKey = ZfaAppVersionPolicy.resolvePath(
        '/forceUpgradeMessageKey',
      );
      expect(lensForceUpgradeMessageKey, isNotNull);
      expect(
        lensForceUpgradeMessageKey!.path,
        equals('/forceUpgradeMessageKey'),
      );
      final lensMaintenanceMessageKey = ZfaAppVersionPolicy.resolvePath(
        '/maintenanceMessageKey',
      );
      expect(lensMaintenanceMessageKey, isNotNull);
      expect(lensMaintenanceMessageKey!.path, equals('/maintenanceMessageKey'));
    });
    test('isolates every field in ==, hashCode and copyWith', () {
      final baseline = ZfaAppVersionPolicy.fromTrusted(
        minimumSupportedVersion: 'minimumSupportedVersion-alpha-0',
        latestVersion: 'latestVersion-alpha-1',
        storeUrl: 'storeUrl-alpha-2',
        storeUrlsByCountry: <String, String>{
          'storeUrlsByCountryKey-alpha-4': 'storeUrlsByCountryValue-alpha-5',
        },
        maintenance: true,
        maintenanceCountries: <String>['maintenanceCountriesItem-alpha-6'],
        softUpgradeMessageKey: 'softUpgradeMessageKey-alpha-6',
        forceUpgradeMessageKey: 'forceUpgradeMessageKey-alpha-7',
        maintenanceMessageKey: 'maintenanceMessageKey-alpha-8',
      );
      final updated0 = baseline.copyWith(
        minimumSupportedVersion: 'minimumSupportedVersion-beta-1',
      );
      expect(
        updated0.minimumSupportedVersion,
        equals('minimumSupportedVersion-beta-1'),
      );
      expect(updated0, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated0)));
      expect(updated0 != baseline, isTrue);
      expect(baseline != updated0, isTrue);
      expect(updated0.hashCode, isNot(equals(baseline.hashCode)));
      final updated1 = baseline.copyWith(latestVersion: 'latestVersion-beta-2');
      expect(updated1.latestVersion, equals('latestVersion-beta-2'));
      expect(updated1, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated1)));
      expect(updated1 != baseline, isTrue);
      expect(baseline != updated1, isTrue);
      expect(updated1.hashCode, isNot(equals(baseline.hashCode)));
      final updated2 = baseline.copyWith(storeUrl: 'storeUrl-beta-3');
      expect(updated2.storeUrl, equals('storeUrl-beta-3'));
      expect(updated2, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated2)));
      expect(updated2 != baseline, isTrue);
      expect(baseline != updated2, isTrue);
      expect(updated2.hashCode, isNot(equals(baseline.hashCode)));
      final updated3 = baseline.copyWith(
        storeUrlsByCountry: <String, String>{
          'storeUrlsByCountryKey-alpha-4': 'storeUrlsByCountryValue-beta-6',
        },
      );
      expect(
        updated3.storeUrlsByCountry,
        equals(<String, String>{
          'storeUrlsByCountryKey-alpha-4': 'storeUrlsByCountryValue-beta-6',
        }),
      );
      expect(updated3, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated3)));
      expect(updated3 != baseline, isTrue);
      expect(baseline != updated3, isTrue);
      expect(updated3.hashCode, isNot(equals(baseline.hashCode)));
      final updated4 = baseline.copyWith(maintenance: false);
      expect(updated4.maintenance, equals(false));
      expect(updated4, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated4)));
      expect(updated4 != baseline, isTrue);
      expect(baseline != updated4, isTrue);
      expect(updated4.hashCode, isNot(equals(baseline.hashCode)));
      final updated5 = baseline.copyWith(
        maintenanceCountries: <String>[
          'maintenanceCountriesItem-alpha-6',
          'maintenanceCountriesItem-beta-7',
        ],
      );
      expect(
        updated5.maintenanceCountries,
        equals(<String>[
          'maintenanceCountriesItem-alpha-6',
          'maintenanceCountriesItem-beta-7',
        ]),
      );
      expect(updated5, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated5)));
      expect(updated5 != baseline, isTrue);
      expect(baseline != updated5, isTrue);
      expect(updated5.hashCode, isNot(equals(baseline.hashCode)));
      final updated6 = baseline.copyWith(
        softUpgradeMessageKey: 'softUpgradeMessageKey-beta-7',
      );
      expect(
        updated6.softUpgradeMessageKey,
        equals('softUpgradeMessageKey-beta-7'),
      );
      expect(updated6, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated6)));
      expect(updated6 != baseline, isTrue);
      expect(baseline != updated6, isTrue);
      expect(updated6.hashCode, isNot(equals(baseline.hashCode)));
      final updated7 = baseline.copyWith(
        forceUpgradeMessageKey: 'forceUpgradeMessageKey-beta-8',
      );
      expect(
        updated7.forceUpgradeMessageKey,
        equals('forceUpgradeMessageKey-beta-8'),
      );
      expect(updated7, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated7)));
      expect(updated7 != baseline, isTrue);
      expect(baseline != updated7, isTrue);
      expect(updated7.hashCode, isNot(equals(baseline.hashCode)));
      final updated8 = baseline.copyWith(
        maintenanceMessageKey: 'maintenanceMessageKey-beta-9',
      );
      expect(
        updated8.maintenanceMessageKey,
        equals('maintenanceMessageKey-beta-9'),
      );
      expect(updated8, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated8)));
      expect(updated8 != baseline, isTrue);
      expect(baseline != updated8, isTrue);
      expect(updated8.hashCode, isNot(equals(baseline.hashCode)));
    });
    test('names the offending pointer on a bad wire field', () {
      final baseline = ZfaAppVersionPolicy.fromTrusted(
        minimumSupportedVersion: 'minimumSupportedVersion-alpha-0',
        latestVersion: 'latestVersion-alpha-1',
        storeUrl: 'storeUrl-alpha-2',
        storeUrlsByCountry: <String, String>{
          'storeUrlsByCountryKey-alpha-4': 'storeUrlsByCountryValue-alpha-5',
        },
        maintenance: true,
        maintenanceCountries: <String>['maintenanceCountriesItem-alpha-6'],
        softUpgradeMessageKey: 'softUpgradeMessageKey-alpha-6',
        forceUpgradeMessageKey: 'forceUpgradeMessageKey-alpha-7',
        maintenanceMessageKey: 'maintenanceMessageKey-alpha-8',
      );
      final validWire = baseline.toWire();
      final bad0Wire = Map<String, Object?>.of(validWire);
      bad0Wire['minimumSupportedVersion'] = Object();
      final bad0 = ZfaAppVersionPolicy.fromWire(bad0Wire);
      expect(bad0.isOk, isFalse);
      expect(bad0, isA<BoundaryErr<ZfaAppVersionPolicy>>());
      expect(
        (bad0 as BoundaryErr<ZfaAppVersionPolicy>).violations.any(
          (FieldViolation v) =>
              v.path == '/minimumSupportedVersion' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad0.getOrThrow(), throwsStateError);
      final bad1Wire = Map<String, Object?>.of(validWire);
      bad1Wire['latestVersion'] = Object();
      final bad1 = ZfaAppVersionPolicy.fromWire(bad1Wire);
      expect(bad1.isOk, isFalse);
      expect(bad1, isA<BoundaryErr<ZfaAppVersionPolicy>>());
      expect(
        (bad1 as BoundaryErr<ZfaAppVersionPolicy>).violations.any(
          (FieldViolation v) =>
              v.path == '/latestVersion' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad1.getOrThrow(), throwsStateError);
      final bad2Wire = Map<String, Object?>.of(validWire);
      bad2Wire['storeUrl'] = Object();
      final bad2 = ZfaAppVersionPolicy.fromWire(bad2Wire);
      expect(bad2.isOk, isFalse);
      expect(bad2, isA<BoundaryErr<ZfaAppVersionPolicy>>());
      expect(
        (bad2 as BoundaryErr<ZfaAppVersionPolicy>).violations.any(
          (FieldViolation v) =>
              v.path == '/storeUrl' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad2.getOrThrow(), throwsStateError);
      final bad3Wire = Map<String, Object?>.of(validWire);
      bad3Wire['storeUrlsByCountry'] = Object();
      final bad3 = ZfaAppVersionPolicy.fromWire(bad3Wire);
      expect(bad3.isOk, isFalse);
      expect(bad3, isA<BoundaryErr<ZfaAppVersionPolicy>>());
      expect(
        (bad3 as BoundaryErr<ZfaAppVersionPolicy>).violations.any(
          (FieldViolation v) =>
              v.path == '/storeUrlsByCountry' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad3.getOrThrow(), throwsStateError);
      final bad4Wire = Map<String, Object?>.of(validWire);
      bad4Wire['maintenance'] = Object();
      final bad4 = ZfaAppVersionPolicy.fromWire(bad4Wire);
      expect(bad4.isOk, isFalse);
      expect(bad4, isA<BoundaryErr<ZfaAppVersionPolicy>>());
      expect(
        (bad4 as BoundaryErr<ZfaAppVersionPolicy>).violations.any(
          (FieldViolation v) =>
              v.path == '/maintenance' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad4.getOrThrow(), throwsStateError);
      final bad5Wire = Map<String, Object?>.of(validWire);
      bad5Wire['maintenanceCountries'] = Object();
      final bad5 = ZfaAppVersionPolicy.fromWire(bad5Wire);
      expect(bad5.isOk, isFalse);
      expect(bad5, isA<BoundaryErr<ZfaAppVersionPolicy>>());
      expect(
        (bad5 as BoundaryErr<ZfaAppVersionPolicy>).violations.any(
          (FieldViolation v) =>
              v.path == '/maintenanceCountries' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad5.getOrThrow(), throwsStateError);
      final bad6Wire = Map<String, Object?>.of(validWire);
      bad6Wire['softUpgradeMessageKey'] = Object();
      final bad6 = ZfaAppVersionPolicy.fromWire(bad6Wire);
      expect(bad6.isOk, isFalse);
      expect(bad6, isA<BoundaryErr<ZfaAppVersionPolicy>>());
      expect(
        (bad6 as BoundaryErr<ZfaAppVersionPolicy>).violations.any(
          (FieldViolation v) =>
              v.path == '/softUpgradeMessageKey' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad6.getOrThrow(), throwsStateError);
      final bad7Wire = Map<String, Object?>.of(validWire);
      bad7Wire['forceUpgradeMessageKey'] = Object();
      final bad7 = ZfaAppVersionPolicy.fromWire(bad7Wire);
      expect(bad7.isOk, isFalse);
      expect(bad7, isA<BoundaryErr<ZfaAppVersionPolicy>>());
      expect(
        (bad7 as BoundaryErr<ZfaAppVersionPolicy>).violations.any(
          (FieldViolation v) =>
              v.path == '/forceUpgradeMessageKey' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad7.getOrThrow(), throwsStateError);
      final bad8Wire = Map<String, Object?>.of(validWire);
      bad8Wire['maintenanceMessageKey'] = Object();
      final bad8 = ZfaAppVersionPolicy.fromWire(bad8Wire);
      expect(bad8.isOk, isFalse);
      expect(bad8, isA<BoundaryErr<ZfaAppVersionPolicy>>());
      expect(
        (bad8 as BoundaryErr<ZfaAppVersionPolicy>).violations.any(
          (FieldViolation v) =>
              v.path == '/maintenanceMessageKey' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad8.getOrThrow(), throwsStateError);
    });
    test('names the offending entry path inside a map-typed field', () {
      final baseline = ZfaAppVersionPolicy.fromTrusted(
        minimumSupportedVersion: 'minimumSupportedVersion-alpha-0',
        latestVersion: 'latestVersion-alpha-1',
        storeUrl: 'storeUrl-alpha-2',
        storeUrlsByCountry: <String, String>{
          'storeUrlsByCountryKey-alpha-4': 'storeUrlsByCountryValue-alpha-5',
        },
        maintenance: true,
        maintenanceCountries: <String>['maintenanceCountriesItem-alpha-6'],
        softUpgradeMessageKey: 'softUpgradeMessageKey-alpha-6',
        forceUpgradeMessageKey: 'forceUpgradeMessageKey-alpha-7',
        maintenanceMessageKey: 'maintenanceMessageKey-alpha-8',
      );
      final validWire = baseline.toWire();
      final badEntry0Wire = Map<String, Object?>.of(validWire);
      badEntry0Wire['storeUrlsByCountry'] = <String, Object?>{
        'entry': Object(),
      };
      final badEntry0 = ZfaAppVersionPolicy.fromWire(badEntry0Wire);
      expect(badEntry0.isOk, isFalse);
      expect(badEntry0, isA<BoundaryErr<ZfaAppVersionPolicy>>());
      expect(
        (badEntry0 as BoundaryErr<ZfaAppVersionPolicy>).violations.any(
          (FieldViolation v) =>
              v.path == '/storeUrlsByCountry/entry' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => badEntry0.getOrThrow(), throwsStateError);
    });
    test('describes every field with its own wire key and pointer', () {
      expect(
        ZfaAppVersionPolicyFields.minimumSupportedVersion.name,
        equals('minimumSupportedVersion'),
      );
      expect(
        ZfaAppVersionPolicyFields.minimumSupportedVersion.jsonKey,
        equals('minimumSupportedVersion'),
      );
      expect(
        ZfaAppVersionPolicyFields.minimumSupportedVersion.pointer,
        equals('/minimumSupportedVersion'),
      );
      expect(
        ZfaAppVersionPolicyFields.latestVersion.name,
        equals('latestVersion'),
      );
      expect(
        ZfaAppVersionPolicyFields.latestVersion.jsonKey,
        equals('latestVersion'),
      );
      expect(
        ZfaAppVersionPolicyFields.latestVersion.pointer,
        equals('/latestVersion'),
      );
      expect(ZfaAppVersionPolicyFields.storeUrl.name, equals('storeUrl'));
      expect(ZfaAppVersionPolicyFields.storeUrl.jsonKey, equals('storeUrl'));
      expect(ZfaAppVersionPolicyFields.storeUrl.pointer, equals('/storeUrl'));
      expect(
        ZfaAppVersionPolicyFields.storeUrlsByCountry.name,
        equals('storeUrlsByCountry'),
      );
      expect(
        ZfaAppVersionPolicyFields.storeUrlsByCountry.jsonKey,
        equals('storeUrlsByCountry'),
      );
      expect(
        ZfaAppVersionPolicyFields.storeUrlsByCountry.pointer,
        equals('/storeUrlsByCountry'),
      );
      expect(ZfaAppVersionPolicyFields.maintenance.name, equals('maintenance'));
      expect(
        ZfaAppVersionPolicyFields.maintenance.jsonKey,
        equals('maintenance'),
      );
      expect(
        ZfaAppVersionPolicyFields.maintenance.pointer,
        equals('/maintenance'),
      );
      expect(
        ZfaAppVersionPolicyFields.maintenanceCountries.name,
        equals('maintenanceCountries'),
      );
      expect(
        ZfaAppVersionPolicyFields.maintenanceCountries.jsonKey,
        equals('maintenanceCountries'),
      );
      expect(
        ZfaAppVersionPolicyFields.maintenanceCountries.pointer,
        equals('/maintenanceCountries'),
      );
      expect(
        ZfaAppVersionPolicyFields.softUpgradeMessageKey.name,
        equals('softUpgradeMessageKey'),
      );
      expect(
        ZfaAppVersionPolicyFields.softUpgradeMessageKey.jsonKey,
        equals('softUpgradeMessageKey'),
      );
      expect(
        ZfaAppVersionPolicyFields.softUpgradeMessageKey.pointer,
        equals('/softUpgradeMessageKey'),
      );
      expect(
        ZfaAppVersionPolicyFields.forceUpgradeMessageKey.name,
        equals('forceUpgradeMessageKey'),
      );
      expect(
        ZfaAppVersionPolicyFields.forceUpgradeMessageKey.jsonKey,
        equals('forceUpgradeMessageKey'),
      );
      expect(
        ZfaAppVersionPolicyFields.forceUpgradeMessageKey.pointer,
        equals('/forceUpgradeMessageKey'),
      );
      expect(
        ZfaAppVersionPolicyFields.maintenanceMessageKey.name,
        equals('maintenanceMessageKey'),
      );
      expect(
        ZfaAppVersionPolicyFields.maintenanceMessageKey.jsonKey,
        equals('maintenanceMessageKey'),
      );
      expect(
        ZfaAppVersionPolicyFields.maintenanceMessageKey.pointer,
        equals('/maintenanceMessageKey'),
      );
      expect(ZfaAppVersionPolicyFields.all.length, 9);
      expect(
        ZfaAppVersionPolicyFields.all.first.name,
        equals('minimumSupportedVersion'),
      );
      expect(
        ZfaAppVersionPolicyFields.all.map((f) => f.name).toSet(),
        equals(<String>{
          'minimumSupportedVersion',
          'latestVersion',
          'storeUrl',
          'storeUrlsByCountry',
          'maintenance',
          'maintenanceCountries',
          'softUpgradeMessageKey',
          'forceUpgradeMessageKey',
          'maintenanceMessageKey',
        }),
      );
    });
    test('seeds deterministic, list-agreeing mock fixtures', () {
      final seededOnce = ZfaAppVersionPolicyMockData.single(seed: 3);
      expect(seededOnce, equals(ZfaAppVersionPolicyMockData.single(seed: 3)));
      final seededList = ZfaAppVersionPolicyMockData.list(count: 4);
      expect(seededList.length, 4);
      expect(
        seededList.elementAt(0),
        equals(ZfaAppVersionPolicyMockData.single(seed: 0)),
      );
      expect(
        seededList.elementAt(1),
        equals(ZfaAppVersionPolicyMockData.single(seed: 1)),
      );
      expect(
        seededList.elementAt(2),
        equals(ZfaAppVersionPolicyMockData.single(seed: 2)),
      );
      expect(
        seededList.elementAt(3),
        equals(ZfaAppVersionPolicyMockData.single(seed: 3)),
      );
      expect(
        ZfaAppVersionPolicyMockData.single(seed: 3),
        isNot(equals(ZfaAppVersionPolicyMockData.single(seed: 9))),
      );
    });
  });
}
