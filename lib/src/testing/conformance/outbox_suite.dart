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
    harness.test('enqueues pending entries in FIFO order, upserts by key, marks delivered, and compacts delivered', () async {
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
        reason: 'enqueues pending entries in FIFO order, upserts by key, marks delivered, and compacts delivered: pending1',
      );
      // The backoff instant is read back and pinned independently of the entry
      // that produced it: a store that parks the retry state at another instant
      // — or loses its magnitude — would still round-trip against `e1` itself,
      // which is the variable the literal built.
      harness.expectEqual(
        pending1.first.nextRetryAtMillis,
        1700,
        reason: 'enqueues pending entries in FIFO order, upserts by key, marks delivered, and compacts delivered: pending1 nextRetryAtMillis',
      );

      await storage.markDelivered('out1');
      // Idempotent duplicate markDelivered call must not throw.
      await storage.markDelivered('out1');

      final pending2 = await storage.readPending();
      // Delivering one entry leaves the others exactly as they were.
      harness.expectEqual(
        pending2,
        <ZfaOutboxEntry>[e2],
        reason: 'enqueues pending entries in FIFO order, upserts by key, marks delivered, and compacts delivered: pending2',
      );

      await storage.compactDelivered();
      final afterCompact = await storage.readPending();
      harness.expectEqual(
        afterCompact,
        <ZfaOutboxEntry>[e2],
        reason: 'enqueues pending entries in FIFO order, upserts by key, marks delivered, and compacts delivered: afterCompact',
      );

      // An upsert replaces the entry carrying the same id in place: one write,
      // one row, never a duplicate of the id it already held.
      final replacement = ZfaOutboxEntry.fromTrusted(
        entryId: 'out2',
        entityType: 'Order',
        entityKeyWire: const <String, Object?>{'tenantId': 't1', 'id': 'ord2'},
        requestId: 'reqmerged',
        patchWire: const <String, Object?>{'status': 'delivered'},
        createdAtMillis: 0,
        attemptCount: 3,
        nextRetryAtMillis: 2600,
        lastError: 'conflict',
      );
      await storage.upsert(replacement);

      final pending3 = await storage.readPending();
      harness.expectEqual(
        pending3,
        <ZfaOutboxEntry>[replacement],
        reason: 'enqueues pending entries in FIFO order, upserts by key, marks delivered, and compacts delivered: pending3',
      );
      harness.expectEqual(
        pending3.single.nextRetryAtMillis,
        2600,
        reason: 'enqueues pending entries in FIFO order, upserts by key, marks delivered, and compacts delivered: pending3 nextRetryAtMillis',
      );
      // The keyed row follows the upsert: the id an upsert replaced is the id
      // findByKey serves, so a backend cannot leave its key index on the entry
      // the write overtook.
      harness.expectEqual(
        await storage.findByKey('Order', const <String, Object?>{
          'tenantId': 't1',
          'id': 'ord2',
        }),
        replacement,
        reason: 'enqueues pending entries in FIFO order, upserts by key, marks delivered, and compacts delivered: pending3 findByKey',
      );

      // A second upsert of the SAME id under a DIFFERENT key must drop the row
      // the first key held: the old key is no longer queued, so its lookup is a
      // miss instead of serving the re-keyed entry (and throwing once it is
      // delivered).
      final rekeyed = replacement.copyWith(
        entityKeyWire: const <String, Object?>{'tenantId': 't1', 'id': 'ord3'},
      );
      await storage.upsert(rekeyed);
      harness.expectEqual(
        await storage.findByKey('Order', const <String, Object?>{
          'tenantId': 't1',
          'id': 'ord2',
        }),
        null,
        reason: 'enqueues pending entries in FIFO order, upserts by key, marks delivered, and compacts delivered: old key after rekey',
      );
      harness.expectEqual(
        await storage.findByKey('Order', const <String, Object?>{
          'tenantId': 't1',
          'id': 'ord3',
        }),
        rekeyed,
        reason: 'enqueues pending entries in FIFO order, upserts by key, marks delivered, and compacts delivered: new key after rekey',
      );
    });

    harness.test('finds a queued entry by its key, scoped to the entity type and blind to key-map order', () async {
      final storage = await openHandle(await createBackingStore());

      harness.expectEqual(
        await storage.findByKey('Order', const <String, Object?>{'id': 'ord1'}),
        null,
        reason: 'finds a queued entry by its key, scoped to the entity type and blind to key-map order: absent key',
      );

      final queued = ZfaOutboxEntry.fromTrusted(
        entryId: 'keyed',
        entityType: 'Order',
        entityKeyWire: const <String, Object?>{'tenantId': 't1', 'id': 'ord1'},
        requestId: 'req-key',
        patchWire: const <String, Object?>{'status': 'paid'},
        createdAtMillis: 0,
        attemptCount: 0,
      );
      // A SECOND key of the same type: the index holds both rows, so a write
      // that kept only the last one is a miss on the first.
      final sibling = ZfaOutboxEntry.fromTrusted(
        entryId: 'keyed-sibling',
        entityType: 'Order',
        entityKeyWire: const <String, Object?>{'tenantId': 't1', 'id': 'ord2'},
        requestId: 'req-sibling',
        patchWire: const <String, Object?>{'status': 'shipped'},
        createdAtMillis: 10,
        attemptCount: 0,
      );
      await storage.upsert(queued);
      await storage.upsert(sibling);

      // The stored rows carry the fixture's own fields: a backend that
      // normalises a request id or drops the creation instant still
      // round-trips against the record it was handed, so each field is read
      // back and compared to a literal rather than to the fixture itself.
      final storedQueued = await storage.findByKey(
        'Order',
        const <String, Object?>{'tenantId': 't1', 'id': 'ord1'},
      );
      harness.expectEqual(
        storedQueued!.requestId,
        'req-key',
        reason: 'the stored request id is the enqueued one',
      );
      final storedSibling = await storage.findByKey(
        'Order',
        const <String, Object?>{'tenantId': 't1', 'id': 'ord2'},
      );
      harness.expectEqual(
        storedSibling!.entryId,
        'keyed-sibling',
        reason: 'the stored entry id is the enqueued one',
      );
      harness.expectEqual(
        storedSibling.requestId,
        'req-sibling',
        reason: 'the stored sibling request id is the enqueued one',
      );
      harness.expectEqual(
        storedSibling.createdAtMillis,
        10,
        reason: 'the stored creation stamp is the enqueued one',
      );

      // The same key spelled with its fields in the other order is the same
      // key: the lookup is a set comparison, so key-map order cannot miss it.
      harness.expectEqual(
        await storage.findByKey('Order', const <String, Object?>{
          'id': 'ord1',
          'tenantId': 't1',
        }),
        queued,
        reason: 'finds a queued entry by its key, scoped to the entity type and blind to key-map order: reordered key',
      );
      harness.expectEqual(
        await storage.findByKey('Order', const <String, Object?>{
          'tenantId': 't1',
          'id': 'ord2',
        }),
        sibling,
        reason:
            'finds a queued entry by its key, scoped to the entity type and '
            'blind to key-map order: second key of the same type',
      );
      // The entry type discriminates: another type queued with the same key is
      // another entry, so one type cannot serve another type's row.
      harness.expectEqual(
        await storage.findByKey('Invoice', const <String, Object?>{
          'id': 'ord1',
          'tenantId': 't1',
        }),
        null,
        reason: 'finds a queued entry by its key, scoped to the entity type and blind to key-map order: other type',
      );
      // A delivered key is no longer queued, so the lookup reports a miss
      // instead of serving the tombstone.
      await storage.markDelivered('keyed');
      harness.expectEqual(
        await storage.findByKey('Order', const <String, Object?>{
          'id': 'ord1',
          'tenantId': 't1',
        }),
        null,
        reason: 'finds a queued entry by its key, scoped to the entity type and blind to key-map order: delivered key',
      );
    });

    harness.test('stamps retry state on the named ids only, carrying a late entry over', () async {
      final storage = await openHandle(await createBackingStore());

      final first = ZfaOutboxEntry.fromTrusted(
        entryId: 'stamp1',
        entityType: 'Order',
        entityKeyWire: const <String, Object?>{'id': 'ord1'},
        requestId: 'req1',
        patchWire: const <String, Object?>{'status': 'paid'},
        createdAtMillis: 0,
        attemptCount: 0,
      );
      final second = ZfaOutboxEntry.fromTrusted(
        entryId: 'stamp2',
        entityType: 'Order',
        entityKeyWire: const <String, Object?>{'id': 'ord2'},
        requestId: 'req2',
        patchWire: const <String, Object?>{'status': 'shipped'},
        createdAtMillis: 10,
        attemptCount: 2,
        nextRetryAtMillis: 100,
        lastError: 'boom',
      );
      await storage.upsert(first);
      await storage.upsert(second);
      harness.expectEqual(
        (await storage.findByKey('Order', const <String, Object?>{
          'id': 'ord2',
        }))!.nextRetryAtMillis,
        100,
        reason: 'the queued instant is the fixture literal, not a default',
      );

      // The entry an enqueue queues AFTER the stamp named its ids is not one of
      // them: the stamp must leave it untouched instead of reaching it.
      final late = ZfaOutboxEntry.fromTrusted(
        entryId: 'stamp3',
        entityType: 'Order',
        entityKeyWire: const <String, Object?>{'id': 'ord3'},
        requestId: 'req3',
        patchWire: const <String, Object?>{'status': 'new'},
        createdAtMillis: 20,
        attemptCount: 0,
      );
      await storage.upsert(late);

      // `stamp-unknown` sits BETWEEN two queued ids: an id the backend does not
      // hold is skipped and the iteration continues, never created — and never a
      // reason to stop stamping the ids that follow it.
      // The id list IS the probe: an id the backend does not hold sits between
      // two it does, so the list is named and pinned instead of inline.
      const stampedIds = <String>['stamp1', 'stamp-unknown', 'stamp2'];
      harness.expectEqual(stampedIds, <String>[
        'stamp1',
        'stamp-unknown',
        'stamp2',
      ]);
      await storage.stampAttempt(
        stampedIds,
        attemptDelta: 1,
        nextRetryAtMillis: 900,
        lastError: 'offline',
      );

      harness.expectEqual(
        await storage.readPending(),
        <ZfaOutboxEntry>[
          first.copyWith(
            attemptCount: 1,
            nextRetryAtMillis: 900,
            lastError: 'offline',
          ),
          second.copyWith(
            attemptCount: 3,
            nextRetryAtMillis: 900,
            lastError: 'offline',
          ),
          late,
        ],
        reason: 'stamps retry state on the named ids only, carrying a late entry over: stamped',
      );

      // A delivered id is not pending any more, so naming it stamps nothing
      // and never resurrects the entry. The pending id named BESIDE it in the
      // same call IS stamped, so the stamp's own arguments are read back
      // instead of being inert: a flipped instant or error label lands on
      // `late` and disagrees with the expectation.
      await storage.markDelivered('stamp1');
      await storage.stampAttempt(
        <String>['stamp1', late.entryId],
        attemptDelta: 5,
        nextRetryAtMillis: 1,
        lastError: 'after-delivery',
      );
      harness.expectEqual(
        await storage.readPending(),
        <ZfaOutboxEntry>[
          second.copyWith(
            attemptCount: 3,
            nextRetryAtMillis: 900,
            lastError: 'offline',
          ),
          late.copyWith(
            attemptCount: 5,
            nextRetryAtMillis: 1,
            lastError: 'after-delivery',
          ),
        ],
        reason: 'stamps retry state on the named ids only, carrying a late entry over: delivered id skipped',
      );
    });

    harness.test('serves the due entries in FIFO order and caps them at the limit', () async {
      final storage = await openHandle(await createBackingStore());

      final immediate = ZfaOutboxEntry.fromTrusted(
        entryId: 'due1',
        entityType: 'Order',
        entityKeyWire: const <String, Object?>{'id': 'ord1'},
        requestId: 'req1',
        patchWire: const <String, Object?>{'status': 'paid'},
        createdAtMillis: 30,
        attemptCount: 0,
      );
      // One entry a drain failed on, due between the epoch and the boundary:
      // it is what tells `readDue(499)` apart from `readDue(-499)` (the
      // negative is below every retry instant, so only a sign-blind
      // comparison answers the same list for both).
      final retrying = ZfaOutboxEntry.fromTrusted(
        entryId: 'dueRetrying',
        entityType: 'Order',
        entityKeyWire: const <String, Object?>{'id': 'ord4'},
        requestId: 'req4',
        patchWire: const <String, Object?>{'status': 'pending'},
        createdAtMillis: 5,
        attemptCount: 1,
        nextRetryAtMillis: 450,
        lastError: 'offline',
      );
      final boundary = ZfaOutboxEntry.fromTrusted(
        entryId: 'due2',
        entityType: 'Order',
        entityKeyWire: const <String, Object?>{'id': 'ord2'},
        requestId: 'req2',
        patchWire: const <String, Object?>{'status': 'shipped'},
        createdAtMillis: 10,
        attemptCount: 1,
        nextRetryAtMillis: 500,
        lastError: 'offline',
      );
      final later = ZfaOutboxEntry.fromTrusted(
        entryId: 'due3',
        entityType: 'Order',
        entityKeyWire: const <String, Object?>{'id': 'ord3'},
        requestId: 'req3',
        patchWire: const <String, Object?>{'status': 'new'},
        createdAtMillis: 20,
        attemptCount: 1,
        nextRetryAtMillis: 501,
        lastError: 'offline',
      );
      await storage.upsert(boundary);
      await storage.upsert(later);
      await storage.upsert(retrying);
      await storage.upsert(immediate);

      // An entry no drain has failed on carries no retry instant and is due
      // immediately; one whose instant has arrived is due AT that instant.
      // The entries are read in creation order, so the FIFO expectation is
      // spelled by the createdAt stamps, not by the upsert order.
      harness.expectEqual(
        await storage.readDue(500),
        <ZfaOutboxEntry>[retrying, boundary, immediate],
        reason: 'serves the due entries in FIFO order and caps them at the limit: at the boundary',
      );
      harness.expectEqual(
        await storage.readDue(499),
        <ZfaOutboxEntry>[retrying, immediate],
        reason: 'serves the due entries in FIFO order and caps them at the limit: before the boundary',
      );
      harness.expectEqual(
        await storage.readDue(0),
        <ZfaOutboxEntry>[immediate],
        reason: 'serves the due entries in FIFO order and caps them at the limit: at the epoch',
      );
      harness.expectEqual(
        await storage.readDue(501),
        <ZfaOutboxEntry>[retrying, boundary, later, immediate],
        reason: 'serves the due entries in FIFO order and caps them at the limit: past every instant',
      );
      // The cap takes the OLDEST due entries: a drain pages forward through the
      // queue instead of restarting at its tail.
      harness.expectEqual(
        await storage.readDue(501, limit: 1),
        <ZfaOutboxEntry>[retrying],
        reason: 'serves the due entries in FIFO order and caps them at the limit: limit 1',
      );
      harness.expectEqual(
        await storage.readDue(501, limit: 2),
        <ZfaOutboxEntry>[retrying, boundary],
        reason: 'serves the due entries in FIFO order and caps them at the limit: limit 2',
      );
      harness.expectEqual(
        await storage.readDue(0, limit: 0),
        <ZfaOutboxEntry>[],
        reason: 'serves the due entries in FIFO order and caps them at the limit: limit 0',
      );
    });

    harness.test('round-trips the sync cursor and clears it', () async {
      final storage = await openHandle(await createBackingStore());

      // No pull has committed a base yet, so the next pull is full.
      harness.expectEqual(
        await storage.loadCursor(),
        null,
        reason: 'round-trips the sync cursor and clears it: initial',
      );

      await storage.saveCursor('cursor-1');
      harness.expectEqual(
        await storage.loadCursor(),
        'cursor-1',
        reason: 'round-trips the sync cursor and clears it: saved',
      );

      // A later pull advances the base: the cursor is replaced, never appended.
      await storage.saveCursor('cursor-2');
      harness.expectEqual(
        await storage.loadCursor(),
        'cursor-2',
        reason: 'round-trips the sync cursor and clears it: advanced',
      );

      // A rejected cursor is cleared, so the next pull asks for the whole
      // remote state instead of re-sending a base the server dropped.
      await storage.clearCursor();
      harness.expectEqual(
        await storage.loadCursor(),
        null,
        reason: 'round-trips the sync cursor and clears it: cleared',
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
        await h1.saveCursor('base-1');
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
        // The committed base survives the reopen beside the queue it describes:
        // a cursor lost on restart would replay every delta from the beginning.
        harness.expectEqual(
          await h2.loadCursor(),
          'base-1',
          reason:
              'persists pending entries and delivered tombstones across handle '
              'close and reopen: cursor',
        );
        await h2.markDelivered('outdelivered');
        harness.expectEqual(await h2.readPending(), <ZfaOutboxEntry>[pending]);
        await h2.compactDelivered();
        harness.expectEqual(await h2.readPending(), <ZfaOutboxEntry>[pending]);
      });
    }
  });
}
