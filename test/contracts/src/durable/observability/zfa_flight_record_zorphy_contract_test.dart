// GENERATED CONTRACT TEST - DO NOT MODIFY BY HAND.
// Kills ==, !=, hashCode, copyWith, toWire/fromWire BoundaryErr and resolvePath mutants in the generated part.

import 'package:test/test.dart';
import 'package:zorphy_annotation/zorphy_annotation.dart';
import 'package:zuraffa_core/src/durable/observability/zfa_flight_record.dart';

void main() {
  group('ZfaFlightRecord generated contract', () {
    test('round-trips, compares structurally, and renders every field', () {
      final baseline = ZfaFlightRecord.fromTrusted(
        sequence: 100,
        kind: ZfaFlightRecordKind.intent,
        timestamp: DateTime.utc(2026, 1, 3),
        traceId: 'traceId-alpha-3',
        name: 'name-alpha-5',
        data: <String, Object?>{'dataKey-alpha-7': 'dataValue-alpha-8'},
      );
      final clone = ZfaFlightRecord.fromTrusted(
        sequence: 100,
        kind: ZfaFlightRecordKind.intent,
        timestamp: DateTime.utc(2026, 1, 3),
        traceId: 'traceId-alpha-3',
        name: 'name-alpha-5',
        data: <String, Object?>{'dataKey-alpha-7': 'dataValue-alpha-8'},
      );
      expect(baseline, equals(clone));
      expect(clone, equals(baseline));
      expect(baseline.hashCode, equals(clone.hashCode));
      expect(baseline, isNot(equals(Object())));
      expect(baseline.copyWith(), equals(baseline));
      final wire = baseline.toWire();
      final decoded = ZfaFlightRecord.fromWire(Map<String, Object?>.of(wire));
      expect(decoded.isOk, isTrue);
      expect(decoded.valueOrNull, equals(baseline));
      expect(decoded.getOrThrow().hashCode, equals(baseline.hashCode));
      final trusted = ZfaFlightRecord.fromTrusted(
        sequence: 100,
        kind: ZfaFlightRecordKind.intent,
        timestamp: DateTime.utc(2026, 1, 1),
        traceId: 'traceId-alpha-0',
        name: 'name-alpha-0',
        data: <String, Object?>{'dataKey-alpha-1': 'dataValue-alpha-2'},
      );
      expect(trusted, isA<ZfaFlightRecord>());
      final rendered = baseline.toString();
      expect(rendered, contains('ZfaFlightRecord'));
      expect(rendered, contains('sequence'));
      expect(rendered, contains('kind'));
      expect(rendered, contains('timestamp'));
      expect(rendered, contains('traceId'));
      expect(rendered, contains('spanId'));
      expect(rendered, contains('name'));
      expect(rendered, contains('data'));
    });
    test('resolves every declared JSON pointer', () {
      final lensSequence = ZfaFlightRecord.resolvePath('/sequence');
      expect(lensSequence, isNotNull);
      expect(lensSequence!.path, equals('/sequence'));
      final lensKind = ZfaFlightRecord.resolvePath('/kind');
      expect(lensKind, isNotNull);
      expect(lensKind!.path, equals('/kind'));
      final lensTimestamp = ZfaFlightRecord.resolvePath('/timestamp');
      expect(lensTimestamp, isNotNull);
      expect(lensTimestamp!.path, equals('/timestamp'));
      final lensTraceId = ZfaFlightRecord.resolvePath('/traceId');
      expect(lensTraceId, isNotNull);
      expect(lensTraceId!.path, equals('/traceId'));
      final lensSpanId = ZfaFlightRecord.resolvePath('/spanId');
      expect(lensSpanId, isNotNull);
      expect(lensSpanId!.path, equals('/spanId'));
      final lensName = ZfaFlightRecord.resolvePath('/name');
      expect(lensName, isNotNull);
      expect(lensName!.path, equals('/name'));
      final lensData = ZfaFlightRecord.resolvePath('/data');
      expect(lensData, isNotNull);
      expect(lensData!.path, equals('/data'));
    });
    test('isolates every field in ==, hashCode and copyWith', () {
      final baseline = ZfaFlightRecord.fromTrusted(
        sequence: 100,
        kind: ZfaFlightRecordKind.intent,
        timestamp: DateTime.utc(2026, 1, 3),
        traceId: 'traceId-alpha-3',
        name: 'name-alpha-5',
        data: <String, Object?>{'dataKey-alpha-7': 'dataValue-alpha-8'},
      );
      final updated0 = baseline.copyWith(sequence: 200);
      expect(updated0.sequence, equals(200));
      expect(updated0, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated0)));
      expect(updated0 != baseline, isTrue);
      expect(baseline != updated0, isTrue);
      expect(updated0.hashCode, isNot(equals(baseline.hashCode)));
      final updated1 = baseline.copyWith(kind: ZfaFlightRecordKind.failure);
      expect(updated1.kind, equals(ZfaFlightRecordKind.failure));
      expect(updated1, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated1)));
      expect(updated1 != baseline, isTrue);
      expect(baseline != updated1, isTrue);
      expect(updated1.hashCode, isNot(equals(baseline.hashCode)));
      final updated2 = baseline.copyWith(timestamp: DateTime.utc(2026, 6, 4));
      expect(updated2.timestamp, equals(DateTime.utc(2026, 6, 4)));
      expect(updated2, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated2)));
      expect(updated2 != baseline, isTrue);
      expect(baseline != updated2, isTrue);
      expect(updated2.hashCode, isNot(equals(baseline.hashCode)));
      final updated3 = baseline.copyWith(traceId: 'traceId-beta-4');
      expect(updated3.traceId, equals('traceId-beta-4'));
      expect(updated3, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated3)));
      expect(updated3 != baseline, isTrue);
      expect(baseline != updated3, isTrue);
      expect(updated3.hashCode, isNot(equals(baseline.hashCode)));
      final updated4 = baseline.copyWith(spanId: 'spanId-beta-5');
      expect(updated4.spanId, equals('spanId-beta-5'));
      expect(updated4, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated4)));
      expect(updated4 != baseline, isTrue);
      expect(baseline != updated4, isTrue);
      expect(updated4.hashCode, isNot(equals(baseline.hashCode)));
      final cleared4 = updated4.copyWith(spanId: null);
      expect(cleared4.spanId, isNull);
      expect(cleared4 != updated4, isTrue);
      expect(cleared4, isNot(equals(updated4)));
      final updated5 = baseline.copyWith(name: 'name-beta-6');
      expect(updated5.name, equals('name-beta-6'));
      expect(updated5, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated5)));
      expect(updated5 != baseline, isTrue);
      expect(baseline != updated5, isTrue);
      expect(updated5.hashCode, isNot(equals(baseline.hashCode)));
      final updated6 = baseline.copyWith(
        data: <String, Object?>{'dataKey-alpha-7': 'dataValue-beta-9'},
      );
      expect(
        updated6.data,
        equals(<String, Object?>{'dataKey-alpha-7': 'dataValue-beta-9'}),
      );
      expect(updated6, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated6)));
      expect(updated6 != baseline, isTrue);
      expect(baseline != updated6, isTrue);
      expect(updated6.hashCode, isNot(equals(baseline.hashCode)));
    });
    test('names the offending pointer on a bad wire field', () {
      final baseline = ZfaFlightRecord.fromTrusted(
        sequence: 100,
        kind: ZfaFlightRecordKind.intent,
        timestamp: DateTime.utc(2026, 1, 3),
        traceId: 'traceId-alpha-3',
        name: 'name-alpha-5',
        data: <String, Object?>{'dataKey-alpha-7': 'dataValue-alpha-8'},
      );
      final validWire = baseline.toWire();
      final bad0Wire = Map<String, Object?>.of(validWire);
      bad0Wire['sequence'] = Object();
      final bad0 = ZfaFlightRecord.fromWire(bad0Wire);
      expect(bad0.isOk, isFalse);
      expect(bad0, isA<BoundaryErr<ZfaFlightRecord>>());
      expect(
        (bad0 as BoundaryErr<ZfaFlightRecord>).violations.any(
          (FieldViolation v) =>
              v.path == '/sequence' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad0.getOrThrow(), throwsStateError);
      final bad1Wire = Map<String, Object?>.of(validWire);
      bad1Wire['kind'] = Object();
      final bad1 = ZfaFlightRecord.fromWire(bad1Wire);
      expect(bad1.isOk, isFalse);
      expect(bad1, isA<BoundaryErr<ZfaFlightRecord>>());
      expect(
        (bad1 as BoundaryErr<ZfaFlightRecord>).violations.any(
          (FieldViolation v) =>
              v.path == '/kind' && v.expected.isNotEmpty && v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad1.getOrThrow(), throwsStateError);
      final bad2Wire = Map<String, Object?>.of(validWire);
      bad2Wire['timestamp'] = Object();
      final bad2 = ZfaFlightRecord.fromWire(bad2Wire);
      expect(bad2.isOk, isFalse);
      expect(bad2, isA<BoundaryErr<ZfaFlightRecord>>());
      expect(
        (bad2 as BoundaryErr<ZfaFlightRecord>).violations.any(
          (FieldViolation v) =>
              v.path == '/timestamp' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad2.getOrThrow(), throwsStateError);
      final bad3Wire = Map<String, Object?>.of(validWire);
      bad3Wire['traceId'] = Object();
      final bad3 = ZfaFlightRecord.fromWire(bad3Wire);
      expect(bad3.isOk, isFalse);
      expect(bad3, isA<BoundaryErr<ZfaFlightRecord>>());
      expect(
        (bad3 as BoundaryErr<ZfaFlightRecord>).violations.any(
          (FieldViolation v) =>
              v.path == '/traceId' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad3.getOrThrow(), throwsStateError);
      final bad4Wire = Map<String, Object?>.of(validWire);
      bad4Wire['spanId'] = Object();
      final bad4 = ZfaFlightRecord.fromWire(bad4Wire);
      expect(bad4.isOk, isFalse);
      expect(bad4, isA<BoundaryErr<ZfaFlightRecord>>());
      expect(
        (bad4 as BoundaryErr<ZfaFlightRecord>).violations.any(
          (FieldViolation v) =>
              v.path == '/spanId' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad4.getOrThrow(), throwsStateError);
      final omittedNullable_4Wire = Map<String, Object?>.of(validWire);
      omittedNullable_4Wire.remove('spanId');
      final omittedNullable_4 = ZfaFlightRecord.fromWire(omittedNullable_4Wire);
      expect(omittedNullable_4.isOk, isTrue);
      expect(omittedNullable_4.valueOrNull?.spanId, isNull);
      final nullNullable_4Wire = Map<String, Object?>.of(validWire);
      nullNullable_4Wire['spanId'] = null;
      final nullNullable_4 = ZfaFlightRecord.fromWire(nullNullable_4Wire);
      expect(nullNullable_4.isOk, isTrue);
      expect(nullNullable_4.valueOrNull?.spanId, isNull);
      final bad5Wire = Map<String, Object?>.of(validWire);
      bad5Wire['name'] = Object();
      final bad5 = ZfaFlightRecord.fromWire(bad5Wire);
      expect(bad5.isOk, isFalse);
      expect(bad5, isA<BoundaryErr<ZfaFlightRecord>>());
      expect(
        (bad5 as BoundaryErr<ZfaFlightRecord>).violations.any(
          (FieldViolation v) =>
              v.path == '/name' && v.expected.isNotEmpty && v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad5.getOrThrow(), throwsStateError);
      final bad6Wire = Map<String, Object?>.of(validWire);
      bad6Wire['data'] = Object();
      final bad6 = ZfaFlightRecord.fromWire(bad6Wire);
      expect(bad6.isOk, isFalse);
      expect(bad6, isA<BoundaryErr<ZfaFlightRecord>>());
      expect(
        (bad6 as BoundaryErr<ZfaFlightRecord>).violations.any(
          (FieldViolation v) =>
              v.path == '/data' && v.expected.isNotEmpty && v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad6.getOrThrow(), throwsStateError);
    });
    test('describes every field with its own wire key and pointer', () {
      expect(ZfaFlightRecordFields.sequence.name, equals('sequence'));
      expect(ZfaFlightRecordFields.sequence.jsonKey, equals('sequence'));
      expect(ZfaFlightRecordFields.sequence.pointer, equals('/sequence'));
      expect(ZfaFlightRecordFields.kind.name, equals('kind'));
      expect(ZfaFlightRecordFields.kind.jsonKey, equals('kind'));
      expect(ZfaFlightRecordFields.kind.pointer, equals('/kind'));
      expect(ZfaFlightRecordFields.timestamp.name, equals('timestamp'));
      expect(ZfaFlightRecordFields.timestamp.jsonKey, equals('timestamp'));
      expect(ZfaFlightRecordFields.timestamp.pointer, equals('/timestamp'));
      expect(ZfaFlightRecordFields.traceId.name, equals('traceId'));
      expect(ZfaFlightRecordFields.traceId.jsonKey, equals('traceId'));
      expect(ZfaFlightRecordFields.traceId.pointer, equals('/traceId'));
      expect(ZfaFlightRecordFields.spanId.name, equals('spanId'));
      expect(ZfaFlightRecordFields.spanId.jsonKey, equals('spanId'));
      expect(ZfaFlightRecordFields.spanId.pointer, equals('/spanId'));
      expect(ZfaFlightRecordFields.name.name, equals('name'));
      expect(ZfaFlightRecordFields.name.jsonKey, equals('name'));
      expect(ZfaFlightRecordFields.name.pointer, equals('/name'));
      expect(ZfaFlightRecordFields.data.name, equals('data'));
      expect(ZfaFlightRecordFields.data.jsonKey, equals('data'));
      expect(ZfaFlightRecordFields.data.pointer, equals('/data'));
      expect(ZfaFlightRecordFields.all.length, 7);
      expect(ZfaFlightRecordFields.all.first.name, equals('sequence'));
      expect(
        ZfaFlightRecordFields.all.map((f) => f.name).toSet(),
        equals(<String>{
          'sequence',
          'kind',
          'timestamp',
          'traceId',
          'spanId',
          'name',
          'data',
        }),
      );
    });
    test('seeds deterministic, list-agreeing mock fixtures', () {
      final seededOnce = ZfaFlightRecordMockData.single(seed: 3);
      expect(seededOnce, equals(ZfaFlightRecordMockData.single(seed: 3)));
      final seededList = ZfaFlightRecordMockData.list(count: 4);
      expect(seededList.length, 4);
      expect(
        seededList.elementAt(0),
        equals(ZfaFlightRecordMockData.single(seed: 0)),
      );
      expect(
        seededList.elementAt(1),
        equals(ZfaFlightRecordMockData.single(seed: 1)),
      );
      expect(
        seededList.elementAt(2),
        equals(ZfaFlightRecordMockData.single(seed: 2)),
      );
      expect(
        seededList.elementAt(3),
        equals(ZfaFlightRecordMockData.single(seed: 3)),
      );
      expect(
        ZfaFlightRecordMockData.single(seed: 3),
        isNot(equals(ZfaFlightRecordMockData.single(seed: 9))),
      );
    });
  });
}
