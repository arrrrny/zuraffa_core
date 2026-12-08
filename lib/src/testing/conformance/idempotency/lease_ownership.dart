import 'package:zuraffa_core/durable.dart';

import '../harness.dart';

/// Registers the idempotency suite's lease-OWNERSHIP tests: renewal that only
/// the active owner may perform, and release that removes an in-flight record
/// for its matching owner while leaving committed records alone.
///
/// Registration only — the assertions live in the tests, so the same callbacks
/// serve any runner. Split from [runIdempotencyStorageConformanceSuite] so this
/// phase's mutant mass stays inside a mutation shard's ideal slice.
void registerIdempotencyLeaseOwnershipTests<B>({
  required ZfaConformanceHarness harness,
  required Future<B> Function() createBackingStore,
  required Future<ZfaIdempotencyStorage> Function(B backingStore) openHandle,
}) {
  harness.test('renews the lease only for the active owner and refuses a second acquire after commit', () async {
    final store = await createBackingStore();
    final storage = await openHandle(store);

    final incumbent = ZfaIdempotencyRecord.fromTrusted(
      requestId: 'reqrenew',
      ownerId: 'workera',
      leaseExpiresAtMillis: 5000,
      status: ZfaIdempotencyStatus.inFlight,
      replayPolicy: ZfaReplayPolicy.safe,
    );
    harness.expectTrue(await storage.tryAcquire(incumbent, nowMillis: 0));
    harness.expectEqual(await storage.load('reqrenew'), incumbent);

    // The acquired lease is the live boundary at its ABSOLUTE magnitude: a
    // takeover offered at -1 is refused, because 5000 is still in the
    // future there. A sign-flipped lease (-5000) would already have
    // expired at -1 and would let the takeover through.
    harness.expectFalse(
      await storage.tryAcquire(
        incumbent.copyWith(ownerId: 'workerz'),
        nowMillis: -1,
      ),
    );
    harness.expectEqual(await storage.load('reqrenew'), incumbent);

    // The same renewal is offered by a non-owner and then by the owner:
    // refused for the first, accepted for the second.
    const renewedExpiry = 12000;
    harness.expectFalse(
      await storage.renew(
        requestId: 'reqrenew',
        ownerId: 'workerb',
        newLeaseExpiresAtMillis: renewedExpiry,
      ),
    );
    // A refused renewal leaves the record exactly as acquired.
    harness.expectEqual(await storage.load('reqrenew'), incumbent);

    // Owning worker can renew.
    harness.expectTrue(
      await storage.renew(
        requestId: 'reqrenew',
        ownerId: 'workera',
        newLeaseExpiresAtMillis: renewedExpiry,
      ),
    );
    // Renewal moves ONLY the expiry; owner, status and policy survive.
    final renewed = incumbent.copyWith(leaseExpiresAtMillis: renewedExpiry);
    harness.expectEqual(await storage.load('reqrenew'), renewed);

    // The renewal moved the lease PAST its original expiry, and the renewed
    // lease is itself the takeover boundary: while the record is in flight,
    // a takeover is refused at the ORIGINAL expiry and one millisecond
    // before the renewed one, and succeeds exactly at the renewed one.
    final challenger = renewed.copyWith(ownerId: 'workerd');
    harness.expectFalse(await storage.tryAcquire(challenger, nowMillis: 5000));
    harness.expectFalse(
      await storage.tryAcquire(challenger, nowMillis: renewedExpiry - 1),
    );
    // The refused takeovers wrote nothing.
    harness.expectEqual(await storage.load('reqrenew'), renewed);
    harness.expectTrue(await storage.tryAcquire(challenger, nowMillis: 12000));
    harness.expectEqual(await storage.load('reqrenew'), challenger);

    // The owner retakes the record at the same boundary and commits it.
    harness.expectTrue(
      await storage.tryAcquire(
        renewed.copyWith(ownerId: 'workera'),
        nowMillis: renewedExpiry,
      ),
    );
    final sealed = renewed.copyWith(
      ownerId: 'workera',
      status: ZfaIdempotencyStatus.committed,
      wireOutput: const <String, Object?>{
        'ok': true,
        'value': <String, Object?>{'id': 7},
      },
      completedAtMillis: 6000,
    );
    await storage.commit(sealed);

    // The seal is durable: a committed record reads back whole, with its
    // terminal outcome and completion time intact.
    harness.expectEqual(await storage.load('reqrenew'), sealed);

    // Renew and tryAcquire both fail once committed. Each refusal offers
    // the sealed record's own, still-unexpired lease, so the seal alone —
    // not an expired lease — is what refuses it, and neither refusal may
    // disturb the sealed record.
    harness.expectFalse(
      await storage.renew(
        requestId: 'reqrenew',
        ownerId: 'workera',
        newLeaseExpiresAtMillis: sealed.leaseExpiresAtMillis,
      ),
    );
    harness.expectEqual(await storage.load('reqrenew'), sealed);
    harness.expectFalse(
      await storage.tryAcquire(
        sealed.copyWith(status: ZfaIdempotencyStatus.inFlight),
        nowMillis: 19000,
      ),
    );
    harness.expectEqual(await storage.load('reqrenew'), sealed);

    // The seal carries the completion time it was given: compaction keeps
    // the record against a cutoff before it and evicts it against one
    // after. A second, earlier seal completed at 4000 makes the first
    // cutoff load-bearing from both sides — 5000 evicts the earlier seal
    // and keeps this one, while a sign-flipped cutoff (-5000) evicts
    // nothing at all.
    await storage.commit(
      sealed.copyWith(
        requestId: 'reqrenewearlier',
        wireOutput: const <String, Object?>{
          'ok': true,
          'value': <String, Object?>{'id': 6},
        },
        completedAtMillis: 4000,
      ),
    );
    harness.expectEqual(
      await storage.compactExpired(beforeMillis: 5000),
      1,
      reason: 'renews the lease only for the active owner and refuses a second acquire after commit: earlier seal evicted',
    );
    harness.expectNull(await storage.load('reqrenewearlier'));
    harness.expectEqual(await storage.load('reqrenew'), sealed);
    harness.expectEqual(await storage.compactExpired(beforeMillis: 7000), 1);
    harness.expectNull(await storage.load('reqrenew'));
  });

  harness.test('release removes inFlight record only for matching owner and never removes committed records', () async {
    final store = await createBackingStore();
    final storage = await openHandle(store);

    final inFlight = ZfaIdempotencyRecord.fromTrusted(
      requestId: 'reqrel',
      ownerId: 'owner1',
      leaseExpiresAtMillis: 5000,
      status: ZfaIdempotencyStatus.inFlight,
      replayPolicy: ZfaReplayPolicy.safe,
    );
    harness.expectTrue(await storage.tryAcquire(inFlight, nowMillis: 0));
    harness.expectEqual(await storage.load('reqrel'), inFlight);

    // Mismatched owner does not delete.
    await storage.release('reqrel', ownerId: 'ownerother');
    harness.expectEqual(await storage.load('reqrel'), inFlight);

    // Matching owner deletes, and the lease goes with the record: the
    // request id is free again, so the same lease can be acquired afresh
    // at an instant that an unexpired incumbent would have refused.
    await storage.release('reqrel', ownerId: 'owner1');
    harness.expectNull(await storage.load('reqrel'));
    harness.expectTrue(await storage.tryAcquire(inFlight, nowMillis: 0));
    harness.expectEqual(await storage.load('reqrel'), inFlight);
    // ... and the fresh lease is live at its ABSOLUTE magnitude: a
    // contender is refused at 4999 — one millisecond before the 5000 the
    // lease was acquired with, spelled independently so a sign-flipped
    // lease (-5000), already expired at 4999, cannot hide behind a probe
    // derived from it — and takes over exactly at 5000.
    final contender = inFlight.copyWith(ownerId: 'ownerother');
    harness.expectFalse(await storage.tryAcquire(contender, nowMillis: 4999));
    harness.expectEqual(await storage.load('reqrel'), inFlight);
    harness.expectTrue(await storage.tryAcquire(contender, nowMillis: 5000));
    harness.expectEqual(await storage.load('reqrel'), contender);

    // Committed records cannot be released.
    final sealed = contender.copyWith(
      requestId: 'reqsealed',
      status: ZfaIdempotencyStatus.committed,
      replayPolicy: ZfaReplayPolicy.unsafe,
      wireOutput: const <String, Object?>{
        'ok': true,
        'value': <String, Object?>{},
      },
      completedAtMillis: 2000,
    );
    await storage.commit(sealed);
    await storage.release('reqsealed', ownerId: sealed.ownerId);
    // ... and the refused release leaves the sealed record intact,
    // completion time and lease included.
    harness.expectEqual(await storage.load('reqsealed'), sealed);

    // The completion time survived the refused release: a second, earlier
    // seal completed at 500 makes the first cutoff partition from both
    // sides — 1000 evicts the earlier seal and keeps this one, while a
    // sign-flipped cutoff (-1000) evicts nothing.
    await storage.commit(
      sealed.copyWith(requestId: 'reqsealedearlier', completedAtMillis: 500),
    );
    harness.expectEqual(
      await storage.compactExpired(beforeMillis: 1000),
      1,
      reason: 'release removes inFlight record only for matching owner and never removes committed records: earlier seal evicted',
    );
    harness.expectNull(await storage.load('reqsealedearlier'));
    harness.expectEqual(await storage.load('reqsealed'), sealed);
    harness.expectEqual(await storage.compactExpired(beforeMillis: 3000), 1);
    harness.expectNull(await storage.load('reqsealed'));
  });
}
