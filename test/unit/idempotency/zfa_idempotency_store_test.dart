import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

/// A controllable clock so lease expiry is deterministic (ZFC-023).
final class _Clock {
  _Clock(this._now);

  DateTime _now;

  DateTime now() => _now;

  void advance(Duration by) => _now = _now.add(by);
}

void main() {
  group('ZfaIdempotencyStore.tryAcquire', () {
    test('grants a fresh lease and runs the effect once', () {
      final storage = InMemoryZfaIdempotencyStorage();
      final store = ZfaIdempotencyStore(storage: storage);
      final decision = store.tryAcquire(
        key: 'k1',
        owner: 'a',
        lease: const Duration(seconds: 30),
        replaySafe: true,
      );
      final granted = decision.fold((d) => d, (_) => _fail());
      expect(granted.acquired, isTrue);
      expect(granted.state, ZfaIdempotencyState.inFlight);
      expect(storage.read('k1')!.owner, 'a');
    });

    test('a committed envelope is replayed, never re-acquired', () {
      final storage = InMemoryZfaIdempotencyStorage();
      final clock = _Clock(DateTime.utc(2026));
      final store = ZfaIdempotencyStore(storage: storage, now: clock.now);
      store.tryAcquire(
        key: 'k1',
        owner: 'a',
        lease: const Duration(seconds: 30),
        replaySafe: true,
      );
      store.commit(
        key: 'k1',
        owner: 'a',
        envelope: <String, Object?>{'result': 42},
      );

      final replay = store.tryAcquire(
        key: 'k1',
        owner: 'b',
        lease: const Duration(seconds: 30),
        replaySafe: true,
      );
      final decision = replay.fold((d) => d, (_) => _fail());
      expect(decision.acquired, isFalse);
      expect(decision.state, ZfaIdempotencyState.committed);
      expect(decision.envelope, <String, Object?>{'result': 42});
    });

    test('an unsafe in-flight lease is never re-acquired, even expired', () {
      final storage = InMemoryZfaIdempotencyStorage();
      final clock = _Clock(DateTime.utc(2026));
      final store = ZfaIdempotencyStore(storage: storage, now: clock.now);
      store.tryAcquire(
        key: 'k1',
        owner: 'a',
        lease: const Duration(seconds: 30),
        replaySafe: false,
      );
      clock.advance(const Duration(minutes: 5));

      final decision = store
          .tryAcquire(
            key: 'k1',
            owner: 'b',
            lease: const Duration(seconds: 30),
            replaySafe: false,
          )
          .fold((d) => d, (_) => _fail());
      expect(decision.acquired, isFalse);
      expect(decision.state, ZfaIdempotencyState.inFlight);
    });

    test(
      'a safe in-flight lease is re-acquired only once strictly expired',
      () {
        final storage = InMemoryZfaIdempotencyStorage();
        final clock = _Clock(DateTime.utc(2026));
        final store = ZfaIdempotencyStore(storage: storage, now: clock.now);
        store.tryAcquire(
          key: 'k1',
          owner: 'a',
          lease: const Duration(seconds: 30),
          replaySafe: true,
        );

        // Exactly at expiry (now == leaseExpiresAt): strict `>` not yet met.
        clock.advance(const Duration(seconds: 30));
        final atExpiry = store
            .tryAcquire(
              key: 'k1',
              owner: 'b',
              lease: const Duration(seconds: 30),
              replaySafe: true,
            )
            .fold((d) => d, (_) => _fail());
        expect(atExpiry.acquired, isFalse);

        // One instant past expiry: strict `>` met, re-acquired.
        clock.advance(const Duration(seconds: 1));
        final past = store
            .tryAcquire(
              key: 'k1',
              owner: 'b',
              lease: const Duration(seconds: 30),
              replaySafe: true,
            )
            .fold((d) => d, (_) => _fail());
        expect(past.acquired, isTrue);
        expect(storage.read('k1')!.owner, 'b');
      },
    );

    test('a corrupt committed envelope fails closed with StorageFailure', () {
      final storage = InMemoryZfaIdempotencyStorage();
      storage.write(
        const ZfaIdempotencyEntry(
          key: 'k1',
          state: ZfaIdempotencyState.committed,
          replaySafe: true,
          envelope: null,
        ),
      );
      final store = ZfaIdempotencyStore(storage: storage);
      final outcome = store.tryAcquire(
        key: 'k1',
        owner: 'a',
        lease: const Duration(seconds: 30),
        replaySafe: true,
      );
      switch (outcome) {
        case Ok():
          fail('expected a StorageFailure for a corrupt envelope');
        case Err(:final failure):
          expect(failure, isA<StorageFailure>());
          expect(failure.code, 'idempotency.envelope.corrupt');
      }
    });
  });

  group('ZfaIdempotencyStore lease fencing', () {
    test('renew extends the lease for the owner only', () {
      final storage = InMemoryZfaIdempotencyStorage();
      final clock = _Clock(DateTime.utc(2026));
      final store = ZfaIdempotencyStore(storage: storage, now: clock.now);
      store.tryAcquire(
        key: 'k1',
        owner: 'a',
        lease: const Duration(seconds: 30),
        replaySafe: true,
      );

      final renewed = store.renew(
        key: 'k1',
        owner: 'a',
        lease: const Duration(seconds: 60),
      );
      expect(renewed, isA<Ok<ZfaIdempotencyEntry, AppFailure>>());
      expect(
        storage.read('k1')!.leaseExpiresAt,
        clock.now().add(const Duration(seconds: 60)),
      );

      final stolen = store.renew(
        key: 'k1',
        owner: 'b',
        lease: const Duration(seconds: 60),
      );
      expect(stolen, isA<Err<ZfaIdempotencyEntry, AppFailure>>());
    });

    test('release drops the lease for the owner only', () {
      final storage = InMemoryZfaIdempotencyStorage();
      final store = ZfaIdempotencyStore(storage: storage);
      store.tryAcquire(
        key: 'k1',
        owner: 'a',
        lease: const Duration(seconds: 30),
        replaySafe: true,
      );

      final wrong = store.release(key: 'k1', owner: 'b');
      expect(wrong, isA<Err<ZfaIdempotencyEntry, AppFailure>>());
      expect(storage.read('k1'), isNotNull);

      final released = store.release(key: 'k1', owner: 'a');
      expect(released, isA<Ok<ZfaIdempotencyEntry, AppFailure>>());
      expect(storage.read('k1'), isNull);
    });

    test('renew and release of an absent key are typed failures', () {
      final store = ZfaIdempotencyStore(
        storage: InMemoryZfaIdempotencyStorage(),
      );
      expect(
        store.renew(key: 'x', owner: 'a', lease: const Duration(seconds: 1)),
        isA<Err<ZfaIdempotencyEntry, AppFailure>>(),
      );
      expect(
        store.release(key: 'x', owner: 'a'),
        isA<Err<ZfaIdempotencyEntry, AppFailure>>(),
      );
      expect(
        store.commit(key: 'x', owner: 'a', envelope: const <String, Object?>{}),
        isA<Err<ZfaIdempotencyEntry, AppFailure>>(),
      );
    });
  });

  group('ZfaIdempotencyStore.finish', () {
    test('caches a terminal (non-retryable) failure envelope', () {
      final storage = InMemoryZfaIdempotencyStorage();
      final store = ZfaIdempotencyStore(storage: storage);
      store.tryAcquire(
        key: 'k1',
        owner: 'a',
        lease: const Duration(seconds: 30),
        replaySafe: true,
      );

      final finished = store.finish(
        key: 'k1',
        owner: 'a',
        outcome: Result<Map<String, Object?>, AppFailure>.err(
          AppFailure.notFound(message: 'nope'),
        ),
      );
      expect(finished, isA<Ok<ZfaIdempotencyEntry, AppFailure>>());
      final entry = storage.read('k1')!;
      expect(entry.state, ZfaIdempotencyState.committed);
      expect(entry.envelope, isNotNull);

      // A retry replays the committed failure envelope, never re-runs.
      final replay = store
          .tryAcquire(
            key: 'k1',
            owner: 'b',
            lease: const Duration(seconds: 30),
            replaySafe: true,
          )
          .fold((d) => d, (_) => _fail());
      expect(replay.acquired, isFalse);
      expect(replay.state, ZfaIdempotencyState.committed);
    });

    test('a retryable failure releases the lease so a retry re-executes', () {
      final storage = InMemoryZfaIdempotencyStorage();
      final store = ZfaIdempotencyStore(storage: storage);
      store.tryAcquire(
        key: 'k1',
        owner: 'a',
        lease: const Duration(seconds: 30),
        replaySafe: true,
      );

      final finished = store.finish(
        key: 'k1',
        owner: 'a',
        outcome: Result<Map<String, Object?>, AppFailure>.err(
          AppFailure.storage(message: 'transient'),
        ),
      );
      expect(finished, isA<Ok<ZfaIdempotencyEntry, AppFailure>>());
      expect(storage.read('k1'), isNull);

      final retry = store
          .tryAcquire(
            key: 'k1',
            owner: 'a',
            lease: const Duration(seconds: 30),
            replaySafe: true,
          )
          .fold((d) => d, (_) => _fail());
      expect(retry.acquired, isTrue);
    });
  });

  group('ZfaIdempotencyStore.compactExpired', () {
    test('drops expired in-flight leases and keeps the rest', () {
      final storage = InMemoryZfaIdempotencyStorage();
      final clock = _Clock(DateTime.utc(2026));
      final store = ZfaIdempotencyStore(storage: storage, now: clock.now);
      store.tryAcquire(
        key: 'expiring',
        owner: 'a',
        lease: const Duration(seconds: 10),
        replaySafe: true,
      );
      store.tryAcquire(
        key: 'committed',
        owner: 'a',
        lease: const Duration(seconds: 10),
        replaySafe: true,
      );
      store.commit(
        key: 'committed',
        owner: 'a',
        envelope: <String, Object?>{'v': 1},
      );

      clock.advance(const Duration(seconds: 11));
      final removed = store.compactExpired();

      expect(removed, <String>['expiring']);
      expect(storage.read('expiring'), isNull);
      expect(storage.read('committed'), isNotNull);
    });

    test('keeps an expired unsafe lease so a re-run cannot double-apply', () {
      final storage = InMemoryZfaIdempotencyStorage();
      final clock = _Clock(DateTime.utc(2026));
      final store = ZfaIdempotencyStore(storage: storage, now: clock.now);
      store.tryAcquire(
        key: 'charge',
        owner: 'a',
        lease: const Duration(seconds: 10),
        replaySafe: false,
      );

      clock.advance(const Duration(seconds: 11));
      final removed = store.compactExpired();

      expect(removed, isEmpty);
      expect(storage.read('charge'), isNotNull);
      // The expired unsafe lease still refuses a re-acquire: the effect must
      // not run twice (ZFC-023).
      final retry = store
          .tryAcquire(
            key: 'charge',
            owner: 'b',
            lease: const Duration(seconds: 10),
            replaySafe: false,
          )
          .fold((d) => d, (_) => _fail());
      expect(retry.acquired, isFalse);
      expect(retry.state, ZfaIdempotencyState.inFlight);
    });

    test('skips a key that vanishes between keys() and read()', () {
      // A non-atomic adapter: keys() lists a key read() no longer finds.
      final store = ZfaIdempotencyStore(storage: _VanishingKeyStorage());
      expect(store.compactExpired(), isEmpty);
    });
  });

  group('exactly-once across a simulated crash', () {
    test('an unsafe effect runs once even when the process restarts', () {
      final storage = InMemoryZfaIdempotencyStorage();
      var runs = 0;
      final first = ZfaIdempotencyStore(storage: storage);
      final acquired = first
          .tryAcquire(
            key: 'charge',
            owner: 'w1',
            lease: const Duration(seconds: 30),
            replaySafe: false,
          )
          .fold((d) => d, (_) => _fail());
      expect(acquired.acquired, isTrue);
      runs++;

      // Crash: no commit, no release. A new process over the SAME storage.
      final second = ZfaIdempotencyStore(storage: storage);
      final afterCrash = second
          .tryAcquire(
            key: 'charge',
            owner: 'w2',
            lease: const Duration(seconds: 30),
            replaySafe: false,
          )
          .fold((d) => d, (_) => _fail());
      expect(afterCrash.acquired, isFalse);
      expect(runs, 1);
    });
  });

  group('ZfaIdempotencyEntry value equality', () {
    test('entries and decisions compare by value', () {
      // Non-const instances: distinct identities so `identical` is false and
      // the field-by-field comparison is exercised (a const pair canonicalises
      // to one instance and short-circuits the `==` body).
      final a = ZfaIdempotencyEntry(
        key: 'k',
        state: ZfaIdempotencyState.inFlight,
        replaySafe: true,
        owner: 'o',
        leaseExpiresAt: null,
        envelope: null,
      );
      final b = ZfaIdempotencyEntry(
        key: 'k',
        state: ZfaIdempotencyState.inFlight,
        replaySafe: true,
        owner: 'o',
        leaseExpiresAt: null,
        envelope: null,
      );
      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(a.toString(), contains('ZfaIdempotencyEntry(key: k'));

      final d1 = ZfaIdempotencyDecision(
        acquired: true,
        state: ZfaIdempotencyState.inFlight,
      );
      final d2 = ZfaIdempotencyDecision(
        acquired: true,
        state: ZfaIdempotencyState.inFlight,
      );
      expect(d1, d2);
      expect(d1.hashCode, d2.hashCode);
      expect(d1.toString(), contains('acquired: true'));
    });

    test('decision hashCode pins the field order', () {
      const envelope = <String, Object?>{'v': 1};
      final d = ZfaIdempotencyDecision(
        acquired: true,
        state: ZfaIdempotencyState.committed,
        envelope: envelope,
      );
      // Recompute the hash from the real fields in declaration order: an
      // argument swap in the lib's Object.hash call no longer matches.
      expect(
        d.hashCode,
        Object.hash(true, ZfaIdempotencyState.committed, envelope),
      );
    });

    test('commit is owner-fenced: a non-holder cannot commit the lease', () {
      final storage = InMemoryZfaIdempotencyStorage();
      final store = ZfaIdempotencyStore(storage: storage);
      store.tryAcquire(
        key: 'k1',
        owner: 'a',
        lease: const Duration(seconds: 30),
        replaySafe: true,
      );

      final denied = store.commit(
        key: 'k1',
        owner: 'b',
        envelope: const <String, Object?>{'v': 1},
      );

      expect(denied, isA<Err<ZfaIdempotencyEntry, AppFailure>>());
      // The lease is untouched: still in flight under 'a', never committed.
      expect(storage.read('k1')!.state, ZfaIdempotencyState.inFlight);
    });

    test('exposes the storage seam it persists through', () {
      final storage = InMemoryZfaIdempotencyStorage();
      final store = ZfaIdempotencyStore(storage: storage);
      expect(store.storage, same(storage));
    });

    test('finish commits the value of an Ok outcome', () {
      final store = ZfaIdempotencyStore(
        storage: InMemoryZfaIdempotencyStorage(),
      );
      store.tryAcquire(
        key: 'k',
        owner: 'o',
        lease: const Duration(seconds: 30),
        replaySafe: true,
      );

      final recorded = store.finish(
        key: 'k',
        owner: 'o',
        outcome: const Result<Map<String, Object?>, AppFailure>.ok(
          <String, Object?>{'v': 1},
        ),
      );

      final entry = recorded.fold(
        (e) => e,
        (f) => throw StateError('expected an Ok entry: ${f.code}'),
      );
      expect(entry.state, ZfaIdempotencyState.committed);
      expect(entry.envelope, <String, Object?>{'v': 1});
    });
  });
}

ZfaIdempotencyDecision _fail() => throw StateError('expected an Ok decision');

/// A non-atomic [ZfaIdempotencyStorage] whose [keys] lists a key [read] then
/// reports as absent, modelling a disk/wire adapter where a key vanishes
/// between the two calls (ZFC-023).
final class _VanishingKeyStorage implements ZfaIdempotencyStorage {
  @override
  ZfaIdempotencyEntry? read(String key) => null;

  @override
  void write(ZfaIdempotencyEntry entry) {}

  @override
  void remove(String key) {}

  @override
  List<String> keys() => <String>['ghost'];
}
