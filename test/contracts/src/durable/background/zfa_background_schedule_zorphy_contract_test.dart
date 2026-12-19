// GENERATED CONTRACT TEST - DO NOT MODIFY BY HAND.
// Kills ==, !=, hashCode, copyWith, toWire/fromWire BoundaryErr and resolvePath mutants in the generated part.

import 'package:test/test.dart';
import 'package:zorphy_annotation/zorphy_annotation.dart';
import 'package:zuraffa_core/src/durable/background/zfa_background_schedule.dart';

void main() {
  group('ZfaBackgroundSchedule generated contract', () {
    test('round-trips, compares structurally, and renders every field', () {
      final baseline = ZfaBackgroundSchedule.fromTrusted(
        id: 'id-alpha-0',
        taskName: 'taskName-alpha-1',
        interval: Duration(seconds: 17),
        initialDelay: Duration(seconds: 18),
        requiresNetwork: true,
        requiresUnmetered: true,
        requiresCharging: true,
        backoffPolicy: ZfaBackgroundBackoffPolicy.none,
      );
      final clone = ZfaBackgroundSchedule.fromTrusted(
        id: 'id-alpha-0',
        taskName: 'taskName-alpha-1',
        interval: Duration(seconds: 17),
        initialDelay: Duration(seconds: 18),
        requiresNetwork: true,
        requiresUnmetered: true,
        requiresCharging: true,
        backoffPolicy: ZfaBackgroundBackoffPolicy.none,
      );
      expect(baseline, equals(clone));
      expect(clone, equals(baseline));
      expect(baseline.hashCode, equals(clone.hashCode));
      expect(baseline, isNot(equals(Object())));
      expect(baseline.copyWith(), equals(baseline));
      final wire = baseline.toWire();
      final decoded = ZfaBackgroundSchedule.fromWire(
        Map<String, Object?>.of(wire),
      );
      expect(decoded.isOk, isTrue);
      expect(decoded.valueOrNull, equals(baseline));
      expect(decoded.getOrThrow().hashCode, equals(baseline.hashCode));
      final trusted = ZfaBackgroundSchedule.fromTrusted(
        id: 'id-alpha-0',
        taskName: 'taskName-alpha-0',
        interval: Duration(seconds: 15),
        initialDelay: Duration(seconds: 15),
        requiresNetwork: true,
        requiresUnmetered: true,
        requiresCharging: true,
        backoffPolicy: ZfaBackgroundBackoffPolicy.none,
      );
      expect(trusted, isA<ZfaBackgroundSchedule>());
      final rendered = baseline.toString();
      expect(rendered, contains('ZfaBackgroundSchedule'));
      expect(rendered, contains('id'));
      expect(rendered, contains('taskName'));
      expect(rendered, contains('interval'));
      expect(rendered, contains('initialDelay'));
      expect(rendered, contains('requiresNetwork'));
      expect(rendered, contains('requiresUnmetered'));
      expect(rendered, contains('requiresCharging'));
      expect(rendered, contains('backoffPolicy'));
    });
    test('resolves every declared JSON pointer', () {
      final lensId = ZfaBackgroundSchedule.resolvePath('/id');
      expect(lensId, isNotNull);
      expect(lensId!.path, equals('/id'));
      final lensTaskName = ZfaBackgroundSchedule.resolvePath('/taskName');
      expect(lensTaskName, isNotNull);
      expect(lensTaskName!.path, equals('/taskName'));
      final lensInterval = ZfaBackgroundSchedule.resolvePath('/interval');
      expect(lensInterval, isNotNull);
      expect(lensInterval!.path, equals('/interval'));
      final lensInitialDelay = ZfaBackgroundSchedule.resolvePath(
        '/initialDelay',
      );
      expect(lensInitialDelay, isNotNull);
      expect(lensInitialDelay!.path, equals('/initialDelay'));
      final lensRequiresNetwork = ZfaBackgroundSchedule.resolvePath(
        '/requiresNetwork',
      );
      expect(lensRequiresNetwork, isNotNull);
      expect(lensRequiresNetwork!.path, equals('/requiresNetwork'));
      final lensRequiresUnmetered = ZfaBackgroundSchedule.resolvePath(
        '/requiresUnmetered',
      );
      expect(lensRequiresUnmetered, isNotNull);
      expect(lensRequiresUnmetered!.path, equals('/requiresUnmetered'));
      final lensRequiresCharging = ZfaBackgroundSchedule.resolvePath(
        '/requiresCharging',
      );
      expect(lensRequiresCharging, isNotNull);
      expect(lensRequiresCharging!.path, equals('/requiresCharging'));
      final lensBackoffPolicy = ZfaBackgroundSchedule.resolvePath(
        '/backoffPolicy',
      );
      expect(lensBackoffPolicy, isNotNull);
      expect(lensBackoffPolicy!.path, equals('/backoffPolicy'));
    });
    test('isolates every field in ==, hashCode and copyWith', () {
      final baseline = ZfaBackgroundSchedule.fromTrusted(
        id: 'id-alpha-0',
        taskName: 'taskName-alpha-1',
        interval: Duration(seconds: 17),
        initialDelay: Duration(seconds: 18),
        requiresNetwork: true,
        requiresUnmetered: true,
        requiresCharging: true,
        backoffPolicy: ZfaBackgroundBackoffPolicy.none,
      );
      final updated0 = baseline.copyWith(id: 'id-beta-1');
      expect(updated0.id, equals('id-beta-1'));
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
      final updated2 = baseline.copyWith(interval: Duration(seconds: 92));
      expect(updated2.interval, equals(Duration(seconds: 92)));
      expect(updated2, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated2)));
      expect(updated2 != baseline, isTrue);
      expect(baseline != updated2, isTrue);
      expect(updated2.hashCode, isNot(equals(baseline.hashCode)));
      final updated3 = baseline.copyWith(initialDelay: Duration(seconds: 93));
      expect(updated3.initialDelay, equals(Duration(seconds: 93)));
      expect(updated3, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated3)));
      expect(updated3 != baseline, isTrue);
      expect(baseline != updated3, isTrue);
      expect(updated3.hashCode, isNot(equals(baseline.hashCode)));
      final updated4 = baseline.copyWith(requiresNetwork: false);
      expect(updated4.requiresNetwork, equals(false));
      expect(updated4, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated4)));
      expect(updated4 != baseline, isTrue);
      expect(baseline != updated4, isTrue);
      expect(updated4.hashCode, isNot(equals(baseline.hashCode)));
      final updated5 = baseline.copyWith(requiresUnmetered: false);
      expect(updated5.requiresUnmetered, equals(false));
      expect(updated5, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated5)));
      expect(updated5 != baseline, isTrue);
      expect(baseline != updated5, isTrue);
      expect(updated5.hashCode, isNot(equals(baseline.hashCode)));
      final updated6 = baseline.copyWith(requiresCharging: false);
      expect(updated6.requiresCharging, equals(false));
      expect(updated6, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated6)));
      expect(updated6 != baseline, isTrue);
      expect(baseline != updated6, isTrue);
      expect(updated6.hashCode, isNot(equals(baseline.hashCode)));
      final updated7 = baseline.copyWith(
        backoffPolicy: ZfaBackgroundBackoffPolicy.linear,
      );
      expect(updated7.backoffPolicy, equals(ZfaBackgroundBackoffPolicy.linear));
      expect(updated7, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated7)));
      expect(updated7 != baseline, isTrue);
      expect(baseline != updated7, isTrue);
      expect(updated7.hashCode, isNot(equals(baseline.hashCode)));
    });
    test('names the offending pointer on a bad wire field', () {
      final baseline = ZfaBackgroundSchedule.fromTrusted(
        id: 'id-alpha-0',
        taskName: 'taskName-alpha-1',
        interval: Duration(seconds: 17),
        initialDelay: Duration(seconds: 18),
        requiresNetwork: true,
        requiresUnmetered: true,
        requiresCharging: true,
        backoffPolicy: ZfaBackgroundBackoffPolicy.none,
      );
      final validWire = baseline.toWire();
      final bad0Wire = Map<String, Object?>.of(validWire);
      bad0Wire['id'] = Object();
      final bad0 = ZfaBackgroundSchedule.fromWire(bad0Wire);
      expect(bad0.isOk, isFalse);
      expect(bad0, isA<BoundaryErr<ZfaBackgroundSchedule>>());
      expect(
        (bad0 as BoundaryErr<ZfaBackgroundSchedule>).violations.any(
          (FieldViolation v) =>
              v.path == '/id' && v.expected.isNotEmpty && v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad0.getOrThrow(), throwsStateError);
      final bad1Wire = Map<String, Object?>.of(validWire);
      bad1Wire['taskName'] = Object();
      final bad1 = ZfaBackgroundSchedule.fromWire(bad1Wire);
      expect(bad1.isOk, isFalse);
      expect(bad1, isA<BoundaryErr<ZfaBackgroundSchedule>>());
      expect(
        (bad1 as BoundaryErr<ZfaBackgroundSchedule>).violations.any(
          (FieldViolation v) =>
              v.path == '/taskName' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad1.getOrThrow(), throwsStateError);
      final bad2Wire = Map<String, Object?>.of(validWire);
      bad2Wire['interval'] = Object();
      final bad2 = ZfaBackgroundSchedule.fromWire(bad2Wire);
      expect(bad2.isOk, isFalse);
      expect(bad2, isA<BoundaryErr<ZfaBackgroundSchedule>>());
      expect(
        (bad2 as BoundaryErr<ZfaBackgroundSchedule>).violations.any(
          (FieldViolation v) =>
              v.path == '/interval' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad2.getOrThrow(), throwsStateError);
      final bad3Wire = Map<String, Object?>.of(validWire);
      bad3Wire['initialDelay'] = Object();
      final bad3 = ZfaBackgroundSchedule.fromWire(bad3Wire);
      expect(bad3.isOk, isFalse);
      expect(bad3, isA<BoundaryErr<ZfaBackgroundSchedule>>());
      expect(
        (bad3 as BoundaryErr<ZfaBackgroundSchedule>).violations.any(
          (FieldViolation v) =>
              v.path == '/initialDelay' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad3.getOrThrow(), throwsStateError);
      final bad4Wire = Map<String, Object?>.of(validWire);
      bad4Wire['requiresNetwork'] = Object();
      final bad4 = ZfaBackgroundSchedule.fromWire(bad4Wire);
      expect(bad4.isOk, isFalse);
      expect(bad4, isA<BoundaryErr<ZfaBackgroundSchedule>>());
      expect(
        (bad4 as BoundaryErr<ZfaBackgroundSchedule>).violations.any(
          (FieldViolation v) =>
              v.path == '/requiresNetwork' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad4.getOrThrow(), throwsStateError);
      final bad5Wire = Map<String, Object?>.of(validWire);
      bad5Wire['requiresUnmetered'] = Object();
      final bad5 = ZfaBackgroundSchedule.fromWire(bad5Wire);
      expect(bad5.isOk, isFalse);
      expect(bad5, isA<BoundaryErr<ZfaBackgroundSchedule>>());
      expect(
        (bad5 as BoundaryErr<ZfaBackgroundSchedule>).violations.any(
          (FieldViolation v) =>
              v.path == '/requiresUnmetered' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad5.getOrThrow(), throwsStateError);
      final bad6Wire = Map<String, Object?>.of(validWire);
      bad6Wire['requiresCharging'] = Object();
      final bad6 = ZfaBackgroundSchedule.fromWire(bad6Wire);
      expect(bad6.isOk, isFalse);
      expect(bad6, isA<BoundaryErr<ZfaBackgroundSchedule>>());
      expect(
        (bad6 as BoundaryErr<ZfaBackgroundSchedule>).violations.any(
          (FieldViolation v) =>
              v.path == '/requiresCharging' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad6.getOrThrow(), throwsStateError);
      final bad7Wire = Map<String, Object?>.of(validWire);
      bad7Wire['backoffPolicy'] = Object();
      final bad7 = ZfaBackgroundSchedule.fromWire(bad7Wire);
      expect(bad7.isOk, isFalse);
      expect(bad7, isA<BoundaryErr<ZfaBackgroundSchedule>>());
      expect(
        (bad7 as BoundaryErr<ZfaBackgroundSchedule>).violations.any(
          (FieldViolation v) =>
              v.path == '/backoffPolicy' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad7.getOrThrow(), throwsStateError);
    });
    test('describes every field with its own wire key and pointer', () {
      expect(ZfaBackgroundScheduleFields.id.name, equals('id'));
      expect(ZfaBackgroundScheduleFields.id.jsonKey, equals('id'));
      expect(ZfaBackgroundScheduleFields.id.pointer, equals('/id'));
      expect(ZfaBackgroundScheduleFields.taskName.name, equals('taskName'));
      expect(ZfaBackgroundScheduleFields.taskName.jsonKey, equals('taskName'));
      expect(ZfaBackgroundScheduleFields.taskName.pointer, equals('/taskName'));
      expect(ZfaBackgroundScheduleFields.interval.name, equals('interval'));
      expect(ZfaBackgroundScheduleFields.interval.jsonKey, equals('interval'));
      expect(ZfaBackgroundScheduleFields.interval.pointer, equals('/interval'));
      expect(
        ZfaBackgroundScheduleFields.initialDelay.name,
        equals('initialDelay'),
      );
      expect(
        ZfaBackgroundScheduleFields.initialDelay.jsonKey,
        equals('initialDelay'),
      );
      expect(
        ZfaBackgroundScheduleFields.initialDelay.pointer,
        equals('/initialDelay'),
      );
      expect(
        ZfaBackgroundScheduleFields.requiresNetwork.name,
        equals('requiresNetwork'),
      );
      expect(
        ZfaBackgroundScheduleFields.requiresNetwork.jsonKey,
        equals('requiresNetwork'),
      );
      expect(
        ZfaBackgroundScheduleFields.requiresNetwork.pointer,
        equals('/requiresNetwork'),
      );
      expect(
        ZfaBackgroundScheduleFields.requiresUnmetered.name,
        equals('requiresUnmetered'),
      );
      expect(
        ZfaBackgroundScheduleFields.requiresUnmetered.jsonKey,
        equals('requiresUnmetered'),
      );
      expect(
        ZfaBackgroundScheduleFields.requiresUnmetered.pointer,
        equals('/requiresUnmetered'),
      );
      expect(
        ZfaBackgroundScheduleFields.requiresCharging.name,
        equals('requiresCharging'),
      );
      expect(
        ZfaBackgroundScheduleFields.requiresCharging.jsonKey,
        equals('requiresCharging'),
      );
      expect(
        ZfaBackgroundScheduleFields.requiresCharging.pointer,
        equals('/requiresCharging'),
      );
      expect(
        ZfaBackgroundScheduleFields.backoffPolicy.name,
        equals('backoffPolicy'),
      );
      expect(
        ZfaBackgroundScheduleFields.backoffPolicy.jsonKey,
        equals('backoffPolicy'),
      );
      expect(
        ZfaBackgroundScheduleFields.backoffPolicy.pointer,
        equals('/backoffPolicy'),
      );
      expect(ZfaBackgroundScheduleFields.all.length, 8);
      expect(ZfaBackgroundScheduleFields.all.first.name, equals('id'));
      expect(
        ZfaBackgroundScheduleFields.all.map((f) => f.name).toSet(),
        equals(<String>{
          'id',
          'taskName',
          'interval',
          'initialDelay',
          'requiresNetwork',
          'requiresUnmetered',
          'requiresCharging',
          'backoffPolicy',
        }),
      );
    });
    test('seeds deterministic, list-agreeing mock fixtures', () {
      final seededOnce = ZfaBackgroundScheduleMockData.single(seed: 3);
      expect(seededOnce, equals(ZfaBackgroundScheduleMockData.single(seed: 3)));
      final seededList = ZfaBackgroundScheduleMockData.list(count: 4);
      expect(seededList.length, 4);
      expect(
        seededList.elementAt(0),
        equals(ZfaBackgroundScheduleMockData.single(seed: 0)),
      );
      expect(
        seededList.elementAt(1),
        equals(ZfaBackgroundScheduleMockData.single(seed: 1)),
      );
      expect(
        seededList.elementAt(2),
        equals(ZfaBackgroundScheduleMockData.single(seed: 2)),
      );
      expect(
        seededList.elementAt(3),
        equals(ZfaBackgroundScheduleMockData.single(seed: 3)),
      );
      expect(
        ZfaBackgroundScheduleMockData.single(seed: 3),
        isNot(equals(ZfaBackgroundScheduleMockData.single(seed: 9))),
      );
    });
  });
}
