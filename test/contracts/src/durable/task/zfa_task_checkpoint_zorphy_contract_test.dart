// GENERATED CONTRACT TEST - DO NOT MODIFY BY HAND.
// Kills ==, !=, hashCode, copyWith, toWire/fromWire BoundaryErr and resolvePath mutants in the generated part.

import 'package:test/test.dart';
import 'package:zorphy_annotation/zorphy_annotation.dart';
import 'package:zuraffa_core/src/durable/task/zfa_task_checkpoint.dart';

void main() {
  group('ZfaTaskRecord generated contract', () {
    test('round-trips, compares structurally, and renders every field', () {
      final baseline = ZfaTaskRecord.fromTrusted(
        taskId: 'taskId-alpha-0',
        taskName: 'taskName-alpha-1',
        taskVersion: 102,
        status: ZfaTaskStatus.running,
        initialWireInput: <String, Object?>{
          'initialWireInputKey-alpha-5': 'initialWireInputValue-alpha-6',
        },
        ownerId: 'ownerId-alpha-5',
        leaseExpiresAtMillis: 106,
        attemptCount: 109,
        createdAtMillis: 112,
        updatedAtMillis: 113,
      );
      final clone = ZfaTaskRecord.fromTrusted(
        taskId: 'taskId-alpha-0',
        taskName: 'taskName-alpha-1',
        taskVersion: 102,
        status: ZfaTaskStatus.running,
        initialWireInput: <String, Object?>{
          'initialWireInputKey-alpha-5': 'initialWireInputValue-alpha-6',
        },
        ownerId: 'ownerId-alpha-5',
        leaseExpiresAtMillis: 106,
        attemptCount: 109,
        createdAtMillis: 112,
        updatedAtMillis: 113,
      );
      expect(baseline, equals(clone));
      expect(clone, equals(baseline));
      expect(baseline.hashCode, equals(clone.hashCode));
      expect(baseline, isNot(equals(Object())));
      expect(baseline.copyWith(), equals(baseline));
      final wire = baseline.toWire();
      final decoded = ZfaTaskRecord.fromWire(Map<String, Object?>.of(wire));
      expect(decoded.isOk, isTrue);
      expect(decoded.valueOrNull, equals(baseline));
      expect(decoded.getOrThrow().hashCode, equals(baseline.hashCode));
      final trusted = ZfaTaskRecord.fromTrusted(
        taskId: 'taskId-alpha-0',
        taskName: 'taskName-alpha-0',
        taskVersion: 100,
        status: ZfaTaskStatus.running,
        initialWireInput: <String, Object?>{
          'initialWireInputKey-alpha-1': 'initialWireInputValue-alpha-2',
        },
        ownerId: 'ownerId-alpha-0',
        leaseExpiresAtMillis: 100,
        attemptCount: 100,
        createdAtMillis: 100,
        updatedAtMillis: 100,
      );
      expect(trusted, isA<ZfaTaskRecord>());
      final rendered = baseline.toString();
      expect(rendered, contains('ZfaTaskRecord'));
      expect(rendered, contains('taskId'));
      expect(rendered, contains('taskName'));
      expect(rendered, contains('taskVersion'));
      expect(rendered, contains('status'));
      expect(rendered, contains('initialWireInput'));
      expect(rendered, contains('ownerId'));
      expect(rendered, contains('leaseExpiresAtMillis'));
      expect(rendered, contains('parentId'));
      expect(rendered, contains('childKey'));
      expect(rendered, contains('attemptCount'));
      expect(rendered, contains('nextAttemptAtMillis'));
      expect(rendered, contains('lastFailure'));
      expect(rendered, contains('createdAtMillis'));
      expect(rendered, contains('updatedAtMillis'));
    });
    test('resolves every declared JSON pointer', () {
      final lensTaskId = ZfaTaskRecord.resolvePath('/taskId');
      expect(lensTaskId, isNotNull);
      expect(lensTaskId!.path, equals('/taskId'));
      final lensTaskName = ZfaTaskRecord.resolvePath('/taskName');
      expect(lensTaskName, isNotNull);
      expect(lensTaskName!.path, equals('/taskName'));
      final lensTaskVersion = ZfaTaskRecord.resolvePath('/taskVersion');
      expect(lensTaskVersion, isNotNull);
      expect(lensTaskVersion!.path, equals('/taskVersion'));
      final lensStatus = ZfaTaskRecord.resolvePath('/status');
      expect(lensStatus, isNotNull);
      expect(lensStatus!.path, equals('/status'));
      final lensInitialWireInput = ZfaTaskRecord.resolvePath(
        '/initialWireInput',
      );
      expect(lensInitialWireInput, isNotNull);
      expect(lensInitialWireInput!.path, equals('/initialWireInput'));
      final lensOwnerId = ZfaTaskRecord.resolvePath('/ownerId');
      expect(lensOwnerId, isNotNull);
      expect(lensOwnerId!.path, equals('/ownerId'));
      final lensLeaseExpiresAtMillis = ZfaTaskRecord.resolvePath(
        '/leaseExpiresAtMillis',
      );
      expect(lensLeaseExpiresAtMillis, isNotNull);
      expect(lensLeaseExpiresAtMillis!.path, equals('/leaseExpiresAtMillis'));
      final lensParentId = ZfaTaskRecord.resolvePath('/parentId');
      expect(lensParentId, isNotNull);
      expect(lensParentId!.path, equals('/parentId'));
      final lensChildKey = ZfaTaskRecord.resolvePath('/childKey');
      expect(lensChildKey, isNotNull);
      expect(lensChildKey!.path, equals('/childKey'));
      final lensAttemptCount = ZfaTaskRecord.resolvePath('/attemptCount');
      expect(lensAttemptCount, isNotNull);
      expect(lensAttemptCount!.path, equals('/attemptCount'));
      final lensNextAttemptAtMillis = ZfaTaskRecord.resolvePath(
        '/nextAttemptAtMillis',
      );
      expect(lensNextAttemptAtMillis, isNotNull);
      expect(lensNextAttemptAtMillis!.path, equals('/nextAttemptAtMillis'));
      final lensLastFailure = ZfaTaskRecord.resolvePath('/lastFailure');
      expect(lensLastFailure, isNotNull);
      expect(lensLastFailure!.path, equals('/lastFailure'));
      final lensCreatedAtMillis = ZfaTaskRecord.resolvePath('/createdAtMillis');
      expect(lensCreatedAtMillis, isNotNull);
      expect(lensCreatedAtMillis!.path, equals('/createdAtMillis'));
      final lensUpdatedAtMillis = ZfaTaskRecord.resolvePath('/updatedAtMillis');
      expect(lensUpdatedAtMillis, isNotNull);
      expect(lensUpdatedAtMillis!.path, equals('/updatedAtMillis'));
    });
    test('isolates every field in ==, hashCode and copyWith', () {
      final baseline = ZfaTaskRecord.fromTrusted(
        taskId: 'taskId-alpha-0',
        taskName: 'taskName-alpha-1',
        taskVersion: 102,
        status: ZfaTaskStatus.running,
        initialWireInput: <String, Object?>{
          'initialWireInputKey-alpha-5': 'initialWireInputValue-alpha-6',
        },
        ownerId: 'ownerId-alpha-5',
        leaseExpiresAtMillis: 106,
        attemptCount: 109,
        createdAtMillis: 112,
        updatedAtMillis: 113,
      );
      final updated0 = baseline.copyWith(taskId: 'taskId-beta-1');
      expect(updated0.taskId, equals('taskId-beta-1'));
      expect(updated0, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated0)));
      expect(updated0 != baseline, isTrue);
      expect(baseline != updated0, isTrue);
      expect(updated0.hashCode, isNot(equals(baseline.hashCode)));
      final updated1 = baseline.copyWith(taskName: 'taskName-beta-2');
      expect(updated1.taskName, equals('taskName-beta-2'));
      expect(updated1, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated1)));
      expect(updated1 != baseline, isTrue);
      expect(baseline != updated1, isTrue);
      expect(updated1.hashCode, isNot(equals(baseline.hashCode)));
      final updated2 = baseline.copyWith(taskVersion: 202);
      expect(updated2.taskVersion, equals(202));
      expect(updated2, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated2)));
      expect(updated2 != baseline, isTrue);
      expect(baseline != updated2, isTrue);
      expect(updated2.hashCode, isNot(equals(baseline.hashCode)));
      final updated3 = baseline.copyWith(status: ZfaTaskStatus.aborting);
      expect(updated3.status, equals(ZfaTaskStatus.aborting));
      expect(updated3, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated3)));
      expect(updated3 != baseline, isTrue);
      expect(baseline != updated3, isTrue);
      expect(updated3.hashCode, isNot(equals(baseline.hashCode)));
      final updated4 = baseline.copyWith(
        initialWireInput: <String, Object?>{
          'initialWireInputKey-alpha-5': 'initialWireInputValue-beta-7',
        },
      );
      expect(
        updated4.initialWireInput,
        equals(<String, Object?>{
          'initialWireInputKey-alpha-5': 'initialWireInputValue-beta-7',
        }),
      );
      expect(updated4, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated4)));
      expect(updated4 != baseline, isTrue);
      expect(baseline != updated4, isTrue);
      expect(updated4.hashCode, isNot(equals(baseline.hashCode)));
      final updated5 = baseline.copyWith(ownerId: 'ownerId-beta-6');
      expect(updated5.ownerId, equals('ownerId-beta-6'));
      expect(updated5, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated5)));
      expect(updated5 != baseline, isTrue);
      expect(baseline != updated5, isTrue);
      expect(updated5.hashCode, isNot(equals(baseline.hashCode)));
      final updated6 = baseline.copyWith(leaseExpiresAtMillis: 206);
      expect(updated6.leaseExpiresAtMillis, equals(206));
      expect(updated6, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated6)));
      expect(updated6 != baseline, isTrue);
      expect(baseline != updated6, isTrue);
      expect(updated6.hashCode, isNot(equals(baseline.hashCode)));
      final updated7 = baseline.copyWith(parentId: 'parentId-beta-8');
      expect(updated7.parentId, equals('parentId-beta-8'));
      expect(updated7, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated7)));
      expect(updated7 != baseline, isTrue);
      expect(baseline != updated7, isTrue);
      expect(updated7.hashCode, isNot(equals(baseline.hashCode)));
      final cleared7 = updated7.copyWith(parentId: null);
      expect(cleared7.parentId, isNull);
      expect(cleared7 != updated7, isTrue);
      expect(cleared7, isNot(equals(updated7)));
      final updated8 = baseline.copyWith(childKey: 'childKey-beta-9');
      expect(updated8.childKey, equals('childKey-beta-9'));
      expect(updated8, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated8)));
      expect(updated8 != baseline, isTrue);
      expect(baseline != updated8, isTrue);
      expect(updated8.hashCode, isNot(equals(baseline.hashCode)));
      final cleared8 = updated8.copyWith(childKey: null);
      expect(cleared8.childKey, isNull);
      expect(cleared8 != updated8, isTrue);
      expect(cleared8, isNot(equals(updated8)));
      final updated9 = baseline.copyWith(attemptCount: 209);
      expect(updated9.attemptCount, equals(209));
      expect(updated9, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated9)));
      expect(updated9 != baseline, isTrue);
      expect(baseline != updated9, isTrue);
      expect(updated9.hashCode, isNot(equals(baseline.hashCode)));
      final updated10 = baseline.copyWith(nextAttemptAtMillis: 210);
      expect(updated10.nextAttemptAtMillis, equals(210));
      expect(updated10, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated10)));
      expect(updated10 != baseline, isTrue);
      expect(baseline != updated10, isTrue);
      expect(updated10.hashCode, isNot(equals(baseline.hashCode)));
      final cleared10 = updated10.copyWith(nextAttemptAtMillis: null);
      expect(cleared10.nextAttemptAtMillis, isNull);
      expect(cleared10 != updated10, isTrue);
      expect(cleared10, isNot(equals(updated10)));
      final updated11 = baseline.copyWith(
        lastFailure: <String, Object?>{
          'lastFailureKey-alpha-12': 'lastFailureValue-beta-14',
        },
      );
      expect(
        updated11.lastFailure,
        equals(<String, Object?>{
          'lastFailureKey-alpha-12': 'lastFailureValue-beta-14',
        }),
      );
      expect(updated11, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated11)));
      expect(updated11 != baseline, isTrue);
      expect(baseline != updated11, isTrue);
      expect(updated11.hashCode, isNot(equals(baseline.hashCode)));
      final cleared11 = updated11.copyWith(lastFailure: null);
      expect(cleared11.lastFailure, isNull);
      expect(cleared11 != updated11, isTrue);
      expect(cleared11, isNot(equals(updated11)));
      final updated12 = baseline.copyWith(createdAtMillis: 212);
      expect(updated12.createdAtMillis, equals(212));
      expect(updated12, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated12)));
      expect(updated12 != baseline, isTrue);
      expect(baseline != updated12, isTrue);
      expect(updated12.hashCode, isNot(equals(baseline.hashCode)));
      final updated13 = baseline.copyWith(updatedAtMillis: 213);
      expect(updated13.updatedAtMillis, equals(213));
      expect(updated13, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated13)));
      expect(updated13 != baseline, isTrue);
      expect(baseline != updated13, isTrue);
      expect(updated13.hashCode, isNot(equals(baseline.hashCode)));
    });
    test('names the offending pointer on a bad wire field', () {
      final baseline = ZfaTaskRecord.fromTrusted(
        taskId: 'taskId-alpha-0',
        taskName: 'taskName-alpha-1',
        taskVersion: 102,
        status: ZfaTaskStatus.running,
        initialWireInput: <String, Object?>{
          'initialWireInputKey-alpha-5': 'initialWireInputValue-alpha-6',
        },
        ownerId: 'ownerId-alpha-5',
        leaseExpiresAtMillis: 106,
        attemptCount: 109,
        createdAtMillis: 112,
        updatedAtMillis: 113,
      );
      final validWire = baseline.toWire();
      final bad0Wire = Map<String, Object?>.of(validWire);
      bad0Wire['taskId'] = Object();
      final bad0 = ZfaTaskRecord.fromWire(bad0Wire);
      expect(bad0.isOk, isFalse);
      expect(bad0, isA<BoundaryErr<ZfaTaskRecord>>());
      expect(
        (bad0 as BoundaryErr<ZfaTaskRecord>).violations.any(
          (FieldViolation v) =>
              v.path == '/taskId' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad0.getOrThrow(), throwsStateError);
      final bad1Wire = Map<String, Object?>.of(validWire);
      bad1Wire['taskName'] = Object();
      final bad1 = ZfaTaskRecord.fromWire(bad1Wire);
      expect(bad1.isOk, isFalse);
      expect(bad1, isA<BoundaryErr<ZfaTaskRecord>>());
      expect(
        (bad1 as BoundaryErr<ZfaTaskRecord>).violations.any(
          (FieldViolation v) =>
              v.path == '/taskName' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad1.getOrThrow(), throwsStateError);
      final bad2Wire = Map<String, Object?>.of(validWire);
      bad2Wire['taskVersion'] = Object();
      final bad2 = ZfaTaskRecord.fromWire(bad2Wire);
      expect(bad2.isOk, isFalse);
      expect(bad2, isA<BoundaryErr<ZfaTaskRecord>>());
      expect(
        (bad2 as BoundaryErr<ZfaTaskRecord>).violations.any(
          (FieldViolation v) =>
              v.path == '/taskVersion' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad2.getOrThrow(), throwsStateError);
      final bad3Wire = Map<String, Object?>.of(validWire);
      bad3Wire['status'] = Object();
      final bad3 = ZfaTaskRecord.fromWire(bad3Wire);
      expect(bad3.isOk, isFalse);
      expect(bad3, isA<BoundaryErr<ZfaTaskRecord>>());
      expect(
        (bad3 as BoundaryErr<ZfaTaskRecord>).violations.any(
          (FieldViolation v) =>
              v.path == '/status' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad3.getOrThrow(), throwsStateError);
      final bad4Wire = Map<String, Object?>.of(validWire);
      bad4Wire['initialWireInput'] = Object();
      final bad4 = ZfaTaskRecord.fromWire(bad4Wire);
      expect(bad4.isOk, isFalse);
      expect(bad4, isA<BoundaryErr<ZfaTaskRecord>>());
      expect(
        (bad4 as BoundaryErr<ZfaTaskRecord>).violations.any(
          (FieldViolation v) =>
              v.path == '/initialWireInput' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad4.getOrThrow(), throwsStateError);
      final bad5Wire = Map<String, Object?>.of(validWire);
      bad5Wire['ownerId'] = Object();
      final bad5 = ZfaTaskRecord.fromWire(bad5Wire);
      expect(bad5.isOk, isFalse);
      expect(bad5, isA<BoundaryErr<ZfaTaskRecord>>());
      expect(
        (bad5 as BoundaryErr<ZfaTaskRecord>).violations.any(
          (FieldViolation v) =>
              v.path == '/ownerId' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad5.getOrThrow(), throwsStateError);
      final bad6Wire = Map<String, Object?>.of(validWire);
      bad6Wire['leaseExpiresAtMillis'] = Object();
      final bad6 = ZfaTaskRecord.fromWire(bad6Wire);
      expect(bad6.isOk, isFalse);
      expect(bad6, isA<BoundaryErr<ZfaTaskRecord>>());
      expect(
        (bad6 as BoundaryErr<ZfaTaskRecord>).violations.any(
          (FieldViolation v) =>
              v.path == '/leaseExpiresAtMillis' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad6.getOrThrow(), throwsStateError);
      final bad7Wire = Map<String, Object?>.of(validWire);
      bad7Wire['parentId'] = Object();
      final bad7 = ZfaTaskRecord.fromWire(bad7Wire);
      expect(bad7.isOk, isFalse);
      expect(bad7, isA<BoundaryErr<ZfaTaskRecord>>());
      expect(
        (bad7 as BoundaryErr<ZfaTaskRecord>).violations.any(
          (FieldViolation v) =>
              v.path == '/parentId' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad7.getOrThrow(), throwsStateError);
      final omittedNullable_7Wire = Map<String, Object?>.of(validWire);
      omittedNullable_7Wire.remove('parentId');
      final omittedNullable_7 = ZfaTaskRecord.fromWire(omittedNullable_7Wire);
      expect(omittedNullable_7.isOk, isTrue);
      expect(omittedNullable_7.valueOrNull?.parentId, isNull);
      final nullNullable_7Wire = Map<String, Object?>.of(validWire);
      nullNullable_7Wire['parentId'] = null;
      final nullNullable_7 = ZfaTaskRecord.fromWire(nullNullable_7Wire);
      expect(nullNullable_7.isOk, isTrue);
      expect(nullNullable_7.valueOrNull?.parentId, isNull);
      final bad8Wire = Map<String, Object?>.of(validWire);
      bad8Wire['childKey'] = Object();
      final bad8 = ZfaTaskRecord.fromWire(bad8Wire);
      expect(bad8.isOk, isFalse);
      expect(bad8, isA<BoundaryErr<ZfaTaskRecord>>());
      expect(
        (bad8 as BoundaryErr<ZfaTaskRecord>).violations.any(
          (FieldViolation v) =>
              v.path == '/childKey' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad8.getOrThrow(), throwsStateError);
      final omittedNullable_8Wire = Map<String, Object?>.of(validWire);
      omittedNullable_8Wire.remove('childKey');
      final omittedNullable_8 = ZfaTaskRecord.fromWire(omittedNullable_8Wire);
      expect(omittedNullable_8.isOk, isTrue);
      expect(omittedNullable_8.valueOrNull?.childKey, isNull);
      final nullNullable_8Wire = Map<String, Object?>.of(validWire);
      nullNullable_8Wire['childKey'] = null;
      final nullNullable_8 = ZfaTaskRecord.fromWire(nullNullable_8Wire);
      expect(nullNullable_8.isOk, isTrue);
      expect(nullNullable_8.valueOrNull?.childKey, isNull);
      final bad9Wire = Map<String, Object?>.of(validWire);
      bad9Wire['attemptCount'] = Object();
      final bad9 = ZfaTaskRecord.fromWire(bad9Wire);
      expect(bad9.isOk, isFalse);
      expect(bad9, isA<BoundaryErr<ZfaTaskRecord>>());
      expect(
        (bad9 as BoundaryErr<ZfaTaskRecord>).violations.any(
          (FieldViolation v) =>
              v.path == '/attemptCount' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad9.getOrThrow(), throwsStateError);
      final bad10Wire = Map<String, Object?>.of(validWire);
      bad10Wire['nextAttemptAtMillis'] = Object();
      final bad10 = ZfaTaskRecord.fromWire(bad10Wire);
      expect(bad10.isOk, isFalse);
      expect(bad10, isA<BoundaryErr<ZfaTaskRecord>>());
      expect(
        (bad10 as BoundaryErr<ZfaTaskRecord>).violations.any(
          (FieldViolation v) =>
              v.path == '/nextAttemptAtMillis' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad10.getOrThrow(), throwsStateError);
      final omittedNullable_10Wire = Map<String, Object?>.of(validWire);
      omittedNullable_10Wire.remove('nextAttemptAtMillis');
      final omittedNullable_10 = ZfaTaskRecord.fromWire(omittedNullable_10Wire);
      expect(omittedNullable_10.isOk, isTrue);
      expect(omittedNullable_10.valueOrNull?.nextAttemptAtMillis, isNull);
      final nullNullable_10Wire = Map<String, Object?>.of(validWire);
      nullNullable_10Wire['nextAttemptAtMillis'] = null;
      final nullNullable_10 = ZfaTaskRecord.fromWire(nullNullable_10Wire);
      expect(nullNullable_10.isOk, isTrue);
      expect(nullNullable_10.valueOrNull?.nextAttemptAtMillis, isNull);
      final bad11Wire = Map<String, Object?>.of(validWire);
      bad11Wire['lastFailure'] = Object();
      final bad11 = ZfaTaskRecord.fromWire(bad11Wire);
      expect(bad11.isOk, isFalse);
      expect(bad11, isA<BoundaryErr<ZfaTaskRecord>>());
      expect(
        (bad11 as BoundaryErr<ZfaTaskRecord>).violations.any(
          (FieldViolation v) =>
              v.path == '/lastFailure' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad11.getOrThrow(), throwsStateError);
      final omittedNullable_11Wire = Map<String, Object?>.of(validWire);
      omittedNullable_11Wire.remove('lastFailure');
      final omittedNullable_11 = ZfaTaskRecord.fromWire(omittedNullable_11Wire);
      expect(omittedNullable_11.isOk, isTrue);
      expect(omittedNullable_11.valueOrNull?.lastFailure, isNull);
      final nullNullable_11Wire = Map<String, Object?>.of(validWire);
      nullNullable_11Wire['lastFailure'] = null;
      final nullNullable_11 = ZfaTaskRecord.fromWire(nullNullable_11Wire);
      expect(nullNullable_11.isOk, isTrue);
      expect(nullNullable_11.valueOrNull?.lastFailure, isNull);
      final bad12Wire = Map<String, Object?>.of(validWire);
      bad12Wire['createdAtMillis'] = Object();
      final bad12 = ZfaTaskRecord.fromWire(bad12Wire);
      expect(bad12.isOk, isFalse);
      expect(bad12, isA<BoundaryErr<ZfaTaskRecord>>());
      expect(
        (bad12 as BoundaryErr<ZfaTaskRecord>).violations.any(
          (FieldViolation v) =>
              v.path == '/createdAtMillis' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad12.getOrThrow(), throwsStateError);
      final bad13Wire = Map<String, Object?>.of(validWire);
      bad13Wire['updatedAtMillis'] = Object();
      final bad13 = ZfaTaskRecord.fromWire(bad13Wire);
      expect(bad13.isOk, isFalse);
      expect(bad13, isA<BoundaryErr<ZfaTaskRecord>>());
      expect(
        (bad13 as BoundaryErr<ZfaTaskRecord>).violations.any(
          (FieldViolation v) =>
              v.path == '/updatedAtMillis' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad13.getOrThrow(), throwsStateError);
    });
    test('describes every field with its own wire key and pointer', () {
      expect(ZfaTaskRecordFields.taskId.name, equals('taskId'));
      expect(ZfaTaskRecordFields.taskId.jsonKey, equals('taskId'));
      expect(ZfaTaskRecordFields.taskId.pointer, equals('/taskId'));
      expect(ZfaTaskRecordFields.taskName.name, equals('taskName'));
      expect(ZfaTaskRecordFields.taskName.jsonKey, equals('taskName'));
      expect(ZfaTaskRecordFields.taskName.pointer, equals('/taskName'));
      expect(ZfaTaskRecordFields.taskVersion.name, equals('taskVersion'));
      expect(ZfaTaskRecordFields.taskVersion.jsonKey, equals('taskVersion'));
      expect(ZfaTaskRecordFields.taskVersion.pointer, equals('/taskVersion'));
      expect(ZfaTaskRecordFields.status.name, equals('status'));
      expect(ZfaTaskRecordFields.status.jsonKey, equals('status'));
      expect(ZfaTaskRecordFields.status.pointer, equals('/status'));
      expect(
        ZfaTaskRecordFields.initialWireInput.name,
        equals('initialWireInput'),
      );
      expect(
        ZfaTaskRecordFields.initialWireInput.jsonKey,
        equals('initialWireInput'),
      );
      expect(
        ZfaTaskRecordFields.initialWireInput.pointer,
        equals('/initialWireInput'),
      );
      expect(ZfaTaskRecordFields.ownerId.name, equals('ownerId'));
      expect(ZfaTaskRecordFields.ownerId.jsonKey, equals('ownerId'));
      expect(ZfaTaskRecordFields.ownerId.pointer, equals('/ownerId'));
      expect(
        ZfaTaskRecordFields.leaseExpiresAtMillis.name,
        equals('leaseExpiresAtMillis'),
      );
      expect(
        ZfaTaskRecordFields.leaseExpiresAtMillis.jsonKey,
        equals('leaseExpiresAtMillis'),
      );
      expect(
        ZfaTaskRecordFields.leaseExpiresAtMillis.pointer,
        equals('/leaseExpiresAtMillis'),
      );
      expect(ZfaTaskRecordFields.parentId.name, equals('parentId'));
      expect(ZfaTaskRecordFields.parentId.jsonKey, equals('parentId'));
      expect(ZfaTaskRecordFields.parentId.pointer, equals('/parentId'));
      expect(ZfaTaskRecordFields.childKey.name, equals('childKey'));
      expect(ZfaTaskRecordFields.childKey.jsonKey, equals('childKey'));
      expect(ZfaTaskRecordFields.childKey.pointer, equals('/childKey'));
      expect(ZfaTaskRecordFields.attemptCount.name, equals('attemptCount'));
      expect(ZfaTaskRecordFields.attemptCount.jsonKey, equals('attemptCount'));
      expect(ZfaTaskRecordFields.attemptCount.pointer, equals('/attemptCount'));
      expect(
        ZfaTaskRecordFields.nextAttemptAtMillis.name,
        equals('nextAttemptAtMillis'),
      );
      expect(
        ZfaTaskRecordFields.nextAttemptAtMillis.jsonKey,
        equals('nextAttemptAtMillis'),
      );
      expect(
        ZfaTaskRecordFields.nextAttemptAtMillis.pointer,
        equals('/nextAttemptAtMillis'),
      );
      expect(ZfaTaskRecordFields.lastFailure.name, equals('lastFailure'));
      expect(ZfaTaskRecordFields.lastFailure.jsonKey, equals('lastFailure'));
      expect(ZfaTaskRecordFields.lastFailure.pointer, equals('/lastFailure'));
      expect(
        ZfaTaskRecordFields.createdAtMillis.name,
        equals('createdAtMillis'),
      );
      expect(
        ZfaTaskRecordFields.createdAtMillis.jsonKey,
        equals('createdAtMillis'),
      );
      expect(
        ZfaTaskRecordFields.createdAtMillis.pointer,
        equals('/createdAtMillis'),
      );
      expect(
        ZfaTaskRecordFields.updatedAtMillis.name,
        equals('updatedAtMillis'),
      );
      expect(
        ZfaTaskRecordFields.updatedAtMillis.jsonKey,
        equals('updatedAtMillis'),
      );
      expect(
        ZfaTaskRecordFields.updatedAtMillis.pointer,
        equals('/updatedAtMillis'),
      );
      expect(ZfaTaskRecordFields.all.length, 14);
      expect(ZfaTaskRecordFields.all.first.name, equals('taskId'));
      expect(
        ZfaTaskRecordFields.all.map((f) => f.name).toSet(),
        equals(<String>{
          'taskId',
          'taskName',
          'taskVersion',
          'status',
          'initialWireInput',
          'ownerId',
          'leaseExpiresAtMillis',
          'parentId',
          'childKey',
          'attemptCount',
          'nextAttemptAtMillis',
          'lastFailure',
          'createdAtMillis',
          'updatedAtMillis',
        }),
      );
    });
    test('seeds deterministic, list-agreeing mock fixtures', () {
      final seededOnce = ZfaTaskRecordMockData.single(seed: 3);
      expect(seededOnce, equals(ZfaTaskRecordMockData.single(seed: 3)));
      final seededList = ZfaTaskRecordMockData.list(count: 4);
      expect(seededList.length, 4);
      expect(
        seededList.elementAt(0),
        equals(ZfaTaskRecordMockData.single(seed: 0)),
      );
      expect(
        seededList.elementAt(1),
        equals(ZfaTaskRecordMockData.single(seed: 1)),
      );
      expect(
        seededList.elementAt(2),
        equals(ZfaTaskRecordMockData.single(seed: 2)),
      );
      expect(
        seededList.elementAt(3),
        equals(ZfaTaskRecordMockData.single(seed: 3)),
      );
      expect(
        ZfaTaskRecordMockData.single(seed: 3),
        isNot(equals(ZfaTaskRecordMockData.single(seed: 9))),
      );
    });
  });
  group('ZfaTaskCheckpoint generated contract', () {
    test('round-trips, compares structurally, and renders every field', () {
      final baseline = ZfaTaskCheckpoint.fromTrusted(
        taskId: 'taskId-alpha-0',
        taskName: 'taskName-alpha-1',
        taskVersion: 102,
        phaseName: 'phaseName-alpha-3',
        phaseIndex: 104,
        status: ZfaCheckpointStatus.pending,
        wireInput: <String, Object?>{
          'wireInputKey-alpha-7': 'wireInputValue-alpha-8',
        },
      );
      final clone = ZfaTaskCheckpoint.fromTrusted(
        taskId: 'taskId-alpha-0',
        taskName: 'taskName-alpha-1',
        taskVersion: 102,
        phaseName: 'phaseName-alpha-3',
        phaseIndex: 104,
        status: ZfaCheckpointStatus.pending,
        wireInput: <String, Object?>{
          'wireInputKey-alpha-7': 'wireInputValue-alpha-8',
        },
      );
      expect(baseline, equals(clone));
      expect(clone, equals(baseline));
      expect(baseline.hashCode, equals(clone.hashCode));
      expect(baseline, isNot(equals(Object())));
      expect(baseline.copyWith(), equals(baseline));
      final wire = baseline.toWire();
      final decoded = ZfaTaskCheckpoint.fromWire(Map<String, Object?>.of(wire));
      expect(decoded.isOk, isTrue);
      expect(decoded.valueOrNull, equals(baseline));
      expect(decoded.getOrThrow().hashCode, equals(baseline.hashCode));
      final trusted = ZfaTaskCheckpoint.fromTrusted(
        taskId: 'taskId-alpha-0',
        taskName: 'taskName-alpha-0',
        taskVersion: 100,
        phaseName: 'phaseName-alpha-0',
        phaseIndex: 100,
        status: ZfaCheckpointStatus.pending,
        wireInput: <String, Object?>{
          'wireInputKey-alpha-1': 'wireInputValue-alpha-2',
        },
      );
      expect(trusted, isA<ZfaTaskCheckpoint>());
      final rendered = baseline.toString();
      expect(rendered, contains('ZfaTaskCheckpoint'));
      expect(rendered, contains('taskId'));
      expect(rendered, contains('taskName'));
      expect(rendered, contains('taskVersion'));
      expect(rendered, contains('phaseName'));
      expect(rendered, contains('phaseIndex'));
      expect(rendered, contains('status'));
      expect(rendered, contains('wireInput'));
      expect(rendered, contains('wireOutput'));
      expect(rendered, contains('traceId'));
    });
    test('resolves every declared JSON pointer', () {
      final lensTaskId = ZfaTaskCheckpoint.resolvePath('/taskId');
      expect(lensTaskId, isNotNull);
      expect(lensTaskId!.path, equals('/taskId'));
      final lensTaskName = ZfaTaskCheckpoint.resolvePath('/taskName');
      expect(lensTaskName, isNotNull);
      expect(lensTaskName!.path, equals('/taskName'));
      final lensTaskVersion = ZfaTaskCheckpoint.resolvePath('/taskVersion');
      expect(lensTaskVersion, isNotNull);
      expect(lensTaskVersion!.path, equals('/taskVersion'));
      final lensPhaseName = ZfaTaskCheckpoint.resolvePath('/phaseName');
      expect(lensPhaseName, isNotNull);
      expect(lensPhaseName!.path, equals('/phaseName'));
      final lensPhaseIndex = ZfaTaskCheckpoint.resolvePath('/phaseIndex');
      expect(lensPhaseIndex, isNotNull);
      expect(lensPhaseIndex!.path, equals('/phaseIndex'));
      final lensStatus = ZfaTaskCheckpoint.resolvePath('/status');
      expect(lensStatus, isNotNull);
      expect(lensStatus!.path, equals('/status'));
      final lensWireInput = ZfaTaskCheckpoint.resolvePath('/wireInput');
      expect(lensWireInput, isNotNull);
      expect(lensWireInput!.path, equals('/wireInput'));
      final lensWireOutput = ZfaTaskCheckpoint.resolvePath('/wireOutput');
      expect(lensWireOutput, isNotNull);
      expect(lensWireOutput!.path, equals('/wireOutput'));
      final lensTraceId = ZfaTaskCheckpoint.resolvePath('/traceId');
      expect(lensTraceId, isNotNull);
      expect(lensTraceId!.path, equals('/traceId'));
    });
    test('isolates every field in ==, hashCode and copyWith', () {
      final baseline = ZfaTaskCheckpoint.fromTrusted(
        taskId: 'taskId-alpha-0',
        taskName: 'taskName-alpha-1',
        taskVersion: 102,
        phaseName: 'phaseName-alpha-3',
        phaseIndex: 104,
        status: ZfaCheckpointStatus.pending,
        wireInput: <String, Object?>{
          'wireInputKey-alpha-7': 'wireInputValue-alpha-8',
        },
      );
      final updated0 = baseline.copyWith(taskId: 'taskId-beta-1');
      expect(updated0.taskId, equals('taskId-beta-1'));
      expect(updated0, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated0)));
      expect(updated0 != baseline, isTrue);
      expect(baseline != updated0, isTrue);
      expect(updated0.hashCode, isNot(equals(baseline.hashCode)));
      final updated1 = baseline.copyWith(taskName: 'taskName-beta-2');
      expect(updated1.taskName, equals('taskName-beta-2'));
      expect(updated1, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated1)));
      expect(updated1 != baseline, isTrue);
      expect(baseline != updated1, isTrue);
      expect(updated1.hashCode, isNot(equals(baseline.hashCode)));
      final updated2 = baseline.copyWith(taskVersion: 202);
      expect(updated2.taskVersion, equals(202));
      expect(updated2, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated2)));
      expect(updated2 != baseline, isTrue);
      expect(baseline != updated2, isTrue);
      expect(updated2.hashCode, isNot(equals(baseline.hashCode)));
      final updated3 = baseline.copyWith(phaseName: 'phaseName-beta-4');
      expect(updated3.phaseName, equals('phaseName-beta-4'));
      expect(updated3, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated3)));
      expect(updated3 != baseline, isTrue);
      expect(baseline != updated3, isTrue);
      expect(updated3.hashCode, isNot(equals(baseline.hashCode)));
      final updated4 = baseline.copyWith(phaseIndex: 204);
      expect(updated4.phaseIndex, equals(204));
      expect(updated4, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated4)));
      expect(updated4 != baseline, isTrue);
      expect(baseline != updated4, isTrue);
      expect(updated4.hashCode, isNot(equals(baseline.hashCode)));
      final updated5 = baseline.copyWith(status: ZfaCheckpointStatus.committed);
      expect(updated5.status, equals(ZfaCheckpointStatus.committed));
      expect(updated5, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated5)));
      expect(updated5 != baseline, isTrue);
      expect(baseline != updated5, isTrue);
      expect(updated5.hashCode, isNot(equals(baseline.hashCode)));
      final updated6 = baseline.copyWith(
        wireInput: <String, Object?>{
          'wireInputKey-alpha-7': 'wireInputValue-beta-9',
        },
      );
      expect(
        updated6.wireInput,
        equals(<String, Object?>{
          'wireInputKey-alpha-7': 'wireInputValue-beta-9',
        }),
      );
      expect(updated6, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated6)));
      expect(updated6 != baseline, isTrue);
      expect(baseline != updated6, isTrue);
      expect(updated6.hashCode, isNot(equals(baseline.hashCode)));
      final updated7 = baseline.copyWith(
        wireOutput: <String, Object?>{
          'wireOutputKey-alpha-8': 'wireOutputValue-beta-10',
        },
      );
      expect(
        updated7.wireOutput,
        equals(<String, Object?>{
          'wireOutputKey-alpha-8': 'wireOutputValue-beta-10',
        }),
      );
      expect(updated7, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated7)));
      expect(updated7 != baseline, isTrue);
      expect(baseline != updated7, isTrue);
      expect(updated7.hashCode, isNot(equals(baseline.hashCode)));
      final cleared7 = updated7.copyWith(wireOutput: null);
      expect(cleared7.wireOutput, isNull);
      expect(cleared7 != updated7, isTrue);
      expect(cleared7, isNot(equals(updated7)));
      final updated8 = baseline.copyWith(traceId: 'traceId-beta-9');
      expect(updated8.traceId, equals('traceId-beta-9'));
      expect(updated8, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated8)));
      expect(updated8 != baseline, isTrue);
      expect(baseline != updated8, isTrue);
      expect(updated8.hashCode, isNot(equals(baseline.hashCode)));
      final cleared8 = updated8.copyWith(traceId: null);
      expect(cleared8.traceId, isNull);
      expect(cleared8 != updated8, isTrue);
      expect(cleared8, isNot(equals(updated8)));
    });
    test('names the offending pointer on a bad wire field', () {
      final baseline = ZfaTaskCheckpoint.fromTrusted(
        taskId: 'taskId-alpha-0',
        taskName: 'taskName-alpha-1',
        taskVersion: 102,
        phaseName: 'phaseName-alpha-3',
        phaseIndex: 104,
        status: ZfaCheckpointStatus.pending,
        wireInput: <String, Object?>{
          'wireInputKey-alpha-7': 'wireInputValue-alpha-8',
        },
      );
      final validWire = baseline.toWire();
      final bad0Wire = Map<String, Object?>.of(validWire);
      bad0Wire['taskId'] = Object();
      final bad0 = ZfaTaskCheckpoint.fromWire(bad0Wire);
      expect(bad0.isOk, isFalse);
      expect(bad0, isA<BoundaryErr<ZfaTaskCheckpoint>>());
      expect(
        (bad0 as BoundaryErr<ZfaTaskCheckpoint>).violations.any(
          (FieldViolation v) =>
              v.path == '/taskId' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad0.getOrThrow(), throwsStateError);
      final bad1Wire = Map<String, Object?>.of(validWire);
      bad1Wire['taskName'] = Object();
      final bad1 = ZfaTaskCheckpoint.fromWire(bad1Wire);
      expect(bad1.isOk, isFalse);
      expect(bad1, isA<BoundaryErr<ZfaTaskCheckpoint>>());
      expect(
        (bad1 as BoundaryErr<ZfaTaskCheckpoint>).violations.any(
          (FieldViolation v) =>
              v.path == '/taskName' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad1.getOrThrow(), throwsStateError);
      final bad2Wire = Map<String, Object?>.of(validWire);
      bad2Wire['taskVersion'] = Object();
      final bad2 = ZfaTaskCheckpoint.fromWire(bad2Wire);
      expect(bad2.isOk, isFalse);
      expect(bad2, isA<BoundaryErr<ZfaTaskCheckpoint>>());
      expect(
        (bad2 as BoundaryErr<ZfaTaskCheckpoint>).violations.any(
          (FieldViolation v) =>
              v.path == '/taskVersion' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad2.getOrThrow(), throwsStateError);
      final bad3Wire = Map<String, Object?>.of(validWire);
      bad3Wire['phaseName'] = Object();
      final bad3 = ZfaTaskCheckpoint.fromWire(bad3Wire);
      expect(bad3.isOk, isFalse);
      expect(bad3, isA<BoundaryErr<ZfaTaskCheckpoint>>());
      expect(
        (bad3 as BoundaryErr<ZfaTaskCheckpoint>).violations.any(
          (FieldViolation v) =>
              v.path == '/phaseName' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad3.getOrThrow(), throwsStateError);
      final bad4Wire = Map<String, Object?>.of(validWire);
      bad4Wire['phaseIndex'] = Object();
      final bad4 = ZfaTaskCheckpoint.fromWire(bad4Wire);
      expect(bad4.isOk, isFalse);
      expect(bad4, isA<BoundaryErr<ZfaTaskCheckpoint>>());
      expect(
        (bad4 as BoundaryErr<ZfaTaskCheckpoint>).violations.any(
          (FieldViolation v) =>
              v.path == '/phaseIndex' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad4.getOrThrow(), throwsStateError);
      final bad5Wire = Map<String, Object?>.of(validWire);
      bad5Wire['status'] = Object();
      final bad5 = ZfaTaskCheckpoint.fromWire(bad5Wire);
      expect(bad5.isOk, isFalse);
      expect(bad5, isA<BoundaryErr<ZfaTaskCheckpoint>>());
      expect(
        (bad5 as BoundaryErr<ZfaTaskCheckpoint>).violations.any(
          (FieldViolation v) =>
              v.path == '/status' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad5.getOrThrow(), throwsStateError);
      final bad6Wire = Map<String, Object?>.of(validWire);
      bad6Wire['wireInput'] = Object();
      final bad6 = ZfaTaskCheckpoint.fromWire(bad6Wire);
      expect(bad6.isOk, isFalse);
      expect(bad6, isA<BoundaryErr<ZfaTaskCheckpoint>>());
      expect(
        (bad6 as BoundaryErr<ZfaTaskCheckpoint>).violations.any(
          (FieldViolation v) =>
              v.path == '/wireInput' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad6.getOrThrow(), throwsStateError);
      final bad7Wire = Map<String, Object?>.of(validWire);
      bad7Wire['wireOutput'] = Object();
      final bad7 = ZfaTaskCheckpoint.fromWire(bad7Wire);
      expect(bad7.isOk, isFalse);
      expect(bad7, isA<BoundaryErr<ZfaTaskCheckpoint>>());
      expect(
        (bad7 as BoundaryErr<ZfaTaskCheckpoint>).violations.any(
          (FieldViolation v) =>
              v.path == '/wireOutput' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad7.getOrThrow(), throwsStateError);
      final omittedNullable_7Wire = Map<String, Object?>.of(validWire);
      omittedNullable_7Wire.remove('wireOutput');
      final omittedNullable_7 = ZfaTaskCheckpoint.fromWire(
        omittedNullable_7Wire,
      );
      expect(omittedNullable_7.isOk, isTrue);
      expect(omittedNullable_7.valueOrNull?.wireOutput, isNull);
      final nullNullable_7Wire = Map<String, Object?>.of(validWire);
      nullNullable_7Wire['wireOutput'] = null;
      final nullNullable_7 = ZfaTaskCheckpoint.fromWire(nullNullable_7Wire);
      expect(nullNullable_7.isOk, isTrue);
      expect(nullNullable_7.valueOrNull?.wireOutput, isNull);
      final bad8Wire = Map<String, Object?>.of(validWire);
      bad8Wire['traceId'] = Object();
      final bad8 = ZfaTaskCheckpoint.fromWire(bad8Wire);
      expect(bad8.isOk, isFalse);
      expect(bad8, isA<BoundaryErr<ZfaTaskCheckpoint>>());
      expect(
        (bad8 as BoundaryErr<ZfaTaskCheckpoint>).violations.any(
          (FieldViolation v) =>
              v.path == '/traceId' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad8.getOrThrow(), throwsStateError);
      final omittedNullable_8Wire = Map<String, Object?>.of(validWire);
      omittedNullable_8Wire.remove('traceId');
      final omittedNullable_8 = ZfaTaskCheckpoint.fromWire(
        omittedNullable_8Wire,
      );
      expect(omittedNullable_8.isOk, isTrue);
      expect(omittedNullable_8.valueOrNull?.traceId, isNull);
      final nullNullable_8Wire = Map<String, Object?>.of(validWire);
      nullNullable_8Wire['traceId'] = null;
      final nullNullable_8 = ZfaTaskCheckpoint.fromWire(nullNullable_8Wire);
      expect(nullNullable_8.isOk, isTrue);
      expect(nullNullable_8.valueOrNull?.traceId, isNull);
    });
    test('describes every field with its own wire key and pointer', () {
      expect(ZfaTaskCheckpointFields.taskId.name, equals('taskId'));
      expect(ZfaTaskCheckpointFields.taskId.jsonKey, equals('taskId'));
      expect(ZfaTaskCheckpointFields.taskId.pointer, equals('/taskId'));
      expect(ZfaTaskCheckpointFields.taskName.name, equals('taskName'));
      expect(ZfaTaskCheckpointFields.taskName.jsonKey, equals('taskName'));
      expect(ZfaTaskCheckpointFields.taskName.pointer, equals('/taskName'));
      expect(ZfaTaskCheckpointFields.taskVersion.name, equals('taskVersion'));
      expect(
        ZfaTaskCheckpointFields.taskVersion.jsonKey,
        equals('taskVersion'),
      );
      expect(
        ZfaTaskCheckpointFields.taskVersion.pointer,
        equals('/taskVersion'),
      );
      expect(ZfaTaskCheckpointFields.phaseName.name, equals('phaseName'));
      expect(ZfaTaskCheckpointFields.phaseName.jsonKey, equals('phaseName'));
      expect(ZfaTaskCheckpointFields.phaseName.pointer, equals('/phaseName'));
      expect(ZfaTaskCheckpointFields.phaseIndex.name, equals('phaseIndex'));
      expect(ZfaTaskCheckpointFields.phaseIndex.jsonKey, equals('phaseIndex'));
      expect(ZfaTaskCheckpointFields.phaseIndex.pointer, equals('/phaseIndex'));
      expect(ZfaTaskCheckpointFields.status.name, equals('status'));
      expect(ZfaTaskCheckpointFields.status.jsonKey, equals('status'));
      expect(ZfaTaskCheckpointFields.status.pointer, equals('/status'));
      expect(ZfaTaskCheckpointFields.wireInput.name, equals('wireInput'));
      expect(ZfaTaskCheckpointFields.wireInput.jsonKey, equals('wireInput'));
      expect(ZfaTaskCheckpointFields.wireInput.pointer, equals('/wireInput'));
      expect(ZfaTaskCheckpointFields.wireOutput.name, equals('wireOutput'));
      expect(ZfaTaskCheckpointFields.wireOutput.jsonKey, equals('wireOutput'));
      expect(ZfaTaskCheckpointFields.wireOutput.pointer, equals('/wireOutput'));
      expect(ZfaTaskCheckpointFields.traceId.name, equals('traceId'));
      expect(ZfaTaskCheckpointFields.traceId.jsonKey, equals('traceId'));
      expect(ZfaTaskCheckpointFields.traceId.pointer, equals('/traceId'));
      expect(ZfaTaskCheckpointFields.all.length, 9);
      expect(ZfaTaskCheckpointFields.all.first.name, equals('taskId'));
      expect(
        ZfaTaskCheckpointFields.all.map((f) => f.name).toSet(),
        equals(<String>{
          'taskId',
          'taskName',
          'taskVersion',
          'phaseName',
          'phaseIndex',
          'status',
          'wireInput',
          'wireOutput',
          'traceId',
        }),
      );
    });
    test('seeds deterministic, list-agreeing mock fixtures', () {
      final seededOnce = ZfaTaskCheckpointMockData.single(seed: 3);
      expect(seededOnce, equals(ZfaTaskCheckpointMockData.single(seed: 3)));
      final seededList = ZfaTaskCheckpointMockData.list(count: 4);
      expect(seededList.length, 4);
      expect(
        seededList.elementAt(0),
        equals(ZfaTaskCheckpointMockData.single(seed: 0)),
      );
      expect(
        seededList.elementAt(1),
        equals(ZfaTaskCheckpointMockData.single(seed: 1)),
      );
      expect(
        seededList.elementAt(2),
        equals(ZfaTaskCheckpointMockData.single(seed: 2)),
      );
      expect(
        seededList.elementAt(3),
        equals(ZfaTaskCheckpointMockData.single(seed: 3)),
      );
      expect(
        ZfaTaskCheckpointMockData.single(seed: 3),
        isNot(equals(ZfaTaskCheckpointMockData.single(seed: 9))),
      );
    });
  });
}
