import 'package:zuraffa_core/durable.dart';

import 'harness.dart';

/// Shared contract conformance suite for any [ZfaIdempotencyStorage]
/// implementation (`InMemoryIdempotencyStorage`, `JsonlDurableStorage`,
/// `SqliteDurableStorage`, etc.).
void runIdempotencyStorageConformanceSuite<B>({
  required ZfaConformanceHarness harness,
  required Future<B> Function() createBackingStore,
  required Future<ZfaIdempotencyStorage> Function(B backingStore) openHandle,
  Future<void> Function(ZfaIdempotencyStorage handle)? closeHandle,
}) {
  harness.group('ZfaIdempotencyStorage conformance suite', () {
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
      harness.expectFalse(
        await storage.tryAcquire(challenger, nowMillis: 5000),
      );
      harness.expectFalse(
        await storage.tryAcquire(challenger, nowMillis: renewedExpiry - 1),
      );
      // The refused takeovers wrote nothing.
      harness.expectEqual(await storage.load('reqrenew'), renewed);
      harness.expectTrue(
        await storage.tryAcquire(challenger, nowMillis: 12000),
      );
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
  });
}
