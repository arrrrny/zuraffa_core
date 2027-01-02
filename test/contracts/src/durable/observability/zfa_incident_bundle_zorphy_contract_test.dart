// GENERATED CONTRACT TEST - DO NOT MODIFY BY HAND.
// Kills ==, !=, hashCode, copyWith, toWire/fromWire BoundaryErr and resolvePath mutants in the generated part.

import 'package:test/test.dart';
import 'package:zorphy_annotation/zorphy_annotation.dart';
import 'package:zuraffa_core/src/durable/observability/zfa_flight_record.dart';
import 'package:zuraffa_core/src/durable/observability/zfa_incident_bundle.dart';
import 'package:zuraffa_core/src/runtime/context/zfa_market_context.dart';
import 'package:zuraffa_core/src/runtime/failure/app_failure.dart';

void main() {
  group('ZfaIncidentBundle generated contract', () {
    test('round-trips, compares structurally, and renders every field', () {
      final baseline = ZfaIncidentBundle.fromTrusted(
        schemaVersion: 'schemaVersion-alpha-0',
        createdAt: DateTime.utc(2026, 1, 2),
        appVersion: 'appVersion-alpha-2',
        clockEpoch: DateTime.utc(2026, 1, 5),
        connectivity: 'connectivity-alpha-5',
        storeRevisions: <String, String>{
          'storeRevisionsKey-alpha-8': 'storeRevisionsValue-alpha-9',
        },
        droppedRecords: 109,
        records: <ZfaFlightRecord>[
          ZfaFlightRecord.fromTrusted(
            sequence: 112,
            kind: ZfaFlightRecordKind.intent,
            timestamp: DateTime.utc(2026, 1, 15),
            traceId: 'traceId-alpha-15',
            name: 'name-alpha-17',
            data: <String, Object?>{'dataKey-alpha-19': 'dataValue-alpha-20'},
          ),
        ],
      );
      final clone = ZfaIncidentBundle.fromTrusted(
        schemaVersion: 'schemaVersion-alpha-0',
        createdAt: DateTime.utc(2026, 1, 2),
        appVersion: 'appVersion-alpha-2',
        clockEpoch: DateTime.utc(2026, 1, 5),
        connectivity: 'connectivity-alpha-5',
        storeRevisions: <String, String>{
          'storeRevisionsKey-alpha-8': 'storeRevisionsValue-alpha-9',
        },
        droppedRecords: 109,
        records: <ZfaFlightRecord>[
          ZfaFlightRecord.fromTrusted(
            sequence: 112,
            kind: ZfaFlightRecordKind.intent,
            timestamp: DateTime.utc(2026, 1, 15),
            traceId: 'traceId-alpha-15',
            name: 'name-alpha-17',
            data: <String, Object?>{'dataKey-alpha-19': 'dataValue-alpha-20'},
          ),
        ],
      );
      expect(baseline, equals(clone));
      expect(clone, equals(baseline));
      expect(baseline.hashCode, equals(clone.hashCode));
      expect(baseline, isNot(equals(Object())));
      expect(baseline.copyWith(), equals(baseline));
      final wire = baseline.toWire();
      final decoded = ZfaIncidentBundle.fromWire(Map<String, Object?>.of(wire));
      expect(decoded.isOk, isTrue);
      expect(decoded.valueOrNull, equals(baseline));
      expect(decoded.getOrThrow().hashCode, equals(baseline.hashCode));
      final trusted = ZfaIncidentBundle.fromTrusted(
        schemaVersion: 'schemaVersion-alpha-0',
        createdAt: DateTime.utc(2026, 1, 1),
        appVersion: 'appVersion-alpha-0',
        clockEpoch: DateTime.utc(2026, 1, 1),
        connectivity: 'connectivity-alpha-0',
        storeRevisions: <String, String>{
          'storeRevisionsKey-alpha-1': 'storeRevisionsValue-alpha-2',
        },
        droppedRecords: 100,
        records: <ZfaFlightRecord>[
          ZfaFlightRecord.fromTrusted(
            sequence: 102,
            kind: ZfaFlightRecordKind.intent,
            timestamp: DateTime.utc(2026, 1, 5),
            traceId: 'traceId-alpha-5',
            name: 'name-alpha-7',
            data: <String, Object?>{'dataKey-alpha-9': 'dataValue-alpha-10'},
          ),
        ],
      );
      expect(trusted, isA<ZfaIncidentBundle>());
      final rendered = baseline.toString();
      expect(rendered, contains('ZfaIncidentBundle'));
      expect(rendered, contains('schemaVersion'));
      expect(rendered, contains('createdAt'));
      expect(rendered, contains('appVersion'));
      expect(rendered, contains('bootId'));
      expect(rendered, contains('clockEpoch'));
      expect(rendered, contains('connectivity'));
      expect(rendered, contains('marketContext'));
      expect(rendered, contains('storeRevisions'));
      expect(rendered, contains('failure'));
      expect(rendered, contains('droppedRecords'));
      expect(rendered, contains('records'));
    });
    test('resolves every declared JSON pointer', () {
      final lensSchemaVersion = ZfaIncidentBundle.resolvePath('/schemaVersion');
      expect(lensSchemaVersion, isNotNull);
      expect(lensSchemaVersion!.path, equals('/schemaVersion'));
      final lensCreatedAt = ZfaIncidentBundle.resolvePath('/createdAt');
      expect(lensCreatedAt, isNotNull);
      expect(lensCreatedAt!.path, equals('/createdAt'));
      final lensAppVersion = ZfaIncidentBundle.resolvePath('/appVersion');
      expect(lensAppVersion, isNotNull);
      expect(lensAppVersion!.path, equals('/appVersion'));
      final lensBootId = ZfaIncidentBundle.resolvePath('/bootId');
      expect(lensBootId, isNotNull);
      expect(lensBootId!.path, equals('/bootId'));
      final lensClockEpoch = ZfaIncidentBundle.resolvePath('/clockEpoch');
      expect(lensClockEpoch, isNotNull);
      expect(lensClockEpoch!.path, equals('/clockEpoch'));
      final lensConnectivity = ZfaIncidentBundle.resolvePath('/connectivity');
      expect(lensConnectivity, isNotNull);
      expect(lensConnectivity!.path, equals('/connectivity'));
      final lensMarketContext = ZfaIncidentBundle.resolvePath('/marketContext');
      expect(lensMarketContext, isNotNull);
      expect(lensMarketContext!.path, equals('/marketContext'));
      final lensMarketContextLanguageTag = ZfaIncidentBundle.resolvePath(
        '/marketContext/languageTag',
      );
      expect(lensMarketContextLanguageTag, isNotNull);
      expect(
        lensMarketContextLanguageTag!.path,
        equals('/marketContext/languageTag'),
      );
      final lensMarketContextCountryCode = ZfaIncidentBundle.resolvePath(
        '/marketContext/countryCode',
      );
      expect(lensMarketContextCountryCode, isNotNull);
      expect(
        lensMarketContextCountryCode!.path,
        equals('/marketContext/countryCode'),
      );
      final lensMarketContextCurrencyCode = ZfaIncidentBundle.resolvePath(
        '/marketContext/currencyCode',
      );
      expect(lensMarketContextCurrencyCode, isNotNull);
      expect(
        lensMarketContextCurrencyCode!.path,
        equals('/marketContext/currencyCode'),
      );
      final lensMarketContextTimeZoneId = ZfaIncidentBundle.resolvePath(
        '/marketContext/timeZoneId',
      );
      expect(lensMarketContextTimeZoneId, isNotNull);
      expect(
        lensMarketContextTimeZoneId!.path,
        equals('/marketContext/timeZoneId'),
      );
      final lensMarketContextIsRtl = ZfaIncidentBundle.resolvePath(
        '/marketContext/isRtl',
      );
      expect(lensMarketContextIsRtl, isNotNull);
      expect(lensMarketContextIsRtl!.path, equals('/marketContext/isRtl'));
      final lensStoreRevisions = ZfaIncidentBundle.resolvePath(
        '/storeRevisions',
      );
      expect(lensStoreRevisions, isNotNull);
      expect(lensStoreRevisions!.path, equals('/storeRevisions'));
      final lensFailure = ZfaIncidentBundle.resolvePath('/failure');
      expect(lensFailure, isNotNull);
      expect(lensFailure!.path, equals('/failure'));
      final lensFailureMessage = ZfaIncidentBundle.resolvePath(
        '/failure/message',
      );
      expect(lensFailureMessage, isNotNull);
      expect(lensFailureMessage!.path, equals('/failure/message'));
      final lensFailureTraceId = ZfaIncidentBundle.resolvePath(
        '/failure/traceId',
      );
      expect(lensFailureTraceId, isNotNull);
      expect(lensFailureTraceId!.path, equals('/failure/traceId'));
      final lensFailureIsRetryable = ZfaIncidentBundle.resolvePath(
        '/failure/isRetryable',
      );
      expect(lensFailureIsRetryable, isNotNull);
      expect(lensFailureIsRetryable!.path, equals('/failure/isRetryable'));
      final lensFailureCode = ZfaIncidentBundle.resolvePath('/failure/code');
      expect(lensFailureCode, isNotNull);
      expect(lensFailureCode!.path, equals('/failure/code'));
      final lensFailureProvider = ZfaIncidentBundle.resolvePath(
        '/failure/provider',
      );
      expect(lensFailureProvider, isNotNull);
      expect(lensFailureProvider!.path, equals('/failure/provider'));
      final lensFailureRenewalHint = ZfaIncidentBundle.resolvePath(
        '/failure/renewalHint',
      );
      expect(lensFailureRenewalHint, isNotNull);
      expect(lensFailureRenewalHint!.path, equals('/failure/renewalHint'));
      final lensDroppedRecords = ZfaIncidentBundle.resolvePath(
        '/droppedRecords',
      );
      expect(lensDroppedRecords, isNotNull);
      expect(lensDroppedRecords!.path, equals('/droppedRecords'));
      final lensRecords = ZfaIncidentBundle.resolvePath('/records');
      expect(lensRecords, isNotNull);
      expect(lensRecords!.path, equals('/records'));
    });
    test('isolates every field in ==, hashCode and copyWith', () {
      final baseline = ZfaIncidentBundle.fromTrusted(
        schemaVersion: 'schemaVersion-alpha-0',
        createdAt: DateTime.utc(2026, 1, 2),
        appVersion: 'appVersion-alpha-2',
        clockEpoch: DateTime.utc(2026, 1, 5),
        connectivity: 'connectivity-alpha-5',
        storeRevisions: <String, String>{
          'storeRevisionsKey-alpha-8': 'storeRevisionsValue-alpha-9',
        },
        droppedRecords: 109,
        records: <ZfaFlightRecord>[
          ZfaFlightRecord.fromTrusted(
            sequence: 112,
            kind: ZfaFlightRecordKind.intent,
            timestamp: DateTime.utc(2026, 1, 15),
            traceId: 'traceId-alpha-15',
            name: 'name-alpha-17',
            data: <String, Object?>{'dataKey-alpha-19': 'dataValue-alpha-20'},
          ),
        ],
      );
      final updated0 = baseline.copyWith(schemaVersion: 'schemaVersion-beta-1');
      expect(updated0.schemaVersion, equals('schemaVersion-beta-1'));
      expect(updated0, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated0)));
      expect(updated0 != baseline, isTrue);
      expect(baseline != updated0, isTrue);
      expect(updated0.hashCode, isNot(equals(baseline.hashCode)));
      final updated1 = baseline.copyWith(createdAt: DateTime.utc(2026, 6, 3));
      expect(updated1.createdAt, equals(DateTime.utc(2026, 6, 3)));
      expect(updated1, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated1)));
      expect(updated1 != baseline, isTrue);
      expect(baseline != updated1, isTrue);
      expect(updated1.hashCode, isNot(equals(baseline.hashCode)));
      final updated2 = baseline.copyWith(appVersion: 'appVersion-beta-3');
      expect(updated2.appVersion, equals('appVersion-beta-3'));
      expect(updated2, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated2)));
      expect(updated2 != baseline, isTrue);
      expect(baseline != updated2, isTrue);
      expect(updated2.hashCode, isNot(equals(baseline.hashCode)));
      final updated3 = baseline.copyWith(bootId: 'bootId-beta-4');
      expect(updated3.bootId, equals('bootId-beta-4'));
      expect(updated3, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated3)));
      expect(updated3 != baseline, isTrue);
      expect(baseline != updated3, isTrue);
      expect(updated3.hashCode, isNot(equals(baseline.hashCode)));
      final cleared3 = updated3.copyWith(bootId: null);
      expect(cleared3.bootId, isNull);
      expect(cleared3 != updated3, isTrue);
      expect(cleared3, isNot(equals(updated3)));
      final updated4 = baseline.copyWith(clockEpoch: DateTime.utc(2026, 6, 6));
      expect(updated4.clockEpoch, equals(DateTime.utc(2026, 6, 6)));
      expect(updated4, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated4)));
      expect(updated4 != baseline, isTrue);
      expect(baseline != updated4, isTrue);
      expect(updated4.hashCode, isNot(equals(baseline.hashCode)));
      final updated5 = baseline.copyWith(connectivity: 'connectivity-beta-6');
      expect(updated5.connectivity, equals('connectivity-beta-6'));
      expect(updated5, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated5)));
      expect(updated5 != baseline, isTrue);
      expect(baseline != updated5, isTrue);
      expect(updated5.hashCode, isNot(equals(baseline.hashCode)));
      final updated6 = baseline.copyWith(
        marketContext: ZfaMarketContext.fromTrusted(
          languageTag: 'languageTag-beta-10',
          countryCode: 'countryCode-beta-11',
          currencyCode: 'currencyCode-beta-12',
          timeZoneId: 'timeZoneId-beta-13',
          isRtl: false,
        ),
      );
      expect(
        updated6.marketContext,
        equals(
          ZfaMarketContext.fromTrusted(
            languageTag: 'languageTag-beta-10',
            countryCode: 'countryCode-beta-11',
            currencyCode: 'currencyCode-beta-12',
            timeZoneId: 'timeZoneId-beta-13',
            isRtl: false,
          ),
        ),
      );
      expect(updated6, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated6)));
      expect(updated6 != baseline, isTrue);
      expect(baseline != updated6, isTrue);
      expect(updated6.hashCode, isNot(equals(baseline.hashCode)));
      final cleared6 = updated6.copyWith(marketContext: null);
      expect(cleared6.marketContext, isNull);
      expect(cleared6 != updated6, isTrue);
      expect(cleared6, isNot(equals(updated6)));
      final updated7 = baseline.copyWith(
        storeRevisions: <String, String>{
          'storeRevisionsKey-alpha-8': 'storeRevisionsValue-beta-10',
        },
      );
      expect(
        updated7.storeRevisions,
        equals(<String, String>{
          'storeRevisionsKey-alpha-8': 'storeRevisionsValue-beta-10',
        }),
      );
      expect(updated7, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated7)));
      expect(updated7 != baseline, isTrue);
      expect(baseline != updated7, isTrue);
      expect(updated7.hashCode, isNot(equals(baseline.hashCode)));
      final updated8 = baseline.copyWith(
        failure: UnauthenticatedFailure.fromTrusted(
          message: 'message-beta-12',
          isRetryable: false,
        ),
      );
      expect(
        updated8.failure,
        equals(
          UnauthenticatedFailure.fromTrusted(
            message: 'message-beta-12',
            isRetryable: false,
          ),
        ),
      );
      expect(updated8, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated8)));
      expect(updated8 != baseline, isTrue);
      expect(baseline != updated8, isTrue);
      expect(updated8.hashCode, isNot(equals(baseline.hashCode)));
      final cleared8 = updated8.copyWith(failure: null);
      expect(cleared8.failure, isNull);
      expect(cleared8 != updated8, isTrue);
      expect(cleared8, isNot(equals(updated8)));
      final updated9 = baseline.copyWith(droppedRecords: 209);
      expect(updated9.droppedRecords, equals(209));
      expect(updated9, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated9)));
      expect(updated9 != baseline, isTrue);
      expect(baseline != updated9, isTrue);
      expect(updated9.hashCode, isNot(equals(baseline.hashCode)));
      final updated10 = baseline.copyWith(
        records: <ZfaFlightRecord>[
          ZfaFlightRecord.fromTrusted(
            sequence: 112,
            kind: ZfaFlightRecordKind.intent,
            timestamp: DateTime.utc(2026, 1, 15),
            traceId: 'traceId-alpha-15',
            name: 'name-alpha-17',
            data: <String, Object?>{'dataKey-alpha-19': 'dataValue-alpha-20'},
          ),
          ZfaFlightRecord.fromTrusted(
            sequence: 214,
            kind: ZfaFlightRecordKind.failure,
            timestamp: DateTime.utc(2026, 6, 18),
            traceId: 'traceId-beta-18',
            name: 'name-beta-20',
            data: <String, Object?>{'dataKey-alpha-21': 'dataValue-beta-23'},
          ),
        ],
      );
      expect(
        updated10.records,
        equals(<ZfaFlightRecord>[
          ZfaFlightRecord.fromTrusted(
            sequence: 112,
            kind: ZfaFlightRecordKind.intent,
            timestamp: DateTime.utc(2026, 1, 15),
            traceId: 'traceId-alpha-15',
            name: 'name-alpha-17',
            data: <String, Object?>{'dataKey-alpha-19': 'dataValue-alpha-20'},
          ),
          ZfaFlightRecord.fromTrusted(
            sequence: 214,
            kind: ZfaFlightRecordKind.failure,
            timestamp: DateTime.utc(2026, 6, 18),
            traceId: 'traceId-beta-18',
            name: 'name-beta-20',
            data: <String, Object?>{'dataKey-alpha-21': 'dataValue-beta-23'},
          ),
        ]),
      );
      expect(updated10, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated10)));
      expect(updated10 != baseline, isTrue);
      expect(baseline != updated10, isTrue);
      expect(updated10.hashCode, isNot(equals(baseline.hashCode)));
    });
    test('names the offending pointer on a bad wire field', () {
      final baseline = ZfaIncidentBundle.fromTrusted(
        schemaVersion: 'schemaVersion-alpha-0',
        createdAt: DateTime.utc(2026, 1, 2),
        appVersion: 'appVersion-alpha-2',
        clockEpoch: DateTime.utc(2026, 1, 5),
        connectivity: 'connectivity-alpha-5',
        storeRevisions: <String, String>{
          'storeRevisionsKey-alpha-8': 'storeRevisionsValue-alpha-9',
        },
        droppedRecords: 109,
        records: <ZfaFlightRecord>[
          ZfaFlightRecord.fromTrusted(
            sequence: 112,
            kind: ZfaFlightRecordKind.intent,
            timestamp: DateTime.utc(2026, 1, 15),
            traceId: 'traceId-alpha-15',
            name: 'name-alpha-17',
            data: <String, Object?>{'dataKey-alpha-19': 'dataValue-alpha-20'},
          ),
        ],
      );
      final validWire = baseline.toWire();
      final bad0Wire = Map<String, Object?>.of(validWire);
      bad0Wire['schemaVersion'] = Object();
      final bad0 = ZfaIncidentBundle.fromWire(bad0Wire);
      expect(bad0.isOk, isFalse);
      expect(bad0, isA<BoundaryErr<ZfaIncidentBundle>>());
      expect(
        (bad0 as BoundaryErr<ZfaIncidentBundle>).violations.any(
          (FieldViolation v) =>
              v.path == '/schemaVersion' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad0.getOrThrow(), throwsStateError);
      final bad1Wire = Map<String, Object?>.of(validWire);
      bad1Wire['createdAt'] = Object();
      final bad1 = ZfaIncidentBundle.fromWire(bad1Wire);
      expect(bad1.isOk, isFalse);
      expect(bad1, isA<BoundaryErr<ZfaIncidentBundle>>());
      expect(
        (bad1 as BoundaryErr<ZfaIncidentBundle>).violations.any(
          (FieldViolation v) =>
              v.path == '/createdAt' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad1.getOrThrow(), throwsStateError);
      final bad2Wire = Map<String, Object?>.of(validWire);
      bad2Wire['appVersion'] = Object();
      final bad2 = ZfaIncidentBundle.fromWire(bad2Wire);
      expect(bad2.isOk, isFalse);
      expect(bad2, isA<BoundaryErr<ZfaIncidentBundle>>());
      expect(
        (bad2 as BoundaryErr<ZfaIncidentBundle>).violations.any(
          (FieldViolation v) =>
              v.path == '/appVersion' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad2.getOrThrow(), throwsStateError);
      final bad3Wire = Map<String, Object?>.of(validWire);
      bad3Wire['bootId'] = Object();
      final bad3 = ZfaIncidentBundle.fromWire(bad3Wire);
      expect(bad3.isOk, isFalse);
      expect(bad3, isA<BoundaryErr<ZfaIncidentBundle>>());
      expect(
        (bad3 as BoundaryErr<ZfaIncidentBundle>).violations.any(
          (FieldViolation v) =>
              v.path == '/bootId' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad3.getOrThrow(), throwsStateError);
      final omittedNullable_3Wire = Map<String, Object?>.of(validWire);
      omittedNullable_3Wire.remove('bootId');
      final omittedNullable_3 = ZfaIncidentBundle.fromWire(
        omittedNullable_3Wire,
      );
      expect(omittedNullable_3.isOk, isTrue);
      expect(omittedNullable_3.valueOrNull?.bootId, isNull);
      final nullNullable_3Wire = Map<String, Object?>.of(validWire);
      nullNullable_3Wire['bootId'] = null;
      final nullNullable_3 = ZfaIncidentBundle.fromWire(nullNullable_3Wire);
      expect(nullNullable_3.isOk, isTrue);
      expect(nullNullable_3.valueOrNull?.bootId, isNull);
      final bad4Wire = Map<String, Object?>.of(validWire);
      bad4Wire['clockEpoch'] = Object();
      final bad4 = ZfaIncidentBundle.fromWire(bad4Wire);
      expect(bad4.isOk, isFalse);
      expect(bad4, isA<BoundaryErr<ZfaIncidentBundle>>());
      expect(
        (bad4 as BoundaryErr<ZfaIncidentBundle>).violations.any(
          (FieldViolation v) =>
              v.path == '/clockEpoch' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad4.getOrThrow(), throwsStateError);
      final bad5Wire = Map<String, Object?>.of(validWire);
      bad5Wire['connectivity'] = Object();
      final bad5 = ZfaIncidentBundle.fromWire(bad5Wire);
      expect(bad5.isOk, isFalse);
      expect(bad5, isA<BoundaryErr<ZfaIncidentBundle>>());
      expect(
        (bad5 as BoundaryErr<ZfaIncidentBundle>).violations.any(
          (FieldViolation v) =>
              v.path == '/connectivity' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad5.getOrThrow(), throwsStateError);
      final bad6Wire = Map<String, Object?>.of(validWire);
      bad6Wire['marketContext'] = Object();
      final bad6 = ZfaIncidentBundle.fromWire(bad6Wire);
      expect(bad6.isOk, isFalse);
      expect(bad6, isA<BoundaryErr<ZfaIncidentBundle>>());
      expect(
        (bad6 as BoundaryErr<ZfaIncidentBundle>).violations.any(
          (FieldViolation v) =>
              v.path == '/marketContext' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad6.getOrThrow(), throwsStateError);
      final omittedNullable_6Wire = Map<String, Object?>.of(validWire);
      omittedNullable_6Wire.remove('marketContext');
      final omittedNullable_6 = ZfaIncidentBundle.fromWire(
        omittedNullable_6Wire,
      );
      expect(omittedNullable_6.isOk, isTrue);
      expect(omittedNullable_6.valueOrNull?.marketContext, isNull);
      final nullNullable_6Wire = Map<String, Object?>.of(validWire);
      nullNullable_6Wire['marketContext'] = null;
      final nullNullable_6 = ZfaIncidentBundle.fromWire(nullNullable_6Wire);
      expect(nullNullable_6.isOk, isTrue);
      expect(nullNullable_6.valueOrNull?.marketContext, isNull);
      final bad7Wire = Map<String, Object?>.of(validWire);
      bad7Wire['storeRevisions'] = Object();
      final bad7 = ZfaIncidentBundle.fromWire(bad7Wire);
      expect(bad7.isOk, isFalse);
      expect(bad7, isA<BoundaryErr<ZfaIncidentBundle>>());
      expect(
        (bad7 as BoundaryErr<ZfaIncidentBundle>).violations.any(
          (FieldViolation v) =>
              v.path == '/storeRevisions' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad7.getOrThrow(), throwsStateError);
      final bad8Wire = Map<String, Object?>.of(validWire);
      bad8Wire['failure'] = Object();
      final bad8 = ZfaIncidentBundle.fromWire(bad8Wire);
      expect(bad8.isOk, isFalse);
      expect(bad8, isA<BoundaryErr<ZfaIncidentBundle>>());
      expect(
        (bad8 as BoundaryErr<ZfaIncidentBundle>).violations.any(
          (FieldViolation v) =>
              v.path == '/failure' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad8.getOrThrow(), throwsStateError);
      final omittedNullable_8Wire = Map<String, Object?>.of(validWire);
      omittedNullable_8Wire.remove('failure');
      final omittedNullable_8 = ZfaIncidentBundle.fromWire(
        omittedNullable_8Wire,
      );
      expect(omittedNullable_8.isOk, isTrue);
      expect(omittedNullable_8.valueOrNull?.failure, isNull);
      final nullNullable_8Wire = Map<String, Object?>.of(validWire);
      nullNullable_8Wire['failure'] = null;
      final nullNullable_8 = ZfaIncidentBundle.fromWire(nullNullable_8Wire);
      expect(nullNullable_8.isOk, isTrue);
      expect(nullNullable_8.valueOrNull?.failure, isNull);
      final bad9Wire = Map<String, Object?>.of(validWire);
      bad9Wire['droppedRecords'] = Object();
      final bad9 = ZfaIncidentBundle.fromWire(bad9Wire);
      expect(bad9.isOk, isFalse);
      expect(bad9, isA<BoundaryErr<ZfaIncidentBundle>>());
      expect(
        (bad9 as BoundaryErr<ZfaIncidentBundle>).violations.any(
          (FieldViolation v) =>
              v.path == '/droppedRecords' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad9.getOrThrow(), throwsStateError);
      final bad10Wire = Map<String, Object?>.of(validWire);
      bad10Wire['records'] = Object();
      final bad10 = ZfaIncidentBundle.fromWire(bad10Wire);
      expect(bad10.isOk, isFalse);
      expect(bad10, isA<BoundaryErr<ZfaIncidentBundle>>());
      expect(
        (bad10 as BoundaryErr<ZfaIncidentBundle>).violations.any(
          (FieldViolation v) =>
              v.path == '/records' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad10.getOrThrow(), throwsStateError);
    });
    test('names the offending entry path inside a map-typed field', () {
      final baseline = ZfaIncidentBundle.fromTrusted(
        schemaVersion: 'schemaVersion-alpha-0',
        createdAt: DateTime.utc(2026, 1, 2),
        appVersion: 'appVersion-alpha-2',
        clockEpoch: DateTime.utc(2026, 1, 5),
        connectivity: 'connectivity-alpha-5',
        storeRevisions: <String, String>{
          'storeRevisionsKey-alpha-8': 'storeRevisionsValue-alpha-9',
        },
        droppedRecords: 109,
        records: <ZfaFlightRecord>[
          ZfaFlightRecord.fromTrusted(
            sequence: 112,
            kind: ZfaFlightRecordKind.intent,
            timestamp: DateTime.utc(2026, 1, 15),
            traceId: 'traceId-alpha-15',
            name: 'name-alpha-17',
            data: <String, Object?>{'dataKey-alpha-19': 'dataValue-alpha-20'},
          ),
        ],
      );
      final validWire = baseline.toWire();
      final badEntry0Wire = Map<String, Object?>.of(validWire);
      badEntry0Wire['storeRevisions'] = <String, Object?>{'entry': Object()};
      final badEntry0 = ZfaIncidentBundle.fromWire(badEntry0Wire);
      expect(badEntry0.isOk, isFalse);
      expect(badEntry0, isA<BoundaryErr<ZfaIncidentBundle>>());
      expect(
        (badEntry0 as BoundaryErr<ZfaIncidentBundle>).violations.any(
          (FieldViolation v) =>
              v.path == '/storeRevisions/entry' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => badEntry0.getOrThrow(), throwsStateError);
    });
    test('describes every field with its own wire key and pointer', () {
      expect(
        ZfaIncidentBundleFields.schemaVersion.name,
        equals('schemaVersion'),
      );
      expect(
        ZfaIncidentBundleFields.schemaVersion.jsonKey,
        equals('schemaVersion'),
      );
      expect(
        ZfaIncidentBundleFields.schemaVersion.pointer,
        equals('/schemaVersion'),
      );
      expect(ZfaIncidentBundleFields.createdAt.name, equals('createdAt'));
      expect(ZfaIncidentBundleFields.createdAt.jsonKey, equals('createdAt'));
      expect(ZfaIncidentBundleFields.createdAt.pointer, equals('/createdAt'));
      expect(ZfaIncidentBundleFields.appVersion.name, equals('appVersion'));
      expect(ZfaIncidentBundleFields.appVersion.jsonKey, equals('appVersion'));
      expect(ZfaIncidentBundleFields.appVersion.pointer, equals('/appVersion'));
      expect(ZfaIncidentBundleFields.bootId.name, equals('bootId'));
      expect(ZfaIncidentBundleFields.bootId.jsonKey, equals('bootId'));
      expect(ZfaIncidentBundleFields.bootId.pointer, equals('/bootId'));
      expect(ZfaIncidentBundleFields.clockEpoch.name, equals('clockEpoch'));
      expect(ZfaIncidentBundleFields.clockEpoch.jsonKey, equals('clockEpoch'));
      expect(ZfaIncidentBundleFields.clockEpoch.pointer, equals('/clockEpoch'));
      expect(ZfaIncidentBundleFields.connectivity.name, equals('connectivity'));
      expect(
        ZfaIncidentBundleFields.connectivity.jsonKey,
        equals('connectivity'),
      );
      expect(
        ZfaIncidentBundleFields.connectivity.pointer,
        equals('/connectivity'),
      );
      expect(
        ZfaIncidentBundleFields.marketContext.name,
        equals('marketContext'),
      );
      expect(
        ZfaIncidentBundleFields.marketContext.jsonKey,
        equals('marketContext'),
      );
      expect(
        ZfaIncidentBundleFields.marketContext.pointer,
        equals('/marketContext'),
      );
      expect(
        ZfaIncidentBundleFields.storeRevisions.name,
        equals('storeRevisions'),
      );
      expect(
        ZfaIncidentBundleFields.storeRevisions.jsonKey,
        equals('storeRevisions'),
      );
      expect(
        ZfaIncidentBundleFields.storeRevisions.pointer,
        equals('/storeRevisions'),
      );
      expect(ZfaIncidentBundleFields.failure.name, equals('failure'));
      expect(ZfaIncidentBundleFields.failure.jsonKey, equals('failure'));
      expect(ZfaIncidentBundleFields.failure.pointer, equals('/failure'));
      expect(
        ZfaIncidentBundleFields.droppedRecords.name,
        equals('droppedRecords'),
      );
      expect(
        ZfaIncidentBundleFields.droppedRecords.jsonKey,
        equals('droppedRecords'),
      );
      expect(
        ZfaIncidentBundleFields.droppedRecords.pointer,
        equals('/droppedRecords'),
      );
      expect(ZfaIncidentBundleFields.records.name, equals('records'));
      expect(ZfaIncidentBundleFields.records.jsonKey, equals('records'));
      expect(ZfaIncidentBundleFields.records.pointer, equals('/records'));
      expect(ZfaIncidentBundleFields.all.length, 11);
      expect(ZfaIncidentBundleFields.all.first.name, equals('schemaVersion'));
      expect(
        ZfaIncidentBundleFields.all.map((f) => f.name).toSet(),
        equals(<String>{
          'schemaVersion',
          'createdAt',
          'appVersion',
          'bootId',
          'clockEpoch',
          'connectivity',
          'marketContext',
          'storeRevisions',
          'failure',
          'droppedRecords',
          'records',
        }),
      );
    });
    test('seeds deterministic, list-agreeing mock fixtures', () {
      final seededOnce = ZfaIncidentBundleMockData.single(seed: 3);
      expect(seededOnce, equals(ZfaIncidentBundleMockData.single(seed: 3)));
      final seededList = ZfaIncidentBundleMockData.list(count: 4);
      expect(seededList.length, 4);
      expect(
        seededList.elementAt(0),
        equals(ZfaIncidentBundleMockData.single(seed: 0)),
      );
      expect(
        seededList.elementAt(1),
        equals(ZfaIncidentBundleMockData.single(seed: 1)),
      );
      expect(
        seededList.elementAt(2),
        equals(ZfaIncidentBundleMockData.single(seed: 2)),
      );
      expect(
        seededList.elementAt(3),
        equals(ZfaIncidentBundleMockData.single(seed: 3)),
      );
      expect(
        ZfaIncidentBundleMockData.single(seed: 3),
        isNot(equals(ZfaIncidentBundleMockData.single(seed: 9))),
      );
    });
  });
}
