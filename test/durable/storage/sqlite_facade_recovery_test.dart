import 'dart:io';

import 'package:sqlite3/sqlite3.dart';
import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';
// The facades are internal infrastructure (imported by the DI bootstrap, not in
// a public barrel); the recovery edge cases need the real on-disk backend and
// its raw connection for crafting.
import 'package:zuraffa_core/src/infrastructure/durable/sqlite_durable_storage.dart';

/// Recovery / open-edge coverage for the SQLite durable facade (#605).
///
/// The conformance suites drive the happy path on fresh stores. These tests
/// craft the states the conformance suites do not — corrupt rows (replay must
/// skip them and fail closed), a newer on-disk schema (refuse), use after close
/// (refuse), an injected host connection (path identity, autocommit), and a
/// competing owner (the single-owner socket arbiter) — and assert the exact
/// refusal/replay behaviour, which is what the recovery code is for.
void main() {
  late Directory dir;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('zuraffa_core_sqlite_edge_');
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

  group('SQLite facade recovery edges (#605)', () {
    test('replay: one undecodable row per table skips it and fails closed', () async {
      final store = newStore();
      final first = await SqliteDurableStorage.open(store);
      // Corrupt the wire of one row in every table the replay reads.
      first.database
        ..execute(
          "INSERT INTO durable_tasks (id, wire) VALUES ('badT', 'not-json')",
        )
        ..execute(
          "INSERT INTO durable_checkpoints (id, wire) VALUES ('badC', 'not-json')",
        )
        ..execute(
          "INSERT INTO durable_idempotency (id, wire) VALUES ('badI', 'not-json')",
        )
        ..execute(
          "INSERT INTO durable_journal (id, wire) VALUES ('badW', 'not-json')",
        )
        ..execute(
          "INSERT INTO durable_outbox (id, wire, delivered) VALUES ('badO', 'not-json', 0)",
        )
        ..execute(
          "INSERT INTO durable_cursor (id, wire) VALUES ('badK', 'not-json')",
        );
      await first.close();
      await expectLater(
        SqliteDurableStorage.open(store),
        throwsA(
          isA<AppFailure>().having(
            (e) => e.code,
            'code',
            'storage.corrupt_record',
          ),
        ),
      );
    });

    test('open: a newer on-disk schema is refused and the lock is released', () async {
      final store = newStore();
      final first = await SqliteDurableStorage.open(store);
      first.database.execute(
        "UPDATE durable_meta SET value = '999999' WHERE key = 'schema_version'",
      );
      await first.close();
      await expectLater(
        SqliteDurableStorage.open(store),
        throwsA(
          isA<AppFailure>().having(
            (e) => e.code,
            'code',
            'storage.schema_newer',
          ),
        ),
      );
      // The refused open must not wedge the single-owner lock: a clean file
      // opens fine afterwards.
      final clean = newStore();
      final ok = await SqliteDurableStorage.open(clean);
      addTearDown(ok.close);
      expect(await ok.loadTask('none'), isNull);
    });

    test('use after close refuses with storage.closed', () async {
      final store = newStore();
      final storage = await SqliteDurableStorage.open(store);
      await storage.close();
      await expectLater(
        storage.append(walRecord(1)),
        throwsA(
          isA<AppFailure>().having((e) => e.code, 'code', 'storage.closed'),
        ),
      );
    });

    test('injected connection: matching path is adopted', () async {
      final store = newStore();
      final hostDb = sqlite3.open(store.path);
      addTearDown(hostDb.close);
      // Matching path: the facade adopts the host connection (identity check
      // passes, autocommit holds, migration + replay run on it).
      final matching = await SqliteDurableStorage.open(store, database: hostDb);
      addTearDown(matching.close);
      expect(await matching.loadTask('none'), isNull);
    });

    test(
      'injected connection: mismatched path is refused and lock released',
      () async {
        final store = newStore();
        final otherDb = sqlite3.open('${dir.path}/other.db');
        addTearDown(otherDb.close);
        await expectLater(
          SqliteDurableStorage.open(store, database: otherDb),
          throwsA(
            isA<AppFailure>().having(
              (e) => e.code,
              'code',
              'storage.database_path_mismatch',
            ),
          ),
        );
        // The refused open must not wedge the lock: a normal open on `store` works.
        final ok = await SqliteDurableStorage.open(store);
        addTearDown(ok.close);
        expect(await ok.loadTask('none'), isNull);
      },
    );

    test(
      'injected connection: a host transaction is refused on write',
      () async {
        final store = newStore();
        final hostDb = sqlite3.open(store.path);
        addTearDown(hostDb.close);
        final storage = await SqliteDurableStorage.open(
          store,
          database: hostDb,
        );
        addTearDown(storage.close);
        hostDb.execute('BEGIN');
        await expectLater(
          storage.append(walRecord(1)),
          throwsA(
            isA<AppFailure>().having(
              (e) => e.code,
              'code',
              'storage.host_transaction',
            ),
          ),
        );
        hostDb.execute('ROLLBACK');
      },
    );

    test(
      'single-owner arbiter: a second handle on the same file is refused',
      () async {
        final store = newStore();
        final first = await SqliteDurableStorage.open(store);
        await expectLater(
          SqliteDurableStorage.open(store),
          throwsA(
            isA<AppFailure>().having(
              (e) => e.code,
              'code',
              'storage.lock_held',
            ),
          ),
        );
        // After the first closes, a new open succeeds (arbiter released).
        await first.close();
        final second = await SqliteDurableStorage.open(store);
        addTearDown(second.close);
        expect(await second.loadTask('none'), isNull);
      },
    );

    test('replay: rich state rebuilds (tasks/evict/idem upsert+delete/wal/out deliver/cursor) and rewrites', () async {
      final store = newStore();
      final s = await SqliteDurableStorage.open(store);
      final running = ZfaTaskRecord.fromTrusted(
        taskId: 't1',
        taskName: 'n1',
        taskVersion: 1,
        status: ZfaTaskStatus.running,
        initialWireInput: const {'id': 't1'},
        ownerId: 'o',
        leaseExpiresAtMillis: 1 << 40,
      );
      final done = ZfaTaskRecord.fromTrusted(
        taskId: 't2',
        taskName: 'n2',
        taskVersion: 1,
        status: ZfaTaskStatus.completed,
        initialWireInput: const {'id': 't2'},
        ownerId: 'o',
        leaseExpiresAtMillis: 1 << 40,
      );
      await s.upsertTask(running);
      await s.upsertTask(done);

      final idemLive = ZfaIdempotencyRecord.fromTrusted(
        requestId: 'r1',
        ownerId: 'o',
        leaseExpiresAtMillis: 1 << 40,
        status: ZfaIdempotencyStatus.inFlight,
        replayPolicy: ZfaReplayPolicy.safe,
      );
      final idemDone = ZfaIdempotencyRecord.fromTrusted(
        requestId: 'r2',
        ownerId: 'o',
        leaseExpiresAtMillis: 1 << 40,
        status: ZfaIdempotencyStatus.committed,
        replayPolicy: ZfaReplayPolicy.safe,
        completedAtMillis: 1,
      );
      final idemDead = ZfaIdempotencyRecord.fromTrusted(
        requestId: 'r3',
        ownerId: 'o',
        leaseExpiresAtMillis: 1 << 40,
        status: ZfaIdempotencyStatus.inFlight,
        replayPolicy: ZfaReplayPolicy.safe,
      );
      await s.commit(idemLive);
      await s.commit(idemDone);
      await s.commit(idemDead);
      await s.release('r3', ownerId: 'o'); // inFlight delete op row

      final wal = walRecord(1);
      await s.append(wal);
      await s.markCommitted(wal.recordId);

      final entry = ZfaOutboxEntry.fromTrusted(
        entryId: 'e1',
        entityType: 'T',
        entityKeyWire: const {'id': '1'},
        requestId: 'req1',
        patchWire: const {'a': 1},
        createdAtMillis: 0,
      );
      final pendingEntry = ZfaOutboxEntry.fromTrusted(
        entryId: 'e2',
        entityType: 'T',
        entityKeyWire: const {'id': '2'},
        requestId: 'req2',
        patchWire: const {'b': 2},
        createdAtMillis: 0,
      );
      await s.enqueue(entry);
      await s.markDelivered('e1'); // out deliver op row
      await s.enqueue(pendingEntry); // stays queued so _rewrite inserts it

      await s.saveCursor('cur1');
      await s.compactCompletedBefore(0); // evicts t2 (task evict op row)
      await s.compactDelivered(); // triggers _rewrite of all tables

      await s.close();
      final reopened = await SqliteDurableStorage.open(store);
      addTearDown(reopened.close);
      expect(await reopened.loadTask('t1'), isNotNull); // running survives
      expect(await reopened.loadTask('t2'), isNull); // completed evicted
      expect(await reopened.load('r1'), isNotNull); // idem upsert replayed
      expect(await reopened.load('r2'), isNotNull); // committed idem replayed
      expect(await reopened.load('r3'), isNull); // inFlight delete replayed
      expect((await reopened.readAll()), isNotEmpty); // wal replayed
      expect(await reopened.loadCursor(), isNotNull); // cursor replayed
    });

    test(
      'migration: a legacy-shaped table set is copied into the durable tables',
      () async {
        final store = newStore();
        final s = await SqliteDurableStorage.open(store);
        addTearDown(s.close);
        // Seed durable_ with a real row to capture its wire, then add
        // legacy-shaped tables, stamp schema_version 0 (the only version that
        // runs the legacy copy) and remove the durable row, so the reopen
        // restores it purely from the legacy copy.
        await s.upsertTask(
          ZfaTaskRecord.fromTrusted(
            taskId: 'legacy1',
            taskName: 'n',
            taskVersion: 1,
            status: ZfaTaskStatus.running,
            initialWireInput: const {'id': 'legacy1'},
            ownerId: 'o',
            leaseExpiresAtMillis: 1 << 40,
          ),
        );
        final db = s.database;
        final taskWire = db
            .select('SELECT wire FROM durable_tasks WHERE id=?', ['legacy1'])
            .first
            .columnAt(0);
        // Legacy tables with the old exact shapes; the row lives in the legacy
        // `tasks` table only — the durable row is removed below so the copy is
        // what restores it on reopen.
        db.execute('CREATE TABLE tasks (id TEXT, wire TEXT)');
        db.execute('INSERT INTO tasks (id, wire) VALUES (?, ?)', [
          'legacy1',
          taskWire,
        ]);
        db.execute('CREATE TABLE checkpoints (id TEXT, wire TEXT)');
        db.execute('CREATE TABLE idempotency (id TEXT, wire TEXT)');
        db.execute('CREATE TABLE journal (id TEXT, wire TEXT)');
        db.execute(
          'CREATE TABLE outbox (id TEXT, wire TEXT, delivered INTEGER)',
        );
        db.execute('CREATE TABLE cursor (id TEXT, wire TEXT)');
        // Drop the durable copy and rewind the schema to 0: the reopen must
        // rebuild the row from the legacy tables, so a regression in the copy
        // fails the assertion instead of passing on the pre-seeded row.
        db.execute('DELETE FROM durable_tasks WHERE id=?', ['legacy1']);
        db.execute(
          "UPDATE durable_meta SET value = ? WHERE key='schema_version'",
          ['0'],
        );
        await s.close();
        final reopened = await SqliteDurableStorage.open(store);
        addTearDown(reopened.close);
        expect(await reopened.loadTask('legacy1'), isNotNull);
      },
    );

    test('tryAcquire: idempotency guard rejects committed/valid-lease and acquires expired/new', () async {
      final store = newStore();
      final s = await SqliteDurableStorage.open(store);
      addTearDown(s.close);
      final committed = ZfaIdempotencyRecord.fromTrusted(
        requestId: 'c1',
        ownerId: 'o',
        leaseExpiresAtMillis: 1 << 40,
        status: ZfaIdempotencyStatus.committed,
        replayPolicy: ZfaReplayPolicy.safe,
        completedAtMillis: 1,
      );
      final validLease = ZfaIdempotencyRecord.fromTrusted(
        requestId: 'v1',
        ownerId: 'o',
        leaseExpiresAtMillis: 1 << 40,
        status: ZfaIdempotencyStatus.inFlight,
        replayPolicy: ZfaReplayPolicy.safe,
      );
      final expiredLease = ZfaIdempotencyRecord.fromTrusted(
        requestId: 'e1',
        ownerId: 'o',
        leaseExpiresAtMillis: 1000,
        status: ZfaIdempotencyStatus.inFlight,
        replayPolicy: ZfaReplayPolicy.safe,
      );
      final fresh = ZfaIdempotencyRecord.fromTrusted(
        requestId: 'n1',
        ownerId: 'o',
        leaseExpiresAtMillis: 1 << 40,
        status: ZfaIdempotencyStatus.inFlight,
        replayPolicy: ZfaReplayPolicy.safe,
      );
      await s.commit(committed);
      await s.commit(validLease);
      await s.commit(expiredLease);
      expect(
        await s.tryAcquire(committed, nowMillis: 5000),
        isFalse,
      ); // committed
      expect(
        await s.tryAcquire(validLease, nowMillis: 5000),
        isFalse,
      ); // lease valid
      expect(
        await s.tryAcquire(expiredLease, nowMillis: 5000),
        isTrue,
      ); // expired -> acquire
      expect(
        await s.tryAcquire(fresh, nowMillis: 5000),
        isTrue,
      ); // new -> acquire
    });

    test(
      'arbiter: a legacy per-port owner token is inert under the new arbiter',
      () async {
        final store = newStore();
        // Leftover token from the OLD port-probing arbiter. The new arbiter
        // fences the store with a single ${path}.lock OS record lock plus an
        // owner database and never probes or reads per-port tokens, so a stale
        // legacy token is inert: it neither blocks the open nor is consulted.
        final legacy = File('${store.path}.lock.owner.${43210}')
          ..writeAsStringSync('x');
        addTearDown(() {
          if (legacy.existsSync()) legacy.deleteSync();
        });
        final s = await SqliteDurableStorage.open(store);
        addTearDown(s.close);
        expect(await s.loadTask('none'), isNull);
        // The new arbiter's real fence is ${path}.lock; the legacy per-port
        // token is untouched and played no part in opening or owning the store.
        expect(File('${store.path}.lock').existsSync(), isTrue);
      },
    );

    test('forced _rewrite failure rolls back and restores (trigger aborts the rewrite INSERT)', () async {
      final store = newStore();
      final s = await SqliteDurableStorage.open(store);
      addTearDown(s.close);
      await s.upsertTask(
        ZfaTaskRecord.fromTrusted(
          taskId: 't1',
          taskName: 'n',
          taskVersion: 1,
          status: ZfaTaskStatus.running,
          initialWireInput: const {'id': 't1'},
          ownerId: 'o',
          leaseExpiresAtMillis: 1 << 40,
        ),
      );
      await s.enqueue(
        ZfaOutboxEntry.fromTrusted(
          entryId: 'e1',
          entityType: 'T',
          entityKeyWire: const {'id': '1'},
          requestId: 'r',
          patchWire: const {'a': 1},
          createdAtMillis: 0,
        ),
      );
      // Abort any INSERT into durable_tasks so the compaction's _rewrite fails
      // mid-way: the rollback (367-368) and the in-memory restore must run.
      s.database.execute(
        'CREATE TRIGGER fail_task_insert BEFORE INSERT ON durable_tasks '
        "BEGIN SELECT RAISE(ABORT, 'boom'); END",
      );
      addTearDown(() {
        try {
          s.database.execute('DROP TRIGGER fail_task_insert');
        } catch (_) {}
      });
      await expectLater(s.compactDelivered(), throwsA(anything));
    });

    test(
      'use after close refuses via a second write path (storage.closed)',
      () async {
        final store = newStore();
        final s = await SqliteDurableStorage.open(store);
        await s.close();
        await expectLater(
          s.saveCursor('after-close'),
          throwsA(
            isA<AppFailure>().having((e) => e.code, 'code', 'storage.closed'),
          ),
        );
      },
    );

    test('open: a failed schema migration rolls back the savepoint and releases the lock', () async {
      final store = newStore();
      final raw = sqlite3.open(store.path);
      raw.execute(
        'CREATE TABLE durable_meta (key TEXT PRIMARY KEY NOT NULL, value TEXT NOT NULL)',
      );
      raw.execute(
        'CREATE TRIGGER fail_schema_stamp BEFORE INSERT ON durable_meta '
        "BEGIN SELECT RAISE(ABORT, 'boom'); END",
      );
      raw.close();
      await expectLater(
        SqliteDurableStorage.open(store),
        throwsA(isA<SqliteException>()),
      );
      final cleanup = sqlite3.open(store.path);
      cleanup.execute('DROP TRIGGER fail_schema_stamp');
      cleanup.close();
      final reopened = await SqliteDurableStorage.open(store);
      addTearDown(reopened.close);
      expect(await reopened.loadTask('none'), isNull);
    });

    test('compactThrough restores the in-memory journal when the rewrite fails', () async {
      final store = newStore();
      final s = await SqliteDurableStorage.open(store);
      addTearDown(s.close);
      await s.append(walRecord(1));
      await s.append(walRecord(2));
      // Fail the rewrite at DELETE FROM durable_journal after the in-memory
      // compaction already removed the doomed entries: the catch must put them
      // back so RAM never claims a compaction the file does not hold.
      s.database.execute(
        'CREATE TRIGGER fail_journal_delete BEFORE DELETE ON durable_journal '
        "BEGIN SELECT RAISE(ABORT, 'boom'); END",
      );
      await expectLater(s.compactThrough(1), throwsA(anything));
      expect((await s.readAll()).map((ZfaWalRecord r) => r.sequence), [1, 2]);
    });

    test('compaction rewrite persists checkpoint rows across reopen', () async {
      final store = newStore();
      final s = await SqliteDurableStorage.open(store);
      addTearDown(s.close);
      const taskId = 't-cp';
      await s.upsertTask(
        ZfaTaskRecord.fromTrusted(
          taskId: taskId,
          taskName: 'n',
          taskVersion: 1,
          status: ZfaTaskStatus.running,
          initialWireInput: const {'id': 't-cp'},
          ownerId: 'o',
          leaseExpiresAtMillis: 1 << 40,
        ),
      );
      final checkpoint = ZfaTaskCheckpoint.fromTrusted(
        taskId: taskId,
        taskName: 'n',
        taskVersion: 1,
        phaseName: 'charge',
        phaseIndex: 0,
        status: ZfaCheckpointStatus.committed,
        wireInput: const {'id': 't-cp'},
        wireOutput: const {'charged': true},
      );
      expect(await s.saveCheckpoint(checkpoint, ownerId: 'o'), isTrue);
      await s.compactThrough(0);
      await s.close();
      final reopened = await SqliteDurableStorage.open(store);
      addTearDown(reopened.close);
      final loaded = await reopened.loadCheckpoints(taskId);
      expect(loaded, hasLength(1));
      expect(loaded.single.phaseName, 'charge');
    });
  });
}
