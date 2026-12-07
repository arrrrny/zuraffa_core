// GENERATED CONTRACT TEST - DO NOT MODIFY BY HAND.
// Kills ==, !=, hashCode, copyWith, toWire/fromWire BoundaryErr and resolvePath mutants in the generated part.

import 'package:test/test.dart';
import 'package:zorphy_annotation/zorphy_annotation.dart';
import 'package:zuraffa_core/src/durable/wal/zfa_wal_journal.dart';

void main() {
  group('ZfaWalRecord generated contract', () {
    test('round-trips, compares structurally, and renders every field', () {
      final baseline = ZfaWalRecord.fromTrusted(
        sequence: 100,
        intentName: 'intentName-alpha-1',
        intentDigest: 'intentDigest-alpha-2',
        wirePayload: <String, Object?>{
          'wirePayloadKey-alpha-4': 'wirePayloadValue-alpha-5',
        },
        replaySafe: true,
        status: ZfaWalStatus.pending,
      );
      final clone = ZfaWalRecord.fromTrusted(
        sequence: 100,
        intentName: 'intentName-alpha-1',
        intentDigest: 'intentDigest-alpha-2',
        wirePayload: <String, Object?>{
          'wirePayloadKey-alpha-4': 'wirePayloadValue-alpha-5',
        },
        replaySafe: true,
        status: ZfaWalStatus.pending,
      );
      expect(baseline, equals(clone));
      expect(clone, equals(baseline));
      expect(baseline.hashCode, equals(clone.hashCode));
      expect(baseline, isNot(equals(Object())));
      expect(baseline.copyWith(), equals(baseline));
      final wire = baseline.toWire();
      final decoded = ZfaWalRecord.fromWire(Map<String, Object?>.of(wire));
      expect(decoded.isOk, isTrue);
      expect(decoded.valueOrNull, equals(baseline));
      expect(decoded.getOrThrow().hashCode, equals(baseline.hashCode));
      final trusted = ZfaWalRecord.fromTrusted(
        sequence: 100,
        intentName: 'intentName-alpha-0',
        intentDigest: 'intentDigest-alpha-0',
        wirePayload: <String, Object?>{
          'wirePayloadKey-alpha-1': 'wirePayloadValue-alpha-2',
        },
        replaySafe: true,
        status: ZfaWalStatus.pending,
      );
      expect(trusted, isA<ZfaWalRecord>());
      final rendered = baseline.toString();
      expect(rendered, contains('ZfaWalRecord'));
      expect(rendered, contains('sequence'));
      expect(rendered, contains('intentName'));
      expect(rendered, contains('intentDigest'));
      expect(rendered, contains('wirePayload'));
      expect(rendered, contains('replaySafe'));
      expect(rendered, contains('status'));
    });
    test('resolves every declared JSON pointer', () {
      final lensSequence = ZfaWalRecord.resolvePath('/sequence');
      expect(lensSequence, isNotNull);
      expect(lensSequence!.path, equals('/sequence'));
      final lensIntentName = ZfaWalRecord.resolvePath('/intentName');
      expect(lensIntentName, isNotNull);
      expect(lensIntentName!.path, equals('/intentName'));
      final lensIntentDigest = ZfaWalRecord.resolvePath('/intentDigest');
      expect(lensIntentDigest, isNotNull);
      expect(lensIntentDigest!.path, equals('/intentDigest'));
      final lensWirePayload = ZfaWalRecord.resolvePath('/wirePayload');
      expect(lensWirePayload, isNotNull);
      expect(lensWirePayload!.path, equals('/wirePayload'));
      final lensReplaySafe = ZfaWalRecord.resolvePath('/replaySafe');
      expect(lensReplaySafe, isNotNull);
      expect(lensReplaySafe!.path, equals('/replaySafe'));
      final lensStatus = ZfaWalRecord.resolvePath('/status');
      expect(lensStatus, isNotNull);
      expect(lensStatus!.path, equals('/status'));
    });
    test('isolates every field in ==, hashCode and copyWith', () {
      final baseline = ZfaWalRecord.fromTrusted(
        sequence: 100,
        intentName: 'intentName-alpha-1',
        intentDigest: 'intentDigest-alpha-2',
        wirePayload: <String, Object?>{
          'wirePayloadKey-alpha-4': 'wirePayloadValue-alpha-5',
        },
        replaySafe: true,
        status: ZfaWalStatus.pending,
      );
      final updated0 = baseline.copyWith(sequence: 200);
      expect(updated0.sequence, equals(200));
      expect(updated0, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated0)));
      expect(updated0 != baseline, isTrue);
      expect(baseline != updated0, isTrue);
      expect(updated0.hashCode, isNot(equals(baseline.hashCode)));
      final updated1 = baseline.copyWith(intentName: 'intentName-beta-2');
      expect(updated1.intentName, equals('intentName-beta-2'));
      expect(updated1, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated1)));
      expect(updated1 != baseline, isTrue);
      expect(baseline != updated1, isTrue);
      expect(updated1.hashCode, isNot(equals(baseline.hashCode)));
      final updated2 = baseline.copyWith(intentDigest: 'intentDigest-beta-3');
      expect(updated2.intentDigest, equals('intentDigest-beta-3'));
      expect(updated2, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated2)));
      expect(updated2 != baseline, isTrue);
      expect(baseline != updated2, isTrue);
      expect(updated2.hashCode, isNot(equals(baseline.hashCode)));
      final updated3 = baseline.copyWith(
        wirePayload: <String, Object?>{
          'wirePayloadKey-alpha-4': 'wirePayloadValue-beta-6',
        },
      );
      expect(
        updated3.wirePayload,
        equals(<String, Object?>{
          'wirePayloadKey-alpha-4': 'wirePayloadValue-beta-6',
        }),
      );
      expect(updated3, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated3)));
      expect(updated3 != baseline, isTrue);
      expect(baseline != updated3, isTrue);
      expect(updated3.hashCode, isNot(equals(baseline.hashCode)));
      final updated4 = baseline.copyWith(replaySafe: false);
      expect(updated4.replaySafe, equals(false));
      expect(updated4, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated4)));
      expect(updated4 != baseline, isTrue);
      expect(baseline != updated4, isTrue);
      expect(updated4.hashCode, isNot(equals(baseline.hashCode)));
      final updated5 = baseline.copyWith(status: ZfaWalStatus.committed);
      expect(updated5.status, equals(ZfaWalStatus.committed));
      expect(updated5, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated5)));
      expect(updated5 != baseline, isTrue);
      expect(baseline != updated5, isTrue);
      expect(updated5.hashCode, isNot(equals(baseline.hashCode)));
    });
    test('names the offending pointer on a bad wire field', () {
      final baseline = ZfaWalRecord.fromTrusted(
        sequence: 100,
        intentName: 'intentName-alpha-1',
        intentDigest: 'intentDigest-alpha-2',
        wirePayload: <String, Object?>{
          'wirePayloadKey-alpha-4': 'wirePayloadValue-alpha-5',
        },
        replaySafe: true,
        status: ZfaWalStatus.pending,
      );
      final validWire = baseline.toWire();
      final bad0Wire = Map<String, Object?>.of(validWire);
      bad0Wire['sequence'] = Object();
      final bad0 = ZfaWalRecord.fromWire(bad0Wire);
      expect(bad0.isOk, isFalse);
      expect(bad0, isA<BoundaryErr<ZfaWalRecord>>());
      expect(
        (bad0 as BoundaryErr<ZfaWalRecord>).violations.any(
          (FieldViolation v) =>
              v.path == '/sequence' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad0.getOrThrow(), throwsStateError);
      final bad1Wire = Map<String, Object?>.of(validWire);
      bad1Wire['intentName'] = Object();
      final bad1 = ZfaWalRecord.fromWire(bad1Wire);
      expect(bad1.isOk, isFalse);
      expect(bad1, isA<BoundaryErr<ZfaWalRecord>>());
      expect(
        (bad1 as BoundaryErr<ZfaWalRecord>).violations.any(
          (FieldViolation v) =>
              v.path == '/intentName' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad1.getOrThrow(), throwsStateError);
      final bad2Wire = Map<String, Object?>.of(validWire);
      bad2Wire['intentDigest'] = Object();
      final bad2 = ZfaWalRecord.fromWire(bad2Wire);
      expect(bad2.isOk, isFalse);
      expect(bad2, isA<BoundaryErr<ZfaWalRecord>>());
      expect(
        (bad2 as BoundaryErr<ZfaWalRecord>).violations.any(
          (FieldViolation v) =>
              v.path == '/intentDigest' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad2.getOrThrow(), throwsStateError);
      final bad3Wire = Map<String, Object?>.of(validWire);
      bad3Wire['wirePayload'] = Object();
      final bad3 = ZfaWalRecord.fromWire(bad3Wire);
      expect(bad3.isOk, isFalse);
      expect(bad3, isA<BoundaryErr<ZfaWalRecord>>());
      expect(
        (bad3 as BoundaryErr<ZfaWalRecord>).violations.any(
          (FieldViolation v) =>
              v.path == '/wirePayload' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad3.getOrThrow(), throwsStateError);
      final bad4Wire = Map<String, Object?>.of(validWire);
      bad4Wire['replaySafe'] = Object();
      final bad4 = ZfaWalRecord.fromWire(bad4Wire);
      expect(bad4.isOk, isFalse);
      expect(bad4, isA<BoundaryErr<ZfaWalRecord>>());
      expect(
        (bad4 as BoundaryErr<ZfaWalRecord>).violations.any(
          (FieldViolation v) =>
              v.path == '/replaySafe' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad4.getOrThrow(), throwsStateError);
      final bad5Wire = Map<String, Object?>.of(validWire);
      bad5Wire['status'] = Object();
      final bad5 = ZfaWalRecord.fromWire(bad5Wire);
      expect(bad5.isOk, isFalse);
      expect(bad5, isA<BoundaryErr<ZfaWalRecord>>());
      expect(
        (bad5 as BoundaryErr<ZfaWalRecord>).violations.any(
          (FieldViolation v) =>
              v.path == '/status' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad5.getOrThrow(), throwsStateError);
    });
    test('describes every field with its own wire key and pointer', () {
      expect(ZfaWalRecordFields.sequence.name, equals('sequence'));
      expect(ZfaWalRecordFields.sequence.jsonKey, equals('sequence'));
      expect(ZfaWalRecordFields.sequence.pointer, equals('/sequence'));
      expect(ZfaWalRecordFields.intentName.name, equals('intentName'));
      expect(ZfaWalRecordFields.intentName.jsonKey, equals('intentName'));
      expect(ZfaWalRecordFields.intentName.pointer, equals('/intentName'));
      expect(ZfaWalRecordFields.intentDigest.name, equals('intentDigest'));
      expect(ZfaWalRecordFields.intentDigest.jsonKey, equals('intentDigest'));
      expect(ZfaWalRecordFields.intentDigest.pointer, equals('/intentDigest'));
      expect(ZfaWalRecordFields.wirePayload.name, equals('wirePayload'));
      expect(ZfaWalRecordFields.wirePayload.jsonKey, equals('wirePayload'));
      expect(ZfaWalRecordFields.wirePayload.pointer, equals('/wirePayload'));
      expect(ZfaWalRecordFields.replaySafe.name, equals('replaySafe'));
      expect(ZfaWalRecordFields.replaySafe.jsonKey, equals('replaySafe'));
      expect(ZfaWalRecordFields.replaySafe.pointer, equals('/replaySafe'));
      expect(ZfaWalRecordFields.status.name, equals('status'));
      expect(ZfaWalRecordFields.status.jsonKey, equals('status'));
      expect(ZfaWalRecordFields.status.pointer, equals('/status'));
      expect(ZfaWalRecordFields.all.length, 6);
      expect(ZfaWalRecordFields.all.first.name, equals('sequence'));
      expect(
        ZfaWalRecordFields.all.map((f) => f.name).toSet(),
        equals(<String>{
          'sequence',
          'intentName',
          'intentDigest',
          'wirePayload',
          'replaySafe',
          'status',
        }),
      );
    });
    test('seeds deterministic, list-agreeing mock fixtures', () {
      final seededOnce = ZfaWalRecordMockData.single(seed: 3);
      expect(seededOnce, equals(ZfaWalRecordMockData.single(seed: 3)));
      final seededList = ZfaWalRecordMockData.list(count: 4);
      expect(seededList.length, 4);
      expect(
        seededList.elementAt(0),
        equals(ZfaWalRecordMockData.single(seed: 0)),
      );
      expect(
        seededList.elementAt(1),
        equals(ZfaWalRecordMockData.single(seed: 1)),
      );
      expect(
        seededList.elementAt(2),
        equals(ZfaWalRecordMockData.single(seed: 2)),
      );
      expect(
        seededList.elementAt(3),
        equals(ZfaWalRecordMockData.single(seed: 3)),
      );
      expect(
        ZfaWalRecordMockData.single(seed: 3),
        isNot(equals(ZfaWalRecordMockData.single(seed: 9))),
      );
    });
  });
}
