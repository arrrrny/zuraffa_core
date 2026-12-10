import 'package:zuraffa_core/durable.dart';

import '../harness.dart';

/// Registers the idempotency suite's lease-ACQUISITION tests: a fresh
/// acquisition on an unknown request id, a safe takeover blocked until the
/// exact expiry instant, and an unsafe in-flight record fenced for good.
///
/// Registration only — the assertions live in the tests, so the same callbacks
/// serve any runner. Split from [runIdempotencyStorageConformanceSuite] so this
/// phase's mutant mass stays inside a mutation shard's ideal slice.
void registerIdempotencyLeaseAcquisitionTests<B>({
  required ZfaConformanceHarness harness,
  required Future<B> Function() createBackingStore,
  required Future<ZfaIdempotencyStorage> Function(B backingStore) openHandle,
}) {
  harness.test(
    'returns null for unknown requestId and acquires fresh inFlight lease',
    () async {
      final store = await createBackingStore();
      final storage = await openHandle(store);

      harness.expectNull(await storage.load('reqmissing'));

      // A fresh lease on a request id the store has never seen.
      final record = ZfaIdempotencyRecord.fromTrusted(
        requestId: 'req1',
        ownerId: 'worker1',
        leaseExpiresAtMillis: 10000,
        status: ZfaIdempotencyStatus.inFlight,
        replayPolicy: ZfaReplayPolicy.safe,
        partialOutput: const <String, Object?>{'step': 1},
      );
      harness.expectTrue(await storage.tryAcquire(record, nowMillis: 0));

      // The whole record round-trips exactly as acquired: id, owner,
      // lease expiry, status, replay policy and the partial output.
      harness.expectEqual(
        await storage.load('req1'),
        record,
        reason: 'returns null for unknown requestId and acquires fresh inFlight lease: loaded',
      );

      // The lease is stored as the LIVE boundary, not merely as data: while
      // it runs, a takeover is refused, and it is refused on the lease the
      // suite acquired — one millisecond before 10000 — so a store that
      // parked the expiry anywhere else lets this takeover through.
      final challenger = record.copyWith(ownerId: 'worker2');
      harness.expectFalse(
        await storage.tryAcquire(challenger, nowMillis: 9999),
      );
      harness.expectTrue(
        await storage.tryAcquire(challenger, nowMillis: 10000),
      );
    },
  );

  harness.test('blocks safe takeover before lease expiry and allows takeover at exact expiry boundary', () async {
    final store = await createBackingStore();
    final storage = await openHandle(store);

    // An incumbent whose lease expired at the epoch: the acquisition
    // below takes it over only if `nowMillis` is later than 0, which is
    // what makes the instant the suite passes an observed input.
    harness.expectTrue(
      await storage.tryAcquire(
        ZfaIdempotencyRecord.fromTrusted(
          requestId: 'reqsafe',
          ownerId: 'worker0',
          leaseExpiresAtMillis: 0,
          status: ZfaIdempotencyStatus.inFlight,
          replayPolicy: ZfaReplayPolicy.safe,
        ),
        nowMillis: 0,
      ),
    );

    harness.expectTrue(
      await storage.tryAcquire(
        ZfaIdempotencyRecord.fromTrusted(
          requestId: 'reqsafe',
          ownerId: 'worker1',
          leaseExpiresAtMillis: 5000,
          status: ZfaIdempotencyStatus.inFlight,
          replayPolicy: ZfaReplayPolicy.safe,
        ),
        nowMillis: 1000,
      ),
    );

    final incumbent = ZfaIdempotencyRecord.fromTrusted(
      requestId: 'reqsafe',
      ownerId: 'worker1',
      leaseExpiresAtMillis: 5000,
      status: ZfaIdempotencyStatus.inFlight,
      replayPolicy: ZfaReplayPolicy.safe,
    );

    // 1ms prior to the lease that was acquired: blocked, and the refusal
    // writes nothing. The instant is derived from the acquired lease, so
    // the probe carries no mutable literal of its own; what it observes is
    // the refusal itself, at whatever instant is one before the lease.
    final earlyCandidate = ZfaIdempotencyRecord.fromTrusted(
      requestId: 'reqsafe',
      ownerId: 'worker2',
      leaseExpiresAtMillis: 9000,
      status: ZfaIdempotencyStatus.inFlight,
      replayPolicy: ZfaReplayPolicy.safe,
    );
    harness.expectFalse(
      await storage.tryAcquire(
        earlyCandidate,
        nowMillis: incumbent.leaseExpiresAtMillis - 1,
      ),
    );
    // A refused acquisition leaves the incumbent exactly as acquired.
    harness.expectEqual(await storage.load('reqsafe'), incumbent);

    // Exact expiry timestamp (nowMillis == leaseExpiresAtMillis): takeover
    // succeeds.
    harness.expectTrue(
      await storage.tryAcquire(earlyCandidate, nowMillis: 5000),
    );

    // The takeover stores the challenger's WHOLE record — owner, lease,
    // status and policy — not a merge with the record it displaced.
    harness.expectEqual(
      await storage.load('reqsafe'),
      earlyCandidate,
      reason: 'blocks safe takeover before lease expiry and allows takeover at exact expiry boundary: loaded',
    );

    // ... and the challenger's lease is now THE live boundary, at an
    // absolute instant that lies past the incumbent's 5000 and before the
    // challenger's 9000: the correct store refuses a second takeover here,
    // and one that had kept the old boundary — or parked the challenger's
    // lease anywhere below 8000 — would grant it.
    final secondChallenger = earlyCandidate.copyWith(ownerId: 'worker3');
    harness.expectFalse(
      await storage.tryAcquire(secondChallenger, nowMillis: 8000),
    );
    harness.expectEqual(await storage.load('reqsafe'), earlyCandidate);
    harness.expectTrue(
      await storage.tryAcquire(
        secondChallenger,
        nowMillis: earlyCandidate.leaseExpiresAtMillis,
      ),
    );
  });

  harness.test('keeps an unsafe inFlight record fenced permanently, even after its lease expires', () async {
    final store = await createBackingStore();
    final storage = await openHandle(store);

    // A safe incumbent whose lease expired at the epoch holds the request
    // id first: the crashed worker's acquire below succeeds only because
    // its instant (1000) is at or past that expiry, which is what makes the
    // instant an observed input rather than a don't-care.
    harness.expectTrue(
      await storage.tryAcquire(
        ZfaIdempotencyRecord.fromTrusted(
          requestId: 'requnsafe',
          ownerId: 'worker0',
          leaseExpiresAtMillis: 0,
          status: ZfaIdempotencyStatus.inFlight,
          replayPolicy: ZfaReplayPolicy.safe,
        ),
        nowMillis: 0,
      ),
    );

    final crashed = ZfaIdempotencyRecord.fromTrusted(
      requestId: 'requnsafe',
      ownerId: 'workercrashed',
      leaseExpiresAtMillis: 2000,
      status: ZfaIdempotencyStatus.inFlight,
      replayPolicy: ZfaReplayPolicy.unsafe,
      partialOutput: const <String, Object?>{'intent': 'pi_123'},
    );
    harness.expectTrue(await storage.tryAcquire(crashed, nowMillis: 1000));
    // The acquired record reads back whole, spelled out independently: an
    // unsafe record's lease never gates a takeover (the policy refuses
    // first), so this read is the one contract-visible place the lease it
    // was acquired with can be observed at all.
    harness.expectEqual(
      await storage.load('requnsafe'),
      ZfaIdempotencyRecord.fromTrusted(
        requestId: 'requnsafe',
        ownerId: 'workercrashed',
        leaseExpiresAtMillis: 2000,
        status: ZfaIdempotencyStatus.inFlight,
        replayPolicy: ZfaReplayPolicy.unsafe,
        partialOutput: const <String, Object?>{'intent': 'pi_123'},
      ),
      reason: 'keeps an unsafe inFlight record fenced permanently, even after its lease expires: acquired',
    );

    // Even far past lease expiry, unsafe inFlight must never be
    // re-acquired.
    harness.expectFalse(
      await storage.tryAcquire(
        ZfaIdempotencyRecord.fromTrusted(
          requestId: 'requnsafe',
          ownerId: 'workerrecovery',
          leaseExpiresAtMillis: crashed.leaseExpiresAtMillis,
          status: ZfaIdempotencyStatus.inFlight,
          replayPolicy: ZfaReplayPolicy.unsafe,
        ),
        nowMillis: 500000,
      ),
    );
    // The fence is not just a `false`: the crashed worker's record — and
    // the partial output an operator needs to reconcile by hand — is
    // exactly as it was left.
    harness.expectEqual(
      await storage.load('requnsafe'),
      crashed,
      reason: 'keeps an unsafe inFlight record fenced permanently, even after its lease expires: storage.load()',
    );

    // The stored lease is real state even under the fence: the crashed
    // worker's own renewal moves it, and the moved value reads back as the
    // ABSOLUTE 9000 — spelled out, not derived from `crashed`, so the
    // lease the record was acquired with is pinned independently of what
    // renewal overwrote it with. An unsafe record's lease never gates a
    // takeover (the policy refuses first), so reading it back is the only
    // contract-visible way to observe that it was stored at all.
    harness.expectTrue(
      await storage.renew(
        requestId: 'requnsafe',
        ownerId: crashed.ownerId,
        newLeaseExpiresAtMillis: 9000,
      ),
    );
    final renewedCrashed = await storage.load('requnsafe');
    harness.expectEqual(
      renewedCrashed,
      ZfaIdempotencyRecord.fromTrusted(
        requestId: 'requnsafe',
        ownerId: 'workercrashed',
        leaseExpiresAtMillis: 9000,
        status: ZfaIdempotencyStatus.inFlight,
        replayPolicy: ZfaReplayPolicy.unsafe,
        partialOutput: const <String, Object?>{'intent': 'pi_123'},
      ),
      reason: 'keeps an unsafe inFlight record fenced permanently, even after its lease expires: renewed',
    );
    // The fence survives the renewal unchanged: still refused at an
    // instant that would be past the ORIGINAL 2000 expiry and before the
    // renewed one — the refusal is the policy's, at any instant.
    harness.expectFalse(
      await storage.tryAcquire(
        renewedCrashed!.copyWith(ownerId: 'workerrecovery'),
        nowMillis: 8000,
      ),
    );
  });
}
