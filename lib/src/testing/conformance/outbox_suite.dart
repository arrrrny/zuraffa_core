import 'package:zuraffa_core/durable.dart';

import 'harness.dart';

/// Shared contract conformance suite for any [ZfaOutboxStorage] implementation
/// (`InMemoryOutboxStorage`, `JsonlDurableStorage`, `SqliteDurableStorage`,
/// etc.).
void runOutboxStorageConformanceSuite<B>({
  required ZfaConformanceHarness harness,
  required Future<B> Function() createBackingStore,
  required Future<ZfaOutboxStorage> Function(B backingStore) openHandle,
  Future<void> Function(ZfaOutboxStorage handle)? closeHandle,
}) {
  harness.group('ZfaOutboxStorage conformance suite', () {
    harness.test('enqueues pending entries in FIFO order, marks delivered, replaces pending, and compacts delivered', () async {
      final store = await createBackingStore();
      final storage = await openHandle(store);

      harness.expectEmpty(await storage.readPending());

      // The first entry carries the retry state a failed drain stamps
      // (`attemptCount`, `nextRetryAtMillis`, `lastError`), the second none, so
      // a backend that drops, defaults or reorders those fields fails here
      // instead of silently losing a backoff across a restart.
      final e1 = ZfaOutboxEntry.fromTrusted(
        entryId: 'out1',
        entityType: 'Order',
        entityKeyWire: const <String, Object?>{'id': 'ord1'},
        requestId: 'req1',
        patchWire: const <String, Object?>{'status': 'paid'},
        createdAtMillis: 0,
        attemptCount: 2,
        nextRetryAtMillis: 1700,
        lastError: 'offline',
      );
      final e2 = ZfaOutboxEntry.fromTrusted(
        entryId: 'out2',
        entityType: 'Order',
        entityKeyWire: const <String, Object?>{'tenantId': 't1', 'id': 'ord2'},
        requestId: 'req2',
        patchWire: const <String, Object?>{'status': 'shipped'},
        createdAtMillis: 0,
        attemptCount: 0,
      );

      await storage.enqueue(e1);
      await storage.enqueue(e2);

      final pending1 = await storage.readPending();
      // Every enqueued entry round-trips whole and in FIFO order: entity
      // type, key, request id, patch, creation time and the retry state a
      // failed drain stamps are stored exactly as enqueued.
      harness.expectEqual(
        pending1,
        <ZfaOutboxEntry>[e1, e2],
        reason: 'enqueues pending entries in FIFO order, marks delivered, replaces pending, and compacts delivered: pending1',
      );
      // The backoff instant is read back and pinned independently of the entry
      // that produced it: a store that parks the retry state at another instant
      // — or loses its magnitude — would still round-trip against `e1` itself,
      // which is the variable the literal built.
      harness.expectEqual(
        pending1.first.nextRetryAtMillis,
        1700,
        reason: 'enqueues pending entries in FIFO order, marks delivered, replaces pending, and compacts delivered: pending1 nextRetryAtMillis',
      );

      await storage.markDelivered('out1');
      // Idempotent duplicate markDelivered call must not throw.
      await storage.markDelivered('out1');

      final pending2 = await storage.readPending();
      // Delivering one entry leaves the others exactly as they were.
      harness.expectEqual(
        pending2,
        <ZfaOutboxEntry>[e2],
        reason: 'enqueues pending entries in FIFO order, marks delivered, replaces pending, and compacts delivered: pending2',
      );

      await storage.compactDelivered();
      final afterCompact = await storage.readPending();
      harness.expectEqual(
        afterCompact,
        <ZfaOutboxEntry>[e2],
        reason: 'enqueues pending entries in FIFO order, marks delivered, replaces pending, and compacts delivered: afterCompact',
      );

      final replacement = ZfaOutboxEntry.fromTrusted(
        entryId: 'outmerged',
        entityType: 'Order',
        entityKeyWire: const <String, Object?>{'id': 'ord2'},
        requestId: 'reqmerged',
        patchWire: const <String, Object?>{'status': 'delivered'},
        createdAtMillis: 0,
        attemptCount: 3,
        nextRetryAtMillis: 2600,
        lastError: 'conflict',
      );
      await storage.replacePending(<ZfaOutboxEntry>[replacement]);

      final pending3 = await storage.readPending();
      harness.expectEqual(
        pending3,
        <ZfaOutboxEntry>[replacement],
        reason: 'enqueues pending entries in FIFO order, marks delivered, replaces pending, and compacts delivered: pending3',
      );
      harness.expectEqual(
        pending3.single.nextRetryAtMillis,
        2600,
        reason: 'enqueues pending entries in FIFO order, marks delivered, replaces pending, and compacts delivered: pending3 nextRetryAtMillis',
      );
    });

    if (closeHandle != null) {
      harness.test('persists pending entries and delivered tombstones across handle close and reopen', () async {
        final store = await createBackingStore();
        final h1 = await openHandle(store);

        final delivered = ZfaOutboxEntry.fromTrusted(
          entryId: 'outdelivered',
          entityType: 'Order',
          entityKeyWire: const <String, Object?>{'id': 'ord10'},
          requestId: 'req10',
          patchWire: const <String, Object?>{'step': '1'},
          createdAtMillis: 0,
          attemptCount: 0,
        );
        await h1.enqueue(delivered);
        final pending = ZfaOutboxEntry.fromTrusted(
          entryId: 'outpending',
          entityType: 'Order',
          entityKeyWire: const <String, Object?>{'id': 'ord11'},
          requestId: 'req11',
          patchWire: const <String, Object?>{'step': '2'},
          createdAtMillis: 0,
          attemptCount: 4,
          nextRetryAtMillis: 5100,
          lastError: 'timeout',
        );
        await h1.enqueue(pending);
        // Both entries are pending, in FIFO order, with their creation
        // times stored verbatim, before anything is delivered.
        final beforeDelivery = await h1.readPending();
        harness.expectEqual(
          beforeDelivery,
          <ZfaOutboxEntry>[delivered, pending],
          reason: 'persists pending entries and delivered tombstones across handle close and reopen: beforeDelivery',
        );
        await h1.markDelivered('outdelivered');
        await closeHandle(h1);

        final h2 = await openHandle(store);
        final reopened = await h2.readPending();
        // The pending entry survives the reopen whole, and the delivered
        // tombstone survives with it: re-marking the delivered id is a
        // no-op, and a compaction on the reopened handle drops nothing
        // that is still pending.
        harness.expectEqual(
          reopened,
          <ZfaOutboxEntry>[pending],
          reason: 'persists pending entries and delivered tombstones across handle close and reopen: reopened',
        );
        // The backoff instant survives the reopen, pinned on its own: a store
        // that re-materialized the row at another instant fails here.
        harness.expectEqual(
          reopened.single.nextRetryAtMillis,
          5100,
          reason: 'persists pending entries and delivered tombstones across handle close and reopen: reopened nextRetryAtMillis',
        );
        await h2.markDelivered('outdelivered');
        harness.expectEqual(await h2.readPending(), <ZfaOutboxEntry>[pending]);
        await h2.compactDelivered();
        harness.expectEqual(await h2.readPending(), <ZfaOutboxEntry>[pending]);
      });
    }
  });
}
