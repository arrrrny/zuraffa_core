// GENERATED CONTRACT TEST - DO NOT MODIFY BY HAND.
// Kills ==, !=, hashCode, copyWith, toWire/fromWire BoundaryErr and resolvePath mutants in the generated part.

import 'package:test/test.dart';
import 'package:zorphy_annotation/zorphy_annotation.dart';
import 'package:zuraffa_core/src/runtime/proof/zfa_signal_leak_detector.dart';

void main() {
  group('ZfaLeakReport generated contract', () {
    test('round-trips, compares structurally, and renders every field', () {
      final baseline = ZfaLeakReport.fromTrusted(
        watchedCount: 100,
        retained: <int>[102],
      );
      final clone = ZfaLeakReport.fromTrusted(
        watchedCount: 100,
        retained: <int>[102],
      );
      expect(baseline, equals(clone));
      expect(clone, equals(baseline));
      expect(baseline.hashCode, equals(clone.hashCode));
      expect(baseline, isNot(equals(Object())));
      expect(baseline.copyWith(), equals(baseline));
      final wire = baseline.toWire();
      final decoded = ZfaLeakReport.fromWire(Map<String, Object?>.of(wire));
      expect(decoded.isOk, isTrue);
      expect(decoded.valueOrNull, equals(baseline));
      expect(decoded.getOrThrow().hashCode, equals(baseline.hashCode));
      final trusted = ZfaLeakReport.fromTrusted(
        watchedCount: 100,
        retained: <int>[101],
      );
      expect(trusted, isA<ZfaLeakReport>());
      final rendered = baseline.toString();
      expect(rendered, contains('ZfaLeakReport'));
      expect(rendered, contains('watchedCount'));
      expect(rendered, contains('retained'));
    });
    test('resolves every declared JSON pointer', () {
      final lensWatchedCount = ZfaLeakReport.resolvePath('/watchedCount');
      expect(lensWatchedCount, isNotNull);
      expect(lensWatchedCount!.path, equals('/watchedCount'));
      final lensRetained = ZfaLeakReport.resolvePath('/retained');
      expect(lensRetained, isNotNull);
      expect(lensRetained!.path, equals('/retained'));
    });
    test('isolates every field in ==, hashCode and copyWith', () {
      final baseline = ZfaLeakReport.fromTrusted(
        watchedCount: 100,
        retained: <int>[102],
      );
      final updated0 = baseline.copyWith(watchedCount: 200);
      expect(updated0.watchedCount, equals(200));
      expect(updated0, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated0)));
      expect(updated0 != baseline, isTrue);
      expect(baseline != updated0, isTrue);
      expect(updated0.hashCode, isNot(equals(baseline.hashCode)));
      final updated1 = baseline.copyWith(retained: <int>[102, 202]);
      expect(updated1.retained, equals(<int>[102, 202]));
      expect(updated1, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated1)));
      expect(updated1 != baseline, isTrue);
      expect(baseline != updated1, isTrue);
      expect(updated1.hashCode, isNot(equals(baseline.hashCode)));
    });
    test('names the offending pointer on a bad wire field', () {
      final baseline = ZfaLeakReport.fromTrusted(
        watchedCount: 100,
        retained: <int>[102],
      );
      final validWire = baseline.toWire();
      final bad0Wire = Map<String, Object?>.of(validWire);
      bad0Wire['watchedCount'] = Object();
      final bad0 = ZfaLeakReport.fromWire(bad0Wire);
      expect(bad0.isOk, isFalse);
      expect(bad0, isA<BoundaryErr<ZfaLeakReport>>());
      expect(
        (bad0 as BoundaryErr<ZfaLeakReport>).violations.any(
          (FieldViolation v) =>
              v.path == '/watchedCount' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad0.getOrThrow(), throwsStateError);
      final bad1Wire = Map<String, Object?>.of(validWire);
      bad1Wire['retained'] = Object();
      final bad1 = ZfaLeakReport.fromWire(bad1Wire);
      expect(bad1.isOk, isFalse);
      expect(bad1, isA<BoundaryErr<ZfaLeakReport>>());
      expect(
        (bad1 as BoundaryErr<ZfaLeakReport>).violations.any(
          (FieldViolation v) =>
              v.path == '/retained' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad1.getOrThrow(), throwsStateError);
    });
    test('describes every field with its own wire key and pointer', () {
      expect(ZfaLeakReportFields.watchedCount.name, equals('watchedCount'));
      expect(ZfaLeakReportFields.watchedCount.jsonKey, equals('watchedCount'));
      expect(ZfaLeakReportFields.watchedCount.pointer, equals('/watchedCount'));
      expect(ZfaLeakReportFields.retained.name, equals('retained'));
      expect(ZfaLeakReportFields.retained.jsonKey, equals('retained'));
      expect(ZfaLeakReportFields.retained.pointer, equals('/retained'));
      expect(ZfaLeakReportFields.all.length, 2);
      expect(ZfaLeakReportFields.all.first.name, equals('watchedCount'));
      expect(
        ZfaLeakReportFields.all.map((f) => f.name).toSet(),
        equals(<String>{'watchedCount', 'retained'}),
      );
    });
    test('seeds deterministic, list-agreeing mock fixtures', () {
      final seededOnce = ZfaLeakReportMockData.single(seed: 3);
      expect(seededOnce, equals(ZfaLeakReportMockData.single(seed: 3)));
      final seededList = ZfaLeakReportMockData.list(count: 4);
      expect(seededList.length, 4);
      expect(
        seededList.elementAt(0),
        equals(ZfaLeakReportMockData.single(seed: 0)),
      );
      expect(
        seededList.elementAt(1),
        equals(ZfaLeakReportMockData.single(seed: 1)),
      );
      expect(
        seededList.elementAt(2),
        equals(ZfaLeakReportMockData.single(seed: 2)),
      );
      expect(
        seededList.elementAt(3),
        equals(ZfaLeakReportMockData.single(seed: 3)),
      );
      expect(
        ZfaLeakReportMockData.single(seed: 3),
        isNot(equals(ZfaLeakReportMockData.single(seed: 9))),
      );
    });
  });
}
