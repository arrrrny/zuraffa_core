// GENERATED CONTRACT TEST - DO NOT MODIFY BY HAND.
// Kills ==, !=, hashCode, copyWith, toWire/fromWire BoundaryErr and resolvePath mutants in the generated part.

import 'package:test/test.dart';
import 'package:zorphy_annotation/zorphy_annotation.dart';
import 'package:zuraffa_core/src/runtime/service/telemetry_record.dart';

void main() {
  group('TelemetryRecord generated contract', () {
    test('round-trips, compares structurally, and renders every field', () {
      final baseline = TelemetryRecord.fromTrusted(
        name: 'name-alpha-0',
        timestamp: DateTime.utc(2026, 1, 2),
        severity: TelemetrySeverity.debug,
        attributes: <String, Object?>{
          'attributesKey-alpha-4': 'attributesValue-alpha-5',
        },
        traceId: 'traceId-alpha-4',
      );
      final clone = TelemetryRecord.fromTrusted(
        name: 'name-alpha-0',
        timestamp: DateTime.utc(2026, 1, 2),
        severity: TelemetrySeverity.debug,
        attributes: <String, Object?>{
          'attributesKey-alpha-4': 'attributesValue-alpha-5',
        },
        traceId: 'traceId-alpha-4',
      );
      expect(baseline, equals(clone));
      expect(clone, equals(baseline));
      expect(baseline.hashCode, equals(clone.hashCode));
      expect(baseline, isNot(equals(Object())));
      expect(baseline.copyWith(), equals(baseline));
      final wire = baseline.toWire();
      final decoded = TelemetryRecord.fromWire(Map<String, Object?>.of(wire));
      expect(decoded.isOk, isTrue);
      expect(decoded.valueOrNull, equals(baseline));
      expect(decoded.getOrThrow().hashCode, equals(baseline.hashCode));
      final trusted = TelemetryRecord.fromTrusted(
        name: 'name-alpha-0',
        timestamp: DateTime.utc(2026, 1, 1),
        severity: TelemetrySeverity.debug,
        attributes: <String, Object?>{
          'attributesKey-alpha-1': 'attributesValue-alpha-2',
        },
        traceId: 'traceId-alpha-0',
      );
      expect(trusted, isA<TelemetryRecord>());
      final rendered = baseline.toString();
      expect(rendered, contains('TelemetryRecord'));
      expect(rendered, contains('name'));
      expect(rendered, contains('timestamp'));
      expect(rendered, contains('severity'));
      expect(rendered, contains('attributes'));
      expect(rendered, contains('traceId'));
    });
    test('resolves every declared JSON pointer', () {
      final lensName = TelemetryRecord.resolvePath('/name');
      expect(lensName, isNotNull);
      expect(lensName!.path, equals('/name'));
      final lensTimestamp = TelemetryRecord.resolvePath('/timestamp');
      expect(lensTimestamp, isNotNull);
      expect(lensTimestamp!.path, equals('/timestamp'));
      final lensSeverity = TelemetryRecord.resolvePath('/severity');
      expect(lensSeverity, isNotNull);
      expect(lensSeverity!.path, equals('/severity'));
      final lensAttributes = TelemetryRecord.resolvePath('/attributes');
      expect(lensAttributes, isNotNull);
      expect(lensAttributes!.path, equals('/attributes'));
      final lensTraceId = TelemetryRecord.resolvePath('/traceId');
      expect(lensTraceId, isNotNull);
      expect(lensTraceId!.path, equals('/traceId'));
    });
    test('isolates every field in ==, hashCode and copyWith', () {
      final baseline = TelemetryRecord.fromTrusted(
        name: 'name-alpha-0',
        timestamp: DateTime.utc(2026, 1, 2),
        severity: TelemetrySeverity.debug,
        attributes: <String, Object?>{
          'attributesKey-alpha-4': 'attributesValue-alpha-5',
        },
        traceId: 'traceId-alpha-4',
      );
      final updated0 = baseline.copyWith(name: 'name-beta-1');
      expect(updated0.name, equals('name-beta-1'));
      expect(updated0, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated0)));
      expect(updated0 != baseline, isTrue);
      expect(baseline != updated0, isTrue);
      expect(updated0.hashCode, isNot(equals(baseline.hashCode)));
      final updated1 = baseline.copyWith(timestamp: DateTime.utc(2026, 6, 3));
      expect(updated1.timestamp, equals(DateTime.utc(2026, 6, 3)));
      expect(updated1, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated1)));
      expect(updated1 != baseline, isTrue);
      expect(baseline != updated1, isTrue);
      expect(updated1.hashCode, isNot(equals(baseline.hashCode)));
      final updated2 = baseline.copyWith(severity: TelemetrySeverity.info);
      expect(updated2.severity, equals(TelemetrySeverity.info));
      expect(updated2, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated2)));
      expect(updated2 != baseline, isTrue);
      expect(baseline != updated2, isTrue);
      expect(updated2.hashCode, isNot(equals(baseline.hashCode)));
      final updated3 = baseline.copyWith(
        attributes: <String, Object?>{
          'attributesKey-alpha-4': 'attributesValue-beta-6',
        },
      );
      expect(
        updated3.attributes,
        equals(<String, Object?>{
          'attributesKey-alpha-4': 'attributesValue-beta-6',
        }),
      );
      expect(updated3, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated3)));
      expect(updated3 != baseline, isTrue);
      expect(baseline != updated3, isTrue);
      expect(updated3.hashCode, isNot(equals(baseline.hashCode)));
      final updated4 = baseline.copyWith(traceId: 'traceId-beta-5');
      expect(updated4.traceId, equals('traceId-beta-5'));
      expect(updated4, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated4)));
      expect(updated4 != baseline, isTrue);
      expect(baseline != updated4, isTrue);
      expect(updated4.hashCode, isNot(equals(baseline.hashCode)));
    });
    test('names the offending pointer on a bad wire field', () {
      final baseline = TelemetryRecord.fromTrusted(
        name: 'name-alpha-0',
        timestamp: DateTime.utc(2026, 1, 2),
        severity: TelemetrySeverity.debug,
        attributes: <String, Object?>{
          'attributesKey-alpha-4': 'attributesValue-alpha-5',
        },
        traceId: 'traceId-alpha-4',
      );
      final validWire = baseline.toWire();
      final bad0Wire = Map<String, Object?>.of(validWire);
      bad0Wire['name'] = Object();
      final bad0 = TelemetryRecord.fromWire(bad0Wire);
      expect(bad0.isOk, isFalse);
      expect(bad0, isA<BoundaryErr<TelemetryRecord>>());
      expect(
        (bad0 as BoundaryErr<TelemetryRecord>).violations.any(
          (FieldViolation v) =>
              v.path == '/name' && v.expected.isNotEmpty && v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad0.getOrThrow(), throwsStateError);
      final bad1Wire = Map<String, Object?>.of(validWire);
      bad1Wire['timestamp'] = Object();
      final bad1 = TelemetryRecord.fromWire(bad1Wire);
      expect(bad1.isOk, isFalse);
      expect(bad1, isA<BoundaryErr<TelemetryRecord>>());
      expect(
        (bad1 as BoundaryErr<TelemetryRecord>).violations.any(
          (FieldViolation v) =>
              v.path == '/timestamp' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad1.getOrThrow(), throwsStateError);
      final bad2Wire = Map<String, Object?>.of(validWire);
      bad2Wire['severity'] = Object();
      final bad2 = TelemetryRecord.fromWire(bad2Wire);
      expect(bad2.isOk, isFalse);
      expect(bad2, isA<BoundaryErr<TelemetryRecord>>());
      expect(
        (bad2 as BoundaryErr<TelemetryRecord>).violations.any(
          (FieldViolation v) =>
              v.path == '/severity' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad2.getOrThrow(), throwsStateError);
      final bad3Wire = Map<String, Object?>.of(validWire);
      bad3Wire['attributes'] = Object();
      final bad3 = TelemetryRecord.fromWire(bad3Wire);
      expect(bad3.isOk, isFalse);
      expect(bad3, isA<BoundaryErr<TelemetryRecord>>());
      expect(
        (bad3 as BoundaryErr<TelemetryRecord>).violations.any(
          (FieldViolation v) =>
              v.path == '/attributes' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad3.getOrThrow(), throwsStateError);
      final bad4Wire = Map<String, Object?>.of(validWire);
      bad4Wire['traceId'] = Object();
      final bad4 = TelemetryRecord.fromWire(bad4Wire);
      expect(bad4.isOk, isFalse);
      expect(bad4, isA<BoundaryErr<TelemetryRecord>>());
      expect(
        (bad4 as BoundaryErr<TelemetryRecord>).violations.any(
          (FieldViolation v) =>
              v.path == '/traceId' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad4.getOrThrow(), throwsStateError);
    });
    test('describes every field with its own wire key and pointer', () {
      expect(TelemetryRecordFields.name.name, equals('name'));
      expect(TelemetryRecordFields.name.jsonKey, equals('name'));
      expect(TelemetryRecordFields.name.pointer, equals('/name'));
      expect(TelemetryRecordFields.timestamp.name, equals('timestamp'));
      expect(TelemetryRecordFields.timestamp.jsonKey, equals('timestamp'));
      expect(TelemetryRecordFields.timestamp.pointer, equals('/timestamp'));
      expect(TelemetryRecordFields.severity.name, equals('severity'));
      expect(TelemetryRecordFields.severity.jsonKey, equals('severity'));
      expect(TelemetryRecordFields.severity.pointer, equals('/severity'));
      expect(TelemetryRecordFields.attributes.name, equals('attributes'));
      expect(TelemetryRecordFields.attributes.jsonKey, equals('attributes'));
      expect(TelemetryRecordFields.attributes.pointer, equals('/attributes'));
      expect(TelemetryRecordFields.traceId.name, equals('traceId'));
      expect(TelemetryRecordFields.traceId.jsonKey, equals('traceId'));
      expect(TelemetryRecordFields.traceId.pointer, equals('/traceId'));
      expect(TelemetryRecordFields.all.length, 5);
      expect(TelemetryRecordFields.all.first.name, equals('name'));
      expect(
        TelemetryRecordFields.all.map((f) => f.name).toSet(),
        equals(<String>{
          'name',
          'timestamp',
          'severity',
          'attributes',
          'traceId',
        }),
      );
    });
    test('seeds deterministic, list-agreeing mock fixtures', () {
      final seededOnce = TelemetryRecordMockData.single(seed: 3);
      expect(seededOnce, equals(TelemetryRecordMockData.single(seed: 3)));
      final seededList = TelemetryRecordMockData.list(count: 4);
      expect(seededList.length, 4);
      expect(
        seededList.elementAt(0),
        equals(TelemetryRecordMockData.single(seed: 0)),
      );
      expect(
        seededList.elementAt(1),
        equals(TelemetryRecordMockData.single(seed: 1)),
      );
      expect(
        seededList.elementAt(2),
        equals(TelemetryRecordMockData.single(seed: 2)),
      );
      expect(
        seededList.elementAt(3),
        equals(TelemetryRecordMockData.single(seed: 3)),
      );
      expect(
        TelemetryRecordMockData.single(seed: 3),
        isNot(equals(TelemetryRecordMockData.single(seed: 9))),
      );
    });
  });
}
