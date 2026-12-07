// GENERATED CONTRACT TEST - DO NOT MODIFY BY HAND.
// Kills ==, !=, hashCode, copyWith, toWire/fromWire BoundaryErr and resolvePath mutants in the generated part.

import 'package:test/test.dart';
import 'package:zorphy_annotation/zorphy_annotation.dart';
import 'package:zuraffa_core/src/durable/sync/zfa_sync_outbox.dart';

void main() {
  group('ZfaOutboxEntry generated contract', () {
    test('round-trips, compares structurally, and renders every field', () {
      final baseline = ZfaOutboxEntry.fromTrusted(
        entryId: 'entryId-alpha-0',
        entityType: 'entityType-alpha-1',
        entityKeyWire: <String, Object?>{
          'entityKeyWireKey-alpha-3': 'entityKeyWireValue-alpha-4',
        },
        requestId: 'requestId-alpha-3',
        patchWire: <String, Object?>{
          'patchWireKey-alpha-5': 'patchWireValue-alpha-6',
        },
        createdAtMillis: 105,
        attemptCount: 106,
      );
      final clone = ZfaOutboxEntry.fromTrusted(
        entryId: 'entryId-alpha-0',
        entityType: 'entityType-alpha-1',
        entityKeyWire: <String, Object?>{
          'entityKeyWireKey-alpha-3': 'entityKeyWireValue-alpha-4',
        },
        requestId: 'requestId-alpha-3',
        patchWire: <String, Object?>{
          'patchWireKey-alpha-5': 'patchWireValue-alpha-6',
        },
        createdAtMillis: 105,
        attemptCount: 106,
      );
      expect(baseline, equals(clone));
      expect(clone, equals(baseline));
      expect(baseline.hashCode, equals(clone.hashCode));
      expect(baseline, isNot(equals(Object())));
      expect(baseline.copyWith(), equals(baseline));
      final wire = baseline.toWire();
      final decoded = ZfaOutboxEntry.fromWire(Map<String, Object?>.of(wire));
      expect(decoded.isOk, isTrue);
      expect(decoded.valueOrNull, equals(baseline));
      expect(decoded.getOrThrow().hashCode, equals(baseline.hashCode));
      final trusted = ZfaOutboxEntry.fromTrusted(
        entryId: 'entryId-alpha-0',
        entityType: 'entityType-alpha-0',
        entityKeyWire: <String, Object?>{
          'entityKeyWireKey-alpha-1': 'entityKeyWireValue-alpha-2',
        },
        requestId: 'requestId-alpha-0',
        patchWire: <String, Object?>{
          'patchWireKey-alpha-1': 'patchWireValue-alpha-2',
        },
        createdAtMillis: 100,
        attemptCount: 100,
      );
      expect(trusted, isA<ZfaOutboxEntry>());
      final rendered = baseline.toString();
      expect(rendered, contains('ZfaOutboxEntry'));
      expect(rendered, contains('entryId'));
      expect(rendered, contains('entityType'));
      expect(rendered, contains('entityKeyWire'));
      expect(rendered, contains('requestId'));
      expect(rendered, contains('patchWire'));
      expect(rendered, contains('createdAtMillis'));
      expect(rendered, contains('attemptCount'));
      expect(rendered, contains('nextRetryAtMillis'));
      expect(rendered, contains('lastError'));
    });
    test('resolves every declared JSON pointer', () {
      final lensEntryId = ZfaOutboxEntry.resolvePath('/entryId');
      expect(lensEntryId, isNotNull);
      expect(lensEntryId!.path, equals('/entryId'));
      final lensEntityType = ZfaOutboxEntry.resolvePath('/entityType');
      expect(lensEntityType, isNotNull);
      expect(lensEntityType!.path, equals('/entityType'));
      final lensEntityKeyWire = ZfaOutboxEntry.resolvePath('/entityKeyWire');
      expect(lensEntityKeyWire, isNotNull);
      expect(lensEntityKeyWire!.path, equals('/entityKeyWire'));
      final lensRequestId = ZfaOutboxEntry.resolvePath('/requestId');
      expect(lensRequestId, isNotNull);
      expect(lensRequestId!.path, equals('/requestId'));
      final lensPatchWire = ZfaOutboxEntry.resolvePath('/patchWire');
      expect(lensPatchWire, isNotNull);
      expect(lensPatchWire!.path, equals('/patchWire'));
      final lensCreatedAtMillis = ZfaOutboxEntry.resolvePath(
        '/createdAtMillis',
      );
      expect(lensCreatedAtMillis, isNotNull);
      expect(lensCreatedAtMillis!.path, equals('/createdAtMillis'));
      final lensAttemptCount = ZfaOutboxEntry.resolvePath('/attemptCount');
      expect(lensAttemptCount, isNotNull);
      expect(lensAttemptCount!.path, equals('/attemptCount'));
      final lensNextRetryAtMillis = ZfaOutboxEntry.resolvePath(
        '/nextRetryAtMillis',
      );
      expect(lensNextRetryAtMillis, isNotNull);
      expect(lensNextRetryAtMillis!.path, equals('/nextRetryAtMillis'));
      final lensLastError = ZfaOutboxEntry.resolvePath('/lastError');
      expect(lensLastError, isNotNull);
      expect(lensLastError!.path, equals('/lastError'));
    });
    test('isolates every field in ==, hashCode and copyWith', () {
      final baseline = ZfaOutboxEntry.fromTrusted(
        entryId: 'entryId-alpha-0',
        entityType: 'entityType-alpha-1',
        entityKeyWire: <String, Object?>{
          'entityKeyWireKey-alpha-3': 'entityKeyWireValue-alpha-4',
        },
        requestId: 'requestId-alpha-3',
        patchWire: <String, Object?>{
          'patchWireKey-alpha-5': 'patchWireValue-alpha-6',
        },
        createdAtMillis: 105,
        attemptCount: 106,
      );
      final updated0 = baseline.copyWith(entryId: 'entryId-beta-1');
      expect(updated0.entryId, equals('entryId-beta-1'));
      expect(updated0, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated0)));
      expect(updated0 != baseline, isTrue);
      expect(baseline != updated0, isTrue);
      expect(updated0.hashCode, isNot(equals(baseline.hashCode)));
      final updated1 = baseline.copyWith(entityType: 'entityType-beta-2');
      expect(updated1.entityType, equals('entityType-beta-2'));
      expect(updated1, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated1)));
      expect(updated1 != baseline, isTrue);
      expect(baseline != updated1, isTrue);
      expect(updated1.hashCode, isNot(equals(baseline.hashCode)));
      final updated2 = baseline.copyWith(
        entityKeyWire: <String, Object?>{
          'entityKeyWireKey-alpha-3': 'entityKeyWireValue-beta-5',
        },
      );
      expect(
        updated2.entityKeyWire,
        equals(<String, Object?>{
          'entityKeyWireKey-alpha-3': 'entityKeyWireValue-beta-5',
        }),
      );
      expect(updated2, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated2)));
      expect(updated2 != baseline, isTrue);
      expect(baseline != updated2, isTrue);
      expect(updated2.hashCode, isNot(equals(baseline.hashCode)));
      final updated3 = baseline.copyWith(requestId: 'requestId-beta-4');
      expect(updated3.requestId, equals('requestId-beta-4'));
      expect(updated3, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated3)));
      expect(updated3 != baseline, isTrue);
      expect(baseline != updated3, isTrue);
      expect(updated3.hashCode, isNot(equals(baseline.hashCode)));
      final updated4 = baseline.copyWith(
        patchWire: <String, Object?>{
          'patchWireKey-alpha-5': 'patchWireValue-beta-7',
        },
      );
      expect(
        updated4.patchWire,
        equals(<String, Object?>{
          'patchWireKey-alpha-5': 'patchWireValue-beta-7',
        }),
      );
      expect(updated4, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated4)));
      expect(updated4 != baseline, isTrue);
      expect(baseline != updated4, isTrue);
      expect(updated4.hashCode, isNot(equals(baseline.hashCode)));
      final updated5 = baseline.copyWith(createdAtMillis: 205);
      expect(updated5.createdAtMillis, equals(205));
      expect(updated5, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated5)));
      expect(updated5 != baseline, isTrue);
      expect(baseline != updated5, isTrue);
      expect(updated5.hashCode, isNot(equals(baseline.hashCode)));
      final updated6 = baseline.copyWith(attemptCount: 206);
      expect(updated6.attemptCount, equals(206));
      expect(updated6, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated6)));
      expect(updated6 != baseline, isTrue);
      expect(baseline != updated6, isTrue);
      expect(updated6.hashCode, isNot(equals(baseline.hashCode)));
      final updated7 = baseline.copyWith(nextRetryAtMillis: 207);
      expect(updated7.nextRetryAtMillis, equals(207));
      expect(updated7, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated7)));
      expect(updated7 != baseline, isTrue);
      expect(baseline != updated7, isTrue);
      expect(updated7.hashCode, isNot(equals(baseline.hashCode)));
      final cleared7 = updated7.copyWith(nextRetryAtMillis: null);
      expect(cleared7.nextRetryAtMillis, isNull);
      expect(cleared7 != updated7, isTrue);
      expect(cleared7, isNot(equals(updated7)));
      final updated8 = baseline.copyWith(lastError: 'lastError-beta-9');
      expect(updated8.lastError, equals('lastError-beta-9'));
      expect(updated8, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated8)));
      expect(updated8 != baseline, isTrue);
      expect(baseline != updated8, isTrue);
      expect(updated8.hashCode, isNot(equals(baseline.hashCode)));
      final cleared8 = updated8.copyWith(lastError: null);
      expect(cleared8.lastError, isNull);
      expect(cleared8 != updated8, isTrue);
      expect(cleared8, isNot(equals(updated8)));
    });
    test('names the offending pointer on a bad wire field', () {
      final baseline = ZfaOutboxEntry.fromTrusted(
        entryId: 'entryId-alpha-0',
        entityType: 'entityType-alpha-1',
        entityKeyWire: <String, Object?>{
          'entityKeyWireKey-alpha-3': 'entityKeyWireValue-alpha-4',
        },
        requestId: 'requestId-alpha-3',
        patchWire: <String, Object?>{
          'patchWireKey-alpha-5': 'patchWireValue-alpha-6',
        },
        createdAtMillis: 105,
        attemptCount: 106,
      );
      final validWire = baseline.toWire();
      final bad0Wire = Map<String, Object?>.of(validWire);
      bad0Wire['entryId'] = Object();
      final bad0 = ZfaOutboxEntry.fromWire(bad0Wire);
      expect(bad0.isOk, isFalse);
      expect(bad0, isA<BoundaryErr<ZfaOutboxEntry>>());
      expect(
        (bad0 as BoundaryErr<ZfaOutboxEntry>).violations.any(
          (FieldViolation v) =>
              v.path == '/entryId' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad0.getOrThrow(), throwsStateError);
      final bad1Wire = Map<String, Object?>.of(validWire);
      bad1Wire['entityType'] = Object();
      final bad1 = ZfaOutboxEntry.fromWire(bad1Wire);
      expect(bad1.isOk, isFalse);
      expect(bad1, isA<BoundaryErr<ZfaOutboxEntry>>());
      expect(
        (bad1 as BoundaryErr<ZfaOutboxEntry>).violations.any(
          (FieldViolation v) =>
              v.path == '/entityType' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad1.getOrThrow(), throwsStateError);
      final bad2Wire = Map<String, Object?>.of(validWire);
      bad2Wire['entityKeyWire'] = Object();
      final bad2 = ZfaOutboxEntry.fromWire(bad2Wire);
      expect(bad2.isOk, isFalse);
      expect(bad2, isA<BoundaryErr<ZfaOutboxEntry>>());
      expect(
        (bad2 as BoundaryErr<ZfaOutboxEntry>).violations.any(
          (FieldViolation v) =>
              v.path == '/entityKeyWire' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad2.getOrThrow(), throwsStateError);
      final bad3Wire = Map<String, Object?>.of(validWire);
      bad3Wire['requestId'] = Object();
      final bad3 = ZfaOutboxEntry.fromWire(bad3Wire);
      expect(bad3.isOk, isFalse);
      expect(bad3, isA<BoundaryErr<ZfaOutboxEntry>>());
      expect(
        (bad3 as BoundaryErr<ZfaOutboxEntry>).violations.any(
          (FieldViolation v) =>
              v.path == '/requestId' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad3.getOrThrow(), throwsStateError);
      final bad4Wire = Map<String, Object?>.of(validWire);
      bad4Wire['patchWire'] = Object();
      final bad4 = ZfaOutboxEntry.fromWire(bad4Wire);
      expect(bad4.isOk, isFalse);
      expect(bad4, isA<BoundaryErr<ZfaOutboxEntry>>());
      expect(
        (bad4 as BoundaryErr<ZfaOutboxEntry>).violations.any(
          (FieldViolation v) =>
              v.path == '/patchWire' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad4.getOrThrow(), throwsStateError);
      final bad5Wire = Map<String, Object?>.of(validWire);
      bad5Wire['createdAtMillis'] = Object();
      final bad5 = ZfaOutboxEntry.fromWire(bad5Wire);
      expect(bad5.isOk, isFalse);
      expect(bad5, isA<BoundaryErr<ZfaOutboxEntry>>());
      expect(
        (bad5 as BoundaryErr<ZfaOutboxEntry>).violations.any(
          (FieldViolation v) =>
              v.path == '/createdAtMillis' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad5.getOrThrow(), throwsStateError);
      final bad6Wire = Map<String, Object?>.of(validWire);
      bad6Wire['attemptCount'] = Object();
      final bad6 = ZfaOutboxEntry.fromWire(bad6Wire);
      expect(bad6.isOk, isFalse);
      expect(bad6, isA<BoundaryErr<ZfaOutboxEntry>>());
      expect(
        (bad6 as BoundaryErr<ZfaOutboxEntry>).violations.any(
          (FieldViolation v) =>
              v.path == '/attemptCount' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad6.getOrThrow(), throwsStateError);
      final bad7Wire = Map<String, Object?>.of(validWire);
      bad7Wire['nextRetryAtMillis'] = Object();
      final bad7 = ZfaOutboxEntry.fromWire(bad7Wire);
      expect(bad7.isOk, isFalse);
      expect(bad7, isA<BoundaryErr<ZfaOutboxEntry>>());
      expect(
        (bad7 as BoundaryErr<ZfaOutboxEntry>).violations.any(
          (FieldViolation v) =>
              v.path == '/nextRetryAtMillis' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad7.getOrThrow(), throwsStateError);
      final omittedNullable_7Wire = Map<String, Object?>.of(validWire);
      omittedNullable_7Wire.remove('nextRetryAtMillis');
      final omittedNullable_7 = ZfaOutboxEntry.fromWire(omittedNullable_7Wire);
      expect(omittedNullable_7.isOk, isTrue);
      expect(omittedNullable_7.valueOrNull?.nextRetryAtMillis, isNull);
      final nullNullable_7Wire = Map<String, Object?>.of(validWire);
      nullNullable_7Wire['nextRetryAtMillis'] = null;
      final nullNullable_7 = ZfaOutboxEntry.fromWire(nullNullable_7Wire);
      expect(nullNullable_7.isOk, isTrue);
      expect(nullNullable_7.valueOrNull?.nextRetryAtMillis, isNull);
      final bad8Wire = Map<String, Object?>.of(validWire);
      bad8Wire['lastError'] = Object();
      final bad8 = ZfaOutboxEntry.fromWire(bad8Wire);
      expect(bad8.isOk, isFalse);
      expect(bad8, isA<BoundaryErr<ZfaOutboxEntry>>());
      expect(
        (bad8 as BoundaryErr<ZfaOutboxEntry>).violations.any(
          (FieldViolation v) =>
              v.path == '/lastError' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad8.getOrThrow(), throwsStateError);
      final omittedNullable_8Wire = Map<String, Object?>.of(validWire);
      omittedNullable_8Wire.remove('lastError');
      final omittedNullable_8 = ZfaOutboxEntry.fromWire(omittedNullable_8Wire);
      expect(omittedNullable_8.isOk, isTrue);
      expect(omittedNullable_8.valueOrNull?.lastError, isNull);
      final nullNullable_8Wire = Map<String, Object?>.of(validWire);
      nullNullable_8Wire['lastError'] = null;
      final nullNullable_8 = ZfaOutboxEntry.fromWire(nullNullable_8Wire);
      expect(nullNullable_8.isOk, isTrue);
      expect(nullNullable_8.valueOrNull?.lastError, isNull);
    });
    test('describes every field with its own wire key and pointer', () {
      expect(ZfaOutboxEntryFields.entryId.name, equals('entryId'));
      expect(ZfaOutboxEntryFields.entryId.jsonKey, equals('entryId'));
      expect(ZfaOutboxEntryFields.entryId.pointer, equals('/entryId'));
      expect(ZfaOutboxEntryFields.entityType.name, equals('entityType'));
      expect(ZfaOutboxEntryFields.entityType.jsonKey, equals('entityType'));
      expect(ZfaOutboxEntryFields.entityType.pointer, equals('/entityType'));
      expect(ZfaOutboxEntryFields.entityKeyWire.name, equals('entityKeyWire'));
      expect(
        ZfaOutboxEntryFields.entityKeyWire.jsonKey,
        equals('entityKeyWire'),
      );
      expect(
        ZfaOutboxEntryFields.entityKeyWire.pointer,
        equals('/entityKeyWire'),
      );
      expect(ZfaOutboxEntryFields.requestId.name, equals('requestId'));
      expect(ZfaOutboxEntryFields.requestId.jsonKey, equals('requestId'));
      expect(ZfaOutboxEntryFields.requestId.pointer, equals('/requestId'));
      expect(ZfaOutboxEntryFields.patchWire.name, equals('patchWire'));
      expect(ZfaOutboxEntryFields.patchWire.jsonKey, equals('patchWire'));
      expect(ZfaOutboxEntryFields.patchWire.pointer, equals('/patchWire'));
      expect(
        ZfaOutboxEntryFields.createdAtMillis.name,
        equals('createdAtMillis'),
      );
      expect(
        ZfaOutboxEntryFields.createdAtMillis.jsonKey,
        equals('createdAtMillis'),
      );
      expect(
        ZfaOutboxEntryFields.createdAtMillis.pointer,
        equals('/createdAtMillis'),
      );
      expect(ZfaOutboxEntryFields.attemptCount.name, equals('attemptCount'));
      expect(ZfaOutboxEntryFields.attemptCount.jsonKey, equals('attemptCount'));
      expect(
        ZfaOutboxEntryFields.attemptCount.pointer,
        equals('/attemptCount'),
      );
      expect(
        ZfaOutboxEntryFields.nextRetryAtMillis.name,
        equals('nextRetryAtMillis'),
      );
      expect(
        ZfaOutboxEntryFields.nextRetryAtMillis.jsonKey,
        equals('nextRetryAtMillis'),
      );
      expect(
        ZfaOutboxEntryFields.nextRetryAtMillis.pointer,
        equals('/nextRetryAtMillis'),
      );
      expect(ZfaOutboxEntryFields.lastError.name, equals('lastError'));
      expect(ZfaOutboxEntryFields.lastError.jsonKey, equals('lastError'));
      expect(ZfaOutboxEntryFields.lastError.pointer, equals('/lastError'));
      expect(ZfaOutboxEntryFields.all.length, 9);
      expect(ZfaOutboxEntryFields.all.first.name, equals('entryId'));
      expect(
        ZfaOutboxEntryFields.all.map((f) => f.name).toSet(),
        equals(<String>{
          'entryId',
          'entityType',
          'entityKeyWire',
          'requestId',
          'patchWire',
          'createdAtMillis',
          'attemptCount',
          'nextRetryAtMillis',
          'lastError',
        }),
      );
    });
    test('seeds deterministic, list-agreeing mock fixtures', () {
      final seededOnce = ZfaOutboxEntryMockData.single(seed: 3);
      expect(seededOnce, equals(ZfaOutboxEntryMockData.single(seed: 3)));
      final seededList = ZfaOutboxEntryMockData.list(count: 4);
      expect(seededList.length, 4);
      expect(
        seededList.elementAt(0),
        equals(ZfaOutboxEntryMockData.single(seed: 0)),
      );
      expect(
        seededList.elementAt(1),
        equals(ZfaOutboxEntryMockData.single(seed: 1)),
      );
      expect(
        seededList.elementAt(2),
        equals(ZfaOutboxEntryMockData.single(seed: 2)),
      );
      expect(
        seededList.elementAt(3),
        equals(ZfaOutboxEntryMockData.single(seed: 3)),
      );
      expect(
        ZfaOutboxEntryMockData.single(seed: 3),
        isNot(equals(ZfaOutboxEntryMockData.single(seed: 9))),
      );
    });
  });
}
