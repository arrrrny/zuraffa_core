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
        status: TelemetryStatus.unset,
        metrics: <String, double>{'metricsKey-alpha-10': 12.5},
        kind: TelemetrySignalKind.span,
      );
      final clone = TelemetryRecord.fromTrusted(
        name: 'name-alpha-0',
        timestamp: DateTime.utc(2026, 1, 2),
        severity: TelemetrySeverity.debug,
        attributes: <String, Object?>{
          'attributesKey-alpha-4': 'attributesValue-alpha-5',
        },
        traceId: 'traceId-alpha-4',
        status: TelemetryStatus.unset,
        metrics: <String, double>{'metricsKey-alpha-10': 12.5},
        kind: TelemetrySignalKind.span,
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
        status: TelemetryStatus.unset,
        metrics: <String, double>{'metricsKey-alpha-1': 3.5},
        kind: TelemetrySignalKind.span,
      );
      expect(trusted, isA<TelemetryRecord>());
      final rendered = baseline.toString();
      expect(rendered, contains('TelemetryRecord'));
      expect(rendered, contains('name'));
      expect(rendered, contains('timestamp'));
      expect(rendered, contains('severity'));
      expect(rendered, contains('attributes'));
      expect(rendered, contains('traceId'));
      expect(rendered, contains('spanId'));
      expect(rendered, contains('parentSpanId'));
      expect(rendered, contains('durationMicros'));
      expect(rendered, contains('status'));
      expect(rendered, contains('metrics'));
      expect(rendered, contains('kind'));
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
      final lensSpanId = TelemetryRecord.resolvePath('/spanId');
      expect(lensSpanId, isNotNull);
      expect(lensSpanId!.path, equals('/spanId'));
      final lensParentSpanId = TelemetryRecord.resolvePath('/parentSpanId');
      expect(lensParentSpanId, isNotNull);
      expect(lensParentSpanId!.path, equals('/parentSpanId'));
      final lensDurationMicros = TelemetryRecord.resolvePath('/durationMicros');
      expect(lensDurationMicros, isNotNull);
      expect(lensDurationMicros!.path, equals('/durationMicros'));
      final lensStatus = TelemetryRecord.resolvePath('/status');
      expect(lensStatus, isNotNull);
      expect(lensStatus!.path, equals('/status'));
      final lensMetrics = TelemetryRecord.resolvePath('/metrics');
      expect(lensMetrics, isNotNull);
      expect(lensMetrics!.path, equals('/metrics'));
      final lensKind = TelemetryRecord.resolvePath('/kind');
      expect(lensKind, isNotNull);
      expect(lensKind!.path, equals('/kind'));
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
        status: TelemetryStatus.unset,
        metrics: <String, double>{'metricsKey-alpha-10': 12.5},
        kind: TelemetrySignalKind.span,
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
      final updated5 = baseline.copyWith(spanId: 'spanId-beta-6');
      expect(updated5.spanId, equals('spanId-beta-6'));
      expect(updated5, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated5)));
      expect(updated5 != baseline, isTrue);
      expect(baseline != updated5, isTrue);
      expect(updated5.hashCode, isNot(equals(baseline.hashCode)));
      final cleared5 = updated5.copyWith(spanId: null);
      expect(cleared5.spanId, isNull);
      expect(cleared5 != updated5, isTrue);
      expect(cleared5, isNot(equals(updated5)));
      final updated6 = baseline.copyWith(parentSpanId: 'parentSpanId-beta-7');
      expect(updated6.parentSpanId, equals('parentSpanId-beta-7'));
      expect(updated6, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated6)));
      expect(updated6 != baseline, isTrue);
      expect(baseline != updated6, isTrue);
      expect(updated6.hashCode, isNot(equals(baseline.hashCode)));
      final cleared6 = updated6.copyWith(parentSpanId: null);
      expect(cleared6.parentSpanId, isNull);
      expect(cleared6 != updated6, isTrue);
      expect(cleared6, isNot(equals(updated6)));
      final updated7 = baseline.copyWith(durationMicros: 207);
      expect(updated7.durationMicros, equals(207));
      expect(updated7, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated7)));
      expect(updated7 != baseline, isTrue);
      expect(baseline != updated7, isTrue);
      expect(updated7.hashCode, isNot(equals(baseline.hashCode)));
      final cleared7 = updated7.copyWith(durationMicros: null);
      expect(cleared7.durationMicros, isNull);
      expect(cleared7 != updated7, isTrue);
      expect(cleared7, isNot(equals(updated7)));
      final updated8 = baseline.copyWith(status: TelemetryStatus.ok);
      expect(updated8.status, equals(TelemetryStatus.ok));
      expect(updated8, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated8)));
      expect(updated8 != baseline, isTrue);
      expect(baseline != updated8, isTrue);
      expect(updated8.hashCode, isNot(equals(baseline.hashCode)));
      final updated9 = baseline.copyWith(
        metrics: <String, double>{'metricsKey-alpha-10': 20.75},
      );
      expect(
        updated9.metrics,
        equals(<String, double>{'metricsKey-alpha-10': 20.75}),
      );
      expect(updated9, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated9)));
      expect(updated9 != baseline, isTrue);
      expect(baseline != updated9, isTrue);
      expect(updated9.hashCode, isNot(equals(baseline.hashCode)));
      final updated10 = baseline.copyWith(kind: TelemetrySignalKind.metric);
      expect(updated10.kind, equals(TelemetrySignalKind.metric));
      expect(updated10, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated10)));
      expect(updated10 != baseline, isTrue);
      expect(baseline != updated10, isTrue);
      expect(updated10.hashCode, isNot(equals(baseline.hashCode)));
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
        status: TelemetryStatus.unset,
        metrics: <String, double>{'metricsKey-alpha-10': 12.5},
        kind: TelemetrySignalKind.span,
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
      final bad5Wire = Map<String, Object?>.of(validWire);
      bad5Wire['spanId'] = Object();
      final bad5 = TelemetryRecord.fromWire(bad5Wire);
      expect(bad5.isOk, isFalse);
      expect(bad5, isA<BoundaryErr<TelemetryRecord>>());
      expect(
        (bad5 as BoundaryErr<TelemetryRecord>).violations.any(
          (FieldViolation v) =>
              v.path == '/spanId' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad5.getOrThrow(), throwsStateError);
      final omittedNullable_5Wire = Map<String, Object?>.of(validWire);
      omittedNullable_5Wire.remove('spanId');
      final omittedNullable_5 = TelemetryRecord.fromWire(omittedNullable_5Wire);
      expect(omittedNullable_5.isOk, isTrue);
      expect(omittedNullable_5.valueOrNull?.spanId, isNull);
      final nullNullable_5Wire = Map<String, Object?>.of(validWire);
      nullNullable_5Wire['spanId'] = null;
      final nullNullable_5 = TelemetryRecord.fromWire(nullNullable_5Wire);
      expect(nullNullable_5.isOk, isTrue);
      expect(nullNullable_5.valueOrNull?.spanId, isNull);
      final bad6Wire = Map<String, Object?>.of(validWire);
      bad6Wire['parentSpanId'] = Object();
      final bad6 = TelemetryRecord.fromWire(bad6Wire);
      expect(bad6.isOk, isFalse);
      expect(bad6, isA<BoundaryErr<TelemetryRecord>>());
      expect(
        (bad6 as BoundaryErr<TelemetryRecord>).violations.any(
          (FieldViolation v) =>
              v.path == '/parentSpanId' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad6.getOrThrow(), throwsStateError);
      final omittedNullable_6Wire = Map<String, Object?>.of(validWire);
      omittedNullable_6Wire.remove('parentSpanId');
      final omittedNullable_6 = TelemetryRecord.fromWire(omittedNullable_6Wire);
      expect(omittedNullable_6.isOk, isTrue);
      expect(omittedNullable_6.valueOrNull?.parentSpanId, isNull);
      final nullNullable_6Wire = Map<String, Object?>.of(validWire);
      nullNullable_6Wire['parentSpanId'] = null;
      final nullNullable_6 = TelemetryRecord.fromWire(nullNullable_6Wire);
      expect(nullNullable_6.isOk, isTrue);
      expect(nullNullable_6.valueOrNull?.parentSpanId, isNull);
      final bad7Wire = Map<String, Object?>.of(validWire);
      bad7Wire['durationMicros'] = Object();
      final bad7 = TelemetryRecord.fromWire(bad7Wire);
      expect(bad7.isOk, isFalse);
      expect(bad7, isA<BoundaryErr<TelemetryRecord>>());
      expect(
        (bad7 as BoundaryErr<TelemetryRecord>).violations.any(
          (FieldViolation v) =>
              v.path == '/durationMicros' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad7.getOrThrow(), throwsStateError);
      final omittedNullable_7Wire = Map<String, Object?>.of(validWire);
      omittedNullable_7Wire.remove('durationMicros');
      final omittedNullable_7 = TelemetryRecord.fromWire(omittedNullable_7Wire);
      expect(omittedNullable_7.isOk, isTrue);
      expect(omittedNullable_7.valueOrNull?.durationMicros, isNull);
      final nullNullable_7Wire = Map<String, Object?>.of(validWire);
      nullNullable_7Wire['durationMicros'] = null;
      final nullNullable_7 = TelemetryRecord.fromWire(nullNullable_7Wire);
      expect(nullNullable_7.isOk, isTrue);
      expect(nullNullable_7.valueOrNull?.durationMicros, isNull);
      final bad8Wire = Map<String, Object?>.of(validWire);
      bad8Wire['status'] = Object();
      final bad8 = TelemetryRecord.fromWire(bad8Wire);
      expect(bad8.isOk, isFalse);
      expect(bad8, isA<BoundaryErr<TelemetryRecord>>());
      expect(
        (bad8 as BoundaryErr<TelemetryRecord>).violations.any(
          (FieldViolation v) =>
              v.path == '/status' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad8.getOrThrow(), throwsStateError);
      final bad9Wire = Map<String, Object?>.of(validWire);
      bad9Wire['metrics'] = Object();
      final bad9 = TelemetryRecord.fromWire(bad9Wire);
      expect(bad9.isOk, isFalse);
      expect(bad9, isA<BoundaryErr<TelemetryRecord>>());
      expect(
        (bad9 as BoundaryErr<TelemetryRecord>).violations.any(
          (FieldViolation v) =>
              v.path == '/metrics' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad9.getOrThrow(), throwsStateError);
      final bad10Wire = Map<String, Object?>.of(validWire);
      bad10Wire['kind'] = Object();
      final bad10 = TelemetryRecord.fromWire(bad10Wire);
      expect(bad10.isOk, isFalse);
      expect(bad10, isA<BoundaryErr<TelemetryRecord>>());
      expect(
        (bad10 as BoundaryErr<TelemetryRecord>).violations.any(
          (FieldViolation v) =>
              v.path == '/kind' && v.expected.isNotEmpty && v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad10.getOrThrow(), throwsStateError);
    });
    test('names the offending entry path inside a map-typed field', () {
      final baseline = TelemetryRecord.fromTrusted(
        name: 'name-alpha-0',
        timestamp: DateTime.utc(2026, 1, 2),
        severity: TelemetrySeverity.debug,
        attributes: <String, Object?>{
          'attributesKey-alpha-4': 'attributesValue-alpha-5',
        },
        traceId: 'traceId-alpha-4',
        status: TelemetryStatus.unset,
        metrics: <String, double>{'metricsKey-alpha-10': 12.5},
        kind: TelemetrySignalKind.span,
      );
      final validWire = baseline.toWire();
      final badEntry0Wire = Map<String, Object?>.of(validWire);
      badEntry0Wire['metrics'] = <String, Object?>{'entry': Object()};
      final badEntry0 = TelemetryRecord.fromWire(badEntry0Wire);
      expect(badEntry0.isOk, isFalse);
      expect(badEntry0, isA<BoundaryErr<TelemetryRecord>>());
      expect(
        (badEntry0 as BoundaryErr<TelemetryRecord>).violations.any(
          (FieldViolation v) =>
              v.path == '/metrics/entry' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => badEntry0.getOrThrow(), throwsStateError);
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
      expect(TelemetryRecordFields.spanId.name, equals('spanId'));
      expect(TelemetryRecordFields.spanId.jsonKey, equals('spanId'));
      expect(TelemetryRecordFields.spanId.pointer, equals('/spanId'));
      expect(TelemetryRecordFields.parentSpanId.name, equals('parentSpanId'));
      expect(
        TelemetryRecordFields.parentSpanId.jsonKey,
        equals('parentSpanId'),
      );
      expect(
        TelemetryRecordFields.parentSpanId.pointer,
        equals('/parentSpanId'),
      );
      expect(
        TelemetryRecordFields.durationMicros.name,
        equals('durationMicros'),
      );
      expect(
        TelemetryRecordFields.durationMicros.jsonKey,
        equals('durationMicros'),
      );
      expect(
        TelemetryRecordFields.durationMicros.pointer,
        equals('/durationMicros'),
      );
      expect(TelemetryRecordFields.status.name, equals('status'));
      expect(TelemetryRecordFields.status.jsonKey, equals('status'));
      expect(TelemetryRecordFields.status.pointer, equals('/status'));
      expect(TelemetryRecordFields.metrics.name, equals('metrics'));
      expect(TelemetryRecordFields.metrics.jsonKey, equals('metrics'));
      expect(TelemetryRecordFields.metrics.pointer, equals('/metrics'));
      expect(TelemetryRecordFields.kind.name, equals('kind'));
      expect(TelemetryRecordFields.kind.jsonKey, equals('kind'));
      expect(TelemetryRecordFields.kind.pointer, equals('/kind'));
      expect(TelemetryRecordFields.all.length, 11);
      expect(TelemetryRecordFields.all.first.name, equals('name'));
      expect(
        TelemetryRecordFields.all.map((f) => f.name).toSet(),
        equals(<String>{
          'name',
          'timestamp',
          'severity',
          'attributes',
          'traceId',
          'spanId',
          'parentSpanId',
          'durationMicros',
          'status',
          'metrics',
          'kind',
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
