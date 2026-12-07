// GENERATED CONTRACT TEST - DO NOT MODIFY BY HAND.
// Kills ==, !=, hashCode, copyWith, toWire/fromWire BoundaryErr and resolvePath mutants in the generated part.

import 'package:test/test.dart';
import 'package:zorphy_annotation/zorphy_annotation.dart';
import 'package:zuraffa_core/src/durable/cache/cache_policy.dart';

void main() {
  group('CachePolicy union contract', () {
    test('rejects a missing or unknown `kind` discriminator', () {
      final validWire = NoCachePolicy.fromTrusted().toWire();
      final missingDiscWire = Map<String, Object?>.of(validWire);
      missingDiscWire.remove('kind');
      final missingDisc = CachePolicy.fromWire(missingDiscWire);
      expect(missingDisc.isOk, isFalse);
      expect(missingDisc, isA<BoundaryErr<CachePolicy>>());
      expect(
        (missingDisc as BoundaryErr<CachePolicy>).violations.any(
          (FieldViolation v) =>
              v.path == '/kind' && v.expected.isNotEmpty && v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => missingDisc.getOrThrow(), throwsStateError);
      final unknownDiscWire = Map<String, Object?>.of(validWire);
      unknownDiscWire['kind'] = '__unknown_variant__';
      final unknownDisc = CachePolicy.fromWire(unknownDiscWire);
      expect(unknownDisc.isOk, isFalse);
      expect(unknownDisc, isA<BoundaryErr<CachePolicy>>());
      expect(
        (unknownDisc as BoundaryErr<CachePolicy>).violations.any(
          (FieldViolation v) =>
              v.path == '/kind' && v.expected.isNotEmpty && v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => unknownDisc.getOrThrow(), throwsStateError);
      final variant0 = NoCachePolicy.fromTrusted();
      final variant1 = CacheFirstPolicy.fromTrusted();
      final variant2 = NetworkFirstPolicy.fromTrusted();
      final variant3 = StaleWhileRevalidatePolicy.fromTrusted(
        maxAge: Duration(seconds: 45),
      );
      expect(variant0, isNot(equals(variant1)));
      expect(variant0, isNot(equals(variant2)));
      expect(variant0, isNot(equals(variant3)));
      expect(variant1, isNot(equals(variant2)));
      expect(variant1, isNot(equals(variant3)));
      expect(variant2, isNot(equals(variant3)));
    });
  });
  group('NoCachePolicy generated contract', () {
    test('round-trips, compares structurally, and renders every field', () {
      final baseline = NoCachePolicy.fromTrusted();
      final clone = NoCachePolicy.fromTrusted();
      expect(baseline, equals(clone));
      expect(clone, equals(baseline));
      expect(baseline.hashCode, equals(clone.hashCode));
      expect(baseline, isNot(equals(Object())));
      expect(baseline.copyWith(), equals(baseline));
      final wire = baseline.toWire();
      final decoded = NoCachePolicy.fromWire(Map<String, Object?>.of(wire));
      expect(decoded.isOk, isTrue);
      expect(decoded.valueOrNull, equals(baseline));
      expect(decoded.getOrThrow().hashCode, equals(baseline.hashCode));
      final trusted = NoCachePolicy.fromTrusted();
      expect(trusted, isA<NoCachePolicy>());
      final rendered = baseline.toString();
      expect(rendered, contains('NoCachePolicy'));
    });
  });
  group('CacheFirstPolicy generated contract', () {
    test('round-trips, compares structurally, and renders every field', () {
      final baseline = CacheFirstPolicy.fromTrusted();
      final clone = CacheFirstPolicy.fromTrusted();
      expect(baseline, equals(clone));
      expect(clone, equals(baseline));
      expect(baseline.hashCode, equals(clone.hashCode));
      expect(baseline, isNot(equals(Object())));
      expect(baseline.copyWith(), equals(baseline));
      final wire = baseline.toWire();
      final decoded = CacheFirstPolicy.fromWire(Map<String, Object?>.of(wire));
      expect(decoded.isOk, isTrue);
      expect(decoded.valueOrNull, equals(baseline));
      expect(decoded.getOrThrow().hashCode, equals(baseline.hashCode));
      final trusted = CacheFirstPolicy.fromTrusted();
      expect(trusted, isA<CacheFirstPolicy>());
      final rendered = baseline.toString();
      expect(rendered, contains('CacheFirstPolicy'));
      expect(rendered, contains('ttl'));
    });
    test('resolves every declared JSON pointer', () {
      final lensTtl = CacheFirstPolicy.resolvePath('/ttl');
      expect(lensTtl, isNotNull);
      expect(lensTtl!.path, equals('/ttl'));
    });
    test('isolates every field in ==, hashCode and copyWith', () {
      final baseline = CacheFirstPolicy.fromTrusted();
      final updated0 = baseline.copyWith(ttl: Duration(seconds: 90));
      expect(updated0.ttl, equals(Duration(seconds: 90)));
      expect(updated0, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated0)));
      expect(updated0 != baseline, isTrue);
      expect(baseline != updated0, isTrue);
      expect(updated0.hashCode, isNot(equals(baseline.hashCode)));
      final cleared0 = updated0.copyWith(ttl: null);
      expect(cleared0.ttl, isNull);
      expect(cleared0 != updated0, isTrue);
      expect(cleared0, isNot(equals(updated0)));
    });
    test('names the offending pointer on a bad wire field', () {
      final baseline = CacheFirstPolicy.fromTrusted();
      final validWire = baseline.toWire();
      final bad0Wire = Map<String, Object?>.of(validWire);
      bad0Wire['ttl'] = Object();
      final bad0 = CacheFirstPolicy.fromWire(bad0Wire);
      expect(bad0.isOk, isFalse);
      expect(bad0, isA<BoundaryErr<CacheFirstPolicy>>());
      expect(
        (bad0 as BoundaryErr<CacheFirstPolicy>).violations.any(
          (FieldViolation v) =>
              v.path == '/ttl' && v.expected.isNotEmpty && v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad0.getOrThrow(), throwsStateError);
      final omittedNullable_0Wire = Map<String, Object?>.of(validWire);
      omittedNullable_0Wire.remove('ttl');
      final omittedNullable_0 = CacheFirstPolicy.fromWire(
        omittedNullable_0Wire,
      );
      expect(omittedNullable_0.isOk, isTrue);
      expect(omittedNullable_0.valueOrNull?.ttl, isNull);
      final nullNullable_0Wire = Map<String, Object?>.of(validWire);
      nullNullable_0Wire['ttl'] = null;
      final nullNullable_0 = CacheFirstPolicy.fromWire(nullNullable_0Wire);
      expect(nullNullable_0.isOk, isTrue);
      expect(nullNullable_0.valueOrNull?.ttl, isNull);
    });
  });
  group('NetworkFirstPolicy generated contract', () {
    test('round-trips, compares structurally, and renders every field', () {
      final baseline = NetworkFirstPolicy.fromTrusted();
      final clone = NetworkFirstPolicy.fromTrusted();
      expect(baseline, equals(clone));
      expect(clone, equals(baseline));
      expect(baseline.hashCode, equals(clone.hashCode));
      expect(baseline, isNot(equals(Object())));
      expect(baseline.copyWith(), equals(baseline));
      final wire = baseline.toWire();
      final decoded = NetworkFirstPolicy.fromWire(
        Map<String, Object?>.of(wire),
      );
      expect(decoded.isOk, isTrue);
      expect(decoded.valueOrNull, equals(baseline));
      expect(decoded.getOrThrow().hashCode, equals(baseline.hashCode));
      final trusted = NetworkFirstPolicy.fromTrusted();
      expect(trusted, isA<NetworkFirstPolicy>());
      final rendered = baseline.toString();
      expect(rendered, contains('NetworkFirstPolicy'));
      expect(rendered, contains('ttl'));
    });
    test('resolves every declared JSON pointer', () {
      final lensTtl = NetworkFirstPolicy.resolvePath('/ttl');
      expect(lensTtl, isNotNull);
      expect(lensTtl!.path, equals('/ttl'));
    });
    test('isolates every field in ==, hashCode and copyWith', () {
      final baseline = NetworkFirstPolicy.fromTrusted();
      final updated0 = baseline.copyWith(ttl: Duration(seconds: 90));
      expect(updated0.ttl, equals(Duration(seconds: 90)));
      expect(updated0, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated0)));
      expect(updated0 != baseline, isTrue);
      expect(baseline != updated0, isTrue);
      expect(updated0.hashCode, isNot(equals(baseline.hashCode)));
      final cleared0 = updated0.copyWith(ttl: null);
      expect(cleared0.ttl, isNull);
      expect(cleared0 != updated0, isTrue);
      expect(cleared0, isNot(equals(updated0)));
    });
    test('names the offending pointer on a bad wire field', () {
      final baseline = NetworkFirstPolicy.fromTrusted();
      final validWire = baseline.toWire();
      final bad0Wire = Map<String, Object?>.of(validWire);
      bad0Wire['ttl'] = Object();
      final bad0 = NetworkFirstPolicy.fromWire(bad0Wire);
      expect(bad0.isOk, isFalse);
      expect(bad0, isA<BoundaryErr<NetworkFirstPolicy>>());
      expect(
        (bad0 as BoundaryErr<NetworkFirstPolicy>).violations.any(
          (FieldViolation v) =>
              v.path == '/ttl' && v.expected.isNotEmpty && v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad0.getOrThrow(), throwsStateError);
      final omittedNullable_0Wire = Map<String, Object?>.of(validWire);
      omittedNullable_0Wire.remove('ttl');
      final omittedNullable_0 = NetworkFirstPolicy.fromWire(
        omittedNullable_0Wire,
      );
      expect(omittedNullable_0.isOk, isTrue);
      expect(omittedNullable_0.valueOrNull?.ttl, isNull);
      final nullNullable_0Wire = Map<String, Object?>.of(validWire);
      nullNullable_0Wire['ttl'] = null;
      final nullNullable_0 = NetworkFirstPolicy.fromWire(nullNullable_0Wire);
      expect(nullNullable_0.isOk, isTrue);
      expect(nullNullable_0.valueOrNull?.ttl, isNull);
    });
  });
  group('StaleWhileRevalidatePolicy generated contract', () {
    test('round-trips, compares structurally, and renders every field', () {
      final baseline = StaleWhileRevalidatePolicy.fromTrusted(
        maxAge: Duration(seconds: 15),
      );
      final clone = StaleWhileRevalidatePolicy.fromTrusted(
        maxAge: Duration(seconds: 15),
      );
      expect(baseline, equals(clone));
      expect(clone, equals(baseline));
      expect(baseline.hashCode, equals(clone.hashCode));
      expect(baseline, isNot(equals(Object())));
      expect(baseline.copyWith(), equals(baseline));
      final wire = baseline.toWire();
      final decoded = StaleWhileRevalidatePolicy.fromWire(
        Map<String, Object?>.of(wire),
      );
      expect(decoded.isOk, isTrue);
      expect(decoded.valueOrNull, equals(baseline));
      expect(decoded.getOrThrow().hashCode, equals(baseline.hashCode));
      final trusted = StaleWhileRevalidatePolicy.fromTrusted(
        maxAge: Duration(seconds: 15),
      );
      expect(trusted, isA<StaleWhileRevalidatePolicy>());
      final rendered = baseline.toString();
      expect(rendered, contains('StaleWhileRevalidatePolicy'));
      expect(rendered, contains('maxAge'));
    });
    test('resolves every declared JSON pointer', () {
      final lensMaxAge = StaleWhileRevalidatePolicy.resolvePath('/maxAge');
      expect(lensMaxAge, isNotNull);
      expect(lensMaxAge!.path, equals('/maxAge'));
    });
    test('isolates every field in ==, hashCode and copyWith', () {
      final baseline = StaleWhileRevalidatePolicy.fromTrusted(
        maxAge: Duration(seconds: 15),
      );
      final updated0 = baseline.copyWith(maxAge: Duration(seconds: 90));
      expect(updated0.maxAge, equals(Duration(seconds: 90)));
      expect(updated0, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated0)));
      expect(updated0 != baseline, isTrue);
      expect(baseline != updated0, isTrue);
      expect(updated0.hashCode, isNot(equals(baseline.hashCode)));
    });
    test('names the offending pointer on a bad wire field', () {
      final baseline = StaleWhileRevalidatePolicy.fromTrusted(
        maxAge: Duration(seconds: 15),
      );
      final validWire = baseline.toWire();
      final bad0Wire = Map<String, Object?>.of(validWire);
      bad0Wire['maxAge'] = Object();
      final bad0 = StaleWhileRevalidatePolicy.fromWire(bad0Wire);
      expect(bad0.isOk, isFalse);
      expect(bad0, isA<BoundaryErr<StaleWhileRevalidatePolicy>>());
      expect(
        (bad0 as BoundaryErr<StaleWhileRevalidatePolicy>).violations.any(
          (FieldViolation v) =>
              v.path == '/maxAge' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad0.getOrThrow(), throwsStateError);
    });
  });
  group('NoCachePolicy generated contract', () {
    test('round-trips, compares structurally, and renders every field', () {
      final baseline = NoCachePolicy.fromTrusted();
      final clone = NoCachePolicy.fromTrusted();
      expect(baseline, equals(clone));
      expect(clone, equals(baseline));
      expect(baseline.hashCode, equals(clone.hashCode));
      expect(baseline, isNot(equals(Object())));
      expect(baseline.copyWith(), equals(baseline));
      final wire = baseline.toWire();
      final decoded = NoCachePolicy.fromWire(Map<String, Object?>.of(wire));
      expect(decoded.isOk, isTrue);
      expect(decoded.valueOrNull, equals(baseline));
      expect(decoded.getOrThrow().hashCode, equals(baseline.hashCode));
      final trusted = NoCachePolicy.fromTrusted();
      expect(trusted, isA<NoCachePolicy>());
      final rendered = baseline.toString();
      expect(rendered, contains('NoCachePolicy'));
    });
  });
  group('CacheFirstPolicy generated contract', () {
    test('round-trips, compares structurally, and renders every field', () {
      final baseline = CacheFirstPolicy.fromTrusted();
      final clone = CacheFirstPolicy.fromTrusted();
      expect(baseline, equals(clone));
      expect(clone, equals(baseline));
      expect(baseline.hashCode, equals(clone.hashCode));
      expect(baseline, isNot(equals(Object())));
      expect(baseline.copyWith(), equals(baseline));
      final wire = baseline.toWire();
      final decoded = CacheFirstPolicy.fromWire(Map<String, Object?>.of(wire));
      expect(decoded.isOk, isTrue);
      expect(decoded.valueOrNull, equals(baseline));
      expect(decoded.getOrThrow().hashCode, equals(baseline.hashCode));
      final trusted = CacheFirstPolicy.fromTrusted();
      expect(trusted, isA<CacheFirstPolicy>());
      final rendered = baseline.toString();
      expect(rendered, contains('CacheFirstPolicy'));
      expect(rendered, contains('ttl'));
    });
    test('resolves every declared JSON pointer', () {
      final lensTtl = CacheFirstPolicy.resolvePath('/ttl');
      expect(lensTtl, isNotNull);
      expect(lensTtl!.path, equals('/ttl'));
    });
    test('isolates every field in ==, hashCode and copyWith', () {
      final baseline = CacheFirstPolicy.fromTrusted();
      final updated0 = baseline.copyWith(ttl: Duration(seconds: 90));
      expect(updated0.ttl, equals(Duration(seconds: 90)));
      expect(updated0, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated0)));
      expect(updated0 != baseline, isTrue);
      expect(baseline != updated0, isTrue);
      expect(updated0.hashCode, isNot(equals(baseline.hashCode)));
      final cleared0 = updated0.copyWith(ttl: null);
      expect(cleared0.ttl, isNull);
      expect(cleared0 != updated0, isTrue);
      expect(cleared0, isNot(equals(updated0)));
    });
    test('names the offending pointer on a bad wire field', () {
      final baseline = CacheFirstPolicy.fromTrusted();
      final validWire = baseline.toWire();
      final bad0Wire = Map<String, Object?>.of(validWire);
      bad0Wire['ttl'] = Object();
      final bad0 = CacheFirstPolicy.fromWire(bad0Wire);
      expect(bad0.isOk, isFalse);
      expect(bad0, isA<BoundaryErr<CacheFirstPolicy>>());
      expect(
        (bad0 as BoundaryErr<CacheFirstPolicy>).violations.any(
          (FieldViolation v) =>
              v.path == '/ttl' && v.expected.isNotEmpty && v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad0.getOrThrow(), throwsStateError);
      final omittedNullable_0Wire = Map<String, Object?>.of(validWire);
      omittedNullable_0Wire.remove('ttl');
      final omittedNullable_0 = CacheFirstPolicy.fromWire(
        omittedNullable_0Wire,
      );
      expect(omittedNullable_0.isOk, isTrue);
      expect(omittedNullable_0.valueOrNull?.ttl, isNull);
      final nullNullable_0Wire = Map<String, Object?>.of(validWire);
      nullNullable_0Wire['ttl'] = null;
      final nullNullable_0 = CacheFirstPolicy.fromWire(nullNullable_0Wire);
      expect(nullNullable_0.isOk, isTrue);
      expect(nullNullable_0.valueOrNull?.ttl, isNull);
    });
  });
  group('NetworkFirstPolicy generated contract', () {
    test('round-trips, compares structurally, and renders every field', () {
      final baseline = NetworkFirstPolicy.fromTrusted();
      final clone = NetworkFirstPolicy.fromTrusted();
      expect(baseline, equals(clone));
      expect(clone, equals(baseline));
      expect(baseline.hashCode, equals(clone.hashCode));
      expect(baseline, isNot(equals(Object())));
      expect(baseline.copyWith(), equals(baseline));
      final wire = baseline.toWire();
      final decoded = NetworkFirstPolicy.fromWire(
        Map<String, Object?>.of(wire),
      );
      expect(decoded.isOk, isTrue);
      expect(decoded.valueOrNull, equals(baseline));
      expect(decoded.getOrThrow().hashCode, equals(baseline.hashCode));
      final trusted = NetworkFirstPolicy.fromTrusted();
      expect(trusted, isA<NetworkFirstPolicy>());
      final rendered = baseline.toString();
      expect(rendered, contains('NetworkFirstPolicy'));
      expect(rendered, contains('ttl'));
    });
    test('resolves every declared JSON pointer', () {
      final lensTtl = NetworkFirstPolicy.resolvePath('/ttl');
      expect(lensTtl, isNotNull);
      expect(lensTtl!.path, equals('/ttl'));
    });
    test('isolates every field in ==, hashCode and copyWith', () {
      final baseline = NetworkFirstPolicy.fromTrusted();
      final updated0 = baseline.copyWith(ttl: Duration(seconds: 90));
      expect(updated0.ttl, equals(Duration(seconds: 90)));
      expect(updated0, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated0)));
      expect(updated0 != baseline, isTrue);
      expect(baseline != updated0, isTrue);
      expect(updated0.hashCode, isNot(equals(baseline.hashCode)));
      final cleared0 = updated0.copyWith(ttl: null);
      expect(cleared0.ttl, isNull);
      expect(cleared0 != updated0, isTrue);
      expect(cleared0, isNot(equals(updated0)));
    });
    test('names the offending pointer on a bad wire field', () {
      final baseline = NetworkFirstPolicy.fromTrusted();
      final validWire = baseline.toWire();
      final bad0Wire = Map<String, Object?>.of(validWire);
      bad0Wire['ttl'] = Object();
      final bad0 = NetworkFirstPolicy.fromWire(bad0Wire);
      expect(bad0.isOk, isFalse);
      expect(bad0, isA<BoundaryErr<NetworkFirstPolicy>>());
      expect(
        (bad0 as BoundaryErr<NetworkFirstPolicy>).violations.any(
          (FieldViolation v) =>
              v.path == '/ttl' && v.expected.isNotEmpty && v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad0.getOrThrow(), throwsStateError);
      final omittedNullable_0Wire = Map<String, Object?>.of(validWire);
      omittedNullable_0Wire.remove('ttl');
      final omittedNullable_0 = NetworkFirstPolicy.fromWire(
        omittedNullable_0Wire,
      );
      expect(omittedNullable_0.isOk, isTrue);
      expect(omittedNullable_0.valueOrNull?.ttl, isNull);
      final nullNullable_0Wire = Map<String, Object?>.of(validWire);
      nullNullable_0Wire['ttl'] = null;
      final nullNullable_0 = NetworkFirstPolicy.fromWire(nullNullable_0Wire);
      expect(nullNullable_0.isOk, isTrue);
      expect(nullNullable_0.valueOrNull?.ttl, isNull);
    });
  });
  group('StaleWhileRevalidatePolicy generated contract', () {
    test('round-trips, compares structurally, and renders every field', () {
      final baseline = StaleWhileRevalidatePolicy.fromTrusted(
        maxAge: Duration(seconds: 15),
      );
      final clone = StaleWhileRevalidatePolicy.fromTrusted(
        maxAge: Duration(seconds: 15),
      );
      expect(baseline, equals(clone));
      expect(clone, equals(baseline));
      expect(baseline.hashCode, equals(clone.hashCode));
      expect(baseline, isNot(equals(Object())));
      expect(baseline.copyWith(), equals(baseline));
      final wire = baseline.toWire();
      final decoded = StaleWhileRevalidatePolicy.fromWire(
        Map<String, Object?>.of(wire),
      );
      expect(decoded.isOk, isTrue);
      expect(decoded.valueOrNull, equals(baseline));
      expect(decoded.getOrThrow().hashCode, equals(baseline.hashCode));
      final trusted = StaleWhileRevalidatePolicy.fromTrusted(
        maxAge: Duration(seconds: 15),
      );
      expect(trusted, isA<StaleWhileRevalidatePolicy>());
      final rendered = baseline.toString();
      expect(rendered, contains('StaleWhileRevalidatePolicy'));
      expect(rendered, contains('maxAge'));
    });
    test('resolves every declared JSON pointer', () {
      final lensMaxAge = StaleWhileRevalidatePolicy.resolvePath('/maxAge');
      expect(lensMaxAge, isNotNull);
      expect(lensMaxAge!.path, equals('/maxAge'));
    });
    test('isolates every field in ==, hashCode and copyWith', () {
      final baseline = StaleWhileRevalidatePolicy.fromTrusted(
        maxAge: Duration(seconds: 15),
      );
      final updated0 = baseline.copyWith(maxAge: Duration(seconds: 90));
      expect(updated0.maxAge, equals(Duration(seconds: 90)));
      expect(updated0, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated0)));
      expect(updated0 != baseline, isTrue);
      expect(baseline != updated0, isTrue);
      expect(updated0.hashCode, isNot(equals(baseline.hashCode)));
    });
    test('names the offending pointer on a bad wire field', () {
      final baseline = StaleWhileRevalidatePolicy.fromTrusted(
        maxAge: Duration(seconds: 15),
      );
      final validWire = baseline.toWire();
      final bad0Wire = Map<String, Object?>.of(validWire);
      bad0Wire['maxAge'] = Object();
      final bad0 = StaleWhileRevalidatePolicy.fromWire(bad0Wire);
      expect(bad0.isOk, isFalse);
      expect(bad0, isA<BoundaryErr<StaleWhileRevalidatePolicy>>());
      expect(
        (bad0 as BoundaryErr<StaleWhileRevalidatePolicy>).violations.any(
          (FieldViolation v) =>
              v.path == '/maxAge' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad0.getOrThrow(), throwsStateError);
    });
  });
}
