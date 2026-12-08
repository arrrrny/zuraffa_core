import 'package:zuraffa_core/durable.dart';

import '../harness.dart';

/// Registers the idempotency suite's COMMITTED-state tests: compaction that
/// drops exactly the committed records older than a cutoff, and the durability
/// of committed outputs and unsafe crash fences across a handle close/reopen.
///
/// Registration only — the assertions live in the tests, so the same callbacks
/// serve any runner. Split from [runIdempotencyStorageConformanceSuite] so this
/// phase's mutant mass stays inside a mutation shard's ideal slice.
void registerIdempotencyCommittedRecordTests<B>({
  required ZfaConformanceHarness harness,
  required Future<B> Function() createBackingStore,
  required Future<ZfaIdempotencyStorage> Function(B backingStore) openHandle,
  Future<void> Function(ZfaIdempotencyStorage handle)? closeHandle,
}) {
  harness.test('compactExpired evicts committed records strictly older than beforeMillis while preserving boundary and inFlight records', () async {
    final store = await createBackingStore();
    final storage = await openHandle(store);

    final oldRecord = ZfaIdempotencyRecord.fromTrusted(
      requestId: 'oldcommitted',
      ownerId: 'w1',
      leaseExpiresAtMillis: 5000,
      status: ZfaIdempotencyStatus.committed,
      replayPolicy: ZfaReplayPolicy.unsafe,
      wireOutput: const <String, Object?>{
        'ok': true,
        'value': <String, Object?>{},
      },
      completedAtMillis: 1000,
    );
    await storage.commit(oldRecord);
    final boundaryRecord = ZfaIdempotencyRecord.fromTrusted(
      requestId: 'boundarycommitted',
      ownerId: 'w1',
      leaseExpiresAtMillis: 5000,
      status: ZfaIdempotencyStatus.committed,
      replayPolicy: ZfaReplayPolicy.unsafe,
      wireOutput: const <String, Object?>{
        'ok': true,
        'value': <String, Object?>{},
      },
      completedAtMillis: 2000,
    );
    await storage.commit(boundaryRecord);
    // A fresh lease on the boundary id, offered only AFTER the cutoff that
    // must have evicted the seal: a committed record refuses every
    // acquire, so a grant proves the eviction really happened.
    final freshAfterEviction = ZfaIdempotencyRecord.fromTrusted(
      requestId: 'boundarycommitted',
      ownerId: 'w2',
      leaseExpiresAtMillis: 9999,
      status: ZfaIdempotencyStatus.inFlight,
      replayPolicy: ZfaReplayPolicy.safe,
    );
    await storage.tryAcquire(
      ZfaIdempotencyRecord.fromTrusted(
        requestId: 'activeinflight',
        ownerId: 'w0',
        leaseExpiresAtMillis: 0,
        status: ZfaIdempotencyStatus.inFlight,
        replayPolicy: ZfaReplayPolicy.safe,
      ),
      nowMillis: 0,
    );
    harness.expectTrue(
      await storage.tryAcquire(
        ZfaIdempotencyRecord.fromTrusted(
          requestId: 'activeinflight',
          ownerId: 'w1',
          leaseExpiresAtMillis: 500,
          status: ZfaIdempotencyStatus.inFlight,
          replayPolicy: ZfaReplayPolicy.unsafe,
        ),
        nowMillis: 100,
      ),
    );

    // Compaction is judged against each record's OWN completion time. Every
    // assertion below is ONE statement over a combined observable, so no
    // clause has a twin elsewhere that could carry a deleted assertion:
    //
    //   cutoff 1000 -> 0 evicted and the oldest record (completed AT it)
    //                  is still there.
    //   cutoff 1001 -> exactly 1 evicted: the oldest is gone AND the later
    //                  record is intact — which record went is pinned.
    //   cutoff 2000 -> 0 evicted and the survivor (completed AT it) still
    //                  there.
    //   cutoff 2001 -> exactly 1 evicted, and that record is gone.
    //
    // A backend that evicts nothing, evicts the wrong record, evicts a
    // record completed AT the cutoff, or miscounts fails exactly one of
    // these; none restates another.
    const reason =
        'compactExpired evicts committed records strictly older than beforeMillis while preserving boundary and inFlight records';

    harness.expectEqual(
      [
        await storage.compactExpired(beforeMillis: 1000),
        await storage.load('oldcommitted') == oldRecord,
      ],
      [0, true],
      reason:
          '$reason: nothing is strictly older than the oldest completion, '
          'so the record completed AT the cutoff is still there',
    );

    harness.expectEqual(
      [
        await storage.compactExpired(beforeMillis: 1001),
        await storage.load('oldcommitted'),
        await storage.load('boundarycommitted') == boundaryRecord,
      ],
      [1, null, true],
      reason:
          '$reason: exactly the record completed at the earlier stamp is '
          'older than the cutoff just past it — it is gone and the later record is intact',
    );

    harness.expectEqual(
      [
        await storage.compactExpired(beforeMillis: 2000),
        await storage.load('boundarycommitted') == boundaryRecord,
      ],
      [0, true],
      reason:
          '$reason: the survivor completed AT this cutoff, so it is not '
          'older and is still there afterwards',
    );

    harness.expectEqual(
      [
        await storage.compactExpired(beforeMillis: 2001),
        await storage.load('boundarycommitted'),
        // An evicted seal no longer fences: the same id acquires fresh.
        await storage.tryAcquire(freshAfterEviction, nowMillis: 9000),
      ],
      [1, null, true],
      reason:
          '$reason: exactly the last committed record is older than the '
          'cutoff just past its stamp — it is gone, so its id no longer refuses a fresh acquire',
    );

    // The in-flight lease was never eviction material at any cutoff, and is
    // proven intact by an operation only its live owner can perform: a
    // renewal that a backend which dropped or damaged the lease refuses,
    // whose effect is read back on the lease itself.
    harness.expectEqual(
      [
        await storage.load('activeinflight'),
        await storage.renew(
          requestId: 'activeinflight',
          ownerId: 'w1',
          newLeaseExpiresAtMillis: 600,
        ),
        (await storage.load('activeinflight'))!.leaseExpiresAtMillis,
      ],
      [
        ZfaIdempotencyRecord.fromTrusted(
          requestId: 'activeinflight',
          ownerId: 'w1',
          leaseExpiresAtMillis: 500,
          status: ZfaIdempotencyStatus.inFlight,
          replayPolicy: ZfaReplayPolicy.unsafe,
        ),
        true,
        600,
      ],
      reason:
          '$reason: the in flight lease survives every cutoff and its '
          'owner can still renew it',
    );
  });

  if (closeHandle != null) {
    harness.test('persists committed outputs and unsafe crash fences across handle close and reopen', () async {
      final store = await createBackingStore();
      final h1 = await openHandle(store);

      final committed = ZfaIdempotencyRecord.fromTrusted(
        requestId: 'reopencommitted',
        ownerId: 'w1',
        leaseExpiresAtMillis: 5000,
        status: ZfaIdempotencyStatus.committed,
        replayPolicy: ZfaReplayPolicy.unsafe,
        wireOutput: const <String, Object?>{
          'ok': true,
          'value': <String, Object?>{'receipt': 'r1'},
        },
        completedAtMillis: 3000,
      );
      await h1.commit(committed);
      // The first handle wrote real state: read it back whole before the
      // close, so the reopen below is proven to preserve rather than to
      // invent it.
      harness.expectEqual(
        await h1.load('reopencommitted'),
        committed,
        reason: 'persists committed outputs and unsafe crash fences across handle close and reopen: h1 committed before close',
      );
      final fenced = ZfaIdempotencyRecord.fromTrusted(
        requestId: 'reopenfenced',
        ownerId: 'w1',
        leaseExpiresAtMillis: 2000,
        status: ZfaIdempotencyStatus.inFlight,
        replayPolicy: ZfaReplayPolicy.unsafe,
        partialOutput: const <String, Object?>{'intent': 'pi_1'},
      );
      harness.expectTrue(
        await h1.tryAcquire(
          ZfaIdempotencyRecord.fromTrusted(
            requestId: 'reopenfenced',
            ownerId: 'w0',
            leaseExpiresAtMillis: 0,
            status: ZfaIdempotencyStatus.inFlight,
            replayPolicy: ZfaReplayPolicy.safe,
          ),
          nowMillis: 0,
        ),
      );
      harness.expectTrue(await h1.tryAcquire(fenced, nowMillis: 1000));
      // The takeover installed the UNSAFE fence rather than leaving the
      // earlier safe lease in place: at an instant where that safe lease
      // (expiry 0) would have granted a takeover, the fence refuses one.
      // Only a read taken BEFORE the close can observe this — the fence's
      // survival across the reopen is asserted separately below.
      harness.expectEqual(
        [
          await h1.load('reopenfenced') == fenced,
          await h1.tryAcquire(
            ZfaIdempotencyRecord.fromTrusted(
              requestId: 'reopenfenced',
              ownerId: 'w9',
              leaseExpiresAtMillis: 9999,
              status: ZfaIdempotencyStatus.inFlight,
              replayPolicy: ZfaReplayPolicy.safe,
            ),
            nowMillis: 1,
          ),
        ],
        [true, false],
        reason: 'persists committed outputs and unsafe crash fences across handle close and reopen: h1 fenced before close',
      );
      await closeHandle(h1);

      final h2 = await openHandle(store);
      // The reopened handle hands back exactly what was committed, spelled
      // independently: completion time and lease are pinned against
      // absolute values, so a store that lost or altered either across the
      // serialization boundary — and a sign flip in the literals that
      // built the record — cannot hide behind a self-referential check.
      harness.expectEqual(
        await h2.load('reopencommitted'),
        ZfaIdempotencyRecord.fromTrusted(
          requestId: 'reopencommitted',
          ownerId: 'w1',
          leaseExpiresAtMillis: 5000,
          status: ZfaIdempotencyStatus.committed,
          replayPolicy: ZfaReplayPolicy.unsafe,
          wireOutput: const <String, Object?>{
            'ok': true,
            'value': <String, Object?>{'receipt': 'r1'},
          },
          completedAtMillis: 3000,
        ),
        reason: 'persists committed outputs and unsafe crash fences across handle close and reopen: loaded',
      );
      // An unsafe in-flight record stays fenced across the reopen: the
      // crash fence is durable state, not process memory — and the lease
      // it was fenced with reads back as the absolute 2000 it was given.
      harness.expectEqual(
        await h2.load('reopenfenced'),
        ZfaIdempotencyRecord.fromTrusted(
          requestId: 'reopenfenced',
          ownerId: 'w1',
          leaseExpiresAtMillis: 2000,
          status: ZfaIdempotencyStatus.inFlight,
          replayPolicy: ZfaReplayPolicy.unsafe,
          partialOutput: const <String, Object?>{'intent': 'pi_1'},
        ),
        reason: 'persists committed outputs and unsafe crash fences across handle close and reopen: h2.load()',
      );
      harness.expectFalse(
        await h2.tryAcquire(
          ZfaIdempotencyRecord.fromTrusted(
            requestId: 'reopenfenced',
            ownerId: 'w2',
            leaseExpiresAtMillis: fenced.leaseExpiresAtMillis,
            status: ZfaIdempotencyStatus.inFlight,
            replayPolicy: ZfaReplayPolicy.unsafe,
          ),
          nowMillis: 500000,
        ),
      );
    });
  }
}
