// GENERATED CONTRACT TEST - DO NOT MODIFY BY HAND.
// Kills ==, !=, hashCode, copyWith, toWire/fromWire BoundaryErr and resolvePath mutants in the generated part.

import 'package:test/test.dart';
import 'package:zorphy_annotation/src/boundary.dart';
import 'package:zorphy_annotation/zorphy_annotation.dart';
import 'package:zuraffa_core/src/runtime/failure/app_failure.dart';

void main() {
  group('AppFailure union contract', () {
    test('rejects a missing or unknown `kind` discriminator', () {
      final validWire = NetworkFailure.fromTrusted(
        message: 'message-alpha-0',
        isRetryable: true,
      ).toWire();
      final missingDiscWire = Map<String, Object?>.of(validWire);
      missingDiscWire.remove('kind');
      final missingDisc = AppFailure.fromWire(missingDiscWire);
      expect(missingDisc.isOk, isFalse);
      expect(missingDisc, isA<BoundaryErr<AppFailure>>());
      expect(
        (missingDisc as BoundaryErr<AppFailure>).violations.any(
          (FieldViolation v) =>
              v.path == '/kind' && v.expected.isNotEmpty && v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => missingDisc.getOrThrow(), throwsStateError);
      final unknownDiscWire = Map<String, Object?>.of(validWire);
      unknownDiscWire['kind'] = '__unknown_variant__';
      final unknownDisc = AppFailure.fromWire(unknownDiscWire);
      expect(unknownDisc.isOk, isFalse);
      expect(unknownDisc, isA<BoundaryErr<AppFailure>>());
      expect(
        (unknownDisc as BoundaryErr<AppFailure>).violations.any(
          (FieldViolation v) =>
              v.path == '/kind' && v.expected.isNotEmpty && v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => unknownDisc.getOrThrow(), throwsStateError);
      final variant0 = NetworkFailure.fromTrusted(
        message: 'message-alpha-0',
        isRetryable: true,
      );
      final variant1 = TimeoutFailure.fromTrusted(
        message: 'message-alpha-10',
        isRetryable: true,
      );
      final variant2 = CancelledFailure.fromTrusted(
        message: 'message-alpha-20',
        isRetryable: true,
      );
      final variant3 = InterruptedFailure.fromTrusted(
        message: 'message-alpha-30',
        isRetryable: true,
      );
      final variant4 = CompositeAbortFailure.fromTrusted(
        message: 'message-alpha-40',
        isRetryable: true,
        failures: <AppFailure>[
          NetworkFailure.fromTrusted(
            message: 'message-alpha-46',
            isRetryable: true,
          ),
        ],
        attemptedCompensations: 145,
      );
      final variant5 = ConflictFailure.fromTrusted(
        message: 'message-alpha-50',
        isRetryable: true,
      );
      final variant6 = NotFoundFailure.fromTrusted(
        message: 'message-alpha-60',
        isRetryable: true,
      );
      final variant7 = PolicyDeniedFailure.fromTrusted(
        message: 'message-alpha-70',
        isRetryable: true,
      );
      final variant8 = StorageFailure.fromTrusted(
        message: 'message-alpha-80',
        isRetryable: true,
      );
      final variant9 = UnexpectedFailure.fromTrusted(
        message: 'message-alpha-90',
        isRetryable: true,
      );
      expect(variant0, isNot(equals(variant1)));
      expect(variant0, isNot(equals(variant2)));
      expect(variant0, isNot(equals(variant3)));
      expect(variant0, isNot(equals(variant4)));
      expect(variant0, isNot(equals(variant5)));
      expect(variant0, isNot(equals(variant6)));
      expect(variant0, isNot(equals(variant7)));
      expect(variant0, isNot(equals(variant8)));
      expect(variant0, isNot(equals(variant9)));
      expect(variant1, isNot(equals(variant2)));
      expect(variant1, isNot(equals(variant3)));
      expect(variant1, isNot(equals(variant4)));
      expect(variant1, isNot(equals(variant5)));
      expect(variant1, isNot(equals(variant6)));
      expect(variant1, isNot(equals(variant7)));
      expect(variant1, isNot(equals(variant8)));
      expect(variant1, isNot(equals(variant9)));
      expect(variant2, isNot(equals(variant3)));
      expect(variant2, isNot(equals(variant4)));
      expect(variant2, isNot(equals(variant5)));
      expect(variant2, isNot(equals(variant6)));
      expect(variant2, isNot(equals(variant7)));
      expect(variant2, isNot(equals(variant8)));
      expect(variant2, isNot(equals(variant9)));
      expect(variant3, isNot(equals(variant4)));
      expect(variant3, isNot(equals(variant5)));
      expect(variant3, isNot(equals(variant6)));
      expect(variant3, isNot(equals(variant7)));
      expect(variant3, isNot(equals(variant8)));
      expect(variant3, isNot(equals(variant9)));
      expect(variant4, isNot(equals(variant5)));
      expect(variant4, isNot(equals(variant6)));
      expect(variant4, isNot(equals(variant7)));
      expect(variant4, isNot(equals(variant8)));
      expect(variant4, isNot(equals(variant9)));
      expect(variant5, isNot(equals(variant6)));
      expect(variant5, isNot(equals(variant7)));
      expect(variant5, isNot(equals(variant8)));
      expect(variant5, isNot(equals(variant9)));
      expect(variant6, isNot(equals(variant7)));
      expect(variant6, isNot(equals(variant8)));
      expect(variant6, isNot(equals(variant9)));
      expect(variant7, isNot(equals(variant8)));
      expect(variant7, isNot(equals(variant9)));
      expect(variant8, isNot(equals(variant9)));
    });
  });
  group('NetworkFailure generated contract', () {
    test('round-trips, compares structurally, and renders every field', () {
      final baseline = NetworkFailure.fromTrusted(
        message: 'message-alpha-0',
        isRetryable: true,
      );
      final clone = NetworkFailure.fromTrusted(
        message: 'message-alpha-0',
        isRetryable: true,
      );
      expect(baseline, equals(clone));
      expect(clone, equals(baseline));
      expect(baseline.hashCode, equals(clone.hashCode));
      expect(baseline, isNot(equals(Object())));
      expect(baseline.copyWith(), equals(baseline));
      final wire = baseline.toWire();
      final decoded = NetworkFailure.fromWire(Map<String, Object?>.of(wire));
      expect(decoded.isOk, isTrue);
      expect(decoded.valueOrNull, equals(baseline));
      expect(decoded.getOrThrow().hashCode, equals(baseline.hashCode));
      final trusted = NetworkFailure.fromTrusted(
        message: 'message-alpha-0',
        isRetryable: true,
      );
      expect(trusted, isA<NetworkFailure>());
      final rendered = baseline.toString();
      expect(rendered, contains('NetworkFailure'));
      expect(rendered, contains('message'));
      expect(rendered, contains('traceId'));
      expect(rendered, contains('isRetryable'));
      expect(rendered, contains('code'));
    });
    test('resolves every declared JSON pointer', () {
      final lensMessage = NetworkFailure.resolvePath('/message');
      expect(lensMessage, isNotNull);
      expect(lensMessage!.path, equals('/message'));
      final lensTraceId = NetworkFailure.resolvePath('/traceId');
      expect(lensTraceId, isNotNull);
      expect(lensTraceId!.path, equals('/traceId'));
      final lensIsRetryable = NetworkFailure.resolvePath('/isRetryable');
      expect(lensIsRetryable, isNotNull);
      expect(lensIsRetryable!.path, equals('/isRetryable'));
      final lensCode = NetworkFailure.resolvePath('/code');
      expect(lensCode, isNotNull);
      expect(lensCode!.path, equals('/code'));
    });
    test('isolates every field in ==, hashCode and copyWith', () {
      final baseline = NetworkFailure.fromTrusted(
        message: 'message-alpha-0',
        isRetryable: true,
      );
      final updated0 = baseline.copyWith(message: 'message-beta-1');
      expect(updated0.message, equals('message-beta-1'));
      expect(updated0, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated0)));
      expect(updated0 != baseline, isTrue);
      expect(baseline != updated0, isTrue);
      expect(updated0.hashCode, isNot(equals(baseline.hashCode)));
      final updated1 = baseline.copyWith(traceId: 'traceId-beta-2');
      expect(updated1.traceId, equals('traceId-beta-2'));
      expect(updated1, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated1)));
      expect(updated1 != baseline, isTrue);
      expect(baseline != updated1, isTrue);
      expect(updated1.hashCode, isNot(equals(baseline.hashCode)));
      final cleared1 = updated1.copyWith(traceId: null);
      expect(cleared1.traceId, isNull);
      expect(cleared1 != updated1, isTrue);
      expect(cleared1, isNot(equals(updated1)));
      final updated2 = baseline.copyWith(isRetryable: false);
      expect(updated2.isRetryable, equals(false));
      expect(updated2, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated2)));
      expect(updated2 != baseline, isTrue);
      expect(baseline != updated2, isTrue);
      expect(updated2.hashCode, isNot(equals(baseline.hashCode)));
      final updated3 = baseline.copyWith(code: 'code-beta-4');
      expect(updated3.code, equals('code-beta-4'));
      expect(updated3, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated3)));
      expect(updated3 != baseline, isTrue);
      expect(baseline != updated3, isTrue);
      expect(updated3.hashCode, isNot(equals(baseline.hashCode)));
      final cleared3 = updated3.copyWith(code: null);
      expect(cleared3.code, isNull);
      expect(cleared3 != updated3, isTrue);
      expect(cleared3, isNot(equals(updated3)));
    });
    test('names the offending pointer on a bad wire field', () {
      final baseline = NetworkFailure.fromTrusted(
        message: 'message-alpha-0',
        isRetryable: true,
      );
      final validWire = baseline.toWire();
      final bad0Wire = Map<String, Object?>.of(validWire);
      bad0Wire['message'] = Object();
      final bad0 = NetworkFailure.fromWire(bad0Wire);
      expect(bad0.isOk, isFalse);
      expect(bad0, isA<BoundaryErr<NetworkFailure>>());
      expect(
        (bad0 as BoundaryErr<NetworkFailure>).violations.any(
          (FieldViolation v) =>
              v.path == '/message' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad0.getOrThrow(), throwsStateError);
      final bad1Wire = Map<String, Object?>.of(validWire);
      bad1Wire['traceId'] = Object();
      final bad1 = NetworkFailure.fromWire(bad1Wire);
      expect(bad1.isOk, isFalse);
      expect(bad1, isA<BoundaryErr<NetworkFailure>>());
      expect(
        (bad1 as BoundaryErr<NetworkFailure>).violations.any(
          (FieldViolation v) =>
              v.path == '/traceId' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad1.getOrThrow(), throwsStateError);
      final omittedNullable_1Wire = Map<String, Object?>.of(validWire);
      omittedNullable_1Wire.remove('traceId');
      final omittedNullable_1 = NetworkFailure.fromWire(omittedNullable_1Wire);
      expect(omittedNullable_1.isOk, isTrue);
      expect(omittedNullable_1.valueOrNull?.traceId, isNull);
      final nullNullable_1Wire = Map<String, Object?>.of(validWire);
      nullNullable_1Wire['traceId'] = null;
      final nullNullable_1 = NetworkFailure.fromWire(nullNullable_1Wire);
      expect(nullNullable_1.isOk, isTrue);
      expect(nullNullable_1.valueOrNull?.traceId, isNull);
      final bad2Wire = Map<String, Object?>.of(validWire);
      bad2Wire['isRetryable'] = Object();
      final bad2 = NetworkFailure.fromWire(bad2Wire);
      expect(bad2.isOk, isFalse);
      expect(bad2, isA<BoundaryErr<NetworkFailure>>());
      expect(
        (bad2 as BoundaryErr<NetworkFailure>).violations.any(
          (FieldViolation v) =>
              v.path == '/isRetryable' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad2.getOrThrow(), throwsStateError);
      final bad3Wire = Map<String, Object?>.of(validWire);
      bad3Wire['code'] = Object();
      final bad3 = NetworkFailure.fromWire(bad3Wire);
      expect(bad3.isOk, isFalse);
      expect(bad3, isA<BoundaryErr<NetworkFailure>>());
      expect(
        (bad3 as BoundaryErr<NetworkFailure>).violations.any(
          (FieldViolation v) =>
              v.path == '/code' && v.expected.isNotEmpty && v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad3.getOrThrow(), throwsStateError);
      final omittedNullable_3Wire = Map<String, Object?>.of(validWire);
      omittedNullable_3Wire.remove('code');
      final omittedNullable_3 = NetworkFailure.fromWire(omittedNullable_3Wire);
      expect(omittedNullable_3.isOk, isTrue);
      expect(omittedNullable_3.valueOrNull?.code, isNull);
      final nullNullable_3Wire = Map<String, Object?>.of(validWire);
      nullNullable_3Wire['code'] = null;
      final nullNullable_3 = NetworkFailure.fromWire(nullNullable_3Wire);
      expect(nullNullable_3.isOk, isTrue);
      expect(nullNullable_3.valueOrNull?.code, isNull);
    });
  });
  group('TimeoutFailure generated contract', () {
    test('round-trips, compares structurally, and renders every field', () {
      final baseline = TimeoutFailure.fromTrusted(
        message: 'message-alpha-0',
        isRetryable: true,
      );
      final clone = TimeoutFailure.fromTrusted(
        message: 'message-alpha-0',
        isRetryable: true,
      );
      expect(baseline, equals(clone));
      expect(clone, equals(baseline));
      expect(baseline.hashCode, equals(clone.hashCode));
      expect(baseline, isNot(equals(Object())));
      expect(baseline.copyWith(), equals(baseline));
      final wire = baseline.toWire();
      final decoded = TimeoutFailure.fromWire(Map<String, Object?>.of(wire));
      expect(decoded.isOk, isTrue);
      expect(decoded.valueOrNull, equals(baseline));
      expect(decoded.getOrThrow().hashCode, equals(baseline.hashCode));
      final trusted = TimeoutFailure.fromTrusted(
        message: 'message-alpha-0',
        isRetryable: true,
      );
      expect(trusted, isA<TimeoutFailure>());
      final rendered = baseline.toString();
      expect(rendered, contains('TimeoutFailure'));
      expect(rendered, contains('message'));
      expect(rendered, contains('traceId'));
      expect(rendered, contains('isRetryable'));
      expect(rendered, contains('code'));
    });
    test('resolves every declared JSON pointer', () {
      final lensMessage = TimeoutFailure.resolvePath('/message');
      expect(lensMessage, isNotNull);
      expect(lensMessage!.path, equals('/message'));
      final lensTraceId = TimeoutFailure.resolvePath('/traceId');
      expect(lensTraceId, isNotNull);
      expect(lensTraceId!.path, equals('/traceId'));
      final lensIsRetryable = TimeoutFailure.resolvePath('/isRetryable');
      expect(lensIsRetryable, isNotNull);
      expect(lensIsRetryable!.path, equals('/isRetryable'));
      final lensCode = TimeoutFailure.resolvePath('/code');
      expect(lensCode, isNotNull);
      expect(lensCode!.path, equals('/code'));
    });
    test('isolates every field in ==, hashCode and copyWith', () {
      final baseline = TimeoutFailure.fromTrusted(
        message: 'message-alpha-0',
        isRetryable: true,
      );
      final updated0 = baseline.copyWith(message: 'message-beta-1');
      expect(updated0.message, equals('message-beta-1'));
      expect(updated0, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated0)));
      expect(updated0 != baseline, isTrue);
      expect(baseline != updated0, isTrue);
      expect(updated0.hashCode, isNot(equals(baseline.hashCode)));
      final updated1 = baseline.copyWith(traceId: 'traceId-beta-2');
      expect(updated1.traceId, equals('traceId-beta-2'));
      expect(updated1, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated1)));
      expect(updated1 != baseline, isTrue);
      expect(baseline != updated1, isTrue);
      expect(updated1.hashCode, isNot(equals(baseline.hashCode)));
      final cleared1 = updated1.copyWith(traceId: null);
      expect(cleared1.traceId, isNull);
      expect(cleared1 != updated1, isTrue);
      expect(cleared1, isNot(equals(updated1)));
      final updated2 = baseline.copyWith(isRetryable: false);
      expect(updated2.isRetryable, equals(false));
      expect(updated2, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated2)));
      expect(updated2 != baseline, isTrue);
      expect(baseline != updated2, isTrue);
      expect(updated2.hashCode, isNot(equals(baseline.hashCode)));
      final updated3 = baseline.copyWith(code: 'code-beta-4');
      expect(updated3.code, equals('code-beta-4'));
      expect(updated3, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated3)));
      expect(updated3 != baseline, isTrue);
      expect(baseline != updated3, isTrue);
      expect(updated3.hashCode, isNot(equals(baseline.hashCode)));
      final cleared3 = updated3.copyWith(code: null);
      expect(cleared3.code, isNull);
      expect(cleared3 != updated3, isTrue);
      expect(cleared3, isNot(equals(updated3)));
    });
    test('names the offending pointer on a bad wire field', () {
      final baseline = TimeoutFailure.fromTrusted(
        message: 'message-alpha-0',
        isRetryable: true,
      );
      final validWire = baseline.toWire();
      final bad0Wire = Map<String, Object?>.of(validWire);
      bad0Wire['message'] = Object();
      final bad0 = TimeoutFailure.fromWire(bad0Wire);
      expect(bad0.isOk, isFalse);
      expect(bad0, isA<BoundaryErr<TimeoutFailure>>());
      expect(
        (bad0 as BoundaryErr<TimeoutFailure>).violations.any(
          (FieldViolation v) =>
              v.path == '/message' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad0.getOrThrow(), throwsStateError);
      final bad1Wire = Map<String, Object?>.of(validWire);
      bad1Wire['traceId'] = Object();
      final bad1 = TimeoutFailure.fromWire(bad1Wire);
      expect(bad1.isOk, isFalse);
      expect(bad1, isA<BoundaryErr<TimeoutFailure>>());
      expect(
        (bad1 as BoundaryErr<TimeoutFailure>).violations.any(
          (FieldViolation v) =>
              v.path == '/traceId' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad1.getOrThrow(), throwsStateError);
      final omittedNullable_1Wire = Map<String, Object?>.of(validWire);
      omittedNullable_1Wire.remove('traceId');
      final omittedNullable_1 = TimeoutFailure.fromWire(omittedNullable_1Wire);
      expect(omittedNullable_1.isOk, isTrue);
      expect(omittedNullable_1.valueOrNull?.traceId, isNull);
      final nullNullable_1Wire = Map<String, Object?>.of(validWire);
      nullNullable_1Wire['traceId'] = null;
      final nullNullable_1 = TimeoutFailure.fromWire(nullNullable_1Wire);
      expect(nullNullable_1.isOk, isTrue);
      expect(nullNullable_1.valueOrNull?.traceId, isNull);
      final bad2Wire = Map<String, Object?>.of(validWire);
      bad2Wire['isRetryable'] = Object();
      final bad2 = TimeoutFailure.fromWire(bad2Wire);
      expect(bad2.isOk, isFalse);
      expect(bad2, isA<BoundaryErr<TimeoutFailure>>());
      expect(
        (bad2 as BoundaryErr<TimeoutFailure>).violations.any(
          (FieldViolation v) =>
              v.path == '/isRetryable' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad2.getOrThrow(), throwsStateError);
      final bad3Wire = Map<String, Object?>.of(validWire);
      bad3Wire['code'] = Object();
      final bad3 = TimeoutFailure.fromWire(bad3Wire);
      expect(bad3.isOk, isFalse);
      expect(bad3, isA<BoundaryErr<TimeoutFailure>>());
      expect(
        (bad3 as BoundaryErr<TimeoutFailure>).violations.any(
          (FieldViolation v) =>
              v.path == '/code' && v.expected.isNotEmpty && v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad3.getOrThrow(), throwsStateError);
      final omittedNullable_3Wire = Map<String, Object?>.of(validWire);
      omittedNullable_3Wire.remove('code');
      final omittedNullable_3 = TimeoutFailure.fromWire(omittedNullable_3Wire);
      expect(omittedNullable_3.isOk, isTrue);
      expect(omittedNullable_3.valueOrNull?.code, isNull);
      final nullNullable_3Wire = Map<String, Object?>.of(validWire);
      nullNullable_3Wire['code'] = null;
      final nullNullable_3 = TimeoutFailure.fromWire(nullNullable_3Wire);
      expect(nullNullable_3.isOk, isTrue);
      expect(nullNullable_3.valueOrNull?.code, isNull);
    });
  });
  group('BoundaryViolationFailure generated contract', () {
    test('resolves every declared JSON pointer', () {
      final lensMessage = BoundaryViolationFailure.resolvePath('/message');
      expect(lensMessage, isNotNull);
      expect(lensMessage!.path, equals('/message'));
      final lensTraceId = BoundaryViolationFailure.resolvePath('/traceId');
      expect(lensTraceId, isNotNull);
      expect(lensTraceId!.path, equals('/traceId'));
      final lensIsRetryable = BoundaryViolationFailure.resolvePath(
        '/isRetryable',
      );
      expect(lensIsRetryable, isNotNull);
      expect(lensIsRetryable!.path, equals('/isRetryable'));
      final lensCode = BoundaryViolationFailure.resolvePath('/code');
      expect(lensCode, isNotNull);
      expect(lensCode!.path, equals('/code'));
      final lensViolations = BoundaryViolationFailure.resolvePath(
        '/violations',
      );
      expect(lensViolations, isNotNull);
      expect(lensViolations!.path, equals('/violations'));
    });
    test('rejects a wire missing a required field', () {
      final emptyWire = <String, Object?>{};
      final emptyResultWire = Map<String, Object?>.of(emptyWire);
      final emptyResult = BoundaryViolationFailure.fromWire(emptyResultWire);
      expect(emptyResult.isOk, isFalse);
      expect(emptyResult, isA<BoundaryErr<BoundaryViolationFailure>>());
      expect(
        (emptyResult as BoundaryErr<BoundaryViolationFailure>).violations.any(
          (FieldViolation v) =>
              v.path == '/message' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => emptyResult.getOrThrow(), throwsStateError);
    });
  });
  group('CancelledFailure generated contract', () {
    test('round-trips, compares structurally, and renders every field', () {
      final baseline = CancelledFailure.fromTrusted(
        message: 'message-alpha-0',
        isRetryable: true,
      );
      final clone = CancelledFailure.fromTrusted(
        message: 'message-alpha-0',
        isRetryable: true,
      );
      expect(baseline, equals(clone));
      expect(clone, equals(baseline));
      expect(baseline.hashCode, equals(clone.hashCode));
      expect(baseline, isNot(equals(Object())));
      expect(baseline.copyWith(), equals(baseline));
      final wire = baseline.toWire();
      final decoded = CancelledFailure.fromWire(Map<String, Object?>.of(wire));
      expect(decoded.isOk, isTrue);
      expect(decoded.valueOrNull, equals(baseline));
      expect(decoded.getOrThrow().hashCode, equals(baseline.hashCode));
      final trusted = CancelledFailure.fromTrusted(
        message: 'message-alpha-0',
        isRetryable: true,
      );
      expect(trusted, isA<CancelledFailure>());
      final rendered = baseline.toString();
      expect(rendered, contains('CancelledFailure'));
      expect(rendered, contains('message'));
      expect(rendered, contains('traceId'));
      expect(rendered, contains('isRetryable'));
      expect(rendered, contains('code'));
    });
    test('resolves every declared JSON pointer', () {
      final lensMessage = CancelledFailure.resolvePath('/message');
      expect(lensMessage, isNotNull);
      expect(lensMessage!.path, equals('/message'));
      final lensTraceId = CancelledFailure.resolvePath('/traceId');
      expect(lensTraceId, isNotNull);
      expect(lensTraceId!.path, equals('/traceId'));
      final lensIsRetryable = CancelledFailure.resolvePath('/isRetryable');
      expect(lensIsRetryable, isNotNull);
      expect(lensIsRetryable!.path, equals('/isRetryable'));
      final lensCode = CancelledFailure.resolvePath('/code');
      expect(lensCode, isNotNull);
      expect(lensCode!.path, equals('/code'));
    });
    test('isolates every field in ==, hashCode and copyWith', () {
      final baseline = CancelledFailure.fromTrusted(
        message: 'message-alpha-0',
        isRetryable: true,
      );
      final updated0 = baseline.copyWith(message: 'message-beta-1');
      expect(updated0.message, equals('message-beta-1'));
      expect(updated0, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated0)));
      expect(updated0 != baseline, isTrue);
      expect(baseline != updated0, isTrue);
      expect(updated0.hashCode, isNot(equals(baseline.hashCode)));
      final updated1 = baseline.copyWith(traceId: 'traceId-beta-2');
      expect(updated1.traceId, equals('traceId-beta-2'));
      expect(updated1, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated1)));
      expect(updated1 != baseline, isTrue);
      expect(baseline != updated1, isTrue);
      expect(updated1.hashCode, isNot(equals(baseline.hashCode)));
      final cleared1 = updated1.copyWith(traceId: null);
      expect(cleared1.traceId, isNull);
      expect(cleared1 != updated1, isTrue);
      expect(cleared1, isNot(equals(updated1)));
      final updated2 = baseline.copyWith(isRetryable: false);
      expect(updated2.isRetryable, equals(false));
      expect(updated2, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated2)));
      expect(updated2 != baseline, isTrue);
      expect(baseline != updated2, isTrue);
      expect(updated2.hashCode, isNot(equals(baseline.hashCode)));
      final updated3 = baseline.copyWith(code: 'code-beta-4');
      expect(updated3.code, equals('code-beta-4'));
      expect(updated3, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated3)));
      expect(updated3 != baseline, isTrue);
      expect(baseline != updated3, isTrue);
      expect(updated3.hashCode, isNot(equals(baseline.hashCode)));
      final cleared3 = updated3.copyWith(code: null);
      expect(cleared3.code, isNull);
      expect(cleared3 != updated3, isTrue);
      expect(cleared3, isNot(equals(updated3)));
    });
    test('names the offending pointer on a bad wire field', () {
      final baseline = CancelledFailure.fromTrusted(
        message: 'message-alpha-0',
        isRetryable: true,
      );
      final validWire = baseline.toWire();
      final bad0Wire = Map<String, Object?>.of(validWire);
      bad0Wire['message'] = Object();
      final bad0 = CancelledFailure.fromWire(bad0Wire);
      expect(bad0.isOk, isFalse);
      expect(bad0, isA<BoundaryErr<CancelledFailure>>());
      expect(
        (bad0 as BoundaryErr<CancelledFailure>).violations.any(
          (FieldViolation v) =>
              v.path == '/message' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad0.getOrThrow(), throwsStateError);
      final bad1Wire = Map<String, Object?>.of(validWire);
      bad1Wire['traceId'] = Object();
      final bad1 = CancelledFailure.fromWire(bad1Wire);
      expect(bad1.isOk, isFalse);
      expect(bad1, isA<BoundaryErr<CancelledFailure>>());
      expect(
        (bad1 as BoundaryErr<CancelledFailure>).violations.any(
          (FieldViolation v) =>
              v.path == '/traceId' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad1.getOrThrow(), throwsStateError);
      final omittedNullable_1Wire = Map<String, Object?>.of(validWire);
      omittedNullable_1Wire.remove('traceId');
      final omittedNullable_1 = CancelledFailure.fromWire(
        omittedNullable_1Wire,
      );
      expect(omittedNullable_1.isOk, isTrue);
      expect(omittedNullable_1.valueOrNull?.traceId, isNull);
      final nullNullable_1Wire = Map<String, Object?>.of(validWire);
      nullNullable_1Wire['traceId'] = null;
      final nullNullable_1 = CancelledFailure.fromWire(nullNullable_1Wire);
      expect(nullNullable_1.isOk, isTrue);
      expect(nullNullable_1.valueOrNull?.traceId, isNull);
      final bad2Wire = Map<String, Object?>.of(validWire);
      bad2Wire['isRetryable'] = Object();
      final bad2 = CancelledFailure.fromWire(bad2Wire);
      expect(bad2.isOk, isFalse);
      expect(bad2, isA<BoundaryErr<CancelledFailure>>());
      expect(
        (bad2 as BoundaryErr<CancelledFailure>).violations.any(
          (FieldViolation v) =>
              v.path == '/isRetryable' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad2.getOrThrow(), throwsStateError);
      final bad3Wire = Map<String, Object?>.of(validWire);
      bad3Wire['code'] = Object();
      final bad3 = CancelledFailure.fromWire(bad3Wire);
      expect(bad3.isOk, isFalse);
      expect(bad3, isA<BoundaryErr<CancelledFailure>>());
      expect(
        (bad3 as BoundaryErr<CancelledFailure>).violations.any(
          (FieldViolation v) =>
              v.path == '/code' && v.expected.isNotEmpty && v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad3.getOrThrow(), throwsStateError);
      final omittedNullable_3Wire = Map<String, Object?>.of(validWire);
      omittedNullable_3Wire.remove('code');
      final omittedNullable_3 = CancelledFailure.fromWire(
        omittedNullable_3Wire,
      );
      expect(omittedNullable_3.isOk, isTrue);
      expect(omittedNullable_3.valueOrNull?.code, isNull);
      final nullNullable_3Wire = Map<String, Object?>.of(validWire);
      nullNullable_3Wire['code'] = null;
      final nullNullable_3 = CancelledFailure.fromWire(nullNullable_3Wire);
      expect(nullNullable_3.isOk, isTrue);
      expect(nullNullable_3.valueOrNull?.code, isNull);
    });
  });
  group('InterruptedFailure generated contract', () {
    test('round-trips, compares structurally, and renders every field', () {
      final baseline = InterruptedFailure.fromTrusted(
        message: 'message-alpha-0',
        isRetryable: true,
      );
      final clone = InterruptedFailure.fromTrusted(
        message: 'message-alpha-0',
        isRetryable: true,
      );
      expect(baseline, equals(clone));
      expect(clone, equals(baseline));
      expect(baseline.hashCode, equals(clone.hashCode));
      expect(baseline, isNot(equals(Object())));
      expect(baseline.copyWith(), equals(baseline));
      final wire = baseline.toWire();
      final decoded = InterruptedFailure.fromWire(
        Map<String, Object?>.of(wire),
      );
      expect(decoded.isOk, isTrue);
      expect(decoded.valueOrNull, equals(baseline));
      expect(decoded.getOrThrow().hashCode, equals(baseline.hashCode));
      final trusted = InterruptedFailure.fromTrusted(
        message: 'message-alpha-0',
        isRetryable: true,
      );
      expect(trusted, isA<InterruptedFailure>());
      final rendered = baseline.toString();
      expect(rendered, contains('InterruptedFailure'));
      expect(rendered, contains('message'));
      expect(rendered, contains('traceId'));
      expect(rendered, contains('isRetryable'));
      expect(rendered, contains('code'));
      expect(rendered, contains('requestId'));
      expect(rendered, contains('partialOutput'));
    });
    test('resolves every declared JSON pointer', () {
      final lensMessage = InterruptedFailure.resolvePath('/message');
      expect(lensMessage, isNotNull);
      expect(lensMessage!.path, equals('/message'));
      final lensTraceId = InterruptedFailure.resolvePath('/traceId');
      expect(lensTraceId, isNotNull);
      expect(lensTraceId!.path, equals('/traceId'));
      final lensIsRetryable = InterruptedFailure.resolvePath('/isRetryable');
      expect(lensIsRetryable, isNotNull);
      expect(lensIsRetryable!.path, equals('/isRetryable'));
      final lensCode = InterruptedFailure.resolvePath('/code');
      expect(lensCode, isNotNull);
      expect(lensCode!.path, equals('/code'));
      final lensRequestId = InterruptedFailure.resolvePath('/requestId');
      expect(lensRequestId, isNotNull);
      expect(lensRequestId!.path, equals('/requestId'));
      final lensPartialOutput = InterruptedFailure.resolvePath(
        '/partialOutput',
      );
      expect(lensPartialOutput, isNotNull);
      expect(lensPartialOutput!.path, equals('/partialOutput'));
    });
    test('isolates every field in ==, hashCode and copyWith', () {
      final baseline = InterruptedFailure.fromTrusted(
        message: 'message-alpha-0',
        isRetryable: true,
      );
      final updated0 = baseline.copyWith(message: 'message-beta-1');
      expect(updated0.message, equals('message-beta-1'));
      expect(updated0, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated0)));
      expect(updated0 != baseline, isTrue);
      expect(baseline != updated0, isTrue);
      expect(updated0.hashCode, isNot(equals(baseline.hashCode)));
      final updated1 = baseline.copyWith(traceId: 'traceId-beta-2');
      expect(updated1.traceId, equals('traceId-beta-2'));
      expect(updated1, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated1)));
      expect(updated1 != baseline, isTrue);
      expect(baseline != updated1, isTrue);
      expect(updated1.hashCode, isNot(equals(baseline.hashCode)));
      final cleared1 = updated1.copyWith(traceId: null);
      expect(cleared1.traceId, isNull);
      expect(cleared1 != updated1, isTrue);
      expect(cleared1, isNot(equals(updated1)));
      final updated2 = baseline.copyWith(isRetryable: false);
      expect(updated2.isRetryable, equals(false));
      expect(updated2, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated2)));
      expect(updated2 != baseline, isTrue);
      expect(baseline != updated2, isTrue);
      expect(updated2.hashCode, isNot(equals(baseline.hashCode)));
      final updated3 = baseline.copyWith(code: 'code-beta-4');
      expect(updated3.code, equals('code-beta-4'));
      expect(updated3, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated3)));
      expect(updated3 != baseline, isTrue);
      expect(baseline != updated3, isTrue);
      expect(updated3.hashCode, isNot(equals(baseline.hashCode)));
      final cleared3 = updated3.copyWith(code: null);
      expect(cleared3.code, isNull);
      expect(cleared3 != updated3, isTrue);
      expect(cleared3, isNot(equals(updated3)));
      final updated4 = baseline.copyWith(requestId: 'requestId-beta-5');
      expect(updated4.requestId, equals('requestId-beta-5'));
      expect(updated4, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated4)));
      expect(updated4 != baseline, isTrue);
      expect(baseline != updated4, isTrue);
      expect(updated4.hashCode, isNot(equals(baseline.hashCode)));
      final cleared4 = updated4.copyWith(requestId: null);
      expect(cleared4.requestId, isNull);
      expect(cleared4 != updated4, isTrue);
      expect(cleared4, isNot(equals(updated4)));
      final updated5 = baseline.copyWith(
        partialOutput: <String, Object?>{
          'partialOutputKey-alpha-6': 'partialOutputValue-beta-8',
        },
      );
      expect(
        updated5.partialOutput,
        equals(<String, Object?>{
          'partialOutputKey-alpha-6': 'partialOutputValue-beta-8',
        }),
      );
      expect(updated5, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated5)));
      expect(updated5 != baseline, isTrue);
      expect(baseline != updated5, isTrue);
      expect(updated5.hashCode, isNot(equals(baseline.hashCode)));
      final cleared5 = updated5.copyWith(partialOutput: null);
      expect(cleared5.partialOutput, isNull);
      expect(cleared5 != updated5, isTrue);
      expect(cleared5, isNot(equals(updated5)));
    });
    test('names the offending pointer on a bad wire field', () {
      final baseline = InterruptedFailure.fromTrusted(
        message: 'message-alpha-0',
        isRetryable: true,
      );
      final validWire = baseline.toWire();
      final bad0Wire = Map<String, Object?>.of(validWire);
      bad0Wire['message'] = Object();
      final bad0 = InterruptedFailure.fromWire(bad0Wire);
      expect(bad0.isOk, isFalse);
      expect(bad0, isA<BoundaryErr<InterruptedFailure>>());
      expect(
        (bad0 as BoundaryErr<InterruptedFailure>).violations.any(
          (FieldViolation v) =>
              v.path == '/message' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad0.getOrThrow(), throwsStateError);
      final bad1Wire = Map<String, Object?>.of(validWire);
      bad1Wire['traceId'] = Object();
      final bad1 = InterruptedFailure.fromWire(bad1Wire);
      expect(bad1.isOk, isFalse);
      expect(bad1, isA<BoundaryErr<InterruptedFailure>>());
      expect(
        (bad1 as BoundaryErr<InterruptedFailure>).violations.any(
          (FieldViolation v) =>
              v.path == '/traceId' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad1.getOrThrow(), throwsStateError);
      final omittedNullable_1Wire = Map<String, Object?>.of(validWire);
      omittedNullable_1Wire.remove('traceId');
      final omittedNullable_1 = InterruptedFailure.fromWire(
        omittedNullable_1Wire,
      );
      expect(omittedNullable_1.isOk, isTrue);
      expect(omittedNullable_1.valueOrNull?.traceId, isNull);
      final nullNullable_1Wire = Map<String, Object?>.of(validWire);
      nullNullable_1Wire['traceId'] = null;
      final nullNullable_1 = InterruptedFailure.fromWire(nullNullable_1Wire);
      expect(nullNullable_1.isOk, isTrue);
      expect(nullNullable_1.valueOrNull?.traceId, isNull);
      final bad2Wire = Map<String, Object?>.of(validWire);
      bad2Wire['isRetryable'] = Object();
      final bad2 = InterruptedFailure.fromWire(bad2Wire);
      expect(bad2.isOk, isFalse);
      expect(bad2, isA<BoundaryErr<InterruptedFailure>>());
      expect(
        (bad2 as BoundaryErr<InterruptedFailure>).violations.any(
          (FieldViolation v) =>
              v.path == '/isRetryable' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad2.getOrThrow(), throwsStateError);
      final bad3Wire = Map<String, Object?>.of(validWire);
      bad3Wire['code'] = Object();
      final bad3 = InterruptedFailure.fromWire(bad3Wire);
      expect(bad3.isOk, isFalse);
      expect(bad3, isA<BoundaryErr<InterruptedFailure>>());
      expect(
        (bad3 as BoundaryErr<InterruptedFailure>).violations.any(
          (FieldViolation v) =>
              v.path == '/code' && v.expected.isNotEmpty && v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad3.getOrThrow(), throwsStateError);
      final omittedNullable_3Wire = Map<String, Object?>.of(validWire);
      omittedNullable_3Wire.remove('code');
      final omittedNullable_3 = InterruptedFailure.fromWire(
        omittedNullable_3Wire,
      );
      expect(omittedNullable_3.isOk, isTrue);
      expect(omittedNullable_3.valueOrNull?.code, isNull);
      final nullNullable_3Wire = Map<String, Object?>.of(validWire);
      nullNullable_3Wire['code'] = null;
      final nullNullable_3 = InterruptedFailure.fromWire(nullNullable_3Wire);
      expect(nullNullable_3.isOk, isTrue);
      expect(nullNullable_3.valueOrNull?.code, isNull);
      final bad4Wire = Map<String, Object?>.of(validWire);
      bad4Wire['requestId'] = Object();
      final bad4 = InterruptedFailure.fromWire(bad4Wire);
      expect(bad4.isOk, isFalse);
      expect(bad4, isA<BoundaryErr<InterruptedFailure>>());
      expect(
        (bad4 as BoundaryErr<InterruptedFailure>).violations.any(
          (FieldViolation v) =>
              v.path == '/requestId' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad4.getOrThrow(), throwsStateError);
      final omittedNullable_4Wire = Map<String, Object?>.of(validWire);
      omittedNullable_4Wire.remove('requestId');
      final omittedNullable_4 = InterruptedFailure.fromWire(
        omittedNullable_4Wire,
      );
      expect(omittedNullable_4.isOk, isTrue);
      expect(omittedNullable_4.valueOrNull?.requestId, isNull);
      final nullNullable_4Wire = Map<String, Object?>.of(validWire);
      nullNullable_4Wire['requestId'] = null;
      final nullNullable_4 = InterruptedFailure.fromWire(nullNullable_4Wire);
      expect(nullNullable_4.isOk, isTrue);
      expect(nullNullable_4.valueOrNull?.requestId, isNull);
      final bad5Wire = Map<String, Object?>.of(validWire);
      bad5Wire['partialOutput'] = Object();
      final bad5 = InterruptedFailure.fromWire(bad5Wire);
      expect(bad5.isOk, isFalse);
      expect(bad5, isA<BoundaryErr<InterruptedFailure>>());
      expect(
        (bad5 as BoundaryErr<InterruptedFailure>).violations.any(
          (FieldViolation v) =>
              v.path == '/partialOutput' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad5.getOrThrow(), throwsStateError);
      final omittedNullable_5Wire = Map<String, Object?>.of(validWire);
      omittedNullable_5Wire.remove('partialOutput');
      final omittedNullable_5 = InterruptedFailure.fromWire(
        omittedNullable_5Wire,
      );
      expect(omittedNullable_5.isOk, isTrue);
      expect(omittedNullable_5.valueOrNull?.partialOutput, isNull);
      final nullNullable_5Wire = Map<String, Object?>.of(validWire);
      nullNullable_5Wire['partialOutput'] = null;
      final nullNullable_5 = InterruptedFailure.fromWire(nullNullable_5Wire);
      expect(nullNullable_5.isOk, isTrue);
      expect(nullNullable_5.valueOrNull?.partialOutput, isNull);
    });
  });
  group('CompositeAbortFailure generated contract', () {
    test('round-trips, compares structurally, and renders every field', () {
      final baseline = CompositeAbortFailure.fromTrusted(
        message: 'message-alpha-0',
        isRetryable: true,
        failures: <AppFailure>[
          NetworkFailure.fromTrusted(
            message: 'message-alpha-6',
            isRetryable: true,
          ),
        ],
        attemptedCompensations: 105,
      );
      final clone = CompositeAbortFailure.fromTrusted(
        message: 'message-alpha-0',
        isRetryable: true,
        failures: <AppFailure>[
          NetworkFailure.fromTrusted(
            message: 'message-alpha-6',
            isRetryable: true,
          ),
        ],
        attemptedCompensations: 105,
      );
      expect(baseline, equals(clone));
      expect(clone, equals(baseline));
      expect(baseline.hashCode, equals(clone.hashCode));
      expect(baseline, isNot(equals(Object())));
      expect(baseline.copyWith(), equals(baseline));
      final wire = baseline.toWire();
      final decoded = CompositeAbortFailure.fromWire(
        Map<String, Object?>.of(wire),
      );
      expect(decoded.isOk, isTrue);
      expect(decoded.valueOrNull, equals(baseline));
      expect(decoded.getOrThrow().hashCode, equals(baseline.hashCode));
      final trusted = CompositeAbortFailure.fromTrusted(
        message: 'message-alpha-0',
        isRetryable: true,
        failures: <AppFailure>[
          NetworkFailure.fromTrusted(
            message: 'message-alpha-2',
            isRetryable: true,
          ),
        ],
        attemptedCompensations: 100,
      );
      expect(trusted, isA<CompositeAbortFailure>());
      final rendered = baseline.toString();
      expect(rendered, contains('CompositeAbortFailure'));
      expect(rendered, contains('message'));
      expect(rendered, contains('traceId'));
      expect(rendered, contains('isRetryable'));
      expect(rendered, contains('code'));
      expect(rendered, contains('failures'));
      expect(rendered, contains('attemptedCompensations'));
    });
    test('resolves every declared JSON pointer', () {
      final lensMessage = CompositeAbortFailure.resolvePath('/message');
      expect(lensMessage, isNotNull);
      expect(lensMessage!.path, equals('/message'));
      final lensTraceId = CompositeAbortFailure.resolvePath('/traceId');
      expect(lensTraceId, isNotNull);
      expect(lensTraceId!.path, equals('/traceId'));
      final lensIsRetryable = CompositeAbortFailure.resolvePath('/isRetryable');
      expect(lensIsRetryable, isNotNull);
      expect(lensIsRetryable!.path, equals('/isRetryable'));
      final lensCode = CompositeAbortFailure.resolvePath('/code');
      expect(lensCode, isNotNull);
      expect(lensCode!.path, equals('/code'));
      final lensFailures = CompositeAbortFailure.resolvePath('/failures');
      expect(lensFailures, isNotNull);
      expect(lensFailures!.path, equals('/failures'));
      final lensAttemptedCompensations = CompositeAbortFailure.resolvePath(
        '/attemptedCompensations',
      );
      expect(lensAttemptedCompensations, isNotNull);
      expect(
        lensAttemptedCompensations!.path,
        equals('/attemptedCompensations'),
      );
    });
    test('isolates every field in ==, hashCode and copyWith', () {
      final baseline = CompositeAbortFailure.fromTrusted(
        message: 'message-alpha-0',
        isRetryable: true,
        failures: <AppFailure>[
          NetworkFailure.fromTrusted(
            message: 'message-alpha-6',
            isRetryable: true,
          ),
        ],
        attemptedCompensations: 105,
      );
      final updated0 = baseline.copyWith(message: 'message-beta-1');
      expect(updated0.message, equals('message-beta-1'));
      expect(updated0, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated0)));
      expect(updated0 != baseline, isTrue);
      expect(baseline != updated0, isTrue);
      expect(updated0.hashCode, isNot(equals(baseline.hashCode)));
      final updated1 = baseline.copyWith(traceId: 'traceId-beta-2');
      expect(updated1.traceId, equals('traceId-beta-2'));
      expect(updated1, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated1)));
      expect(updated1 != baseline, isTrue);
      expect(baseline != updated1, isTrue);
      expect(updated1.hashCode, isNot(equals(baseline.hashCode)));
      final cleared1 = updated1.copyWith(traceId: null);
      expect(cleared1.traceId, isNull);
      expect(cleared1 != updated1, isTrue);
      expect(cleared1, isNot(equals(updated1)));
      final updated2 = baseline.copyWith(isRetryable: false);
      expect(updated2.isRetryable, equals(false));
      expect(updated2, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated2)));
      expect(updated2 != baseline, isTrue);
      expect(baseline != updated2, isTrue);
      expect(updated2.hashCode, isNot(equals(baseline.hashCode)));
      final updated3 = baseline.copyWith(code: 'code-beta-4');
      expect(updated3.code, equals('code-beta-4'));
      expect(updated3, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated3)));
      expect(updated3 != baseline, isTrue);
      expect(baseline != updated3, isTrue);
      expect(updated3.hashCode, isNot(equals(baseline.hashCode)));
      final cleared3 = updated3.copyWith(code: null);
      expect(cleared3.code, isNull);
      expect(cleared3 != updated3, isTrue);
      expect(cleared3, isNot(equals(updated3)));
      final updated4 = baseline.copyWith(
        failures: <AppFailure>[
          NetworkFailure.fromTrusted(
            message: 'message-alpha-6',
            isRetryable: true,
          ),
          NetworkFailure.fromTrusted(
            message: 'message-beta-9',
            isRetryable: false,
          ),
        ],
      );
      expect(
        updated4.failures,
        equals(<AppFailure>[
          NetworkFailure.fromTrusted(
            message: 'message-alpha-6',
            isRetryable: true,
          ),
          NetworkFailure.fromTrusted(
            message: 'message-beta-9',
            isRetryable: false,
          ),
        ]),
      );
      expect(updated4, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated4)));
      expect(updated4 != baseline, isTrue);
      expect(baseline != updated4, isTrue);
      expect(updated4.hashCode, isNot(equals(baseline.hashCode)));
      final updated5 = baseline.copyWith(attemptedCompensations: 205);
      expect(updated5.attemptedCompensations, equals(205));
      expect(updated5, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated5)));
      expect(updated5 != baseline, isTrue);
      expect(baseline != updated5, isTrue);
      expect(updated5.hashCode, isNot(equals(baseline.hashCode)));
    });
    test('names the offending pointer on a bad wire field', () {
      final baseline = CompositeAbortFailure.fromTrusted(
        message: 'message-alpha-0',
        isRetryable: true,
        failures: <AppFailure>[
          NetworkFailure.fromTrusted(
            message: 'message-alpha-6',
            isRetryable: true,
          ),
        ],
        attemptedCompensations: 105,
      );
      final validWire = baseline.toWire();
      final bad0Wire = Map<String, Object?>.of(validWire);
      bad0Wire['message'] = Object();
      final bad0 = CompositeAbortFailure.fromWire(bad0Wire);
      expect(bad0.isOk, isFalse);
      expect(bad0, isA<BoundaryErr<CompositeAbortFailure>>());
      expect(
        (bad0 as BoundaryErr<CompositeAbortFailure>).violations.any(
          (FieldViolation v) =>
              v.path == '/message' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad0.getOrThrow(), throwsStateError);
      final bad1Wire = Map<String, Object?>.of(validWire);
      bad1Wire['traceId'] = Object();
      final bad1 = CompositeAbortFailure.fromWire(bad1Wire);
      expect(bad1.isOk, isFalse);
      expect(bad1, isA<BoundaryErr<CompositeAbortFailure>>());
      expect(
        (bad1 as BoundaryErr<CompositeAbortFailure>).violations.any(
          (FieldViolation v) =>
              v.path == '/traceId' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad1.getOrThrow(), throwsStateError);
      final omittedNullable_1Wire = Map<String, Object?>.of(validWire);
      omittedNullable_1Wire.remove('traceId');
      final omittedNullable_1 = CompositeAbortFailure.fromWire(
        omittedNullable_1Wire,
      );
      expect(omittedNullable_1.isOk, isTrue);
      expect(omittedNullable_1.valueOrNull?.traceId, isNull);
      final nullNullable_1Wire = Map<String, Object?>.of(validWire);
      nullNullable_1Wire['traceId'] = null;
      final nullNullable_1 = CompositeAbortFailure.fromWire(nullNullable_1Wire);
      expect(nullNullable_1.isOk, isTrue);
      expect(nullNullable_1.valueOrNull?.traceId, isNull);
      final bad2Wire = Map<String, Object?>.of(validWire);
      bad2Wire['isRetryable'] = Object();
      final bad2 = CompositeAbortFailure.fromWire(bad2Wire);
      expect(bad2.isOk, isFalse);
      expect(bad2, isA<BoundaryErr<CompositeAbortFailure>>());
      expect(
        (bad2 as BoundaryErr<CompositeAbortFailure>).violations.any(
          (FieldViolation v) =>
              v.path == '/isRetryable' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad2.getOrThrow(), throwsStateError);
      final bad3Wire = Map<String, Object?>.of(validWire);
      bad3Wire['code'] = Object();
      final bad3 = CompositeAbortFailure.fromWire(bad3Wire);
      expect(bad3.isOk, isFalse);
      expect(bad3, isA<BoundaryErr<CompositeAbortFailure>>());
      expect(
        (bad3 as BoundaryErr<CompositeAbortFailure>).violations.any(
          (FieldViolation v) =>
              v.path == '/code' && v.expected.isNotEmpty && v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad3.getOrThrow(), throwsStateError);
      final omittedNullable_3Wire = Map<String, Object?>.of(validWire);
      omittedNullable_3Wire.remove('code');
      final omittedNullable_3 = CompositeAbortFailure.fromWire(
        omittedNullable_3Wire,
      );
      expect(omittedNullable_3.isOk, isTrue);
      expect(omittedNullable_3.valueOrNull?.code, isNull);
      final nullNullable_3Wire = Map<String, Object?>.of(validWire);
      nullNullable_3Wire['code'] = null;
      final nullNullable_3 = CompositeAbortFailure.fromWire(nullNullable_3Wire);
      expect(nullNullable_3.isOk, isTrue);
      expect(nullNullable_3.valueOrNull?.code, isNull);
      final bad4Wire = Map<String, Object?>.of(validWire);
      bad4Wire['failures'] = Object();
      final bad4 = CompositeAbortFailure.fromWire(bad4Wire);
      expect(bad4.isOk, isFalse);
      expect(bad4, isA<BoundaryErr<CompositeAbortFailure>>());
      expect(
        (bad4 as BoundaryErr<CompositeAbortFailure>).violations.any(
          (FieldViolation v) =>
              v.path == '/failures' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad4.getOrThrow(), throwsStateError);
      final bad5Wire = Map<String, Object?>.of(validWire);
      bad5Wire['attemptedCompensations'] = Object();
      final bad5 = CompositeAbortFailure.fromWire(bad5Wire);
      expect(bad5.isOk, isFalse);
      expect(bad5, isA<BoundaryErr<CompositeAbortFailure>>());
      expect(
        (bad5 as BoundaryErr<CompositeAbortFailure>).violations.any(
          (FieldViolation v) =>
              v.path == '/attemptedCompensations' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad5.getOrThrow(), throwsStateError);
    });
  });
  group('ConflictFailure generated contract', () {
    test('round-trips, compares structurally, and renders every field', () {
      final baseline = ConflictFailure.fromTrusted(
        message: 'message-alpha-0',
        isRetryable: true,
      );
      final clone = ConflictFailure.fromTrusted(
        message: 'message-alpha-0',
        isRetryable: true,
      );
      expect(baseline, equals(clone));
      expect(clone, equals(baseline));
      expect(baseline.hashCode, equals(clone.hashCode));
      expect(baseline, isNot(equals(Object())));
      expect(baseline.copyWith(), equals(baseline));
      final wire = baseline.toWire();
      final decoded = ConflictFailure.fromWire(Map<String, Object?>.of(wire));
      expect(decoded.isOk, isTrue);
      expect(decoded.valueOrNull, equals(baseline));
      expect(decoded.getOrThrow().hashCode, equals(baseline.hashCode));
      final trusted = ConflictFailure.fromTrusted(
        message: 'message-alpha-0',
        isRetryable: true,
      );
      expect(trusted, isA<ConflictFailure>());
      final rendered = baseline.toString();
      expect(rendered, contains('ConflictFailure'));
      expect(rendered, contains('message'));
      expect(rendered, contains('traceId'));
      expect(rendered, contains('isRetryable'));
      expect(rendered, contains('code'));
    });
    test('resolves every declared JSON pointer', () {
      final lensMessage = ConflictFailure.resolvePath('/message');
      expect(lensMessage, isNotNull);
      expect(lensMessage!.path, equals('/message'));
      final lensTraceId = ConflictFailure.resolvePath('/traceId');
      expect(lensTraceId, isNotNull);
      expect(lensTraceId!.path, equals('/traceId'));
      final lensIsRetryable = ConflictFailure.resolvePath('/isRetryable');
      expect(lensIsRetryable, isNotNull);
      expect(lensIsRetryable!.path, equals('/isRetryable'));
      final lensCode = ConflictFailure.resolvePath('/code');
      expect(lensCode, isNotNull);
      expect(lensCode!.path, equals('/code'));
    });
    test('isolates every field in ==, hashCode and copyWith', () {
      final baseline = ConflictFailure.fromTrusted(
        message: 'message-alpha-0',
        isRetryable: true,
      );
      final updated0 = baseline.copyWith(message: 'message-beta-1');
      expect(updated0.message, equals('message-beta-1'));
      expect(updated0, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated0)));
      expect(updated0 != baseline, isTrue);
      expect(baseline != updated0, isTrue);
      expect(updated0.hashCode, isNot(equals(baseline.hashCode)));
      final updated1 = baseline.copyWith(traceId: 'traceId-beta-2');
      expect(updated1.traceId, equals('traceId-beta-2'));
      expect(updated1, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated1)));
      expect(updated1 != baseline, isTrue);
      expect(baseline != updated1, isTrue);
      expect(updated1.hashCode, isNot(equals(baseline.hashCode)));
      final cleared1 = updated1.copyWith(traceId: null);
      expect(cleared1.traceId, isNull);
      expect(cleared1 != updated1, isTrue);
      expect(cleared1, isNot(equals(updated1)));
      final updated2 = baseline.copyWith(isRetryable: false);
      expect(updated2.isRetryable, equals(false));
      expect(updated2, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated2)));
      expect(updated2 != baseline, isTrue);
      expect(baseline != updated2, isTrue);
      expect(updated2.hashCode, isNot(equals(baseline.hashCode)));
      final updated3 = baseline.copyWith(code: 'code-beta-4');
      expect(updated3.code, equals('code-beta-4'));
      expect(updated3, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated3)));
      expect(updated3 != baseline, isTrue);
      expect(baseline != updated3, isTrue);
      expect(updated3.hashCode, isNot(equals(baseline.hashCode)));
      final cleared3 = updated3.copyWith(code: null);
      expect(cleared3.code, isNull);
      expect(cleared3 != updated3, isTrue);
      expect(cleared3, isNot(equals(updated3)));
    });
    test('names the offending pointer on a bad wire field', () {
      final baseline = ConflictFailure.fromTrusted(
        message: 'message-alpha-0',
        isRetryable: true,
      );
      final validWire = baseline.toWire();
      final bad0Wire = Map<String, Object?>.of(validWire);
      bad0Wire['message'] = Object();
      final bad0 = ConflictFailure.fromWire(bad0Wire);
      expect(bad0.isOk, isFalse);
      expect(bad0, isA<BoundaryErr<ConflictFailure>>());
      expect(
        (bad0 as BoundaryErr<ConflictFailure>).violations.any(
          (FieldViolation v) =>
              v.path == '/message' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad0.getOrThrow(), throwsStateError);
      final bad1Wire = Map<String, Object?>.of(validWire);
      bad1Wire['traceId'] = Object();
      final bad1 = ConflictFailure.fromWire(bad1Wire);
      expect(bad1.isOk, isFalse);
      expect(bad1, isA<BoundaryErr<ConflictFailure>>());
      expect(
        (bad1 as BoundaryErr<ConflictFailure>).violations.any(
          (FieldViolation v) =>
              v.path == '/traceId' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad1.getOrThrow(), throwsStateError);
      final omittedNullable_1Wire = Map<String, Object?>.of(validWire);
      omittedNullable_1Wire.remove('traceId');
      final omittedNullable_1 = ConflictFailure.fromWire(omittedNullable_1Wire);
      expect(omittedNullable_1.isOk, isTrue);
      expect(omittedNullable_1.valueOrNull?.traceId, isNull);
      final nullNullable_1Wire = Map<String, Object?>.of(validWire);
      nullNullable_1Wire['traceId'] = null;
      final nullNullable_1 = ConflictFailure.fromWire(nullNullable_1Wire);
      expect(nullNullable_1.isOk, isTrue);
      expect(nullNullable_1.valueOrNull?.traceId, isNull);
      final bad2Wire = Map<String, Object?>.of(validWire);
      bad2Wire['isRetryable'] = Object();
      final bad2 = ConflictFailure.fromWire(bad2Wire);
      expect(bad2.isOk, isFalse);
      expect(bad2, isA<BoundaryErr<ConflictFailure>>());
      expect(
        (bad2 as BoundaryErr<ConflictFailure>).violations.any(
          (FieldViolation v) =>
              v.path == '/isRetryable' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad2.getOrThrow(), throwsStateError);
      final bad3Wire = Map<String, Object?>.of(validWire);
      bad3Wire['code'] = Object();
      final bad3 = ConflictFailure.fromWire(bad3Wire);
      expect(bad3.isOk, isFalse);
      expect(bad3, isA<BoundaryErr<ConflictFailure>>());
      expect(
        (bad3 as BoundaryErr<ConflictFailure>).violations.any(
          (FieldViolation v) =>
              v.path == '/code' && v.expected.isNotEmpty && v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad3.getOrThrow(), throwsStateError);
      final omittedNullable_3Wire = Map<String, Object?>.of(validWire);
      omittedNullable_3Wire.remove('code');
      final omittedNullable_3 = ConflictFailure.fromWire(omittedNullable_3Wire);
      expect(omittedNullable_3.isOk, isTrue);
      expect(omittedNullable_3.valueOrNull?.code, isNull);
      final nullNullable_3Wire = Map<String, Object?>.of(validWire);
      nullNullable_3Wire['code'] = null;
      final nullNullable_3 = ConflictFailure.fromWire(nullNullable_3Wire);
      expect(nullNullable_3.isOk, isTrue);
      expect(nullNullable_3.valueOrNull?.code, isNull);
    });
  });
  group('NotFoundFailure generated contract', () {
    test('round-trips, compares structurally, and renders every field', () {
      final baseline = NotFoundFailure.fromTrusted(
        message: 'message-alpha-0',
        isRetryable: true,
      );
      final clone = NotFoundFailure.fromTrusted(
        message: 'message-alpha-0',
        isRetryable: true,
      );
      expect(baseline, equals(clone));
      expect(clone, equals(baseline));
      expect(baseline.hashCode, equals(clone.hashCode));
      expect(baseline, isNot(equals(Object())));
      expect(baseline.copyWith(), equals(baseline));
      final wire = baseline.toWire();
      final decoded = NotFoundFailure.fromWire(Map<String, Object?>.of(wire));
      expect(decoded.isOk, isTrue);
      expect(decoded.valueOrNull, equals(baseline));
      expect(decoded.getOrThrow().hashCode, equals(baseline.hashCode));
      final trusted = NotFoundFailure.fromTrusted(
        message: 'message-alpha-0',
        isRetryable: true,
      );
      expect(trusted, isA<NotFoundFailure>());
      final rendered = baseline.toString();
      expect(rendered, contains('NotFoundFailure'));
      expect(rendered, contains('message'));
      expect(rendered, contains('traceId'));
      expect(rendered, contains('isRetryable'));
      expect(rendered, contains('code'));
    });
    test('resolves every declared JSON pointer', () {
      final lensMessage = NotFoundFailure.resolvePath('/message');
      expect(lensMessage, isNotNull);
      expect(lensMessage!.path, equals('/message'));
      final lensTraceId = NotFoundFailure.resolvePath('/traceId');
      expect(lensTraceId, isNotNull);
      expect(lensTraceId!.path, equals('/traceId'));
      final lensIsRetryable = NotFoundFailure.resolvePath('/isRetryable');
      expect(lensIsRetryable, isNotNull);
      expect(lensIsRetryable!.path, equals('/isRetryable'));
      final lensCode = NotFoundFailure.resolvePath('/code');
      expect(lensCode, isNotNull);
      expect(lensCode!.path, equals('/code'));
    });
    test('isolates every field in ==, hashCode and copyWith', () {
      final baseline = NotFoundFailure.fromTrusted(
        message: 'message-alpha-0',
        isRetryable: true,
      );
      final updated0 = baseline.copyWith(message: 'message-beta-1');
      expect(updated0.message, equals('message-beta-1'));
      expect(updated0, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated0)));
      expect(updated0 != baseline, isTrue);
      expect(baseline != updated0, isTrue);
      expect(updated0.hashCode, isNot(equals(baseline.hashCode)));
      final updated1 = baseline.copyWith(traceId: 'traceId-beta-2');
      expect(updated1.traceId, equals('traceId-beta-2'));
      expect(updated1, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated1)));
      expect(updated1 != baseline, isTrue);
      expect(baseline != updated1, isTrue);
      expect(updated1.hashCode, isNot(equals(baseline.hashCode)));
      final cleared1 = updated1.copyWith(traceId: null);
      expect(cleared1.traceId, isNull);
      expect(cleared1 != updated1, isTrue);
      expect(cleared1, isNot(equals(updated1)));
      final updated2 = baseline.copyWith(isRetryable: false);
      expect(updated2.isRetryable, equals(false));
      expect(updated2, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated2)));
      expect(updated2 != baseline, isTrue);
      expect(baseline != updated2, isTrue);
      expect(updated2.hashCode, isNot(equals(baseline.hashCode)));
      final updated3 = baseline.copyWith(code: 'code-beta-4');
      expect(updated3.code, equals('code-beta-4'));
      expect(updated3, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated3)));
      expect(updated3 != baseline, isTrue);
      expect(baseline != updated3, isTrue);
      expect(updated3.hashCode, isNot(equals(baseline.hashCode)));
      final cleared3 = updated3.copyWith(code: null);
      expect(cleared3.code, isNull);
      expect(cleared3 != updated3, isTrue);
      expect(cleared3, isNot(equals(updated3)));
    });
    test('names the offending pointer on a bad wire field', () {
      final baseline = NotFoundFailure.fromTrusted(
        message: 'message-alpha-0',
        isRetryable: true,
      );
      final validWire = baseline.toWire();
      final bad0Wire = Map<String, Object?>.of(validWire);
      bad0Wire['message'] = Object();
      final bad0 = NotFoundFailure.fromWire(bad0Wire);
      expect(bad0.isOk, isFalse);
      expect(bad0, isA<BoundaryErr<NotFoundFailure>>());
      expect(
        (bad0 as BoundaryErr<NotFoundFailure>).violations.any(
          (FieldViolation v) =>
              v.path == '/message' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad0.getOrThrow(), throwsStateError);
      final bad1Wire = Map<String, Object?>.of(validWire);
      bad1Wire['traceId'] = Object();
      final bad1 = NotFoundFailure.fromWire(bad1Wire);
      expect(bad1.isOk, isFalse);
      expect(bad1, isA<BoundaryErr<NotFoundFailure>>());
      expect(
        (bad1 as BoundaryErr<NotFoundFailure>).violations.any(
          (FieldViolation v) =>
              v.path == '/traceId' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad1.getOrThrow(), throwsStateError);
      final omittedNullable_1Wire = Map<String, Object?>.of(validWire);
      omittedNullable_1Wire.remove('traceId');
      final omittedNullable_1 = NotFoundFailure.fromWire(omittedNullable_1Wire);
      expect(omittedNullable_1.isOk, isTrue);
      expect(omittedNullable_1.valueOrNull?.traceId, isNull);
      final nullNullable_1Wire = Map<String, Object?>.of(validWire);
      nullNullable_1Wire['traceId'] = null;
      final nullNullable_1 = NotFoundFailure.fromWire(nullNullable_1Wire);
      expect(nullNullable_1.isOk, isTrue);
      expect(nullNullable_1.valueOrNull?.traceId, isNull);
      final bad2Wire = Map<String, Object?>.of(validWire);
      bad2Wire['isRetryable'] = Object();
      final bad2 = NotFoundFailure.fromWire(bad2Wire);
      expect(bad2.isOk, isFalse);
      expect(bad2, isA<BoundaryErr<NotFoundFailure>>());
      expect(
        (bad2 as BoundaryErr<NotFoundFailure>).violations.any(
          (FieldViolation v) =>
              v.path == '/isRetryable' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad2.getOrThrow(), throwsStateError);
      final bad3Wire = Map<String, Object?>.of(validWire);
      bad3Wire['code'] = Object();
      final bad3 = NotFoundFailure.fromWire(bad3Wire);
      expect(bad3.isOk, isFalse);
      expect(bad3, isA<BoundaryErr<NotFoundFailure>>());
      expect(
        (bad3 as BoundaryErr<NotFoundFailure>).violations.any(
          (FieldViolation v) =>
              v.path == '/code' && v.expected.isNotEmpty && v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad3.getOrThrow(), throwsStateError);
      final omittedNullable_3Wire = Map<String, Object?>.of(validWire);
      omittedNullable_3Wire.remove('code');
      final omittedNullable_3 = NotFoundFailure.fromWire(omittedNullable_3Wire);
      expect(omittedNullable_3.isOk, isTrue);
      expect(omittedNullable_3.valueOrNull?.code, isNull);
      final nullNullable_3Wire = Map<String, Object?>.of(validWire);
      nullNullable_3Wire['code'] = null;
      final nullNullable_3 = NotFoundFailure.fromWire(nullNullable_3Wire);
      expect(nullNullable_3.isOk, isTrue);
      expect(nullNullable_3.valueOrNull?.code, isNull);
    });
  });
  group('PolicyDeniedFailure generated contract', () {
    test('round-trips, compares structurally, and renders every field', () {
      final baseline = PolicyDeniedFailure.fromTrusted(
        message: 'message-alpha-0',
        isRetryable: true,
      );
      final clone = PolicyDeniedFailure.fromTrusted(
        message: 'message-alpha-0',
        isRetryable: true,
      );
      expect(baseline, equals(clone));
      expect(clone, equals(baseline));
      expect(baseline.hashCode, equals(clone.hashCode));
      expect(baseline, isNot(equals(Object())));
      expect(baseline.copyWith(), equals(baseline));
      final wire = baseline.toWire();
      final decoded = PolicyDeniedFailure.fromWire(
        Map<String, Object?>.of(wire),
      );
      expect(decoded.isOk, isTrue);
      expect(decoded.valueOrNull, equals(baseline));
      expect(decoded.getOrThrow().hashCode, equals(baseline.hashCode));
      final trusted = PolicyDeniedFailure.fromTrusted(
        message: 'message-alpha-0',
        isRetryable: true,
      );
      expect(trusted, isA<PolicyDeniedFailure>());
      final rendered = baseline.toString();
      expect(rendered, contains('PolicyDeniedFailure'));
      expect(rendered, contains('message'));
      expect(rendered, contains('traceId'));
      expect(rendered, contains('isRetryable'));
      expect(rendered, contains('code'));
    });
    test('resolves every declared JSON pointer', () {
      final lensMessage = PolicyDeniedFailure.resolvePath('/message');
      expect(lensMessage, isNotNull);
      expect(lensMessage!.path, equals('/message'));
      final lensTraceId = PolicyDeniedFailure.resolvePath('/traceId');
      expect(lensTraceId, isNotNull);
      expect(lensTraceId!.path, equals('/traceId'));
      final lensIsRetryable = PolicyDeniedFailure.resolvePath('/isRetryable');
      expect(lensIsRetryable, isNotNull);
      expect(lensIsRetryable!.path, equals('/isRetryable'));
      final lensCode = PolicyDeniedFailure.resolvePath('/code');
      expect(lensCode, isNotNull);
      expect(lensCode!.path, equals('/code'));
    });
    test('isolates every field in ==, hashCode and copyWith', () {
      final baseline = PolicyDeniedFailure.fromTrusted(
        message: 'message-alpha-0',
        isRetryable: true,
      );
      final updated0 = baseline.copyWith(message: 'message-beta-1');
      expect(updated0.message, equals('message-beta-1'));
      expect(updated0, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated0)));
      expect(updated0 != baseline, isTrue);
      expect(baseline != updated0, isTrue);
      expect(updated0.hashCode, isNot(equals(baseline.hashCode)));
      final updated1 = baseline.copyWith(traceId: 'traceId-beta-2');
      expect(updated1.traceId, equals('traceId-beta-2'));
      expect(updated1, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated1)));
      expect(updated1 != baseline, isTrue);
      expect(baseline != updated1, isTrue);
      expect(updated1.hashCode, isNot(equals(baseline.hashCode)));
      final cleared1 = updated1.copyWith(traceId: null);
      expect(cleared1.traceId, isNull);
      expect(cleared1 != updated1, isTrue);
      expect(cleared1, isNot(equals(updated1)));
      final updated2 = baseline.copyWith(isRetryable: false);
      expect(updated2.isRetryable, equals(false));
      expect(updated2, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated2)));
      expect(updated2 != baseline, isTrue);
      expect(baseline != updated2, isTrue);
      expect(updated2.hashCode, isNot(equals(baseline.hashCode)));
      final updated3 = baseline.copyWith(code: 'code-beta-4');
      expect(updated3.code, equals('code-beta-4'));
      expect(updated3, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated3)));
      expect(updated3 != baseline, isTrue);
      expect(baseline != updated3, isTrue);
      expect(updated3.hashCode, isNot(equals(baseline.hashCode)));
      final cleared3 = updated3.copyWith(code: null);
      expect(cleared3.code, isNull);
      expect(cleared3 != updated3, isTrue);
      expect(cleared3, isNot(equals(updated3)));
    });
    test('names the offending pointer on a bad wire field', () {
      final baseline = PolicyDeniedFailure.fromTrusted(
        message: 'message-alpha-0',
        isRetryable: true,
      );
      final validWire = baseline.toWire();
      final bad0Wire = Map<String, Object?>.of(validWire);
      bad0Wire['message'] = Object();
      final bad0 = PolicyDeniedFailure.fromWire(bad0Wire);
      expect(bad0.isOk, isFalse);
      expect(bad0, isA<BoundaryErr<PolicyDeniedFailure>>());
      expect(
        (bad0 as BoundaryErr<PolicyDeniedFailure>).violations.any(
          (FieldViolation v) =>
              v.path == '/message' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad0.getOrThrow(), throwsStateError);
      final bad1Wire = Map<String, Object?>.of(validWire);
      bad1Wire['traceId'] = Object();
      final bad1 = PolicyDeniedFailure.fromWire(bad1Wire);
      expect(bad1.isOk, isFalse);
      expect(bad1, isA<BoundaryErr<PolicyDeniedFailure>>());
      expect(
        (bad1 as BoundaryErr<PolicyDeniedFailure>).violations.any(
          (FieldViolation v) =>
              v.path == '/traceId' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad1.getOrThrow(), throwsStateError);
      final omittedNullable_1Wire = Map<String, Object?>.of(validWire);
      omittedNullable_1Wire.remove('traceId');
      final omittedNullable_1 = PolicyDeniedFailure.fromWire(
        omittedNullable_1Wire,
      );
      expect(omittedNullable_1.isOk, isTrue);
      expect(omittedNullable_1.valueOrNull?.traceId, isNull);
      final nullNullable_1Wire = Map<String, Object?>.of(validWire);
      nullNullable_1Wire['traceId'] = null;
      final nullNullable_1 = PolicyDeniedFailure.fromWire(nullNullable_1Wire);
      expect(nullNullable_1.isOk, isTrue);
      expect(nullNullable_1.valueOrNull?.traceId, isNull);
      final bad2Wire = Map<String, Object?>.of(validWire);
      bad2Wire['isRetryable'] = Object();
      final bad2 = PolicyDeniedFailure.fromWire(bad2Wire);
      expect(bad2.isOk, isFalse);
      expect(bad2, isA<BoundaryErr<PolicyDeniedFailure>>());
      expect(
        (bad2 as BoundaryErr<PolicyDeniedFailure>).violations.any(
          (FieldViolation v) =>
              v.path == '/isRetryable' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad2.getOrThrow(), throwsStateError);
      final bad3Wire = Map<String, Object?>.of(validWire);
      bad3Wire['code'] = Object();
      final bad3 = PolicyDeniedFailure.fromWire(bad3Wire);
      expect(bad3.isOk, isFalse);
      expect(bad3, isA<BoundaryErr<PolicyDeniedFailure>>());
      expect(
        (bad3 as BoundaryErr<PolicyDeniedFailure>).violations.any(
          (FieldViolation v) =>
              v.path == '/code' && v.expected.isNotEmpty && v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad3.getOrThrow(), throwsStateError);
      final omittedNullable_3Wire = Map<String, Object?>.of(validWire);
      omittedNullable_3Wire.remove('code');
      final omittedNullable_3 = PolicyDeniedFailure.fromWire(
        omittedNullable_3Wire,
      );
      expect(omittedNullable_3.isOk, isTrue);
      expect(omittedNullable_3.valueOrNull?.code, isNull);
      final nullNullable_3Wire = Map<String, Object?>.of(validWire);
      nullNullable_3Wire['code'] = null;
      final nullNullable_3 = PolicyDeniedFailure.fromWire(nullNullable_3Wire);
      expect(nullNullable_3.isOk, isTrue);
      expect(nullNullable_3.valueOrNull?.code, isNull);
    });
  });
  group('StorageFailure generated contract', () {
    test('round-trips, compares structurally, and renders every field', () {
      final baseline = StorageFailure.fromTrusted(
        message: 'message-alpha-0',
        isRetryable: true,
      );
      final clone = StorageFailure.fromTrusted(
        message: 'message-alpha-0',
        isRetryable: true,
      );
      expect(baseline, equals(clone));
      expect(clone, equals(baseline));
      expect(baseline.hashCode, equals(clone.hashCode));
      expect(baseline, isNot(equals(Object())));
      expect(baseline.copyWith(), equals(baseline));
      final wire = baseline.toWire();
      final decoded = StorageFailure.fromWire(Map<String, Object?>.of(wire));
      expect(decoded.isOk, isTrue);
      expect(decoded.valueOrNull, equals(baseline));
      expect(decoded.getOrThrow().hashCode, equals(baseline.hashCode));
      final trusted = StorageFailure.fromTrusted(
        message: 'message-alpha-0',
        isRetryable: true,
      );
      expect(trusted, isA<StorageFailure>());
      final rendered = baseline.toString();
      expect(rendered, contains('StorageFailure'));
      expect(rendered, contains('message'));
      expect(rendered, contains('traceId'));
      expect(rendered, contains('isRetryable'));
      expect(rendered, contains('code'));
    });
    test('resolves every declared JSON pointer', () {
      final lensMessage = StorageFailure.resolvePath('/message');
      expect(lensMessage, isNotNull);
      expect(lensMessage!.path, equals('/message'));
      final lensTraceId = StorageFailure.resolvePath('/traceId');
      expect(lensTraceId, isNotNull);
      expect(lensTraceId!.path, equals('/traceId'));
      final lensIsRetryable = StorageFailure.resolvePath('/isRetryable');
      expect(lensIsRetryable, isNotNull);
      expect(lensIsRetryable!.path, equals('/isRetryable'));
      final lensCode = StorageFailure.resolvePath('/code');
      expect(lensCode, isNotNull);
      expect(lensCode!.path, equals('/code'));
    });
    test('isolates every field in ==, hashCode and copyWith', () {
      final baseline = StorageFailure.fromTrusted(
        message: 'message-alpha-0',
        isRetryable: true,
      );
      final updated0 = baseline.copyWith(message: 'message-beta-1');
      expect(updated0.message, equals('message-beta-1'));
      expect(updated0, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated0)));
      expect(updated0 != baseline, isTrue);
      expect(baseline != updated0, isTrue);
      expect(updated0.hashCode, isNot(equals(baseline.hashCode)));
      final updated1 = baseline.copyWith(traceId: 'traceId-beta-2');
      expect(updated1.traceId, equals('traceId-beta-2'));
      expect(updated1, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated1)));
      expect(updated1 != baseline, isTrue);
      expect(baseline != updated1, isTrue);
      expect(updated1.hashCode, isNot(equals(baseline.hashCode)));
      final cleared1 = updated1.copyWith(traceId: null);
      expect(cleared1.traceId, isNull);
      expect(cleared1 != updated1, isTrue);
      expect(cleared1, isNot(equals(updated1)));
      final updated2 = baseline.copyWith(isRetryable: false);
      expect(updated2.isRetryable, equals(false));
      expect(updated2, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated2)));
      expect(updated2 != baseline, isTrue);
      expect(baseline != updated2, isTrue);
      expect(updated2.hashCode, isNot(equals(baseline.hashCode)));
      final updated3 = baseline.copyWith(code: 'code-beta-4');
      expect(updated3.code, equals('code-beta-4'));
      expect(updated3, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated3)));
      expect(updated3 != baseline, isTrue);
      expect(baseline != updated3, isTrue);
      expect(updated3.hashCode, isNot(equals(baseline.hashCode)));
      final cleared3 = updated3.copyWith(code: null);
      expect(cleared3.code, isNull);
      expect(cleared3 != updated3, isTrue);
      expect(cleared3, isNot(equals(updated3)));
    });
    test('names the offending pointer on a bad wire field', () {
      final baseline = StorageFailure.fromTrusted(
        message: 'message-alpha-0',
        isRetryable: true,
      );
      final validWire = baseline.toWire();
      final bad0Wire = Map<String, Object?>.of(validWire);
      bad0Wire['message'] = Object();
      final bad0 = StorageFailure.fromWire(bad0Wire);
      expect(bad0.isOk, isFalse);
      expect(bad0, isA<BoundaryErr<StorageFailure>>());
      expect(
        (bad0 as BoundaryErr<StorageFailure>).violations.any(
          (FieldViolation v) =>
              v.path == '/message' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad0.getOrThrow(), throwsStateError);
      final bad1Wire = Map<String, Object?>.of(validWire);
      bad1Wire['traceId'] = Object();
      final bad1 = StorageFailure.fromWire(bad1Wire);
      expect(bad1.isOk, isFalse);
      expect(bad1, isA<BoundaryErr<StorageFailure>>());
      expect(
        (bad1 as BoundaryErr<StorageFailure>).violations.any(
          (FieldViolation v) =>
              v.path == '/traceId' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad1.getOrThrow(), throwsStateError);
      final omittedNullable_1Wire = Map<String, Object?>.of(validWire);
      omittedNullable_1Wire.remove('traceId');
      final omittedNullable_1 = StorageFailure.fromWire(omittedNullable_1Wire);
      expect(omittedNullable_1.isOk, isTrue);
      expect(omittedNullable_1.valueOrNull?.traceId, isNull);
      final nullNullable_1Wire = Map<String, Object?>.of(validWire);
      nullNullable_1Wire['traceId'] = null;
      final nullNullable_1 = StorageFailure.fromWire(nullNullable_1Wire);
      expect(nullNullable_1.isOk, isTrue);
      expect(nullNullable_1.valueOrNull?.traceId, isNull);
      final bad2Wire = Map<String, Object?>.of(validWire);
      bad2Wire['isRetryable'] = Object();
      final bad2 = StorageFailure.fromWire(bad2Wire);
      expect(bad2.isOk, isFalse);
      expect(bad2, isA<BoundaryErr<StorageFailure>>());
      expect(
        (bad2 as BoundaryErr<StorageFailure>).violations.any(
          (FieldViolation v) =>
              v.path == '/isRetryable' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad2.getOrThrow(), throwsStateError);
      final bad3Wire = Map<String, Object?>.of(validWire);
      bad3Wire['code'] = Object();
      final bad3 = StorageFailure.fromWire(bad3Wire);
      expect(bad3.isOk, isFalse);
      expect(bad3, isA<BoundaryErr<StorageFailure>>());
      expect(
        (bad3 as BoundaryErr<StorageFailure>).violations.any(
          (FieldViolation v) =>
              v.path == '/code' && v.expected.isNotEmpty && v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad3.getOrThrow(), throwsStateError);
      final omittedNullable_3Wire = Map<String, Object?>.of(validWire);
      omittedNullable_3Wire.remove('code');
      final omittedNullable_3 = StorageFailure.fromWire(omittedNullable_3Wire);
      expect(omittedNullable_3.isOk, isTrue);
      expect(omittedNullable_3.valueOrNull?.code, isNull);
      final nullNullable_3Wire = Map<String, Object?>.of(validWire);
      nullNullable_3Wire['code'] = null;
      final nullNullable_3 = StorageFailure.fromWire(nullNullable_3Wire);
      expect(nullNullable_3.isOk, isTrue);
      expect(nullNullable_3.valueOrNull?.code, isNull);
    });
  });
  group('UnexpectedFailure generated contract', () {
    test('round-trips, compares structurally, and renders every field', () {
      final baseline = UnexpectedFailure.fromTrusted(
        message: 'message-alpha-0',
        isRetryable: true,
      );
      final clone = UnexpectedFailure.fromTrusted(
        message: 'message-alpha-0',
        isRetryable: true,
      );
      expect(baseline, equals(clone));
      expect(clone, equals(baseline));
      expect(baseline.hashCode, equals(clone.hashCode));
      expect(baseline, isNot(equals(Object())));
      expect(baseline.copyWith(), equals(baseline));
      final wire = baseline.toWire();
      final decoded = UnexpectedFailure.fromWire(Map<String, Object?>.of(wire));
      expect(decoded.isOk, isTrue);
      expect(decoded.valueOrNull, equals(baseline));
      expect(decoded.getOrThrow().hashCode, equals(baseline.hashCode));
      final trusted = UnexpectedFailure.fromTrusted(
        message: 'message-alpha-0',
        isRetryable: true,
      );
      expect(trusted, isA<UnexpectedFailure>());
      final rendered = baseline.toString();
      expect(rendered, contains('UnexpectedFailure'));
      expect(rendered, contains('message'));
      expect(rendered, contains('traceId'));
      expect(rendered, contains('isRetryable'));
      expect(rendered, contains('code'));
    });
    test('resolves every declared JSON pointer', () {
      final lensMessage = UnexpectedFailure.resolvePath('/message');
      expect(lensMessage, isNotNull);
      expect(lensMessage!.path, equals('/message'));
      final lensTraceId = UnexpectedFailure.resolvePath('/traceId');
      expect(lensTraceId, isNotNull);
      expect(lensTraceId!.path, equals('/traceId'));
      final lensIsRetryable = UnexpectedFailure.resolvePath('/isRetryable');
      expect(lensIsRetryable, isNotNull);
      expect(lensIsRetryable!.path, equals('/isRetryable'));
      final lensCode = UnexpectedFailure.resolvePath('/code');
      expect(lensCode, isNotNull);
      expect(lensCode!.path, equals('/code'));
    });
    test('isolates every field in ==, hashCode and copyWith', () {
      final baseline = UnexpectedFailure.fromTrusted(
        message: 'message-alpha-0',
        isRetryable: true,
      );
      final updated0 = baseline.copyWith(message: 'message-beta-1');
      expect(updated0.message, equals('message-beta-1'));
      expect(updated0, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated0)));
      expect(updated0 != baseline, isTrue);
      expect(baseline != updated0, isTrue);
      expect(updated0.hashCode, isNot(equals(baseline.hashCode)));
      final updated1 = baseline.copyWith(traceId: 'traceId-beta-2');
      expect(updated1.traceId, equals('traceId-beta-2'));
      expect(updated1, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated1)));
      expect(updated1 != baseline, isTrue);
      expect(baseline != updated1, isTrue);
      expect(updated1.hashCode, isNot(equals(baseline.hashCode)));
      final cleared1 = updated1.copyWith(traceId: null);
      expect(cleared1.traceId, isNull);
      expect(cleared1 != updated1, isTrue);
      expect(cleared1, isNot(equals(updated1)));
      final updated2 = baseline.copyWith(isRetryable: false);
      expect(updated2.isRetryable, equals(false));
      expect(updated2, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated2)));
      expect(updated2 != baseline, isTrue);
      expect(baseline != updated2, isTrue);
      expect(updated2.hashCode, isNot(equals(baseline.hashCode)));
      final updated3 = baseline.copyWith(code: 'code-beta-4');
      expect(updated3.code, equals('code-beta-4'));
      expect(updated3, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated3)));
      expect(updated3 != baseline, isTrue);
      expect(baseline != updated3, isTrue);
      expect(updated3.hashCode, isNot(equals(baseline.hashCode)));
      final cleared3 = updated3.copyWith(code: null);
      expect(cleared3.code, isNull);
      expect(cleared3 != updated3, isTrue);
      expect(cleared3, isNot(equals(updated3)));
    });
    test('names the offending pointer on a bad wire field', () {
      final baseline = UnexpectedFailure.fromTrusted(
        message: 'message-alpha-0',
        isRetryable: true,
      );
      final validWire = baseline.toWire();
      final bad0Wire = Map<String, Object?>.of(validWire);
      bad0Wire['message'] = Object();
      final bad0 = UnexpectedFailure.fromWire(bad0Wire);
      expect(bad0.isOk, isFalse);
      expect(bad0, isA<BoundaryErr<UnexpectedFailure>>());
      expect(
        (bad0 as BoundaryErr<UnexpectedFailure>).violations.any(
          (FieldViolation v) =>
              v.path == '/message' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad0.getOrThrow(), throwsStateError);
      final bad1Wire = Map<String, Object?>.of(validWire);
      bad1Wire['traceId'] = Object();
      final bad1 = UnexpectedFailure.fromWire(bad1Wire);
      expect(bad1.isOk, isFalse);
      expect(bad1, isA<BoundaryErr<UnexpectedFailure>>());
      expect(
        (bad1 as BoundaryErr<UnexpectedFailure>).violations.any(
          (FieldViolation v) =>
              v.path == '/traceId' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad1.getOrThrow(), throwsStateError);
      final omittedNullable_1Wire = Map<String, Object?>.of(validWire);
      omittedNullable_1Wire.remove('traceId');
      final omittedNullable_1 = UnexpectedFailure.fromWire(
        omittedNullable_1Wire,
      );
      expect(omittedNullable_1.isOk, isTrue);
      expect(omittedNullable_1.valueOrNull?.traceId, isNull);
      final nullNullable_1Wire = Map<String, Object?>.of(validWire);
      nullNullable_1Wire['traceId'] = null;
      final nullNullable_1 = UnexpectedFailure.fromWire(nullNullable_1Wire);
      expect(nullNullable_1.isOk, isTrue);
      expect(nullNullable_1.valueOrNull?.traceId, isNull);
      final bad2Wire = Map<String, Object?>.of(validWire);
      bad2Wire['isRetryable'] = Object();
      final bad2 = UnexpectedFailure.fromWire(bad2Wire);
      expect(bad2.isOk, isFalse);
      expect(bad2, isA<BoundaryErr<UnexpectedFailure>>());
      expect(
        (bad2 as BoundaryErr<UnexpectedFailure>).violations.any(
          (FieldViolation v) =>
              v.path == '/isRetryable' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad2.getOrThrow(), throwsStateError);
      final bad3Wire = Map<String, Object?>.of(validWire);
      bad3Wire['code'] = Object();
      final bad3 = UnexpectedFailure.fromWire(bad3Wire);
      expect(bad3.isOk, isFalse);
      expect(bad3, isA<BoundaryErr<UnexpectedFailure>>());
      expect(
        (bad3 as BoundaryErr<UnexpectedFailure>).violations.any(
          (FieldViolation v) =>
              v.path == '/code' && v.expected.isNotEmpty && v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad3.getOrThrow(), throwsStateError);
      final omittedNullable_3Wire = Map<String, Object?>.of(validWire);
      omittedNullable_3Wire.remove('code');
      final omittedNullable_3 = UnexpectedFailure.fromWire(
        omittedNullable_3Wire,
      );
      expect(omittedNullable_3.isOk, isTrue);
      expect(omittedNullable_3.valueOrNull?.code, isNull);
      final nullNullable_3Wire = Map<String, Object?>.of(validWire);
      nullNullable_3Wire['code'] = null;
      final nullNullable_3 = UnexpectedFailure.fromWire(nullNullable_3Wire);
      expect(nullNullable_3.isOk, isTrue);
      expect(nullNullable_3.valueOrNull?.code, isNull);
    });
  });
  group('NetworkFailure generated contract', () {
    test('round-trips, compares structurally, and renders every field', () {
      final baseline = NetworkFailure.fromTrusted(
        message: 'message-alpha-0',
        isRetryable: true,
      );
      final clone = NetworkFailure.fromTrusted(
        message: 'message-alpha-0',
        isRetryable: true,
      );
      expect(baseline, equals(clone));
      expect(clone, equals(baseline));
      expect(baseline.hashCode, equals(clone.hashCode));
      expect(baseline, isNot(equals(Object())));
      expect(baseline.copyWith(), equals(baseline));
      final wire = baseline.toWire();
      final decoded = NetworkFailure.fromWire(Map<String, Object?>.of(wire));
      expect(decoded.isOk, isTrue);
      expect(decoded.valueOrNull, equals(baseline));
      expect(decoded.getOrThrow().hashCode, equals(baseline.hashCode));
      final trusted = NetworkFailure.fromTrusted(
        message: 'message-alpha-0',
        isRetryable: true,
      );
      expect(trusted, isA<NetworkFailure>());
      final rendered = baseline.toString();
      expect(rendered, contains('NetworkFailure'));
      expect(rendered, contains('message'));
      expect(rendered, contains('traceId'));
      expect(rendered, contains('isRetryable'));
      expect(rendered, contains('code'));
    });
    test('resolves every declared JSON pointer', () {
      final lensMessage = NetworkFailure.resolvePath('/message');
      expect(lensMessage, isNotNull);
      expect(lensMessage!.path, equals('/message'));
      final lensTraceId = NetworkFailure.resolvePath('/traceId');
      expect(lensTraceId, isNotNull);
      expect(lensTraceId!.path, equals('/traceId'));
      final lensIsRetryable = NetworkFailure.resolvePath('/isRetryable');
      expect(lensIsRetryable, isNotNull);
      expect(lensIsRetryable!.path, equals('/isRetryable'));
      final lensCode = NetworkFailure.resolvePath('/code');
      expect(lensCode, isNotNull);
      expect(lensCode!.path, equals('/code'));
    });
    test('isolates every field in ==, hashCode and copyWith', () {
      final baseline = NetworkFailure.fromTrusted(
        message: 'message-alpha-0',
        isRetryable: true,
      );
      final updated0 = baseline.copyWith(message: 'message-beta-1');
      expect(updated0.message, equals('message-beta-1'));
      expect(updated0, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated0)));
      expect(updated0 != baseline, isTrue);
      expect(baseline != updated0, isTrue);
      expect(updated0.hashCode, isNot(equals(baseline.hashCode)));
      final updated1 = baseline.copyWith(traceId: 'traceId-beta-2');
      expect(updated1.traceId, equals('traceId-beta-2'));
      expect(updated1, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated1)));
      expect(updated1 != baseline, isTrue);
      expect(baseline != updated1, isTrue);
      expect(updated1.hashCode, isNot(equals(baseline.hashCode)));
      final cleared1 = updated1.copyWith(traceId: null);
      expect(cleared1.traceId, isNull);
      expect(cleared1 != updated1, isTrue);
      expect(cleared1, isNot(equals(updated1)));
      final updated2 = baseline.copyWith(isRetryable: false);
      expect(updated2.isRetryable, equals(false));
      expect(updated2, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated2)));
      expect(updated2 != baseline, isTrue);
      expect(baseline != updated2, isTrue);
      expect(updated2.hashCode, isNot(equals(baseline.hashCode)));
      final updated3 = baseline.copyWith(code: 'code-beta-4');
      expect(updated3.code, equals('code-beta-4'));
      expect(updated3, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated3)));
      expect(updated3 != baseline, isTrue);
      expect(baseline != updated3, isTrue);
      expect(updated3.hashCode, isNot(equals(baseline.hashCode)));
      final cleared3 = updated3.copyWith(code: null);
      expect(cleared3.code, isNull);
      expect(cleared3 != updated3, isTrue);
      expect(cleared3, isNot(equals(updated3)));
    });
    test('names the offending pointer on a bad wire field', () {
      final baseline = NetworkFailure.fromTrusted(
        message: 'message-alpha-0',
        isRetryable: true,
      );
      final validWire = baseline.toWire();
      final bad0Wire = Map<String, Object?>.of(validWire);
      bad0Wire['message'] = Object();
      final bad0 = NetworkFailure.fromWire(bad0Wire);
      expect(bad0.isOk, isFalse);
      expect(bad0, isA<BoundaryErr<NetworkFailure>>());
      expect(
        (bad0 as BoundaryErr<NetworkFailure>).violations.any(
          (FieldViolation v) =>
              v.path == '/message' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad0.getOrThrow(), throwsStateError);
      final bad1Wire = Map<String, Object?>.of(validWire);
      bad1Wire['traceId'] = Object();
      final bad1 = NetworkFailure.fromWire(bad1Wire);
      expect(bad1.isOk, isFalse);
      expect(bad1, isA<BoundaryErr<NetworkFailure>>());
      expect(
        (bad1 as BoundaryErr<NetworkFailure>).violations.any(
          (FieldViolation v) =>
              v.path == '/traceId' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad1.getOrThrow(), throwsStateError);
      final omittedNullable_1Wire = Map<String, Object?>.of(validWire);
      omittedNullable_1Wire.remove('traceId');
      final omittedNullable_1 = NetworkFailure.fromWire(omittedNullable_1Wire);
      expect(omittedNullable_1.isOk, isTrue);
      expect(omittedNullable_1.valueOrNull?.traceId, isNull);
      final nullNullable_1Wire = Map<String, Object?>.of(validWire);
      nullNullable_1Wire['traceId'] = null;
      final nullNullable_1 = NetworkFailure.fromWire(nullNullable_1Wire);
      expect(nullNullable_1.isOk, isTrue);
      expect(nullNullable_1.valueOrNull?.traceId, isNull);
      final bad2Wire = Map<String, Object?>.of(validWire);
      bad2Wire['isRetryable'] = Object();
      final bad2 = NetworkFailure.fromWire(bad2Wire);
      expect(bad2.isOk, isFalse);
      expect(bad2, isA<BoundaryErr<NetworkFailure>>());
      expect(
        (bad2 as BoundaryErr<NetworkFailure>).violations.any(
          (FieldViolation v) =>
              v.path == '/isRetryable' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad2.getOrThrow(), throwsStateError);
      final bad3Wire = Map<String, Object?>.of(validWire);
      bad3Wire['code'] = Object();
      final bad3 = NetworkFailure.fromWire(bad3Wire);
      expect(bad3.isOk, isFalse);
      expect(bad3, isA<BoundaryErr<NetworkFailure>>());
      expect(
        (bad3 as BoundaryErr<NetworkFailure>).violations.any(
          (FieldViolation v) =>
              v.path == '/code' && v.expected.isNotEmpty && v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad3.getOrThrow(), throwsStateError);
      final omittedNullable_3Wire = Map<String, Object?>.of(validWire);
      omittedNullable_3Wire.remove('code');
      final omittedNullable_3 = NetworkFailure.fromWire(omittedNullable_3Wire);
      expect(omittedNullable_3.isOk, isTrue);
      expect(omittedNullable_3.valueOrNull?.code, isNull);
      final nullNullable_3Wire = Map<String, Object?>.of(validWire);
      nullNullable_3Wire['code'] = null;
      final nullNullable_3 = NetworkFailure.fromWire(nullNullable_3Wire);
      expect(nullNullable_3.isOk, isTrue);
      expect(nullNullable_3.valueOrNull?.code, isNull);
    });
  });
  group('TimeoutFailure generated contract', () {
    test('round-trips, compares structurally, and renders every field', () {
      final baseline = TimeoutFailure.fromTrusted(
        message: 'message-alpha-0',
        isRetryable: true,
      );
      final clone = TimeoutFailure.fromTrusted(
        message: 'message-alpha-0',
        isRetryable: true,
      );
      expect(baseline, equals(clone));
      expect(clone, equals(baseline));
      expect(baseline.hashCode, equals(clone.hashCode));
      expect(baseline, isNot(equals(Object())));
      expect(baseline.copyWith(), equals(baseline));
      final wire = baseline.toWire();
      final decoded = TimeoutFailure.fromWire(Map<String, Object?>.of(wire));
      expect(decoded.isOk, isTrue);
      expect(decoded.valueOrNull, equals(baseline));
      expect(decoded.getOrThrow().hashCode, equals(baseline.hashCode));
      final trusted = TimeoutFailure.fromTrusted(
        message: 'message-alpha-0',
        isRetryable: true,
      );
      expect(trusted, isA<TimeoutFailure>());
      final rendered = baseline.toString();
      expect(rendered, contains('TimeoutFailure'));
      expect(rendered, contains('message'));
      expect(rendered, contains('traceId'));
      expect(rendered, contains('isRetryable'));
      expect(rendered, contains('code'));
    });
    test('resolves every declared JSON pointer', () {
      final lensMessage = TimeoutFailure.resolvePath('/message');
      expect(lensMessage, isNotNull);
      expect(lensMessage!.path, equals('/message'));
      final lensTraceId = TimeoutFailure.resolvePath('/traceId');
      expect(lensTraceId, isNotNull);
      expect(lensTraceId!.path, equals('/traceId'));
      final lensIsRetryable = TimeoutFailure.resolvePath('/isRetryable');
      expect(lensIsRetryable, isNotNull);
      expect(lensIsRetryable!.path, equals('/isRetryable'));
      final lensCode = TimeoutFailure.resolvePath('/code');
      expect(lensCode, isNotNull);
      expect(lensCode!.path, equals('/code'));
    });
    test('isolates every field in ==, hashCode and copyWith', () {
      final baseline = TimeoutFailure.fromTrusted(
        message: 'message-alpha-0',
        isRetryable: true,
      );
      final updated0 = baseline.copyWith(message: 'message-beta-1');
      expect(updated0.message, equals('message-beta-1'));
      expect(updated0, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated0)));
      expect(updated0 != baseline, isTrue);
      expect(baseline != updated0, isTrue);
      expect(updated0.hashCode, isNot(equals(baseline.hashCode)));
      final updated1 = baseline.copyWith(traceId: 'traceId-beta-2');
      expect(updated1.traceId, equals('traceId-beta-2'));
      expect(updated1, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated1)));
      expect(updated1 != baseline, isTrue);
      expect(baseline != updated1, isTrue);
      expect(updated1.hashCode, isNot(equals(baseline.hashCode)));
      final cleared1 = updated1.copyWith(traceId: null);
      expect(cleared1.traceId, isNull);
      expect(cleared1 != updated1, isTrue);
      expect(cleared1, isNot(equals(updated1)));
      final updated2 = baseline.copyWith(isRetryable: false);
      expect(updated2.isRetryable, equals(false));
      expect(updated2, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated2)));
      expect(updated2 != baseline, isTrue);
      expect(baseline != updated2, isTrue);
      expect(updated2.hashCode, isNot(equals(baseline.hashCode)));
      final updated3 = baseline.copyWith(code: 'code-beta-4');
      expect(updated3.code, equals('code-beta-4'));
      expect(updated3, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated3)));
      expect(updated3 != baseline, isTrue);
      expect(baseline != updated3, isTrue);
      expect(updated3.hashCode, isNot(equals(baseline.hashCode)));
      final cleared3 = updated3.copyWith(code: null);
      expect(cleared3.code, isNull);
      expect(cleared3 != updated3, isTrue);
      expect(cleared3, isNot(equals(updated3)));
    });
    test('names the offending pointer on a bad wire field', () {
      final baseline = TimeoutFailure.fromTrusted(
        message: 'message-alpha-0',
        isRetryable: true,
      );
      final validWire = baseline.toWire();
      final bad0Wire = Map<String, Object?>.of(validWire);
      bad0Wire['message'] = Object();
      final bad0 = TimeoutFailure.fromWire(bad0Wire);
      expect(bad0.isOk, isFalse);
      expect(bad0, isA<BoundaryErr<TimeoutFailure>>());
      expect(
        (bad0 as BoundaryErr<TimeoutFailure>).violations.any(
          (FieldViolation v) =>
              v.path == '/message' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad0.getOrThrow(), throwsStateError);
      final bad1Wire = Map<String, Object?>.of(validWire);
      bad1Wire['traceId'] = Object();
      final bad1 = TimeoutFailure.fromWire(bad1Wire);
      expect(bad1.isOk, isFalse);
      expect(bad1, isA<BoundaryErr<TimeoutFailure>>());
      expect(
        (bad1 as BoundaryErr<TimeoutFailure>).violations.any(
          (FieldViolation v) =>
              v.path == '/traceId' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad1.getOrThrow(), throwsStateError);
      final omittedNullable_1Wire = Map<String, Object?>.of(validWire);
      omittedNullable_1Wire.remove('traceId');
      final omittedNullable_1 = TimeoutFailure.fromWire(omittedNullable_1Wire);
      expect(omittedNullable_1.isOk, isTrue);
      expect(omittedNullable_1.valueOrNull?.traceId, isNull);
      final nullNullable_1Wire = Map<String, Object?>.of(validWire);
      nullNullable_1Wire['traceId'] = null;
      final nullNullable_1 = TimeoutFailure.fromWire(nullNullable_1Wire);
      expect(nullNullable_1.isOk, isTrue);
      expect(nullNullable_1.valueOrNull?.traceId, isNull);
      final bad2Wire = Map<String, Object?>.of(validWire);
      bad2Wire['isRetryable'] = Object();
      final bad2 = TimeoutFailure.fromWire(bad2Wire);
      expect(bad2.isOk, isFalse);
      expect(bad2, isA<BoundaryErr<TimeoutFailure>>());
      expect(
        (bad2 as BoundaryErr<TimeoutFailure>).violations.any(
          (FieldViolation v) =>
              v.path == '/isRetryable' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad2.getOrThrow(), throwsStateError);
      final bad3Wire = Map<String, Object?>.of(validWire);
      bad3Wire['code'] = Object();
      final bad3 = TimeoutFailure.fromWire(bad3Wire);
      expect(bad3.isOk, isFalse);
      expect(bad3, isA<BoundaryErr<TimeoutFailure>>());
      expect(
        (bad3 as BoundaryErr<TimeoutFailure>).violations.any(
          (FieldViolation v) =>
              v.path == '/code' && v.expected.isNotEmpty && v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad3.getOrThrow(), throwsStateError);
      final omittedNullable_3Wire = Map<String, Object?>.of(validWire);
      omittedNullable_3Wire.remove('code');
      final omittedNullable_3 = TimeoutFailure.fromWire(omittedNullable_3Wire);
      expect(omittedNullable_3.isOk, isTrue);
      expect(omittedNullable_3.valueOrNull?.code, isNull);
      final nullNullable_3Wire = Map<String, Object?>.of(validWire);
      nullNullable_3Wire['code'] = null;
      final nullNullable_3 = TimeoutFailure.fromWire(nullNullable_3Wire);
      expect(nullNullable_3.isOk, isTrue);
      expect(nullNullable_3.valueOrNull?.code, isNull);
    });
  });
  group('BoundaryViolationFailure generated contract', () {
    test('resolves every declared JSON pointer', () {
      final lensMessage = BoundaryViolationFailure.resolvePath('/message');
      expect(lensMessage, isNotNull);
      expect(lensMessage!.path, equals('/message'));
      final lensTraceId = BoundaryViolationFailure.resolvePath('/traceId');
      expect(lensTraceId, isNotNull);
      expect(lensTraceId!.path, equals('/traceId'));
      final lensIsRetryable = BoundaryViolationFailure.resolvePath(
        '/isRetryable',
      );
      expect(lensIsRetryable, isNotNull);
      expect(lensIsRetryable!.path, equals('/isRetryable'));
      final lensCode = BoundaryViolationFailure.resolvePath('/code');
      expect(lensCode, isNotNull);
      expect(lensCode!.path, equals('/code'));
      final lensViolations = BoundaryViolationFailure.resolvePath(
        '/violations',
      );
      expect(lensViolations, isNotNull);
      expect(lensViolations!.path, equals('/violations'));
    });
    test('rejects a wire missing a required field', () {
      final emptyWire = <String, Object?>{};
      final emptyResultWire = Map<String, Object?>.of(emptyWire);
      final emptyResult = BoundaryViolationFailure.fromWire(emptyResultWire);
      expect(emptyResult.isOk, isFalse);
      expect(emptyResult, isA<BoundaryErr<BoundaryViolationFailure>>());
      expect(
        (emptyResult as BoundaryErr<BoundaryViolationFailure>).violations.any(
          (FieldViolation v) =>
              v.path == '/message' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => emptyResult.getOrThrow(), throwsStateError);
    });
  });
  group('CancelledFailure generated contract', () {
    test('round-trips, compares structurally, and renders every field', () {
      final baseline = CancelledFailure.fromTrusted(
        message: 'message-alpha-0',
        isRetryable: true,
      );
      final clone = CancelledFailure.fromTrusted(
        message: 'message-alpha-0',
        isRetryable: true,
      );
      expect(baseline, equals(clone));
      expect(clone, equals(baseline));
      expect(baseline.hashCode, equals(clone.hashCode));
      expect(baseline, isNot(equals(Object())));
      expect(baseline.copyWith(), equals(baseline));
      final wire = baseline.toWire();
      final decoded = CancelledFailure.fromWire(Map<String, Object?>.of(wire));
      expect(decoded.isOk, isTrue);
      expect(decoded.valueOrNull, equals(baseline));
      expect(decoded.getOrThrow().hashCode, equals(baseline.hashCode));
      final trusted = CancelledFailure.fromTrusted(
        message: 'message-alpha-0',
        isRetryable: true,
      );
      expect(trusted, isA<CancelledFailure>());
      final rendered = baseline.toString();
      expect(rendered, contains('CancelledFailure'));
      expect(rendered, contains('message'));
      expect(rendered, contains('traceId'));
      expect(rendered, contains('isRetryable'));
      expect(rendered, contains('code'));
    });
    test('resolves every declared JSON pointer', () {
      final lensMessage = CancelledFailure.resolvePath('/message');
      expect(lensMessage, isNotNull);
      expect(lensMessage!.path, equals('/message'));
      final lensTraceId = CancelledFailure.resolvePath('/traceId');
      expect(lensTraceId, isNotNull);
      expect(lensTraceId!.path, equals('/traceId'));
      final lensIsRetryable = CancelledFailure.resolvePath('/isRetryable');
      expect(lensIsRetryable, isNotNull);
      expect(lensIsRetryable!.path, equals('/isRetryable'));
      final lensCode = CancelledFailure.resolvePath('/code');
      expect(lensCode, isNotNull);
      expect(lensCode!.path, equals('/code'));
    });
    test('isolates every field in ==, hashCode and copyWith', () {
      final baseline = CancelledFailure.fromTrusted(
        message: 'message-alpha-0',
        isRetryable: true,
      );
      final updated0 = baseline.copyWith(message: 'message-beta-1');
      expect(updated0.message, equals('message-beta-1'));
      expect(updated0, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated0)));
      expect(updated0 != baseline, isTrue);
      expect(baseline != updated0, isTrue);
      expect(updated0.hashCode, isNot(equals(baseline.hashCode)));
      final updated1 = baseline.copyWith(traceId: 'traceId-beta-2');
      expect(updated1.traceId, equals('traceId-beta-2'));
      expect(updated1, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated1)));
      expect(updated1 != baseline, isTrue);
      expect(baseline != updated1, isTrue);
      expect(updated1.hashCode, isNot(equals(baseline.hashCode)));
      final cleared1 = updated1.copyWith(traceId: null);
      expect(cleared1.traceId, isNull);
      expect(cleared1 != updated1, isTrue);
      expect(cleared1, isNot(equals(updated1)));
      final updated2 = baseline.copyWith(isRetryable: false);
      expect(updated2.isRetryable, equals(false));
      expect(updated2, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated2)));
      expect(updated2 != baseline, isTrue);
      expect(baseline != updated2, isTrue);
      expect(updated2.hashCode, isNot(equals(baseline.hashCode)));
      final updated3 = baseline.copyWith(code: 'code-beta-4');
      expect(updated3.code, equals('code-beta-4'));
      expect(updated3, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated3)));
      expect(updated3 != baseline, isTrue);
      expect(baseline != updated3, isTrue);
      expect(updated3.hashCode, isNot(equals(baseline.hashCode)));
      final cleared3 = updated3.copyWith(code: null);
      expect(cleared3.code, isNull);
      expect(cleared3 != updated3, isTrue);
      expect(cleared3, isNot(equals(updated3)));
    });
    test('names the offending pointer on a bad wire field', () {
      final baseline = CancelledFailure.fromTrusted(
        message: 'message-alpha-0',
        isRetryable: true,
      );
      final validWire = baseline.toWire();
      final bad0Wire = Map<String, Object?>.of(validWire);
      bad0Wire['message'] = Object();
      final bad0 = CancelledFailure.fromWire(bad0Wire);
      expect(bad0.isOk, isFalse);
      expect(bad0, isA<BoundaryErr<CancelledFailure>>());
      expect(
        (bad0 as BoundaryErr<CancelledFailure>).violations.any(
          (FieldViolation v) =>
              v.path == '/message' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad0.getOrThrow(), throwsStateError);
      final bad1Wire = Map<String, Object?>.of(validWire);
      bad1Wire['traceId'] = Object();
      final bad1 = CancelledFailure.fromWire(bad1Wire);
      expect(bad1.isOk, isFalse);
      expect(bad1, isA<BoundaryErr<CancelledFailure>>());
      expect(
        (bad1 as BoundaryErr<CancelledFailure>).violations.any(
          (FieldViolation v) =>
              v.path == '/traceId' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad1.getOrThrow(), throwsStateError);
      final omittedNullable_1Wire = Map<String, Object?>.of(validWire);
      omittedNullable_1Wire.remove('traceId');
      final omittedNullable_1 = CancelledFailure.fromWire(
        omittedNullable_1Wire,
      );
      expect(omittedNullable_1.isOk, isTrue);
      expect(omittedNullable_1.valueOrNull?.traceId, isNull);
      final nullNullable_1Wire = Map<String, Object?>.of(validWire);
      nullNullable_1Wire['traceId'] = null;
      final nullNullable_1 = CancelledFailure.fromWire(nullNullable_1Wire);
      expect(nullNullable_1.isOk, isTrue);
      expect(nullNullable_1.valueOrNull?.traceId, isNull);
      final bad2Wire = Map<String, Object?>.of(validWire);
      bad2Wire['isRetryable'] = Object();
      final bad2 = CancelledFailure.fromWire(bad2Wire);
      expect(bad2.isOk, isFalse);
      expect(bad2, isA<BoundaryErr<CancelledFailure>>());
      expect(
        (bad2 as BoundaryErr<CancelledFailure>).violations.any(
          (FieldViolation v) =>
              v.path == '/isRetryable' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad2.getOrThrow(), throwsStateError);
      final bad3Wire = Map<String, Object?>.of(validWire);
      bad3Wire['code'] = Object();
      final bad3 = CancelledFailure.fromWire(bad3Wire);
      expect(bad3.isOk, isFalse);
      expect(bad3, isA<BoundaryErr<CancelledFailure>>());
      expect(
        (bad3 as BoundaryErr<CancelledFailure>).violations.any(
          (FieldViolation v) =>
              v.path == '/code' && v.expected.isNotEmpty && v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad3.getOrThrow(), throwsStateError);
      final omittedNullable_3Wire = Map<String, Object?>.of(validWire);
      omittedNullable_3Wire.remove('code');
      final omittedNullable_3 = CancelledFailure.fromWire(
        omittedNullable_3Wire,
      );
      expect(omittedNullable_3.isOk, isTrue);
      expect(omittedNullable_3.valueOrNull?.code, isNull);
      final nullNullable_3Wire = Map<String, Object?>.of(validWire);
      nullNullable_3Wire['code'] = null;
      final nullNullable_3 = CancelledFailure.fromWire(nullNullable_3Wire);
      expect(nullNullable_3.isOk, isTrue);
      expect(nullNullable_3.valueOrNull?.code, isNull);
    });
  });
  group('InterruptedFailure generated contract', () {
    test('round-trips, compares structurally, and renders every field', () {
      final baseline = InterruptedFailure.fromTrusted(
        message: 'message-alpha-0',
        isRetryable: true,
      );
      final clone = InterruptedFailure.fromTrusted(
        message: 'message-alpha-0',
        isRetryable: true,
      );
      expect(baseline, equals(clone));
      expect(clone, equals(baseline));
      expect(baseline.hashCode, equals(clone.hashCode));
      expect(baseline, isNot(equals(Object())));
      expect(baseline.copyWith(), equals(baseline));
      final wire = baseline.toWire();
      final decoded = InterruptedFailure.fromWire(
        Map<String, Object?>.of(wire),
      );
      expect(decoded.isOk, isTrue);
      expect(decoded.valueOrNull, equals(baseline));
      expect(decoded.getOrThrow().hashCode, equals(baseline.hashCode));
      final trusted = InterruptedFailure.fromTrusted(
        message: 'message-alpha-0',
        isRetryable: true,
      );
      expect(trusted, isA<InterruptedFailure>());
      final rendered = baseline.toString();
      expect(rendered, contains('InterruptedFailure'));
      expect(rendered, contains('message'));
      expect(rendered, contains('traceId'));
      expect(rendered, contains('isRetryable'));
      expect(rendered, contains('code'));
      expect(rendered, contains('requestId'));
      expect(rendered, contains('partialOutput'));
    });
    test('resolves every declared JSON pointer', () {
      final lensMessage = InterruptedFailure.resolvePath('/message');
      expect(lensMessage, isNotNull);
      expect(lensMessage!.path, equals('/message'));
      final lensTraceId = InterruptedFailure.resolvePath('/traceId');
      expect(lensTraceId, isNotNull);
      expect(lensTraceId!.path, equals('/traceId'));
      final lensIsRetryable = InterruptedFailure.resolvePath('/isRetryable');
      expect(lensIsRetryable, isNotNull);
      expect(lensIsRetryable!.path, equals('/isRetryable'));
      final lensCode = InterruptedFailure.resolvePath('/code');
      expect(lensCode, isNotNull);
      expect(lensCode!.path, equals('/code'));
      final lensRequestId = InterruptedFailure.resolvePath('/requestId');
      expect(lensRequestId, isNotNull);
      expect(lensRequestId!.path, equals('/requestId'));
      final lensPartialOutput = InterruptedFailure.resolvePath(
        '/partialOutput',
      );
      expect(lensPartialOutput, isNotNull);
      expect(lensPartialOutput!.path, equals('/partialOutput'));
    });
    test('isolates every field in ==, hashCode and copyWith', () {
      final baseline = InterruptedFailure.fromTrusted(
        message: 'message-alpha-0',
        isRetryable: true,
      );
      final updated0 = baseline.copyWith(message: 'message-beta-1');
      expect(updated0.message, equals('message-beta-1'));
      expect(updated0, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated0)));
      expect(updated0 != baseline, isTrue);
      expect(baseline != updated0, isTrue);
      expect(updated0.hashCode, isNot(equals(baseline.hashCode)));
      final updated1 = baseline.copyWith(traceId: 'traceId-beta-2');
      expect(updated1.traceId, equals('traceId-beta-2'));
      expect(updated1, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated1)));
      expect(updated1 != baseline, isTrue);
      expect(baseline != updated1, isTrue);
      expect(updated1.hashCode, isNot(equals(baseline.hashCode)));
      final cleared1 = updated1.copyWith(traceId: null);
      expect(cleared1.traceId, isNull);
      expect(cleared1 != updated1, isTrue);
      expect(cleared1, isNot(equals(updated1)));
      final updated2 = baseline.copyWith(isRetryable: false);
      expect(updated2.isRetryable, equals(false));
      expect(updated2, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated2)));
      expect(updated2 != baseline, isTrue);
      expect(baseline != updated2, isTrue);
      expect(updated2.hashCode, isNot(equals(baseline.hashCode)));
      final updated3 = baseline.copyWith(code: 'code-beta-4');
      expect(updated3.code, equals('code-beta-4'));
      expect(updated3, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated3)));
      expect(updated3 != baseline, isTrue);
      expect(baseline != updated3, isTrue);
      expect(updated3.hashCode, isNot(equals(baseline.hashCode)));
      final cleared3 = updated3.copyWith(code: null);
      expect(cleared3.code, isNull);
      expect(cleared3 != updated3, isTrue);
      expect(cleared3, isNot(equals(updated3)));
      final updated4 = baseline.copyWith(requestId: 'requestId-beta-5');
      expect(updated4.requestId, equals('requestId-beta-5'));
      expect(updated4, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated4)));
      expect(updated4 != baseline, isTrue);
      expect(baseline != updated4, isTrue);
      expect(updated4.hashCode, isNot(equals(baseline.hashCode)));
      final cleared4 = updated4.copyWith(requestId: null);
      expect(cleared4.requestId, isNull);
      expect(cleared4 != updated4, isTrue);
      expect(cleared4, isNot(equals(updated4)));
      final updated5 = baseline.copyWith(
        partialOutput: <String, Object?>{
          'partialOutputKey-alpha-6': 'partialOutputValue-beta-8',
        },
      );
      expect(
        updated5.partialOutput,
        equals(<String, Object?>{
          'partialOutputKey-alpha-6': 'partialOutputValue-beta-8',
        }),
      );
      expect(updated5, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated5)));
      expect(updated5 != baseline, isTrue);
      expect(baseline != updated5, isTrue);
      expect(updated5.hashCode, isNot(equals(baseline.hashCode)));
      final cleared5 = updated5.copyWith(partialOutput: null);
      expect(cleared5.partialOutput, isNull);
      expect(cleared5 != updated5, isTrue);
      expect(cleared5, isNot(equals(updated5)));
    });
    test('names the offending pointer on a bad wire field', () {
      final baseline = InterruptedFailure.fromTrusted(
        message: 'message-alpha-0',
        isRetryable: true,
      );
      final validWire = baseline.toWire();
      final bad0Wire = Map<String, Object?>.of(validWire);
      bad0Wire['message'] = Object();
      final bad0 = InterruptedFailure.fromWire(bad0Wire);
      expect(bad0.isOk, isFalse);
      expect(bad0, isA<BoundaryErr<InterruptedFailure>>());
      expect(
        (bad0 as BoundaryErr<InterruptedFailure>).violations.any(
          (FieldViolation v) =>
              v.path == '/message' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad0.getOrThrow(), throwsStateError);
      final bad1Wire = Map<String, Object?>.of(validWire);
      bad1Wire['traceId'] = Object();
      final bad1 = InterruptedFailure.fromWire(bad1Wire);
      expect(bad1.isOk, isFalse);
      expect(bad1, isA<BoundaryErr<InterruptedFailure>>());
      expect(
        (bad1 as BoundaryErr<InterruptedFailure>).violations.any(
          (FieldViolation v) =>
              v.path == '/traceId' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad1.getOrThrow(), throwsStateError);
      final omittedNullable_1Wire = Map<String, Object?>.of(validWire);
      omittedNullable_1Wire.remove('traceId');
      final omittedNullable_1 = InterruptedFailure.fromWire(
        omittedNullable_1Wire,
      );
      expect(omittedNullable_1.isOk, isTrue);
      expect(omittedNullable_1.valueOrNull?.traceId, isNull);
      final nullNullable_1Wire = Map<String, Object?>.of(validWire);
      nullNullable_1Wire['traceId'] = null;
      final nullNullable_1 = InterruptedFailure.fromWire(nullNullable_1Wire);
      expect(nullNullable_1.isOk, isTrue);
      expect(nullNullable_1.valueOrNull?.traceId, isNull);
      final bad2Wire = Map<String, Object?>.of(validWire);
      bad2Wire['isRetryable'] = Object();
      final bad2 = InterruptedFailure.fromWire(bad2Wire);
      expect(bad2.isOk, isFalse);
      expect(bad2, isA<BoundaryErr<InterruptedFailure>>());
      expect(
        (bad2 as BoundaryErr<InterruptedFailure>).violations.any(
          (FieldViolation v) =>
              v.path == '/isRetryable' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad2.getOrThrow(), throwsStateError);
      final bad3Wire = Map<String, Object?>.of(validWire);
      bad3Wire['code'] = Object();
      final bad3 = InterruptedFailure.fromWire(bad3Wire);
      expect(bad3.isOk, isFalse);
      expect(bad3, isA<BoundaryErr<InterruptedFailure>>());
      expect(
        (bad3 as BoundaryErr<InterruptedFailure>).violations.any(
          (FieldViolation v) =>
              v.path == '/code' && v.expected.isNotEmpty && v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad3.getOrThrow(), throwsStateError);
      final omittedNullable_3Wire = Map<String, Object?>.of(validWire);
      omittedNullable_3Wire.remove('code');
      final omittedNullable_3 = InterruptedFailure.fromWire(
        omittedNullable_3Wire,
      );
      expect(omittedNullable_3.isOk, isTrue);
      expect(omittedNullable_3.valueOrNull?.code, isNull);
      final nullNullable_3Wire = Map<String, Object?>.of(validWire);
      nullNullable_3Wire['code'] = null;
      final nullNullable_3 = InterruptedFailure.fromWire(nullNullable_3Wire);
      expect(nullNullable_3.isOk, isTrue);
      expect(nullNullable_3.valueOrNull?.code, isNull);
      final bad4Wire = Map<String, Object?>.of(validWire);
      bad4Wire['requestId'] = Object();
      final bad4 = InterruptedFailure.fromWire(bad4Wire);
      expect(bad4.isOk, isFalse);
      expect(bad4, isA<BoundaryErr<InterruptedFailure>>());
      expect(
        (bad4 as BoundaryErr<InterruptedFailure>).violations.any(
          (FieldViolation v) =>
              v.path == '/requestId' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad4.getOrThrow(), throwsStateError);
      final omittedNullable_4Wire = Map<String, Object?>.of(validWire);
      omittedNullable_4Wire.remove('requestId');
      final omittedNullable_4 = InterruptedFailure.fromWire(
        omittedNullable_4Wire,
      );
      expect(omittedNullable_4.isOk, isTrue);
      expect(omittedNullable_4.valueOrNull?.requestId, isNull);
      final nullNullable_4Wire = Map<String, Object?>.of(validWire);
      nullNullable_4Wire['requestId'] = null;
      final nullNullable_4 = InterruptedFailure.fromWire(nullNullable_4Wire);
      expect(nullNullable_4.isOk, isTrue);
      expect(nullNullable_4.valueOrNull?.requestId, isNull);
      final bad5Wire = Map<String, Object?>.of(validWire);
      bad5Wire['partialOutput'] = Object();
      final bad5 = InterruptedFailure.fromWire(bad5Wire);
      expect(bad5.isOk, isFalse);
      expect(bad5, isA<BoundaryErr<InterruptedFailure>>());
      expect(
        (bad5 as BoundaryErr<InterruptedFailure>).violations.any(
          (FieldViolation v) =>
              v.path == '/partialOutput' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad5.getOrThrow(), throwsStateError);
      final omittedNullable_5Wire = Map<String, Object?>.of(validWire);
      omittedNullable_5Wire.remove('partialOutput');
      final omittedNullable_5 = InterruptedFailure.fromWire(
        omittedNullable_5Wire,
      );
      expect(omittedNullable_5.isOk, isTrue);
      expect(omittedNullable_5.valueOrNull?.partialOutput, isNull);
      final nullNullable_5Wire = Map<String, Object?>.of(validWire);
      nullNullable_5Wire['partialOutput'] = null;
      final nullNullable_5 = InterruptedFailure.fromWire(nullNullable_5Wire);
      expect(nullNullable_5.isOk, isTrue);
      expect(nullNullable_5.valueOrNull?.partialOutput, isNull);
    });
  });
  group('CompositeAbortFailure generated contract', () {
    test('round-trips, compares structurally, and renders every field', () {
      final baseline = CompositeAbortFailure.fromTrusted(
        message: 'message-alpha-0',
        isRetryable: true,
        failures: <AppFailure>[
          NetworkFailure.fromTrusted(
            message: 'message-alpha-6',
            isRetryable: true,
          ),
        ],
        attemptedCompensations: 105,
      );
      final clone = CompositeAbortFailure.fromTrusted(
        message: 'message-alpha-0',
        isRetryable: true,
        failures: <AppFailure>[
          NetworkFailure.fromTrusted(
            message: 'message-alpha-6',
            isRetryable: true,
          ),
        ],
        attemptedCompensations: 105,
      );
      expect(baseline, equals(clone));
      expect(clone, equals(baseline));
      expect(baseline.hashCode, equals(clone.hashCode));
      expect(baseline, isNot(equals(Object())));
      expect(baseline.copyWith(), equals(baseline));
      final wire = baseline.toWire();
      final decoded = CompositeAbortFailure.fromWire(
        Map<String, Object?>.of(wire),
      );
      expect(decoded.isOk, isTrue);
      expect(decoded.valueOrNull, equals(baseline));
      expect(decoded.getOrThrow().hashCode, equals(baseline.hashCode));
      final trusted = CompositeAbortFailure.fromTrusted(
        message: 'message-alpha-0',
        isRetryable: true,
        failures: <AppFailure>[
          NetworkFailure.fromTrusted(
            message: 'message-alpha-2',
            isRetryable: true,
          ),
        ],
        attemptedCompensations: 100,
      );
      expect(trusted, isA<CompositeAbortFailure>());
      final rendered = baseline.toString();
      expect(rendered, contains('CompositeAbortFailure'));
      expect(rendered, contains('message'));
      expect(rendered, contains('traceId'));
      expect(rendered, contains('isRetryable'));
      expect(rendered, contains('code'));
      expect(rendered, contains('failures'));
      expect(rendered, contains('attemptedCompensations'));
    });
    test('resolves every declared JSON pointer', () {
      final lensMessage = CompositeAbortFailure.resolvePath('/message');
      expect(lensMessage, isNotNull);
      expect(lensMessage!.path, equals('/message'));
      final lensTraceId = CompositeAbortFailure.resolvePath('/traceId');
      expect(lensTraceId, isNotNull);
      expect(lensTraceId!.path, equals('/traceId'));
      final lensIsRetryable = CompositeAbortFailure.resolvePath('/isRetryable');
      expect(lensIsRetryable, isNotNull);
      expect(lensIsRetryable!.path, equals('/isRetryable'));
      final lensCode = CompositeAbortFailure.resolvePath('/code');
      expect(lensCode, isNotNull);
      expect(lensCode!.path, equals('/code'));
      final lensFailures = CompositeAbortFailure.resolvePath('/failures');
      expect(lensFailures, isNotNull);
      expect(lensFailures!.path, equals('/failures'));
      final lensAttemptedCompensations = CompositeAbortFailure.resolvePath(
        '/attemptedCompensations',
      );
      expect(lensAttemptedCompensations, isNotNull);
      expect(
        lensAttemptedCompensations!.path,
        equals('/attemptedCompensations'),
      );
    });
    test('isolates every field in ==, hashCode and copyWith', () {
      final baseline = CompositeAbortFailure.fromTrusted(
        message: 'message-alpha-0',
        isRetryable: true,
        failures: <AppFailure>[
          NetworkFailure.fromTrusted(
            message: 'message-alpha-6',
            isRetryable: true,
          ),
        ],
        attemptedCompensations: 105,
      );
      final updated0 = baseline.copyWith(message: 'message-beta-1');
      expect(updated0.message, equals('message-beta-1'));
      expect(updated0, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated0)));
      expect(updated0 != baseline, isTrue);
      expect(baseline != updated0, isTrue);
      expect(updated0.hashCode, isNot(equals(baseline.hashCode)));
      final updated1 = baseline.copyWith(traceId: 'traceId-beta-2');
      expect(updated1.traceId, equals('traceId-beta-2'));
      expect(updated1, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated1)));
      expect(updated1 != baseline, isTrue);
      expect(baseline != updated1, isTrue);
      expect(updated1.hashCode, isNot(equals(baseline.hashCode)));
      final cleared1 = updated1.copyWith(traceId: null);
      expect(cleared1.traceId, isNull);
      expect(cleared1 != updated1, isTrue);
      expect(cleared1, isNot(equals(updated1)));
      final updated2 = baseline.copyWith(isRetryable: false);
      expect(updated2.isRetryable, equals(false));
      expect(updated2, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated2)));
      expect(updated2 != baseline, isTrue);
      expect(baseline != updated2, isTrue);
      expect(updated2.hashCode, isNot(equals(baseline.hashCode)));
      final updated3 = baseline.copyWith(code: 'code-beta-4');
      expect(updated3.code, equals('code-beta-4'));
      expect(updated3, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated3)));
      expect(updated3 != baseline, isTrue);
      expect(baseline != updated3, isTrue);
      expect(updated3.hashCode, isNot(equals(baseline.hashCode)));
      final cleared3 = updated3.copyWith(code: null);
      expect(cleared3.code, isNull);
      expect(cleared3 != updated3, isTrue);
      expect(cleared3, isNot(equals(updated3)));
      final updated4 = baseline.copyWith(
        failures: <AppFailure>[
          NetworkFailure.fromTrusted(
            message: 'message-alpha-6',
            isRetryable: true,
          ),
          NetworkFailure.fromTrusted(
            message: 'message-beta-9',
            isRetryable: false,
          ),
        ],
      );
      expect(
        updated4.failures,
        equals(<AppFailure>[
          NetworkFailure.fromTrusted(
            message: 'message-alpha-6',
            isRetryable: true,
          ),
          NetworkFailure.fromTrusted(
            message: 'message-beta-9',
            isRetryable: false,
          ),
        ]),
      );
      expect(updated4, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated4)));
      expect(updated4 != baseline, isTrue);
      expect(baseline != updated4, isTrue);
      expect(updated4.hashCode, isNot(equals(baseline.hashCode)));
      final updated5 = baseline.copyWith(attemptedCompensations: 205);
      expect(updated5.attemptedCompensations, equals(205));
      expect(updated5, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated5)));
      expect(updated5 != baseline, isTrue);
      expect(baseline != updated5, isTrue);
      expect(updated5.hashCode, isNot(equals(baseline.hashCode)));
    });
    test('names the offending pointer on a bad wire field', () {
      final baseline = CompositeAbortFailure.fromTrusted(
        message: 'message-alpha-0',
        isRetryable: true,
        failures: <AppFailure>[
          NetworkFailure.fromTrusted(
            message: 'message-alpha-6',
            isRetryable: true,
          ),
        ],
        attemptedCompensations: 105,
      );
      final validWire = baseline.toWire();
      final bad0Wire = Map<String, Object?>.of(validWire);
      bad0Wire['message'] = Object();
      final bad0 = CompositeAbortFailure.fromWire(bad0Wire);
      expect(bad0.isOk, isFalse);
      expect(bad0, isA<BoundaryErr<CompositeAbortFailure>>());
      expect(
        (bad0 as BoundaryErr<CompositeAbortFailure>).violations.any(
          (FieldViolation v) =>
              v.path == '/message' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad0.getOrThrow(), throwsStateError);
      final bad1Wire = Map<String, Object?>.of(validWire);
      bad1Wire['traceId'] = Object();
      final bad1 = CompositeAbortFailure.fromWire(bad1Wire);
      expect(bad1.isOk, isFalse);
      expect(bad1, isA<BoundaryErr<CompositeAbortFailure>>());
      expect(
        (bad1 as BoundaryErr<CompositeAbortFailure>).violations.any(
          (FieldViolation v) =>
              v.path == '/traceId' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad1.getOrThrow(), throwsStateError);
      final omittedNullable_1Wire = Map<String, Object?>.of(validWire);
      omittedNullable_1Wire.remove('traceId');
      final omittedNullable_1 = CompositeAbortFailure.fromWire(
        omittedNullable_1Wire,
      );
      expect(omittedNullable_1.isOk, isTrue);
      expect(omittedNullable_1.valueOrNull?.traceId, isNull);
      final nullNullable_1Wire = Map<String, Object?>.of(validWire);
      nullNullable_1Wire['traceId'] = null;
      final nullNullable_1 = CompositeAbortFailure.fromWire(nullNullable_1Wire);
      expect(nullNullable_1.isOk, isTrue);
      expect(nullNullable_1.valueOrNull?.traceId, isNull);
      final bad2Wire = Map<String, Object?>.of(validWire);
      bad2Wire['isRetryable'] = Object();
      final bad2 = CompositeAbortFailure.fromWire(bad2Wire);
      expect(bad2.isOk, isFalse);
      expect(bad2, isA<BoundaryErr<CompositeAbortFailure>>());
      expect(
        (bad2 as BoundaryErr<CompositeAbortFailure>).violations.any(
          (FieldViolation v) =>
              v.path == '/isRetryable' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad2.getOrThrow(), throwsStateError);
      final bad3Wire = Map<String, Object?>.of(validWire);
      bad3Wire['code'] = Object();
      final bad3 = CompositeAbortFailure.fromWire(bad3Wire);
      expect(bad3.isOk, isFalse);
      expect(bad3, isA<BoundaryErr<CompositeAbortFailure>>());
      expect(
        (bad3 as BoundaryErr<CompositeAbortFailure>).violations.any(
          (FieldViolation v) =>
              v.path == '/code' && v.expected.isNotEmpty && v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad3.getOrThrow(), throwsStateError);
      final omittedNullable_3Wire = Map<String, Object?>.of(validWire);
      omittedNullable_3Wire.remove('code');
      final omittedNullable_3 = CompositeAbortFailure.fromWire(
        omittedNullable_3Wire,
      );
      expect(omittedNullable_3.isOk, isTrue);
      expect(omittedNullable_3.valueOrNull?.code, isNull);
      final nullNullable_3Wire = Map<String, Object?>.of(validWire);
      nullNullable_3Wire['code'] = null;
      final nullNullable_3 = CompositeAbortFailure.fromWire(nullNullable_3Wire);
      expect(nullNullable_3.isOk, isTrue);
      expect(nullNullable_3.valueOrNull?.code, isNull);
      final bad4Wire = Map<String, Object?>.of(validWire);
      bad4Wire['failures'] = Object();
      final bad4 = CompositeAbortFailure.fromWire(bad4Wire);
      expect(bad4.isOk, isFalse);
      expect(bad4, isA<BoundaryErr<CompositeAbortFailure>>());
      expect(
        (bad4 as BoundaryErr<CompositeAbortFailure>).violations.any(
          (FieldViolation v) =>
              v.path == '/failures' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad4.getOrThrow(), throwsStateError);
      final bad5Wire = Map<String, Object?>.of(validWire);
      bad5Wire['attemptedCompensations'] = Object();
      final bad5 = CompositeAbortFailure.fromWire(bad5Wire);
      expect(bad5.isOk, isFalse);
      expect(bad5, isA<BoundaryErr<CompositeAbortFailure>>());
      expect(
        (bad5 as BoundaryErr<CompositeAbortFailure>).violations.any(
          (FieldViolation v) =>
              v.path == '/attemptedCompensations' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad5.getOrThrow(), throwsStateError);
    });
  });
  group('ConflictFailure generated contract', () {
    test('round-trips, compares structurally, and renders every field', () {
      final baseline = ConflictFailure.fromTrusted(
        message: 'message-alpha-0',
        isRetryable: true,
      );
      final clone = ConflictFailure.fromTrusted(
        message: 'message-alpha-0',
        isRetryable: true,
      );
      expect(baseline, equals(clone));
      expect(clone, equals(baseline));
      expect(baseline.hashCode, equals(clone.hashCode));
      expect(baseline, isNot(equals(Object())));
      expect(baseline.copyWith(), equals(baseline));
      final wire = baseline.toWire();
      final decoded = ConflictFailure.fromWire(Map<String, Object?>.of(wire));
      expect(decoded.isOk, isTrue);
      expect(decoded.valueOrNull, equals(baseline));
      expect(decoded.getOrThrow().hashCode, equals(baseline.hashCode));
      final trusted = ConflictFailure.fromTrusted(
        message: 'message-alpha-0',
        isRetryable: true,
      );
      expect(trusted, isA<ConflictFailure>());
      final rendered = baseline.toString();
      expect(rendered, contains('ConflictFailure'));
      expect(rendered, contains('message'));
      expect(rendered, contains('traceId'));
      expect(rendered, contains('isRetryable'));
      expect(rendered, contains('code'));
    });
    test('resolves every declared JSON pointer', () {
      final lensMessage = ConflictFailure.resolvePath('/message');
      expect(lensMessage, isNotNull);
      expect(lensMessage!.path, equals('/message'));
      final lensTraceId = ConflictFailure.resolvePath('/traceId');
      expect(lensTraceId, isNotNull);
      expect(lensTraceId!.path, equals('/traceId'));
      final lensIsRetryable = ConflictFailure.resolvePath('/isRetryable');
      expect(lensIsRetryable, isNotNull);
      expect(lensIsRetryable!.path, equals('/isRetryable'));
      final lensCode = ConflictFailure.resolvePath('/code');
      expect(lensCode, isNotNull);
      expect(lensCode!.path, equals('/code'));
    });
    test('isolates every field in ==, hashCode and copyWith', () {
      final baseline = ConflictFailure.fromTrusted(
        message: 'message-alpha-0',
        isRetryable: true,
      );
      final updated0 = baseline.copyWith(message: 'message-beta-1');
      expect(updated0.message, equals('message-beta-1'));
      expect(updated0, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated0)));
      expect(updated0 != baseline, isTrue);
      expect(baseline != updated0, isTrue);
      expect(updated0.hashCode, isNot(equals(baseline.hashCode)));
      final updated1 = baseline.copyWith(traceId: 'traceId-beta-2');
      expect(updated1.traceId, equals('traceId-beta-2'));
      expect(updated1, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated1)));
      expect(updated1 != baseline, isTrue);
      expect(baseline != updated1, isTrue);
      expect(updated1.hashCode, isNot(equals(baseline.hashCode)));
      final cleared1 = updated1.copyWith(traceId: null);
      expect(cleared1.traceId, isNull);
      expect(cleared1 != updated1, isTrue);
      expect(cleared1, isNot(equals(updated1)));
      final updated2 = baseline.copyWith(isRetryable: false);
      expect(updated2.isRetryable, equals(false));
      expect(updated2, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated2)));
      expect(updated2 != baseline, isTrue);
      expect(baseline != updated2, isTrue);
      expect(updated2.hashCode, isNot(equals(baseline.hashCode)));
      final updated3 = baseline.copyWith(code: 'code-beta-4');
      expect(updated3.code, equals('code-beta-4'));
      expect(updated3, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated3)));
      expect(updated3 != baseline, isTrue);
      expect(baseline != updated3, isTrue);
      expect(updated3.hashCode, isNot(equals(baseline.hashCode)));
      final cleared3 = updated3.copyWith(code: null);
      expect(cleared3.code, isNull);
      expect(cleared3 != updated3, isTrue);
      expect(cleared3, isNot(equals(updated3)));
    });
    test('names the offending pointer on a bad wire field', () {
      final baseline = ConflictFailure.fromTrusted(
        message: 'message-alpha-0',
        isRetryable: true,
      );
      final validWire = baseline.toWire();
      final bad0Wire = Map<String, Object?>.of(validWire);
      bad0Wire['message'] = Object();
      final bad0 = ConflictFailure.fromWire(bad0Wire);
      expect(bad0.isOk, isFalse);
      expect(bad0, isA<BoundaryErr<ConflictFailure>>());
      expect(
        (bad0 as BoundaryErr<ConflictFailure>).violations.any(
          (FieldViolation v) =>
              v.path == '/message' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad0.getOrThrow(), throwsStateError);
      final bad1Wire = Map<String, Object?>.of(validWire);
      bad1Wire['traceId'] = Object();
      final bad1 = ConflictFailure.fromWire(bad1Wire);
      expect(bad1.isOk, isFalse);
      expect(bad1, isA<BoundaryErr<ConflictFailure>>());
      expect(
        (bad1 as BoundaryErr<ConflictFailure>).violations.any(
          (FieldViolation v) =>
              v.path == '/traceId' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad1.getOrThrow(), throwsStateError);
      final omittedNullable_1Wire = Map<String, Object?>.of(validWire);
      omittedNullable_1Wire.remove('traceId');
      final omittedNullable_1 = ConflictFailure.fromWire(omittedNullable_1Wire);
      expect(omittedNullable_1.isOk, isTrue);
      expect(omittedNullable_1.valueOrNull?.traceId, isNull);
      final nullNullable_1Wire = Map<String, Object?>.of(validWire);
      nullNullable_1Wire['traceId'] = null;
      final nullNullable_1 = ConflictFailure.fromWire(nullNullable_1Wire);
      expect(nullNullable_1.isOk, isTrue);
      expect(nullNullable_1.valueOrNull?.traceId, isNull);
      final bad2Wire = Map<String, Object?>.of(validWire);
      bad2Wire['isRetryable'] = Object();
      final bad2 = ConflictFailure.fromWire(bad2Wire);
      expect(bad2.isOk, isFalse);
      expect(bad2, isA<BoundaryErr<ConflictFailure>>());
      expect(
        (bad2 as BoundaryErr<ConflictFailure>).violations.any(
          (FieldViolation v) =>
              v.path == '/isRetryable' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad2.getOrThrow(), throwsStateError);
      final bad3Wire = Map<String, Object?>.of(validWire);
      bad3Wire['code'] = Object();
      final bad3 = ConflictFailure.fromWire(bad3Wire);
      expect(bad3.isOk, isFalse);
      expect(bad3, isA<BoundaryErr<ConflictFailure>>());
      expect(
        (bad3 as BoundaryErr<ConflictFailure>).violations.any(
          (FieldViolation v) =>
              v.path == '/code' && v.expected.isNotEmpty && v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad3.getOrThrow(), throwsStateError);
      final omittedNullable_3Wire = Map<String, Object?>.of(validWire);
      omittedNullable_3Wire.remove('code');
      final omittedNullable_3 = ConflictFailure.fromWire(omittedNullable_3Wire);
      expect(omittedNullable_3.isOk, isTrue);
      expect(omittedNullable_3.valueOrNull?.code, isNull);
      final nullNullable_3Wire = Map<String, Object?>.of(validWire);
      nullNullable_3Wire['code'] = null;
      final nullNullable_3 = ConflictFailure.fromWire(nullNullable_3Wire);
      expect(nullNullable_3.isOk, isTrue);
      expect(nullNullable_3.valueOrNull?.code, isNull);
    });
  });
  group('NotFoundFailure generated contract', () {
    test('round-trips, compares structurally, and renders every field', () {
      final baseline = NotFoundFailure.fromTrusted(
        message: 'message-alpha-0',
        isRetryable: true,
      );
      final clone = NotFoundFailure.fromTrusted(
        message: 'message-alpha-0',
        isRetryable: true,
      );
      expect(baseline, equals(clone));
      expect(clone, equals(baseline));
      expect(baseline.hashCode, equals(clone.hashCode));
      expect(baseline, isNot(equals(Object())));
      expect(baseline.copyWith(), equals(baseline));
      final wire = baseline.toWire();
      final decoded = NotFoundFailure.fromWire(Map<String, Object?>.of(wire));
      expect(decoded.isOk, isTrue);
      expect(decoded.valueOrNull, equals(baseline));
      expect(decoded.getOrThrow().hashCode, equals(baseline.hashCode));
      final trusted = NotFoundFailure.fromTrusted(
        message: 'message-alpha-0',
        isRetryable: true,
      );
      expect(trusted, isA<NotFoundFailure>());
      final rendered = baseline.toString();
      expect(rendered, contains('NotFoundFailure'));
      expect(rendered, contains('message'));
      expect(rendered, contains('traceId'));
      expect(rendered, contains('isRetryable'));
      expect(rendered, contains('code'));
    });
    test('resolves every declared JSON pointer', () {
      final lensMessage = NotFoundFailure.resolvePath('/message');
      expect(lensMessage, isNotNull);
      expect(lensMessage!.path, equals('/message'));
      final lensTraceId = NotFoundFailure.resolvePath('/traceId');
      expect(lensTraceId, isNotNull);
      expect(lensTraceId!.path, equals('/traceId'));
      final lensIsRetryable = NotFoundFailure.resolvePath('/isRetryable');
      expect(lensIsRetryable, isNotNull);
      expect(lensIsRetryable!.path, equals('/isRetryable'));
      final lensCode = NotFoundFailure.resolvePath('/code');
      expect(lensCode, isNotNull);
      expect(lensCode!.path, equals('/code'));
    });
    test('isolates every field in ==, hashCode and copyWith', () {
      final baseline = NotFoundFailure.fromTrusted(
        message: 'message-alpha-0',
        isRetryable: true,
      );
      final updated0 = baseline.copyWith(message: 'message-beta-1');
      expect(updated0.message, equals('message-beta-1'));
      expect(updated0, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated0)));
      expect(updated0 != baseline, isTrue);
      expect(baseline != updated0, isTrue);
      expect(updated0.hashCode, isNot(equals(baseline.hashCode)));
      final updated1 = baseline.copyWith(traceId: 'traceId-beta-2');
      expect(updated1.traceId, equals('traceId-beta-2'));
      expect(updated1, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated1)));
      expect(updated1 != baseline, isTrue);
      expect(baseline != updated1, isTrue);
      expect(updated1.hashCode, isNot(equals(baseline.hashCode)));
      final cleared1 = updated1.copyWith(traceId: null);
      expect(cleared1.traceId, isNull);
      expect(cleared1 != updated1, isTrue);
      expect(cleared1, isNot(equals(updated1)));
      final updated2 = baseline.copyWith(isRetryable: false);
      expect(updated2.isRetryable, equals(false));
      expect(updated2, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated2)));
      expect(updated2 != baseline, isTrue);
      expect(baseline != updated2, isTrue);
      expect(updated2.hashCode, isNot(equals(baseline.hashCode)));
      final updated3 = baseline.copyWith(code: 'code-beta-4');
      expect(updated3.code, equals('code-beta-4'));
      expect(updated3, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated3)));
      expect(updated3 != baseline, isTrue);
      expect(baseline != updated3, isTrue);
      expect(updated3.hashCode, isNot(equals(baseline.hashCode)));
      final cleared3 = updated3.copyWith(code: null);
      expect(cleared3.code, isNull);
      expect(cleared3 != updated3, isTrue);
      expect(cleared3, isNot(equals(updated3)));
    });
    test('names the offending pointer on a bad wire field', () {
      final baseline = NotFoundFailure.fromTrusted(
        message: 'message-alpha-0',
        isRetryable: true,
      );
      final validWire = baseline.toWire();
      final bad0Wire = Map<String, Object?>.of(validWire);
      bad0Wire['message'] = Object();
      final bad0 = NotFoundFailure.fromWire(bad0Wire);
      expect(bad0.isOk, isFalse);
      expect(bad0, isA<BoundaryErr<NotFoundFailure>>());
      expect(
        (bad0 as BoundaryErr<NotFoundFailure>).violations.any(
          (FieldViolation v) =>
              v.path == '/message' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad0.getOrThrow(), throwsStateError);
      final bad1Wire = Map<String, Object?>.of(validWire);
      bad1Wire['traceId'] = Object();
      final bad1 = NotFoundFailure.fromWire(bad1Wire);
      expect(bad1.isOk, isFalse);
      expect(bad1, isA<BoundaryErr<NotFoundFailure>>());
      expect(
        (bad1 as BoundaryErr<NotFoundFailure>).violations.any(
          (FieldViolation v) =>
              v.path == '/traceId' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad1.getOrThrow(), throwsStateError);
      final omittedNullable_1Wire = Map<String, Object?>.of(validWire);
      omittedNullable_1Wire.remove('traceId');
      final omittedNullable_1 = NotFoundFailure.fromWire(omittedNullable_1Wire);
      expect(omittedNullable_1.isOk, isTrue);
      expect(omittedNullable_1.valueOrNull?.traceId, isNull);
      final nullNullable_1Wire = Map<String, Object?>.of(validWire);
      nullNullable_1Wire['traceId'] = null;
      final nullNullable_1 = NotFoundFailure.fromWire(nullNullable_1Wire);
      expect(nullNullable_1.isOk, isTrue);
      expect(nullNullable_1.valueOrNull?.traceId, isNull);
      final bad2Wire = Map<String, Object?>.of(validWire);
      bad2Wire['isRetryable'] = Object();
      final bad2 = NotFoundFailure.fromWire(bad2Wire);
      expect(bad2.isOk, isFalse);
      expect(bad2, isA<BoundaryErr<NotFoundFailure>>());
      expect(
        (bad2 as BoundaryErr<NotFoundFailure>).violations.any(
          (FieldViolation v) =>
              v.path == '/isRetryable' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad2.getOrThrow(), throwsStateError);
      final bad3Wire = Map<String, Object?>.of(validWire);
      bad3Wire['code'] = Object();
      final bad3 = NotFoundFailure.fromWire(bad3Wire);
      expect(bad3.isOk, isFalse);
      expect(bad3, isA<BoundaryErr<NotFoundFailure>>());
      expect(
        (bad3 as BoundaryErr<NotFoundFailure>).violations.any(
          (FieldViolation v) =>
              v.path == '/code' && v.expected.isNotEmpty && v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad3.getOrThrow(), throwsStateError);
      final omittedNullable_3Wire = Map<String, Object?>.of(validWire);
      omittedNullable_3Wire.remove('code');
      final omittedNullable_3 = NotFoundFailure.fromWire(omittedNullable_3Wire);
      expect(omittedNullable_3.isOk, isTrue);
      expect(omittedNullable_3.valueOrNull?.code, isNull);
      final nullNullable_3Wire = Map<String, Object?>.of(validWire);
      nullNullable_3Wire['code'] = null;
      final nullNullable_3 = NotFoundFailure.fromWire(nullNullable_3Wire);
      expect(nullNullable_3.isOk, isTrue);
      expect(nullNullable_3.valueOrNull?.code, isNull);
    });
  });
  group('PolicyDeniedFailure generated contract', () {
    test('round-trips, compares structurally, and renders every field', () {
      final baseline = PolicyDeniedFailure.fromTrusted(
        message: 'message-alpha-0',
        isRetryable: true,
      );
      final clone = PolicyDeniedFailure.fromTrusted(
        message: 'message-alpha-0',
        isRetryable: true,
      );
      expect(baseline, equals(clone));
      expect(clone, equals(baseline));
      expect(baseline.hashCode, equals(clone.hashCode));
      expect(baseline, isNot(equals(Object())));
      expect(baseline.copyWith(), equals(baseline));
      final wire = baseline.toWire();
      final decoded = PolicyDeniedFailure.fromWire(
        Map<String, Object?>.of(wire),
      );
      expect(decoded.isOk, isTrue);
      expect(decoded.valueOrNull, equals(baseline));
      expect(decoded.getOrThrow().hashCode, equals(baseline.hashCode));
      final trusted = PolicyDeniedFailure.fromTrusted(
        message: 'message-alpha-0',
        isRetryable: true,
      );
      expect(trusted, isA<PolicyDeniedFailure>());
      final rendered = baseline.toString();
      expect(rendered, contains('PolicyDeniedFailure'));
      expect(rendered, contains('message'));
      expect(rendered, contains('traceId'));
      expect(rendered, contains('isRetryable'));
      expect(rendered, contains('code'));
    });
    test('resolves every declared JSON pointer', () {
      final lensMessage = PolicyDeniedFailure.resolvePath('/message');
      expect(lensMessage, isNotNull);
      expect(lensMessage!.path, equals('/message'));
      final lensTraceId = PolicyDeniedFailure.resolvePath('/traceId');
      expect(lensTraceId, isNotNull);
      expect(lensTraceId!.path, equals('/traceId'));
      final lensIsRetryable = PolicyDeniedFailure.resolvePath('/isRetryable');
      expect(lensIsRetryable, isNotNull);
      expect(lensIsRetryable!.path, equals('/isRetryable'));
      final lensCode = PolicyDeniedFailure.resolvePath('/code');
      expect(lensCode, isNotNull);
      expect(lensCode!.path, equals('/code'));
    });
    test('isolates every field in ==, hashCode and copyWith', () {
      final baseline = PolicyDeniedFailure.fromTrusted(
        message: 'message-alpha-0',
        isRetryable: true,
      );
      final updated0 = baseline.copyWith(message: 'message-beta-1');
      expect(updated0.message, equals('message-beta-1'));
      expect(updated0, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated0)));
      expect(updated0 != baseline, isTrue);
      expect(baseline != updated0, isTrue);
      expect(updated0.hashCode, isNot(equals(baseline.hashCode)));
      final updated1 = baseline.copyWith(traceId: 'traceId-beta-2');
      expect(updated1.traceId, equals('traceId-beta-2'));
      expect(updated1, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated1)));
      expect(updated1 != baseline, isTrue);
      expect(baseline != updated1, isTrue);
      expect(updated1.hashCode, isNot(equals(baseline.hashCode)));
      final cleared1 = updated1.copyWith(traceId: null);
      expect(cleared1.traceId, isNull);
      expect(cleared1 != updated1, isTrue);
      expect(cleared1, isNot(equals(updated1)));
      final updated2 = baseline.copyWith(isRetryable: false);
      expect(updated2.isRetryable, equals(false));
      expect(updated2, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated2)));
      expect(updated2 != baseline, isTrue);
      expect(baseline != updated2, isTrue);
      expect(updated2.hashCode, isNot(equals(baseline.hashCode)));
      final updated3 = baseline.copyWith(code: 'code-beta-4');
      expect(updated3.code, equals('code-beta-4'));
      expect(updated3, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated3)));
      expect(updated3 != baseline, isTrue);
      expect(baseline != updated3, isTrue);
      expect(updated3.hashCode, isNot(equals(baseline.hashCode)));
      final cleared3 = updated3.copyWith(code: null);
      expect(cleared3.code, isNull);
      expect(cleared3 != updated3, isTrue);
      expect(cleared3, isNot(equals(updated3)));
    });
    test('names the offending pointer on a bad wire field', () {
      final baseline = PolicyDeniedFailure.fromTrusted(
        message: 'message-alpha-0',
        isRetryable: true,
      );
      final validWire = baseline.toWire();
      final bad0Wire = Map<String, Object?>.of(validWire);
      bad0Wire['message'] = Object();
      final bad0 = PolicyDeniedFailure.fromWire(bad0Wire);
      expect(bad0.isOk, isFalse);
      expect(bad0, isA<BoundaryErr<PolicyDeniedFailure>>());
      expect(
        (bad0 as BoundaryErr<PolicyDeniedFailure>).violations.any(
          (FieldViolation v) =>
              v.path == '/message' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad0.getOrThrow(), throwsStateError);
      final bad1Wire = Map<String, Object?>.of(validWire);
      bad1Wire['traceId'] = Object();
      final bad1 = PolicyDeniedFailure.fromWire(bad1Wire);
      expect(bad1.isOk, isFalse);
      expect(bad1, isA<BoundaryErr<PolicyDeniedFailure>>());
      expect(
        (bad1 as BoundaryErr<PolicyDeniedFailure>).violations.any(
          (FieldViolation v) =>
              v.path == '/traceId' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad1.getOrThrow(), throwsStateError);
      final omittedNullable_1Wire = Map<String, Object?>.of(validWire);
      omittedNullable_1Wire.remove('traceId');
      final omittedNullable_1 = PolicyDeniedFailure.fromWire(
        omittedNullable_1Wire,
      );
      expect(omittedNullable_1.isOk, isTrue);
      expect(omittedNullable_1.valueOrNull?.traceId, isNull);
      final nullNullable_1Wire = Map<String, Object?>.of(validWire);
      nullNullable_1Wire['traceId'] = null;
      final nullNullable_1 = PolicyDeniedFailure.fromWire(nullNullable_1Wire);
      expect(nullNullable_1.isOk, isTrue);
      expect(nullNullable_1.valueOrNull?.traceId, isNull);
      final bad2Wire = Map<String, Object?>.of(validWire);
      bad2Wire['isRetryable'] = Object();
      final bad2 = PolicyDeniedFailure.fromWire(bad2Wire);
      expect(bad2.isOk, isFalse);
      expect(bad2, isA<BoundaryErr<PolicyDeniedFailure>>());
      expect(
        (bad2 as BoundaryErr<PolicyDeniedFailure>).violations.any(
          (FieldViolation v) =>
              v.path == '/isRetryable' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad2.getOrThrow(), throwsStateError);
      final bad3Wire = Map<String, Object?>.of(validWire);
      bad3Wire['code'] = Object();
      final bad3 = PolicyDeniedFailure.fromWire(bad3Wire);
      expect(bad3.isOk, isFalse);
      expect(bad3, isA<BoundaryErr<PolicyDeniedFailure>>());
      expect(
        (bad3 as BoundaryErr<PolicyDeniedFailure>).violations.any(
          (FieldViolation v) =>
              v.path == '/code' && v.expected.isNotEmpty && v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad3.getOrThrow(), throwsStateError);
      final omittedNullable_3Wire = Map<String, Object?>.of(validWire);
      omittedNullable_3Wire.remove('code');
      final omittedNullable_3 = PolicyDeniedFailure.fromWire(
        omittedNullable_3Wire,
      );
      expect(omittedNullable_3.isOk, isTrue);
      expect(omittedNullable_3.valueOrNull?.code, isNull);
      final nullNullable_3Wire = Map<String, Object?>.of(validWire);
      nullNullable_3Wire['code'] = null;
      final nullNullable_3 = PolicyDeniedFailure.fromWire(nullNullable_3Wire);
      expect(nullNullable_3.isOk, isTrue);
      expect(nullNullable_3.valueOrNull?.code, isNull);
    });
  });
  group('StorageFailure generated contract', () {
    test('round-trips, compares structurally, and renders every field', () {
      final baseline = StorageFailure.fromTrusted(
        message: 'message-alpha-0',
        isRetryable: true,
      );
      final clone = StorageFailure.fromTrusted(
        message: 'message-alpha-0',
        isRetryable: true,
      );
      expect(baseline, equals(clone));
      expect(clone, equals(baseline));
      expect(baseline.hashCode, equals(clone.hashCode));
      expect(baseline, isNot(equals(Object())));
      expect(baseline.copyWith(), equals(baseline));
      final wire = baseline.toWire();
      final decoded = StorageFailure.fromWire(Map<String, Object?>.of(wire));
      expect(decoded.isOk, isTrue);
      expect(decoded.valueOrNull, equals(baseline));
      expect(decoded.getOrThrow().hashCode, equals(baseline.hashCode));
      final trusted = StorageFailure.fromTrusted(
        message: 'message-alpha-0',
        isRetryable: true,
      );
      expect(trusted, isA<StorageFailure>());
      final rendered = baseline.toString();
      expect(rendered, contains('StorageFailure'));
      expect(rendered, contains('message'));
      expect(rendered, contains('traceId'));
      expect(rendered, contains('isRetryable'));
      expect(rendered, contains('code'));
    });
    test('resolves every declared JSON pointer', () {
      final lensMessage = StorageFailure.resolvePath('/message');
      expect(lensMessage, isNotNull);
      expect(lensMessage!.path, equals('/message'));
      final lensTraceId = StorageFailure.resolvePath('/traceId');
      expect(lensTraceId, isNotNull);
      expect(lensTraceId!.path, equals('/traceId'));
      final lensIsRetryable = StorageFailure.resolvePath('/isRetryable');
      expect(lensIsRetryable, isNotNull);
      expect(lensIsRetryable!.path, equals('/isRetryable'));
      final lensCode = StorageFailure.resolvePath('/code');
      expect(lensCode, isNotNull);
      expect(lensCode!.path, equals('/code'));
    });
    test('isolates every field in ==, hashCode and copyWith', () {
      final baseline = StorageFailure.fromTrusted(
        message: 'message-alpha-0',
        isRetryable: true,
      );
      final updated0 = baseline.copyWith(message: 'message-beta-1');
      expect(updated0.message, equals('message-beta-1'));
      expect(updated0, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated0)));
      expect(updated0 != baseline, isTrue);
      expect(baseline != updated0, isTrue);
      expect(updated0.hashCode, isNot(equals(baseline.hashCode)));
      final updated1 = baseline.copyWith(traceId: 'traceId-beta-2');
      expect(updated1.traceId, equals('traceId-beta-2'));
      expect(updated1, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated1)));
      expect(updated1 != baseline, isTrue);
      expect(baseline != updated1, isTrue);
      expect(updated1.hashCode, isNot(equals(baseline.hashCode)));
      final cleared1 = updated1.copyWith(traceId: null);
      expect(cleared1.traceId, isNull);
      expect(cleared1 != updated1, isTrue);
      expect(cleared1, isNot(equals(updated1)));
      final updated2 = baseline.copyWith(isRetryable: false);
      expect(updated2.isRetryable, equals(false));
      expect(updated2, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated2)));
      expect(updated2 != baseline, isTrue);
      expect(baseline != updated2, isTrue);
      expect(updated2.hashCode, isNot(equals(baseline.hashCode)));
      final updated3 = baseline.copyWith(code: 'code-beta-4');
      expect(updated3.code, equals('code-beta-4'));
      expect(updated3, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated3)));
      expect(updated3 != baseline, isTrue);
      expect(baseline != updated3, isTrue);
      expect(updated3.hashCode, isNot(equals(baseline.hashCode)));
      final cleared3 = updated3.copyWith(code: null);
      expect(cleared3.code, isNull);
      expect(cleared3 != updated3, isTrue);
      expect(cleared3, isNot(equals(updated3)));
    });
    test('names the offending pointer on a bad wire field', () {
      final baseline = StorageFailure.fromTrusted(
        message: 'message-alpha-0',
        isRetryable: true,
      );
      final validWire = baseline.toWire();
      final bad0Wire = Map<String, Object?>.of(validWire);
      bad0Wire['message'] = Object();
      final bad0 = StorageFailure.fromWire(bad0Wire);
      expect(bad0.isOk, isFalse);
      expect(bad0, isA<BoundaryErr<StorageFailure>>());
      expect(
        (bad0 as BoundaryErr<StorageFailure>).violations.any(
          (FieldViolation v) =>
              v.path == '/message' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad0.getOrThrow(), throwsStateError);
      final bad1Wire = Map<String, Object?>.of(validWire);
      bad1Wire['traceId'] = Object();
      final bad1 = StorageFailure.fromWire(bad1Wire);
      expect(bad1.isOk, isFalse);
      expect(bad1, isA<BoundaryErr<StorageFailure>>());
      expect(
        (bad1 as BoundaryErr<StorageFailure>).violations.any(
          (FieldViolation v) =>
              v.path == '/traceId' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad1.getOrThrow(), throwsStateError);
      final omittedNullable_1Wire = Map<String, Object?>.of(validWire);
      omittedNullable_1Wire.remove('traceId');
      final omittedNullable_1 = StorageFailure.fromWire(omittedNullable_1Wire);
      expect(omittedNullable_1.isOk, isTrue);
      expect(omittedNullable_1.valueOrNull?.traceId, isNull);
      final nullNullable_1Wire = Map<String, Object?>.of(validWire);
      nullNullable_1Wire['traceId'] = null;
      final nullNullable_1 = StorageFailure.fromWire(nullNullable_1Wire);
      expect(nullNullable_1.isOk, isTrue);
      expect(nullNullable_1.valueOrNull?.traceId, isNull);
      final bad2Wire = Map<String, Object?>.of(validWire);
      bad2Wire['isRetryable'] = Object();
      final bad2 = StorageFailure.fromWire(bad2Wire);
      expect(bad2.isOk, isFalse);
      expect(bad2, isA<BoundaryErr<StorageFailure>>());
      expect(
        (bad2 as BoundaryErr<StorageFailure>).violations.any(
          (FieldViolation v) =>
              v.path == '/isRetryable' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad2.getOrThrow(), throwsStateError);
      final bad3Wire = Map<String, Object?>.of(validWire);
      bad3Wire['code'] = Object();
      final bad3 = StorageFailure.fromWire(bad3Wire);
      expect(bad3.isOk, isFalse);
      expect(bad3, isA<BoundaryErr<StorageFailure>>());
      expect(
        (bad3 as BoundaryErr<StorageFailure>).violations.any(
          (FieldViolation v) =>
              v.path == '/code' && v.expected.isNotEmpty && v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad3.getOrThrow(), throwsStateError);
      final omittedNullable_3Wire = Map<String, Object?>.of(validWire);
      omittedNullable_3Wire.remove('code');
      final omittedNullable_3 = StorageFailure.fromWire(omittedNullable_3Wire);
      expect(omittedNullable_3.isOk, isTrue);
      expect(omittedNullable_3.valueOrNull?.code, isNull);
      final nullNullable_3Wire = Map<String, Object?>.of(validWire);
      nullNullable_3Wire['code'] = null;
      final nullNullable_3 = StorageFailure.fromWire(nullNullable_3Wire);
      expect(nullNullable_3.isOk, isTrue);
      expect(nullNullable_3.valueOrNull?.code, isNull);
    });
  });
  group('UnexpectedFailure generated contract', () {
    test('round-trips, compares structurally, and renders every field', () {
      final baseline = UnexpectedFailure.fromTrusted(
        message: 'message-alpha-0',
        isRetryable: true,
      );
      final clone = UnexpectedFailure.fromTrusted(
        message: 'message-alpha-0',
        isRetryable: true,
      );
      expect(baseline, equals(clone));
      expect(clone, equals(baseline));
      expect(baseline.hashCode, equals(clone.hashCode));
      expect(baseline, isNot(equals(Object())));
      expect(baseline.copyWith(), equals(baseline));
      final wire = baseline.toWire();
      final decoded = UnexpectedFailure.fromWire(Map<String, Object?>.of(wire));
      expect(decoded.isOk, isTrue);
      expect(decoded.valueOrNull, equals(baseline));
      expect(decoded.getOrThrow().hashCode, equals(baseline.hashCode));
      final trusted = UnexpectedFailure.fromTrusted(
        message: 'message-alpha-0',
        isRetryable: true,
      );
      expect(trusted, isA<UnexpectedFailure>());
      final rendered = baseline.toString();
      expect(rendered, contains('UnexpectedFailure'));
      expect(rendered, contains('message'));
      expect(rendered, contains('traceId'));
      expect(rendered, contains('isRetryable'));
      expect(rendered, contains('code'));
    });
    test('resolves every declared JSON pointer', () {
      final lensMessage = UnexpectedFailure.resolvePath('/message');
      expect(lensMessage, isNotNull);
      expect(lensMessage!.path, equals('/message'));
      final lensTraceId = UnexpectedFailure.resolvePath('/traceId');
      expect(lensTraceId, isNotNull);
      expect(lensTraceId!.path, equals('/traceId'));
      final lensIsRetryable = UnexpectedFailure.resolvePath('/isRetryable');
      expect(lensIsRetryable, isNotNull);
      expect(lensIsRetryable!.path, equals('/isRetryable'));
      final lensCode = UnexpectedFailure.resolvePath('/code');
      expect(lensCode, isNotNull);
      expect(lensCode!.path, equals('/code'));
    });
    test('isolates every field in ==, hashCode and copyWith', () {
      final baseline = UnexpectedFailure.fromTrusted(
        message: 'message-alpha-0',
        isRetryable: true,
      );
      final updated0 = baseline.copyWith(message: 'message-beta-1');
      expect(updated0.message, equals('message-beta-1'));
      expect(updated0, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated0)));
      expect(updated0 != baseline, isTrue);
      expect(baseline != updated0, isTrue);
      expect(updated0.hashCode, isNot(equals(baseline.hashCode)));
      final updated1 = baseline.copyWith(traceId: 'traceId-beta-2');
      expect(updated1.traceId, equals('traceId-beta-2'));
      expect(updated1, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated1)));
      expect(updated1 != baseline, isTrue);
      expect(baseline != updated1, isTrue);
      expect(updated1.hashCode, isNot(equals(baseline.hashCode)));
      final cleared1 = updated1.copyWith(traceId: null);
      expect(cleared1.traceId, isNull);
      expect(cleared1 != updated1, isTrue);
      expect(cleared1, isNot(equals(updated1)));
      final updated2 = baseline.copyWith(isRetryable: false);
      expect(updated2.isRetryable, equals(false));
      expect(updated2, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated2)));
      expect(updated2 != baseline, isTrue);
      expect(baseline != updated2, isTrue);
      expect(updated2.hashCode, isNot(equals(baseline.hashCode)));
      final updated3 = baseline.copyWith(code: 'code-beta-4');
      expect(updated3.code, equals('code-beta-4'));
      expect(updated3, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated3)));
      expect(updated3 != baseline, isTrue);
      expect(baseline != updated3, isTrue);
      expect(updated3.hashCode, isNot(equals(baseline.hashCode)));
      final cleared3 = updated3.copyWith(code: null);
      expect(cleared3.code, isNull);
      expect(cleared3 != updated3, isTrue);
      expect(cleared3, isNot(equals(updated3)));
    });
    test('names the offending pointer on a bad wire field', () {
      final baseline = UnexpectedFailure.fromTrusted(
        message: 'message-alpha-0',
        isRetryable: true,
      );
      final validWire = baseline.toWire();
      final bad0Wire = Map<String, Object?>.of(validWire);
      bad0Wire['message'] = Object();
      final bad0 = UnexpectedFailure.fromWire(bad0Wire);
      expect(bad0.isOk, isFalse);
      expect(bad0, isA<BoundaryErr<UnexpectedFailure>>());
      expect(
        (bad0 as BoundaryErr<UnexpectedFailure>).violations.any(
          (FieldViolation v) =>
              v.path == '/message' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad0.getOrThrow(), throwsStateError);
      final bad1Wire = Map<String, Object?>.of(validWire);
      bad1Wire['traceId'] = Object();
      final bad1 = UnexpectedFailure.fromWire(bad1Wire);
      expect(bad1.isOk, isFalse);
      expect(bad1, isA<BoundaryErr<UnexpectedFailure>>());
      expect(
        (bad1 as BoundaryErr<UnexpectedFailure>).violations.any(
          (FieldViolation v) =>
              v.path == '/traceId' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad1.getOrThrow(), throwsStateError);
      final omittedNullable_1Wire = Map<String, Object?>.of(validWire);
      omittedNullable_1Wire.remove('traceId');
      final omittedNullable_1 = UnexpectedFailure.fromWire(
        omittedNullable_1Wire,
      );
      expect(omittedNullable_1.isOk, isTrue);
      expect(omittedNullable_1.valueOrNull?.traceId, isNull);
      final nullNullable_1Wire = Map<String, Object?>.of(validWire);
      nullNullable_1Wire['traceId'] = null;
      final nullNullable_1 = UnexpectedFailure.fromWire(nullNullable_1Wire);
      expect(nullNullable_1.isOk, isTrue);
      expect(nullNullable_1.valueOrNull?.traceId, isNull);
      final bad2Wire = Map<String, Object?>.of(validWire);
      bad2Wire['isRetryable'] = Object();
      final bad2 = UnexpectedFailure.fromWire(bad2Wire);
      expect(bad2.isOk, isFalse);
      expect(bad2, isA<BoundaryErr<UnexpectedFailure>>());
      expect(
        (bad2 as BoundaryErr<UnexpectedFailure>).violations.any(
          (FieldViolation v) =>
              v.path == '/isRetryable' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad2.getOrThrow(), throwsStateError);
      final bad3Wire = Map<String, Object?>.of(validWire);
      bad3Wire['code'] = Object();
      final bad3 = UnexpectedFailure.fromWire(bad3Wire);
      expect(bad3.isOk, isFalse);
      expect(bad3, isA<BoundaryErr<UnexpectedFailure>>());
      expect(
        (bad3 as BoundaryErr<UnexpectedFailure>).violations.any(
          (FieldViolation v) =>
              v.path == '/code' && v.expected.isNotEmpty && v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad3.getOrThrow(), throwsStateError);
      final omittedNullable_3Wire = Map<String, Object?>.of(validWire);
      omittedNullable_3Wire.remove('code');
      final omittedNullable_3 = UnexpectedFailure.fromWire(
        omittedNullable_3Wire,
      );
      expect(omittedNullable_3.isOk, isTrue);
      expect(omittedNullable_3.valueOrNull?.code, isNull);
      final nullNullable_3Wire = Map<String, Object?>.of(validWire);
      nullNullable_3Wire['code'] = null;
      final nullNullable_3 = UnexpectedFailure.fromWire(nullNullable_3Wire);
      expect(nullNullable_3.isOk, isTrue);
      expect(nullNullable_3.valueOrNull?.code, isNull);
    });
  });
}
