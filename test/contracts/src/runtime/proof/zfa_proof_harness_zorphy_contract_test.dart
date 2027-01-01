// GENERATED CONTRACT TEST - DO NOT MODIFY BY HAND.
// Kills ==, !=, hashCode, copyWith, toWire/fromWire BoundaryErr and resolvePath mutants in the generated part.

import 'package:test/test.dart';
import 'package:zorphy_annotation/zorphy_annotation.dart';
import 'package:zuraffa_core/src/runtime/proof/zfa_proof_harness.dart';

void main() {
  group('ZfaMutantRow generated contract', () {
    test('round-trips, compares structurally, and renders every field', () {
      final baseline = ZfaMutantRow.fromTrusted(
        id: 'id-alpha-0',
        description: 'description-alpha-1',
        killed: true,
      );
      final clone = ZfaMutantRow.fromTrusted(
        id: 'id-alpha-0',
        description: 'description-alpha-1',
        killed: true,
      );
      expect(baseline, equals(clone));
      expect(clone, equals(baseline));
      expect(baseline.hashCode, equals(clone.hashCode));
      expect(baseline, isNot(equals(Object())));
      expect(baseline.copyWith(), equals(baseline));
      final wire = baseline.toWire();
      final decoded = ZfaMutantRow.fromWire(Map<String, Object?>.of(wire));
      expect(decoded.isOk, isTrue);
      expect(decoded.valueOrNull, equals(baseline));
      expect(decoded.getOrThrow().hashCode, equals(baseline.hashCode));
      final trusted = ZfaMutantRow.fromTrusted(
        id: 'id-alpha-0',
        description: 'description-alpha-0',
        killed: true,
      );
      expect(trusted, isA<ZfaMutantRow>());
      final rendered = baseline.toString();
      expect(rendered, contains('ZfaMutantRow'));
      expect(rendered, contains('id'));
      expect(rendered, contains('description'));
      expect(rendered, contains('killed'));
    });
    test('resolves every declared JSON pointer', () {
      final lensId = ZfaMutantRow.resolvePath('/id');
      expect(lensId, isNotNull);
      expect(lensId!.path, equals('/id'));
      final lensDescription = ZfaMutantRow.resolvePath('/description');
      expect(lensDescription, isNotNull);
      expect(lensDescription!.path, equals('/description'));
      final lensKilled = ZfaMutantRow.resolvePath('/killed');
      expect(lensKilled, isNotNull);
      expect(lensKilled!.path, equals('/killed'));
    });
    test('isolates every field in ==, hashCode and copyWith', () {
      final baseline = ZfaMutantRow.fromTrusted(
        id: 'id-alpha-0',
        description: 'description-alpha-1',
        killed: true,
      );
      final updated0 = baseline.copyWith(id: 'id-beta-1');
      expect(updated0.id, equals('id-beta-1'));
      expect(updated0, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated0)));
      expect(updated0 != baseline, isTrue);
      expect(baseline != updated0, isTrue);
      expect(updated0.hashCode, isNot(equals(baseline.hashCode)));
      final updated1 = baseline.copyWith(description: 'description-beta-2');
      expect(updated1.description, equals('description-beta-2'));
      expect(updated1, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated1)));
      expect(updated1 != baseline, isTrue);
      expect(baseline != updated1, isTrue);
      expect(updated1.hashCode, isNot(equals(baseline.hashCode)));
      final updated2 = baseline.copyWith(killed: false);
      expect(updated2.killed, equals(false));
      expect(updated2, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated2)));
      expect(updated2 != baseline, isTrue);
      expect(baseline != updated2, isTrue);
      expect(updated2.hashCode, isNot(equals(baseline.hashCode)));
    });
    test('names the offending pointer on a bad wire field', () {
      final baseline = ZfaMutantRow.fromTrusted(
        id: 'id-alpha-0',
        description: 'description-alpha-1',
        killed: true,
      );
      final validWire = baseline.toWire();
      final bad0Wire = Map<String, Object?>.of(validWire);
      bad0Wire['id'] = Object();
      final bad0 = ZfaMutantRow.fromWire(bad0Wire);
      expect(bad0.isOk, isFalse);
      expect(bad0, isA<BoundaryErr<ZfaMutantRow>>());
      expect(
        (bad0 as BoundaryErr<ZfaMutantRow>).violations.any(
          (FieldViolation v) =>
              v.path == '/id' && v.expected.isNotEmpty && v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad0.getOrThrow(), throwsStateError);
      final bad1Wire = Map<String, Object?>.of(validWire);
      bad1Wire['description'] = Object();
      final bad1 = ZfaMutantRow.fromWire(bad1Wire);
      expect(bad1.isOk, isFalse);
      expect(bad1, isA<BoundaryErr<ZfaMutantRow>>());
      expect(
        (bad1 as BoundaryErr<ZfaMutantRow>).violations.any(
          (FieldViolation v) =>
              v.path == '/description' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad1.getOrThrow(), throwsStateError);
      final bad2Wire = Map<String, Object?>.of(validWire);
      bad2Wire['killed'] = Object();
      final bad2 = ZfaMutantRow.fromWire(bad2Wire);
      expect(bad2.isOk, isFalse);
      expect(bad2, isA<BoundaryErr<ZfaMutantRow>>());
      expect(
        (bad2 as BoundaryErr<ZfaMutantRow>).violations.any(
          (FieldViolation v) =>
              v.path == '/killed' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad2.getOrThrow(), throwsStateError);
    });
    test('describes every field with its own wire key and pointer', () {
      expect(ZfaMutantRowFields.id.name, equals('id'));
      expect(ZfaMutantRowFields.id.jsonKey, equals('id'));
      expect(ZfaMutantRowFields.id.pointer, equals('/id'));
      expect(ZfaMutantRowFields.description.name, equals('description'));
      expect(ZfaMutantRowFields.description.jsonKey, equals('description'));
      expect(ZfaMutantRowFields.description.pointer, equals('/description'));
      expect(ZfaMutantRowFields.killed.name, equals('killed'));
      expect(ZfaMutantRowFields.killed.jsonKey, equals('killed'));
      expect(ZfaMutantRowFields.killed.pointer, equals('/killed'));
      expect(ZfaMutantRowFields.all.length, 3);
      expect(ZfaMutantRowFields.all.first.name, equals('id'));
      expect(
        ZfaMutantRowFields.all.map((f) => f.name).toSet(),
        equals(<String>{'id', 'description', 'killed'}),
      );
    });
    test('seeds deterministic, list-agreeing mock fixtures', () {
      final seededOnce = ZfaMutantRowMockData.single(seed: 3);
      expect(seededOnce, equals(ZfaMutantRowMockData.single(seed: 3)));
      final seededList = ZfaMutantRowMockData.list(count: 4);
      expect(seededList.length, 4);
      expect(
        seededList.elementAt(0),
        equals(ZfaMutantRowMockData.single(seed: 0)),
      );
      expect(
        seededList.elementAt(1),
        equals(ZfaMutantRowMockData.single(seed: 1)),
      );
      expect(
        seededList.elementAt(2),
        equals(ZfaMutantRowMockData.single(seed: 2)),
      );
      expect(
        seededList.elementAt(3),
        equals(ZfaMutantRowMockData.single(seed: 3)),
      );
      expect(
        ZfaMutantRowMockData.single(seed: 3),
        isNot(equals(ZfaMutantRowMockData.single(seed: 9))),
      );
    });
  });
  group('ZfaProofReport generated contract', () {
    test('round-trips, compares structurally, and renders every field', () {
      final baseline = ZfaProofReport.fromTrusted(
        mutants: <ZfaMutantRow>[
          ZfaMutantRow.fromTrusted(
            id: 'id-alpha-2',
            description: 'description-alpha-3',
            killed: true,
          ),
        ],
      );
      final clone = ZfaProofReport.fromTrusted(
        mutants: <ZfaMutantRow>[
          ZfaMutantRow.fromTrusted(
            id: 'id-alpha-2',
            description: 'description-alpha-3',
            killed: true,
          ),
        ],
      );
      expect(baseline, equals(clone));
      expect(clone, equals(baseline));
      expect(baseline.hashCode, equals(clone.hashCode));
      expect(baseline, isNot(equals(Object())));
      expect(baseline.copyWith(), equals(baseline));
      final wire = baseline.toWire();
      final decoded = ZfaProofReport.fromWire(Map<String, Object?>.of(wire));
      expect(decoded.isOk, isTrue);
      expect(decoded.valueOrNull, equals(baseline));
      expect(decoded.getOrThrow().hashCode, equals(baseline.hashCode));
      final trusted = ZfaProofReport.fromTrusted(
        mutants: <ZfaMutantRow>[
          ZfaMutantRow.fromTrusted(
            id: 'id-alpha-2',
            description: 'description-alpha-3',
            killed: true,
          ),
        ],
      );
      expect(trusted, isA<ZfaProofReport>());
      final rendered = baseline.toString();
      expect(rendered, contains('ZfaProofReport'));
      expect(rendered, contains('mutants'));
    });
    test('resolves every declared JSON pointer', () {
      final lensMutants = ZfaProofReport.resolvePath('/mutants');
      expect(lensMutants, isNotNull);
      expect(lensMutants!.path, equals('/mutants'));
    });
    test('isolates every field in ==, hashCode and copyWith', () {
      final baseline = ZfaProofReport.fromTrusted(
        mutants: <ZfaMutantRow>[
          ZfaMutantRow.fromTrusted(
            id: 'id-alpha-2',
            description: 'description-alpha-3',
            killed: true,
          ),
        ],
      );
      final updated0 = baseline.copyWith(
        mutants: <ZfaMutantRow>[
          ZfaMutantRow.fromTrusted(
            id: 'id-alpha-2',
            description: 'description-alpha-3',
            killed: true,
          ),
          ZfaMutantRow.fromTrusted(
            id: 'id-beta-5',
            description: 'description-beta-6',
            killed: false,
          ),
        ],
      );
      expect(
        updated0.mutants,
        equals(<ZfaMutantRow>[
          ZfaMutantRow.fromTrusted(
            id: 'id-alpha-2',
            description: 'description-alpha-3',
            killed: true,
          ),
          ZfaMutantRow.fromTrusted(
            id: 'id-beta-5',
            description: 'description-beta-6',
            killed: false,
          ),
        ]),
      );
      expect(updated0, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated0)));
      expect(updated0 != baseline, isTrue);
      expect(baseline != updated0, isTrue);
      expect(updated0.hashCode, isNot(equals(baseline.hashCode)));
    });
    test('names the offending pointer on a bad wire field', () {
      final baseline = ZfaProofReport.fromTrusted(
        mutants: <ZfaMutantRow>[
          ZfaMutantRow.fromTrusted(
            id: 'id-alpha-2',
            description: 'description-alpha-3',
            killed: true,
          ),
        ],
      );
      final validWire = baseline.toWire();
      final bad0Wire = Map<String, Object?>.of(validWire);
      bad0Wire['mutants'] = Object();
      final bad0 = ZfaProofReport.fromWire(bad0Wire);
      expect(bad0.isOk, isFalse);
      expect(bad0, isA<BoundaryErr<ZfaProofReport>>());
      expect(
        (bad0 as BoundaryErr<ZfaProofReport>).violations.any(
          (FieldViolation v) =>
              v.path == '/mutants' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad0.getOrThrow(), throwsStateError);
    });
    test('describes every field with its own wire key and pointer', () {
      expect(ZfaProofReportFields.mutants.name, equals('mutants'));
      expect(ZfaProofReportFields.mutants.jsonKey, equals('mutants'));
      expect(ZfaProofReportFields.mutants.pointer, equals('/mutants'));
      expect(ZfaProofReportFields.all.length, 1);
      expect(ZfaProofReportFields.all.first.name, equals('mutants'));
      expect(
        ZfaProofReportFields.all.map((f) => f.name).toSet(),
        equals(<String>{'mutants'}),
      );
    });
    test('seeds deterministic, list-agreeing mock fixtures', () {
      final seededOnce = ZfaProofReportMockData.single(seed: 3);
      expect(seededOnce, equals(ZfaProofReportMockData.single(seed: 3)));
      final seededList = ZfaProofReportMockData.list(count: 4);
      expect(seededList.length, 4);
      expect(
        seededList.elementAt(0),
        equals(ZfaProofReportMockData.single(seed: 0)),
      );
      expect(
        seededList.elementAt(1),
        equals(ZfaProofReportMockData.single(seed: 1)),
      );
      expect(
        seededList.elementAt(2),
        equals(ZfaProofReportMockData.single(seed: 2)),
      );
      expect(
        seededList.elementAt(3),
        equals(ZfaProofReportMockData.single(seed: 3)),
      );
    });
  });
}
