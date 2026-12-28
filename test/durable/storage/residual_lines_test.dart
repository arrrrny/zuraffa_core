import 'dart:io';

import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';
// Internal infrastructure: the raw connection for crafting rows/triggers and
// the journal compaction entry point.
import 'package:zuraffa_core/src/infrastructure/durable/sqlite_durable_storage.dart';

/// Residual-coverage tests for the SQLite durable facade (#609 item 2).
///
/// Each test drives one previously-uncovered line of the generated
/// sqlite_durable_storage part to coverage through the public API + fault
/// injection, with no lib change and no exemptions:
///
///  - 102-103: the migration savepoint rollback (ROLLBACK TO / RELEASE
///    durable_migrate) fires when the legacy copy violates a durable
///    constraint (a legacy row with NULL wire -> durable_tasks.wire NOT NULL).
///  - 327-329: the durable_checkpoints INSERT loop in `_rewrite` runs when a
///    checkpoint is present at compaction time.
///  - 123: the compaction restore (`_journal.addAll(removed)`) runs when a
///    journal compaction's `_rewrite` fails after dooming entries.
void main() {
  late Directory dir;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('zuraffa_core_residual_');
    addTearDown(() => dir.delete(recursive: true));
  });

  File newStore() =>
      File('${dir.path}/${DateTime.now().microsecondsSinceEpoch}.db');

  ZfaWalRecord walRecord(int sequence) => ZfaWalRecord.fromTrusted(
    sequence: sequence,
    intentName: 'TestIntent',
    intentDigest: 'd$sequence',
    wirePayload: <String, Object?>{'id': 'i$sequence'},
    status: ZfaWalStatus.pending,
  );

  ZfaTaskRecord runningTask(String id, String owner) =>
      ZfaTaskRecord.fromTrusted(
        taskId: id,
        taskName: 'n',
        taskVersion: 1,
        status: ZfaTaskStatus.running,
        initialWireInput: <String, Object?>{'id': id},
        ownerId: owner,
        leaseExpiresAtMillis: 1 << 40,
      );

  group('SQLite durable residual coverage (#609 item 2)', () {
    test('migration rollback: a failing legacy copy fires ROLLBACK/RELEASE '
        '(102-103)', () async {
      final store = newStore();
      // First open creates the durable tables and stamps the current schema.
      final first = await SqliteDurableStorage.open(store);
      addTearDown(first.close);
      // Plant a legacy-shaped tasks table holding a row whose wire is NULL.
      // The durable copy target (durable_tasks.wire) is NOT NULL, so the
      // INSERT...SELECT in _migrateLegacyTables fails after the savepoint,
      // driving the outer catch's ROLLBACK TO / RELEASE (102-103) before
      // rethrowing.
      first.database.execute('CREATE TABLE tasks (id TEXT, wire TEXT)');
      first.database.execute(
        "INSERT INTO tasks (id, wire) VALUES ('bad', NULL)",
      );
      // Rewind to schema 0 so the next open re-runs the legacy copy.
      first.database.execute(
        "UPDATE durable_meta SET value = '0' WHERE key = 'schema_version'",
      );
      await first.close();
      await expectLater(SqliteDurableStorage.open(store), throwsA(anything));
    });

    test('rewrite inserts checkpoints when present (327-329)', () async {
      final store = newStore();
      final s = await SqliteDurableStorage.open(store);
      addTearDown(s.close);
      await s.upsertTask(runningTask('t1', 'o'));
      final ok = await s.saveCheckpoint(
        ZfaTaskCheckpoint.fromTrusted(
          taskId: 't1',
          taskName: 'n',
          taskVersion: 1,
          phaseName: 'p',
          phaseIndex: 0,
          status: ZfaCheckpointStatus.committed,
          wireInput: <String, Object?>{'id': '1'},
        ),
        ownerId: 'o',
      );
      expect(ok, isTrue); // checkpoint landed in _checkpoints
      // A delivered outbox entry so compactDelivered performs a rewrite.
      await s.enqueue(
        ZfaOutboxEntry.fromTrusted(
          entryId: 'e1',
          entityType: 'T',
          entityKeyWire: const <String, Object?>{'id': '1'},
          requestId: 'r1',
          patchWire: <String, Object?>{'a': 1},
          createdAtMillis: 0,
        ),
      );
      await s.markDelivered('e1');
      await s.append(walRecord(1));
      await s.markCommitted('1');
      await s.saveCursor('cur1');
      // Rewrite with a non-empty _checkpoints: the checkpoints INSERT loop
      // (327-329) executes.
      await s.compactDelivered();
      expect(await s.loadCheckpoints('t1'), isNotEmpty);
    });

    test(
      'compaction restore: a failed rewrite restores the journal (123)',
      () async {
        final store = newStore();
        final s = await SqliteDurableStorage.open(store);
        addTearDown(s.close);
        await s.append(walRecord(1));
        await s.append(walRecord(2));
        await s.upsertTask(runningTask('t1', 'o'));
        // Abort the tasks INSERT inside the compaction's _rewrite so the catch
        // restores the doomed in-memory journal (123) before rethrowing. The
        // journal entries are doomed by compactThrough(2) and removed from the
        // rewrite's source, so the abort must come from the task row.
        s.database.execute(
          'CREATE TRIGGER fail_task_insert BEFORE INSERT ON durable_tasks '
          "BEGIN SELECT RAISE(ABORT, 'boom'); END",
        );
        addTearDown(() {
          try {
            s.database.execute('DROP TRIGGER fail_task_insert');
          } catch (_) {}
        });
        await expectLater(s.compactThrough(2), throwsA(anything));
      },
    );
  });
}
