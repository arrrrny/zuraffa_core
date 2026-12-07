// GENERATED CONTRACT TEST - DO NOT MODIFY BY HAND.
// Kills ==, !=, hashCode, copyWith, toWire/fromWire BoundaryErr and resolvePath mutants in the generated part.

import 'package:test/test.dart';
import 'package:zorphy_annotation/zorphy_annotation.dart';
import 'package:zuraffa_core/src/runtime/proof/zfa_proof_suite.dart';

void main() {
  group('ZfaProofSuiteReport generated contract', () {
    test('round-trips, compares structurally, and renders every field', () {
      final baseline = ZfaProofSuiteReport.fromTrusted(
        flows: <String>['flowsItem-alpha-1'],
        totalMutants: 101,
        survivingIds: <String>['survivingIdsItem-alpha-3'],
        emptyFlows: <String>['emptyFlowsItem-alpha-4'],
      );
      final clone = ZfaProofSuiteReport.fromTrusted(
        flows: <String>['flowsItem-alpha-1'],
        totalMutants: 101,
        survivingIds: <String>['survivingIdsItem-alpha-3'],
        emptyFlows: <String>['emptyFlowsItem-alpha-4'],
      );
      expect(baseline, equals(clone));
      expect(clone, equals(baseline));
      expect(baseline.hashCode, equals(clone.hashCode));
      expect(baseline, isNot(equals(Object())));
      expect(baseline.copyWith(), equals(baseline));
      final wire = baseline.toWire();
      final decoded = ZfaProofSuiteReport.fromWire(
        Map<String, Object?>.of(wire),
      );
      expect(decoded.isOk, isTrue);
      expect(decoded.valueOrNull, equals(baseline));
      expect(decoded.getOrThrow().hashCode, equals(baseline.hashCode));
      final trusted = ZfaProofSuiteReport.fromTrusted(
        flows: <String>['flowsItem-alpha-1'],
        totalMutants: 100,
        survivingIds: <String>['survivingIdsItem-alpha-1'],
        emptyFlows: <String>['emptyFlowsItem-alpha-1'],
      );
      expect(trusted, isA<ZfaProofSuiteReport>());
      final rendered = baseline.toString();
      expect(rendered, contains('ZfaProofSuiteReport'));
      expect(rendered, contains('flows'));
      expect(rendered, contains('totalMutants'));
      expect(rendered, contains('survivingIds'));
      expect(rendered, contains('emptyFlows'));
    });
    test('resolves every declared JSON pointer', () {
      final lensFlows = ZfaProofSuiteReport.resolvePath('/flows');
      expect(lensFlows, isNotNull);
      expect(lensFlows!.path, equals('/flows'));
      final lensTotalMutants = ZfaProofSuiteReport.resolvePath('/totalMutants');
      expect(lensTotalMutants, isNotNull);
      expect(lensTotalMutants!.path, equals('/totalMutants'));
      final lensSurvivingIds = ZfaProofSuiteReport.resolvePath('/survivingIds');
      expect(lensSurvivingIds, isNotNull);
      expect(lensSurvivingIds!.path, equals('/survivingIds'));
      final lensEmptyFlows = ZfaProofSuiteReport.resolvePath('/emptyFlows');
      expect(lensEmptyFlows, isNotNull);
      expect(lensEmptyFlows!.path, equals('/emptyFlows'));
    });
    test('isolates every field in ==, hashCode and copyWith', () {
      final baseline = ZfaProofSuiteReport.fromTrusted(
        flows: <String>['flowsItem-alpha-1'],
        totalMutants: 101,
        survivingIds: <String>['survivingIdsItem-alpha-3'],
        emptyFlows: <String>['emptyFlowsItem-alpha-4'],
      );
      final updated0 = baseline.copyWith(
        flows: <String>['flowsItem-alpha-1', 'flowsItem-beta-2'],
      );
      expect(
        updated0.flows,
        equals(<String>['flowsItem-alpha-1', 'flowsItem-beta-2']),
      );
      expect(updated0, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated0)));
      expect(updated0 != baseline, isTrue);
      expect(baseline != updated0, isTrue);
      expect(updated0.hashCode, isNot(equals(baseline.hashCode)));
      final updated1 = baseline.copyWith(totalMutants: 201);
      expect(updated1.totalMutants, equals(201));
      expect(updated1, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated1)));
      expect(updated1 != baseline, isTrue);
      expect(baseline != updated1, isTrue);
      expect(updated1.hashCode, isNot(equals(baseline.hashCode)));
      final updated2 = baseline.copyWith(
        survivingIds: <String>[
          'survivingIdsItem-alpha-3',
          'survivingIdsItem-beta-4',
        ],
      );
      expect(
        updated2.survivingIds,
        equals(<String>['survivingIdsItem-alpha-3', 'survivingIdsItem-beta-4']),
      );
      expect(updated2, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated2)));
      expect(updated2 != baseline, isTrue);
      expect(baseline != updated2, isTrue);
      expect(updated2.hashCode, isNot(equals(baseline.hashCode)));
      final updated3 = baseline.copyWith(
        emptyFlows: <String>['emptyFlowsItem-alpha-4', 'emptyFlowsItem-beta-5'],
      );
      expect(
        updated3.emptyFlows,
        equals(<String>['emptyFlowsItem-alpha-4', 'emptyFlowsItem-beta-5']),
      );
      expect(updated3, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated3)));
      expect(updated3 != baseline, isTrue);
      expect(baseline != updated3, isTrue);
      expect(updated3.hashCode, isNot(equals(baseline.hashCode)));
    });
    test('names the offending pointer on a bad wire field', () {
      final baseline = ZfaProofSuiteReport.fromTrusted(
        flows: <String>['flowsItem-alpha-1'],
        totalMutants: 101,
        survivingIds: <String>['survivingIdsItem-alpha-3'],
        emptyFlows: <String>['emptyFlowsItem-alpha-4'],
      );
      final validWire = baseline.toWire();
      final bad0Wire = Map<String, Object?>.of(validWire);
      bad0Wire['flows'] = Object();
      final bad0 = ZfaProofSuiteReport.fromWire(bad0Wire);
      expect(bad0.isOk, isFalse);
      expect(bad0, isA<BoundaryErr<ZfaProofSuiteReport>>());
      expect(
        (bad0 as BoundaryErr<ZfaProofSuiteReport>).violations.any(
          (FieldViolation v) =>
              v.path == '/flows' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad0.getOrThrow(), throwsStateError);
      final bad1Wire = Map<String, Object?>.of(validWire);
      bad1Wire['totalMutants'] = Object();
      final bad1 = ZfaProofSuiteReport.fromWire(bad1Wire);
      expect(bad1.isOk, isFalse);
      expect(bad1, isA<BoundaryErr<ZfaProofSuiteReport>>());
      expect(
        (bad1 as BoundaryErr<ZfaProofSuiteReport>).violations.any(
          (FieldViolation v) =>
              v.path == '/totalMutants' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad1.getOrThrow(), throwsStateError);
      final bad2Wire = Map<String, Object?>.of(validWire);
      bad2Wire['survivingIds'] = Object();
      final bad2 = ZfaProofSuiteReport.fromWire(bad2Wire);
      expect(bad2.isOk, isFalse);
      expect(bad2, isA<BoundaryErr<ZfaProofSuiteReport>>());
      expect(
        (bad2 as BoundaryErr<ZfaProofSuiteReport>).violations.any(
          (FieldViolation v) =>
              v.path == '/survivingIds' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad2.getOrThrow(), throwsStateError);
      final bad3Wire = Map<String, Object?>.of(validWire);
      bad3Wire['emptyFlows'] = Object();
      final bad3 = ZfaProofSuiteReport.fromWire(bad3Wire);
      expect(bad3.isOk, isFalse);
      expect(bad3, isA<BoundaryErr<ZfaProofSuiteReport>>());
      expect(
        (bad3 as BoundaryErr<ZfaProofSuiteReport>).violations.any(
          (FieldViolation v) =>
              v.path == '/emptyFlows' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad3.getOrThrow(), throwsStateError);
    });
    test('describes every field with its own wire key and pointer', () {
      expect(ZfaProofSuiteReportFields.flows.name, equals('flows'));
      expect(ZfaProofSuiteReportFields.flows.jsonKey, equals('flows'));
      expect(ZfaProofSuiteReportFields.flows.pointer, equals('/flows'));
      expect(
        ZfaProofSuiteReportFields.totalMutants.name,
        equals('totalMutants'),
      );
      expect(
        ZfaProofSuiteReportFields.totalMutants.jsonKey,
        equals('totalMutants'),
      );
      expect(
        ZfaProofSuiteReportFields.totalMutants.pointer,
        equals('/totalMutants'),
      );
      expect(
        ZfaProofSuiteReportFields.survivingIds.name,
        equals('survivingIds'),
      );
      expect(
        ZfaProofSuiteReportFields.survivingIds.jsonKey,
        equals('survivingIds'),
      );
      expect(
        ZfaProofSuiteReportFields.survivingIds.pointer,
        equals('/survivingIds'),
      );
      expect(ZfaProofSuiteReportFields.emptyFlows.name, equals('emptyFlows'));
      expect(
        ZfaProofSuiteReportFields.emptyFlows.jsonKey,
        equals('emptyFlows'),
      );
      expect(
        ZfaProofSuiteReportFields.emptyFlows.pointer,
        equals('/emptyFlows'),
      );
      expect(ZfaProofSuiteReportFields.all.length, 4);
      expect(ZfaProofSuiteReportFields.all.first.name, equals('flows'));
      expect(
        ZfaProofSuiteReportFields.all.map((f) => f.name).toSet(),
        equals(<String>{'flows', 'totalMutants', 'survivingIds', 'emptyFlows'}),
      );
    });
    test('seeds deterministic, list-agreeing mock fixtures', () {
      final seededOnce = ZfaProofSuiteReportMockData.single(seed: 3);
      expect(seededOnce, equals(ZfaProofSuiteReportMockData.single(seed: 3)));
      final seededList = ZfaProofSuiteReportMockData.list(count: 4);
      expect(seededList.length, 4);
      expect(
        seededList.elementAt(0),
        equals(ZfaProofSuiteReportMockData.single(seed: 0)),
      );
      expect(
        seededList.elementAt(1),
        equals(ZfaProofSuiteReportMockData.single(seed: 1)),
      );
      expect(
        seededList.elementAt(2),
        equals(ZfaProofSuiteReportMockData.single(seed: 2)),
      );
      expect(
        seededList.elementAt(3),
        equals(ZfaProofSuiteReportMockData.single(seed: 3)),
      );
      expect(
        ZfaProofSuiteReportMockData.single(seed: 3),
        isNot(equals(ZfaProofSuiteReportMockData.single(seed: 9))),
      );
    });
  });
}
