// GENERATED CONTRACT TEST - DO NOT MODIFY BY HAND.
// Kills ==, !=, hashCode, copyWith, toWire/fromWire BoundaryErr and resolvePath mutants in the generated part.

import 'package:test/test.dart';
import 'package:zorphy_annotation/zorphy_annotation.dart';
import 'package:zuraffa_core/src/runtime/spec/zfa_layer_spec.dart';

void main() {
  group('ZfaPersistenceDescriptor union contract', () {
    test('rejects a missing or unknown `kind` discriminator', () {
      final validWire = InMemoryPersistenceDescriptor.fromTrusted().toWire();
      final missingDiscWire = Map<String, Object?>.of(validWire);
      missingDiscWire.remove('kind');
      final missingDisc = ZfaPersistenceDescriptor.fromWire(missingDiscWire);
      expect(missingDisc.isOk, isFalse);
      expect(missingDisc, isA<BoundaryErr<ZfaPersistenceDescriptor>>());
      expect(
        (missingDisc as BoundaryErr<ZfaPersistenceDescriptor>).violations.any(
          (FieldViolation v) =>
              v.path == '/kind' && v.expected.isNotEmpty && v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => missingDisc.getOrThrow(), throwsStateError);
      final unknownDiscWire = Map<String, Object?>.of(validWire);
      unknownDiscWire['kind'] = '__unknown_variant__';
      final unknownDisc = ZfaPersistenceDescriptor.fromWire(unknownDiscWire);
      expect(unknownDisc.isOk, isFalse);
      expect(unknownDisc, isA<BoundaryErr<ZfaPersistenceDescriptor>>());
      expect(
        (unknownDisc as BoundaryErr<ZfaPersistenceDescriptor>).violations.any(
          (FieldViolation v) =>
              v.path == '/kind' && v.expected.isNotEmpty && v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => unknownDisc.getOrThrow(), throwsStateError);
      final variant0 = InMemoryPersistenceDescriptor.fromTrusted();
      final variant1 = HiveCePersistenceDescriptor.fromTrusted(
        boxName: 'boxName-alpha-10',
      );
      final variant2 = SqlitePersistenceDescriptor.fromTrusted(
        tasksTable: 'tasksTable-alpha-20',
        checkpointsTable: 'checkpointsTable-alpha-21',
        idempotencyTable: 'idempotencyTable-alpha-22',
        journalTable: 'journalTable-alpha-23',
        outboxTable: 'outboxTable-alpha-24',
      );
      final variant3 = FileWalPersistenceDescriptor.fromTrusted(
        directoryPath: 'directoryPath-alpha-30',
        schemaVersion: 131,
      );
      expect(variant0, isNot(equals(variant1)));
      expect(variant0, isNot(equals(variant2)));
      expect(variant0, isNot(equals(variant3)));
      expect(variant1, isNot(equals(variant2)));
      expect(variant1, isNot(equals(variant3)));
      expect(variant2, isNot(equals(variant3)));
    });
  });
  group('InMemoryPersistenceDescriptor generated contract', () {
    test('round-trips, compares structurally, and renders every field', () {
      final baseline = InMemoryPersistenceDescriptor.fromTrusted();
      final clone = InMemoryPersistenceDescriptor.fromTrusted();
      expect(baseline, equals(clone));
      expect(clone, equals(baseline));
      expect(baseline.hashCode, equals(clone.hashCode));
      expect(baseline, isNot(equals(Object())));
      expect(baseline.copyWith(), equals(baseline));
      final wire = baseline.toWire();
      final decoded = InMemoryPersistenceDescriptor.fromWire(
        Map<String, Object?>.of(wire),
      );
      expect(decoded.isOk, isTrue);
      expect(decoded.valueOrNull, equals(baseline));
      expect(decoded.getOrThrow().hashCode, equals(baseline.hashCode));
      final trusted = InMemoryPersistenceDescriptor.fromTrusted();
      expect(trusted, isA<InMemoryPersistenceDescriptor>());
      final rendered = baseline.toString();
      expect(rendered, contains('InMemoryPersistenceDescriptor'));
    });
    test('seeds deterministic, list-agreeing mock fixtures', () {
      final seededOnce = InMemoryPersistenceDescriptorMockData.single(seed: 3);
      expect(
        seededOnce,
        equals(InMemoryPersistenceDescriptorMockData.single(seed: 3)),
      );
      final seededList = InMemoryPersistenceDescriptorMockData.list(count: 4);
      expect(seededList.length, 4);
      expect(
        seededList.elementAt(0),
        equals(InMemoryPersistenceDescriptorMockData.single(seed: 0)),
      );
      expect(
        seededList.elementAt(1),
        equals(InMemoryPersistenceDescriptorMockData.single(seed: 1)),
      );
      expect(
        seededList.elementAt(2),
        equals(InMemoryPersistenceDescriptorMockData.single(seed: 2)),
      );
      expect(
        seededList.elementAt(3),
        equals(InMemoryPersistenceDescriptorMockData.single(seed: 3)),
      );
    });
  });
  group('HiveCePersistenceDescriptor generated contract', () {
    test('round-trips, compares structurally, and renders every field', () {
      final baseline = HiveCePersistenceDescriptor.fromTrusted(
        boxName: 'boxName-alpha-0',
      );
      final clone = HiveCePersistenceDescriptor.fromTrusted(
        boxName: 'boxName-alpha-0',
      );
      expect(baseline, equals(clone));
      expect(clone, equals(baseline));
      expect(baseline.hashCode, equals(clone.hashCode));
      expect(baseline, isNot(equals(Object())));
      expect(baseline.copyWith(), equals(baseline));
      final wire = baseline.toWire();
      final decoded = HiveCePersistenceDescriptor.fromWire(
        Map<String, Object?>.of(wire),
      );
      expect(decoded.isOk, isTrue);
      expect(decoded.valueOrNull, equals(baseline));
      expect(decoded.getOrThrow().hashCode, equals(baseline.hashCode));
      final trusted = HiveCePersistenceDescriptor.fromTrusted(
        boxName: 'boxName-alpha-0',
      );
      expect(trusted, isA<HiveCePersistenceDescriptor>());
      final rendered = baseline.toString();
      expect(rendered, contains('HiveCePersistenceDescriptor'));
      expect(rendered, contains('boxName'));
    });
    test('resolves every declared JSON pointer', () {
      final lensBoxName = HiveCePersistenceDescriptor.resolvePath('/boxName');
      expect(lensBoxName, isNotNull);
      expect(lensBoxName!.path, equals('/boxName'));
    });
    test('isolates every field in ==, hashCode and copyWith', () {
      final baseline = HiveCePersistenceDescriptor.fromTrusted(
        boxName: 'boxName-alpha-0',
      );
      final updated0 = baseline.copyWith(boxName: 'boxName-beta-1');
      expect(updated0.boxName, equals('boxName-beta-1'));
      expect(updated0, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated0)));
      expect(updated0 != baseline, isTrue);
      expect(baseline != updated0, isTrue);
      expect(updated0.hashCode, isNot(equals(baseline.hashCode)));
    });
    test('names the offending pointer on a bad wire field', () {
      final baseline = HiveCePersistenceDescriptor.fromTrusted(
        boxName: 'boxName-alpha-0',
      );
      final validWire = baseline.toWire();
      final bad0Wire = Map<String, Object?>.of(validWire);
      bad0Wire['boxName'] = Object();
      final bad0 = HiveCePersistenceDescriptor.fromWire(bad0Wire);
      expect(bad0.isOk, isFalse);
      expect(bad0, isA<BoundaryErr<HiveCePersistenceDescriptor>>());
      expect(
        (bad0 as BoundaryErr<HiveCePersistenceDescriptor>).violations.any(
          (FieldViolation v) =>
              v.path == '/boxName' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad0.getOrThrow(), throwsStateError);
    });
    test('seeds deterministic, list-agreeing mock fixtures', () {
      final seededOnce = HiveCePersistenceDescriptorMockData.single(seed: 3);
      expect(
        seededOnce,
        equals(HiveCePersistenceDescriptorMockData.single(seed: 3)),
      );
      final seededList = HiveCePersistenceDescriptorMockData.list(count: 4);
      expect(seededList.length, 4);
      expect(
        seededList.elementAt(0),
        equals(HiveCePersistenceDescriptorMockData.single(seed: 0)),
      );
      expect(
        seededList.elementAt(1),
        equals(HiveCePersistenceDescriptorMockData.single(seed: 1)),
      );
      expect(
        seededList.elementAt(2),
        equals(HiveCePersistenceDescriptorMockData.single(seed: 2)),
      );
      expect(
        seededList.elementAt(3),
        equals(HiveCePersistenceDescriptorMockData.single(seed: 3)),
      );
      expect(
        HiveCePersistenceDescriptorMockData.single(seed: 3),
        isNot(equals(HiveCePersistenceDescriptorMockData.single(seed: 9))),
      );
    });
  });
  group('SqlitePersistenceDescriptor generated contract', () {
    test('round-trips, compares structurally, and renders every field', () {
      final baseline = SqlitePersistenceDescriptor.fromTrusted(
        tasksTable: 'tasksTable-alpha-0',
        checkpointsTable: 'checkpointsTable-alpha-1',
        idempotencyTable: 'idempotencyTable-alpha-2',
        journalTable: 'journalTable-alpha-3',
        outboxTable: 'outboxTable-alpha-4',
      );
      final clone = SqlitePersistenceDescriptor.fromTrusted(
        tasksTable: 'tasksTable-alpha-0',
        checkpointsTable: 'checkpointsTable-alpha-1',
        idempotencyTable: 'idempotencyTable-alpha-2',
        journalTable: 'journalTable-alpha-3',
        outboxTable: 'outboxTable-alpha-4',
      );
      expect(baseline, equals(clone));
      expect(clone, equals(baseline));
      expect(baseline.hashCode, equals(clone.hashCode));
      expect(baseline, isNot(equals(Object())));
      expect(baseline.copyWith(), equals(baseline));
      final wire = baseline.toWire();
      final decoded = SqlitePersistenceDescriptor.fromWire(
        Map<String, Object?>.of(wire),
      );
      expect(decoded.isOk, isTrue);
      expect(decoded.valueOrNull, equals(baseline));
      expect(decoded.getOrThrow().hashCode, equals(baseline.hashCode));
      final trusted = SqlitePersistenceDescriptor.fromTrusted(
        tasksTable: 'tasksTable-alpha-0',
        checkpointsTable: 'checkpointsTable-alpha-0',
        idempotencyTable: 'idempotencyTable-alpha-0',
        journalTable: 'journalTable-alpha-0',
        outboxTable: 'outboxTable-alpha-0',
      );
      expect(trusted, isA<SqlitePersistenceDescriptor>());
      final rendered = baseline.toString();
      expect(rendered, contains('SqlitePersistenceDescriptor'));
      expect(rendered, contains('tasksTable'));
      expect(rendered, contains('checkpointsTable'));
      expect(rendered, contains('idempotencyTable'));
      expect(rendered, contains('journalTable'));
      expect(rendered, contains('outboxTable'));
    });
    test('resolves every declared JSON pointer', () {
      final lensTasksTable = SqlitePersistenceDescriptor.resolvePath(
        '/tasksTable',
      );
      expect(lensTasksTable, isNotNull);
      expect(lensTasksTable!.path, equals('/tasksTable'));
      final lensCheckpointsTable = SqlitePersistenceDescriptor.resolvePath(
        '/checkpointsTable',
      );
      expect(lensCheckpointsTable, isNotNull);
      expect(lensCheckpointsTable!.path, equals('/checkpointsTable'));
      final lensIdempotencyTable = SqlitePersistenceDescriptor.resolvePath(
        '/idempotencyTable',
      );
      expect(lensIdempotencyTable, isNotNull);
      expect(lensIdempotencyTable!.path, equals('/idempotencyTable'));
      final lensJournalTable = SqlitePersistenceDescriptor.resolvePath(
        '/journalTable',
      );
      expect(lensJournalTable, isNotNull);
      expect(lensJournalTable!.path, equals('/journalTable'));
      final lensOutboxTable = SqlitePersistenceDescriptor.resolvePath(
        '/outboxTable',
      );
      expect(lensOutboxTable, isNotNull);
      expect(lensOutboxTable!.path, equals('/outboxTable'));
    });
    test('isolates every field in ==, hashCode and copyWith', () {
      final baseline = SqlitePersistenceDescriptor.fromTrusted(
        tasksTable: 'tasksTable-alpha-0',
        checkpointsTable: 'checkpointsTable-alpha-1',
        idempotencyTable: 'idempotencyTable-alpha-2',
        journalTable: 'journalTable-alpha-3',
        outboxTable: 'outboxTable-alpha-4',
      );
      final updated0 = baseline.copyWith(tasksTable: 'tasksTable-beta-1');
      expect(updated0.tasksTable, equals('tasksTable-beta-1'));
      expect(updated0, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated0)));
      expect(updated0 != baseline, isTrue);
      expect(baseline != updated0, isTrue);
      expect(updated0.hashCode, isNot(equals(baseline.hashCode)));
      final updated1 = baseline.copyWith(
        checkpointsTable: 'checkpointsTable-beta-2',
      );
      expect(updated1.checkpointsTable, equals('checkpointsTable-beta-2'));
      expect(updated1, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated1)));
      expect(updated1 != baseline, isTrue);
      expect(baseline != updated1, isTrue);
      expect(updated1.hashCode, isNot(equals(baseline.hashCode)));
      final updated2 = baseline.copyWith(
        idempotencyTable: 'idempotencyTable-beta-3',
      );
      expect(updated2.idempotencyTable, equals('idempotencyTable-beta-3'));
      expect(updated2, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated2)));
      expect(updated2 != baseline, isTrue);
      expect(baseline != updated2, isTrue);
      expect(updated2.hashCode, isNot(equals(baseline.hashCode)));
      final updated3 = baseline.copyWith(journalTable: 'journalTable-beta-4');
      expect(updated3.journalTable, equals('journalTable-beta-4'));
      expect(updated3, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated3)));
      expect(updated3 != baseline, isTrue);
      expect(baseline != updated3, isTrue);
      expect(updated3.hashCode, isNot(equals(baseline.hashCode)));
      final updated4 = baseline.copyWith(outboxTable: 'outboxTable-beta-5');
      expect(updated4.outboxTable, equals('outboxTable-beta-5'));
      expect(updated4, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated4)));
      expect(updated4 != baseline, isTrue);
      expect(baseline != updated4, isTrue);
      expect(updated4.hashCode, isNot(equals(baseline.hashCode)));
    });
    test('names the offending pointer on a bad wire field', () {
      final baseline = SqlitePersistenceDescriptor.fromTrusted(
        tasksTable: 'tasksTable-alpha-0',
        checkpointsTable: 'checkpointsTable-alpha-1',
        idempotencyTable: 'idempotencyTable-alpha-2',
        journalTable: 'journalTable-alpha-3',
        outboxTable: 'outboxTable-alpha-4',
      );
      final validWire = baseline.toWire();
      final bad0Wire = Map<String, Object?>.of(validWire);
      bad0Wire['tasksTable'] = Object();
      final bad0 = SqlitePersistenceDescriptor.fromWire(bad0Wire);
      expect(bad0.isOk, isFalse);
      expect(bad0, isA<BoundaryErr<SqlitePersistenceDescriptor>>());
      expect(
        (bad0 as BoundaryErr<SqlitePersistenceDescriptor>).violations.any(
          (FieldViolation v) =>
              v.path == '/tasksTable' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad0.getOrThrow(), throwsStateError);
      final bad1Wire = Map<String, Object?>.of(validWire);
      bad1Wire['checkpointsTable'] = Object();
      final bad1 = SqlitePersistenceDescriptor.fromWire(bad1Wire);
      expect(bad1.isOk, isFalse);
      expect(bad1, isA<BoundaryErr<SqlitePersistenceDescriptor>>());
      expect(
        (bad1 as BoundaryErr<SqlitePersistenceDescriptor>).violations.any(
          (FieldViolation v) =>
              v.path == '/checkpointsTable' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad1.getOrThrow(), throwsStateError);
      final bad2Wire = Map<String, Object?>.of(validWire);
      bad2Wire['idempotencyTable'] = Object();
      final bad2 = SqlitePersistenceDescriptor.fromWire(bad2Wire);
      expect(bad2.isOk, isFalse);
      expect(bad2, isA<BoundaryErr<SqlitePersistenceDescriptor>>());
      expect(
        (bad2 as BoundaryErr<SqlitePersistenceDescriptor>).violations.any(
          (FieldViolation v) =>
              v.path == '/idempotencyTable' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad2.getOrThrow(), throwsStateError);
      final bad3Wire = Map<String, Object?>.of(validWire);
      bad3Wire['journalTable'] = Object();
      final bad3 = SqlitePersistenceDescriptor.fromWire(bad3Wire);
      expect(bad3.isOk, isFalse);
      expect(bad3, isA<BoundaryErr<SqlitePersistenceDescriptor>>());
      expect(
        (bad3 as BoundaryErr<SqlitePersistenceDescriptor>).violations.any(
          (FieldViolation v) =>
              v.path == '/journalTable' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad3.getOrThrow(), throwsStateError);
      final bad4Wire = Map<String, Object?>.of(validWire);
      bad4Wire['outboxTable'] = Object();
      final bad4 = SqlitePersistenceDescriptor.fromWire(bad4Wire);
      expect(bad4.isOk, isFalse);
      expect(bad4, isA<BoundaryErr<SqlitePersistenceDescriptor>>());
      expect(
        (bad4 as BoundaryErr<SqlitePersistenceDescriptor>).violations.any(
          (FieldViolation v) =>
              v.path == '/outboxTable' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad4.getOrThrow(), throwsStateError);
    });
    test('seeds deterministic, list-agreeing mock fixtures', () {
      final seededOnce = SqlitePersistenceDescriptorMockData.single(seed: 3);
      expect(
        seededOnce,
        equals(SqlitePersistenceDescriptorMockData.single(seed: 3)),
      );
      final seededList = SqlitePersistenceDescriptorMockData.list(count: 4);
      expect(seededList.length, 4);
      expect(
        seededList.elementAt(0),
        equals(SqlitePersistenceDescriptorMockData.single(seed: 0)),
      );
      expect(
        seededList.elementAt(1),
        equals(SqlitePersistenceDescriptorMockData.single(seed: 1)),
      );
      expect(
        seededList.elementAt(2),
        equals(SqlitePersistenceDescriptorMockData.single(seed: 2)),
      );
      expect(
        seededList.elementAt(3),
        equals(SqlitePersistenceDescriptorMockData.single(seed: 3)),
      );
      expect(
        SqlitePersistenceDescriptorMockData.single(seed: 3),
        isNot(equals(SqlitePersistenceDescriptorMockData.single(seed: 9))),
      );
    });
  });
  group('FileWalPersistenceDescriptor generated contract', () {
    test('round-trips, compares structurally, and renders every field', () {
      final baseline = FileWalPersistenceDescriptor.fromTrusted(
        directoryPath: 'directoryPath-alpha-0',
        schemaVersion: 101,
      );
      final clone = FileWalPersistenceDescriptor.fromTrusted(
        directoryPath: 'directoryPath-alpha-0',
        schemaVersion: 101,
      );
      expect(baseline, equals(clone));
      expect(clone, equals(baseline));
      expect(baseline.hashCode, equals(clone.hashCode));
      expect(baseline, isNot(equals(Object())));
      expect(baseline.copyWith(), equals(baseline));
      final wire = baseline.toWire();
      final decoded = FileWalPersistenceDescriptor.fromWire(
        Map<String, Object?>.of(wire),
      );
      expect(decoded.isOk, isTrue);
      expect(decoded.valueOrNull, equals(baseline));
      expect(decoded.getOrThrow().hashCode, equals(baseline.hashCode));
      final trusted = FileWalPersistenceDescriptor.fromTrusted(
        directoryPath: 'directoryPath-alpha-0',
        schemaVersion: 100,
      );
      expect(trusted, isA<FileWalPersistenceDescriptor>());
      final rendered = baseline.toString();
      expect(rendered, contains('FileWalPersistenceDescriptor'));
      expect(rendered, contains('directoryPath'));
      expect(rendered, contains('schemaVersion'));
    });
    test('resolves every declared JSON pointer', () {
      final lensDirectoryPath = FileWalPersistenceDescriptor.resolvePath(
        '/directoryPath',
      );
      expect(lensDirectoryPath, isNotNull);
      expect(lensDirectoryPath!.path, equals('/directoryPath'));
      final lensSchemaVersion = FileWalPersistenceDescriptor.resolvePath(
        '/schemaVersion',
      );
      expect(lensSchemaVersion, isNotNull);
      expect(lensSchemaVersion!.path, equals('/schemaVersion'));
    });
    test('isolates every field in ==, hashCode and copyWith', () {
      final baseline = FileWalPersistenceDescriptor.fromTrusted(
        directoryPath: 'directoryPath-alpha-0',
        schemaVersion: 101,
      );
      final updated0 = baseline.copyWith(directoryPath: 'directoryPath-beta-1');
      expect(updated0.directoryPath, equals('directoryPath-beta-1'));
      expect(updated0, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated0)));
      expect(updated0 != baseline, isTrue);
      expect(baseline != updated0, isTrue);
      expect(updated0.hashCode, isNot(equals(baseline.hashCode)));
      final updated1 = baseline.copyWith(schemaVersion: 201);
      expect(updated1.schemaVersion, equals(201));
      expect(updated1, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated1)));
      expect(updated1 != baseline, isTrue);
      expect(baseline != updated1, isTrue);
      expect(updated1.hashCode, isNot(equals(baseline.hashCode)));
    });
    test('names the offending pointer on a bad wire field', () {
      final baseline = FileWalPersistenceDescriptor.fromTrusted(
        directoryPath: 'directoryPath-alpha-0',
        schemaVersion: 101,
      );
      final validWire = baseline.toWire();
      final bad0Wire = Map<String, Object?>.of(validWire);
      bad0Wire['directoryPath'] = Object();
      final bad0 = FileWalPersistenceDescriptor.fromWire(bad0Wire);
      expect(bad0.isOk, isFalse);
      expect(bad0, isA<BoundaryErr<FileWalPersistenceDescriptor>>());
      expect(
        (bad0 as BoundaryErr<FileWalPersistenceDescriptor>).violations.any(
          (FieldViolation v) =>
              v.path == '/directoryPath' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad0.getOrThrow(), throwsStateError);
      final bad1Wire = Map<String, Object?>.of(validWire);
      bad1Wire['schemaVersion'] = Object();
      final bad1 = FileWalPersistenceDescriptor.fromWire(bad1Wire);
      expect(bad1.isOk, isFalse);
      expect(bad1, isA<BoundaryErr<FileWalPersistenceDescriptor>>());
      expect(
        (bad1 as BoundaryErr<FileWalPersistenceDescriptor>).violations.any(
          (FieldViolation v) =>
              v.path == '/schemaVersion' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad1.getOrThrow(), throwsStateError);
    });
    test('seeds deterministic, list-agreeing mock fixtures', () {
      final seededOnce = FileWalPersistenceDescriptorMockData.single(seed: 3);
      expect(
        seededOnce,
        equals(FileWalPersistenceDescriptorMockData.single(seed: 3)),
      );
      final seededList = FileWalPersistenceDescriptorMockData.list(count: 4);
      expect(seededList.length, 4);
      expect(
        seededList.elementAt(0),
        equals(FileWalPersistenceDescriptorMockData.single(seed: 0)),
      );
      expect(
        seededList.elementAt(1),
        equals(FileWalPersistenceDescriptorMockData.single(seed: 1)),
      );
      expect(
        seededList.elementAt(2),
        equals(FileWalPersistenceDescriptorMockData.single(seed: 2)),
      );
      expect(
        seededList.elementAt(3),
        equals(FileWalPersistenceDescriptorMockData.single(seed: 3)),
      );
      expect(
        FileWalPersistenceDescriptorMockData.single(seed: 3),
        isNot(equals(FileWalPersistenceDescriptorMockData.single(seed: 9))),
      );
    });
  });
  group('InMemoryPersistenceDescriptor generated contract', () {
    test('round-trips, compares structurally, and renders every field', () {
      final baseline = InMemoryPersistenceDescriptor.fromTrusted();
      final clone = InMemoryPersistenceDescriptor.fromTrusted();
      expect(baseline, equals(clone));
      expect(clone, equals(baseline));
      expect(baseline.hashCode, equals(clone.hashCode));
      expect(baseline, isNot(equals(Object())));
      expect(baseline.copyWith(), equals(baseline));
      final wire = baseline.toWire();
      final decoded = InMemoryPersistenceDescriptor.fromWire(
        Map<String, Object?>.of(wire),
      );
      expect(decoded.isOk, isTrue);
      expect(decoded.valueOrNull, equals(baseline));
      expect(decoded.getOrThrow().hashCode, equals(baseline.hashCode));
      final trusted = InMemoryPersistenceDescriptor.fromTrusted();
      expect(trusted, isA<InMemoryPersistenceDescriptor>());
      final rendered = baseline.toString();
      expect(rendered, contains('InMemoryPersistenceDescriptor'));
    });
    test('seeds deterministic, list-agreeing mock fixtures', () {
      final seededOnce = InMemoryPersistenceDescriptorMockData.single(seed: 3);
      expect(
        seededOnce,
        equals(InMemoryPersistenceDescriptorMockData.single(seed: 3)),
      );
      final seededList = InMemoryPersistenceDescriptorMockData.list(count: 4);
      expect(seededList.length, 4);
      expect(
        seededList.elementAt(0),
        equals(InMemoryPersistenceDescriptorMockData.single(seed: 0)),
      );
      expect(
        seededList.elementAt(1),
        equals(InMemoryPersistenceDescriptorMockData.single(seed: 1)),
      );
      expect(
        seededList.elementAt(2),
        equals(InMemoryPersistenceDescriptorMockData.single(seed: 2)),
      );
      expect(
        seededList.elementAt(3),
        equals(InMemoryPersistenceDescriptorMockData.single(seed: 3)),
      );
    });
  });
  group('HiveCePersistenceDescriptor generated contract', () {
    test('round-trips, compares structurally, and renders every field', () {
      final baseline = HiveCePersistenceDescriptor.fromTrusted(
        boxName: 'boxName-alpha-0',
      );
      final clone = HiveCePersistenceDescriptor.fromTrusted(
        boxName: 'boxName-alpha-0',
      );
      expect(baseline, equals(clone));
      expect(clone, equals(baseline));
      expect(baseline.hashCode, equals(clone.hashCode));
      expect(baseline, isNot(equals(Object())));
      expect(baseline.copyWith(), equals(baseline));
      final wire = baseline.toWire();
      final decoded = HiveCePersistenceDescriptor.fromWire(
        Map<String, Object?>.of(wire),
      );
      expect(decoded.isOk, isTrue);
      expect(decoded.valueOrNull, equals(baseline));
      expect(decoded.getOrThrow().hashCode, equals(baseline.hashCode));
      final trusted = HiveCePersistenceDescriptor.fromTrusted(
        boxName: 'boxName-alpha-0',
      );
      expect(trusted, isA<HiveCePersistenceDescriptor>());
      final rendered = baseline.toString();
      expect(rendered, contains('HiveCePersistenceDescriptor'));
      expect(rendered, contains('boxName'));
    });
    test('resolves every declared JSON pointer', () {
      final lensBoxName = HiveCePersistenceDescriptor.resolvePath('/boxName');
      expect(lensBoxName, isNotNull);
      expect(lensBoxName!.path, equals('/boxName'));
    });
    test('isolates every field in ==, hashCode and copyWith', () {
      final baseline = HiveCePersistenceDescriptor.fromTrusted(
        boxName: 'boxName-alpha-0',
      );
      final updated0 = baseline.copyWith(boxName: 'boxName-beta-1');
      expect(updated0.boxName, equals('boxName-beta-1'));
      expect(updated0, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated0)));
      expect(updated0 != baseline, isTrue);
      expect(baseline != updated0, isTrue);
      expect(updated0.hashCode, isNot(equals(baseline.hashCode)));
    });
    test('names the offending pointer on a bad wire field', () {
      final baseline = HiveCePersistenceDescriptor.fromTrusted(
        boxName: 'boxName-alpha-0',
      );
      final validWire = baseline.toWire();
      final bad0Wire = Map<String, Object?>.of(validWire);
      bad0Wire['boxName'] = Object();
      final bad0 = HiveCePersistenceDescriptor.fromWire(bad0Wire);
      expect(bad0.isOk, isFalse);
      expect(bad0, isA<BoundaryErr<HiveCePersistenceDescriptor>>());
      expect(
        (bad0 as BoundaryErr<HiveCePersistenceDescriptor>).violations.any(
          (FieldViolation v) =>
              v.path == '/boxName' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad0.getOrThrow(), throwsStateError);
    });
    test('describes every field with its own wire key and pointer', () {
      expect(HiveCePersistenceDescriptorFields.boxName.name, equals('boxName'));
      expect(
        HiveCePersistenceDescriptorFields.boxName.jsonKey,
        equals('boxName'),
      );
      expect(
        HiveCePersistenceDescriptorFields.boxName.pointer,
        equals('/boxName'),
      );
      expect(HiveCePersistenceDescriptorFields.all.length, 1);
      expect(
        HiveCePersistenceDescriptorFields.all.first.name,
        equals('boxName'),
      );
      expect(
        HiveCePersistenceDescriptorFields.all.map((f) => f.name).toSet(),
        equals(<String>{'boxName'}),
      );
    });
    test('seeds deterministic, list-agreeing mock fixtures', () {
      final seededOnce = HiveCePersistenceDescriptorMockData.single(seed: 3);
      expect(
        seededOnce,
        equals(HiveCePersistenceDescriptorMockData.single(seed: 3)),
      );
      final seededList = HiveCePersistenceDescriptorMockData.list(count: 4);
      expect(seededList.length, 4);
      expect(
        seededList.elementAt(0),
        equals(HiveCePersistenceDescriptorMockData.single(seed: 0)),
      );
      expect(
        seededList.elementAt(1),
        equals(HiveCePersistenceDescriptorMockData.single(seed: 1)),
      );
      expect(
        seededList.elementAt(2),
        equals(HiveCePersistenceDescriptorMockData.single(seed: 2)),
      );
      expect(
        seededList.elementAt(3),
        equals(HiveCePersistenceDescriptorMockData.single(seed: 3)),
      );
      expect(
        HiveCePersistenceDescriptorMockData.single(seed: 3),
        isNot(equals(HiveCePersistenceDescriptorMockData.single(seed: 9))),
      );
    });
  });
  group('SqlitePersistenceDescriptor generated contract', () {
    test('round-trips, compares structurally, and renders every field', () {
      final baseline = SqlitePersistenceDescriptor.fromTrusted(
        tasksTable: 'tasksTable-alpha-0',
        checkpointsTable: 'checkpointsTable-alpha-1',
        idempotencyTable: 'idempotencyTable-alpha-2',
        journalTable: 'journalTable-alpha-3',
        outboxTable: 'outboxTable-alpha-4',
      );
      final clone = SqlitePersistenceDescriptor.fromTrusted(
        tasksTable: 'tasksTable-alpha-0',
        checkpointsTable: 'checkpointsTable-alpha-1',
        idempotencyTable: 'idempotencyTable-alpha-2',
        journalTable: 'journalTable-alpha-3',
        outboxTable: 'outboxTable-alpha-4',
      );
      expect(baseline, equals(clone));
      expect(clone, equals(baseline));
      expect(baseline.hashCode, equals(clone.hashCode));
      expect(baseline, isNot(equals(Object())));
      expect(baseline.copyWith(), equals(baseline));
      final wire = baseline.toWire();
      final decoded = SqlitePersistenceDescriptor.fromWire(
        Map<String, Object?>.of(wire),
      );
      expect(decoded.isOk, isTrue);
      expect(decoded.valueOrNull, equals(baseline));
      expect(decoded.getOrThrow().hashCode, equals(baseline.hashCode));
      final trusted = SqlitePersistenceDescriptor.fromTrusted(
        tasksTable: 'tasksTable-alpha-0',
        checkpointsTable: 'checkpointsTable-alpha-0',
        idempotencyTable: 'idempotencyTable-alpha-0',
        journalTable: 'journalTable-alpha-0',
        outboxTable: 'outboxTable-alpha-0',
      );
      expect(trusted, isA<SqlitePersistenceDescriptor>());
      final rendered = baseline.toString();
      expect(rendered, contains('SqlitePersistenceDescriptor'));
      expect(rendered, contains('tasksTable'));
      expect(rendered, contains('checkpointsTable'));
      expect(rendered, contains('idempotencyTable'));
      expect(rendered, contains('journalTable'));
      expect(rendered, contains('outboxTable'));
    });
    test('resolves every declared JSON pointer', () {
      final lensTasksTable = SqlitePersistenceDescriptor.resolvePath(
        '/tasksTable',
      );
      expect(lensTasksTable, isNotNull);
      expect(lensTasksTable!.path, equals('/tasksTable'));
      final lensCheckpointsTable = SqlitePersistenceDescriptor.resolvePath(
        '/checkpointsTable',
      );
      expect(lensCheckpointsTable, isNotNull);
      expect(lensCheckpointsTable!.path, equals('/checkpointsTable'));
      final lensIdempotencyTable = SqlitePersistenceDescriptor.resolvePath(
        '/idempotencyTable',
      );
      expect(lensIdempotencyTable, isNotNull);
      expect(lensIdempotencyTable!.path, equals('/idempotencyTable'));
      final lensJournalTable = SqlitePersistenceDescriptor.resolvePath(
        '/journalTable',
      );
      expect(lensJournalTable, isNotNull);
      expect(lensJournalTable!.path, equals('/journalTable'));
      final lensOutboxTable = SqlitePersistenceDescriptor.resolvePath(
        '/outboxTable',
      );
      expect(lensOutboxTable, isNotNull);
      expect(lensOutboxTable!.path, equals('/outboxTable'));
    });
    test('isolates every field in ==, hashCode and copyWith', () {
      final baseline = SqlitePersistenceDescriptor.fromTrusted(
        tasksTable: 'tasksTable-alpha-0',
        checkpointsTable: 'checkpointsTable-alpha-1',
        idempotencyTable: 'idempotencyTable-alpha-2',
        journalTable: 'journalTable-alpha-3',
        outboxTable: 'outboxTable-alpha-4',
      );
      final updated0 = baseline.copyWith(tasksTable: 'tasksTable-beta-1');
      expect(updated0.tasksTable, equals('tasksTable-beta-1'));
      expect(updated0, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated0)));
      expect(updated0 != baseline, isTrue);
      expect(baseline != updated0, isTrue);
      expect(updated0.hashCode, isNot(equals(baseline.hashCode)));
      final updated1 = baseline.copyWith(
        checkpointsTable: 'checkpointsTable-beta-2',
      );
      expect(updated1.checkpointsTable, equals('checkpointsTable-beta-2'));
      expect(updated1, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated1)));
      expect(updated1 != baseline, isTrue);
      expect(baseline != updated1, isTrue);
      expect(updated1.hashCode, isNot(equals(baseline.hashCode)));
      final updated2 = baseline.copyWith(
        idempotencyTable: 'idempotencyTable-beta-3',
      );
      expect(updated2.idempotencyTable, equals('idempotencyTable-beta-3'));
      expect(updated2, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated2)));
      expect(updated2 != baseline, isTrue);
      expect(baseline != updated2, isTrue);
      expect(updated2.hashCode, isNot(equals(baseline.hashCode)));
      final updated3 = baseline.copyWith(journalTable: 'journalTable-beta-4');
      expect(updated3.journalTable, equals('journalTable-beta-4'));
      expect(updated3, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated3)));
      expect(updated3 != baseline, isTrue);
      expect(baseline != updated3, isTrue);
      expect(updated3.hashCode, isNot(equals(baseline.hashCode)));
      final updated4 = baseline.copyWith(outboxTable: 'outboxTable-beta-5');
      expect(updated4.outboxTable, equals('outboxTable-beta-5'));
      expect(updated4, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated4)));
      expect(updated4 != baseline, isTrue);
      expect(baseline != updated4, isTrue);
      expect(updated4.hashCode, isNot(equals(baseline.hashCode)));
    });
    test('names the offending pointer on a bad wire field', () {
      final baseline = SqlitePersistenceDescriptor.fromTrusted(
        tasksTable: 'tasksTable-alpha-0',
        checkpointsTable: 'checkpointsTable-alpha-1',
        idempotencyTable: 'idempotencyTable-alpha-2',
        journalTable: 'journalTable-alpha-3',
        outboxTable: 'outboxTable-alpha-4',
      );
      final validWire = baseline.toWire();
      final bad0Wire = Map<String, Object?>.of(validWire);
      bad0Wire['tasksTable'] = Object();
      final bad0 = SqlitePersistenceDescriptor.fromWire(bad0Wire);
      expect(bad0.isOk, isFalse);
      expect(bad0, isA<BoundaryErr<SqlitePersistenceDescriptor>>());
      expect(
        (bad0 as BoundaryErr<SqlitePersistenceDescriptor>).violations.any(
          (FieldViolation v) =>
              v.path == '/tasksTable' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad0.getOrThrow(), throwsStateError);
      final bad1Wire = Map<String, Object?>.of(validWire);
      bad1Wire['checkpointsTable'] = Object();
      final bad1 = SqlitePersistenceDescriptor.fromWire(bad1Wire);
      expect(bad1.isOk, isFalse);
      expect(bad1, isA<BoundaryErr<SqlitePersistenceDescriptor>>());
      expect(
        (bad1 as BoundaryErr<SqlitePersistenceDescriptor>).violations.any(
          (FieldViolation v) =>
              v.path == '/checkpointsTable' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad1.getOrThrow(), throwsStateError);
      final bad2Wire = Map<String, Object?>.of(validWire);
      bad2Wire['idempotencyTable'] = Object();
      final bad2 = SqlitePersistenceDescriptor.fromWire(bad2Wire);
      expect(bad2.isOk, isFalse);
      expect(bad2, isA<BoundaryErr<SqlitePersistenceDescriptor>>());
      expect(
        (bad2 as BoundaryErr<SqlitePersistenceDescriptor>).violations.any(
          (FieldViolation v) =>
              v.path == '/idempotencyTable' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad2.getOrThrow(), throwsStateError);
      final bad3Wire = Map<String, Object?>.of(validWire);
      bad3Wire['journalTable'] = Object();
      final bad3 = SqlitePersistenceDescriptor.fromWire(bad3Wire);
      expect(bad3.isOk, isFalse);
      expect(bad3, isA<BoundaryErr<SqlitePersistenceDescriptor>>());
      expect(
        (bad3 as BoundaryErr<SqlitePersistenceDescriptor>).violations.any(
          (FieldViolation v) =>
              v.path == '/journalTable' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad3.getOrThrow(), throwsStateError);
      final bad4Wire = Map<String, Object?>.of(validWire);
      bad4Wire['outboxTable'] = Object();
      final bad4 = SqlitePersistenceDescriptor.fromWire(bad4Wire);
      expect(bad4.isOk, isFalse);
      expect(bad4, isA<BoundaryErr<SqlitePersistenceDescriptor>>());
      expect(
        (bad4 as BoundaryErr<SqlitePersistenceDescriptor>).violations.any(
          (FieldViolation v) =>
              v.path == '/outboxTable' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad4.getOrThrow(), throwsStateError);
    });
    test('describes every field with its own wire key and pointer', () {
      expect(
        SqlitePersistenceDescriptorFields.tasksTable.name,
        equals('tasksTable'),
      );
      expect(
        SqlitePersistenceDescriptorFields.tasksTable.jsonKey,
        equals('tasksTable'),
      );
      expect(
        SqlitePersistenceDescriptorFields.tasksTable.pointer,
        equals('/tasksTable'),
      );
      expect(
        SqlitePersistenceDescriptorFields.checkpointsTable.name,
        equals('checkpointsTable'),
      );
      expect(
        SqlitePersistenceDescriptorFields.checkpointsTable.jsonKey,
        equals('checkpointsTable'),
      );
      expect(
        SqlitePersistenceDescriptorFields.checkpointsTable.pointer,
        equals('/checkpointsTable'),
      );
      expect(
        SqlitePersistenceDescriptorFields.idempotencyTable.name,
        equals('idempotencyTable'),
      );
      expect(
        SqlitePersistenceDescriptorFields.idempotencyTable.jsonKey,
        equals('idempotencyTable'),
      );
      expect(
        SqlitePersistenceDescriptorFields.idempotencyTable.pointer,
        equals('/idempotencyTable'),
      );
      expect(
        SqlitePersistenceDescriptorFields.journalTable.name,
        equals('journalTable'),
      );
      expect(
        SqlitePersistenceDescriptorFields.journalTable.jsonKey,
        equals('journalTable'),
      );
      expect(
        SqlitePersistenceDescriptorFields.journalTable.pointer,
        equals('/journalTable'),
      );
      expect(
        SqlitePersistenceDescriptorFields.outboxTable.name,
        equals('outboxTable'),
      );
      expect(
        SqlitePersistenceDescriptorFields.outboxTable.jsonKey,
        equals('outboxTable'),
      );
      expect(
        SqlitePersistenceDescriptorFields.outboxTable.pointer,
        equals('/outboxTable'),
      );
      expect(SqlitePersistenceDescriptorFields.all.length, 5);
      expect(
        SqlitePersistenceDescriptorFields.all.first.name,
        equals('tasksTable'),
      );
      expect(
        SqlitePersistenceDescriptorFields.all.map((f) => f.name).toSet(),
        equals(<String>{
          'tasksTable',
          'checkpointsTable',
          'idempotencyTable',
          'journalTable',
          'outboxTable',
        }),
      );
    });
    test('seeds deterministic, list-agreeing mock fixtures', () {
      final seededOnce = SqlitePersistenceDescriptorMockData.single(seed: 3);
      expect(
        seededOnce,
        equals(SqlitePersistenceDescriptorMockData.single(seed: 3)),
      );
      final seededList = SqlitePersistenceDescriptorMockData.list(count: 4);
      expect(seededList.length, 4);
      expect(
        seededList.elementAt(0),
        equals(SqlitePersistenceDescriptorMockData.single(seed: 0)),
      );
      expect(
        seededList.elementAt(1),
        equals(SqlitePersistenceDescriptorMockData.single(seed: 1)),
      );
      expect(
        seededList.elementAt(2),
        equals(SqlitePersistenceDescriptorMockData.single(seed: 2)),
      );
      expect(
        seededList.elementAt(3),
        equals(SqlitePersistenceDescriptorMockData.single(seed: 3)),
      );
      expect(
        SqlitePersistenceDescriptorMockData.single(seed: 3),
        isNot(equals(SqlitePersistenceDescriptorMockData.single(seed: 9))),
      );
    });
  });
  group('FileWalPersistenceDescriptor generated contract', () {
    test('round-trips, compares structurally, and renders every field', () {
      final baseline = FileWalPersistenceDescriptor.fromTrusted(
        directoryPath: 'directoryPath-alpha-0',
        schemaVersion: 101,
      );
      final clone = FileWalPersistenceDescriptor.fromTrusted(
        directoryPath: 'directoryPath-alpha-0',
        schemaVersion: 101,
      );
      expect(baseline, equals(clone));
      expect(clone, equals(baseline));
      expect(baseline.hashCode, equals(clone.hashCode));
      expect(baseline, isNot(equals(Object())));
      expect(baseline.copyWith(), equals(baseline));
      final wire = baseline.toWire();
      final decoded = FileWalPersistenceDescriptor.fromWire(
        Map<String, Object?>.of(wire),
      );
      expect(decoded.isOk, isTrue);
      expect(decoded.valueOrNull, equals(baseline));
      expect(decoded.getOrThrow().hashCode, equals(baseline.hashCode));
      final trusted = FileWalPersistenceDescriptor.fromTrusted(
        directoryPath: 'directoryPath-alpha-0',
        schemaVersion: 100,
      );
      expect(trusted, isA<FileWalPersistenceDescriptor>());
      final rendered = baseline.toString();
      expect(rendered, contains('FileWalPersistenceDescriptor'));
      expect(rendered, contains('directoryPath'));
      expect(rendered, contains('schemaVersion'));
    });
    test('resolves every declared JSON pointer', () {
      final lensDirectoryPath = FileWalPersistenceDescriptor.resolvePath(
        '/directoryPath',
      );
      expect(lensDirectoryPath, isNotNull);
      expect(lensDirectoryPath!.path, equals('/directoryPath'));
      final lensSchemaVersion = FileWalPersistenceDescriptor.resolvePath(
        '/schemaVersion',
      );
      expect(lensSchemaVersion, isNotNull);
      expect(lensSchemaVersion!.path, equals('/schemaVersion'));
    });
    test('isolates every field in ==, hashCode and copyWith', () {
      final baseline = FileWalPersistenceDescriptor.fromTrusted(
        directoryPath: 'directoryPath-alpha-0',
        schemaVersion: 101,
      );
      final updated0 = baseline.copyWith(directoryPath: 'directoryPath-beta-1');
      expect(updated0.directoryPath, equals('directoryPath-beta-1'));
      expect(updated0, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated0)));
      expect(updated0 != baseline, isTrue);
      expect(baseline != updated0, isTrue);
      expect(updated0.hashCode, isNot(equals(baseline.hashCode)));
      final updated1 = baseline.copyWith(schemaVersion: 201);
      expect(updated1.schemaVersion, equals(201));
      expect(updated1, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated1)));
      expect(updated1 != baseline, isTrue);
      expect(baseline != updated1, isTrue);
      expect(updated1.hashCode, isNot(equals(baseline.hashCode)));
    });
    test('names the offending pointer on a bad wire field', () {
      final baseline = FileWalPersistenceDescriptor.fromTrusted(
        directoryPath: 'directoryPath-alpha-0',
        schemaVersion: 101,
      );
      final validWire = baseline.toWire();
      final bad0Wire = Map<String, Object?>.of(validWire);
      bad0Wire['directoryPath'] = Object();
      final bad0 = FileWalPersistenceDescriptor.fromWire(bad0Wire);
      expect(bad0.isOk, isFalse);
      expect(bad0, isA<BoundaryErr<FileWalPersistenceDescriptor>>());
      expect(
        (bad0 as BoundaryErr<FileWalPersistenceDescriptor>).violations.any(
          (FieldViolation v) =>
              v.path == '/directoryPath' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad0.getOrThrow(), throwsStateError);
      final bad1Wire = Map<String, Object?>.of(validWire);
      bad1Wire['schemaVersion'] = Object();
      final bad1 = FileWalPersistenceDescriptor.fromWire(bad1Wire);
      expect(bad1.isOk, isFalse);
      expect(bad1, isA<BoundaryErr<FileWalPersistenceDescriptor>>());
      expect(
        (bad1 as BoundaryErr<FileWalPersistenceDescriptor>).violations.any(
          (FieldViolation v) =>
              v.path == '/schemaVersion' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad1.getOrThrow(), throwsStateError);
    });
    test('describes every field with its own wire key and pointer', () {
      expect(
        FileWalPersistenceDescriptorFields.directoryPath.name,
        equals('directoryPath'),
      );
      expect(
        FileWalPersistenceDescriptorFields.directoryPath.jsonKey,
        equals('directoryPath'),
      );
      expect(
        FileWalPersistenceDescriptorFields.directoryPath.pointer,
        equals('/directoryPath'),
      );
      expect(
        FileWalPersistenceDescriptorFields.schemaVersion.name,
        equals('schemaVersion'),
      );
      expect(
        FileWalPersistenceDescriptorFields.schemaVersion.jsonKey,
        equals('schemaVersion'),
      );
      expect(
        FileWalPersistenceDescriptorFields.schemaVersion.pointer,
        equals('/schemaVersion'),
      );
      expect(FileWalPersistenceDescriptorFields.all.length, 2);
      expect(
        FileWalPersistenceDescriptorFields.all.first.name,
        equals('directoryPath'),
      );
      expect(
        FileWalPersistenceDescriptorFields.all.map((f) => f.name).toSet(),
        equals(<String>{'directoryPath', 'schemaVersion'}),
      );
    });
    test('seeds deterministic, list-agreeing mock fixtures', () {
      final seededOnce = FileWalPersistenceDescriptorMockData.single(seed: 3);
      expect(
        seededOnce,
        equals(FileWalPersistenceDescriptorMockData.single(seed: 3)),
      );
      final seededList = FileWalPersistenceDescriptorMockData.list(count: 4);
      expect(seededList.length, 4);
      expect(
        seededList.elementAt(0),
        equals(FileWalPersistenceDescriptorMockData.single(seed: 0)),
      );
      expect(
        seededList.elementAt(1),
        equals(FileWalPersistenceDescriptorMockData.single(seed: 1)),
      );
      expect(
        seededList.elementAt(2),
        equals(FileWalPersistenceDescriptorMockData.single(seed: 2)),
      );
      expect(
        seededList.elementAt(3),
        equals(FileWalPersistenceDescriptorMockData.single(seed: 3)),
      );
      expect(
        FileWalPersistenceDescriptorMockData.single(seed: 3),
        isNot(equals(FileWalPersistenceDescriptorMockData.single(seed: 9))),
      );
    });
  });
  group('ZfaSingletonPolicy union contract', () {
    test('rejects a missing or unknown `kind` discriminator', () {
      final validWire = EagerSingletonPolicy.fromTrusted().toWire();
      final missingDiscWire = Map<String, Object?>.of(validWire);
      missingDiscWire.remove('kind');
      final missingDisc = ZfaSingletonPolicy.fromWire(missingDiscWire);
      expect(missingDisc.isOk, isFalse);
      expect(missingDisc, isA<BoundaryErr<ZfaSingletonPolicy>>());
      expect(
        (missingDisc as BoundaryErr<ZfaSingletonPolicy>).violations.any(
          (FieldViolation v) =>
              v.path == '/kind' && v.expected.isNotEmpty && v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => missingDisc.getOrThrow(), throwsStateError);
      final unknownDiscWire = Map<String, Object?>.of(validWire);
      unknownDiscWire['kind'] = '__unknown_variant__';
      final unknownDisc = ZfaSingletonPolicy.fromWire(unknownDiscWire);
      expect(unknownDisc.isOk, isFalse);
      expect(unknownDisc, isA<BoundaryErr<ZfaSingletonPolicy>>());
      expect(
        (unknownDisc as BoundaryErr<ZfaSingletonPolicy>).violations.any(
          (FieldViolation v) =>
              v.path == '/kind' && v.expected.isNotEmpty && v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => unknownDisc.getOrThrow(), throwsStateError);
      final variant0 = EagerSingletonPolicy.fromTrusted();
      final variant1 = LazySingletonPolicy.fromTrusted();
      expect(variant0, isNot(equals(variant1)));
    });
  });
  group('EagerSingletonPolicy generated contract', () {
    test('round-trips, compares structurally, and renders every field', () {
      final baseline = EagerSingletonPolicy.fromTrusted();
      final clone = EagerSingletonPolicy.fromTrusted();
      expect(baseline, equals(clone));
      expect(clone, equals(baseline));
      expect(baseline.hashCode, equals(clone.hashCode));
      expect(baseline, isNot(equals(Object())));
      expect(baseline.copyWith(), equals(baseline));
      final wire = baseline.toWire();
      final decoded = EagerSingletonPolicy.fromWire(
        Map<String, Object?>.of(wire),
      );
      expect(decoded.isOk, isTrue);
      expect(decoded.valueOrNull, equals(baseline));
      expect(decoded.getOrThrow().hashCode, equals(baseline.hashCode));
      final trusted = EagerSingletonPolicy.fromTrusted();
      expect(trusted, isA<EagerSingletonPolicy>());
      final rendered = baseline.toString();
      expect(rendered, contains('EagerSingletonPolicy'));
    });
    test('seeds deterministic, list-agreeing mock fixtures', () {
      final seededOnce = EagerSingletonPolicyMockData.single(seed: 3);
      expect(seededOnce, equals(EagerSingletonPolicyMockData.single(seed: 3)));
      final seededList = EagerSingletonPolicyMockData.list(count: 4);
      expect(seededList.length, 4);
      expect(
        seededList.elementAt(0),
        equals(EagerSingletonPolicyMockData.single(seed: 0)),
      );
      expect(
        seededList.elementAt(1),
        equals(EagerSingletonPolicyMockData.single(seed: 1)),
      );
      expect(
        seededList.elementAt(2),
        equals(EagerSingletonPolicyMockData.single(seed: 2)),
      );
      expect(
        seededList.elementAt(3),
        equals(EagerSingletonPolicyMockData.single(seed: 3)),
      );
    });
  });
  group('LazySingletonPolicy generated contract', () {
    test('round-trips, compares structurally, and renders every field', () {
      final baseline = LazySingletonPolicy.fromTrusted();
      final clone = LazySingletonPolicy.fromTrusted();
      expect(baseline, equals(clone));
      expect(clone, equals(baseline));
      expect(baseline.hashCode, equals(clone.hashCode));
      expect(baseline, isNot(equals(Object())));
      expect(baseline.copyWith(), equals(baseline));
      final wire = baseline.toWire();
      final decoded = LazySingletonPolicy.fromWire(
        Map<String, Object?>.of(wire),
      );
      expect(decoded.isOk, isTrue);
      expect(decoded.valueOrNull, equals(baseline));
      expect(decoded.getOrThrow().hashCode, equals(baseline.hashCode));
      final trusted = LazySingletonPolicy.fromTrusted();
      expect(trusted, isA<LazySingletonPolicy>());
      final rendered = baseline.toString();
      expect(rendered, contains('LazySingletonPolicy'));
    });
    test('seeds deterministic, list-agreeing mock fixtures', () {
      final seededOnce = LazySingletonPolicyMockData.single(seed: 3);
      expect(seededOnce, equals(LazySingletonPolicyMockData.single(seed: 3)));
      final seededList = LazySingletonPolicyMockData.list(count: 4);
      expect(seededList.length, 4);
      expect(
        seededList.elementAt(0),
        equals(LazySingletonPolicyMockData.single(seed: 0)),
      );
      expect(
        seededList.elementAt(1),
        equals(LazySingletonPolicyMockData.single(seed: 1)),
      );
      expect(
        seededList.elementAt(2),
        equals(LazySingletonPolicyMockData.single(seed: 2)),
      );
      expect(
        seededList.elementAt(3),
        equals(LazySingletonPolicyMockData.single(seed: 3)),
      );
    });
  });
  group('EagerSingletonPolicy generated contract', () {
    test('round-trips, compares structurally, and renders every field', () {
      final baseline = EagerSingletonPolicy.fromTrusted();
      final clone = EagerSingletonPolicy.fromTrusted();
      expect(baseline, equals(clone));
      expect(clone, equals(baseline));
      expect(baseline.hashCode, equals(clone.hashCode));
      expect(baseline, isNot(equals(Object())));
      expect(baseline.copyWith(), equals(baseline));
      final wire = baseline.toWire();
      final decoded = EagerSingletonPolicy.fromWire(
        Map<String, Object?>.of(wire),
      );
      expect(decoded.isOk, isTrue);
      expect(decoded.valueOrNull, equals(baseline));
      expect(decoded.getOrThrow().hashCode, equals(baseline.hashCode));
      final trusted = EagerSingletonPolicy.fromTrusted();
      expect(trusted, isA<EagerSingletonPolicy>());
      final rendered = baseline.toString();
      expect(rendered, contains('EagerSingletonPolicy'));
    });
    test('seeds deterministic, list-agreeing mock fixtures', () {
      final seededOnce = EagerSingletonPolicyMockData.single(seed: 3);
      expect(seededOnce, equals(EagerSingletonPolicyMockData.single(seed: 3)));
      final seededList = EagerSingletonPolicyMockData.list(count: 4);
      expect(seededList.length, 4);
      expect(
        seededList.elementAt(0),
        equals(EagerSingletonPolicyMockData.single(seed: 0)),
      );
      expect(
        seededList.elementAt(1),
        equals(EagerSingletonPolicyMockData.single(seed: 1)),
      );
      expect(
        seededList.elementAt(2),
        equals(EagerSingletonPolicyMockData.single(seed: 2)),
      );
      expect(
        seededList.elementAt(3),
        equals(EagerSingletonPolicyMockData.single(seed: 3)),
      );
    });
  });
  group('LazySingletonPolicy generated contract', () {
    test('round-trips, compares structurally, and renders every field', () {
      final baseline = LazySingletonPolicy.fromTrusted();
      final clone = LazySingletonPolicy.fromTrusted();
      expect(baseline, equals(clone));
      expect(clone, equals(baseline));
      expect(baseline.hashCode, equals(clone.hashCode));
      expect(baseline, isNot(equals(Object())));
      expect(baseline.copyWith(), equals(baseline));
      final wire = baseline.toWire();
      final decoded = LazySingletonPolicy.fromWire(
        Map<String, Object?>.of(wire),
      );
      expect(decoded.isOk, isTrue);
      expect(decoded.valueOrNull, equals(baseline));
      expect(decoded.getOrThrow().hashCode, equals(baseline.hashCode));
      final trusted = LazySingletonPolicy.fromTrusted();
      expect(trusted, isA<LazySingletonPolicy>());
      final rendered = baseline.toString();
      expect(rendered, contains('LazySingletonPolicy'));
    });
    test('seeds deterministic, list-agreeing mock fixtures', () {
      final seededOnce = LazySingletonPolicyMockData.single(seed: 3);
      expect(seededOnce, equals(LazySingletonPolicyMockData.single(seed: 3)));
      final seededList = LazySingletonPolicyMockData.list(count: 4);
      expect(seededList.length, 4);
      expect(
        seededList.elementAt(0),
        equals(LazySingletonPolicyMockData.single(seed: 0)),
      );
      expect(
        seededList.elementAt(1),
        equals(LazySingletonPolicyMockData.single(seed: 1)),
      );
      expect(
        seededList.elementAt(2),
        equals(LazySingletonPolicyMockData.single(seed: 2)),
      );
      expect(
        seededList.elementAt(3),
        equals(LazySingletonPolicyMockData.single(seed: 3)),
      );
    });
  });
  group('ZfaRecoveryPolicy union contract', () {
    test('rejects a missing or unknown `kind` discriminator', () {
      final validWire = RecoverOnStartupPolicy.fromTrusted().toWire();
      final missingDiscWire = Map<String, Object?>.of(validWire);
      missingDiscWire.remove('kind');
      final missingDisc = ZfaRecoveryPolicy.fromWire(missingDiscWire);
      expect(missingDisc.isOk, isFalse);
      expect(missingDisc, isA<BoundaryErr<ZfaRecoveryPolicy>>());
      expect(
        (missingDisc as BoundaryErr<ZfaRecoveryPolicy>).violations.any(
          (FieldViolation v) =>
              v.path == '/kind' && v.expected.isNotEmpty && v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => missingDisc.getOrThrow(), throwsStateError);
      final unknownDiscWire = Map<String, Object?>.of(validWire);
      unknownDiscWire['kind'] = '__unknown_variant__';
      final unknownDisc = ZfaRecoveryPolicy.fromWire(unknownDiscWire);
      expect(unknownDisc.isOk, isFalse);
      expect(unknownDisc, isA<BoundaryErr<ZfaRecoveryPolicy>>());
      expect(
        (unknownDisc as BoundaryErr<ZfaRecoveryPolicy>).violations.any(
          (FieldViolation v) =>
              v.path == '/kind' && v.expected.isNotEmpty && v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => unknownDisc.getOrThrow(), throwsStateError);
      final variant0 = RecoverOnStartupPolicy.fromTrusted();
      final variant1 = DeferRecoveryPolicy.fromTrusted();
      expect(variant0, isNot(equals(variant1)));
    });
  });
  group('RecoverOnStartupPolicy generated contract', () {
    test('round-trips, compares structurally, and renders every field', () {
      final baseline = RecoverOnStartupPolicy.fromTrusted();
      final clone = RecoverOnStartupPolicy.fromTrusted();
      expect(baseline, equals(clone));
      expect(clone, equals(baseline));
      expect(baseline.hashCode, equals(clone.hashCode));
      expect(baseline, isNot(equals(Object())));
      expect(baseline.copyWith(), equals(baseline));
      final wire = baseline.toWire();
      final decoded = RecoverOnStartupPolicy.fromWire(
        Map<String, Object?>.of(wire),
      );
      expect(decoded.isOk, isTrue);
      expect(decoded.valueOrNull, equals(baseline));
      expect(decoded.getOrThrow().hashCode, equals(baseline.hashCode));
      final trusted = RecoverOnStartupPolicy.fromTrusted();
      expect(trusted, isA<RecoverOnStartupPolicy>());
      final rendered = baseline.toString();
      expect(rendered, contains('RecoverOnStartupPolicy'));
    });
    test('seeds deterministic, list-agreeing mock fixtures', () {
      final seededOnce = RecoverOnStartupPolicyMockData.single(seed: 3);
      expect(
        seededOnce,
        equals(RecoverOnStartupPolicyMockData.single(seed: 3)),
      );
      final seededList = RecoverOnStartupPolicyMockData.list(count: 4);
      expect(seededList.length, 4);
      expect(
        seededList.elementAt(0),
        equals(RecoverOnStartupPolicyMockData.single(seed: 0)),
      );
      expect(
        seededList.elementAt(1),
        equals(RecoverOnStartupPolicyMockData.single(seed: 1)),
      );
      expect(
        seededList.elementAt(2),
        equals(RecoverOnStartupPolicyMockData.single(seed: 2)),
      );
      expect(
        seededList.elementAt(3),
        equals(RecoverOnStartupPolicyMockData.single(seed: 3)),
      );
    });
  });
  group('DeferRecoveryPolicy generated contract', () {
    test('round-trips, compares structurally, and renders every field', () {
      final baseline = DeferRecoveryPolicy.fromTrusted();
      final clone = DeferRecoveryPolicy.fromTrusted();
      expect(baseline, equals(clone));
      expect(clone, equals(baseline));
      expect(baseline.hashCode, equals(clone.hashCode));
      expect(baseline, isNot(equals(Object())));
      expect(baseline.copyWith(), equals(baseline));
      final wire = baseline.toWire();
      final decoded = DeferRecoveryPolicy.fromWire(
        Map<String, Object?>.of(wire),
      );
      expect(decoded.isOk, isTrue);
      expect(decoded.valueOrNull, equals(baseline));
      expect(decoded.getOrThrow().hashCode, equals(baseline.hashCode));
      final trusted = DeferRecoveryPolicy.fromTrusted();
      expect(trusted, isA<DeferRecoveryPolicy>());
      final rendered = baseline.toString();
      expect(rendered, contains('DeferRecoveryPolicy'));
    });
    test('seeds deterministic, list-agreeing mock fixtures', () {
      final seededOnce = DeferRecoveryPolicyMockData.single(seed: 3);
      expect(seededOnce, equals(DeferRecoveryPolicyMockData.single(seed: 3)));
      final seededList = DeferRecoveryPolicyMockData.list(count: 4);
      expect(seededList.length, 4);
      expect(
        seededList.elementAt(0),
        equals(DeferRecoveryPolicyMockData.single(seed: 0)),
      );
      expect(
        seededList.elementAt(1),
        equals(DeferRecoveryPolicyMockData.single(seed: 1)),
      );
      expect(
        seededList.elementAt(2),
        equals(DeferRecoveryPolicyMockData.single(seed: 2)),
      );
      expect(
        seededList.elementAt(3),
        equals(DeferRecoveryPolicyMockData.single(seed: 3)),
      );
    });
  });
  group('RecoverOnStartupPolicy generated contract', () {
    test('round-trips, compares structurally, and renders every field', () {
      final baseline = RecoverOnStartupPolicy.fromTrusted();
      final clone = RecoverOnStartupPolicy.fromTrusted();
      expect(baseline, equals(clone));
      expect(clone, equals(baseline));
      expect(baseline.hashCode, equals(clone.hashCode));
      expect(baseline, isNot(equals(Object())));
      expect(baseline.copyWith(), equals(baseline));
      final wire = baseline.toWire();
      final decoded = RecoverOnStartupPolicy.fromWire(
        Map<String, Object?>.of(wire),
      );
      expect(decoded.isOk, isTrue);
      expect(decoded.valueOrNull, equals(baseline));
      expect(decoded.getOrThrow().hashCode, equals(baseline.hashCode));
      final trusted = RecoverOnStartupPolicy.fromTrusted();
      expect(trusted, isA<RecoverOnStartupPolicy>());
      final rendered = baseline.toString();
      expect(rendered, contains('RecoverOnStartupPolicy'));
    });
    test('seeds deterministic, list-agreeing mock fixtures', () {
      final seededOnce = RecoverOnStartupPolicyMockData.single(seed: 3);
      expect(
        seededOnce,
        equals(RecoverOnStartupPolicyMockData.single(seed: 3)),
      );
      final seededList = RecoverOnStartupPolicyMockData.list(count: 4);
      expect(seededList.length, 4);
      expect(
        seededList.elementAt(0),
        equals(RecoverOnStartupPolicyMockData.single(seed: 0)),
      );
      expect(
        seededList.elementAt(1),
        equals(RecoverOnStartupPolicyMockData.single(seed: 1)),
      );
      expect(
        seededList.elementAt(2),
        equals(RecoverOnStartupPolicyMockData.single(seed: 2)),
      );
      expect(
        seededList.elementAt(3),
        equals(RecoverOnStartupPolicyMockData.single(seed: 3)),
      );
    });
  });
  group('DeferRecoveryPolicy generated contract', () {
    test('round-trips, compares structurally, and renders every field', () {
      final baseline = DeferRecoveryPolicy.fromTrusted();
      final clone = DeferRecoveryPolicy.fromTrusted();
      expect(baseline, equals(clone));
      expect(clone, equals(baseline));
      expect(baseline.hashCode, equals(clone.hashCode));
      expect(baseline, isNot(equals(Object())));
      expect(baseline.copyWith(), equals(baseline));
      final wire = baseline.toWire();
      final decoded = DeferRecoveryPolicy.fromWire(
        Map<String, Object?>.of(wire),
      );
      expect(decoded.isOk, isTrue);
      expect(decoded.valueOrNull, equals(baseline));
      expect(decoded.getOrThrow().hashCode, equals(baseline.hashCode));
      final trusted = DeferRecoveryPolicy.fromTrusted();
      expect(trusted, isA<DeferRecoveryPolicy>());
      final rendered = baseline.toString();
      expect(rendered, contains('DeferRecoveryPolicy'));
    });
    test('seeds deterministic, list-agreeing mock fixtures', () {
      final seededOnce = DeferRecoveryPolicyMockData.single(seed: 3);
      expect(seededOnce, equals(DeferRecoveryPolicyMockData.single(seed: 3)));
      final seededList = DeferRecoveryPolicyMockData.list(count: 4);
      expect(seededList.length, 4);
      expect(
        seededList.elementAt(0),
        equals(DeferRecoveryPolicyMockData.single(seed: 0)),
      );
      expect(
        seededList.elementAt(1),
        equals(DeferRecoveryPolicyMockData.single(seed: 1)),
      );
      expect(
        seededList.elementAt(2),
        equals(DeferRecoveryPolicyMockData.single(seed: 2)),
      );
      expect(
        seededList.elementAt(3),
        equals(DeferRecoveryPolicyMockData.single(seed: 3)),
      );
    });
  });
  group('ZfaTaskRecoveryOutcome generated contract', () {
    test('round-trips, compares structurally, and renders every field', () {
      final baseline = ZfaTaskRecoveryOutcome.fromTrusted(
        taskId: 'taskId-alpha-0',
        taskName: 'taskName-alpha-1',
        durationMillis: 102,
      );
      final clone = ZfaTaskRecoveryOutcome.fromTrusted(
        taskId: 'taskId-alpha-0',
        taskName: 'taskName-alpha-1',
        durationMillis: 102,
      );
      expect(baseline, equals(clone));
      expect(clone, equals(baseline));
      expect(baseline.hashCode, equals(clone.hashCode));
      expect(baseline, isNot(equals(Object())));
      expect(baseline.copyWith(), equals(baseline));
      final wire = baseline.toWire();
      final decoded = ZfaTaskRecoveryOutcome.fromWire(
        Map<String, Object?>.of(wire),
      );
      expect(decoded.isOk, isTrue);
      expect(decoded.valueOrNull, equals(baseline));
      expect(decoded.getOrThrow().hashCode, equals(baseline.hashCode));
      final trusted = ZfaTaskRecoveryOutcome.fromTrusted(
        taskId: 'taskId-alpha-0',
        taskName: 'taskName-alpha-0',
        durationMillis: 100,
      );
      expect(trusted, isA<ZfaTaskRecoveryOutcome>());
      final rendered = baseline.toString();
      expect(rendered, contains('ZfaTaskRecoveryOutcome'));
      expect(rendered, contains('taskId'));
      expect(rendered, contains('taskName'));
      expect(rendered, contains('durationMillis'));
      expect(rendered, contains('failureWire'));
    });
    test('resolves every declared JSON pointer', () {
      final lensTaskId = ZfaTaskRecoveryOutcome.resolvePath('/taskId');
      expect(lensTaskId, isNotNull);
      expect(lensTaskId!.path, equals('/taskId'));
      final lensTaskName = ZfaTaskRecoveryOutcome.resolvePath('/taskName');
      expect(lensTaskName, isNotNull);
      expect(lensTaskName!.path, equals('/taskName'));
      final lensDurationMillis = ZfaTaskRecoveryOutcome.resolvePath(
        '/durationMillis',
      );
      expect(lensDurationMillis, isNotNull);
      expect(lensDurationMillis!.path, equals('/durationMillis'));
      final lensFailureWire = ZfaTaskRecoveryOutcome.resolvePath(
        '/failureWire',
      );
      expect(lensFailureWire, isNotNull);
      expect(lensFailureWire!.path, equals('/failureWire'));
    });
    test('isolates every field in ==, hashCode and copyWith', () {
      final baseline = ZfaTaskRecoveryOutcome.fromTrusted(
        taskId: 'taskId-alpha-0',
        taskName: 'taskName-alpha-1',
        durationMillis: 102,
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
      final updated2 = baseline.copyWith(durationMillis: 202);
      expect(updated2.durationMillis, equals(202));
      expect(updated2, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated2)));
      expect(updated2 != baseline, isTrue);
      expect(baseline != updated2, isTrue);
      expect(updated2.hashCode, isNot(equals(baseline.hashCode)));
      final updated3 = baseline.copyWith(
        failureWire: <String, Object?>{
          'failureWireKey-alpha-4': 'failureWireValue-beta-6',
        },
      );
      expect(
        updated3.failureWire,
        equals(<String, Object?>{
          'failureWireKey-alpha-4': 'failureWireValue-beta-6',
        }),
      );
      expect(updated3, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated3)));
      expect(updated3 != baseline, isTrue);
      expect(baseline != updated3, isTrue);
      expect(updated3.hashCode, isNot(equals(baseline.hashCode)));
      final cleared3 = updated3.copyWith(failureWire: null);
      expect(cleared3.failureWire, isNull);
      expect(cleared3 != updated3, isTrue);
      expect(cleared3, isNot(equals(updated3)));
    });
    test('names the offending pointer on a bad wire field', () {
      final baseline = ZfaTaskRecoveryOutcome.fromTrusted(
        taskId: 'taskId-alpha-0',
        taskName: 'taskName-alpha-1',
        durationMillis: 102,
      );
      final validWire = baseline.toWire();
      final bad0Wire = Map<String, Object?>.of(validWire);
      bad0Wire['taskId'] = Object();
      final bad0 = ZfaTaskRecoveryOutcome.fromWire(bad0Wire);
      expect(bad0.isOk, isFalse);
      expect(bad0, isA<BoundaryErr<ZfaTaskRecoveryOutcome>>());
      expect(
        (bad0 as BoundaryErr<ZfaTaskRecoveryOutcome>).violations.any(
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
      final bad1 = ZfaTaskRecoveryOutcome.fromWire(bad1Wire);
      expect(bad1.isOk, isFalse);
      expect(bad1, isA<BoundaryErr<ZfaTaskRecoveryOutcome>>());
      expect(
        (bad1 as BoundaryErr<ZfaTaskRecoveryOutcome>).violations.any(
          (FieldViolation v) =>
              v.path == '/taskName' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad1.getOrThrow(), throwsStateError);
      final bad2Wire = Map<String, Object?>.of(validWire);
      bad2Wire['durationMillis'] = Object();
      final bad2 = ZfaTaskRecoveryOutcome.fromWire(bad2Wire);
      expect(bad2.isOk, isFalse);
      expect(bad2, isA<BoundaryErr<ZfaTaskRecoveryOutcome>>());
      expect(
        (bad2 as BoundaryErr<ZfaTaskRecoveryOutcome>).violations.any(
          (FieldViolation v) =>
              v.path == '/durationMillis' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad2.getOrThrow(), throwsStateError);
      final bad3Wire = Map<String, Object?>.of(validWire);
      bad3Wire['failureWire'] = Object();
      final bad3 = ZfaTaskRecoveryOutcome.fromWire(bad3Wire);
      expect(bad3.isOk, isFalse);
      expect(bad3, isA<BoundaryErr<ZfaTaskRecoveryOutcome>>());
      expect(
        (bad3 as BoundaryErr<ZfaTaskRecoveryOutcome>).violations.any(
          (FieldViolation v) =>
              v.path == '/failureWire' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad3.getOrThrow(), throwsStateError);
      final omittedNullable_3Wire = Map<String, Object?>.of(validWire);
      omittedNullable_3Wire.remove('failureWire');
      final omittedNullable_3 = ZfaTaskRecoveryOutcome.fromWire(
        omittedNullable_3Wire,
      );
      expect(omittedNullable_3.isOk, isTrue);
      expect(omittedNullable_3.valueOrNull?.failureWire, isNull);
      final nullNullable_3Wire = Map<String, Object?>.of(validWire);
      nullNullable_3Wire['failureWire'] = null;
      final nullNullable_3 = ZfaTaskRecoveryOutcome.fromWire(
        nullNullable_3Wire,
      );
      expect(nullNullable_3.isOk, isTrue);
      expect(nullNullable_3.valueOrNull?.failureWire, isNull);
    });
    test('describes every field with its own wire key and pointer', () {
      expect(ZfaTaskRecoveryOutcomeFields.taskId.name, equals('taskId'));
      expect(ZfaTaskRecoveryOutcomeFields.taskId.jsonKey, equals('taskId'));
      expect(ZfaTaskRecoveryOutcomeFields.taskId.pointer, equals('/taskId'));
      expect(ZfaTaskRecoveryOutcomeFields.taskName.name, equals('taskName'));
      expect(ZfaTaskRecoveryOutcomeFields.taskName.jsonKey, equals('taskName'));
      expect(
        ZfaTaskRecoveryOutcomeFields.taskName.pointer,
        equals('/taskName'),
      );
      expect(
        ZfaTaskRecoveryOutcomeFields.durationMillis.name,
        equals('durationMillis'),
      );
      expect(
        ZfaTaskRecoveryOutcomeFields.durationMillis.jsonKey,
        equals('durationMillis'),
      );
      expect(
        ZfaTaskRecoveryOutcomeFields.durationMillis.pointer,
        equals('/durationMillis'),
      );
      expect(
        ZfaTaskRecoveryOutcomeFields.failureWire.name,
        equals('failureWire'),
      );
      expect(
        ZfaTaskRecoveryOutcomeFields.failureWire.jsonKey,
        equals('failureWire'),
      );
      expect(
        ZfaTaskRecoveryOutcomeFields.failureWire.pointer,
        equals('/failureWire'),
      );
      expect(ZfaTaskRecoveryOutcomeFields.all.length, 4);
      expect(ZfaTaskRecoveryOutcomeFields.all.first.name, equals('taskId'));
      expect(
        ZfaTaskRecoveryOutcomeFields.all.map((f) => f.name).toSet(),
        equals(<String>{'taskId', 'taskName', 'durationMillis', 'failureWire'}),
      );
    });
    test('seeds deterministic, list-agreeing mock fixtures', () {
      final seededOnce = ZfaTaskRecoveryOutcomeMockData.single(seed: 3);
      expect(
        seededOnce,
        equals(ZfaTaskRecoveryOutcomeMockData.single(seed: 3)),
      );
      final seededList = ZfaTaskRecoveryOutcomeMockData.list(count: 4);
      expect(seededList.length, 4);
      expect(
        seededList.elementAt(0),
        equals(ZfaTaskRecoveryOutcomeMockData.single(seed: 0)),
      );
      expect(
        seededList.elementAt(1),
        equals(ZfaTaskRecoveryOutcomeMockData.single(seed: 1)),
      );
      expect(
        seededList.elementAt(2),
        equals(ZfaTaskRecoveryOutcomeMockData.single(seed: 2)),
      );
      expect(
        seededList.elementAt(3),
        equals(ZfaTaskRecoveryOutcomeMockData.single(seed: 3)),
      );
      expect(
        ZfaTaskRecoveryOutcomeMockData.single(seed: 3),
        isNot(equals(ZfaTaskRecoveryOutcomeMockData.single(seed: 9))),
      );
    });
  });
  group('ZfaDiBootstrapDescriptor generated contract', () {
    test('resolves every declared JSON pointer', () {
      final lensEntrypoint = ZfaDiBootstrapDescriptor.resolvePath(
        '/entrypoint',
      );
      expect(lensEntrypoint, isNotNull);
      expect(lensEntrypoint!.path, equals('/entrypoint'));
      final lensSingletonPolicy = ZfaDiBootstrapDescriptor.resolvePath(
        '/singletonPolicy',
      );
      expect(lensSingletonPolicy, isNotNull);
      expect(lensSingletonPolicy!.path, equals('/singletonPolicy'));
      final lensRecoveryPolicy = ZfaDiBootstrapDescriptor.resolvePath(
        '/recoveryPolicy',
      );
      expect(lensRecoveryPolicy, isNotNull);
      expect(lensRecoveryPolicy!.path, equals('/recoveryPolicy'));
    });
    test('rejects a wire missing a required field', () {
      final emptyWire = <String, Object?>{};
      final emptyResultWire = Map<String, Object?>.of(emptyWire);
      final emptyResult = ZfaDiBootstrapDescriptor.fromWire(emptyResultWire);
      expect(emptyResult.isOk, isFalse);
      expect(emptyResult, isA<BoundaryErr<ZfaDiBootstrapDescriptor>>());
      expect(
        (emptyResult as BoundaryErr<ZfaDiBootstrapDescriptor>).violations.any(
          (FieldViolation v) =>
              v.path == '/entrypoint' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => emptyResult.getOrThrow(), throwsStateError);
    });
  });
  group('ZfaTestingContract generated contract', () {
    test('round-trips, compares structurally, and renders every field', () {
      final baseline = ZfaTestingContract.fromTrusted(
        injectFakes: true,
        deterministicClock: true,
      );
      final clone = ZfaTestingContract.fromTrusted(
        injectFakes: true,
        deterministicClock: true,
      );
      expect(baseline, equals(clone));
      expect(clone, equals(baseline));
      expect(baseline.hashCode, equals(clone.hashCode));
      expect(baseline, isNot(equals(Object())));
      expect(baseline.copyWith(), equals(baseline));
      final wire = baseline.toWire();
      final decoded = ZfaTestingContract.fromWire(
        Map<String, Object?>.of(wire),
      );
      expect(decoded.isOk, isTrue);
      expect(decoded.valueOrNull, equals(baseline));
      expect(decoded.getOrThrow().hashCode, equals(baseline.hashCode));
      final trusted = ZfaTestingContract.fromTrusted(
        injectFakes: true,
        deterministicClock: true,
      );
      expect(trusted, isA<ZfaTestingContract>());
      final rendered = baseline.toString();
      expect(rendered, contains('ZfaTestingContract'));
      expect(rendered, contains('injectFakes'));
      expect(rendered, contains('deterministicClock'));
    });
    test('resolves every declared JSON pointer', () {
      final lensInjectFakes = ZfaTestingContract.resolvePath('/injectFakes');
      expect(lensInjectFakes, isNotNull);
      expect(lensInjectFakes!.path, equals('/injectFakes'));
      final lensDeterministicClock = ZfaTestingContract.resolvePath(
        '/deterministicClock',
      );
      expect(lensDeterministicClock, isNotNull);
      expect(lensDeterministicClock!.path, equals('/deterministicClock'));
    });
    test('isolates every field in ==, hashCode and copyWith', () {
      final baseline = ZfaTestingContract.fromTrusted(
        injectFakes: true,
        deterministicClock: true,
      );
      final updated0 = baseline.copyWith(injectFakes: false);
      expect(updated0.injectFakes, equals(false));
      expect(updated0, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated0)));
      expect(updated0 != baseline, isTrue);
      expect(baseline != updated0, isTrue);
      expect(updated0.hashCode, isNot(equals(baseline.hashCode)));
      final updated1 = baseline.copyWith(deterministicClock: false);
      expect(updated1.deterministicClock, equals(false));
      expect(updated1, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated1)));
      expect(updated1 != baseline, isTrue);
      expect(baseline != updated1, isTrue);
      expect(updated1.hashCode, isNot(equals(baseline.hashCode)));
    });
    test('names the offending pointer on a bad wire field', () {
      final baseline = ZfaTestingContract.fromTrusted(
        injectFakes: true,
        deterministicClock: true,
      );
      final validWire = baseline.toWire();
      final bad0Wire = Map<String, Object?>.of(validWire);
      bad0Wire['injectFakes'] = Object();
      final bad0 = ZfaTestingContract.fromWire(bad0Wire);
      expect(bad0.isOk, isFalse);
      expect(bad0, isA<BoundaryErr<ZfaTestingContract>>());
      expect(
        (bad0 as BoundaryErr<ZfaTestingContract>).violations.any(
          (FieldViolation v) =>
              v.path == '/injectFakes' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad0.getOrThrow(), throwsStateError);
      final bad1Wire = Map<String, Object?>.of(validWire);
      bad1Wire['deterministicClock'] = Object();
      final bad1 = ZfaTestingContract.fromWire(bad1Wire);
      expect(bad1.isOk, isFalse);
      expect(bad1, isA<BoundaryErr<ZfaTestingContract>>());
      expect(
        (bad1 as BoundaryErr<ZfaTestingContract>).violations.any(
          (FieldViolation v) =>
              v.path == '/deterministicClock' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad1.getOrThrow(), throwsStateError);
    });
    test('describes every field with its own wire key and pointer', () {
      expect(ZfaTestingContractFields.injectFakes.name, equals('injectFakes'));
      expect(
        ZfaTestingContractFields.injectFakes.jsonKey,
        equals('injectFakes'),
      );
      expect(
        ZfaTestingContractFields.injectFakes.pointer,
        equals('/injectFakes'),
      );
      expect(
        ZfaTestingContractFields.deterministicClock.name,
        equals('deterministicClock'),
      );
      expect(
        ZfaTestingContractFields.deterministicClock.jsonKey,
        equals('deterministicClock'),
      );
      expect(
        ZfaTestingContractFields.deterministicClock.pointer,
        equals('/deterministicClock'),
      );
      expect(ZfaTestingContractFields.all.length, 2);
      expect(ZfaTestingContractFields.all.first.name, equals('injectFakes'));
      expect(
        ZfaTestingContractFields.all.map((f) => f.name).toSet(),
        equals(<String>{'injectFakes', 'deterministicClock'}),
      );
    });
    test('seeds deterministic, list-agreeing mock fixtures', () {
      final seededOnce = ZfaTestingContractMockData.single(seed: 3);
      expect(seededOnce, equals(ZfaTestingContractMockData.single(seed: 3)));
      final seededList = ZfaTestingContractMockData.list(count: 4);
      expect(seededList.length, 4);
      expect(
        seededList.elementAt(0),
        equals(ZfaTestingContractMockData.single(seed: 0)),
      );
      expect(
        seededList.elementAt(1),
        equals(ZfaTestingContractMockData.single(seed: 1)),
      );
      expect(
        seededList.elementAt(2),
        equals(ZfaTestingContractMockData.single(seed: 2)),
      );
      expect(
        seededList.elementAt(3),
        equals(ZfaTestingContractMockData.single(seed: 3)),
      );
    });
  });
  group('ZfaWidgetBridgeDescriptor generated contract', () {
    test('round-trips, compares structurally, and renders every field', () {
      final baseline = ZfaWidgetBridgeDescriptor.fromTrusted(
        mountPoint: 'mountPoint-alpha-0',
        hotReload: true,
      );
      final clone = ZfaWidgetBridgeDescriptor.fromTrusted(
        mountPoint: 'mountPoint-alpha-0',
        hotReload: true,
      );
      expect(baseline, equals(clone));
      expect(clone, equals(baseline));
      expect(baseline.hashCode, equals(clone.hashCode));
      expect(baseline, isNot(equals(Object())));
      expect(baseline.copyWith(), equals(baseline));
      final wire = baseline.toWire();
      final decoded = ZfaWidgetBridgeDescriptor.fromWire(
        Map<String, Object?>.of(wire),
      );
      expect(decoded.isOk, isTrue);
      expect(decoded.valueOrNull, equals(baseline));
      expect(decoded.getOrThrow().hashCode, equals(baseline.hashCode));
      final trusted = ZfaWidgetBridgeDescriptor.fromTrusted(
        mountPoint: 'mountPoint-alpha-0',
        hotReload: true,
      );
      expect(trusted, isA<ZfaWidgetBridgeDescriptor>());
      final rendered = baseline.toString();
      expect(rendered, contains('ZfaWidgetBridgeDescriptor'));
      expect(rendered, contains('mountPoint'));
      expect(rendered, contains('hotReload'));
    });
    test('resolves every declared JSON pointer', () {
      final lensMountPoint = ZfaWidgetBridgeDescriptor.resolvePath(
        '/mountPoint',
      );
      expect(lensMountPoint, isNotNull);
      expect(lensMountPoint!.path, equals('/mountPoint'));
      final lensHotReload = ZfaWidgetBridgeDescriptor.resolvePath('/hotReload');
      expect(lensHotReload, isNotNull);
      expect(lensHotReload!.path, equals('/hotReload'));
    });
    test('isolates every field in ==, hashCode and copyWith', () {
      final baseline = ZfaWidgetBridgeDescriptor.fromTrusted(
        mountPoint: 'mountPoint-alpha-0',
        hotReload: true,
      );
      final updated0 = baseline.copyWith(mountPoint: 'mountPoint-beta-1');
      expect(updated0.mountPoint, equals('mountPoint-beta-1'));
      expect(updated0, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated0)));
      expect(updated0 != baseline, isTrue);
      expect(baseline != updated0, isTrue);
      expect(updated0.hashCode, isNot(equals(baseline.hashCode)));
      final updated1 = baseline.copyWith(hotReload: false);
      expect(updated1.hotReload, equals(false));
      expect(updated1, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated1)));
      expect(updated1 != baseline, isTrue);
      expect(baseline != updated1, isTrue);
      expect(updated1.hashCode, isNot(equals(baseline.hashCode)));
    });
    test('names the offending pointer on a bad wire field', () {
      final baseline = ZfaWidgetBridgeDescriptor.fromTrusted(
        mountPoint: 'mountPoint-alpha-0',
        hotReload: true,
      );
      final validWire = baseline.toWire();
      final bad0Wire = Map<String, Object?>.of(validWire);
      bad0Wire['mountPoint'] = Object();
      final bad0 = ZfaWidgetBridgeDescriptor.fromWire(bad0Wire);
      expect(bad0.isOk, isFalse);
      expect(bad0, isA<BoundaryErr<ZfaWidgetBridgeDescriptor>>());
      expect(
        (bad0 as BoundaryErr<ZfaWidgetBridgeDescriptor>).violations.any(
          (FieldViolation v) =>
              v.path == '/mountPoint' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad0.getOrThrow(), throwsStateError);
      final bad1Wire = Map<String, Object?>.of(validWire);
      bad1Wire['hotReload'] = Object();
      final bad1 = ZfaWidgetBridgeDescriptor.fromWire(bad1Wire);
      expect(bad1.isOk, isFalse);
      expect(bad1, isA<BoundaryErr<ZfaWidgetBridgeDescriptor>>());
      expect(
        (bad1 as BoundaryErr<ZfaWidgetBridgeDescriptor>).violations.any(
          (FieldViolation v) =>
              v.path == '/hotReload' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad1.getOrThrow(), throwsStateError);
    });
    test('describes every field with its own wire key and pointer', () {
      expect(
        ZfaWidgetBridgeDescriptorFields.mountPoint.name,
        equals('mountPoint'),
      );
      expect(
        ZfaWidgetBridgeDescriptorFields.mountPoint.jsonKey,
        equals('mountPoint'),
      );
      expect(
        ZfaWidgetBridgeDescriptorFields.mountPoint.pointer,
        equals('/mountPoint'),
      );
      expect(
        ZfaWidgetBridgeDescriptorFields.hotReload.name,
        equals('hotReload'),
      );
      expect(
        ZfaWidgetBridgeDescriptorFields.hotReload.jsonKey,
        equals('hotReload'),
      );
      expect(
        ZfaWidgetBridgeDescriptorFields.hotReload.pointer,
        equals('/hotReload'),
      );
      expect(ZfaWidgetBridgeDescriptorFields.all.length, 2);
      expect(
        ZfaWidgetBridgeDescriptorFields.all.first.name,
        equals('mountPoint'),
      );
      expect(
        ZfaWidgetBridgeDescriptorFields.all.map((f) => f.name).toSet(),
        equals(<String>{'mountPoint', 'hotReload'}),
      );
    });
    test('seeds deterministic, list-agreeing mock fixtures', () {
      final seededOnce = ZfaWidgetBridgeDescriptorMockData.single(seed: 3);
      expect(
        seededOnce,
        equals(ZfaWidgetBridgeDescriptorMockData.single(seed: 3)),
      );
      final seededList = ZfaWidgetBridgeDescriptorMockData.list(count: 4);
      expect(seededList.length, 4);
      expect(
        seededList.elementAt(0),
        equals(ZfaWidgetBridgeDescriptorMockData.single(seed: 0)),
      );
      expect(
        seededList.elementAt(1),
        equals(ZfaWidgetBridgeDescriptorMockData.single(seed: 1)),
      );
      expect(
        seededList.elementAt(2),
        equals(ZfaWidgetBridgeDescriptorMockData.single(seed: 2)),
      );
      expect(
        seededList.elementAt(3),
        equals(ZfaWidgetBridgeDescriptorMockData.single(seed: 3)),
      );
      expect(
        ZfaWidgetBridgeDescriptorMockData.single(seed: 3),
        isNot(equals(ZfaWidgetBridgeDescriptorMockData.single(seed: 9))),
      );
    });
  });
  group('ZfaLayerSpec generated contract', () {
    test('resolves every declared JSON pointer', () {
      final lensPublicExports = ZfaLayerSpec.resolvePath('/publicExports');
      expect(lensPublicExports, isNotNull);
      expect(lensPublicExports!.path, equals('/publicExports'));
      final lensPersistence = ZfaLayerSpec.resolvePath('/persistence');
      expect(lensPersistence, isNotNull);
      expect(lensPersistence!.path, equals('/persistence'));
      final lensCapabilities = ZfaLayerSpec.resolvePath('/capabilities');
      expect(lensCapabilities, isNotNull);
      expect(lensCapabilities!.path, equals('/capabilities'));
      final lensLinks = ZfaLayerSpec.resolvePath('/links');
      expect(lensLinks, isNotNull);
      expect(lensLinks!.path, equals('/links'));
      final lensDiContract = ZfaLayerSpec.resolvePath('/diContract');
      expect(lensDiContract, isNotNull);
      expect(lensDiContract!.path, equals('/diContract'));
      final lensTestingContract = ZfaLayerSpec.resolvePath('/testingContract');
      expect(lensTestingContract, isNotNull);
      expect(lensTestingContract!.path, equals('/testingContract'));
      final lensFlutterBridge = ZfaLayerSpec.resolvePath('/flutterBridge');
      expect(lensFlutterBridge, isNotNull);
      expect(lensFlutterBridge!.path, equals('/flutterBridge'));
    });
    test('rejects a wire missing a required field', () {
      final emptyWire = <String, Object?>{};
      final emptyResultWire = Map<String, Object?>.of(emptyWire);
      final emptyResult = ZfaLayerSpec.fromWire(emptyResultWire);
      expect(emptyResult.isOk, isFalse);
      expect(emptyResult, isA<BoundaryErr<ZfaLayerSpec>>());
      expect(
        (emptyResult as BoundaryErr<ZfaLayerSpec>).violations.any(
          (FieldViolation v) =>
              v.path == '/publicExports' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => emptyResult.getOrThrow(), throwsStateError);
    });
  });
}
