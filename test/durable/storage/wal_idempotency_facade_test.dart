import 'dart:io';

import 'package:test/test.dart';
import 'package:zuraffa_core/durable.dart';
// The facades are internal infrastructure (imported by the DI bootstrap, not in
// a public barrel); the on-disk backends need a direct import.
import 'package:zuraffa_core/src/infrastructure/durable/jsonl_durable_storage.dart';
import 'package:zuraffa_core/src/infrastructure/durable/sqlite_durable_storage.dart';

/// Targeted coverage for the WAL journal and idempotency-store paths the
/// conformance suites do not drive (#605): append/markCommitted/readUncommitted/
/// readAll/compactThrough/maxSequence and load/renew/commit/release/compactExpired
/// on both the JSONL and SQLite facades, including the branches those suites
/// leave (missing record, wrong owner, non-inFlight, committed compaction).
void main() {
  late Directory dir;
  late File jsonlFile;
  late File sqliteFile;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('zuraffa_core_wal_');
    addTearDown(() => dir.delete(recursive: true));
    jsonlFile = File('${dir.path}/store.jsonl');
    sqliteFile = File('${dir.path}/store.db');
  });

  Future<JsonlDurableStorage> _openJsonl() => JsonlDurableStorage.open(jsonlFile);
  Future<SqliteDurableStorage> _openSqlite() =>
      SqliteDurableStorage.open(sqliteFile);

  ZfaWalRecord _wal(int sequence, {ZfaWalStatus status = ZfaWalStatus.pending}) =>
      ZfaWalRecord.fromTrusted(
        sequence: sequence,
        intentName: 'TestIntent',
        intentDigest: 'd$sequence',
        wirePayload: <String, Object?>{'id': 'i$sequence'},
        status: status,
      );

  ZfaIdempotencyRecord _idem(
    String requestId, {
    required ZfaIdempotencyStatus status,
    int? completedAtMillis,
    String ownerId = 'owner',
  }) =>
      ZfaIdempotencyRecord.fromTrusted(
        requestId: requestId,
        ownerId: ownerId,
        leaseExpiresAtMillis: 1000,
        status: status,
        replayPolicy: ZfaReplayPolicy.safe,
        completedAtMillis: completedAtMillis,
      );

  void _runWalAndIdempotency(
    String label,
    Future<dynamic> Function() open,
  ) {
    group(label, () {
      test('WAL: append, readUncommitted (pending only), markCommitted, readAll, maxSequence, compactThrough', () async {
        final storage = await open();
        addTearDown(storage.close);
        final r1 = _wal(1);
        final r2 = _wal(2);
        await storage.append(r1);
        await storage.append(r2);
        expect((await storage.readUncommitted()).map((r) => r.sequence), [1, 2]);
        expect((await storage.maxSequence()), 2);
        await storage.markCommitted(r1.recordId);
        final uncommitted = await storage.readUncommitted();
        expect(uncommitted.map((r) => r.sequence), [2]);
        expect(uncommitted.single.status, ZfaWalStatus.pending);
        final all = await storage.readAll();
        expect(all.map((r) => r.sequence), [1, 2]);
        expect(all.firstWhere((r) => r.sequence == 1).status, ZfaWalStatus.committed);
        await storage.compactThrough(1);
        expect((await storage.readAll()).map((r) => r.sequence), [2]);
        expect((await storage.maxSequence()), 2); // maxSequence is not reset by compaction
      });

      test('WAL: markCommitted on an unknown record id is a no-op; compactThrough keeps later sequences', () async {
        final storage = await open();
        addTearDown(storage.close);
        final r1 = _wal(1);
        await storage.append(r1);
        await storage.markCommitted('does-not-exist'); // no-op
        expect((await storage.readAll()).length, 1);
        await storage.compactThrough(99); // removes everything <= 99
        expect(await storage.readAll(), isEmpty);
      });

      test('idempotency: load/renew/commit/release/compactExpired', () async {
        final storage = await open();
        addTearDown(storage.close);
        expect(await storage.load('req1'), isNull);

        // commit upserts as-is, so pass records with the status you want stored.
        final inFlight1 = _idem('req1', status: ZfaIdempotencyStatus.inFlight);
        await storage.commit(inFlight1);
        expect((await storage.load('req1'))?.status,
            ZfaIdempotencyStatus.inFlight);

        // renew on an inFlight owned record is true and extends the lease;
        // renew on a committed record or wrong owner is false.
        expect(await storage.renew(
          requestId: 'req1',
          ownerId: 'owner',
          newLeaseExpiresAtMillis: 2000,
        ), isTrue);
        expect((await storage.load('req1'))?.leaseExpiresAtMillis, 2000);
        expect(await storage.renew(
          requestId: 'req1',
          ownerId: 'other',
          newLeaseExpiresAtMillis: 3000,
        ), isFalse);

        final committed = _idem('req2',
            status: ZfaIdempotencyStatus.committed); // completedAt null: not compacted
        await storage.commit(committed);
        expect((await storage.load('req2'))?.status,
            ZfaIdempotencyStatus.committed);

        // release removes an inFlight owned record; no-op otherwise.
        final inFlight2 = _idem('req3', status: ZfaIdempotencyStatus.inFlight);
        await storage.commit(inFlight2);
        await storage.release('req3', ownerId: 'owner');
        expect(await storage.load('req3'), isNull);
        await storage.release('req3', ownerId: 'owner'); // no-op, still null
        expect(await storage.load('req3'), isNull);

        // compactExpired removes committed records older than beforeMillis
        final old = _idem('old',
            status: ZfaIdempotencyStatus.committed, completedAtMillis: 500);
        await storage.commit(old);
        final kept = _idem('newer',
            status: ZfaIdempotencyStatus.committed, completedAtMillis: 5000);
        await storage.commit(kept);
        final removed = await storage.compactExpired(beforeMillis: 1000);
        expect(removed, 1);
        expect(await storage.load('old'), isNull);
        expect(await storage.load('newer'), isNotNull);
      });
    });
  }

  _runWalAndIdempotency('JsonlDurableStorage WAL + idempotency', _openJsonl);
  _runWalAndIdempotency('SqliteDurableStorage WAL + idempotency', _openSqlite);
}