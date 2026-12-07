// GENERATED CONTRACT TEST - DO NOT MODIFY BY HAND.
// Kills ==, !=, hashCode, copyWith, toWire/fromWire BoundaryErr and resolvePath mutants in the generated part.

import 'package:test/test.dart';
import 'package:zorphy_annotation/zorphy_annotation.dart';
import 'package:zuraffa_core/src/durable/idempotency/zfa_idempotency_store.dart';

void main() {
  group('ZfaIdempotencyRecord generated contract', () {
    test('round-trips, compares structurally, and renders every field', () {
      final baseline = ZfaIdempotencyRecord.fromTrusted(
        requestId: 'requestId-alpha-0',
        ownerId: 'ownerId-alpha-1',
        leaseExpiresAtMillis: 102,
        status: ZfaIdempotencyStatus.inFlight,
        replayPolicy: ZfaReplayPolicy.safe,
      );
      final clone = ZfaIdempotencyRecord.fromTrusted(
        requestId: 'requestId-alpha-0',
        ownerId: 'ownerId-alpha-1',
        leaseExpiresAtMillis: 102,
        status: ZfaIdempotencyStatus.inFlight,
        replayPolicy: ZfaReplayPolicy.safe,
      );
      expect(baseline, equals(clone));
      expect(clone, equals(baseline));
      expect(baseline.hashCode, equals(clone.hashCode));
      expect(baseline, isNot(equals(Object())));
      expect(baseline.copyWith(), equals(baseline));
      final wire = baseline.toWire();
      final decoded = ZfaIdempotencyRecord.fromWire(
        Map<String, Object?>.of(wire),
      );
      expect(decoded.isOk, isTrue);
      expect(decoded.valueOrNull, equals(baseline));
      expect(decoded.getOrThrow().hashCode, equals(baseline.hashCode));
      final trusted = ZfaIdempotencyRecord.fromTrusted(
        requestId: 'requestId-alpha-0',
        ownerId: 'ownerId-alpha-0',
        leaseExpiresAtMillis: 100,
        status: ZfaIdempotencyStatus.inFlight,
        replayPolicy: ZfaReplayPolicy.safe,
      );
      expect(trusted, isA<ZfaIdempotencyRecord>());
      final rendered = baseline.toString();
      expect(rendered, contains('ZfaIdempotencyRecord'));
      expect(rendered, contains('requestId'));
      expect(rendered, contains('ownerId'));
      expect(rendered, contains('leaseExpiresAtMillis'));
      expect(rendered, contains('status'));
      expect(rendered, contains('replayPolicy'));
      expect(rendered, contains('wireOutput'));
      expect(rendered, contains('partialOutput'));
      expect(rendered, contains('completedAtMillis'));
    });
    test('resolves every declared JSON pointer', () {
      final lensRequestId = ZfaIdempotencyRecord.resolvePath('/requestId');
      expect(lensRequestId, isNotNull);
      expect(lensRequestId!.path, equals('/requestId'));
      final lensOwnerId = ZfaIdempotencyRecord.resolvePath('/ownerId');
      expect(lensOwnerId, isNotNull);
      expect(lensOwnerId!.path, equals('/ownerId'));
      final lensLeaseExpiresAtMillis = ZfaIdempotencyRecord.resolvePath(
        '/leaseExpiresAtMillis',
      );
      expect(lensLeaseExpiresAtMillis, isNotNull);
      expect(lensLeaseExpiresAtMillis!.path, equals('/leaseExpiresAtMillis'));
      final lensStatus = ZfaIdempotencyRecord.resolvePath('/status');
      expect(lensStatus, isNotNull);
      expect(lensStatus!.path, equals('/status'));
      final lensReplayPolicy = ZfaIdempotencyRecord.resolvePath(
        '/replayPolicy',
      );
      expect(lensReplayPolicy, isNotNull);
      expect(lensReplayPolicy!.path, equals('/replayPolicy'));
      final lensWireOutput = ZfaIdempotencyRecord.resolvePath('/wireOutput');
      expect(lensWireOutput, isNotNull);
      expect(lensWireOutput!.path, equals('/wireOutput'));
      final lensPartialOutput = ZfaIdempotencyRecord.resolvePath(
        '/partialOutput',
      );
      expect(lensPartialOutput, isNotNull);
      expect(lensPartialOutput!.path, equals('/partialOutput'));
      final lensCompletedAtMillis = ZfaIdempotencyRecord.resolvePath(
        '/completedAtMillis',
      );
      expect(lensCompletedAtMillis, isNotNull);
      expect(lensCompletedAtMillis!.path, equals('/completedAtMillis'));
    });
    test('isolates every field in ==, hashCode and copyWith', () {
      final baseline = ZfaIdempotencyRecord.fromTrusted(
        requestId: 'requestId-alpha-0',
        ownerId: 'ownerId-alpha-1',
        leaseExpiresAtMillis: 102,
        status: ZfaIdempotencyStatus.inFlight,
        replayPolicy: ZfaReplayPolicy.safe,
      );
      final updated0 = baseline.copyWith(requestId: 'requestId-beta-1');
      expect(updated0.requestId, equals('requestId-beta-1'));
      expect(updated0, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated0)));
      expect(updated0 != baseline, isTrue);
      expect(baseline != updated0, isTrue);
      expect(updated0.hashCode, isNot(equals(baseline.hashCode)));
      final updated1 = baseline.copyWith(ownerId: 'ownerId-beta-2');
      expect(updated1.ownerId, equals('ownerId-beta-2'));
      expect(updated1, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated1)));
      expect(updated1 != baseline, isTrue);
      expect(baseline != updated1, isTrue);
      expect(updated1.hashCode, isNot(equals(baseline.hashCode)));
      final updated2 = baseline.copyWith(leaseExpiresAtMillis: 202);
      expect(updated2.leaseExpiresAtMillis, equals(202));
      expect(updated2, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated2)));
      expect(updated2 != baseline, isTrue);
      expect(baseline != updated2, isTrue);
      expect(updated2.hashCode, isNot(equals(baseline.hashCode)));
      final updated3 = baseline.copyWith(
        status: ZfaIdempotencyStatus.committed,
      );
      expect(updated3.status, equals(ZfaIdempotencyStatus.committed));
      expect(updated3, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated3)));
      expect(updated3 != baseline, isTrue);
      expect(baseline != updated3, isTrue);
      expect(updated3.hashCode, isNot(equals(baseline.hashCode)));
      final updated4 = baseline.copyWith(replayPolicy: ZfaReplayPolicy.unsafe);
      expect(updated4.replayPolicy, equals(ZfaReplayPolicy.unsafe));
      expect(updated4, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated4)));
      expect(updated4 != baseline, isTrue);
      expect(baseline != updated4, isTrue);
      expect(updated4.hashCode, isNot(equals(baseline.hashCode)));
      final updated5 = baseline.copyWith(
        wireOutput: <String, Object?>{
          'wireOutputKey-alpha-6': 'wireOutputValue-beta-8',
        },
      );
      expect(
        updated5.wireOutput,
        equals(<String, Object?>{
          'wireOutputKey-alpha-6': 'wireOutputValue-beta-8',
        }),
      );
      expect(updated5, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated5)));
      expect(updated5 != baseline, isTrue);
      expect(baseline != updated5, isTrue);
      expect(updated5.hashCode, isNot(equals(baseline.hashCode)));
      final cleared5 = updated5.copyWith(wireOutput: null);
      expect(cleared5.wireOutput, isNull);
      expect(cleared5 != updated5, isTrue);
      expect(cleared5, isNot(equals(updated5)));
      final updated6 = baseline.copyWith(
        partialOutput: <String, Object?>{
          'partialOutputKey-alpha-7': 'partialOutputValue-beta-9',
        },
      );
      expect(
        updated6.partialOutput,
        equals(<String, Object?>{
          'partialOutputKey-alpha-7': 'partialOutputValue-beta-9',
        }),
      );
      expect(updated6, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated6)));
      expect(updated6 != baseline, isTrue);
      expect(baseline != updated6, isTrue);
      expect(updated6.hashCode, isNot(equals(baseline.hashCode)));
      final cleared6 = updated6.copyWith(partialOutput: null);
      expect(cleared6.partialOutput, isNull);
      expect(cleared6 != updated6, isTrue);
      expect(cleared6, isNot(equals(updated6)));
      final updated7 = baseline.copyWith(completedAtMillis: 207);
      expect(updated7.completedAtMillis, equals(207));
      expect(updated7, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated7)));
      expect(updated7 != baseline, isTrue);
      expect(baseline != updated7, isTrue);
      expect(updated7.hashCode, isNot(equals(baseline.hashCode)));
      final cleared7 = updated7.copyWith(completedAtMillis: null);
      expect(cleared7.completedAtMillis, isNull);
      expect(cleared7 != updated7, isTrue);
      expect(cleared7, isNot(equals(updated7)));
    });
    test('names the offending pointer on a bad wire field', () {
      final baseline = ZfaIdempotencyRecord.fromTrusted(
        requestId: 'requestId-alpha-0',
        ownerId: 'ownerId-alpha-1',
        leaseExpiresAtMillis: 102,
        status: ZfaIdempotencyStatus.inFlight,
        replayPolicy: ZfaReplayPolicy.safe,
      );
      final validWire = baseline.toWire();
      final bad0Wire = Map<String, Object?>.of(validWire);
      bad0Wire['requestId'] = Object();
      final bad0 = ZfaIdempotencyRecord.fromWire(bad0Wire);
      expect(bad0.isOk, isFalse);
      expect(bad0, isA<BoundaryErr<ZfaIdempotencyRecord>>());
      expect(
        (bad0 as BoundaryErr<ZfaIdempotencyRecord>).violations.any(
          (FieldViolation v) =>
              v.path == '/requestId' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad0.getOrThrow(), throwsStateError);
      final bad1Wire = Map<String, Object?>.of(validWire);
      bad1Wire['ownerId'] = Object();
      final bad1 = ZfaIdempotencyRecord.fromWire(bad1Wire);
      expect(bad1.isOk, isFalse);
      expect(bad1, isA<BoundaryErr<ZfaIdempotencyRecord>>());
      expect(
        (bad1 as BoundaryErr<ZfaIdempotencyRecord>).violations.any(
          (FieldViolation v) =>
              v.path == '/ownerId' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad1.getOrThrow(), throwsStateError);
      final bad2Wire = Map<String, Object?>.of(validWire);
      bad2Wire['leaseExpiresAtMillis'] = Object();
      final bad2 = ZfaIdempotencyRecord.fromWire(bad2Wire);
      expect(bad2.isOk, isFalse);
      expect(bad2, isA<BoundaryErr<ZfaIdempotencyRecord>>());
      expect(
        (bad2 as BoundaryErr<ZfaIdempotencyRecord>).violations.any(
          (FieldViolation v) =>
              v.path == '/leaseExpiresAtMillis' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad2.getOrThrow(), throwsStateError);
      final bad3Wire = Map<String, Object?>.of(validWire);
      bad3Wire['status'] = Object();
      final bad3 = ZfaIdempotencyRecord.fromWire(bad3Wire);
      expect(bad3.isOk, isFalse);
      expect(bad3, isA<BoundaryErr<ZfaIdempotencyRecord>>());
      expect(
        (bad3 as BoundaryErr<ZfaIdempotencyRecord>).violations.any(
          (FieldViolation v) =>
              v.path == '/status' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad3.getOrThrow(), throwsStateError);
      final bad4Wire = Map<String, Object?>.of(validWire);
      bad4Wire['replayPolicy'] = Object();
      final bad4 = ZfaIdempotencyRecord.fromWire(bad4Wire);
      expect(bad4.isOk, isFalse);
      expect(bad4, isA<BoundaryErr<ZfaIdempotencyRecord>>());
      expect(
        (bad4 as BoundaryErr<ZfaIdempotencyRecord>).violations.any(
          (FieldViolation v) =>
              v.path == '/replayPolicy' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad4.getOrThrow(), throwsStateError);
      final bad5Wire = Map<String, Object?>.of(validWire);
      bad5Wire['wireOutput'] = Object();
      final bad5 = ZfaIdempotencyRecord.fromWire(bad5Wire);
      expect(bad5.isOk, isFalse);
      expect(bad5, isA<BoundaryErr<ZfaIdempotencyRecord>>());
      expect(
        (bad5 as BoundaryErr<ZfaIdempotencyRecord>).violations.any(
          (FieldViolation v) =>
              v.path == '/wireOutput' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad5.getOrThrow(), throwsStateError);
      final omittedNullable_5Wire = Map<String, Object?>.of(validWire);
      omittedNullable_5Wire.remove('wireOutput');
      final omittedNullable_5 = ZfaIdempotencyRecord.fromWire(
        omittedNullable_5Wire,
      );
      expect(omittedNullable_5.isOk, isTrue);
      expect(omittedNullable_5.valueOrNull?.wireOutput, isNull);
      final nullNullable_5Wire = Map<String, Object?>.of(validWire);
      nullNullable_5Wire['wireOutput'] = null;
      final nullNullable_5 = ZfaIdempotencyRecord.fromWire(nullNullable_5Wire);
      expect(nullNullable_5.isOk, isTrue);
      expect(nullNullable_5.valueOrNull?.wireOutput, isNull);
      final bad6Wire = Map<String, Object?>.of(validWire);
      bad6Wire['partialOutput'] = Object();
      final bad6 = ZfaIdempotencyRecord.fromWire(bad6Wire);
      expect(bad6.isOk, isFalse);
      expect(bad6, isA<BoundaryErr<ZfaIdempotencyRecord>>());
      expect(
        (bad6 as BoundaryErr<ZfaIdempotencyRecord>).violations.any(
          (FieldViolation v) =>
              v.path == '/partialOutput' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad6.getOrThrow(), throwsStateError);
      final omittedNullable_6Wire = Map<String, Object?>.of(validWire);
      omittedNullable_6Wire.remove('partialOutput');
      final omittedNullable_6 = ZfaIdempotencyRecord.fromWire(
        omittedNullable_6Wire,
      );
      expect(omittedNullable_6.isOk, isTrue);
      expect(omittedNullable_6.valueOrNull?.partialOutput, isNull);
      final nullNullable_6Wire = Map<String, Object?>.of(validWire);
      nullNullable_6Wire['partialOutput'] = null;
      final nullNullable_6 = ZfaIdempotencyRecord.fromWire(nullNullable_6Wire);
      expect(nullNullable_6.isOk, isTrue);
      expect(nullNullable_6.valueOrNull?.partialOutput, isNull);
      final bad7Wire = Map<String, Object?>.of(validWire);
      bad7Wire['completedAtMillis'] = Object();
      final bad7 = ZfaIdempotencyRecord.fromWire(bad7Wire);
      expect(bad7.isOk, isFalse);
      expect(bad7, isA<BoundaryErr<ZfaIdempotencyRecord>>());
      expect(
        (bad7 as BoundaryErr<ZfaIdempotencyRecord>).violations.any(
          (FieldViolation v) =>
              v.path == '/completedAtMillis' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad7.getOrThrow(), throwsStateError);
      final omittedNullable_7Wire = Map<String, Object?>.of(validWire);
      omittedNullable_7Wire.remove('completedAtMillis');
      final omittedNullable_7 = ZfaIdempotencyRecord.fromWire(
        omittedNullable_7Wire,
      );
      expect(omittedNullable_7.isOk, isTrue);
      expect(omittedNullable_7.valueOrNull?.completedAtMillis, isNull);
      final nullNullable_7Wire = Map<String, Object?>.of(validWire);
      nullNullable_7Wire['completedAtMillis'] = null;
      final nullNullable_7 = ZfaIdempotencyRecord.fromWire(nullNullable_7Wire);
      expect(nullNullable_7.isOk, isTrue);
      expect(nullNullable_7.valueOrNull?.completedAtMillis, isNull);
    });
    test('describes every field with its own wire key and pointer', () {
      expect(ZfaIdempotencyRecordFields.requestId.name, equals('requestId'));
      expect(ZfaIdempotencyRecordFields.requestId.jsonKey, equals('requestId'));
      expect(
        ZfaIdempotencyRecordFields.requestId.pointer,
        equals('/requestId'),
      );
      expect(ZfaIdempotencyRecordFields.ownerId.name, equals('ownerId'));
      expect(ZfaIdempotencyRecordFields.ownerId.jsonKey, equals('ownerId'));
      expect(ZfaIdempotencyRecordFields.ownerId.pointer, equals('/ownerId'));
      expect(
        ZfaIdempotencyRecordFields.leaseExpiresAtMillis.name,
        equals('leaseExpiresAtMillis'),
      );
      expect(
        ZfaIdempotencyRecordFields.leaseExpiresAtMillis.jsonKey,
        equals('leaseExpiresAtMillis'),
      );
      expect(
        ZfaIdempotencyRecordFields.leaseExpiresAtMillis.pointer,
        equals('/leaseExpiresAtMillis'),
      );
      expect(ZfaIdempotencyRecordFields.status.name, equals('status'));
      expect(ZfaIdempotencyRecordFields.status.jsonKey, equals('status'));
      expect(ZfaIdempotencyRecordFields.status.pointer, equals('/status'));
      expect(
        ZfaIdempotencyRecordFields.replayPolicy.name,
        equals('replayPolicy'),
      );
      expect(
        ZfaIdempotencyRecordFields.replayPolicy.jsonKey,
        equals('replayPolicy'),
      );
      expect(
        ZfaIdempotencyRecordFields.replayPolicy.pointer,
        equals('/replayPolicy'),
      );
      expect(ZfaIdempotencyRecordFields.wireOutput.name, equals('wireOutput'));
      expect(
        ZfaIdempotencyRecordFields.wireOutput.jsonKey,
        equals('wireOutput'),
      );
      expect(
        ZfaIdempotencyRecordFields.wireOutput.pointer,
        equals('/wireOutput'),
      );
      expect(
        ZfaIdempotencyRecordFields.partialOutput.name,
        equals('partialOutput'),
      );
      expect(
        ZfaIdempotencyRecordFields.partialOutput.jsonKey,
        equals('partialOutput'),
      );
      expect(
        ZfaIdempotencyRecordFields.partialOutput.pointer,
        equals('/partialOutput'),
      );
      expect(
        ZfaIdempotencyRecordFields.completedAtMillis.name,
        equals('completedAtMillis'),
      );
      expect(
        ZfaIdempotencyRecordFields.completedAtMillis.jsonKey,
        equals('completedAtMillis'),
      );
      expect(
        ZfaIdempotencyRecordFields.completedAtMillis.pointer,
        equals('/completedAtMillis'),
      );
      expect(ZfaIdempotencyRecordFields.all.length, 8);
      expect(ZfaIdempotencyRecordFields.all.first.name, equals('requestId'));
      expect(
        ZfaIdempotencyRecordFields.all.map((f) => f.name).toSet(),
        equals(<String>{
          'requestId',
          'ownerId',
          'leaseExpiresAtMillis',
          'status',
          'replayPolicy',
          'wireOutput',
          'partialOutput',
          'completedAtMillis',
        }),
      );
    });
    test('seeds deterministic, list-agreeing mock fixtures', () {
      final seededOnce = ZfaIdempotencyRecordMockData.single(seed: 3);
      expect(seededOnce, equals(ZfaIdempotencyRecordMockData.single(seed: 3)));
      final seededList = ZfaIdempotencyRecordMockData.list(count: 4);
      expect(seededList.length, 4);
      expect(
        seededList.elementAt(0),
        equals(ZfaIdempotencyRecordMockData.single(seed: 0)),
      );
      expect(
        seededList.elementAt(1),
        equals(ZfaIdempotencyRecordMockData.single(seed: 1)),
      );
      expect(
        seededList.elementAt(2),
        equals(ZfaIdempotencyRecordMockData.single(seed: 2)),
      );
      expect(
        seededList.elementAt(3),
        equals(ZfaIdempotencyRecordMockData.single(seed: 3)),
      );
      expect(
        ZfaIdempotencyRecordMockData.single(seed: 3),
        isNot(equals(ZfaIdempotencyRecordMockData.single(seed: 9))),
      );
    });
  });
}
