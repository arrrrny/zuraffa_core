// GENERATED CONTRACT TEST - DO NOT MODIFY BY HAND.
// Kills ==, !=, hashCode, copyWith, toWire/fromWire BoundaryErr and resolvePath mutants in the generated part.

import 'package:test/test.dart';
import 'package:zorphy_annotation/zorphy_annotation.dart';
import 'package:zuraffa_core/src/runtime/context/zfa_principal.dart';

void main() {
  group('ZfaPrincipal generated contract', () {
    test('round-trips, compares structurally, and renders every field', () {
      final baseline = ZfaPrincipal.fromTrusted(
        id: 'id-alpha-0',
        kind: ZfaPrincipalKind.anonymous,
        scopes: <String>['scopesItem-alpha-3'],
      );
      final clone = ZfaPrincipal.fromTrusted(
        id: 'id-alpha-0',
        kind: ZfaPrincipalKind.anonymous,
        scopes: <String>['scopesItem-alpha-3'],
      );
      expect(baseline, equals(clone));
      expect(clone, equals(baseline));
      expect(baseline.hashCode, equals(clone.hashCode));
      expect(baseline, isNot(equals(Object())));
      expect(baseline.copyWith(), equals(baseline));
      final wire = baseline.toWire();
      final decoded = ZfaPrincipal.fromWire(Map<String, Object?>.of(wire));
      expect(decoded.isOk, isTrue);
      expect(decoded.valueOrNull, equals(baseline));
      expect(decoded.getOrThrow().hashCode, equals(baseline.hashCode));
      final trusted = ZfaPrincipal.fromTrusted(
        id: 'id-alpha-0',
        kind: ZfaPrincipalKind.anonymous,
        scopes: <String>['scopesItem-alpha-1'],
      );
      expect(trusted, isA<ZfaPrincipal>());
      final rendered = baseline.toString();
      expect(rendered, contains('ZfaPrincipal'));
      expect(rendered, contains('id'));
      expect(rendered, contains('kind'));
      expect(rendered, contains('scopes'));
    });
    test('resolves every declared JSON pointer', () {
      final lensId = ZfaPrincipal.resolvePath('/id');
      expect(lensId, isNotNull);
      expect(lensId!.path, equals('/id'));
      final lensKind = ZfaPrincipal.resolvePath('/kind');
      expect(lensKind, isNotNull);
      expect(lensKind!.path, equals('/kind'));
      final lensScopes = ZfaPrincipal.resolvePath('/scopes');
      expect(lensScopes, isNotNull);
      expect(lensScopes!.path, equals('/scopes'));
    });
    test('isolates every field in ==, hashCode and copyWith', () {
      final baseline = ZfaPrincipal.fromTrusted(
        id: 'id-alpha-0',
        kind: ZfaPrincipalKind.anonymous,
        scopes: <String>['scopesItem-alpha-3'],
      );
      final updated0 = baseline.copyWith(id: 'id-beta-1');
      expect(updated0.id, equals('id-beta-1'));
      expect(updated0, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated0)));
      expect(updated0 != baseline, isTrue);
      expect(baseline != updated0, isTrue);
      expect(updated0.hashCode, isNot(equals(baseline.hashCode)));
      final updated1 = baseline.copyWith(kind: ZfaPrincipalKind.authenticated);
      expect(updated1.kind, equals(ZfaPrincipalKind.authenticated));
      expect(updated1, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated1)));
      expect(updated1 != baseline, isTrue);
      expect(baseline != updated1, isTrue);
      expect(updated1.hashCode, isNot(equals(baseline.hashCode)));
      final updated2 = baseline.copyWith(
        scopes: <String>['scopesItem-alpha-3', 'scopesItem-beta-4'],
      );
      expect(
        updated2.scopes,
        equals(<String>['scopesItem-alpha-3', 'scopesItem-beta-4']),
      );
      expect(updated2, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated2)));
      expect(updated2 != baseline, isTrue);
      expect(baseline != updated2, isTrue);
      expect(updated2.hashCode, isNot(equals(baseline.hashCode)));
    });
    test('names the offending pointer on a bad wire field', () {
      final baseline = ZfaPrincipal.fromTrusted(
        id: 'id-alpha-0',
        kind: ZfaPrincipalKind.anonymous,
        scopes: <String>['scopesItem-alpha-3'],
      );
      final validWire = baseline.toWire();
      final bad0Wire = Map<String, Object?>.of(validWire);
      bad0Wire['id'] = Object();
      final bad0 = ZfaPrincipal.fromWire(bad0Wire);
      expect(bad0.isOk, isFalse);
      expect(bad0, isA<BoundaryErr<ZfaPrincipal>>());
      expect(
        (bad0 as BoundaryErr<ZfaPrincipal>).violations.any(
          (FieldViolation v) =>
              v.path == '/id' && v.expected.isNotEmpty && v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad0.getOrThrow(), throwsStateError);
      final bad1Wire = Map<String, Object?>.of(validWire);
      bad1Wire['kind'] = Object();
      final bad1 = ZfaPrincipal.fromWire(bad1Wire);
      expect(bad1.isOk, isFalse);
      expect(bad1, isA<BoundaryErr<ZfaPrincipal>>());
      expect(
        (bad1 as BoundaryErr<ZfaPrincipal>).violations.any(
          (FieldViolation v) =>
              v.path == '/kind' && v.expected.isNotEmpty && v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad1.getOrThrow(), throwsStateError);
      final bad2Wire = Map<String, Object?>.of(validWire);
      bad2Wire['scopes'] = Object();
      final bad2 = ZfaPrincipal.fromWire(bad2Wire);
      expect(bad2.isOk, isFalse);
      expect(bad2, isA<BoundaryErr<ZfaPrincipal>>());
      expect(
        (bad2 as BoundaryErr<ZfaPrincipal>).violations.any(
          (FieldViolation v) =>
              v.path == '/scopes' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad2.getOrThrow(), throwsStateError);
    });
    test('describes every field with its own wire key and pointer', () {
      expect(ZfaPrincipalFields.id.name, equals('id'));
      expect(ZfaPrincipalFields.id.jsonKey, equals('id'));
      expect(ZfaPrincipalFields.id.pointer, equals('/id'));
      expect(ZfaPrincipalFields.kind.name, equals('kind'));
      expect(ZfaPrincipalFields.kind.jsonKey, equals('kind'));
      expect(ZfaPrincipalFields.kind.pointer, equals('/kind'));
      expect(ZfaPrincipalFields.scopes.name, equals('scopes'));
      expect(ZfaPrincipalFields.scopes.jsonKey, equals('scopes'));
      expect(ZfaPrincipalFields.scopes.pointer, equals('/scopes'));
      expect(ZfaPrincipalFields.all.length, 3);
      expect(ZfaPrincipalFields.all.first.name, equals('id'));
      expect(
        ZfaPrincipalFields.all.map((f) => f.name).toSet(),
        equals(<String>{'id', 'kind', 'scopes'}),
      );
    });
    test('seeds deterministic, list-agreeing mock fixtures', () {
      final seededOnce = ZfaPrincipalMockData.single(seed: 3);
      expect(seededOnce, equals(ZfaPrincipalMockData.single(seed: 3)));
      final seededList = ZfaPrincipalMockData.list(count: 4);
      expect(seededList.length, 4);
      expect(
        seededList.elementAt(0),
        equals(ZfaPrincipalMockData.single(seed: 0)),
      );
      expect(
        seededList.elementAt(1),
        equals(ZfaPrincipalMockData.single(seed: 1)),
      );
      expect(
        seededList.elementAt(2),
        equals(ZfaPrincipalMockData.single(seed: 2)),
      );
      expect(
        seededList.elementAt(3),
        equals(ZfaPrincipalMockData.single(seed: 3)),
      );
      expect(
        ZfaPrincipalMockData.single(seed: 3),
        isNot(equals(ZfaPrincipalMockData.single(seed: 9))),
      );
    });
  });
}
