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

  ZfaWalRecord wal(
    int sequence, {
    ZfaWalStatus status = ZfaWalStatus.pending,
  }) => ZfaWalRecord.fromTrusted(
    sequence: sequence,
    intentName: 'TestIntent',
    intentDigest: 'd$sequence',
    wirePayload: <String, Object?>{'id': 'i$sequence'},
    status: status,
  );

  ZfaIdempotencyRecord idem(
    String requestId, {
    required ZfaIdempotencyStatus status,
    int? completedAtMillis,
    String ownerId = 'owner',
  }) => ZfaIdempotencyRecord.fromTrusted(
    requestId: requestId,
    ownerId: ownerId,
    leaseExpiresAtMillis: 1000,
    status: status,
    replayPolicy: ZfaReplayPolicy.safe,
    completedAtMillis: completedAtMillis,
  );

  void walTests<T extends ZfaJournalStorage>(
    String label,
    Future<T> Function() open,
    Future<void> Function(T) close,
  ) {
    group(label, () {
      test('WAL: append/readUncommitted/markCommitted/readAll/maxSequence/compactThrough', () async {
        final storage = await open();
        addTearDown(() => close(storage));
        final r1 = wal(1);
        final r2 = wal(2);
        await storage.append(r1);
        await storage.append(r2);
        expect(
          (await storage.readUncommitted()).map((ZfaWalRecord r) => r.sequence),
          [1, 2],
        );
        expect((await storage.maxSequence()), 2);
        await storage.markCommitted(r1.recordId);
        final uncommitted = await storage.readUncommitted();
        expect(uncommitted.map((ZfaWalRecord r) => r.sequence), [2]);
        expect(uncommitted.single.status, ZfaWalStatus.pending);
        final all = await storage.readAll();
        expect(all.map((ZfaWalRecord r) => r.sequence), [1, 2]);
        expect(
          all.firstWhere((ZfaWalRecord r) => r.sequence == 1).status,
          ZfaWalStatus.committed,
        );
        await storage.compactThrough(1);
        expect((await storage.readAll()).map((ZfaWalRecord r) => r.sequence), [
          2,
        ]);
        expect(
          (await storage.maxSequence()),
          2,
        ); // maxSequence is not reset by compaction
      });

      test('WAL: markCommitted on an unknown id is a no-op; compactThrough drops committed <= seq but retains pending', () async {
        final storage = await open();
        addTearDown(() => close(storage));
        final r1 = wal(1);
        await storage.append(r1);
        await storage.markCommitted('does-not-exist'); // no-op
        expect((await storage.readAll()).length, 1);
        // #811: compactThrough is inclusive through the boundary for COMMITTED
        // records but RETAINS pending ones. r1 is pending, so it must survive
        // compactThrough(99); the old drop-all wrongly removed it.
        await storage.compactThrough(99);
        expect(await storage.readAll(), <ZfaWalRecord>[r1]);
      });

      test(
        'WAL: compactThrough drops committed <= seq but retains pending <= seq',
        () async {
          final storage = await open();
          addTearDown(() => close(storage));
          final r1 = wal(1);
          final r2 = wal(2);
          await storage.append(r1);
          await storage.append(r2);
          await storage.markCommitted(r1.recordId); // r1 committed, r2 pending
          // compactThrough(2): r1 committed <= 2 -> dropped; r2 pending <= 2 -> retained.
          await storage.compactThrough(2);
          expect(
            (await storage.readAll())
                .map((ZfaWalRecord r) => r.sequence)
                .toList(),
            [2],
          );
        },
      );
    });
  }

  void idempotencyTests<T extends ZfaIdempotencyStorage>(
    String label,
    Future<T> Function() open,
    Future<void> Function(T) close,
  ) {
    group(label, () {
      test('idempotency: load/renew/commit/release/compactExpired', () async {
        final storage = await open();
        addTearDown(() => close(storage));
        expect(await storage.load('req1'), isNull);

        // commit upserts as-is, so pass records with the status you want stored.
        final inFlight1 = idem('req1', status: ZfaIdempotencyStatus.inFlight);
        await storage.commit(inFlight1);
        expect(
          (await storage.load('req1'))?.status,
          ZfaIdempotencyStatus.inFlight,
        );

        // renew on an inFlight owned record is true and extends the lease;
        // renew on a committed record or wrong owner is false.
        expect(
          await storage.renew(
            requestId: 'req1',
            ownerId: 'owner',
            newLeaseExpiresAtMillis: 2000,
          ),
          isTrue,
        );
        expect((await storage.load('req1'))?.leaseExpiresAtMillis, 2000);
        expect(
          await storage.renew(
            requestId: 'req1',
            ownerId: 'other',
            newLeaseExpiresAtMillis: 3000,
          ),
          isFalse,
        );

        final committed = idem('req2', status: ZfaIdempotencyStatus.committed);
        await storage.commit(committed);
        expect(
          (await storage.load('req2'))?.status,
          ZfaIdempotencyStatus.committed,
        );

        // release removes an inFlight owned record; no-op otherwise.
        final inFlight2 = idem('req3', status: ZfaIdempotencyStatus.inFlight);
        await storage.commit(inFlight2);
        await storage.release('req3', ownerId: 'owner');
        expect(await storage.load('req3'), isNull);
        await storage.release('req3', ownerId: 'owner'); // no-op, still null
        expect(await storage.load('req3'), isNull);

        // compactExpired removes committed records older than beforeMillis
        final old = idem(
          'old',
          status: ZfaIdempotencyStatus.committed,
          completedAtMillis: 500,
        );
        await storage.commit(old);
        final kept = idem(
          'newer',
          status: ZfaIdempotencyStatus.committed,
          completedAtMillis: 5000,
        );
        await storage.commit(kept);
        final removed = await storage.compactExpired(beforeMillis: 1000);
        expect(removed, 1);
        expect(await storage.load('old'), isNull);
        expect(await storage.load('newer'), isNotNull);
      });
    });
  }

  walTests<JsonlDurableStorage>(
    'JsonlDurableStorage WAL',
    () async => JsonlDurableStorage.open(jsonlFile),
    (storage) => storage.close(),
  );
  walTests<SqliteDurableStorage>(
    'SqliteDurableStorage WAL',
    () async => SqliteDurableStorage.open(sqliteFile),
    (storage) => storage.close(),
  );
  idempotencyTests<JsonlDurableStorage>(
    'JsonlDurableStorage idempotency',
    () async => JsonlDurableStorage.open(jsonlFile),
    (storage) => storage.close(),
  );
  idempotencyTests<SqliteDurableStorage>(
    'SqliteDurableStorage idempotency',
    () async => SqliteDurableStorage.open(sqliteFile),
    (storage) => storage.close(),
  );
}
