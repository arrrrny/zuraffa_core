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
      final variant1 = SqlitePersistenceDescriptor.fromTrusted(
        tasksTable: 'tasksTable-alpha-10',
        checkpointsTable: 'checkpointsTable-alpha-11',
        idempotencyTable: 'idempotencyTable-alpha-12',
        journalTable: 'journalTable-alpha-13',
        outboxTable: 'outboxTable-alpha-14',
      );
      final variant2 = FileWalPersistenceDescriptor.fromTrusted(
        directoryPath: 'directoryPath-alpha-20',
        schemaVersion: 121,
      );
      expect(variant0, isNot(equals(variant1)));
      expect(variant0, isNot(equals(variant2)));
      expect(variant1, isNot(equals(variant2)));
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
    test('round-trips, compares structurally, and renders every field', () {
      final baseline = ZfaDiBootstrapDescriptor.fromTrusted(
        entrypoint: 'entrypoint-alpha-0',
        singletonPolicy: EagerSingletonPolicy.fromTrusted(),
        recoveryPolicy: RecoverOnStartupPolicy.fromTrusted(),
      );
      final clone = ZfaDiBootstrapDescriptor.fromTrusted(
        entrypoint: 'entrypoint-alpha-0',
        singletonPolicy: EagerSingletonPolicy.fromTrusted(),
        recoveryPolicy: RecoverOnStartupPolicy.fromTrusted(),
      );
      expect(baseline, equals(clone));
      expect(clone, equals(baseline));
      expect(baseline.hashCode, equals(clone.hashCode));
      expect(baseline, isNot(equals(Object())));
      expect(baseline.copyWith(), equals(baseline));
      final wire = baseline.toWire();
      final decoded = ZfaDiBootstrapDescriptor.fromWire(
        Map<String, Object?>.of(wire),
      );
      expect(decoded.isOk, isTrue);
      expect(decoded.valueOrNull, equals(baseline));
      expect(decoded.getOrThrow().hashCode, equals(baseline.hashCode));
      final trusted = ZfaDiBootstrapDescriptor.fromTrusted(
        entrypoint: 'entrypoint-alpha-0',
        singletonPolicy: EagerSingletonPolicy.fromTrusted(),
        recoveryPolicy: RecoverOnStartupPolicy.fromTrusted(),
      );
      expect(trusted, isA<ZfaDiBootstrapDescriptor>());
      final rendered = baseline.toString();
      expect(rendered, contains('ZfaDiBootstrapDescriptor'));
      expect(rendered, contains('entrypoint'));
      expect(rendered, contains('singletonPolicy'));
      expect(rendered, contains('recoveryPolicy'));
    });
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
    test('isolates every field in ==, hashCode and copyWith', () {
      final baseline = ZfaDiBootstrapDescriptor.fromTrusted(
        entrypoint: 'entrypoint-alpha-0',
        singletonPolicy: EagerSingletonPolicy.fromTrusted(),
        recoveryPolicy: RecoverOnStartupPolicy.fromTrusted(),
      );
      final updated0 = baseline.copyWith(entrypoint: 'entrypoint-beta-1');
      expect(updated0.entrypoint, equals('entrypoint-beta-1'));
      expect(updated0, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated0)));
      expect(updated0 != baseline, isTrue);
      expect(baseline != updated0, isTrue);
      expect(updated0.hashCode, isNot(equals(baseline.hashCode)));
      final updated1 = baseline.copyWith(
        singletonPolicy: EagerSingletonPolicy.fromTrusted(),
      );
      expect(
        updated1.singletonPolicy,
        equals(EagerSingletonPolicy.fromTrusted()),
      );
      final updated2 = baseline.copyWith(
        recoveryPolicy: RecoverOnStartupPolicy.fromTrusted(),
      );
      expect(
        updated2.recoveryPolicy,
        equals(RecoverOnStartupPolicy.fromTrusted()),
      );
    });
    test('names the offending pointer on a bad wire field', () {
      final baseline = ZfaDiBootstrapDescriptor.fromTrusted(
        entrypoint: 'entrypoint-alpha-0',
        singletonPolicy: EagerSingletonPolicy.fromTrusted(),
        recoveryPolicy: RecoverOnStartupPolicy.fromTrusted(),
      );
      final validWire = baseline.toWire();
      final bad0Wire = Map<String, Object?>.of(validWire);
      bad0Wire['entrypoint'] = Object();
      final bad0 = ZfaDiBootstrapDescriptor.fromWire(bad0Wire);
      expect(bad0.isOk, isFalse);
      expect(bad0, isA<BoundaryErr<ZfaDiBootstrapDescriptor>>());
      expect(
        (bad0 as BoundaryErr<ZfaDiBootstrapDescriptor>).violations.any(
          (FieldViolation v) =>
              v.path == '/entrypoint' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad0.getOrThrow(), throwsStateError);
      final bad1Wire = Map<String, Object?>.of(validWire);
      bad1Wire['singletonPolicy'] = Object();
      final bad1 = ZfaDiBootstrapDescriptor.fromWire(bad1Wire);
      expect(bad1.isOk, isFalse);
      expect(bad1, isA<BoundaryErr<ZfaDiBootstrapDescriptor>>());
      expect(
        (bad1 as BoundaryErr<ZfaDiBootstrapDescriptor>).violations.any(
          (FieldViolation v) =>
              v.path == '/singletonPolicy' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad1.getOrThrow(), throwsStateError);
      final bad2Wire = Map<String, Object?>.of(validWire);
      bad2Wire['recoveryPolicy'] = Object();
      final bad2 = ZfaDiBootstrapDescriptor.fromWire(bad2Wire);
      expect(bad2.isOk, isFalse);
      expect(bad2, isA<BoundaryErr<ZfaDiBootstrapDescriptor>>());
      expect(
        (bad2 as BoundaryErr<ZfaDiBootstrapDescriptor>).violations.any(
          (FieldViolation v) =>
              v.path == '/recoveryPolicy' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad2.getOrThrow(), throwsStateError);
    });
    test('describes every field with its own wire key and pointer', () {
      expect(
        ZfaDiBootstrapDescriptorFields.entrypoint.name,
        equals('entrypoint'),
      );
      expect(
        ZfaDiBootstrapDescriptorFields.entrypoint.jsonKey,
        equals('entrypoint'),
      );
      expect(
        ZfaDiBootstrapDescriptorFields.entrypoint.pointer,
        equals('/entrypoint'),
      );
      expect(
        ZfaDiBootstrapDescriptorFields.singletonPolicy.name,
        equals('singletonPolicy'),
      );
      expect(
        ZfaDiBootstrapDescriptorFields.singletonPolicy.jsonKey,
        equals('singletonPolicy'),
      );
      expect(
        ZfaDiBootstrapDescriptorFields.singletonPolicy.pointer,
        equals('/singletonPolicy'),
      );
      expect(
        ZfaDiBootstrapDescriptorFields.recoveryPolicy.name,
        equals('recoveryPolicy'),
      );
      expect(
        ZfaDiBootstrapDescriptorFields.recoveryPolicy.jsonKey,
        equals('recoveryPolicy'),
      );
      expect(
        ZfaDiBootstrapDescriptorFields.recoveryPolicy.pointer,
        equals('/recoveryPolicy'),
      );
      expect(ZfaDiBootstrapDescriptorFields.all.length, 3);
      expect(
        ZfaDiBootstrapDescriptorFields.all.first.name,
        equals('entrypoint'),
      );
      expect(
        ZfaDiBootstrapDescriptorFields.all.map((f) => f.name).toSet(),
        equals(<String>{'entrypoint', 'singletonPolicy', 'recoveryPolicy'}),
      );
    });
    test('seeds deterministic, list-agreeing mock fixtures', () {
      final seededOnce = ZfaDiBootstrapDescriptorMockData.single(seed: 3);
      expect(
        seededOnce,
        equals(ZfaDiBootstrapDescriptorMockData.single(seed: 3)),
      );
      final seededList = ZfaDiBootstrapDescriptorMockData.list(count: 4);
      expect(seededList.length, 4);
      expect(
        seededList.elementAt(0),
        equals(ZfaDiBootstrapDescriptorMockData.single(seed: 0)),
      );
      expect(
        seededList.elementAt(1),
        equals(ZfaDiBootstrapDescriptorMockData.single(seed: 1)),
      );
      expect(
        seededList.elementAt(2),
        equals(ZfaDiBootstrapDescriptorMockData.single(seed: 2)),
      );
      expect(
        seededList.elementAt(3),
        equals(ZfaDiBootstrapDescriptorMockData.single(seed: 3)),
      );
      expect(
        ZfaDiBootstrapDescriptorMockData.single(seed: 3),
        isNot(equals(ZfaDiBootstrapDescriptorMockData.single(seed: 9))),
      );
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
    test('round-trips, compares structurally, and renders every field', () {
      final baseline = ZfaLayerSpec.fromTrusted(
        publicExports: <String>['publicExportsItem-alpha-1'],
        persistence: InMemoryPersistenceDescriptor.fromTrusted(),
        capabilities: <ZfaCapabilityDescriptor>[ZfaCapabilityDescriptor.clock],
        links: ZfaLinkDescriptor.inProcess,
        diContract: ZfaDiBootstrapDescriptor.fromTrusted(
          entrypoint: 'entrypoint-alpha-5',
          singletonPolicy: EagerSingletonPolicy.fromTrusted(),
          recoveryPolicy: RecoverOnStartupPolicy.fromTrusted(),
        ),
        testingContract: ZfaTestingContract.fromTrusted(
          injectFakes: true,
          deterministicClock: true,
        ),
        flutterBridge: ZfaWidgetBridgeDescriptor.fromTrusted(
          mountPoint: 'mountPoint-alpha-7',
          hotReload: true,
        ),
      );
      final clone = ZfaLayerSpec.fromTrusted(
        publicExports: <String>['publicExportsItem-alpha-1'],
        persistence: InMemoryPersistenceDescriptor.fromTrusted(),
        capabilities: <ZfaCapabilityDescriptor>[ZfaCapabilityDescriptor.clock],
        links: ZfaLinkDescriptor.inProcess,
        diContract: ZfaDiBootstrapDescriptor.fromTrusted(
          entrypoint: 'entrypoint-alpha-5',
          singletonPolicy: EagerSingletonPolicy.fromTrusted(),
          recoveryPolicy: RecoverOnStartupPolicy.fromTrusted(),
        ),
        testingContract: ZfaTestingContract.fromTrusted(
          injectFakes: true,
          deterministicClock: true,
        ),
        flutterBridge: ZfaWidgetBridgeDescriptor.fromTrusted(
          mountPoint: 'mountPoint-alpha-7',
          hotReload: true,
        ),
      );
      expect(baseline, equals(clone));
      expect(clone, equals(baseline));
      expect(baseline.hashCode, equals(clone.hashCode));
      expect(baseline, isNot(equals(Object())));
      expect(baseline.copyWith(), equals(baseline));
      final wire = baseline.toWire();
      final decoded = ZfaLayerSpec.fromWire(Map<String, Object?>.of(wire));
      expect(decoded.isOk, isTrue);
      expect(decoded.valueOrNull, equals(baseline));
      expect(decoded.getOrThrow().hashCode, equals(baseline.hashCode));
      final trusted = ZfaLayerSpec.fromTrusted(
        publicExports: <String>['publicExportsItem-alpha-1'],
        persistence: InMemoryPersistenceDescriptor.fromTrusted(),
        capabilities: <ZfaCapabilityDescriptor>[ZfaCapabilityDescriptor.clock],
        links: ZfaLinkDescriptor.inProcess,
        diContract: ZfaDiBootstrapDescriptor.fromTrusted(
          entrypoint: 'entrypoint-alpha-1',
          singletonPolicy: EagerSingletonPolicy.fromTrusted(),
          recoveryPolicy: RecoverOnStartupPolicy.fromTrusted(),
        ),
        testingContract: ZfaTestingContract.fromTrusted(
          injectFakes: true,
          deterministicClock: true,
        ),
        flutterBridge: ZfaWidgetBridgeDescriptor.fromTrusted(
          mountPoint: 'mountPoint-alpha-1',
          hotReload: true,
        ),
      );
      expect(trusted, isA<ZfaLayerSpec>());
      final rendered = baseline.toString();
      expect(rendered, contains('ZfaLayerSpec'));
      expect(rendered, contains('publicExports'));
      expect(rendered, contains('persistence'));
      expect(rendered, contains('capabilities'));
      expect(rendered, contains('links'));
      expect(rendered, contains('diContract'));
      expect(rendered, contains('testingContract'));
      expect(rendered, contains('flutterBridge'));
    });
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
      final lensDiContractEntrypoint = ZfaLayerSpec.resolvePath(
        '/diContract/entrypoint',
      );
      expect(lensDiContractEntrypoint, isNotNull);
      expect(lensDiContractEntrypoint!.path, equals('/diContract/entrypoint'));
      final lensDiContractSingletonPolicy = ZfaLayerSpec.resolvePath(
        '/diContract/singletonPolicy',
      );
      expect(lensDiContractSingletonPolicy, isNotNull);
      expect(
        lensDiContractSingletonPolicy!.path,
        equals('/diContract/singletonPolicy'),
      );
      final lensDiContractRecoveryPolicy = ZfaLayerSpec.resolvePath(
        '/diContract/recoveryPolicy',
      );
      expect(lensDiContractRecoveryPolicy, isNotNull);
      expect(
        lensDiContractRecoveryPolicy!.path,
        equals('/diContract/recoveryPolicy'),
      );
      final lensTestingContract = ZfaLayerSpec.resolvePath('/testingContract');
      expect(lensTestingContract, isNotNull);
      expect(lensTestingContract!.path, equals('/testingContract'));
      final lensTestingContractInjectFakes = ZfaLayerSpec.resolvePath(
        '/testingContract/injectFakes',
      );
      expect(lensTestingContractInjectFakes, isNotNull);
      expect(
        lensTestingContractInjectFakes!.path,
        equals('/testingContract/injectFakes'),
      );
      final lensTestingContractDeterministicClock = ZfaLayerSpec.resolvePath(
        '/testingContract/deterministicClock',
      );
      expect(lensTestingContractDeterministicClock, isNotNull);
      expect(
        lensTestingContractDeterministicClock!.path,
        equals('/testingContract/deterministicClock'),
      );
      final lensFlutterBridge = ZfaLayerSpec.resolvePath('/flutterBridge');
      expect(lensFlutterBridge, isNotNull);
      expect(lensFlutterBridge!.path, equals('/flutterBridge'));
      final lensFlutterBridgeMountPoint = ZfaLayerSpec.resolvePath(
        '/flutterBridge/mountPoint',
      );
      expect(lensFlutterBridgeMountPoint, isNotNull);
      expect(
        lensFlutterBridgeMountPoint!.path,
        equals('/flutterBridge/mountPoint'),
      );
      final lensFlutterBridgeHotReload = ZfaLayerSpec.resolvePath(
        '/flutterBridge/hotReload',
      );
      expect(lensFlutterBridgeHotReload, isNotNull);
      expect(
        lensFlutterBridgeHotReload!.path,
        equals('/flutterBridge/hotReload'),
      );
    });
    test('isolates every field in ==, hashCode and copyWith', () {
      final baseline = ZfaLayerSpec.fromTrusted(
        publicExports: <String>['publicExportsItem-alpha-1'],
        persistence: InMemoryPersistenceDescriptor.fromTrusted(),
        capabilities: <ZfaCapabilityDescriptor>[ZfaCapabilityDescriptor.clock],
        links: ZfaLinkDescriptor.inProcess,
        diContract: ZfaDiBootstrapDescriptor.fromTrusted(
          entrypoint: 'entrypoint-alpha-5',
          singletonPolicy: EagerSingletonPolicy.fromTrusted(),
          recoveryPolicy: RecoverOnStartupPolicy.fromTrusted(),
        ),
        testingContract: ZfaTestingContract.fromTrusted(
          injectFakes: true,
          deterministicClock: true,
        ),
        flutterBridge: ZfaWidgetBridgeDescriptor.fromTrusted(
          mountPoint: 'mountPoint-alpha-7',
          hotReload: true,
        ),
      );
      final updated0 = baseline.copyWith(
        publicExports: <String>[
          'publicExportsItem-alpha-1',
          'publicExportsItem-beta-2',
        ],
      );
      expect(
        updated0.publicExports,
        equals(<String>[
          'publicExportsItem-alpha-1',
          'publicExportsItem-beta-2',
        ]),
      );
      expect(updated0, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated0)));
      expect(updated0 != baseline, isTrue);
      expect(baseline != updated0, isTrue);
      expect(updated0.hashCode, isNot(equals(baseline.hashCode)));
      final updated1 = baseline.copyWith(
        persistence: InMemoryPersistenceDescriptor.fromTrusted(),
      );
      expect(
        updated1.persistence,
        equals(InMemoryPersistenceDescriptor.fromTrusted()),
      );
      final updated2 = baseline.copyWith(
        capabilities: <ZfaCapabilityDescriptor>[
          ZfaCapabilityDescriptor.clock,
          ZfaCapabilityDescriptor.randomId,
        ],
      );
      expect(
        updated2.capabilities,
        equals(<ZfaCapabilityDescriptor>[
          ZfaCapabilityDescriptor.clock,
          ZfaCapabilityDescriptor.randomId,
        ]),
      );
      expect(updated2, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated2)));
      expect(updated2 != baseline, isTrue);
      expect(baseline != updated2, isTrue);
      expect(updated2.hashCode, isNot(equals(baseline.hashCode)));
      final updated3 = baseline.copyWith(links: ZfaLinkDescriptor.isolate);
      expect(updated3.links, equals(ZfaLinkDescriptor.isolate));
      expect(updated3, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated3)));
      expect(updated3 != baseline, isTrue);
      expect(baseline != updated3, isTrue);
      expect(updated3.hashCode, isNot(equals(baseline.hashCode)));
      final updated4 = baseline.copyWith(
        diContract: ZfaDiBootstrapDescriptor.fromTrusted(
          entrypoint: 'entrypoint-beta-8',
          singletonPolicy: EagerSingletonPolicy.fromTrusted(),
          recoveryPolicy: RecoverOnStartupPolicy.fromTrusted(),
        ),
      );
      expect(
        updated4.diContract,
        equals(
          ZfaDiBootstrapDescriptor.fromTrusted(
            entrypoint: 'entrypoint-beta-8',
            singletonPolicy: EagerSingletonPolicy.fromTrusted(),
            recoveryPolicy: RecoverOnStartupPolicy.fromTrusted(),
          ),
        ),
      );
      expect(updated4, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated4)));
      expect(updated4 != baseline, isTrue);
      expect(baseline != updated4, isTrue);
      expect(updated4.hashCode, isNot(equals(baseline.hashCode)));
      final updated5 = baseline.copyWith(
        testingContract: ZfaTestingContract.fromTrusted(
          injectFakes: false,
          deterministicClock: false,
        ),
      );
      expect(
        updated5.testingContract,
        equals(
          ZfaTestingContract.fromTrusted(
            injectFakes: false,
            deterministicClock: false,
          ),
        ),
      );
      expect(updated5, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated5)));
      expect(updated5 != baseline, isTrue);
      expect(baseline != updated5, isTrue);
      expect(updated5.hashCode, isNot(equals(baseline.hashCode)));
      final updated6 = baseline.copyWith(
        flutterBridge: ZfaWidgetBridgeDescriptor.fromTrusted(
          mountPoint: 'mountPoint-beta-10',
          hotReload: false,
        ),
      );
      expect(
        updated6.flutterBridge,
        equals(
          ZfaWidgetBridgeDescriptor.fromTrusted(
            mountPoint: 'mountPoint-beta-10',
            hotReload: false,
          ),
        ),
      );
      expect(updated6, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated6)));
      expect(updated6 != baseline, isTrue);
      expect(baseline != updated6, isTrue);
      expect(updated6.hashCode, isNot(equals(baseline.hashCode)));
    });
    test('names the offending pointer on a bad wire field', () {
      final baseline = ZfaLayerSpec.fromTrusted(
        publicExports: <String>['publicExportsItem-alpha-1'],
        persistence: InMemoryPersistenceDescriptor.fromTrusted(),
        capabilities: <ZfaCapabilityDescriptor>[ZfaCapabilityDescriptor.clock],
        links: ZfaLinkDescriptor.inProcess,
        diContract: ZfaDiBootstrapDescriptor.fromTrusted(
          entrypoint: 'entrypoint-alpha-5',
          singletonPolicy: EagerSingletonPolicy.fromTrusted(),
          recoveryPolicy: RecoverOnStartupPolicy.fromTrusted(),
        ),
        testingContract: ZfaTestingContract.fromTrusted(
          injectFakes: true,
          deterministicClock: true,
        ),
        flutterBridge: ZfaWidgetBridgeDescriptor.fromTrusted(
          mountPoint: 'mountPoint-alpha-7',
          hotReload: true,
        ),
      );
      final validWire = baseline.toWire();
      final bad0Wire = Map<String, Object?>.of(validWire);
      bad0Wire['publicExports'] = Object();
      final bad0 = ZfaLayerSpec.fromWire(bad0Wire);
      expect(bad0.isOk, isFalse);
      expect(bad0, isA<BoundaryErr<ZfaLayerSpec>>());
      expect(
        (bad0 as BoundaryErr<ZfaLayerSpec>).violations.any(
          (FieldViolation v) =>
              v.path == '/publicExports' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad0.getOrThrow(), throwsStateError);
      final bad1Wire = Map<String, Object?>.of(validWire);
      bad1Wire['persistence'] = Object();
      final bad1 = ZfaLayerSpec.fromWire(bad1Wire);
      expect(bad1.isOk, isFalse);
      expect(bad1, isA<BoundaryErr<ZfaLayerSpec>>());
      expect(
        (bad1 as BoundaryErr<ZfaLayerSpec>).violations.any(
          (FieldViolation v) =>
              v.path == '/persistence' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad1.getOrThrow(), throwsStateError);
      final bad2Wire = Map<String, Object?>.of(validWire);
      bad2Wire['capabilities'] = Object();
      final bad2 = ZfaLayerSpec.fromWire(bad2Wire);
      expect(bad2.isOk, isFalse);
      expect(bad2, isA<BoundaryErr<ZfaLayerSpec>>());
      expect(
        (bad2 as BoundaryErr<ZfaLayerSpec>).violations.any(
          (FieldViolation v) =>
              v.path == '/capabilities' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad2.getOrThrow(), throwsStateError);
      final bad3Wire = Map<String, Object?>.of(validWire);
      bad3Wire['links'] = Object();
      final bad3 = ZfaLayerSpec.fromWire(bad3Wire);
      expect(bad3.isOk, isFalse);
      expect(bad3, isA<BoundaryErr<ZfaLayerSpec>>());
      expect(
        (bad3 as BoundaryErr<ZfaLayerSpec>).violations.any(
          (FieldViolation v) =>
              v.path == '/links' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad3.getOrThrow(), throwsStateError);
      final bad4Wire = Map<String, Object?>.of(validWire);
      bad4Wire['diContract'] = Object();
      final bad4 = ZfaLayerSpec.fromWire(bad4Wire);
      expect(bad4.isOk, isFalse);
      expect(bad4, isA<BoundaryErr<ZfaLayerSpec>>());
      expect(
        (bad4 as BoundaryErr<ZfaLayerSpec>).violations.any(
          (FieldViolation v) =>
              v.path == '/diContract' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad4.getOrThrow(), throwsStateError);
      final bad5Wire = Map<String, Object?>.of(validWire);
      bad5Wire['testingContract'] = Object();
      final bad5 = ZfaLayerSpec.fromWire(bad5Wire);
      expect(bad5.isOk, isFalse);
      expect(bad5, isA<BoundaryErr<ZfaLayerSpec>>());
      expect(
        (bad5 as BoundaryErr<ZfaLayerSpec>).violations.any(
          (FieldViolation v) =>
              v.path == '/testingContract' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad5.getOrThrow(), throwsStateError);
      final bad6Wire = Map<String, Object?>.of(validWire);
      bad6Wire['flutterBridge'] = Object();
      final bad6 = ZfaLayerSpec.fromWire(bad6Wire);
      expect(bad6.isOk, isFalse);
      expect(bad6, isA<BoundaryErr<ZfaLayerSpec>>());
      expect(
        (bad6 as BoundaryErr<ZfaLayerSpec>).violations.any(
          (FieldViolation v) =>
              v.path == '/flutterBridge' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad6.getOrThrow(), throwsStateError);
    });
    test('describes every field with its own wire key and pointer', () {
      expect(ZfaLayerSpecFields.publicExports.name, equals('publicExports'));
      expect(ZfaLayerSpecFields.publicExports.jsonKey, equals('publicExports'));
      expect(
        ZfaLayerSpecFields.publicExports.pointer,
        equals('/publicExports'),
      );
      expect(ZfaLayerSpecFields.persistence.name, equals('persistence'));
      expect(ZfaLayerSpecFields.persistence.jsonKey, equals('persistence'));
      expect(ZfaLayerSpecFields.persistence.pointer, equals('/persistence'));
      expect(ZfaLayerSpecFields.capabilities.name, equals('capabilities'));
      expect(ZfaLayerSpecFields.capabilities.jsonKey, equals('capabilities'));
      expect(ZfaLayerSpecFields.capabilities.pointer, equals('/capabilities'));
      expect(ZfaLayerSpecFields.links.name, equals('links'));
      expect(ZfaLayerSpecFields.links.jsonKey, equals('links'));
      expect(ZfaLayerSpecFields.links.pointer, equals('/links'));
      expect(ZfaLayerSpecFields.diContract.name, equals('diContract'));
      expect(ZfaLayerSpecFields.diContract.jsonKey, equals('diContract'));
      expect(ZfaLayerSpecFields.diContract.pointer, equals('/diContract'));
      expect(
        ZfaLayerSpecFields.testingContract.name,
        equals('testingContract'),
      );
      expect(
        ZfaLayerSpecFields.testingContract.jsonKey,
        equals('testingContract'),
      );
      expect(
        ZfaLayerSpecFields.testingContract.pointer,
        equals('/testingContract'),
      );
      expect(ZfaLayerSpecFields.flutterBridge.name, equals('flutterBridge'));
      expect(ZfaLayerSpecFields.flutterBridge.jsonKey, equals('flutterBridge'));
      expect(
        ZfaLayerSpecFields.flutterBridge.pointer,
        equals('/flutterBridge'),
      );
      expect(ZfaLayerSpecFields.all.length, 7);
      expect(ZfaLayerSpecFields.all.first.name, equals('publicExports'));
      expect(
        ZfaLayerSpecFields.all.map((f) => f.name).toSet(),
        equals(<String>{
          'publicExports',
          'persistence',
          'capabilities',
          'links',
          'diContract',
          'testingContract',
          'flutterBridge',
        }),
      );
    });
    test('seeds deterministic, list-agreeing mock fixtures', () {
      final seededOnce = ZfaLayerSpecMockData.single(seed: 3);
      expect(seededOnce, equals(ZfaLayerSpecMockData.single(seed: 3)));
      final seededList = ZfaLayerSpecMockData.list(count: 4);
      expect(seededList.length, 4);
      expect(
        seededList.elementAt(0),
        equals(ZfaLayerSpecMockData.single(seed: 0)),
      );
      expect(
        seededList.elementAt(1),
        equals(ZfaLayerSpecMockData.single(seed: 1)),
      );
      expect(
        seededList.elementAt(2),
        equals(ZfaLayerSpecMockData.single(seed: 2)),
      );
      expect(
        seededList.elementAt(3),
        equals(ZfaLayerSpecMockData.single(seed: 3)),
      );
      expect(
        ZfaLayerSpecMockData.single(seed: 3),
        isNot(equals(ZfaLayerSpecMockData.single(seed: 9))),
      );
    });
  });
}
