// GENERATED CONTRACT TEST - DO NOT MODIFY BY HAND.
// Kills ==, !=, hashCode, copyWith, toWire/fromWire BoundaryErr and resolvePath mutants in the generated part.

import 'package:test/test.dart';
import 'package:zorphy_annotation/zorphy_annotation.dart';
import 'package:zuraffa_core/src/runtime/proof/zfa_world_differential_gate.dart';

void main() {
  group('ZfaDiffRow generated contract', () {
    test('round-trips, compares structurally, and renders every field', () {
      final baseline = ZfaDiffRow.fromTrusted(
        behavior: 'behavior-alpha-0',
        outcome: ZfaDiffClass.parity,
        worldPassed: true,
        realPassed: true,
        payloadsEqual: true,
      );
      final clone = ZfaDiffRow.fromTrusted(
        behavior: 'behavior-alpha-0',
        outcome: ZfaDiffClass.parity,
        worldPassed: true,
        realPassed: true,
        payloadsEqual: true,
      );
      expect(baseline, equals(clone));
      expect(clone, equals(baseline));
      expect(baseline.hashCode, equals(clone.hashCode));
      expect(baseline, isNot(equals(Object())));
      expect(baseline.copyWith(), equals(baseline));
      final wire = baseline.toWire();
      final decoded = ZfaDiffRow.fromWire(Map<String, Object?>.of(wire));
      expect(decoded.isOk, isTrue);
      expect(decoded.valueOrNull, equals(baseline));
      expect(decoded.getOrThrow().hashCode, equals(baseline.hashCode));
      final trusted = ZfaDiffRow.fromTrusted(
        behavior: 'behavior-alpha-0',
        outcome: ZfaDiffClass.parity,
        worldPassed: true,
        realPassed: true,
        payloadsEqual: true,
      );
      expect(trusted, isA<ZfaDiffRow>());
      final rendered = baseline.toString();
      expect(rendered, contains('ZfaDiffRow'));
      expect(rendered, contains('behavior'));
      expect(rendered, contains('outcome'));
      expect(rendered, contains('worldPassed'));
      expect(rendered, contains('realPassed'));
      expect(rendered, contains('payloadsEqual'));
    });
    test('resolves every declared JSON pointer', () {
      final lensBehavior = ZfaDiffRow.resolvePath('/behavior');
      expect(lensBehavior, isNotNull);
      expect(lensBehavior!.path, equals('/behavior'));
      final lensOutcome = ZfaDiffRow.resolvePath('/outcome');
      expect(lensOutcome, isNotNull);
      expect(lensOutcome!.path, equals('/outcome'));
      final lensWorldPassed = ZfaDiffRow.resolvePath('/worldPassed');
      expect(lensWorldPassed, isNotNull);
      expect(lensWorldPassed!.path, equals('/worldPassed'));
      final lensRealPassed = ZfaDiffRow.resolvePath('/realPassed');
      expect(lensRealPassed, isNotNull);
      expect(lensRealPassed!.path, equals('/realPassed'));
      final lensPayloadsEqual = ZfaDiffRow.resolvePath('/payloadsEqual');
      expect(lensPayloadsEqual, isNotNull);
      expect(lensPayloadsEqual!.path, equals('/payloadsEqual'));
    });
    test('isolates every field in ==, hashCode and copyWith', () {
      final baseline = ZfaDiffRow.fromTrusted(
        behavior: 'behavior-alpha-0',
        outcome: ZfaDiffClass.parity,
        worldPassed: true,
        realPassed: true,
        payloadsEqual: true,
      );
      final updated0 = baseline.copyWith(behavior: 'behavior-beta-1');
      expect(updated0.behavior, equals('behavior-beta-1'));
      expect(updated0, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated0)));
      expect(updated0 != baseline, isTrue);
      expect(baseline != updated0, isTrue);
      expect(updated0.hashCode, isNot(equals(baseline.hashCode)));
      final updated1 = baseline.copyWith(outcome: ZfaDiffClass.stormProof);
      expect(updated1.outcome, equals(ZfaDiffClass.stormProof));
      expect(updated1, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated1)));
      expect(updated1 != baseline, isTrue);
      expect(baseline != updated1, isTrue);
      expect(updated1.hashCode, isNot(equals(baseline.hashCode)));
      final updated2 = baseline.copyWith(worldPassed: false);
      expect(updated2.worldPassed, equals(false));
      expect(updated2, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated2)));
      expect(updated2 != baseline, isTrue);
      expect(baseline != updated2, isTrue);
      expect(updated2.hashCode, isNot(equals(baseline.hashCode)));
      final updated3 = baseline.copyWith(realPassed: false);
      expect(updated3.realPassed, equals(false));
      expect(updated3, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated3)));
      expect(updated3 != baseline, isTrue);
      expect(baseline != updated3, isTrue);
      expect(updated3.hashCode, isNot(equals(baseline.hashCode)));
      final updated4 = baseline.copyWith(payloadsEqual: false);
      expect(updated4.payloadsEqual, equals(false));
      expect(updated4, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated4)));
      expect(updated4 != baseline, isTrue);
      expect(baseline != updated4, isTrue);
      expect(updated4.hashCode, isNot(equals(baseline.hashCode)));
    });
    test('names the offending pointer on a bad wire field', () {
      final baseline = ZfaDiffRow.fromTrusted(
        behavior: 'behavior-alpha-0',
        outcome: ZfaDiffClass.parity,
        worldPassed: true,
        realPassed: true,
        payloadsEqual: true,
      );
      final validWire = baseline.toWire();
      final bad0Wire = Map<String, Object?>.of(validWire);
      bad0Wire['behavior'] = Object();
      final bad0 = ZfaDiffRow.fromWire(bad0Wire);
      expect(bad0.isOk, isFalse);
      expect(bad0, isA<BoundaryErr<ZfaDiffRow>>());
      expect(
        (bad0 as BoundaryErr<ZfaDiffRow>).violations.any(
          (FieldViolation v) =>
              v.path == '/behavior' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad0.getOrThrow(), throwsStateError);
      final bad1Wire = Map<String, Object?>.of(validWire);
      bad1Wire['outcome'] = Object();
      final bad1 = ZfaDiffRow.fromWire(bad1Wire);
      expect(bad1.isOk, isFalse);
      expect(bad1, isA<BoundaryErr<ZfaDiffRow>>());
      expect(
        (bad1 as BoundaryErr<ZfaDiffRow>).violations.any(
          (FieldViolation v) =>
              v.path == '/outcome' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad1.getOrThrow(), throwsStateError);
      final bad2Wire = Map<String, Object?>.of(validWire);
      bad2Wire['worldPassed'] = Object();
      final bad2 = ZfaDiffRow.fromWire(bad2Wire);
      expect(bad2.isOk, isFalse);
      expect(bad2, isA<BoundaryErr<ZfaDiffRow>>());
      expect(
        (bad2 as BoundaryErr<ZfaDiffRow>).violations.any(
          (FieldViolation v) =>
              v.path == '/worldPassed' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad2.getOrThrow(), throwsStateError);
      final bad3Wire = Map<String, Object?>.of(validWire);
      bad3Wire['realPassed'] = Object();
      final bad3 = ZfaDiffRow.fromWire(bad3Wire);
      expect(bad3.isOk, isFalse);
      expect(bad3, isA<BoundaryErr<ZfaDiffRow>>());
      expect(
        (bad3 as BoundaryErr<ZfaDiffRow>).violations.any(
          (FieldViolation v) =>
              v.path == '/realPassed' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad3.getOrThrow(), throwsStateError);
      final bad4Wire = Map<String, Object?>.of(validWire);
      bad4Wire['payloadsEqual'] = Object();
      final bad4 = ZfaDiffRow.fromWire(bad4Wire);
      expect(bad4.isOk, isFalse);
      expect(bad4, isA<BoundaryErr<ZfaDiffRow>>());
      expect(
        (bad4 as BoundaryErr<ZfaDiffRow>).violations.any(
          (FieldViolation v) =>
              v.path == '/payloadsEqual' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad4.getOrThrow(), throwsStateError);
    });
    test('describes every field with its own wire key and pointer', () {
      expect(ZfaDiffRowFields.behavior.name, equals('behavior'));
      expect(ZfaDiffRowFields.behavior.jsonKey, equals('behavior'));
      expect(ZfaDiffRowFields.behavior.pointer, equals('/behavior'));
      expect(ZfaDiffRowFields.outcome.name, equals('outcome'));
      expect(ZfaDiffRowFields.outcome.jsonKey, equals('outcome'));
      expect(ZfaDiffRowFields.outcome.pointer, equals('/outcome'));
      expect(ZfaDiffRowFields.worldPassed.name, equals('worldPassed'));
      expect(ZfaDiffRowFields.worldPassed.jsonKey, equals('worldPassed'));
      expect(ZfaDiffRowFields.worldPassed.pointer, equals('/worldPassed'));
      expect(ZfaDiffRowFields.realPassed.name, equals('realPassed'));
      expect(ZfaDiffRowFields.realPassed.jsonKey, equals('realPassed'));
      expect(ZfaDiffRowFields.realPassed.pointer, equals('/realPassed'));
      expect(ZfaDiffRowFields.payloadsEqual.name, equals('payloadsEqual'));
      expect(ZfaDiffRowFields.payloadsEqual.jsonKey, equals('payloadsEqual'));
      expect(ZfaDiffRowFields.payloadsEqual.pointer, equals('/payloadsEqual'));
      expect(ZfaDiffRowFields.all.length, 5);
      expect(ZfaDiffRowFields.all.first.name, equals('behavior'));
      expect(
        ZfaDiffRowFields.all.map((f) => f.name).toSet(),
        equals(<String>{
          'behavior',
          'outcome',
          'worldPassed',
          'realPassed',
          'payloadsEqual',
        }),
      );
    });
    test('seeds deterministic, list-agreeing mock fixtures', () {
      final seededOnce = ZfaDiffRowMockData.single(seed: 3);
      expect(seededOnce, equals(ZfaDiffRowMockData.single(seed: 3)));
      final seededList = ZfaDiffRowMockData.list(count: 4);
      expect(seededList.length, 4);
      expect(
        seededList.elementAt(0),
        equals(ZfaDiffRowMockData.single(seed: 0)),
      );
      expect(
        seededList.elementAt(1),
        equals(ZfaDiffRowMockData.single(seed: 1)),
      );
      expect(
        seededList.elementAt(2),
        equals(ZfaDiffRowMockData.single(seed: 2)),
      );
      expect(
        seededList.elementAt(3),
        equals(ZfaDiffRowMockData.single(seed: 3)),
      );
      expect(
        ZfaDiffRowMockData.single(seed: 3),
        isNot(equals(ZfaDiffRowMockData.single(seed: 9))),
      );
    });
  });
  group('ZfaDiffReport generated contract', () {
    test('round-trips, compares structurally, and renders every field', () {
      final baseline = ZfaDiffReport.fromTrusted(
        rows: <ZfaDiffRow>[
          ZfaDiffRow.fromTrusted(
            behavior: 'behavior-alpha-2',
            outcome: ZfaDiffClass.parity,
            worldPassed: true,
            realPassed: true,
            payloadsEqual: true,
          ),
        ],
        unrehearsedStorms: <String>['unrehearsedStormsItem-alpha-2'],
        verdict: ZfaDiffVerdict.pass,
      );
      final clone = ZfaDiffReport.fromTrusted(
        rows: <ZfaDiffRow>[
          ZfaDiffRow.fromTrusted(
            behavior: 'behavior-alpha-2',
            outcome: ZfaDiffClass.parity,
            worldPassed: true,
            realPassed: true,
            payloadsEqual: true,
          ),
        ],
        unrehearsedStorms: <String>['unrehearsedStormsItem-alpha-2'],
        verdict: ZfaDiffVerdict.pass,
      );
      expect(baseline, equals(clone));
      expect(clone, equals(baseline));
      expect(baseline.hashCode, equals(clone.hashCode));
      expect(baseline, isNot(equals(Object())));
      expect(baseline.copyWith(), equals(baseline));
      final wire = baseline.toWire();
      final decoded = ZfaDiffReport.fromWire(Map<String, Object?>.of(wire));
      expect(decoded.isOk, isTrue);
      expect(decoded.valueOrNull, equals(baseline));
      expect(decoded.getOrThrow().hashCode, equals(baseline.hashCode));
      final trusted = ZfaDiffReport.fromTrusted(
        rows: <ZfaDiffRow>[
          ZfaDiffRow.fromTrusted(
            behavior: 'behavior-alpha-2',
            outcome: ZfaDiffClass.parity,
            worldPassed: true,
            realPassed: true,
            payloadsEqual: true,
          ),
        ],
        unrehearsedStorms: <String>['unrehearsedStormsItem-alpha-1'],
        verdict: ZfaDiffVerdict.pass,
      );
      expect(trusted, isA<ZfaDiffReport>());
      final rendered = baseline.toString();
      expect(rendered, contains('ZfaDiffReport'));
      expect(rendered, contains('rows'));
      expect(rendered, contains('unrehearsedStorms'));
      expect(rendered, contains('verdict'));
    });
    test('resolves every declared JSON pointer', () {
      final lensRows = ZfaDiffReport.resolvePath('/rows');
      expect(lensRows, isNotNull);
      expect(lensRows!.path, equals('/rows'));
      final lensUnrehearsedStorms = ZfaDiffReport.resolvePath(
        '/unrehearsedStorms',
      );
      expect(lensUnrehearsedStorms, isNotNull);
      expect(lensUnrehearsedStorms!.path, equals('/unrehearsedStorms'));
      final lensVerdict = ZfaDiffReport.resolvePath('/verdict');
      expect(lensVerdict, isNotNull);
      expect(lensVerdict!.path, equals('/verdict'));
    });
    test('isolates every field in ==, hashCode and copyWith', () {
      final baseline = ZfaDiffReport.fromTrusted(
        rows: <ZfaDiffRow>[
          ZfaDiffRow.fromTrusted(
            behavior: 'behavior-alpha-2',
            outcome: ZfaDiffClass.parity,
            worldPassed: true,
            realPassed: true,
            payloadsEqual: true,
          ),
        ],
        unrehearsedStorms: <String>['unrehearsedStormsItem-alpha-2'],
        verdict: ZfaDiffVerdict.pass,
      );
      final updated0 = baseline.copyWith(
        rows: <ZfaDiffRow>[
          ZfaDiffRow.fromTrusted(
            behavior: 'behavior-alpha-2',
            outcome: ZfaDiffClass.parity,
            worldPassed: true,
            realPassed: true,
            payloadsEqual: true,
          ),
          ZfaDiffRow.fromTrusted(
            behavior: 'behavior-beta-5',
            outcome: ZfaDiffClass.stormProof,
            worldPassed: false,
            realPassed: false,
            payloadsEqual: false,
          ),
        ],
      );
      expect(
        updated0.rows,
        equals(<ZfaDiffRow>[
          ZfaDiffRow.fromTrusted(
            behavior: 'behavior-alpha-2',
            outcome: ZfaDiffClass.parity,
            worldPassed: true,
            realPassed: true,
            payloadsEqual: true,
          ),
          ZfaDiffRow.fromTrusted(
            behavior: 'behavior-beta-5',
            outcome: ZfaDiffClass.stormProof,
            worldPassed: false,
            realPassed: false,
            payloadsEqual: false,
          ),
        ]),
      );
      expect(updated0, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated0)));
      expect(updated0 != baseline, isTrue);
      expect(baseline != updated0, isTrue);
      expect(updated0.hashCode, isNot(equals(baseline.hashCode)));
      final updated1 = baseline.copyWith(
        unrehearsedStorms: <String>[
          'unrehearsedStormsItem-alpha-2',
          'unrehearsedStormsItem-beta-3',
        ],
      );
      expect(
        updated1.unrehearsedStorms,
        equals(<String>[
          'unrehearsedStormsItem-alpha-2',
          'unrehearsedStormsItem-beta-3',
        ]),
      );
      expect(updated1, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated1)));
      expect(updated1 != baseline, isTrue);
      expect(baseline != updated1, isTrue);
      expect(updated1.hashCode, isNot(equals(baseline.hashCode)));
      final updated2 = baseline.copyWith(verdict: ZfaDiffVerdict.drift);
      expect(updated2.verdict, equals(ZfaDiffVerdict.drift));
      expect(updated2, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated2)));
      expect(updated2 != baseline, isTrue);
      expect(baseline != updated2, isTrue);
      expect(updated2.hashCode, isNot(equals(baseline.hashCode)));
    });
    test('names the offending pointer on a bad wire field', () {
      final baseline = ZfaDiffReport.fromTrusted(
        rows: <ZfaDiffRow>[
          ZfaDiffRow.fromTrusted(
            behavior: 'behavior-alpha-2',
            outcome: ZfaDiffClass.parity,
            worldPassed: true,
            realPassed: true,
            payloadsEqual: true,
          ),
        ],
        unrehearsedStorms: <String>['unrehearsedStormsItem-alpha-2'],
        verdict: ZfaDiffVerdict.pass,
      );
      final validWire = baseline.toWire();
      final bad0Wire = Map<String, Object?>.of(validWire);
      bad0Wire['rows'] = Object();
      final bad0 = ZfaDiffReport.fromWire(bad0Wire);
      expect(bad0.isOk, isFalse);
      expect(bad0, isA<BoundaryErr<ZfaDiffReport>>());
      expect(
        (bad0 as BoundaryErr<ZfaDiffReport>).violations.any(
          (FieldViolation v) =>
              v.path == '/rows' && v.expected.isNotEmpty && v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad0.getOrThrow(), throwsStateError);
      final bad1Wire = Map<String, Object?>.of(validWire);
      bad1Wire['unrehearsedStorms'] = Object();
      final bad1 = ZfaDiffReport.fromWire(bad1Wire);
      expect(bad1.isOk, isFalse);
      expect(bad1, isA<BoundaryErr<ZfaDiffReport>>());
      expect(
        (bad1 as BoundaryErr<ZfaDiffReport>).violations.any(
          (FieldViolation v) =>
              v.path == '/unrehearsedStorms' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad1.getOrThrow(), throwsStateError);
      final bad2Wire = Map<String, Object?>.of(validWire);
      bad2Wire['verdict'] = Object();
      final bad2 = ZfaDiffReport.fromWire(bad2Wire);
      expect(bad2.isOk, isFalse);
      expect(bad2, isA<BoundaryErr<ZfaDiffReport>>());
      expect(
        (bad2 as BoundaryErr<ZfaDiffReport>).violations.any(
          (FieldViolation v) =>
              v.path == '/verdict' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad2.getOrThrow(), throwsStateError);
    });
    test('describes every field with its own wire key and pointer', () {
      expect(ZfaDiffReportFields.rows.name, equals('rows'));
      expect(ZfaDiffReportFields.rows.jsonKey, equals('rows'));
      expect(ZfaDiffReportFields.rows.pointer, equals('/rows'));
      expect(
        ZfaDiffReportFields.unrehearsedStorms.name,
        equals('unrehearsedStorms'),
      );
      expect(
        ZfaDiffReportFields.unrehearsedStorms.jsonKey,
        equals('unrehearsedStorms'),
      );
      expect(
        ZfaDiffReportFields.unrehearsedStorms.pointer,
        equals('/unrehearsedStorms'),
      );
      expect(ZfaDiffReportFields.verdict.name, equals('verdict'));
      expect(ZfaDiffReportFields.verdict.jsonKey, equals('verdict'));
      expect(ZfaDiffReportFields.verdict.pointer, equals('/verdict'));
      expect(ZfaDiffReportFields.all.length, 3);
      expect(ZfaDiffReportFields.all.first.name, equals('rows'));
      expect(
        ZfaDiffReportFields.all.map((f) => f.name).toSet(),
        equals(<String>{'rows', 'unrehearsedStorms', 'verdict'}),
      );
    });
    test('seeds deterministic, list-agreeing mock fixtures', () {
      final seededOnce = ZfaDiffReportMockData.single(seed: 3);
      expect(seededOnce, equals(ZfaDiffReportMockData.single(seed: 3)));
      final seededList = ZfaDiffReportMockData.list(count: 4);
      expect(seededList.length, 4);
      expect(
        seededList.elementAt(0),
        equals(ZfaDiffReportMockData.single(seed: 0)),
      );
      expect(
        seededList.elementAt(1),
        equals(ZfaDiffReportMockData.single(seed: 1)),
      );
      expect(
        seededList.elementAt(2),
        equals(ZfaDiffReportMockData.single(seed: 2)),
      );
      expect(
        seededList.elementAt(3),
        equals(ZfaDiffReportMockData.single(seed: 3)),
      );
      expect(
        ZfaDiffReportMockData.single(seed: 3),
        isNot(equals(ZfaDiffReportMockData.single(seed: 9))),
      );
    });
  });
}
