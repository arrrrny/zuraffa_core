// GENERATED CONTRACT TEST - DO NOT MODIFY BY HAND.
// Kills ==, !=, hashCode, copyWith, toWire/fromWire BoundaryErr and resolvePath mutants in the generated part.

import 'package:test/test.dart';
import 'package:zorphy_annotation/src/boundary.dart';
import 'package:zorphy_annotation/zorphy_annotation.dart';
import 'package:zuraffa_core/src/runtime/failure/app_failure.dart';
import 'package:zuraffa_core/src/runtime/failure/network_failure_reason.dart';

void main() {
  group('AppFailure union contract', () {
    test('rejects a missing or unknown `kind` discriminator', () {
      final validWire = UnauthenticatedFailure.fromTrusted(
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
      final variant0 = UnauthenticatedFailure.fromTrusted(
        message: 'message-alpha-0',
        isRetryable: true,
      );
      final variant1 = CompositeAbortFailure.fromTrusted(
        message: 'message-alpha-10',
        isRetryable: true,
        failures: <AppFailure>[
          UnauthenticatedFailure.fromTrusted(
            message: 'message-alpha-16',
            isRetryable: true,
          ),
        ],
        attemptedCompensations: 115,
      );
      final variant2 = ConflictFailure.fromTrusted(
        message: 'message-alpha-20',
        isRetryable: true,
      );
      final variant3 = NotFoundFailure.fromTrusted(
        message: 'message-alpha-30',
        isRetryable: true,
      );
      final variant4 = PolicyDeniedFailure.fromTrusted(
        message: 'message-alpha-40',
        isRetryable: true,
      );
      final variant5 = StorageFailure.fromTrusted(
        message: 'message-alpha-50',
        isRetryable: true,
      );
      final variant6 = UnexpectedFailure.fromTrusted(
        message: 'message-alpha-60',
        isRetryable: true,
      );
      final variant7 = SyncCursorRejectedFailure.fromTrusted(
        message: 'message-alpha-70',
        isRetryable: true,
      );
      final variant8 = NetworkFailure.fromTrusted(
        message: 'message-alpha-80',
        isRetryable: true,
      );
      final variant9 = RateLimitFailure.fromTrusted(
        message: 'message-alpha-90',
        isRetryable: true,
      );
      final variant10 = TimeoutFailure.fromTrusted(
        message: 'message-alpha-100',
        isRetryable: true,
      );
      final variant11 = CancelledFailure.fromTrusted(
        message: 'message-alpha-110',
        isRetryable: true,
      );
      final variant12 = InterruptedFailure.fromTrusted(
        message: 'message-alpha-120',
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
      expect(variant0, isNot(equals(variant10)));
      expect(variant0, isNot(equals(variant11)));
      expect(variant0, isNot(equals(variant12)));
      expect(variant1, isNot(equals(variant2)));
      expect(variant1, isNot(equals(variant3)));
      expect(variant1, isNot(equals(variant4)));
      expect(variant1, isNot(equals(variant5)));
      expect(variant1, isNot(equals(variant6)));
      expect(variant1, isNot(equals(variant7)));
      expect(variant1, isNot(equals(variant8)));
      expect(variant1, isNot(equals(variant9)));
      expect(variant1, isNot(equals(variant10)));
      expect(variant1, isNot(equals(variant11)));
      expect(variant1, isNot(equals(variant12)));
      expect(variant2, isNot(equals(variant3)));
      expect(variant2, isNot(equals(variant4)));
      expect(variant2, isNot(equals(variant5)));
      expect(variant2, isNot(equals(variant6)));
      expect(variant2, isNot(equals(variant7)));
      expect(variant2, isNot(equals(variant8)));
      expect(variant2, isNot(equals(variant9)));
      expect(variant2, isNot(equals(variant10)));
      expect(variant2, isNot(equals(variant11)));
      expect(variant2, isNot(equals(variant12)));
      expect(variant3, isNot(equals(variant4)));
      expect(variant3, isNot(equals(variant5)));
      expect(variant3, isNot(equals(variant6)));
      expect(variant3, isNot(equals(variant7)));
      expect(variant3, isNot(equals(variant8)));
      expect(variant3, isNot(equals(variant9)));
      expect(variant3, isNot(equals(variant10)));
      expect(variant3, isNot(equals(variant11)));
      expect(variant3, isNot(equals(variant12)));
      expect(variant4, isNot(equals(variant5)));
      expect(variant4, isNot(equals(variant6)));
      expect(variant4, isNot(equals(variant7)));
      expect(variant4, isNot(equals(variant8)));
      expect(variant4, isNot(equals(variant9)));
      expect(variant4, isNot(equals(variant10)));
      expect(variant4, isNot(equals(variant11)));
      expect(variant4, isNot(equals(variant12)));
      expect(variant5, isNot(equals(variant6)));
      expect(variant5, isNot(equals(variant7)));
      expect(variant5, isNot(equals(variant8)));
      expect(variant5, isNot(equals(variant9)));
      expect(variant5, isNot(equals(variant10)));
      expect(variant5, isNot(equals(variant11)));
      expect(variant5, isNot(equals(variant12)));
      expect(variant6, isNot(equals(variant7)));
      expect(variant6, isNot(equals(variant8)));
      expect(variant6, isNot(equals(variant9)));
      expect(variant6, isNot(equals(variant10)));
      expect(variant6, isNot(equals(variant11)));
      expect(variant6, isNot(equals(variant12)));
      expect(variant7, isNot(equals(variant8)));
      expect(variant7, isNot(equals(variant9)));
      expect(variant7, isNot(equals(variant10)));
      expect(variant7, isNot(equals(variant11)));
      expect(variant7, isNot(equals(variant12)));
      expect(variant8, isNot(equals(variant9)));
      expect(variant8, isNot(equals(variant10)));
      expect(variant8, isNot(equals(variant11)));
      expect(variant8, isNot(equals(variant12)));
      expect(variant9, isNot(equals(variant10)));
      expect(variant9, isNot(equals(variant11)));
      expect(variant9, isNot(equals(variant12)));
      expect(variant10, isNot(equals(variant11)));
      expect(variant10, isNot(equals(variant12)));
      expect(variant11, isNot(equals(variant12)));
    });
  });
  group('UnauthenticatedFailure generated contract', () {
    test('round-trips, compares structurally, and renders every field', () {
      final baseline = UnauthenticatedFailure.fromTrusted(
        message: 'message-alpha-0',
        isRetryable: true,
      );
      final clone = UnauthenticatedFailure.fromTrusted(
        message: 'message-alpha-0',
        isRetryable: true,
      );
      expect(baseline, equals(clone));
      expect(clone, equals(baseline));
      expect(baseline.hashCode, equals(clone.hashCode));
      expect(baseline, isNot(equals(Object())));
      expect(baseline.copyWith(), equals(baseline));
      final wire = baseline.toWire();
      final decoded = UnauthenticatedFailure.fromWire(
        Map<String, Object?>.of(wire),
      );
      expect(decoded.isOk, isTrue);
      expect(decoded.valueOrNull, equals(baseline));
      expect(decoded.getOrThrow().hashCode, equals(baseline.hashCode));
      final trusted = UnauthenticatedFailure.fromTrusted(
        message: 'message-alpha-0',
        isRetryable: true,
      );
      expect(trusted, isA<UnauthenticatedFailure>());
      final rendered = baseline.toString();
      expect(rendered, contains('UnauthenticatedFailure'));
      expect(rendered, contains('message'));
      expect(rendered, contains('traceId'));
      expect(rendered, contains('isRetryable'));
      expect(rendered, contains('code'));
      expect(rendered, contains('provider'));
      expect(rendered, contains('renewalHint'));
    });
    test('resolves every declared JSON pointer', () {
      final lensMessage = UnauthenticatedFailure.resolvePath('/message');
      expect(lensMessage, isNotNull);
      expect(lensMessage!.path, equals('/message'));
      final lensTraceId = UnauthenticatedFailure.resolvePath('/traceId');
      expect(lensTraceId, isNotNull);
      expect(lensTraceId!.path, equals('/traceId'));
      final lensIsRetryable = UnauthenticatedFailure.resolvePath(
        '/isRetryable',
      );
      expect(lensIsRetryable, isNotNull);
      expect(lensIsRetryable!.path, equals('/isRetryable'));
      final lensCode = UnauthenticatedFailure.resolvePath('/code');
      expect(lensCode, isNotNull);
      expect(lensCode!.path, equals('/code'));
      final lensProvider = UnauthenticatedFailure.resolvePath('/provider');
      expect(lensProvider, isNotNull);
      expect(lensProvider!.path, equals('/provider'));
      final lensRenewalHint = UnauthenticatedFailure.resolvePath(
        '/renewalHint',
      );
      expect(lensRenewalHint, isNotNull);
      expect(lensRenewalHint!.path, equals('/renewalHint'));
    });
    test('isolates every field in ==, hashCode and copyWith', () {
      final baseline = UnauthenticatedFailure.fromTrusted(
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
      final updated4 = baseline.copyWith(provider: 'provider-beta-5');
      expect(updated4.provider, equals('provider-beta-5'));
      expect(updated4, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated4)));
      expect(updated4 != baseline, isTrue);
      expect(baseline != updated4, isTrue);
      expect(updated4.hashCode, isNot(equals(baseline.hashCode)));
      final cleared4 = updated4.copyWith(provider: null);
      expect(cleared4.provider, isNull);
      expect(cleared4 != updated4, isTrue);
      expect(cleared4, isNot(equals(updated4)));
      final updated5 = baseline.copyWith(renewalHint: 'renewalHint-beta-6');
      expect(updated5.renewalHint, equals('renewalHint-beta-6'));
      expect(updated5, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated5)));
      expect(updated5 != baseline, isTrue);
      expect(baseline != updated5, isTrue);
      expect(updated5.hashCode, isNot(equals(baseline.hashCode)));
      final cleared5 = updated5.copyWith(renewalHint: null);
      expect(cleared5.renewalHint, isNull);
      expect(cleared5 != updated5, isTrue);
      expect(cleared5, isNot(equals(updated5)));
    });
    test('names the offending pointer on a bad wire field', () {
      final baseline = UnauthenticatedFailure.fromTrusted(
        message: 'message-alpha-0',
        isRetryable: true,
      );
      final validWire = baseline.toWire();
      final bad0Wire = Map<String, Object?>.of(validWire);
      bad0Wire['message'] = Object();
      final bad0 = UnauthenticatedFailure.fromWire(bad0Wire);
      expect(bad0.isOk, isFalse);
      expect(bad0, isA<BoundaryErr<UnauthenticatedFailure>>());
      expect(
        (bad0 as BoundaryErr<UnauthenticatedFailure>).violations.any(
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
      final bad1 = UnauthenticatedFailure.fromWire(bad1Wire);
      expect(bad1.isOk, isFalse);
      expect(bad1, isA<BoundaryErr<UnauthenticatedFailure>>());
      expect(
        (bad1 as BoundaryErr<UnauthenticatedFailure>).violations.any(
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
      final omittedNullable_1 = UnauthenticatedFailure.fromWire(
        omittedNullable_1Wire,
      );
      expect(omittedNullable_1.isOk, isTrue);
      expect(omittedNullable_1.valueOrNull?.traceId, isNull);
      final nullNullable_1Wire = Map<String, Object?>.of(validWire);
      nullNullable_1Wire['traceId'] = null;
      final nullNullable_1 = UnauthenticatedFailure.fromWire(
        nullNullable_1Wire,
      );
      expect(nullNullable_1.isOk, isTrue);
      expect(nullNullable_1.valueOrNull?.traceId, isNull);
      final bad2Wire = Map<String, Object?>.of(validWire);
      bad2Wire['isRetryable'] = Object();
      final bad2 = UnauthenticatedFailure.fromWire(bad2Wire);
      expect(bad2.isOk, isFalse);
      expect(bad2, isA<BoundaryErr<UnauthenticatedFailure>>());
      expect(
        (bad2 as BoundaryErr<UnauthenticatedFailure>).violations.any(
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
      final bad3 = UnauthenticatedFailure.fromWire(bad3Wire);
      expect(bad3.isOk, isFalse);
      expect(bad3, isA<BoundaryErr<UnauthenticatedFailure>>());
      expect(
        (bad3 as BoundaryErr<UnauthenticatedFailure>).violations.any(
          (FieldViolation v) =>
              v.path == '/code' && v.expected.isNotEmpty && v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad3.getOrThrow(), throwsStateError);
      final omittedNullable_3Wire = Map<String, Object?>.of(validWire);
      omittedNullable_3Wire.remove('code');
      final omittedNullable_3 = UnauthenticatedFailure.fromWire(
        omittedNullable_3Wire,
      );
      expect(omittedNullable_3.isOk, isTrue);
      expect(omittedNullable_3.valueOrNull?.code, isNull);
      final nullNullable_3Wire = Map<String, Object?>.of(validWire);
      nullNullable_3Wire['code'] = null;
      final nullNullable_3 = UnauthenticatedFailure.fromWire(
        nullNullable_3Wire,
      );
      expect(nullNullable_3.isOk, isTrue);
      expect(nullNullable_3.valueOrNull?.code, isNull);
      final bad4Wire = Map<String, Object?>.of(validWire);
      bad4Wire['provider'] = Object();
      final bad4 = UnauthenticatedFailure.fromWire(bad4Wire);
      expect(bad4.isOk, isFalse);
      expect(bad4, isA<BoundaryErr<UnauthenticatedFailure>>());
      expect(
        (bad4 as BoundaryErr<UnauthenticatedFailure>).violations.any(
          (FieldViolation v) =>
              v.path == '/provider' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad4.getOrThrow(), throwsStateError);
      final omittedNullable_4Wire = Map<String, Object?>.of(validWire);
      omittedNullable_4Wire.remove('provider');
      final omittedNullable_4 = UnauthenticatedFailure.fromWire(
        omittedNullable_4Wire,
      );
      expect(omittedNullable_4.isOk, isTrue);
      expect(omittedNullable_4.valueOrNull?.provider, isNull);
      final nullNullable_4Wire = Map<String, Object?>.of(validWire);
      nullNullable_4Wire['provider'] = null;
      final nullNullable_4 = UnauthenticatedFailure.fromWire(
        nullNullable_4Wire,
      );
      expect(nullNullable_4.isOk, isTrue);
      expect(nullNullable_4.valueOrNull?.provider, isNull);
      final bad5Wire = Map<String, Object?>.of(validWire);
      bad5Wire['renewalHint'] = Object();
      final bad5 = UnauthenticatedFailure.fromWire(bad5Wire);
      expect(bad5.isOk, isFalse);
      expect(bad5, isA<BoundaryErr<UnauthenticatedFailure>>());
      expect(
        (bad5 as BoundaryErr<UnauthenticatedFailure>).violations.any(
          (FieldViolation v) =>
              v.path == '/renewalHint' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad5.getOrThrow(), throwsStateError);
      final omittedNullable_5Wire = Map<String, Object?>.of(validWire);
      omittedNullable_5Wire.remove('renewalHint');
      final omittedNullable_5 = UnauthenticatedFailure.fromWire(
        omittedNullable_5Wire,
      );
      expect(omittedNullable_5.isOk, isTrue);
      expect(omittedNullable_5.valueOrNull?.renewalHint, isNull);
      final nullNullable_5Wire = Map<String, Object?>.of(validWire);
      nullNullable_5Wire['renewalHint'] = null;
      final nullNullable_5 = UnauthenticatedFailure.fromWire(
        nullNullable_5Wire,
      );
      expect(nullNullable_5.isOk, isTrue);
      expect(nullNullable_5.valueOrNull?.renewalHint, isNull);
    });
    test('seeds deterministic, list-agreeing mock fixtures', () {
      final seededOnce = UnauthenticatedFailureMockData.single(seed: 3);
      expect(
        seededOnce,
        equals(UnauthenticatedFailureMockData.single(seed: 3)),
      );
      final seededList = UnauthenticatedFailureMockData.list(count: 4);
      expect(seededList.length, 4);
      expect(
        seededList.elementAt(0),
        equals(UnauthenticatedFailureMockData.single(seed: 0)),
      );
      expect(
        seededList.elementAt(1),
        equals(UnauthenticatedFailureMockData.single(seed: 1)),
      );
      expect(
        seededList.elementAt(2),
        equals(UnauthenticatedFailureMockData.single(seed: 2)),
      );
      expect(
        seededList.elementAt(3),
        equals(UnauthenticatedFailureMockData.single(seed: 3)),
      );
      expect(
        UnauthenticatedFailureMockData.single(seed: 3),
        isNot(equals(UnauthenticatedFailureMockData.single(seed: 9))),
      );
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
  group('CompositeAbortFailure generated contract', () {
    test('round-trips, compares structurally, and renders every field', () {
      final baseline = CompositeAbortFailure.fromTrusted(
        message: 'message-alpha-0',
        isRetryable: true,
        failures: <AppFailure>[
          UnauthenticatedFailure.fromTrusted(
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
          UnauthenticatedFailure.fromTrusted(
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
          UnauthenticatedFailure.fromTrusted(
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
          UnauthenticatedFailure.fromTrusted(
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
          UnauthenticatedFailure.fromTrusted(
            message: 'message-alpha-6',
            isRetryable: true,
          ),
          UnauthenticatedFailure.fromTrusted(
            message: 'message-beta-9',
            isRetryable: false,
          ),
        ],
      );
      expect(
        updated4.failures,
        equals(<AppFailure>[
          UnauthenticatedFailure.fromTrusted(
            message: 'message-alpha-6',
            isRetryable: true,
          ),
          UnauthenticatedFailure.fromTrusted(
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
          UnauthenticatedFailure.fromTrusted(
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
    test('seeds deterministic, list-agreeing mock fixtures', () {
      final seededOnce = CompositeAbortFailureMockData.single(seed: 3);
      expect(seededOnce, equals(CompositeAbortFailureMockData.single(seed: 3)));
      final seededList = CompositeAbortFailureMockData.list(count: 4);
      expect(seededList.length, 4);
      expect(
        seededList.elementAt(0),
        equals(CompositeAbortFailureMockData.single(seed: 0)),
      );
      expect(
        seededList.elementAt(1),
        equals(CompositeAbortFailureMockData.single(seed: 1)),
      );
      expect(
        seededList.elementAt(2),
        equals(CompositeAbortFailureMockData.single(seed: 2)),
      );
      expect(
        seededList.elementAt(3),
        equals(CompositeAbortFailureMockData.single(seed: 3)),
      );
      expect(
        CompositeAbortFailureMockData.single(seed: 3),
        isNot(equals(CompositeAbortFailureMockData.single(seed: 9))),
      );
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
    test('seeds deterministic, list-agreeing mock fixtures', () {
      final seededOnce = ConflictFailureMockData.single(seed: 3);
      expect(seededOnce, equals(ConflictFailureMockData.single(seed: 3)));
      final seededList = ConflictFailureMockData.list(count: 4);
      expect(seededList.length, 4);
      expect(
        seededList.elementAt(0),
        equals(ConflictFailureMockData.single(seed: 0)),
      );
      expect(
        seededList.elementAt(1),
        equals(ConflictFailureMockData.single(seed: 1)),
      );
      expect(
        seededList.elementAt(2),
        equals(ConflictFailureMockData.single(seed: 2)),
      );
      expect(
        seededList.elementAt(3),
        equals(ConflictFailureMockData.single(seed: 3)),
      );
      expect(
        ConflictFailureMockData.single(seed: 3),
        isNot(equals(ConflictFailureMockData.single(seed: 9))),
      );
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
    test('seeds deterministic, list-agreeing mock fixtures', () {
      final seededOnce = NotFoundFailureMockData.single(seed: 3);
      expect(seededOnce, equals(NotFoundFailureMockData.single(seed: 3)));
      final seededList = NotFoundFailureMockData.list(count: 4);
      expect(seededList.length, 4);
      expect(
        seededList.elementAt(0),
        equals(NotFoundFailureMockData.single(seed: 0)),
      );
      expect(
        seededList.elementAt(1),
        equals(NotFoundFailureMockData.single(seed: 1)),
      );
      expect(
        seededList.elementAt(2),
        equals(NotFoundFailureMockData.single(seed: 2)),
      );
      expect(
        seededList.elementAt(3),
        equals(NotFoundFailureMockData.single(seed: 3)),
      );
      expect(
        NotFoundFailureMockData.single(seed: 3),
        isNot(equals(NotFoundFailureMockData.single(seed: 9))),
      );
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
    test('seeds deterministic, list-agreeing mock fixtures', () {
      final seededOnce = PolicyDeniedFailureMockData.single(seed: 3);
      expect(seededOnce, equals(PolicyDeniedFailureMockData.single(seed: 3)));
      final seededList = PolicyDeniedFailureMockData.list(count: 4);
      expect(seededList.length, 4);
      expect(
        seededList.elementAt(0),
        equals(PolicyDeniedFailureMockData.single(seed: 0)),
      );
      expect(
        seededList.elementAt(1),
        equals(PolicyDeniedFailureMockData.single(seed: 1)),
      );
      expect(
        seededList.elementAt(2),
        equals(PolicyDeniedFailureMockData.single(seed: 2)),
      );
      expect(
        seededList.elementAt(3),
        equals(PolicyDeniedFailureMockData.single(seed: 3)),
      );
      expect(
        PolicyDeniedFailureMockData.single(seed: 3),
        isNot(equals(PolicyDeniedFailureMockData.single(seed: 9))),
      );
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
    test('seeds deterministic, list-agreeing mock fixtures', () {
      final seededOnce = StorageFailureMockData.single(seed: 3);
      expect(seededOnce, equals(StorageFailureMockData.single(seed: 3)));
      final seededList = StorageFailureMockData.list(count: 4);
      expect(seededList.length, 4);
      expect(
        seededList.elementAt(0),
        equals(StorageFailureMockData.single(seed: 0)),
      );
      expect(
        seededList.elementAt(1),
        equals(StorageFailureMockData.single(seed: 1)),
      );
      expect(
        seededList.elementAt(2),
        equals(StorageFailureMockData.single(seed: 2)),
      );
      expect(
        seededList.elementAt(3),
        equals(StorageFailureMockData.single(seed: 3)),
      );
      expect(
        StorageFailureMockData.single(seed: 3),
        isNot(equals(StorageFailureMockData.single(seed: 9))),
      );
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
    test('seeds deterministic, list-agreeing mock fixtures', () {
      final seededOnce = UnexpectedFailureMockData.single(seed: 3);
      expect(seededOnce, equals(UnexpectedFailureMockData.single(seed: 3)));
      final seededList = UnexpectedFailureMockData.list(count: 4);
      expect(seededList.length, 4);
      expect(
        seededList.elementAt(0),
        equals(UnexpectedFailureMockData.single(seed: 0)),
      );
      expect(
        seededList.elementAt(1),
        equals(UnexpectedFailureMockData.single(seed: 1)),
      );
      expect(
        seededList.elementAt(2),
        equals(UnexpectedFailureMockData.single(seed: 2)),
      );
      expect(
        seededList.elementAt(3),
        equals(UnexpectedFailureMockData.single(seed: 3)),
      );
      expect(
        UnexpectedFailureMockData.single(seed: 3),
        isNot(equals(UnexpectedFailureMockData.single(seed: 9))),
      );
    });
  });
  group('SyncCursorRejectedFailure generated contract', () {
    test('round-trips, compares structurally, and renders every field', () {
      final baseline = SyncCursorRejectedFailure.fromTrusted(
        message: 'message-alpha-0',
        isRetryable: true,
      );
      final clone = SyncCursorRejectedFailure.fromTrusted(
        message: 'message-alpha-0',
        isRetryable: true,
      );
      expect(baseline, equals(clone));
      expect(clone, equals(baseline));
      expect(baseline.hashCode, equals(clone.hashCode));
      expect(baseline, isNot(equals(Object())));
      expect(baseline.copyWith(), equals(baseline));
      final wire = baseline.toWire();
      final decoded = SyncCursorRejectedFailure.fromWire(
        Map<String, Object?>.of(wire),
      );
      expect(decoded.isOk, isTrue);
      expect(decoded.valueOrNull, equals(baseline));
      expect(decoded.getOrThrow().hashCode, equals(baseline.hashCode));
      final trusted = SyncCursorRejectedFailure.fromTrusted(
        message: 'message-alpha-0',
        isRetryable: true,
      );
      expect(trusted, isA<SyncCursorRejectedFailure>());
      final rendered = baseline.toString();
      expect(rendered, contains('SyncCursorRejectedFailure'));
      expect(rendered, contains('message'));
      expect(rendered, contains('traceId'));
      expect(rendered, contains('isRetryable'));
      expect(rendered, contains('code'));
    });
    test('resolves every declared JSON pointer', () {
      final lensMessage = SyncCursorRejectedFailure.resolvePath('/message');
      expect(lensMessage, isNotNull);
      expect(lensMessage!.path, equals('/message'));
      final lensTraceId = SyncCursorRejectedFailure.resolvePath('/traceId');
      expect(lensTraceId, isNotNull);
      expect(lensTraceId!.path, equals('/traceId'));
      final lensIsRetryable = SyncCursorRejectedFailure.resolvePath(
        '/isRetryable',
      );
      expect(lensIsRetryable, isNotNull);
      expect(lensIsRetryable!.path, equals('/isRetryable'));
      final lensCode = SyncCursorRejectedFailure.resolvePath('/code');
      expect(lensCode, isNotNull);
      expect(lensCode!.path, equals('/code'));
    });
    test('isolates every field in ==, hashCode and copyWith', () {
      final baseline = SyncCursorRejectedFailure.fromTrusted(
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
      final baseline = SyncCursorRejectedFailure.fromTrusted(
        message: 'message-alpha-0',
        isRetryable: true,
      );
      final validWire = baseline.toWire();
      final bad0Wire = Map<String, Object?>.of(validWire);
      bad0Wire['message'] = Object();
      final bad0 = SyncCursorRejectedFailure.fromWire(bad0Wire);
      expect(bad0.isOk, isFalse);
      expect(bad0, isA<BoundaryErr<SyncCursorRejectedFailure>>());
      expect(
        (bad0 as BoundaryErr<SyncCursorRejectedFailure>).violations.any(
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
      final bad1 = SyncCursorRejectedFailure.fromWire(bad1Wire);
      expect(bad1.isOk, isFalse);
      expect(bad1, isA<BoundaryErr<SyncCursorRejectedFailure>>());
      expect(
        (bad1 as BoundaryErr<SyncCursorRejectedFailure>).violations.any(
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
      final omittedNullable_1 = SyncCursorRejectedFailure.fromWire(
        omittedNullable_1Wire,
      );
      expect(omittedNullable_1.isOk, isTrue);
      expect(omittedNullable_1.valueOrNull?.traceId, isNull);
      final nullNullable_1Wire = Map<String, Object?>.of(validWire);
      nullNullable_1Wire['traceId'] = null;
      final nullNullable_1 = SyncCursorRejectedFailure.fromWire(
        nullNullable_1Wire,
      );
      expect(nullNullable_1.isOk, isTrue);
      expect(nullNullable_1.valueOrNull?.traceId, isNull);
      final bad2Wire = Map<String, Object?>.of(validWire);
      bad2Wire['isRetryable'] = Object();
      final bad2 = SyncCursorRejectedFailure.fromWire(bad2Wire);
      expect(bad2.isOk, isFalse);
      expect(bad2, isA<BoundaryErr<SyncCursorRejectedFailure>>());
      expect(
        (bad2 as BoundaryErr<SyncCursorRejectedFailure>).violations.any(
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
      final bad3 = SyncCursorRejectedFailure.fromWire(bad3Wire);
      expect(bad3.isOk, isFalse);
      expect(bad3, isA<BoundaryErr<SyncCursorRejectedFailure>>());
      expect(
        (bad3 as BoundaryErr<SyncCursorRejectedFailure>).violations.any(
          (FieldViolation v) =>
              v.path == '/code' && v.expected.isNotEmpty && v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad3.getOrThrow(), throwsStateError);
      final omittedNullable_3Wire = Map<String, Object?>.of(validWire);
      omittedNullable_3Wire.remove('code');
      final omittedNullable_3 = SyncCursorRejectedFailure.fromWire(
        omittedNullable_3Wire,
      );
      expect(omittedNullable_3.isOk, isTrue);
      expect(omittedNullable_3.valueOrNull?.code, isNull);
      final nullNullable_3Wire = Map<String, Object?>.of(validWire);
      nullNullable_3Wire['code'] = null;
      final nullNullable_3 = SyncCursorRejectedFailure.fromWire(
        nullNullable_3Wire,
      );
      expect(nullNullable_3.isOk, isTrue);
      expect(nullNullable_3.valueOrNull?.code, isNull);
    });
    test('seeds deterministic, list-agreeing mock fixtures', () {
      final seededOnce = SyncCursorRejectedFailureMockData.single(seed: 3);
      expect(
        seededOnce,
        equals(SyncCursorRejectedFailureMockData.single(seed: 3)),
      );
      final seededList = SyncCursorRejectedFailureMockData.list(count: 4);
      expect(seededList.length, 4);
      expect(
        seededList.elementAt(0),
        equals(SyncCursorRejectedFailureMockData.single(seed: 0)),
      );
      expect(
        seededList.elementAt(1),
        equals(SyncCursorRejectedFailureMockData.single(seed: 1)),
      );
      expect(
        seededList.elementAt(2),
        equals(SyncCursorRejectedFailureMockData.single(seed: 2)),
      );
      expect(
        seededList.elementAt(3),
        equals(SyncCursorRejectedFailureMockData.single(seed: 3)),
      );
      expect(
        SyncCursorRejectedFailureMockData.single(seed: 3),
        isNot(equals(SyncCursorRejectedFailureMockData.single(seed: 9))),
      );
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
      expect(rendered, contains('statusCode'));
      expect(rendered, contains('retryAfter'));
      expect(rendered, contains('requestUri'));
      expect(rendered, contains('reason'));
      expect(rendered, contains('vendorCode'));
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
      final lensStatusCode = NetworkFailure.resolvePath('/statusCode');
      expect(lensStatusCode, isNotNull);
      expect(lensStatusCode!.path, equals('/statusCode'));
      final lensRetryAfter = NetworkFailure.resolvePath('/retryAfter');
      expect(lensRetryAfter, isNotNull);
      expect(lensRetryAfter!.path, equals('/retryAfter'));
      final lensRequestUri = NetworkFailure.resolvePath('/requestUri');
      expect(lensRequestUri, isNotNull);
      expect(lensRequestUri!.path, equals('/requestUri'));
      final lensReason = NetworkFailure.resolvePath('/reason');
      expect(lensReason, isNotNull);
      expect(lensReason!.path, equals('/reason'));
      final lensVendorCode = NetworkFailure.resolvePath('/vendorCode');
      expect(lensVendorCode, isNotNull);
      expect(lensVendorCode!.path, equals('/vendorCode'));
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
      final updated4 = baseline.copyWith(statusCode: 204);
      expect(updated4.statusCode, equals(204));
      expect(updated4, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated4)));
      expect(updated4 != baseline, isTrue);
      expect(baseline != updated4, isTrue);
      expect(updated4.hashCode, isNot(equals(baseline.hashCode)));
      final cleared4 = updated4.copyWith(statusCode: null);
      expect(cleared4.statusCode, isNull);
      expect(cleared4 != updated4, isTrue);
      expect(cleared4, isNot(equals(updated4)));
      final updated5 = baseline.copyWith(retryAfter: Duration(seconds: 95));
      expect(updated5.retryAfter, equals(Duration(seconds: 95)));
      expect(updated5, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated5)));
      expect(updated5 != baseline, isTrue);
      expect(baseline != updated5, isTrue);
      expect(updated5.hashCode, isNot(equals(baseline.hashCode)));
      final cleared5 = updated5.copyWith(retryAfter: null);
      expect(cleared5.retryAfter, isNull);
      expect(cleared5 != updated5, isTrue);
      expect(cleared5, isNot(equals(updated5)));
      final updated6 = baseline.copyWith(
        requestUri: Uri.parse('https://example.test/b/7'),
      );
      expect(
        updated6.requestUri,
        equals(Uri.parse('https://example.test/b/7')),
      );
      expect(updated6, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated6)));
      expect(updated6 != baseline, isTrue);
      expect(baseline != updated6, isTrue);
      expect(updated6.hashCode, isNot(equals(baseline.hashCode)));
      final cleared6 = updated6.copyWith(requestUri: null);
      expect(cleared6.requestUri, isNull);
      expect(cleared6 != updated6, isTrue);
      expect(cleared6, isNot(equals(updated6)));
      final updated7 = baseline.copyWith(reason: NetworkFailureReason.tls);
      expect(updated7.reason, equals(NetworkFailureReason.tls));
      expect(updated7, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated7)));
      expect(updated7 != baseline, isTrue);
      expect(baseline != updated7, isTrue);
      expect(updated7.hashCode, isNot(equals(baseline.hashCode)));
      final cleared7 = updated7.copyWith(reason: null);
      expect(cleared7.reason, isNull);
      expect(cleared7 != updated7, isTrue);
      expect(cleared7, isNot(equals(updated7)));
      final updated8 = baseline.copyWith(vendorCode: 'vendorCode-beta-9');
      expect(updated8.vendorCode, equals('vendorCode-beta-9'));
      expect(updated8, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated8)));
      expect(updated8 != baseline, isTrue);
      expect(baseline != updated8, isTrue);
      expect(updated8.hashCode, isNot(equals(baseline.hashCode)));
      final cleared8 = updated8.copyWith(vendorCode: null);
      expect(cleared8.vendorCode, isNull);
      expect(cleared8 != updated8, isTrue);
      expect(cleared8, isNot(equals(updated8)));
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
      final bad4Wire = Map<String, Object?>.of(validWire);
      bad4Wire['statusCode'] = Object();
      final bad4 = NetworkFailure.fromWire(bad4Wire);
      expect(bad4.isOk, isFalse);
      expect(bad4, isA<BoundaryErr<NetworkFailure>>());
      expect(
        (bad4 as BoundaryErr<NetworkFailure>).violations.any(
          (FieldViolation v) =>
              v.path == '/statusCode' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad4.getOrThrow(), throwsStateError);
      final omittedNullable_4Wire = Map<String, Object?>.of(validWire);
      omittedNullable_4Wire.remove('statusCode');
      final omittedNullable_4 = NetworkFailure.fromWire(omittedNullable_4Wire);
      expect(omittedNullable_4.isOk, isTrue);
      expect(omittedNullable_4.valueOrNull?.statusCode, isNull);
      final nullNullable_4Wire = Map<String, Object?>.of(validWire);
      nullNullable_4Wire['statusCode'] = null;
      final nullNullable_4 = NetworkFailure.fromWire(nullNullable_4Wire);
      expect(nullNullable_4.isOk, isTrue);
      expect(nullNullable_4.valueOrNull?.statusCode, isNull);
      final bad5Wire = Map<String, Object?>.of(validWire);
      bad5Wire['retryAfter'] = Object();
      final bad5 = NetworkFailure.fromWire(bad5Wire);
      expect(bad5.isOk, isFalse);
      expect(bad5, isA<BoundaryErr<NetworkFailure>>());
      expect(
        (bad5 as BoundaryErr<NetworkFailure>).violations.any(
          (FieldViolation v) =>
              v.path == '/retryAfter' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad5.getOrThrow(), throwsStateError);
      final omittedNullable_5Wire = Map<String, Object?>.of(validWire);
      omittedNullable_5Wire.remove('retryAfter');
      final omittedNullable_5 = NetworkFailure.fromWire(omittedNullable_5Wire);
      expect(omittedNullable_5.isOk, isTrue);
      expect(omittedNullable_5.valueOrNull?.retryAfter, isNull);
      final nullNullable_5Wire = Map<String, Object?>.of(validWire);
      nullNullable_5Wire['retryAfter'] = null;
      final nullNullable_5 = NetworkFailure.fromWire(nullNullable_5Wire);
      expect(nullNullable_5.isOk, isTrue);
      expect(nullNullable_5.valueOrNull?.retryAfter, isNull);
      final bad6Wire = Map<String, Object?>.of(validWire);
      bad6Wire['requestUri'] = Object();
      final bad6 = NetworkFailure.fromWire(bad6Wire);
      expect(bad6.isOk, isFalse);
      expect(bad6, isA<BoundaryErr<NetworkFailure>>());
      expect(
        (bad6 as BoundaryErr<NetworkFailure>).violations.any(
          (FieldViolation v) =>
              v.path == '/requestUri' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad6.getOrThrow(), throwsStateError);
      final omittedNullable_6Wire = Map<String, Object?>.of(validWire);
      omittedNullable_6Wire.remove('requestUri');
      final omittedNullable_6 = NetworkFailure.fromWire(omittedNullable_6Wire);
      expect(omittedNullable_6.isOk, isTrue);
      expect(omittedNullable_6.valueOrNull?.requestUri, isNull);
      final nullNullable_6Wire = Map<String, Object?>.of(validWire);
      nullNullable_6Wire['requestUri'] = null;
      final nullNullable_6 = NetworkFailure.fromWire(nullNullable_6Wire);
      expect(nullNullable_6.isOk, isTrue);
      expect(nullNullable_6.valueOrNull?.requestUri, isNull);
      final bad7Wire = Map<String, Object?>.of(validWire);
      bad7Wire['reason'] = Object();
      final bad7 = NetworkFailure.fromWire(bad7Wire);
      expect(bad7.isOk, isFalse);
      expect(bad7, isA<BoundaryErr<NetworkFailure>>());
      expect(
        (bad7 as BoundaryErr<NetworkFailure>).violations.any(
          (FieldViolation v) =>
              v.path == '/reason' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad7.getOrThrow(), throwsStateError);
      final omittedNullable_7Wire = Map<String, Object?>.of(validWire);
      omittedNullable_7Wire.remove('reason');
      final omittedNullable_7 = NetworkFailure.fromWire(omittedNullable_7Wire);
      expect(omittedNullable_7.isOk, isTrue);
      expect(omittedNullable_7.valueOrNull?.reason, isNull);
      final nullNullable_7Wire = Map<String, Object?>.of(validWire);
      nullNullable_7Wire['reason'] = null;
      final nullNullable_7 = NetworkFailure.fromWire(nullNullable_7Wire);
      expect(nullNullable_7.isOk, isTrue);
      expect(nullNullable_7.valueOrNull?.reason, isNull);
      final bad8Wire = Map<String, Object?>.of(validWire);
      bad8Wire['vendorCode'] = Object();
      final bad8 = NetworkFailure.fromWire(bad8Wire);
      expect(bad8.isOk, isFalse);
      expect(bad8, isA<BoundaryErr<NetworkFailure>>());
      expect(
        (bad8 as BoundaryErr<NetworkFailure>).violations.any(
          (FieldViolation v) =>
              v.path == '/vendorCode' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad8.getOrThrow(), throwsStateError);
      final omittedNullable_8Wire = Map<String, Object?>.of(validWire);
      omittedNullable_8Wire.remove('vendorCode');
      final omittedNullable_8 = NetworkFailure.fromWire(omittedNullable_8Wire);
      expect(omittedNullable_8.isOk, isTrue);
      expect(omittedNullable_8.valueOrNull?.vendorCode, isNull);
      final nullNullable_8Wire = Map<String, Object?>.of(validWire);
      nullNullable_8Wire['vendorCode'] = null;
      final nullNullable_8 = NetworkFailure.fromWire(nullNullable_8Wire);
      expect(nullNullable_8.isOk, isTrue);
      expect(nullNullable_8.valueOrNull?.vendorCode, isNull);
    });
    test('seeds deterministic, list-agreeing mock fixtures', () {
      final seededOnce = NetworkFailureMockData.single(seed: 3);
      expect(seededOnce, equals(NetworkFailureMockData.single(seed: 3)));
      final seededList = NetworkFailureMockData.list(count: 4);
      expect(seededList.length, 4);
      expect(
        seededList.elementAt(0),
        equals(NetworkFailureMockData.single(seed: 0)),
      );
      expect(
        seededList.elementAt(1),
        equals(NetworkFailureMockData.single(seed: 1)),
      );
      expect(
        seededList.elementAt(2),
        equals(NetworkFailureMockData.single(seed: 2)),
      );
      expect(
        seededList.elementAt(3),
        equals(NetworkFailureMockData.single(seed: 3)),
      );
      expect(
        NetworkFailureMockData.single(seed: 3),
        isNot(equals(NetworkFailureMockData.single(seed: 9))),
      );
    });
  });
  group('RateLimitFailure generated contract', () {
    test('round-trips, compares structurally, and renders every field', () {
      final baseline = RateLimitFailure.fromTrusted(
        message: 'message-alpha-0',
        isRetryable: true,
      );
      final clone = RateLimitFailure.fromTrusted(
        message: 'message-alpha-0',
        isRetryable: true,
      );
      expect(baseline, equals(clone));
      expect(clone, equals(baseline));
      expect(baseline.hashCode, equals(clone.hashCode));
      expect(baseline, isNot(equals(Object())));
      expect(baseline.copyWith(), equals(baseline));
      final wire = baseline.toWire();
      final decoded = RateLimitFailure.fromWire(Map<String, Object?>.of(wire));
      expect(decoded.isOk, isTrue);
      expect(decoded.valueOrNull, equals(baseline));
      expect(decoded.getOrThrow().hashCode, equals(baseline.hashCode));
      final trusted = RateLimitFailure.fromTrusted(
        message: 'message-alpha-0',
        isRetryable: true,
      );
      expect(trusted, isA<RateLimitFailure>());
      final rendered = baseline.toString();
      expect(rendered, contains('RateLimitFailure'));
      expect(rendered, contains('message'));
      expect(rendered, contains('traceId'));
      expect(rendered, contains('isRetryable'));
      expect(rendered, contains('code'));
      expect(rendered, contains('retryAfter'));
      expect(rendered, contains('scope'));
    });
    test('resolves every declared JSON pointer', () {
      final lensMessage = RateLimitFailure.resolvePath('/message');
      expect(lensMessage, isNotNull);
      expect(lensMessage!.path, equals('/message'));
      final lensTraceId = RateLimitFailure.resolvePath('/traceId');
      expect(lensTraceId, isNotNull);
      expect(lensTraceId!.path, equals('/traceId'));
      final lensIsRetryable = RateLimitFailure.resolvePath('/isRetryable');
      expect(lensIsRetryable, isNotNull);
      expect(lensIsRetryable!.path, equals('/isRetryable'));
      final lensCode = RateLimitFailure.resolvePath('/code');
      expect(lensCode, isNotNull);
      expect(lensCode!.path, equals('/code'));
      final lensRetryAfter = RateLimitFailure.resolvePath('/retryAfter');
      expect(lensRetryAfter, isNotNull);
      expect(lensRetryAfter!.path, equals('/retryAfter'));
      final lensScope = RateLimitFailure.resolvePath('/scope');
      expect(lensScope, isNotNull);
      expect(lensScope!.path, equals('/scope'));
    });
    test('isolates every field in ==, hashCode and copyWith', () {
      final baseline = RateLimitFailure.fromTrusted(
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
      final updated4 = baseline.copyWith(retryAfter: Duration(seconds: 94));
      expect(updated4.retryAfter, equals(Duration(seconds: 94)));
      expect(updated4, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated4)));
      expect(updated4 != baseline, isTrue);
      expect(baseline != updated4, isTrue);
      expect(updated4.hashCode, isNot(equals(baseline.hashCode)));
      final cleared4 = updated4.copyWith(retryAfter: null);
      expect(cleared4.retryAfter, isNull);
      expect(cleared4 != updated4, isTrue);
      expect(cleared4, isNot(equals(updated4)));
      final updated5 = baseline.copyWith(scope: 'scope-beta-6');
      expect(updated5.scope, equals('scope-beta-6'));
      expect(updated5, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated5)));
      expect(updated5 != baseline, isTrue);
      expect(baseline != updated5, isTrue);
      expect(updated5.hashCode, isNot(equals(baseline.hashCode)));
      final cleared5 = updated5.copyWith(scope: null);
      expect(cleared5.scope, isNull);
      expect(cleared5 != updated5, isTrue);
      expect(cleared5, isNot(equals(updated5)));
    });
    test('names the offending pointer on a bad wire field', () {
      final baseline = RateLimitFailure.fromTrusted(
        message: 'message-alpha-0',
        isRetryable: true,
      );
      final validWire = baseline.toWire();
      final bad0Wire = Map<String, Object?>.of(validWire);
      bad0Wire['message'] = Object();
      final bad0 = RateLimitFailure.fromWire(bad0Wire);
      expect(bad0.isOk, isFalse);
      expect(bad0, isA<BoundaryErr<RateLimitFailure>>());
      expect(
        (bad0 as BoundaryErr<RateLimitFailure>).violations.any(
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
      final bad1 = RateLimitFailure.fromWire(bad1Wire);
      expect(bad1.isOk, isFalse);
      expect(bad1, isA<BoundaryErr<RateLimitFailure>>());
      expect(
        (bad1 as BoundaryErr<RateLimitFailure>).violations.any(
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
      final omittedNullable_1 = RateLimitFailure.fromWire(
        omittedNullable_1Wire,
      );
      expect(omittedNullable_1.isOk, isTrue);
      expect(omittedNullable_1.valueOrNull?.traceId, isNull);
      final nullNullable_1Wire = Map<String, Object?>.of(validWire);
      nullNullable_1Wire['traceId'] = null;
      final nullNullable_1 = RateLimitFailure.fromWire(nullNullable_1Wire);
      expect(nullNullable_1.isOk, isTrue);
      expect(nullNullable_1.valueOrNull?.traceId, isNull);
      final bad2Wire = Map<String, Object?>.of(validWire);
      bad2Wire['isRetryable'] = Object();
      final bad2 = RateLimitFailure.fromWire(bad2Wire);
      expect(bad2.isOk, isFalse);
      expect(bad2, isA<BoundaryErr<RateLimitFailure>>());
      expect(
        (bad2 as BoundaryErr<RateLimitFailure>).violations.any(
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
      final bad3 = RateLimitFailure.fromWire(bad3Wire);
      expect(bad3.isOk, isFalse);
      expect(bad3, isA<BoundaryErr<RateLimitFailure>>());
      expect(
        (bad3 as BoundaryErr<RateLimitFailure>).violations.any(
          (FieldViolation v) =>
              v.path == '/code' && v.expected.isNotEmpty && v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad3.getOrThrow(), throwsStateError);
      final omittedNullable_3Wire = Map<String, Object?>.of(validWire);
      omittedNullable_3Wire.remove('code');
      final omittedNullable_3 = RateLimitFailure.fromWire(
        omittedNullable_3Wire,
      );
      expect(omittedNullable_3.isOk, isTrue);
      expect(omittedNullable_3.valueOrNull?.code, isNull);
      final nullNullable_3Wire = Map<String, Object?>.of(validWire);
      nullNullable_3Wire['code'] = null;
      final nullNullable_3 = RateLimitFailure.fromWire(nullNullable_3Wire);
      expect(nullNullable_3.isOk, isTrue);
      expect(nullNullable_3.valueOrNull?.code, isNull);
      final bad4Wire = Map<String, Object?>.of(validWire);
      bad4Wire['retryAfter'] = Object();
      final bad4 = RateLimitFailure.fromWire(bad4Wire);
      expect(bad4.isOk, isFalse);
      expect(bad4, isA<BoundaryErr<RateLimitFailure>>());
      expect(
        (bad4 as BoundaryErr<RateLimitFailure>).violations.any(
          (FieldViolation v) =>
              v.path == '/retryAfter' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad4.getOrThrow(), throwsStateError);
      final omittedNullable_4Wire = Map<String, Object?>.of(validWire);
      omittedNullable_4Wire.remove('retryAfter');
      final omittedNullable_4 = RateLimitFailure.fromWire(
        omittedNullable_4Wire,
      );
      expect(omittedNullable_4.isOk, isTrue);
      expect(omittedNullable_4.valueOrNull?.retryAfter, isNull);
      final nullNullable_4Wire = Map<String, Object?>.of(validWire);
      nullNullable_4Wire['retryAfter'] = null;
      final nullNullable_4 = RateLimitFailure.fromWire(nullNullable_4Wire);
      expect(nullNullable_4.isOk, isTrue);
      expect(nullNullable_4.valueOrNull?.retryAfter, isNull);
      final bad5Wire = Map<String, Object?>.of(validWire);
      bad5Wire['scope'] = Object();
      final bad5 = RateLimitFailure.fromWire(bad5Wire);
      expect(bad5.isOk, isFalse);
      expect(bad5, isA<BoundaryErr<RateLimitFailure>>());
      expect(
        (bad5 as BoundaryErr<RateLimitFailure>).violations.any(
          (FieldViolation v) =>
              v.path == '/scope' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad5.getOrThrow(), throwsStateError);
      final omittedNullable_5Wire = Map<String, Object?>.of(validWire);
      omittedNullable_5Wire.remove('scope');
      final omittedNullable_5 = RateLimitFailure.fromWire(
        omittedNullable_5Wire,
      );
      expect(omittedNullable_5.isOk, isTrue);
      expect(omittedNullable_5.valueOrNull?.scope, isNull);
      final nullNullable_5Wire = Map<String, Object?>.of(validWire);
      nullNullable_5Wire['scope'] = null;
      final nullNullable_5 = RateLimitFailure.fromWire(nullNullable_5Wire);
      expect(nullNullable_5.isOk, isTrue);
      expect(nullNullable_5.valueOrNull?.scope, isNull);
    });
    test('seeds deterministic, list-agreeing mock fixtures', () {
      final seededOnce = RateLimitFailureMockData.single(seed: 3);
      expect(seededOnce, equals(RateLimitFailureMockData.single(seed: 3)));
      final seededList = RateLimitFailureMockData.list(count: 4);
      expect(seededList.length, 4);
      expect(
        seededList.elementAt(0),
        equals(RateLimitFailureMockData.single(seed: 0)),
      );
      expect(
        seededList.elementAt(1),
        equals(RateLimitFailureMockData.single(seed: 1)),
      );
      expect(
        seededList.elementAt(2),
        equals(RateLimitFailureMockData.single(seed: 2)),
      );
      expect(
        seededList.elementAt(3),
        equals(RateLimitFailureMockData.single(seed: 3)),
      );
      expect(
        RateLimitFailureMockData.single(seed: 3),
        isNot(equals(RateLimitFailureMockData.single(seed: 9))),
      );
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
    test('seeds deterministic, list-agreeing mock fixtures', () {
      final seededOnce = TimeoutFailureMockData.single(seed: 3);
      expect(seededOnce, equals(TimeoutFailureMockData.single(seed: 3)));
      final seededList = TimeoutFailureMockData.list(count: 4);
      expect(seededList.length, 4);
      expect(
        seededList.elementAt(0),
        equals(TimeoutFailureMockData.single(seed: 0)),
      );
      expect(
        seededList.elementAt(1),
        equals(TimeoutFailureMockData.single(seed: 1)),
      );
      expect(
        seededList.elementAt(2),
        equals(TimeoutFailureMockData.single(seed: 2)),
      );
      expect(
        seededList.elementAt(3),
        equals(TimeoutFailureMockData.single(seed: 3)),
      );
      expect(
        TimeoutFailureMockData.single(seed: 3),
        isNot(equals(TimeoutFailureMockData.single(seed: 9))),
      );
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
    test('seeds deterministic, list-agreeing mock fixtures', () {
      final seededOnce = CancelledFailureMockData.single(seed: 3);
      expect(seededOnce, equals(CancelledFailureMockData.single(seed: 3)));
      final seededList = CancelledFailureMockData.list(count: 4);
      expect(seededList.length, 4);
      expect(
        seededList.elementAt(0),
        equals(CancelledFailureMockData.single(seed: 0)),
      );
      expect(
        seededList.elementAt(1),
        equals(CancelledFailureMockData.single(seed: 1)),
      );
      expect(
        seededList.elementAt(2),
        equals(CancelledFailureMockData.single(seed: 2)),
      );
      expect(
        seededList.elementAt(3),
        equals(CancelledFailureMockData.single(seed: 3)),
      );
      expect(
        CancelledFailureMockData.single(seed: 3),
        isNot(equals(CancelledFailureMockData.single(seed: 9))),
      );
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
    test('seeds deterministic, list-agreeing mock fixtures', () {
      final seededOnce = InterruptedFailureMockData.single(seed: 3);
      expect(seededOnce, equals(InterruptedFailureMockData.single(seed: 3)));
      final seededList = InterruptedFailureMockData.list(count: 4);
      expect(seededList.length, 4);
      expect(
        seededList.elementAt(0),
        equals(InterruptedFailureMockData.single(seed: 0)),
      );
      expect(
        seededList.elementAt(1),
        equals(InterruptedFailureMockData.single(seed: 1)),
      );
      expect(
        seededList.elementAt(2),
        equals(InterruptedFailureMockData.single(seed: 2)),
      );
      expect(
        seededList.elementAt(3),
        equals(InterruptedFailureMockData.single(seed: 3)),
      );
      expect(
        InterruptedFailureMockData.single(seed: 3),
        isNot(equals(InterruptedFailureMockData.single(seed: 9))),
      );
    });
  });
  group('UnauthenticatedFailure generated contract', () {
    test('round-trips, compares structurally, and renders every field', () {
      final baseline = UnauthenticatedFailure.fromTrusted(
        message: 'message-alpha-0',
        isRetryable: true,
      );
      final clone = UnauthenticatedFailure.fromTrusted(
        message: 'message-alpha-0',
        isRetryable: true,
      );
      expect(baseline, equals(clone));
      expect(clone, equals(baseline));
      expect(baseline.hashCode, equals(clone.hashCode));
      expect(baseline, isNot(equals(Object())));
      expect(baseline.copyWith(), equals(baseline));
      final wire = baseline.toWire();
      final decoded = UnauthenticatedFailure.fromWire(
        Map<String, Object?>.of(wire),
      );
      expect(decoded.isOk, isTrue);
      expect(decoded.valueOrNull, equals(baseline));
      expect(decoded.getOrThrow().hashCode, equals(baseline.hashCode));
      final trusted = UnauthenticatedFailure.fromTrusted(
        message: 'message-alpha-0',
        isRetryable: true,
      );
      expect(trusted, isA<UnauthenticatedFailure>());
      final rendered = baseline.toString();
      expect(rendered, contains('UnauthenticatedFailure'));
      expect(rendered, contains('message'));
      expect(rendered, contains('traceId'));
      expect(rendered, contains('isRetryable'));
      expect(rendered, contains('code'));
      expect(rendered, contains('provider'));
      expect(rendered, contains('renewalHint'));
    });
    test('resolves every declared JSON pointer', () {
      final lensMessage = UnauthenticatedFailure.resolvePath('/message');
      expect(lensMessage, isNotNull);
      expect(lensMessage!.path, equals('/message'));
      final lensTraceId = UnauthenticatedFailure.resolvePath('/traceId');
      expect(lensTraceId, isNotNull);
      expect(lensTraceId!.path, equals('/traceId'));
      final lensIsRetryable = UnauthenticatedFailure.resolvePath(
        '/isRetryable',
      );
      expect(lensIsRetryable, isNotNull);
      expect(lensIsRetryable!.path, equals('/isRetryable'));
      final lensCode = UnauthenticatedFailure.resolvePath('/code');
      expect(lensCode, isNotNull);
      expect(lensCode!.path, equals('/code'));
      final lensProvider = UnauthenticatedFailure.resolvePath('/provider');
      expect(lensProvider, isNotNull);
      expect(lensProvider!.path, equals('/provider'));
      final lensRenewalHint = UnauthenticatedFailure.resolvePath(
        '/renewalHint',
      );
      expect(lensRenewalHint, isNotNull);
      expect(lensRenewalHint!.path, equals('/renewalHint'));
    });
    test('isolates every field in ==, hashCode and copyWith', () {
      final baseline = UnauthenticatedFailure.fromTrusted(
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
      final updated4 = baseline.copyWith(provider: 'provider-beta-5');
      expect(updated4.provider, equals('provider-beta-5'));
      expect(updated4, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated4)));
      expect(updated4 != baseline, isTrue);
      expect(baseline != updated4, isTrue);
      expect(updated4.hashCode, isNot(equals(baseline.hashCode)));
      final cleared4 = updated4.copyWith(provider: null);
      expect(cleared4.provider, isNull);
      expect(cleared4 != updated4, isTrue);
      expect(cleared4, isNot(equals(updated4)));
      final updated5 = baseline.copyWith(renewalHint: 'renewalHint-beta-6');
      expect(updated5.renewalHint, equals('renewalHint-beta-6'));
      expect(updated5, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated5)));
      expect(updated5 != baseline, isTrue);
      expect(baseline != updated5, isTrue);
      expect(updated5.hashCode, isNot(equals(baseline.hashCode)));
      final cleared5 = updated5.copyWith(renewalHint: null);
      expect(cleared5.renewalHint, isNull);
      expect(cleared5 != updated5, isTrue);
      expect(cleared5, isNot(equals(updated5)));
    });
    test('names the offending pointer on a bad wire field', () {
      final baseline = UnauthenticatedFailure.fromTrusted(
        message: 'message-alpha-0',
        isRetryable: true,
      );
      final validWire = baseline.toWire();
      final bad0Wire = Map<String, Object?>.of(validWire);
      bad0Wire['message'] = Object();
      final bad0 = UnauthenticatedFailure.fromWire(bad0Wire);
      expect(bad0.isOk, isFalse);
      expect(bad0, isA<BoundaryErr<UnauthenticatedFailure>>());
      expect(
        (bad0 as BoundaryErr<UnauthenticatedFailure>).violations.any(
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
      final bad1 = UnauthenticatedFailure.fromWire(bad1Wire);
      expect(bad1.isOk, isFalse);
      expect(bad1, isA<BoundaryErr<UnauthenticatedFailure>>());
      expect(
        (bad1 as BoundaryErr<UnauthenticatedFailure>).violations.any(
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
      final omittedNullable_1 = UnauthenticatedFailure.fromWire(
        omittedNullable_1Wire,
      );
      expect(omittedNullable_1.isOk, isTrue);
      expect(omittedNullable_1.valueOrNull?.traceId, isNull);
      final nullNullable_1Wire = Map<String, Object?>.of(validWire);
      nullNullable_1Wire['traceId'] = null;
      final nullNullable_1 = UnauthenticatedFailure.fromWire(
        nullNullable_1Wire,
      );
      expect(nullNullable_1.isOk, isTrue);
      expect(nullNullable_1.valueOrNull?.traceId, isNull);
      final bad2Wire = Map<String, Object?>.of(validWire);
      bad2Wire['isRetryable'] = Object();
      final bad2 = UnauthenticatedFailure.fromWire(bad2Wire);
      expect(bad2.isOk, isFalse);
      expect(bad2, isA<BoundaryErr<UnauthenticatedFailure>>());
      expect(
        (bad2 as BoundaryErr<UnauthenticatedFailure>).violations.any(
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
      final bad3 = UnauthenticatedFailure.fromWire(bad3Wire);
      expect(bad3.isOk, isFalse);
      expect(bad3, isA<BoundaryErr<UnauthenticatedFailure>>());
      expect(
        (bad3 as BoundaryErr<UnauthenticatedFailure>).violations.any(
          (FieldViolation v) =>
              v.path == '/code' && v.expected.isNotEmpty && v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad3.getOrThrow(), throwsStateError);
      final omittedNullable_3Wire = Map<String, Object?>.of(validWire);
      omittedNullable_3Wire.remove('code');
      final omittedNullable_3 = UnauthenticatedFailure.fromWire(
        omittedNullable_3Wire,
      );
      expect(omittedNullable_3.isOk, isTrue);
      expect(omittedNullable_3.valueOrNull?.code, isNull);
      final nullNullable_3Wire = Map<String, Object?>.of(validWire);
      nullNullable_3Wire['code'] = null;
      final nullNullable_3 = UnauthenticatedFailure.fromWire(
        nullNullable_3Wire,
      );
      expect(nullNullable_3.isOk, isTrue);
      expect(nullNullable_3.valueOrNull?.code, isNull);
      final bad4Wire = Map<String, Object?>.of(validWire);
      bad4Wire['provider'] = Object();
      final bad4 = UnauthenticatedFailure.fromWire(bad4Wire);
      expect(bad4.isOk, isFalse);
      expect(bad4, isA<BoundaryErr<UnauthenticatedFailure>>());
      expect(
        (bad4 as BoundaryErr<UnauthenticatedFailure>).violations.any(
          (FieldViolation v) =>
              v.path == '/provider' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad4.getOrThrow(), throwsStateError);
      final omittedNullable_4Wire = Map<String, Object?>.of(validWire);
      omittedNullable_4Wire.remove('provider');
      final omittedNullable_4 = UnauthenticatedFailure.fromWire(
        omittedNullable_4Wire,
      );
      expect(omittedNullable_4.isOk, isTrue);
      expect(omittedNullable_4.valueOrNull?.provider, isNull);
      final nullNullable_4Wire = Map<String, Object?>.of(validWire);
      nullNullable_4Wire['provider'] = null;
      final nullNullable_4 = UnauthenticatedFailure.fromWire(
        nullNullable_4Wire,
      );
      expect(nullNullable_4.isOk, isTrue);
      expect(nullNullable_4.valueOrNull?.provider, isNull);
      final bad5Wire = Map<String, Object?>.of(validWire);
      bad5Wire['renewalHint'] = Object();
      final bad5 = UnauthenticatedFailure.fromWire(bad5Wire);
      expect(bad5.isOk, isFalse);
      expect(bad5, isA<BoundaryErr<UnauthenticatedFailure>>());
      expect(
        (bad5 as BoundaryErr<UnauthenticatedFailure>).violations.any(
          (FieldViolation v) =>
              v.path == '/renewalHint' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad5.getOrThrow(), throwsStateError);
      final omittedNullable_5Wire = Map<String, Object?>.of(validWire);
      omittedNullable_5Wire.remove('renewalHint');
      final omittedNullable_5 = UnauthenticatedFailure.fromWire(
        omittedNullable_5Wire,
      );
      expect(omittedNullable_5.isOk, isTrue);
      expect(omittedNullable_5.valueOrNull?.renewalHint, isNull);
      final nullNullable_5Wire = Map<String, Object?>.of(validWire);
      nullNullable_5Wire['renewalHint'] = null;
      final nullNullable_5 = UnauthenticatedFailure.fromWire(
        nullNullable_5Wire,
      );
      expect(nullNullable_5.isOk, isTrue);
      expect(nullNullable_5.valueOrNull?.renewalHint, isNull);
    });
    test('describes every field with its own wire key and pointer', () {
      expect(UnauthenticatedFailureFields.message.name, equals('message'));
      expect(UnauthenticatedFailureFields.message.jsonKey, equals('message'));
      expect(UnauthenticatedFailureFields.message.pointer, equals('/message'));
      expect(UnauthenticatedFailureFields.traceId.name, equals('traceId'));
      expect(UnauthenticatedFailureFields.traceId.jsonKey, equals('traceId'));
      expect(UnauthenticatedFailureFields.traceId.pointer, equals('/traceId'));
      expect(
        UnauthenticatedFailureFields.isRetryable.name,
        equals('isRetryable'),
      );
      expect(
        UnauthenticatedFailureFields.isRetryable.jsonKey,
        equals('isRetryable'),
      );
      expect(
        UnauthenticatedFailureFields.isRetryable.pointer,
        equals('/isRetryable'),
      );
      expect(UnauthenticatedFailureFields.code.name, equals('code'));
      expect(UnauthenticatedFailureFields.code.jsonKey, equals('code'));
      expect(UnauthenticatedFailureFields.code.pointer, equals('/code'));
      expect(UnauthenticatedFailureFields.provider.name, equals('provider'));
      expect(UnauthenticatedFailureFields.provider.jsonKey, equals('provider'));
      expect(
        UnauthenticatedFailureFields.provider.pointer,
        equals('/provider'),
      );
      expect(
        UnauthenticatedFailureFields.renewalHint.name,
        equals('renewalHint'),
      );
      expect(
        UnauthenticatedFailureFields.renewalHint.jsonKey,
        equals('renewalHint'),
      );
      expect(
        UnauthenticatedFailureFields.renewalHint.pointer,
        equals('/renewalHint'),
      );
      expect(UnauthenticatedFailureFields.all.length, 6);
      expect(UnauthenticatedFailureFields.all.first.name, equals('message'));
      expect(
        UnauthenticatedFailureFields.all.map((f) => f.name).toSet(),
        equals(<String>{
          'message',
          'traceId',
          'isRetryable',
          'code',
          'provider',
          'renewalHint',
        }),
      );
    });
    test('seeds deterministic, list-agreeing mock fixtures', () {
      final seededOnce = UnauthenticatedFailureMockData.single(seed: 3);
      expect(
        seededOnce,
        equals(UnauthenticatedFailureMockData.single(seed: 3)),
      );
      final seededList = UnauthenticatedFailureMockData.list(count: 4);
      expect(seededList.length, 4);
      expect(
        seededList.elementAt(0),
        equals(UnauthenticatedFailureMockData.single(seed: 0)),
      );
      expect(
        seededList.elementAt(1),
        equals(UnauthenticatedFailureMockData.single(seed: 1)),
      );
      expect(
        seededList.elementAt(2),
        equals(UnauthenticatedFailureMockData.single(seed: 2)),
      );
      expect(
        seededList.elementAt(3),
        equals(UnauthenticatedFailureMockData.single(seed: 3)),
      );
      expect(
        UnauthenticatedFailureMockData.single(seed: 3),
        isNot(equals(UnauthenticatedFailureMockData.single(seed: 9))),
      );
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
  group('CompositeAbortFailure generated contract', () {
    test('round-trips, compares structurally, and renders every field', () {
      final baseline = CompositeAbortFailure.fromTrusted(
        message: 'message-alpha-0',
        isRetryable: true,
        failures: <AppFailure>[
          UnauthenticatedFailure.fromTrusted(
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
          UnauthenticatedFailure.fromTrusted(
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
          UnauthenticatedFailure.fromTrusted(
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
          UnauthenticatedFailure.fromTrusted(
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
          UnauthenticatedFailure.fromTrusted(
            message: 'message-alpha-6',
            isRetryable: true,
          ),
          UnauthenticatedFailure.fromTrusted(
            message: 'message-beta-9',
            isRetryable: false,
          ),
        ],
      );
      expect(
        updated4.failures,
        equals(<AppFailure>[
          UnauthenticatedFailure.fromTrusted(
            message: 'message-alpha-6',
            isRetryable: true,
          ),
          UnauthenticatedFailure.fromTrusted(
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
          UnauthenticatedFailure.fromTrusted(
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
    test('describes every field with its own wire key and pointer', () {
      expect(CompositeAbortFailureFields.message.name, equals('message'));
      expect(CompositeAbortFailureFields.message.jsonKey, equals('message'));
      expect(CompositeAbortFailureFields.message.pointer, equals('/message'));
      expect(CompositeAbortFailureFields.traceId.name, equals('traceId'));
      expect(CompositeAbortFailureFields.traceId.jsonKey, equals('traceId'));
      expect(CompositeAbortFailureFields.traceId.pointer, equals('/traceId'));
      expect(
        CompositeAbortFailureFields.isRetryable.name,
        equals('isRetryable'),
      );
      expect(
        CompositeAbortFailureFields.isRetryable.jsonKey,
        equals('isRetryable'),
      );
      expect(
        CompositeAbortFailureFields.isRetryable.pointer,
        equals('/isRetryable'),
      );
      expect(CompositeAbortFailureFields.code.name, equals('code'));
      expect(CompositeAbortFailureFields.code.jsonKey, equals('code'));
      expect(CompositeAbortFailureFields.code.pointer, equals('/code'));
      expect(CompositeAbortFailureFields.failures.name, equals('failures'));
      expect(CompositeAbortFailureFields.failures.jsonKey, equals('failures'));
      expect(CompositeAbortFailureFields.failures.pointer, equals('/failures'));
      expect(
        CompositeAbortFailureFields.attemptedCompensations.name,
        equals('attemptedCompensations'),
      );
      expect(
        CompositeAbortFailureFields.attemptedCompensations.jsonKey,
        equals('attemptedCompensations'),
      );
      expect(
        CompositeAbortFailureFields.attemptedCompensations.pointer,
        equals('/attemptedCompensations'),
      );
      expect(CompositeAbortFailureFields.all.length, 6);
      expect(CompositeAbortFailureFields.all.first.name, equals('message'));
      expect(
        CompositeAbortFailureFields.all.map((f) => f.name).toSet(),
        equals(<String>{
          'message',
          'traceId',
          'isRetryable',
          'code',
          'failures',
          'attemptedCompensations',
        }),
      );
    });
    test('seeds deterministic, list-agreeing mock fixtures', () {
      final seededOnce = CompositeAbortFailureMockData.single(seed: 3);
      expect(seededOnce, equals(CompositeAbortFailureMockData.single(seed: 3)));
      final seededList = CompositeAbortFailureMockData.list(count: 4);
      expect(seededList.length, 4);
      expect(
        seededList.elementAt(0),
        equals(CompositeAbortFailureMockData.single(seed: 0)),
      );
      expect(
        seededList.elementAt(1),
        equals(CompositeAbortFailureMockData.single(seed: 1)),
      );
      expect(
        seededList.elementAt(2),
        equals(CompositeAbortFailureMockData.single(seed: 2)),
      );
      expect(
        seededList.elementAt(3),
        equals(CompositeAbortFailureMockData.single(seed: 3)),
      );
      expect(
        CompositeAbortFailureMockData.single(seed: 3),
        isNot(equals(CompositeAbortFailureMockData.single(seed: 9))),
      );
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
    test('describes every field with its own wire key and pointer', () {
      expect(ConflictFailureFields.message.name, equals('message'));
      expect(ConflictFailureFields.message.jsonKey, equals('message'));
      expect(ConflictFailureFields.message.pointer, equals('/message'));
      expect(ConflictFailureFields.traceId.name, equals('traceId'));
      expect(ConflictFailureFields.traceId.jsonKey, equals('traceId'));
      expect(ConflictFailureFields.traceId.pointer, equals('/traceId'));
      expect(ConflictFailureFields.isRetryable.name, equals('isRetryable'));
      expect(ConflictFailureFields.isRetryable.jsonKey, equals('isRetryable'));
      expect(ConflictFailureFields.isRetryable.pointer, equals('/isRetryable'));
      expect(ConflictFailureFields.code.name, equals('code'));
      expect(ConflictFailureFields.code.jsonKey, equals('code'));
      expect(ConflictFailureFields.code.pointer, equals('/code'));
      expect(ConflictFailureFields.all.length, 4);
      expect(ConflictFailureFields.all.first.name, equals('message'));
      expect(
        ConflictFailureFields.all.map((f) => f.name).toSet(),
        equals(<String>{'message', 'traceId', 'isRetryable', 'code'}),
      );
    });
    test('seeds deterministic, list-agreeing mock fixtures', () {
      final seededOnce = ConflictFailureMockData.single(seed: 3);
      expect(seededOnce, equals(ConflictFailureMockData.single(seed: 3)));
      final seededList = ConflictFailureMockData.list(count: 4);
      expect(seededList.length, 4);
      expect(
        seededList.elementAt(0),
        equals(ConflictFailureMockData.single(seed: 0)),
      );
      expect(
        seededList.elementAt(1),
        equals(ConflictFailureMockData.single(seed: 1)),
      );
      expect(
        seededList.elementAt(2),
        equals(ConflictFailureMockData.single(seed: 2)),
      );
      expect(
        seededList.elementAt(3),
        equals(ConflictFailureMockData.single(seed: 3)),
      );
      expect(
        ConflictFailureMockData.single(seed: 3),
        isNot(equals(ConflictFailureMockData.single(seed: 9))),
      );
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
    test('describes every field with its own wire key and pointer', () {
      expect(NotFoundFailureFields.message.name, equals('message'));
      expect(NotFoundFailureFields.message.jsonKey, equals('message'));
      expect(NotFoundFailureFields.message.pointer, equals('/message'));
      expect(NotFoundFailureFields.traceId.name, equals('traceId'));
      expect(NotFoundFailureFields.traceId.jsonKey, equals('traceId'));
      expect(NotFoundFailureFields.traceId.pointer, equals('/traceId'));
      expect(NotFoundFailureFields.isRetryable.name, equals('isRetryable'));
      expect(NotFoundFailureFields.isRetryable.jsonKey, equals('isRetryable'));
      expect(NotFoundFailureFields.isRetryable.pointer, equals('/isRetryable'));
      expect(NotFoundFailureFields.code.name, equals('code'));
      expect(NotFoundFailureFields.code.jsonKey, equals('code'));
      expect(NotFoundFailureFields.code.pointer, equals('/code'));
      expect(NotFoundFailureFields.all.length, 4);
      expect(NotFoundFailureFields.all.first.name, equals('message'));
      expect(
        NotFoundFailureFields.all.map((f) => f.name).toSet(),
        equals(<String>{'message', 'traceId', 'isRetryable', 'code'}),
      );
    });
    test('seeds deterministic, list-agreeing mock fixtures', () {
      final seededOnce = NotFoundFailureMockData.single(seed: 3);
      expect(seededOnce, equals(NotFoundFailureMockData.single(seed: 3)));
      final seededList = NotFoundFailureMockData.list(count: 4);
      expect(seededList.length, 4);
      expect(
        seededList.elementAt(0),
        equals(NotFoundFailureMockData.single(seed: 0)),
      );
      expect(
        seededList.elementAt(1),
        equals(NotFoundFailureMockData.single(seed: 1)),
      );
      expect(
        seededList.elementAt(2),
        equals(NotFoundFailureMockData.single(seed: 2)),
      );
      expect(
        seededList.elementAt(3),
        equals(NotFoundFailureMockData.single(seed: 3)),
      );
      expect(
        NotFoundFailureMockData.single(seed: 3),
        isNot(equals(NotFoundFailureMockData.single(seed: 9))),
      );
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
    test('describes every field with its own wire key and pointer', () {
      expect(PolicyDeniedFailureFields.message.name, equals('message'));
      expect(PolicyDeniedFailureFields.message.jsonKey, equals('message'));
      expect(PolicyDeniedFailureFields.message.pointer, equals('/message'));
      expect(PolicyDeniedFailureFields.traceId.name, equals('traceId'));
      expect(PolicyDeniedFailureFields.traceId.jsonKey, equals('traceId'));
      expect(PolicyDeniedFailureFields.traceId.pointer, equals('/traceId'));
      expect(PolicyDeniedFailureFields.isRetryable.name, equals('isRetryable'));
      expect(
        PolicyDeniedFailureFields.isRetryable.jsonKey,
        equals('isRetryable'),
      );
      expect(
        PolicyDeniedFailureFields.isRetryable.pointer,
        equals('/isRetryable'),
      );
      expect(PolicyDeniedFailureFields.code.name, equals('code'));
      expect(PolicyDeniedFailureFields.code.jsonKey, equals('code'));
      expect(PolicyDeniedFailureFields.code.pointer, equals('/code'));
      expect(PolicyDeniedFailureFields.all.length, 4);
      expect(PolicyDeniedFailureFields.all.first.name, equals('message'));
      expect(
        PolicyDeniedFailureFields.all.map((f) => f.name).toSet(),
        equals(<String>{'message', 'traceId', 'isRetryable', 'code'}),
      );
    });
    test('seeds deterministic, list-agreeing mock fixtures', () {
      final seededOnce = PolicyDeniedFailureMockData.single(seed: 3);
      expect(seededOnce, equals(PolicyDeniedFailureMockData.single(seed: 3)));
      final seededList = PolicyDeniedFailureMockData.list(count: 4);
      expect(seededList.length, 4);
      expect(
        seededList.elementAt(0),
        equals(PolicyDeniedFailureMockData.single(seed: 0)),
      );
      expect(
        seededList.elementAt(1),
        equals(PolicyDeniedFailureMockData.single(seed: 1)),
      );
      expect(
        seededList.elementAt(2),
        equals(PolicyDeniedFailureMockData.single(seed: 2)),
      );
      expect(
        seededList.elementAt(3),
        equals(PolicyDeniedFailureMockData.single(seed: 3)),
      );
      expect(
        PolicyDeniedFailureMockData.single(seed: 3),
        isNot(equals(PolicyDeniedFailureMockData.single(seed: 9))),
      );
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
    test('describes every field with its own wire key and pointer', () {
      expect(StorageFailureFields.message.name, equals('message'));
      expect(StorageFailureFields.message.jsonKey, equals('message'));
      expect(StorageFailureFields.message.pointer, equals('/message'));
      expect(StorageFailureFields.traceId.name, equals('traceId'));
      expect(StorageFailureFields.traceId.jsonKey, equals('traceId'));
      expect(StorageFailureFields.traceId.pointer, equals('/traceId'));
      expect(StorageFailureFields.isRetryable.name, equals('isRetryable'));
      expect(StorageFailureFields.isRetryable.jsonKey, equals('isRetryable'));
      expect(StorageFailureFields.isRetryable.pointer, equals('/isRetryable'));
      expect(StorageFailureFields.code.name, equals('code'));
      expect(StorageFailureFields.code.jsonKey, equals('code'));
      expect(StorageFailureFields.code.pointer, equals('/code'));
      expect(StorageFailureFields.all.length, 4);
      expect(StorageFailureFields.all.first.name, equals('message'));
      expect(
        StorageFailureFields.all.map((f) => f.name).toSet(),
        equals(<String>{'message', 'traceId', 'isRetryable', 'code'}),
      );
    });
    test('seeds deterministic, list-agreeing mock fixtures', () {
      final seededOnce = StorageFailureMockData.single(seed: 3);
      expect(seededOnce, equals(StorageFailureMockData.single(seed: 3)));
      final seededList = StorageFailureMockData.list(count: 4);
      expect(seededList.length, 4);
      expect(
        seededList.elementAt(0),
        equals(StorageFailureMockData.single(seed: 0)),
      );
      expect(
        seededList.elementAt(1),
        equals(StorageFailureMockData.single(seed: 1)),
      );
      expect(
        seededList.elementAt(2),
        equals(StorageFailureMockData.single(seed: 2)),
      );
      expect(
        seededList.elementAt(3),
        equals(StorageFailureMockData.single(seed: 3)),
      );
      expect(
        StorageFailureMockData.single(seed: 3),
        isNot(equals(StorageFailureMockData.single(seed: 9))),
      );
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
    test('describes every field with its own wire key and pointer', () {
      expect(UnexpectedFailureFields.message.name, equals('message'));
      expect(UnexpectedFailureFields.message.jsonKey, equals('message'));
      expect(UnexpectedFailureFields.message.pointer, equals('/message'));
      expect(UnexpectedFailureFields.traceId.name, equals('traceId'));
      expect(UnexpectedFailureFields.traceId.jsonKey, equals('traceId'));
      expect(UnexpectedFailureFields.traceId.pointer, equals('/traceId'));
      expect(UnexpectedFailureFields.isRetryable.name, equals('isRetryable'));
      expect(
        UnexpectedFailureFields.isRetryable.jsonKey,
        equals('isRetryable'),
      );
      expect(
        UnexpectedFailureFields.isRetryable.pointer,
        equals('/isRetryable'),
      );
      expect(UnexpectedFailureFields.code.name, equals('code'));
      expect(UnexpectedFailureFields.code.jsonKey, equals('code'));
      expect(UnexpectedFailureFields.code.pointer, equals('/code'));
      expect(UnexpectedFailureFields.all.length, 4);
      expect(UnexpectedFailureFields.all.first.name, equals('message'));
      expect(
        UnexpectedFailureFields.all.map((f) => f.name).toSet(),
        equals(<String>{'message', 'traceId', 'isRetryable', 'code'}),
      );
    });
    test('seeds deterministic, list-agreeing mock fixtures', () {
      final seededOnce = UnexpectedFailureMockData.single(seed: 3);
      expect(seededOnce, equals(UnexpectedFailureMockData.single(seed: 3)));
      final seededList = UnexpectedFailureMockData.list(count: 4);
      expect(seededList.length, 4);
      expect(
        seededList.elementAt(0),
        equals(UnexpectedFailureMockData.single(seed: 0)),
      );
      expect(
        seededList.elementAt(1),
        equals(UnexpectedFailureMockData.single(seed: 1)),
      );
      expect(
        seededList.elementAt(2),
        equals(UnexpectedFailureMockData.single(seed: 2)),
      );
      expect(
        seededList.elementAt(3),
        equals(UnexpectedFailureMockData.single(seed: 3)),
      );
      expect(
        UnexpectedFailureMockData.single(seed: 3),
        isNot(equals(UnexpectedFailureMockData.single(seed: 9))),
      );
    });
  });
  group('SyncCursorRejectedFailure generated contract', () {
    test('round-trips, compares structurally, and renders every field', () {
      final baseline = SyncCursorRejectedFailure.fromTrusted(
        message: 'message-alpha-0',
        isRetryable: true,
      );
      final clone = SyncCursorRejectedFailure.fromTrusted(
        message: 'message-alpha-0',
        isRetryable: true,
      );
      expect(baseline, equals(clone));
      expect(clone, equals(baseline));
      expect(baseline.hashCode, equals(clone.hashCode));
      expect(baseline, isNot(equals(Object())));
      expect(baseline.copyWith(), equals(baseline));
      final wire = baseline.toWire();
      final decoded = SyncCursorRejectedFailure.fromWire(
        Map<String, Object?>.of(wire),
      );
      expect(decoded.isOk, isTrue);
      expect(decoded.valueOrNull, equals(baseline));
      expect(decoded.getOrThrow().hashCode, equals(baseline.hashCode));
      final trusted = SyncCursorRejectedFailure.fromTrusted(
        message: 'message-alpha-0',
        isRetryable: true,
      );
      expect(trusted, isA<SyncCursorRejectedFailure>());
      final rendered = baseline.toString();
      expect(rendered, contains('SyncCursorRejectedFailure'));
      expect(rendered, contains('message'));
      expect(rendered, contains('traceId'));
      expect(rendered, contains('isRetryable'));
      expect(rendered, contains('code'));
    });
    test('resolves every declared JSON pointer', () {
      final lensMessage = SyncCursorRejectedFailure.resolvePath('/message');
      expect(lensMessage, isNotNull);
      expect(lensMessage!.path, equals('/message'));
      final lensTraceId = SyncCursorRejectedFailure.resolvePath('/traceId');
      expect(lensTraceId, isNotNull);
      expect(lensTraceId!.path, equals('/traceId'));
      final lensIsRetryable = SyncCursorRejectedFailure.resolvePath(
        '/isRetryable',
      );
      expect(lensIsRetryable, isNotNull);
      expect(lensIsRetryable!.path, equals('/isRetryable'));
      final lensCode = SyncCursorRejectedFailure.resolvePath('/code');
      expect(lensCode, isNotNull);
      expect(lensCode!.path, equals('/code'));
    });
    test('isolates every field in ==, hashCode and copyWith', () {
      final baseline = SyncCursorRejectedFailure.fromTrusted(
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
      final baseline = SyncCursorRejectedFailure.fromTrusted(
        message: 'message-alpha-0',
        isRetryable: true,
      );
      final validWire = baseline.toWire();
      final bad0Wire = Map<String, Object?>.of(validWire);
      bad0Wire['message'] = Object();
      final bad0 = SyncCursorRejectedFailure.fromWire(bad0Wire);
      expect(bad0.isOk, isFalse);
      expect(bad0, isA<BoundaryErr<SyncCursorRejectedFailure>>());
      expect(
        (bad0 as BoundaryErr<SyncCursorRejectedFailure>).violations.any(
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
      final bad1 = SyncCursorRejectedFailure.fromWire(bad1Wire);
      expect(bad1.isOk, isFalse);
      expect(bad1, isA<BoundaryErr<SyncCursorRejectedFailure>>());
      expect(
        (bad1 as BoundaryErr<SyncCursorRejectedFailure>).violations.any(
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
      final omittedNullable_1 = SyncCursorRejectedFailure.fromWire(
        omittedNullable_1Wire,
      );
      expect(omittedNullable_1.isOk, isTrue);
      expect(omittedNullable_1.valueOrNull?.traceId, isNull);
      final nullNullable_1Wire = Map<String, Object?>.of(validWire);
      nullNullable_1Wire['traceId'] = null;
      final nullNullable_1 = SyncCursorRejectedFailure.fromWire(
        nullNullable_1Wire,
      );
      expect(nullNullable_1.isOk, isTrue);
      expect(nullNullable_1.valueOrNull?.traceId, isNull);
      final bad2Wire = Map<String, Object?>.of(validWire);
      bad2Wire['isRetryable'] = Object();
      final bad2 = SyncCursorRejectedFailure.fromWire(bad2Wire);
      expect(bad2.isOk, isFalse);
      expect(bad2, isA<BoundaryErr<SyncCursorRejectedFailure>>());
      expect(
        (bad2 as BoundaryErr<SyncCursorRejectedFailure>).violations.any(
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
      final bad3 = SyncCursorRejectedFailure.fromWire(bad3Wire);
      expect(bad3.isOk, isFalse);
      expect(bad3, isA<BoundaryErr<SyncCursorRejectedFailure>>());
      expect(
        (bad3 as BoundaryErr<SyncCursorRejectedFailure>).violations.any(
          (FieldViolation v) =>
              v.path == '/code' && v.expected.isNotEmpty && v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad3.getOrThrow(), throwsStateError);
      final omittedNullable_3Wire = Map<String, Object?>.of(validWire);
      omittedNullable_3Wire.remove('code');
      final omittedNullable_3 = SyncCursorRejectedFailure.fromWire(
        omittedNullable_3Wire,
      );
      expect(omittedNullable_3.isOk, isTrue);
      expect(omittedNullable_3.valueOrNull?.code, isNull);
      final nullNullable_3Wire = Map<String, Object?>.of(validWire);
      nullNullable_3Wire['code'] = null;
      final nullNullable_3 = SyncCursorRejectedFailure.fromWire(
        nullNullable_3Wire,
      );
      expect(nullNullable_3.isOk, isTrue);
      expect(nullNullable_3.valueOrNull?.code, isNull);
    });
    test('describes every field with its own wire key and pointer', () {
      expect(SyncCursorRejectedFailureFields.message.name, equals('message'));
      expect(
        SyncCursorRejectedFailureFields.message.jsonKey,
        equals('message'),
      );
      expect(
        SyncCursorRejectedFailureFields.message.pointer,
        equals('/message'),
      );
      expect(SyncCursorRejectedFailureFields.traceId.name, equals('traceId'));
      expect(
        SyncCursorRejectedFailureFields.traceId.jsonKey,
        equals('traceId'),
      );
      expect(
        SyncCursorRejectedFailureFields.traceId.pointer,
        equals('/traceId'),
      );
      expect(
        SyncCursorRejectedFailureFields.isRetryable.name,
        equals('isRetryable'),
      );
      expect(
        SyncCursorRejectedFailureFields.isRetryable.jsonKey,
        equals('isRetryable'),
      );
      expect(
        SyncCursorRejectedFailureFields.isRetryable.pointer,
        equals('/isRetryable'),
      );
      expect(SyncCursorRejectedFailureFields.code.name, equals('code'));
      expect(SyncCursorRejectedFailureFields.code.jsonKey, equals('code'));
      expect(SyncCursorRejectedFailureFields.code.pointer, equals('/code'));
      expect(SyncCursorRejectedFailureFields.all.length, 4);
      expect(SyncCursorRejectedFailureFields.all.first.name, equals('message'));
      expect(
        SyncCursorRejectedFailureFields.all.map((f) => f.name).toSet(),
        equals(<String>{'message', 'traceId', 'isRetryable', 'code'}),
      );
    });
    test('seeds deterministic, list-agreeing mock fixtures', () {
      final seededOnce = SyncCursorRejectedFailureMockData.single(seed: 3);
      expect(
        seededOnce,
        equals(SyncCursorRejectedFailureMockData.single(seed: 3)),
      );
      final seededList = SyncCursorRejectedFailureMockData.list(count: 4);
      expect(seededList.length, 4);
      expect(
        seededList.elementAt(0),
        equals(SyncCursorRejectedFailureMockData.single(seed: 0)),
      );
      expect(
        seededList.elementAt(1),
        equals(SyncCursorRejectedFailureMockData.single(seed: 1)),
      );
      expect(
        seededList.elementAt(2),
        equals(SyncCursorRejectedFailureMockData.single(seed: 2)),
      );
      expect(
        seededList.elementAt(3),
        equals(SyncCursorRejectedFailureMockData.single(seed: 3)),
      );
      expect(
        SyncCursorRejectedFailureMockData.single(seed: 3),
        isNot(equals(SyncCursorRejectedFailureMockData.single(seed: 9))),
      );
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
      expect(rendered, contains('statusCode'));
      expect(rendered, contains('retryAfter'));
      expect(rendered, contains('requestUri'));
      expect(rendered, contains('reason'));
      expect(rendered, contains('vendorCode'));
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
      final lensStatusCode = NetworkFailure.resolvePath('/statusCode');
      expect(lensStatusCode, isNotNull);
      expect(lensStatusCode!.path, equals('/statusCode'));
      final lensRetryAfter = NetworkFailure.resolvePath('/retryAfter');
      expect(lensRetryAfter, isNotNull);
      expect(lensRetryAfter!.path, equals('/retryAfter'));
      final lensRequestUri = NetworkFailure.resolvePath('/requestUri');
      expect(lensRequestUri, isNotNull);
      expect(lensRequestUri!.path, equals('/requestUri'));
      final lensReason = NetworkFailure.resolvePath('/reason');
      expect(lensReason, isNotNull);
      expect(lensReason!.path, equals('/reason'));
      final lensVendorCode = NetworkFailure.resolvePath('/vendorCode');
      expect(lensVendorCode, isNotNull);
      expect(lensVendorCode!.path, equals('/vendorCode'));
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
      final updated4 = baseline.copyWith(statusCode: 204);
      expect(updated4.statusCode, equals(204));
      expect(updated4, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated4)));
      expect(updated4 != baseline, isTrue);
      expect(baseline != updated4, isTrue);
      expect(updated4.hashCode, isNot(equals(baseline.hashCode)));
      final cleared4 = updated4.copyWith(statusCode: null);
      expect(cleared4.statusCode, isNull);
      expect(cleared4 != updated4, isTrue);
      expect(cleared4, isNot(equals(updated4)));
      final updated5 = baseline.copyWith(retryAfter: Duration(seconds: 95));
      expect(updated5.retryAfter, equals(Duration(seconds: 95)));
      expect(updated5, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated5)));
      expect(updated5 != baseline, isTrue);
      expect(baseline != updated5, isTrue);
      expect(updated5.hashCode, isNot(equals(baseline.hashCode)));
      final cleared5 = updated5.copyWith(retryAfter: null);
      expect(cleared5.retryAfter, isNull);
      expect(cleared5 != updated5, isTrue);
      expect(cleared5, isNot(equals(updated5)));
      final updated6 = baseline.copyWith(
        requestUri: Uri.parse('https://example.test/b/7'),
      );
      expect(
        updated6.requestUri,
        equals(Uri.parse('https://example.test/b/7')),
      );
      expect(updated6, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated6)));
      expect(updated6 != baseline, isTrue);
      expect(baseline != updated6, isTrue);
      expect(updated6.hashCode, isNot(equals(baseline.hashCode)));
      final cleared6 = updated6.copyWith(requestUri: null);
      expect(cleared6.requestUri, isNull);
      expect(cleared6 != updated6, isTrue);
      expect(cleared6, isNot(equals(updated6)));
      final updated7 = baseline.copyWith(reason: NetworkFailureReason.tls);
      expect(updated7.reason, equals(NetworkFailureReason.tls));
      expect(updated7, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated7)));
      expect(updated7 != baseline, isTrue);
      expect(baseline != updated7, isTrue);
      expect(updated7.hashCode, isNot(equals(baseline.hashCode)));
      final cleared7 = updated7.copyWith(reason: null);
      expect(cleared7.reason, isNull);
      expect(cleared7 != updated7, isTrue);
      expect(cleared7, isNot(equals(updated7)));
      final updated8 = baseline.copyWith(vendorCode: 'vendorCode-beta-9');
      expect(updated8.vendorCode, equals('vendorCode-beta-9'));
      expect(updated8, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated8)));
      expect(updated8 != baseline, isTrue);
      expect(baseline != updated8, isTrue);
      expect(updated8.hashCode, isNot(equals(baseline.hashCode)));
      final cleared8 = updated8.copyWith(vendorCode: null);
      expect(cleared8.vendorCode, isNull);
      expect(cleared8 != updated8, isTrue);
      expect(cleared8, isNot(equals(updated8)));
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
      final bad4Wire = Map<String, Object?>.of(validWire);
      bad4Wire['statusCode'] = Object();
      final bad4 = NetworkFailure.fromWire(bad4Wire);
      expect(bad4.isOk, isFalse);
      expect(bad4, isA<BoundaryErr<NetworkFailure>>());
      expect(
        (bad4 as BoundaryErr<NetworkFailure>).violations.any(
          (FieldViolation v) =>
              v.path == '/statusCode' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad4.getOrThrow(), throwsStateError);
      final omittedNullable_4Wire = Map<String, Object?>.of(validWire);
      omittedNullable_4Wire.remove('statusCode');
      final omittedNullable_4 = NetworkFailure.fromWire(omittedNullable_4Wire);
      expect(omittedNullable_4.isOk, isTrue);
      expect(omittedNullable_4.valueOrNull?.statusCode, isNull);
      final nullNullable_4Wire = Map<String, Object?>.of(validWire);
      nullNullable_4Wire['statusCode'] = null;
      final nullNullable_4 = NetworkFailure.fromWire(nullNullable_4Wire);
      expect(nullNullable_4.isOk, isTrue);
      expect(nullNullable_4.valueOrNull?.statusCode, isNull);
      final bad5Wire = Map<String, Object?>.of(validWire);
      bad5Wire['retryAfter'] = Object();
      final bad5 = NetworkFailure.fromWire(bad5Wire);
      expect(bad5.isOk, isFalse);
      expect(bad5, isA<BoundaryErr<NetworkFailure>>());
      expect(
        (bad5 as BoundaryErr<NetworkFailure>).violations.any(
          (FieldViolation v) =>
              v.path == '/retryAfter' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad5.getOrThrow(), throwsStateError);
      final omittedNullable_5Wire = Map<String, Object?>.of(validWire);
      omittedNullable_5Wire.remove('retryAfter');
      final omittedNullable_5 = NetworkFailure.fromWire(omittedNullable_5Wire);
      expect(omittedNullable_5.isOk, isTrue);
      expect(omittedNullable_5.valueOrNull?.retryAfter, isNull);
      final nullNullable_5Wire = Map<String, Object?>.of(validWire);
      nullNullable_5Wire['retryAfter'] = null;
      final nullNullable_5 = NetworkFailure.fromWire(nullNullable_5Wire);
      expect(nullNullable_5.isOk, isTrue);
      expect(nullNullable_5.valueOrNull?.retryAfter, isNull);
      final bad6Wire = Map<String, Object?>.of(validWire);
      bad6Wire['requestUri'] = Object();
      final bad6 = NetworkFailure.fromWire(bad6Wire);
      expect(bad6.isOk, isFalse);
      expect(bad6, isA<BoundaryErr<NetworkFailure>>());
      expect(
        (bad6 as BoundaryErr<NetworkFailure>).violations.any(
          (FieldViolation v) =>
              v.path == '/requestUri' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad6.getOrThrow(), throwsStateError);
      final omittedNullable_6Wire = Map<String, Object?>.of(validWire);
      omittedNullable_6Wire.remove('requestUri');
      final omittedNullable_6 = NetworkFailure.fromWire(omittedNullable_6Wire);
      expect(omittedNullable_6.isOk, isTrue);
      expect(omittedNullable_6.valueOrNull?.requestUri, isNull);
      final nullNullable_6Wire = Map<String, Object?>.of(validWire);
      nullNullable_6Wire['requestUri'] = null;
      final nullNullable_6 = NetworkFailure.fromWire(nullNullable_6Wire);
      expect(nullNullable_6.isOk, isTrue);
      expect(nullNullable_6.valueOrNull?.requestUri, isNull);
      final bad7Wire = Map<String, Object?>.of(validWire);
      bad7Wire['reason'] = Object();
      final bad7 = NetworkFailure.fromWire(bad7Wire);
      expect(bad7.isOk, isFalse);
      expect(bad7, isA<BoundaryErr<NetworkFailure>>());
      expect(
        (bad7 as BoundaryErr<NetworkFailure>).violations.any(
          (FieldViolation v) =>
              v.path == '/reason' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad7.getOrThrow(), throwsStateError);
      final omittedNullable_7Wire = Map<String, Object?>.of(validWire);
      omittedNullable_7Wire.remove('reason');
      final omittedNullable_7 = NetworkFailure.fromWire(omittedNullable_7Wire);
      expect(omittedNullable_7.isOk, isTrue);
      expect(omittedNullable_7.valueOrNull?.reason, isNull);
      final nullNullable_7Wire = Map<String, Object?>.of(validWire);
      nullNullable_7Wire['reason'] = null;
      final nullNullable_7 = NetworkFailure.fromWire(nullNullable_7Wire);
      expect(nullNullable_7.isOk, isTrue);
      expect(nullNullable_7.valueOrNull?.reason, isNull);
      final bad8Wire = Map<String, Object?>.of(validWire);
      bad8Wire['vendorCode'] = Object();
      final bad8 = NetworkFailure.fromWire(bad8Wire);
      expect(bad8.isOk, isFalse);
      expect(bad8, isA<BoundaryErr<NetworkFailure>>());
      expect(
        (bad8 as BoundaryErr<NetworkFailure>).violations.any(
          (FieldViolation v) =>
              v.path == '/vendorCode' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad8.getOrThrow(), throwsStateError);
      final omittedNullable_8Wire = Map<String, Object?>.of(validWire);
      omittedNullable_8Wire.remove('vendorCode');
      final omittedNullable_8 = NetworkFailure.fromWire(omittedNullable_8Wire);
      expect(omittedNullable_8.isOk, isTrue);
      expect(omittedNullable_8.valueOrNull?.vendorCode, isNull);
      final nullNullable_8Wire = Map<String, Object?>.of(validWire);
      nullNullable_8Wire['vendorCode'] = null;
      final nullNullable_8 = NetworkFailure.fromWire(nullNullable_8Wire);
      expect(nullNullable_8.isOk, isTrue);
      expect(nullNullable_8.valueOrNull?.vendorCode, isNull);
    });
    test('describes every field with its own wire key and pointer', () {
      expect(NetworkFailureFields.message.name, equals('message'));
      expect(NetworkFailureFields.message.jsonKey, equals('message'));
      expect(NetworkFailureFields.message.pointer, equals('/message'));
      expect(NetworkFailureFields.traceId.name, equals('traceId'));
      expect(NetworkFailureFields.traceId.jsonKey, equals('traceId'));
      expect(NetworkFailureFields.traceId.pointer, equals('/traceId'));
      expect(NetworkFailureFields.isRetryable.name, equals('isRetryable'));
      expect(NetworkFailureFields.isRetryable.jsonKey, equals('isRetryable'));
      expect(NetworkFailureFields.isRetryable.pointer, equals('/isRetryable'));
      expect(NetworkFailureFields.code.name, equals('code'));
      expect(NetworkFailureFields.code.jsonKey, equals('code'));
      expect(NetworkFailureFields.code.pointer, equals('/code'));
      expect(NetworkFailureFields.statusCode.name, equals('statusCode'));
      expect(NetworkFailureFields.statusCode.jsonKey, equals('statusCode'));
      expect(NetworkFailureFields.statusCode.pointer, equals('/statusCode'));
      expect(NetworkFailureFields.retryAfter.name, equals('retryAfter'));
      expect(NetworkFailureFields.retryAfter.jsonKey, equals('retryAfter'));
      expect(NetworkFailureFields.retryAfter.pointer, equals('/retryAfter'));
      expect(NetworkFailureFields.requestUri.name, equals('requestUri'));
      expect(NetworkFailureFields.requestUri.jsonKey, equals('requestUri'));
      expect(NetworkFailureFields.requestUri.pointer, equals('/requestUri'));
      expect(NetworkFailureFields.reason.name, equals('reason'));
      expect(NetworkFailureFields.reason.jsonKey, equals('reason'));
      expect(NetworkFailureFields.reason.pointer, equals('/reason'));
      expect(NetworkFailureFields.vendorCode.name, equals('vendorCode'));
      expect(NetworkFailureFields.vendorCode.jsonKey, equals('vendorCode'));
      expect(NetworkFailureFields.vendorCode.pointer, equals('/vendorCode'));
      expect(NetworkFailureFields.all.length, 9);
      expect(NetworkFailureFields.all.first.name, equals('message'));
      expect(
        NetworkFailureFields.all.map((f) => f.name).toSet(),
        equals(<String>{
          'message',
          'traceId',
          'isRetryable',
          'code',
          'statusCode',
          'retryAfter',
          'requestUri',
          'reason',
          'vendorCode',
        }),
      );
    });
    test('seeds deterministic, list-agreeing mock fixtures', () {
      final seededOnce = NetworkFailureMockData.single(seed: 3);
      expect(seededOnce, equals(NetworkFailureMockData.single(seed: 3)));
      final seededList = NetworkFailureMockData.list(count: 4);
      expect(seededList.length, 4);
      expect(
        seededList.elementAt(0),
        equals(NetworkFailureMockData.single(seed: 0)),
      );
      expect(
        seededList.elementAt(1),
        equals(NetworkFailureMockData.single(seed: 1)),
      );
      expect(
        seededList.elementAt(2),
        equals(NetworkFailureMockData.single(seed: 2)),
      );
      expect(
        seededList.elementAt(3),
        equals(NetworkFailureMockData.single(seed: 3)),
      );
      expect(
        NetworkFailureMockData.single(seed: 3),
        isNot(equals(NetworkFailureMockData.single(seed: 9))),
      );
    });
  });
  group('RateLimitFailure generated contract', () {
    test('round-trips, compares structurally, and renders every field', () {
      final baseline = RateLimitFailure.fromTrusted(
        message: 'message-alpha-0',
        isRetryable: true,
      );
      final clone = RateLimitFailure.fromTrusted(
        message: 'message-alpha-0',
        isRetryable: true,
      );
      expect(baseline, equals(clone));
      expect(clone, equals(baseline));
      expect(baseline.hashCode, equals(clone.hashCode));
      expect(baseline, isNot(equals(Object())));
      expect(baseline.copyWith(), equals(baseline));
      final wire = baseline.toWire();
      final decoded = RateLimitFailure.fromWire(Map<String, Object?>.of(wire));
      expect(decoded.isOk, isTrue);
      expect(decoded.valueOrNull, equals(baseline));
      expect(decoded.getOrThrow().hashCode, equals(baseline.hashCode));
      final trusted = RateLimitFailure.fromTrusted(
        message: 'message-alpha-0',
        isRetryable: true,
      );
      expect(trusted, isA<RateLimitFailure>());
      final rendered = baseline.toString();
      expect(rendered, contains('RateLimitFailure'));
      expect(rendered, contains('message'));
      expect(rendered, contains('traceId'));
      expect(rendered, contains('isRetryable'));
      expect(rendered, contains('code'));
      expect(rendered, contains('retryAfter'));
      expect(rendered, contains('scope'));
    });
    test('resolves every declared JSON pointer', () {
      final lensMessage = RateLimitFailure.resolvePath('/message');
      expect(lensMessage, isNotNull);
      expect(lensMessage!.path, equals('/message'));
      final lensTraceId = RateLimitFailure.resolvePath('/traceId');
      expect(lensTraceId, isNotNull);
      expect(lensTraceId!.path, equals('/traceId'));
      final lensIsRetryable = RateLimitFailure.resolvePath('/isRetryable');
      expect(lensIsRetryable, isNotNull);
      expect(lensIsRetryable!.path, equals('/isRetryable'));
      final lensCode = RateLimitFailure.resolvePath('/code');
      expect(lensCode, isNotNull);
      expect(lensCode!.path, equals('/code'));
      final lensRetryAfter = RateLimitFailure.resolvePath('/retryAfter');
      expect(lensRetryAfter, isNotNull);
      expect(lensRetryAfter!.path, equals('/retryAfter'));
      final lensScope = RateLimitFailure.resolvePath('/scope');
      expect(lensScope, isNotNull);
      expect(lensScope!.path, equals('/scope'));
    });
    test('isolates every field in ==, hashCode and copyWith', () {
      final baseline = RateLimitFailure.fromTrusted(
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
      final updated4 = baseline.copyWith(retryAfter: Duration(seconds: 94));
      expect(updated4.retryAfter, equals(Duration(seconds: 94)));
      expect(updated4, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated4)));
      expect(updated4 != baseline, isTrue);
      expect(baseline != updated4, isTrue);
      expect(updated4.hashCode, isNot(equals(baseline.hashCode)));
      final cleared4 = updated4.copyWith(retryAfter: null);
      expect(cleared4.retryAfter, isNull);
      expect(cleared4 != updated4, isTrue);
      expect(cleared4, isNot(equals(updated4)));
      final updated5 = baseline.copyWith(scope: 'scope-beta-6');
      expect(updated5.scope, equals('scope-beta-6'));
      expect(updated5, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated5)));
      expect(updated5 != baseline, isTrue);
      expect(baseline != updated5, isTrue);
      expect(updated5.hashCode, isNot(equals(baseline.hashCode)));
      final cleared5 = updated5.copyWith(scope: null);
      expect(cleared5.scope, isNull);
      expect(cleared5 != updated5, isTrue);
      expect(cleared5, isNot(equals(updated5)));
    });
    test('names the offending pointer on a bad wire field', () {
      final baseline = RateLimitFailure.fromTrusted(
        message: 'message-alpha-0',
        isRetryable: true,
      );
      final validWire = baseline.toWire();
      final bad0Wire = Map<String, Object?>.of(validWire);
      bad0Wire['message'] = Object();
      final bad0 = RateLimitFailure.fromWire(bad0Wire);
      expect(bad0.isOk, isFalse);
      expect(bad0, isA<BoundaryErr<RateLimitFailure>>());
      expect(
        (bad0 as BoundaryErr<RateLimitFailure>).violations.any(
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
      final bad1 = RateLimitFailure.fromWire(bad1Wire);
      expect(bad1.isOk, isFalse);
      expect(bad1, isA<BoundaryErr<RateLimitFailure>>());
      expect(
        (bad1 as BoundaryErr<RateLimitFailure>).violations.any(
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
      final omittedNullable_1 = RateLimitFailure.fromWire(
        omittedNullable_1Wire,
      );
      expect(omittedNullable_1.isOk, isTrue);
      expect(omittedNullable_1.valueOrNull?.traceId, isNull);
      final nullNullable_1Wire = Map<String, Object?>.of(validWire);
      nullNullable_1Wire['traceId'] = null;
      final nullNullable_1 = RateLimitFailure.fromWire(nullNullable_1Wire);
      expect(nullNullable_1.isOk, isTrue);
      expect(nullNullable_1.valueOrNull?.traceId, isNull);
      final bad2Wire = Map<String, Object?>.of(validWire);
      bad2Wire['isRetryable'] = Object();
      final bad2 = RateLimitFailure.fromWire(bad2Wire);
      expect(bad2.isOk, isFalse);
      expect(bad2, isA<BoundaryErr<RateLimitFailure>>());
      expect(
        (bad2 as BoundaryErr<RateLimitFailure>).violations.any(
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
      final bad3 = RateLimitFailure.fromWire(bad3Wire);
      expect(bad3.isOk, isFalse);
      expect(bad3, isA<BoundaryErr<RateLimitFailure>>());
      expect(
        (bad3 as BoundaryErr<RateLimitFailure>).violations.any(
          (FieldViolation v) =>
              v.path == '/code' && v.expected.isNotEmpty && v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad3.getOrThrow(), throwsStateError);
      final omittedNullable_3Wire = Map<String, Object?>.of(validWire);
      omittedNullable_3Wire.remove('code');
      final omittedNullable_3 = RateLimitFailure.fromWire(
        omittedNullable_3Wire,
      );
      expect(omittedNullable_3.isOk, isTrue);
      expect(omittedNullable_3.valueOrNull?.code, isNull);
      final nullNullable_3Wire = Map<String, Object?>.of(validWire);
      nullNullable_3Wire['code'] = null;
      final nullNullable_3 = RateLimitFailure.fromWire(nullNullable_3Wire);
      expect(nullNullable_3.isOk, isTrue);
      expect(nullNullable_3.valueOrNull?.code, isNull);
      final bad4Wire = Map<String, Object?>.of(validWire);
      bad4Wire['retryAfter'] = Object();
      final bad4 = RateLimitFailure.fromWire(bad4Wire);
      expect(bad4.isOk, isFalse);
      expect(bad4, isA<BoundaryErr<RateLimitFailure>>());
      expect(
        (bad4 as BoundaryErr<RateLimitFailure>).violations.any(
          (FieldViolation v) =>
              v.path == '/retryAfter' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad4.getOrThrow(), throwsStateError);
      final omittedNullable_4Wire = Map<String, Object?>.of(validWire);
      omittedNullable_4Wire.remove('retryAfter');
      final omittedNullable_4 = RateLimitFailure.fromWire(
        omittedNullable_4Wire,
      );
      expect(omittedNullable_4.isOk, isTrue);
      expect(omittedNullable_4.valueOrNull?.retryAfter, isNull);
      final nullNullable_4Wire = Map<String, Object?>.of(validWire);
      nullNullable_4Wire['retryAfter'] = null;
      final nullNullable_4 = RateLimitFailure.fromWire(nullNullable_4Wire);
      expect(nullNullable_4.isOk, isTrue);
      expect(nullNullable_4.valueOrNull?.retryAfter, isNull);
      final bad5Wire = Map<String, Object?>.of(validWire);
      bad5Wire['scope'] = Object();
      final bad5 = RateLimitFailure.fromWire(bad5Wire);
      expect(bad5.isOk, isFalse);
      expect(bad5, isA<BoundaryErr<RateLimitFailure>>());
      expect(
        (bad5 as BoundaryErr<RateLimitFailure>).violations.any(
          (FieldViolation v) =>
              v.path == '/scope' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad5.getOrThrow(), throwsStateError);
      final omittedNullable_5Wire = Map<String, Object?>.of(validWire);
      omittedNullable_5Wire.remove('scope');
      final omittedNullable_5 = RateLimitFailure.fromWire(
        omittedNullable_5Wire,
      );
      expect(omittedNullable_5.isOk, isTrue);
      expect(omittedNullable_5.valueOrNull?.scope, isNull);
      final nullNullable_5Wire = Map<String, Object?>.of(validWire);
      nullNullable_5Wire['scope'] = null;
      final nullNullable_5 = RateLimitFailure.fromWire(nullNullable_5Wire);
      expect(nullNullable_5.isOk, isTrue);
      expect(nullNullable_5.valueOrNull?.scope, isNull);
    });
    test('describes every field with its own wire key and pointer', () {
      expect(RateLimitFailureFields.message.name, equals('message'));
      expect(RateLimitFailureFields.message.jsonKey, equals('message'));
      expect(RateLimitFailureFields.message.pointer, equals('/message'));
      expect(RateLimitFailureFields.traceId.name, equals('traceId'));
      expect(RateLimitFailureFields.traceId.jsonKey, equals('traceId'));
      expect(RateLimitFailureFields.traceId.pointer, equals('/traceId'));
      expect(RateLimitFailureFields.isRetryable.name, equals('isRetryable'));
      expect(RateLimitFailureFields.isRetryable.jsonKey, equals('isRetryable'));
      expect(
        RateLimitFailureFields.isRetryable.pointer,
        equals('/isRetryable'),
      );
      expect(RateLimitFailureFields.code.name, equals('code'));
      expect(RateLimitFailureFields.code.jsonKey, equals('code'));
      expect(RateLimitFailureFields.code.pointer, equals('/code'));
      expect(RateLimitFailureFields.retryAfter.name, equals('retryAfter'));
      expect(RateLimitFailureFields.retryAfter.jsonKey, equals('retryAfter'));
      expect(RateLimitFailureFields.retryAfter.pointer, equals('/retryAfter'));
      expect(RateLimitFailureFields.scope.name, equals('scope'));
      expect(RateLimitFailureFields.scope.jsonKey, equals('scope'));
      expect(RateLimitFailureFields.scope.pointer, equals('/scope'));
      expect(RateLimitFailureFields.all.length, 6);
      expect(RateLimitFailureFields.all.first.name, equals('message'));
      expect(
        RateLimitFailureFields.all.map((f) => f.name).toSet(),
        equals(<String>{
          'message',
          'traceId',
          'isRetryable',
          'code',
          'retryAfter',
          'scope',
        }),
      );
    });
    test('seeds deterministic, list-agreeing mock fixtures', () {
      final seededOnce = RateLimitFailureMockData.single(seed: 3);
      expect(seededOnce, equals(RateLimitFailureMockData.single(seed: 3)));
      final seededList = RateLimitFailureMockData.list(count: 4);
      expect(seededList.length, 4);
      expect(
        seededList.elementAt(0),
        equals(RateLimitFailureMockData.single(seed: 0)),
      );
      expect(
        seededList.elementAt(1),
        equals(RateLimitFailureMockData.single(seed: 1)),
      );
      expect(
        seededList.elementAt(2),
        equals(RateLimitFailureMockData.single(seed: 2)),
      );
      expect(
        seededList.elementAt(3),
        equals(RateLimitFailureMockData.single(seed: 3)),
      );
      expect(
        RateLimitFailureMockData.single(seed: 3),
        isNot(equals(RateLimitFailureMockData.single(seed: 9))),
      );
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
    test('describes every field with its own wire key and pointer', () {
      expect(TimeoutFailureFields.message.name, equals('message'));
      expect(TimeoutFailureFields.message.jsonKey, equals('message'));
      expect(TimeoutFailureFields.message.pointer, equals('/message'));
      expect(TimeoutFailureFields.traceId.name, equals('traceId'));
      expect(TimeoutFailureFields.traceId.jsonKey, equals('traceId'));
      expect(TimeoutFailureFields.traceId.pointer, equals('/traceId'));
      expect(TimeoutFailureFields.isRetryable.name, equals('isRetryable'));
      expect(TimeoutFailureFields.isRetryable.jsonKey, equals('isRetryable'));
      expect(TimeoutFailureFields.isRetryable.pointer, equals('/isRetryable'));
      expect(TimeoutFailureFields.code.name, equals('code'));
      expect(TimeoutFailureFields.code.jsonKey, equals('code'));
      expect(TimeoutFailureFields.code.pointer, equals('/code'));
      expect(TimeoutFailureFields.all.length, 4);
      expect(TimeoutFailureFields.all.first.name, equals('message'));
      expect(
        TimeoutFailureFields.all.map((f) => f.name).toSet(),
        equals(<String>{'message', 'traceId', 'isRetryable', 'code'}),
      );
    });
    test('seeds deterministic, list-agreeing mock fixtures', () {
      final seededOnce = TimeoutFailureMockData.single(seed: 3);
      expect(seededOnce, equals(TimeoutFailureMockData.single(seed: 3)));
      final seededList = TimeoutFailureMockData.list(count: 4);
      expect(seededList.length, 4);
      expect(
        seededList.elementAt(0),
        equals(TimeoutFailureMockData.single(seed: 0)),
      );
      expect(
        seededList.elementAt(1),
        equals(TimeoutFailureMockData.single(seed: 1)),
      );
      expect(
        seededList.elementAt(2),
        equals(TimeoutFailureMockData.single(seed: 2)),
      );
      expect(
        seededList.elementAt(3),
        equals(TimeoutFailureMockData.single(seed: 3)),
      );
      expect(
        TimeoutFailureMockData.single(seed: 3),
        isNot(equals(TimeoutFailureMockData.single(seed: 9))),
      );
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
    test('describes every field with its own wire key and pointer', () {
      expect(CancelledFailureFields.message.name, equals('message'));
      expect(CancelledFailureFields.message.jsonKey, equals('message'));
      expect(CancelledFailureFields.message.pointer, equals('/message'));
      expect(CancelledFailureFields.traceId.name, equals('traceId'));
      expect(CancelledFailureFields.traceId.jsonKey, equals('traceId'));
      expect(CancelledFailureFields.traceId.pointer, equals('/traceId'));
      expect(CancelledFailureFields.isRetryable.name, equals('isRetryable'));
      expect(CancelledFailureFields.isRetryable.jsonKey, equals('isRetryable'));
      expect(
        CancelledFailureFields.isRetryable.pointer,
        equals('/isRetryable'),
      );
      expect(CancelledFailureFields.code.name, equals('code'));
      expect(CancelledFailureFields.code.jsonKey, equals('code'));
      expect(CancelledFailureFields.code.pointer, equals('/code'));
      expect(CancelledFailureFields.all.length, 4);
      expect(CancelledFailureFields.all.first.name, equals('message'));
      expect(
        CancelledFailureFields.all.map((f) => f.name).toSet(),
        equals(<String>{'message', 'traceId', 'isRetryable', 'code'}),
      );
    });
    test('seeds deterministic, list-agreeing mock fixtures', () {
      final seededOnce = CancelledFailureMockData.single(seed: 3);
      expect(seededOnce, equals(CancelledFailureMockData.single(seed: 3)));
      final seededList = CancelledFailureMockData.list(count: 4);
      expect(seededList.length, 4);
      expect(
        seededList.elementAt(0),
        equals(CancelledFailureMockData.single(seed: 0)),
      );
      expect(
        seededList.elementAt(1),
        equals(CancelledFailureMockData.single(seed: 1)),
      );
      expect(
        seededList.elementAt(2),
        equals(CancelledFailureMockData.single(seed: 2)),
      );
      expect(
        seededList.elementAt(3),
        equals(CancelledFailureMockData.single(seed: 3)),
      );
      expect(
        CancelledFailureMockData.single(seed: 3),
        isNot(equals(CancelledFailureMockData.single(seed: 9))),
      );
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
    test('describes every field with its own wire key and pointer', () {
      expect(InterruptedFailureFields.message.name, equals('message'));
      expect(InterruptedFailureFields.message.jsonKey, equals('message'));
      expect(InterruptedFailureFields.message.pointer, equals('/message'));
      expect(InterruptedFailureFields.traceId.name, equals('traceId'));
      expect(InterruptedFailureFields.traceId.jsonKey, equals('traceId'));
      expect(InterruptedFailureFields.traceId.pointer, equals('/traceId'));
      expect(InterruptedFailureFields.isRetryable.name, equals('isRetryable'));
      expect(
        InterruptedFailureFields.isRetryable.jsonKey,
        equals('isRetryable'),
      );
      expect(
        InterruptedFailureFields.isRetryable.pointer,
        equals('/isRetryable'),
      );
      expect(InterruptedFailureFields.code.name, equals('code'));
      expect(InterruptedFailureFields.code.jsonKey, equals('code'));
      expect(InterruptedFailureFields.code.pointer, equals('/code'));
      expect(InterruptedFailureFields.requestId.name, equals('requestId'));
      expect(InterruptedFailureFields.requestId.jsonKey, equals('requestId'));
      expect(InterruptedFailureFields.requestId.pointer, equals('/requestId'));
      expect(
        InterruptedFailureFields.partialOutput.name,
        equals('partialOutput'),
      );
      expect(
        InterruptedFailureFields.partialOutput.jsonKey,
        equals('partialOutput'),
      );
      expect(
        InterruptedFailureFields.partialOutput.pointer,
        equals('/partialOutput'),
      );
      expect(InterruptedFailureFields.all.length, 6);
      expect(InterruptedFailureFields.all.first.name, equals('message'));
      expect(
        InterruptedFailureFields.all.map((f) => f.name).toSet(),
        equals(<String>{
          'message',
          'traceId',
          'isRetryable',
          'code',
          'requestId',
          'partialOutput',
        }),
      );
    });
    test('seeds deterministic, list-agreeing mock fixtures', () {
      final seededOnce = InterruptedFailureMockData.single(seed: 3);
      expect(seededOnce, equals(InterruptedFailureMockData.single(seed: 3)));
      final seededList = InterruptedFailureMockData.list(count: 4);
      expect(seededList.length, 4);
      expect(
        seededList.elementAt(0),
        equals(InterruptedFailureMockData.single(seed: 0)),
      );
      expect(
        seededList.elementAt(1),
        equals(InterruptedFailureMockData.single(seed: 1)),
      );
      expect(
        seededList.elementAt(2),
        equals(InterruptedFailureMockData.single(seed: 2)),
      );
      expect(
        seededList.elementAt(3),
        equals(InterruptedFailureMockData.single(seed: 3)),
      );
      expect(
        InterruptedFailureMockData.single(seed: 3),
        isNot(equals(InterruptedFailureMockData.single(seed: 9))),
      );
    });
  });
}
