// GENERATED CONTRACT TEST - DO NOT MODIFY BY HAND.
// Kills ==, !=, hashCode, copyWith, toWire/fromWire BoundaryErr and resolvePath mutants in the generated part.

import 'package:test/test.dart';
import 'package:zorphy_annotation/zorphy_annotation.dart';
import 'package:zuraffa_core/src/runtime/proof/zfa_boundary_fuzz_runner.dart';

void main() {
  group('ZfaFuzzCase generated contract', () {
    test('round-trips, compares structurally, and renders every field', () {
      final baseline = ZfaFuzzCase.fromTrusted(
        id: 'id-alpha-0',
        pointer: 'pointer-alpha-1',
        category: 'category-alpha-2',
        wire: <String, Object?>{'wireKey-alpha-4': 'wireValue-alpha-5'},
        corpusIndex: 104,
      );
      final clone = ZfaFuzzCase.fromTrusted(
        id: 'id-alpha-0',
        pointer: 'pointer-alpha-1',
        category: 'category-alpha-2',
        wire: <String, Object?>{'wireKey-alpha-4': 'wireValue-alpha-5'},
        corpusIndex: 104,
      );
      expect(baseline, equals(clone));
      expect(clone, equals(baseline));
      expect(baseline.hashCode, equals(clone.hashCode));
      expect(baseline, isNot(equals(Object())));
      expect(baseline.copyWith(), equals(baseline));
      final wire = baseline.toWire();
      final decoded = ZfaFuzzCase.fromWire(Map<String, Object?>.of(wire));
      expect(decoded.isOk, isTrue);
      expect(decoded.valueOrNull, equals(baseline));
      expect(decoded.getOrThrow().hashCode, equals(baseline.hashCode));
      final trusted = ZfaFuzzCase.fromTrusted(
        id: 'id-alpha-0',
        pointer: 'pointer-alpha-0',
        category: 'category-alpha-0',
        wire: <String, Object?>{'wireKey-alpha-1': 'wireValue-alpha-2'},
        corpusIndex: 100,
      );
      expect(trusted, isA<ZfaFuzzCase>());
      final rendered = baseline.toString();
      expect(rendered, contains('ZfaFuzzCase'));
      expect(rendered, contains('id'));
      expect(rendered, contains('pointer'));
      expect(rendered, contains('category'));
      expect(rendered, contains('wire'));
      expect(rendered, contains('corpusIndex'));
    });
    test('resolves every declared JSON pointer', () {
      final lensId = ZfaFuzzCase.resolvePath('/id');
      expect(lensId, isNotNull);
      expect(lensId!.path, equals('/id'));
      final lensPointer = ZfaFuzzCase.resolvePath('/pointer');
      expect(lensPointer, isNotNull);
      expect(lensPointer!.path, equals('/pointer'));
      final lensCategory = ZfaFuzzCase.resolvePath('/category');
      expect(lensCategory, isNotNull);
      expect(lensCategory!.path, equals('/category'));
      final lensWire = ZfaFuzzCase.resolvePath('/wire');
      expect(lensWire, isNotNull);
      expect(lensWire!.path, equals('/wire'));
      final lensCorpusIndex = ZfaFuzzCase.resolvePath('/corpusIndex');
      expect(lensCorpusIndex, isNotNull);
      expect(lensCorpusIndex!.path, equals('/corpusIndex'));
    });
    test('isolates every field in ==, hashCode and copyWith', () {
      final baseline = ZfaFuzzCase.fromTrusted(
        id: 'id-alpha-0',
        pointer: 'pointer-alpha-1',
        category: 'category-alpha-2',
        wire: <String, Object?>{'wireKey-alpha-4': 'wireValue-alpha-5'},
        corpusIndex: 104,
      );
      final updated0 = baseline.copyWith(id: 'id-beta-1');
      expect(updated0.id, equals('id-beta-1'));
      expect(updated0, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated0)));
      expect(updated0 != baseline, isTrue);
      expect(baseline != updated0, isTrue);
      expect(updated0.hashCode, isNot(equals(baseline.hashCode)));
      final updated1 = baseline.copyWith(pointer: 'pointer-beta-2');
      expect(updated1.pointer, equals('pointer-beta-2'));
      expect(updated1, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated1)));
      expect(updated1 != baseline, isTrue);
      expect(baseline != updated1, isTrue);
      expect(updated1.hashCode, isNot(equals(baseline.hashCode)));
      final updated2 = baseline.copyWith(category: 'category-beta-3');
      expect(updated2.category, equals('category-beta-3'));
      expect(updated2, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated2)));
      expect(updated2 != baseline, isTrue);
      expect(baseline != updated2, isTrue);
      expect(updated2.hashCode, isNot(equals(baseline.hashCode)));
      final updated3 = baseline.copyWith(
        wire: <String, Object?>{'wireKey-alpha-4': 'wireValue-beta-6'},
      );
      expect(
        updated3.wire,
        equals(<String, Object?>{'wireKey-alpha-4': 'wireValue-beta-6'}),
      );
      expect(updated3, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated3)));
      expect(updated3 != baseline, isTrue);
      expect(baseline != updated3, isTrue);
      expect(updated3.hashCode, isNot(equals(baseline.hashCode)));
      final updated4 = baseline.copyWith(corpusIndex: 204);
      expect(updated4.corpusIndex, equals(204));
      expect(updated4, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated4)));
      expect(updated4 != baseline, isTrue);
      expect(baseline != updated4, isTrue);
      expect(updated4.hashCode, isNot(equals(baseline.hashCode)));
    });
    test('names the offending pointer on a bad wire field', () {
      final baseline = ZfaFuzzCase.fromTrusted(
        id: 'id-alpha-0',
        pointer: 'pointer-alpha-1',
        category: 'category-alpha-2',
        wire: <String, Object?>{'wireKey-alpha-4': 'wireValue-alpha-5'},
        corpusIndex: 104,
      );
      final validWire = baseline.toWire();
      final bad0Wire = Map<String, Object?>.of(validWire);
      bad0Wire['id'] = Object();
      final bad0 = ZfaFuzzCase.fromWire(bad0Wire);
      expect(bad0.isOk, isFalse);
      expect(bad0, isA<BoundaryErr<ZfaFuzzCase>>());
      expect(
        (bad0 as BoundaryErr<ZfaFuzzCase>).violations.any(
          (FieldViolation v) =>
              v.path == '/id' && v.expected.isNotEmpty && v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad0.getOrThrow(), throwsStateError);
      final bad1Wire = Map<String, Object?>.of(validWire);
      bad1Wire['pointer'] = Object();
      final bad1 = ZfaFuzzCase.fromWire(bad1Wire);
      expect(bad1.isOk, isFalse);
      expect(bad1, isA<BoundaryErr<ZfaFuzzCase>>());
      expect(
        (bad1 as BoundaryErr<ZfaFuzzCase>).violations.any(
          (FieldViolation v) =>
              v.path == '/pointer' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad1.getOrThrow(), throwsStateError);
      final bad2Wire = Map<String, Object?>.of(validWire);
      bad2Wire['category'] = Object();
      final bad2 = ZfaFuzzCase.fromWire(bad2Wire);
      expect(bad2.isOk, isFalse);
      expect(bad2, isA<BoundaryErr<ZfaFuzzCase>>());
      expect(
        (bad2 as BoundaryErr<ZfaFuzzCase>).violations.any(
          (FieldViolation v) =>
              v.path == '/category' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad2.getOrThrow(), throwsStateError);
      final bad3Wire = Map<String, Object?>.of(validWire);
      bad3Wire['wire'] = Object();
      final bad3 = ZfaFuzzCase.fromWire(bad3Wire);
      expect(bad3.isOk, isFalse);
      expect(bad3, isA<BoundaryErr<ZfaFuzzCase>>());
      expect(
        (bad3 as BoundaryErr<ZfaFuzzCase>).violations.any(
          (FieldViolation v) =>
              v.path == '/wire' && v.expected.isNotEmpty && v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad3.getOrThrow(), throwsStateError);
      final bad4Wire = Map<String, Object?>.of(validWire);
      bad4Wire['corpusIndex'] = Object();
      final bad4 = ZfaFuzzCase.fromWire(bad4Wire);
      expect(bad4.isOk, isFalse);
      expect(bad4, isA<BoundaryErr<ZfaFuzzCase>>());
      expect(
        (bad4 as BoundaryErr<ZfaFuzzCase>).violations.any(
          (FieldViolation v) =>
              v.path == '/corpusIndex' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad4.getOrThrow(), throwsStateError);
    });
    test('describes every field with its own wire key and pointer', () {
      expect(ZfaFuzzCaseFields.id.name, equals('id'));
      expect(ZfaFuzzCaseFields.id.jsonKey, equals('id'));
      expect(ZfaFuzzCaseFields.id.pointer, equals('/id'));
      expect(ZfaFuzzCaseFields.pointer.name, equals('pointer'));
      expect(ZfaFuzzCaseFields.pointer.jsonKey, equals('pointer'));
      expect(ZfaFuzzCaseFields.pointer.pointer, equals('/pointer'));
      expect(ZfaFuzzCaseFields.category.name, equals('category'));
      expect(ZfaFuzzCaseFields.category.jsonKey, equals('category'));
      expect(ZfaFuzzCaseFields.category.pointer, equals('/category'));
      expect(ZfaFuzzCaseFields.wire.name, equals('wire'));
      expect(ZfaFuzzCaseFields.wire.jsonKey, equals('wire'));
      expect(ZfaFuzzCaseFields.wire.pointer, equals('/wire'));
      expect(ZfaFuzzCaseFields.corpusIndex.name, equals('corpusIndex'));
      expect(ZfaFuzzCaseFields.corpusIndex.jsonKey, equals('corpusIndex'));
      expect(ZfaFuzzCaseFields.corpusIndex.pointer, equals('/corpusIndex'));
      expect(ZfaFuzzCaseFields.all.length, 5);
      expect(ZfaFuzzCaseFields.all.first.name, equals('id'));
      expect(
        ZfaFuzzCaseFields.all.map((f) => f.name).toSet(),
        equals(<String>{'id', 'pointer', 'category', 'wire', 'corpusIndex'}),
      );
    });
    test('seeds deterministic, list-agreeing mock fixtures', () {
      final seededOnce = ZfaFuzzCaseMockData.single(seed: 3);
      expect(seededOnce, equals(ZfaFuzzCaseMockData.single(seed: 3)));
      final seededList = ZfaFuzzCaseMockData.list(count: 4);
      expect(seededList.length, 4);
      expect(
        seededList.elementAt(0),
        equals(ZfaFuzzCaseMockData.single(seed: 0)),
      );
      expect(
        seededList.elementAt(1),
        equals(ZfaFuzzCaseMockData.single(seed: 1)),
      );
      expect(
        seededList.elementAt(2),
        equals(ZfaFuzzCaseMockData.single(seed: 2)),
      );
      expect(
        seededList.elementAt(3),
        equals(ZfaFuzzCaseMockData.single(seed: 3)),
      );
      expect(
        ZfaFuzzCaseMockData.single(seed: 3),
        isNot(equals(ZfaFuzzCaseMockData.single(seed: 9))),
      );
    });
  });
  group('ZfaFuzzOutcome generated contract', () {
    test('round-trips, compares structurally, and renders every field', () {
      final baseline = ZfaFuzzOutcome.fromTrusted(
        probe: ZfaFuzzCase.fromTrusted(
          id: 'id-alpha-1',
          pointer: 'pointer-alpha-2',
          category: 'category-alpha-3',
          wire: <String, Object?>{'wireKey-alpha-5': 'wireValue-alpha-6'},
          corpusIndex: 105,
        ),
        refused: true,
      );
      final clone = ZfaFuzzOutcome.fromTrusted(
        probe: ZfaFuzzCase.fromTrusted(
          id: 'id-alpha-1',
          pointer: 'pointer-alpha-2',
          category: 'category-alpha-3',
          wire: <String, Object?>{'wireKey-alpha-5': 'wireValue-alpha-6'},
          corpusIndex: 105,
        ),
        refused: true,
      );
      expect(baseline, equals(clone));
      expect(clone, equals(baseline));
      expect(baseline.hashCode, equals(clone.hashCode));
      expect(baseline, isNot(equals(Object())));
      expect(baseline.copyWith(), equals(baseline));
      final wire = baseline.toWire();
      final decoded = ZfaFuzzOutcome.fromWire(Map<String, Object?>.of(wire));
      expect(decoded.isOk, isTrue);
      expect(decoded.valueOrNull, equals(baseline));
      expect(decoded.getOrThrow().hashCode, equals(baseline.hashCode));
      final trusted = ZfaFuzzOutcome.fromTrusted(
        probe: ZfaFuzzCase.fromTrusted(
          id: 'id-alpha-1',
          pointer: 'pointer-alpha-2',
          category: 'category-alpha-3',
          wire: <String, Object?>{'wireKey-alpha-5': 'wireValue-alpha-6'},
          corpusIndex: 105,
        ),
        refused: true,
      );
      expect(trusted, isA<ZfaFuzzOutcome>());
      final rendered = baseline.toString();
      expect(rendered, contains('ZfaFuzzOutcome'));
      expect(rendered, contains('probe'));
      expect(rendered, contains('refused'));
    });
    test('resolves every declared JSON pointer', () {
      final lensProbe = ZfaFuzzOutcome.resolvePath('/probe');
      expect(lensProbe, isNotNull);
      expect(lensProbe!.path, equals('/probe'));
      final lensProbeId = ZfaFuzzOutcome.resolvePath('/probe/id');
      expect(lensProbeId, isNotNull);
      expect(lensProbeId!.path, equals('/probe/id'));
      final lensProbePointer = ZfaFuzzOutcome.resolvePath('/probe/pointer');
      expect(lensProbePointer, isNotNull);
      expect(lensProbePointer!.path, equals('/probe/pointer'));
      final lensProbeCategory = ZfaFuzzOutcome.resolvePath('/probe/category');
      expect(lensProbeCategory, isNotNull);
      expect(lensProbeCategory!.path, equals('/probe/category'));
      final lensProbeWire = ZfaFuzzOutcome.resolvePath('/probe/wire');
      expect(lensProbeWire, isNotNull);
      expect(lensProbeWire!.path, equals('/probe/wire'));
      final lensProbeCorpusIndex = ZfaFuzzOutcome.resolvePath(
        '/probe/corpusIndex',
      );
      expect(lensProbeCorpusIndex, isNotNull);
      expect(lensProbeCorpusIndex!.path, equals('/probe/corpusIndex'));
      final lensRefused = ZfaFuzzOutcome.resolvePath('/refused');
      expect(lensRefused, isNotNull);
      expect(lensRefused!.path, equals('/refused'));
    });
    test('isolates every field in ==, hashCode and copyWith', () {
      final baseline = ZfaFuzzOutcome.fromTrusted(
        probe: ZfaFuzzCase.fromTrusted(
          id: 'id-alpha-1',
          pointer: 'pointer-alpha-2',
          category: 'category-alpha-3',
          wire: <String, Object?>{'wireKey-alpha-5': 'wireValue-alpha-6'},
          corpusIndex: 105,
        ),
        refused: true,
      );
      final updated0 = baseline.copyWith(
        probe: ZfaFuzzCase.fromTrusted(
          id: 'id-beta-4',
          pointer: 'pointer-beta-5',
          category: 'category-beta-6',
          wire: <String, Object?>{'wireKey-alpha-7': 'wireValue-beta-9'},
          corpusIndex: 207,
        ),
      );
      expect(
        updated0.probe,
        equals(
          ZfaFuzzCase.fromTrusted(
            id: 'id-beta-4',
            pointer: 'pointer-beta-5',
            category: 'category-beta-6',
            wire: <String, Object?>{'wireKey-alpha-7': 'wireValue-beta-9'},
            corpusIndex: 207,
          ),
        ),
      );
      expect(updated0, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated0)));
      expect(updated0 != baseline, isTrue);
      expect(baseline != updated0, isTrue);
      expect(updated0.hashCode, isNot(equals(baseline.hashCode)));
      final updated1 = baseline.copyWith(refused: false);
      expect(updated1.refused, equals(false));
      expect(updated1, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated1)));
      expect(updated1 != baseline, isTrue);
      expect(baseline != updated1, isTrue);
      expect(updated1.hashCode, isNot(equals(baseline.hashCode)));
    });
    test('names the offending pointer on a bad wire field', () {
      final baseline = ZfaFuzzOutcome.fromTrusted(
        probe: ZfaFuzzCase.fromTrusted(
          id: 'id-alpha-1',
          pointer: 'pointer-alpha-2',
          category: 'category-alpha-3',
          wire: <String, Object?>{'wireKey-alpha-5': 'wireValue-alpha-6'},
          corpusIndex: 105,
        ),
        refused: true,
      );
      final validWire = baseline.toWire();
      final bad0Wire = Map<String, Object?>.of(validWire);
      bad0Wire['probe'] = Object();
      final bad0 = ZfaFuzzOutcome.fromWire(bad0Wire);
      expect(bad0.isOk, isFalse);
      expect(bad0, isA<BoundaryErr<ZfaFuzzOutcome>>());
      expect(
        (bad0 as BoundaryErr<ZfaFuzzOutcome>).violations.any(
          (FieldViolation v) =>
              v.path == '/probe' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad0.getOrThrow(), throwsStateError);
      final bad1Wire = Map<String, Object?>.of(validWire);
      bad1Wire['refused'] = Object();
      final bad1 = ZfaFuzzOutcome.fromWire(bad1Wire);
      expect(bad1.isOk, isFalse);
      expect(bad1, isA<BoundaryErr<ZfaFuzzOutcome>>());
      expect(
        (bad1 as BoundaryErr<ZfaFuzzOutcome>).violations.any(
          (FieldViolation v) =>
              v.path == '/refused' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad1.getOrThrow(), throwsStateError);
    });
    test('describes every field with its own wire key and pointer', () {
      expect(ZfaFuzzOutcomeFields.probe.name, equals('probe'));
      expect(ZfaFuzzOutcomeFields.probe.jsonKey, equals('probe'));
      expect(ZfaFuzzOutcomeFields.probe.pointer, equals('/probe'));
      expect(ZfaFuzzOutcomeFields.refused.name, equals('refused'));
      expect(ZfaFuzzOutcomeFields.refused.jsonKey, equals('refused'));
      expect(ZfaFuzzOutcomeFields.refused.pointer, equals('/refused'));
      expect(ZfaFuzzOutcomeFields.all.length, 2);
      expect(ZfaFuzzOutcomeFields.all.first.name, equals('probe'));
      expect(
        ZfaFuzzOutcomeFields.all.map((f) => f.name).toSet(),
        equals(<String>{'probe', 'refused'}),
      );
    });
    test('seeds deterministic, list-agreeing mock fixtures', () {
      final seededOnce = ZfaFuzzOutcomeMockData.single(seed: 3);
      expect(seededOnce, equals(ZfaFuzzOutcomeMockData.single(seed: 3)));
      final seededList = ZfaFuzzOutcomeMockData.list(count: 4);
      expect(seededList.length, 4);
      expect(
        seededList.elementAt(0),
        equals(ZfaFuzzOutcomeMockData.single(seed: 0)),
      );
      expect(
        seededList.elementAt(1),
        equals(ZfaFuzzOutcomeMockData.single(seed: 1)),
      );
      expect(
        seededList.elementAt(2),
        equals(ZfaFuzzOutcomeMockData.single(seed: 2)),
      );
      expect(
        seededList.elementAt(3),
        equals(ZfaFuzzOutcomeMockData.single(seed: 3)),
      );
    });
  });
  group('ZfaFuzzRejection generated contract', () {
    test('round-trips, compares structurally, and renders every field', () {
      final baseline = ZfaFuzzRejection.fromTrusted(
        index: 100,
        reason: 'reason-alpha-1',
      );
      final clone = ZfaFuzzRejection.fromTrusted(
        index: 100,
        reason: 'reason-alpha-1',
      );
      expect(baseline, equals(clone));
      expect(clone, equals(baseline));
      expect(baseline.hashCode, equals(clone.hashCode));
      expect(baseline, isNot(equals(Object())));
      expect(baseline.copyWith(), equals(baseline));
      final wire = baseline.toWire();
      final decoded = ZfaFuzzRejection.fromWire(Map<String, Object?>.of(wire));
      expect(decoded.isOk, isTrue);
      expect(decoded.valueOrNull, equals(baseline));
      expect(decoded.getOrThrow().hashCode, equals(baseline.hashCode));
      final trusted = ZfaFuzzRejection.fromTrusted(
        index: 100,
        reason: 'reason-alpha-0',
      );
      expect(trusted, isA<ZfaFuzzRejection>());
      final rendered = baseline.toString();
      expect(rendered, contains('ZfaFuzzRejection'));
      expect(rendered, contains('index'));
      expect(rendered, contains('reason'));
    });
    test('resolves every declared JSON pointer', () {
      final lensIndex = ZfaFuzzRejection.resolvePath('/index');
      expect(lensIndex, isNotNull);
      expect(lensIndex!.path, equals('/index'));
      final lensReason = ZfaFuzzRejection.resolvePath('/reason');
      expect(lensReason, isNotNull);
      expect(lensReason!.path, equals('/reason'));
    });
    test('isolates every field in ==, hashCode and copyWith', () {
      final baseline = ZfaFuzzRejection.fromTrusted(
        index: 100,
        reason: 'reason-alpha-1',
      );
      final updated0 = baseline.copyWith(index: 200);
      expect(updated0.index, equals(200));
      expect(updated0, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated0)));
      expect(updated0 != baseline, isTrue);
      expect(baseline != updated0, isTrue);
      expect(updated0.hashCode, isNot(equals(baseline.hashCode)));
      final updated1 = baseline.copyWith(reason: 'reason-beta-2');
      expect(updated1.reason, equals('reason-beta-2'));
      expect(updated1, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated1)));
      expect(updated1 != baseline, isTrue);
      expect(baseline != updated1, isTrue);
      expect(updated1.hashCode, isNot(equals(baseline.hashCode)));
    });
    test('names the offending pointer on a bad wire field', () {
      final baseline = ZfaFuzzRejection.fromTrusted(
        index: 100,
        reason: 'reason-alpha-1',
      );
      final validWire = baseline.toWire();
      final bad0Wire = Map<String, Object?>.of(validWire);
      bad0Wire['index'] = Object();
      final bad0 = ZfaFuzzRejection.fromWire(bad0Wire);
      expect(bad0.isOk, isFalse);
      expect(bad0, isA<BoundaryErr<ZfaFuzzRejection>>());
      expect(
        (bad0 as BoundaryErr<ZfaFuzzRejection>).violations.any(
          (FieldViolation v) =>
              v.path == '/index' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad0.getOrThrow(), throwsStateError);
      final bad1Wire = Map<String, Object?>.of(validWire);
      bad1Wire['reason'] = Object();
      final bad1 = ZfaFuzzRejection.fromWire(bad1Wire);
      expect(bad1.isOk, isFalse);
      expect(bad1, isA<BoundaryErr<ZfaFuzzRejection>>());
      expect(
        (bad1 as BoundaryErr<ZfaFuzzRejection>).violations.any(
          (FieldViolation v) =>
              v.path == '/reason' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad1.getOrThrow(), throwsStateError);
    });
    test('describes every field with its own wire key and pointer', () {
      expect(ZfaFuzzRejectionFields.index.name, equals('index'));
      expect(ZfaFuzzRejectionFields.index.jsonKey, equals('index'));
      expect(ZfaFuzzRejectionFields.index.pointer, equals('/index'));
      expect(ZfaFuzzRejectionFields.reason.name, equals('reason'));
      expect(ZfaFuzzRejectionFields.reason.jsonKey, equals('reason'));
      expect(ZfaFuzzRejectionFields.reason.pointer, equals('/reason'));
      expect(ZfaFuzzRejectionFields.all.length, 2);
      expect(ZfaFuzzRejectionFields.all.first.name, equals('index'));
      expect(
        ZfaFuzzRejectionFields.all.map((f) => f.name).toSet(),
        equals(<String>{'index', 'reason'}),
      );
    });
    test('seeds deterministic, list-agreeing mock fixtures', () {
      final seededOnce = ZfaFuzzRejectionMockData.single(seed: 3);
      expect(seededOnce, equals(ZfaFuzzRejectionMockData.single(seed: 3)));
      final seededList = ZfaFuzzRejectionMockData.list(count: 4);
      expect(seededList.length, 4);
      expect(
        seededList.elementAt(0),
        equals(ZfaFuzzRejectionMockData.single(seed: 0)),
      );
      expect(
        seededList.elementAt(1),
        equals(ZfaFuzzRejectionMockData.single(seed: 1)),
      );
      expect(
        seededList.elementAt(2),
        equals(ZfaFuzzRejectionMockData.single(seed: 2)),
      );
      expect(
        seededList.elementAt(3),
        equals(ZfaFuzzRejectionMockData.single(seed: 3)),
      );
      expect(
        ZfaFuzzRejectionMockData.single(seed: 3),
        isNot(equals(ZfaFuzzRejectionMockData.single(seed: 9))),
      );
    });
  });
  group('ZfaFuzzReport generated contract', () {
    test('round-trips, compares structurally, and renders every field', () {
      final baseline = ZfaFuzzReport.fromTrusted(
        rows: <ZfaFuzzOutcome>[
          ZfaFuzzOutcome.fromTrusted(
            probe: ZfaFuzzCase.fromTrusted(
              id: 'id-alpha-3',
              pointer: 'pointer-alpha-4',
              category: 'category-alpha-5',
              wire: <String, Object?>{'wireKey-alpha-7': 'wireValue-alpha-8'},
              corpusIndex: 107,
            ),
            refused: true,
          ),
        ],
        rejected: <ZfaFuzzRejection>[
          ZfaFuzzRejection.fromTrusted(index: 103, reason: 'reason-alpha-4'),
        ],
        corpusSize: 102,
      );
      final clone = ZfaFuzzReport.fromTrusted(
        rows: <ZfaFuzzOutcome>[
          ZfaFuzzOutcome.fromTrusted(
            probe: ZfaFuzzCase.fromTrusted(
              id: 'id-alpha-3',
              pointer: 'pointer-alpha-4',
              category: 'category-alpha-5',
              wire: <String, Object?>{'wireKey-alpha-7': 'wireValue-alpha-8'},
              corpusIndex: 107,
            ),
            refused: true,
          ),
        ],
        rejected: <ZfaFuzzRejection>[
          ZfaFuzzRejection.fromTrusted(index: 103, reason: 'reason-alpha-4'),
        ],
        corpusSize: 102,
      );
      expect(baseline, equals(clone));
      expect(clone, equals(baseline));
      expect(baseline.hashCode, equals(clone.hashCode));
      expect(baseline, isNot(equals(Object())));
      expect(baseline.copyWith(), equals(baseline));
      final wire = baseline.toWire();
      final decoded = ZfaFuzzReport.fromWire(Map<String, Object?>.of(wire));
      expect(decoded.isOk, isTrue);
      expect(decoded.valueOrNull, equals(baseline));
      expect(decoded.getOrThrow().hashCode, equals(baseline.hashCode));
      final trusted = ZfaFuzzReport.fromTrusted(
        rows: <ZfaFuzzOutcome>[
          ZfaFuzzOutcome.fromTrusted(
            probe: ZfaFuzzCase.fromTrusted(
              id: 'id-alpha-3',
              pointer: 'pointer-alpha-4',
              category: 'category-alpha-5',
              wire: <String, Object?>{'wireKey-alpha-7': 'wireValue-alpha-8'},
              corpusIndex: 107,
            ),
            refused: true,
          ),
        ],
        rejected: <ZfaFuzzRejection>[
          ZfaFuzzRejection.fromTrusted(index: 102, reason: 'reason-alpha-3'),
        ],
        corpusSize: 100,
      );
      expect(trusted, isA<ZfaFuzzReport>());
      final rendered = baseline.toString();
      expect(rendered, contains('ZfaFuzzReport'));
      expect(rendered, contains('rows'));
      expect(rendered, contains('rejected'));
      expect(rendered, contains('corpusSize'));
    });
    test('resolves every declared JSON pointer', () {
      final lensRows = ZfaFuzzReport.resolvePath('/rows');
      expect(lensRows, isNotNull);
      expect(lensRows!.path, equals('/rows'));
      final lensRejected = ZfaFuzzReport.resolvePath('/rejected');
      expect(lensRejected, isNotNull);
      expect(lensRejected!.path, equals('/rejected'));
      final lensCorpusSize = ZfaFuzzReport.resolvePath('/corpusSize');
      expect(lensCorpusSize, isNotNull);
      expect(lensCorpusSize!.path, equals('/corpusSize'));
    });
    test('isolates every field in ==, hashCode and copyWith', () {
      final baseline = ZfaFuzzReport.fromTrusted(
        rows: <ZfaFuzzOutcome>[
          ZfaFuzzOutcome.fromTrusted(
            probe: ZfaFuzzCase.fromTrusted(
              id: 'id-alpha-3',
              pointer: 'pointer-alpha-4',
              category: 'category-alpha-5',
              wire: <String, Object?>{'wireKey-alpha-7': 'wireValue-alpha-8'},
              corpusIndex: 107,
            ),
            refused: true,
          ),
        ],
        rejected: <ZfaFuzzRejection>[
          ZfaFuzzRejection.fromTrusted(index: 103, reason: 'reason-alpha-4'),
        ],
        corpusSize: 102,
      );
      final updated0 = baseline.copyWith(
        rows: <ZfaFuzzOutcome>[
          ZfaFuzzOutcome.fromTrusted(
            probe: ZfaFuzzCase.fromTrusted(
              id: 'id-alpha-3',
              pointer: 'pointer-alpha-4',
              category: 'category-alpha-5',
              wire: <String, Object?>{'wireKey-alpha-7': 'wireValue-alpha-8'},
              corpusIndex: 107,
            ),
            refused: true,
          ),
          ZfaFuzzOutcome.fromTrusted(
            probe: ZfaFuzzCase.fromTrusted(
              id: 'id-beta-8',
              pointer: 'pointer-beta-9',
              category: 'category-beta-10',
              wire: <String, Object?>{'wireKey-alpha-11': 'wireValue-beta-13'},
              corpusIndex: 211,
            ),
            refused: false,
          ),
        ],
      );
      expect(
        updated0.rows,
        equals(<ZfaFuzzOutcome>[
          ZfaFuzzOutcome.fromTrusted(
            probe: ZfaFuzzCase.fromTrusted(
              id: 'id-alpha-3',
              pointer: 'pointer-alpha-4',
              category: 'category-alpha-5',
              wire: <String, Object?>{'wireKey-alpha-7': 'wireValue-alpha-8'},
              corpusIndex: 107,
            ),
            refused: true,
          ),
          ZfaFuzzOutcome.fromTrusted(
            probe: ZfaFuzzCase.fromTrusted(
              id: 'id-beta-8',
              pointer: 'pointer-beta-9',
              category: 'category-beta-10',
              wire: <String, Object?>{'wireKey-alpha-11': 'wireValue-beta-13'},
              corpusIndex: 211,
            ),
            refused: false,
          ),
        ]),
      );
      expect(updated0, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated0)));
      expect(updated0 != baseline, isTrue);
      expect(baseline != updated0, isTrue);
      expect(updated0.hashCode, isNot(equals(baseline.hashCode)));
      final updated1 = baseline.copyWith(
        rejected: <ZfaFuzzRejection>[
          ZfaFuzzRejection.fromTrusted(index: 103, reason: 'reason-alpha-4'),
          ZfaFuzzRejection.fromTrusted(index: 205, reason: 'reason-beta-7'),
        ],
      );
      expect(
        updated1.rejected,
        equals(<ZfaFuzzRejection>[
          ZfaFuzzRejection.fromTrusted(index: 103, reason: 'reason-alpha-4'),
          ZfaFuzzRejection.fromTrusted(index: 205, reason: 'reason-beta-7'),
        ]),
      );
      expect(updated1, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated1)));
      expect(updated1 != baseline, isTrue);
      expect(baseline != updated1, isTrue);
      expect(updated1.hashCode, isNot(equals(baseline.hashCode)));
      final updated2 = baseline.copyWith(corpusSize: 202);
      expect(updated2.corpusSize, equals(202));
      expect(updated2, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated2)));
      expect(updated2 != baseline, isTrue);
      expect(baseline != updated2, isTrue);
      expect(updated2.hashCode, isNot(equals(baseline.hashCode)));
    });
    test('names the offending pointer on a bad wire field', () {
      final baseline = ZfaFuzzReport.fromTrusted(
        rows: <ZfaFuzzOutcome>[
          ZfaFuzzOutcome.fromTrusted(
            probe: ZfaFuzzCase.fromTrusted(
              id: 'id-alpha-3',
              pointer: 'pointer-alpha-4',
              category: 'category-alpha-5',
              wire: <String, Object?>{'wireKey-alpha-7': 'wireValue-alpha-8'},
              corpusIndex: 107,
            ),
            refused: true,
          ),
        ],
        rejected: <ZfaFuzzRejection>[
          ZfaFuzzRejection.fromTrusted(index: 103, reason: 'reason-alpha-4'),
        ],
        corpusSize: 102,
      );
      final validWire = baseline.toWire();
      final bad0Wire = Map<String, Object?>.of(validWire);
      bad0Wire['rows'] = Object();
      final bad0 = ZfaFuzzReport.fromWire(bad0Wire);
      expect(bad0.isOk, isFalse);
      expect(bad0, isA<BoundaryErr<ZfaFuzzReport>>());
      expect(
        (bad0 as BoundaryErr<ZfaFuzzReport>).violations.any(
          (FieldViolation v) =>
              v.path == '/rows' && v.expected.isNotEmpty && v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad0.getOrThrow(), throwsStateError);
      final bad1Wire = Map<String, Object?>.of(validWire);
      bad1Wire['rejected'] = Object();
      final bad1 = ZfaFuzzReport.fromWire(bad1Wire);
      expect(bad1.isOk, isFalse);
      expect(bad1, isA<BoundaryErr<ZfaFuzzReport>>());
      expect(
        (bad1 as BoundaryErr<ZfaFuzzReport>).violations.any(
          (FieldViolation v) =>
              v.path == '/rejected' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad1.getOrThrow(), throwsStateError);
      final bad2Wire = Map<String, Object?>.of(validWire);
      bad2Wire['corpusSize'] = Object();
      final bad2 = ZfaFuzzReport.fromWire(bad2Wire);
      expect(bad2.isOk, isFalse);
      expect(bad2, isA<BoundaryErr<ZfaFuzzReport>>());
      expect(
        (bad2 as BoundaryErr<ZfaFuzzReport>).violations.any(
          (FieldViolation v) =>
              v.path == '/corpusSize' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad2.getOrThrow(), throwsStateError);
    });
    test('describes every field with its own wire key and pointer', () {
      expect(ZfaFuzzReportFields.rows.name, equals('rows'));
      expect(ZfaFuzzReportFields.rows.jsonKey, equals('rows'));
      expect(ZfaFuzzReportFields.rows.pointer, equals('/rows'));
      expect(ZfaFuzzReportFields.rejected.name, equals('rejected'));
      expect(ZfaFuzzReportFields.rejected.jsonKey, equals('rejected'));
      expect(ZfaFuzzReportFields.rejected.pointer, equals('/rejected'));
      expect(ZfaFuzzReportFields.corpusSize.name, equals('corpusSize'));
      expect(ZfaFuzzReportFields.corpusSize.jsonKey, equals('corpusSize'));
      expect(ZfaFuzzReportFields.corpusSize.pointer, equals('/corpusSize'));
      expect(ZfaFuzzReportFields.all.length, 3);
      expect(ZfaFuzzReportFields.all.first.name, equals('rows'));
      expect(
        ZfaFuzzReportFields.all.map((f) => f.name).toSet(),
        equals(<String>{'rows', 'rejected', 'corpusSize'}),
      );
    });
    test('seeds deterministic, list-agreeing mock fixtures', () {
      final seededOnce = ZfaFuzzReportMockData.single(seed: 3);
      expect(seededOnce, equals(ZfaFuzzReportMockData.single(seed: 3)));
      final seededList = ZfaFuzzReportMockData.list(count: 4);
      expect(seededList.length, 4);
      expect(
        seededList.elementAt(0),
        equals(ZfaFuzzReportMockData.single(seed: 0)),
      );
      expect(
        seededList.elementAt(1),
        equals(ZfaFuzzReportMockData.single(seed: 1)),
      );
      expect(
        seededList.elementAt(2),
        equals(ZfaFuzzReportMockData.single(seed: 2)),
      );
      expect(
        seededList.elementAt(3),
        equals(ZfaFuzzReportMockData.single(seed: 3)),
      );
      expect(
        ZfaFuzzReportMockData.single(seed: 3),
        isNot(equals(ZfaFuzzReportMockData.single(seed: 9))),
      );
    });
  });
}
