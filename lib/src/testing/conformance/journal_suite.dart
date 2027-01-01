import 'package:zuraffa_core/durable.dart';

import 'harness.dart';

/// Shared contract conformance suite for any [ZfaJournalStorage] implementation
/// (`InMemoryJournalStorage`, `JsonlDurableStorage`, `SqliteDurableStorage`,
/// etc.).
void runJournalStorageConformanceSuite<B>({
  required ZfaConformanceHarness harness,
  required Future<B> Function() createBackingStore,
  required Future<ZfaJournalStorage> Function(B backingStore) openHandle,
  Future<void> Function(ZfaJournalStorage handle)? closeHandle,
}) {
  harness.group('ZfaJournalStorage conformance suite', () {
    harness.test(
      'starts at maxSequence 0 with empty readAll and readUncommitted',
      () async {
        final store = await createBackingStore();
        final storage = await openHandle(store);

        harness.expectEqual(
          await storage.maxSequence(),
          0,
          reason: 'starts at maxSequence 0 with empty readAll and readUncommitted: storage.maxSequence()',
        );
        harness.expectEmpty(await storage.readAll());
        harness.expectEmpty(await storage.readUncommitted());
      },
    );

    harness.test('appends WAL records, tracks maxSequence, marks committed, and compacts through sequenceNumber', () async {
      final store = await createBackingStore();
      final storage = await openHandle(store);

      final r1 = ZfaWalRecord.fromTrusted(
        sequence: 1,
        intentName: 'CreateOrderIntent',
        intentDigest: 'digest0001',
        wirePayload: const <String, Object?>{'orderId': 'ord1'},
        replaySafe: true,
        status: ZfaWalStatus.pending,
      );
      final r2 = ZfaWalRecord.fromTrusted(
        sequence: 2,
        intentName: 'ChargeCardIntent',
        intentDigest: 'digest0002',
        wirePayload: const <String, Object?>{'orderId': 'ord1', 'cents': '500'},
        replaySafe: false,
        status: ZfaWalStatus.pending,
      );
      final r3 = ZfaWalRecord.fromTrusted(
        sequence: 3,
        intentName: 'NotifyUserIntent',
        intentDigest: 'digest0003',
        wirePayload: const <String, Object?>{'orderId': 'ord1'},
        replaySafe: true,
        status: ZfaWalStatus.pending,
      );

      await storage.append(r1);
      await storage.append(r2);
      await storage.append(r3);

      harness.expectEqual(
        await storage.maxSequence(),
        3,
        reason: 'appends WAL records, tracks maxSequence, marks committed, and compacts through sequenceNumber: storage.maxSequence()',
      );
      harness.expectHasLength(await storage.readAll(), 3);
      // Every appended record round-trips whole: the intent name and digest
      // (the storage key), the replay-safety flag and the payload are stored
      // exactly as journaled.
      harness.expectEqual(await storage.readAll(), <ZfaWalRecord>[r1, r2, r3]);
      harness.expectEqual(await storage.readUncommitted(), <ZfaWalRecord>[
        r1,
        r2,
        r3,
      ]);

      await storage.markCommitted(
        r1.recordId,
        commitMetadata: const <String, Object?>{'committedBy': 'supervisor'},
      );

      final uncommitted = await storage.readUncommitted();
      harness.expectEqual(
        uncommitted.map((r) => r.sequence).toList(),
        const <int>[2, 3],
      );

      final all = await storage.readAll();
      // Committing r1 changes ONLY its status: every other field of every
      // record in the log is exactly what was appended.
      harness.expectEqual(all, <ZfaWalRecord>[
        r1.copyWith(status: ZfaWalStatus.committed),
        r2,
        r3,
      ]);

      // Commit r2 as well: the contract drops committed records at/below the
      // compaction sequence and retains pending ones (#626), so the records
      // compacted through 2 must be committed to assert they are dropped.
      await storage.markCommitted(r2.recordId);

      // Compact inclusive through sequence 2 -> only sequence 3 remains.
      await storage.compactThrough(2);
      final afterCompact = await storage.readAll();
      harness.expectEqual(
        afterCompact,
        <ZfaWalRecord>[r3],
        reason: 'appends WAL records, tracks maxSequence, marks committed, and compacts through sequenceNumber: afterCompact',
      );
    });

    harness.test('compactThrough drops committed <= sequenceNumber but retains pending <= sequenceNumber', () async {
      final store = await createBackingStore();
      final storage = await openHandle(store);

      ZfaWalRecord rec(int sequence) => ZfaWalRecord.fromTrusted(
        sequence: sequence,
        intentName: 'RetentionIntent$sequence',
        intentDigest: 'digest-ret$sequence',
        wirePayload: <String, Object?>{'seq': sequence},
        replaySafe: true,
        status: ZfaWalStatus.pending,
      );

      final c1 = rec(1); // committed, below the boundary
      final p1 = rec(2); // pending, AT the boundary
      final c2 = rec(3); // committed, past the boundary
      await storage.append(c1);
      await storage.append(p1);
      await storage.append(c2);
      await storage.markCommitted(c1.recordId);
      await storage.markCommitted(c2.recordId);

      // Compact through 2: c1 (committed, <= 2) must be dropped, p1 (pending,
      // at the boundary) RETAINED, and c2 (committed, > 2) retained — the
      // compaction must neither drop a pending record at/below the boundary
      // nor evict one past it. Drop-all returns [c2]; over-eviction (N+1)
      // returns [p1]; only the retain-pending contract returns [p1, c2].
      await storage.compactThrough(2);
      harness.expectEqual(
        await storage.readAll(),
        <ZfaWalRecord>[p1, c2.copyWith(status: ZfaWalStatus.committed)],
        reason:
            'compactThrough dropped a pending record at/below the boundary '
            'or evicted past it (retain-pending, no over-eviction required)',
      );
    });

    if (closeHandle != null) {
      harness.test('retains uncommitted records and maxSequence across handle close and reopen', () async {
        final store = await createBackingStore();
        final h1 = await openHandle(store);

        final rec = ZfaWalRecord.fromTrusted(
          sequence: 7,
          intentName: 'SyncInventoryIntent',
          intentDigest: 'digest0007',
          wirePayload: const <String, Object?>{'sku': 'SKU7'},
          replaySafe: true,
          status: ZfaWalStatus.pending,
        );
        await h1.append(rec);
        await closeHandle(h1);

        final h2 = await openHandle(store);
        harness.expectEqual(
          await h2.maxSequence(),
          7,
          reason: 'retains uncommitted records and maxSequence across handle close and reopen: h2.maxSequence()',
        );
        final pending = await h2.readUncommitted();
        harness.expectEqual(
          pending.single,
          rec,
          reason: 'retains uncommitted records and maxSequence across handle close and reopen: pending.single',
        );
        harness.expectEqual(
          await h2.readAll(),
          <ZfaWalRecord>[rec],
          reason: 'retains uncommitted records and maxSequence across handle close and reopen: h2.readAll()',
        );
      });
    }
  });
}
