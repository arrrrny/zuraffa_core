import 'dart:async';

import 'package:test/test.dart';
import 'package:zuraffa_core/durable.dart';
import 'package:zuraffa_core/runtime.dart';

final class _MutableClock implements ZfaClock {
  int _nowMillis;

  _MutableClock(this._nowMillis);

  @override
  DateTime get now =>
      DateTime.fromMillisecondsSinceEpoch(_nowMillis, isUtc: true);

  @override
  int get nowMillis => _nowMillis;

  void setMillis(int millis) {
    _nowMillis = millis;
  }

  void advance(Duration duration) {
    _nowMillis += duration.inMilliseconds;
  }

  @override
  Future<void> sleep(Duration by) async {
    advance(by);
  }

  @override
  Timer createTimer(Duration by, void Function() callback) =>
      Timer(by, callback);
}

void main() {
  group('ZfaIdempotencyRecord value semantics', () {
    ZfaIdempotencyRecord record({
      Map<String, Object?>? wireOutput = const <String, Object?>{'ok': true},
      Map<String, Object?>? partialOutput = const <String, Object?>{'step': 1},
      int? completedAtMillis = 4500,
    }) => ZfaIdempotencyRecord.fromTrusted(
      requestId: 'req-1',
      ownerId: 'worker-1',
      leaseExpiresAtMillis: 5000,
      status: ZfaIdempotencyStatus.inFlight,
      replayPolicy: ZfaReplayPolicy.unsafe,
      wireOutput: wireOutput,
      partialOutput: partialOutput,
      completedAtMillis: completedAtMillis,
    );

    test('equal records with equal (deep) maps are == with equal hashCode', () {
      final a = record();
      // A structurally identical but NOT identical map instance: equality
      // must be deep, not reference identity.
      final b = record(
        wireOutput: <String, Object?>{'ok': true},
        partialOutput: <String, Object?>{'step': 1},
      );
      expect(a, equals(b));
      expect(a.hashCode, equals(b.hashCode));
    });

    test('differs on every field, including the map payloads', () {
      final base = record();
      expect(base, isNot(equals(base.copyWith(requestId: 'req-2'))));
      expect(base, isNot(equals(base.copyWith(ownerId: 'worker-2'))));
      expect(base, isNot(equals(base.copyWith(leaseExpiresAtMillis: 9000))));
      expect(
        base,
        isNot(equals(base.copyWith(status: ZfaIdempotencyStatus.committed))),
      );
      expect(
        base,
        isNot(equals(base.copyWith(replayPolicy: ZfaReplayPolicy.safe))),
      );
      expect(base, isNot(equals(base.copyWith(completedAtMillis: 4501))));
      // The payloads participate in identity: same keys, different value.
      expect(
        base,
        isNot(
          equals(base.copyWith(wireOutput: <String, Object?>{'ok': false})),
        ),
      );
      expect(
        base,
        isNot(
          equals(base.copyWith(partialOutput: <String, Object?>{'step': 2})),
        ),
      );
    });

    test('copyWith with no arguments preserves every field', () {
      final a = record();
      final unchanged = a.copyWith();
      expect(unchanged, equals(a));
      expect(unchanged.hashCode, equals(a.hashCode));
      expect(unchanged.wireOutput, <String, Object?>{'ok': true});
      expect(unchanged.partialOutput, <String, Object?>{'step': 1});
      expect(unchanged.completedAtMillis, 4500);
    });

    test('copyWith clears a nullable field on explicit null', () {
      final cleared = record().copyWith(
        wireOutput: null,
        partialOutput: null,
        completedAtMillis: null,
      );
      expect(cleared.wireOutput, isNull);
      expect(cleared.partialOutput, isNull);
      expect(cleared.completedAtMillis, isNull);
      expect(cleared, isNot(equals(record())));
      // The non-nullable fields are untouched by clearing the nullable ones.
      expect(cleared.requestId, 'req-1');
      expect(cleared.status, ZfaIdempotencyStatus.inFlight);
    });

    test(
      'a record built with null payloads can be given values via copyWith',
      () {
        final empty =
            record(
              wireOutput: null,
              partialOutput: null,
              completedAtMillis: null,
            ).copyWith(
              wireOutput: const <String, Object?>{'ok': true},
              partialOutput: const <String, Object?>{'step': 1},
              completedAtMillis: 4500,
            );
        expect(empty, equals(record()));
      },
    );

    test('copyWith never mutates the receiver', () {
      final a = record();
      a.copyWith(ownerId: 'worker-2', completedAtMillis: null);
      expect(a.ownerId, 'worker-1');
      expect(a.completedAtMillis, 4500);
    });
  });

  group('ZfaIdempotencyStore lease semantics, crash fencing & failure caching', () {
    late InMemoryIdempotencyStorage storage;
    late _MutableClock clock;

    setUp(() {
      storage = InMemoryIdempotencyStorage();
      clock = _MutableClock(1000);
    });

    ZfaContext context({CancellationToken? cancellation}) => ZfaContext.root(
      traceId: 'trace-idemp',
      clock: clock,
      cancellation: cancellation,
    );

    test('executes action once, commits wireOutput, and replays cached result across workers', () async {
      final worker1 = ZfaIdempotencyStore(
        storage: storage,
        ownerId: 'worker-1',
      );
      final worker2 = ZfaIdempotencyStore(
        storage: storage,
        ownerId: 'worker-2',
      );

      var executions = 0;
      Future<Result<Map<String, Object?>, AppFailure>> runCharge(
        ZfaIdempotencyStore store,
      ) => store.executeOnce<Map<String, Object?>>(
        requestId: 'charge-ord-1',
        context: context(),
        encode: (value) => value,
        decode: (wire) => wire,
        action: (_) async {
          executions++;
          return const Result<Map<String, Object?>, AppFailure>.ok(
            <String, Object?>{'receiptId': 'rcpt-101', 'cents': 4200},
          );
        },
      );

      final first = await runCharge(worker1);
      expect(first.isOk, isTrue);
      expect(first.valueOrNull, <String, Object?>{
        'receiptId': 'rcpt-101',
        'cents': 4200,
      });
      expect(executions, 1);

      clock.advance(const Duration(seconds: 5));
      final replay = await runCharge(worker2);
      expect(replay.isOk, isTrue);
      expect(replay.valueOrNull, <String, Object?>{
        'receiptId': 'rcpt-101',
        'cents': 4200,
      });
      expect(executions, 1);

      final stored = await storage.load('charge-ord-1');
      expect(stored, isNotNull);
      expect(stored!.status, ZfaIdempotencyStatus.committed);
      expect(stored.completedAtMillis, 1000);
    });

    test('enforces strict > lease expiry boundary for ZfaReplayPolicy.safe takeover', () async {
      final worker1 = ZfaIdempotencyStore(
        storage: storage,
        ownerId: 'worker-1',
        defaultLeaseDuration: const Duration(milliseconds: 5000),
      );
      final worker2 = ZfaIdempotencyStore(
        storage: storage,
        ownerId: 'worker-2',
        defaultLeaseDuration: const Duration(milliseconds: 5000),
      );

      final worker1Gate = Completer<void>();
      var worker1Calls = 0;
      var worker2Calls = 0;

      // Worker 1 acquires lease at t = 1000ms -> leaseExpiresAtMillis = 6000ms.
      final worker1Future = worker1.executeOnce<String>(
        requestId: 'sync-catalog',
        context: context(),
        replayPolicy: ZfaReplayPolicy.safe,
        encode: (v) => <String, Object?>{'batch': v},
        decode: (w) => w['batch']! as String,
        action: (_) async {
          worker1Calls++;
          await worker1Gate.future;
          return const Result<String, AppFailure>.ok('batch-worker-1');
        },
      );

      // Pump microtask queue so Worker 1 acquires the lease before pausing on gate.
      await Future<void>.delayed(Duration.zero);
      expect(worker1Calls, 1);

      // At t = 5999ms (1ms before expiry), leaseExpiresAtMillis (6000) > nowMillis (5999):
      // Worker 2 must be rejected with retryable ConflictFailure.
      clock.setMillis(5999);
      final contending = await worker2.executeOnce<String>(
        requestId: 'sync-catalog',
        context: context(),
        replayPolicy: ZfaReplayPolicy.safe,
        encode: (v) => <String, Object?>{'batch': v},
        decode: (w) => w['batch']! as String,
        action: (_) async {
          worker2Calls++;
          return const Result<String, AppFailure>.ok('batch-worker-2');
        },
      );

      expect(contending.isErr, isTrue);
      expect(contending.errorOrNull, isA<ConflictFailure>());
      expect(contending.errorOrNull!.isRetryable, isTrue);
      expect(contending.errorOrNull!.code, 'idempotency_in_flight');
      expect(worker2Calls, 0);

      // At exact expiry t = 6000ms (6000 > 6000 is false), Worker 2 takes over cleanly.
      clock.setMillis(6000);
      final takeover = await worker2.executeOnce<String>(
        requestId: 'sync-catalog',
        context: context(),
        replayPolicy: ZfaReplayPolicy.safe,
        encode: (v) => <String, Object?>{'batch': v},
        decode: (w) => w['batch']! as String,
        action: (_) async {
          worker2Calls++;
          return const Result<String, AppFailure>.ok('batch-worker-2');
        },
      );

      expect(takeover.isOk, isTrue);
      expect(takeover.valueOrNull, 'batch-worker-2');
      expect(worker2Calls, 1);

      // Unblock Worker 1 so its future settles cleanly.
      worker1Gate.complete();
      await worker1Future;
    });

    test('permanently crash-fences ZfaReplayPolicy.unsafe operations and returns InterruptedFailure with partialOutput', () async {
      final worker1 = ZfaIdempotencyStore(
        storage: storage,
        ownerId: 'worker-crashed',
        defaultLeaseDuration: const Duration(seconds: 10),
      );
      final worker2 = ZfaIdempotencyStore(
        storage: storage,
        ownerId: 'worker-recovery',
        defaultLeaseDuration: const Duration(seconds: 10),
      );

      var attempts = 0;

      // Default replayPolicy is ZfaReplayPolicy.unsafe.
      final crashed = await worker1.executeOnce<String>(
        requestId: 'wire-transfer-99',
        context: context(),
        initialPartialOutput: const <String, Object?>{
          'gatewayIntentId': 'pi_999',
          'step': 'dispatched',
        },
        encode: (v) => <String, Object?>{'txId': v},
        decode: (w) => w['txId']! as String,
        action: (_) async {
          attempts++;
          throw StateError('simulated worker crash mid-transfer');
        },
      );
      // A raw throw from the action is normalized onto the Result channel.
      expect(crashed.isErr, isTrue);
      expect(crashed.errorOrNull, isA<UnexpectedFailure>());
      expect(
        crashed.errorOrNull!.message,
        contains('simulated worker crash mid-transfer'),
      );
      expect(attempts, 1);

      // Even far past the 10-second lease expiry, unsafe record remains fenced.
      clock.advance(const Duration(hours: 2));
      final recovery = await worker2.executeOnce<String>(
        requestId: 'wire-transfer-99',
        context: context(),
        encode: (v) => <String, Object?>{'txId': v},
        decode: (w) => w['txId']! as String,
        action: (_) async {
          attempts++;
          return const Result<String, AppFailure>.ok('should-never-run');
        },
      );

      expect(attempts, 1);
      expect(recovery.isErr, isTrue);
      expect(recovery.errorOrNull, isA<InterruptedFailure>());

      final interrupted = recovery.errorOrNull! as InterruptedFailure;
      expect(interrupted.requestId, 'wire-transfer-99');
      expect(interrupted.isRetryable, isFalse);
      expect(interrupted.code, 'unsafe_idempotency_interrupted');
      expect(interrupted.partialOutput, const <String, Object?>{
        'gatewayIntentId': 'pi_999',
        'step': 'dispatched',
      });
    });

    test('releases lease on unhandled exception when ZfaReplayPolicy.safe is specified', () async {
      final store = ZfaIdempotencyStore(storage: storage, ownerId: 'worker-1');

      var attempts = 0;
      final crashed = await store.executeOnce<int>(
        requestId: 'idempotent-recompute',
        context: context(),
        replayPolicy: ZfaReplayPolicy.safe,
        encode: (v) => <String, Object?>{'total': v},
        decode: (w) => w['total']! as int,
        action: (_) async {
          attempts++;
          throw StateError('transient worker panic');
        },
      );
      expect(crashed.isErr, isTrue);
      expect(crashed.errorOrNull, isA<UnexpectedFailure>());
      expect(await storage.load('idempotent-recompute'), isNull);

      final retry = await store.executeOnce<int>(
        requestId: 'idempotent-recompute',
        context: context(),
        replayPolicy: ZfaReplayPolicy.safe,
        encode: (v) => <String, Object?>{'total': v},
        decode: (w) => w['total']! as int,
        action: (_) async {
          attempts++;
          return const Result<int, AppFailure>.ok(77);
        },
      );

      expect(attempts, 2);
      expect(retry.isOk, isTrue);
      expect(retry.valueOrNull, 77);
    });

    test('releases lease on retryable failure (isRetryable == true) so subsequent retry succeeds', () async {
      final store = ZfaIdempotencyStore(storage: storage, ownerId: 'worker-1');

      var attempts = 0;
      Future<Result<String, AppFailure>> submit() => store.executeOnce<String>(
        requestId: 'create-shipment-5',
        context: context(),
        encode: (v) => <String, Object?>{'tracking': v},
        decode: (w) => w['tracking']! as String,
        action: (_) async {
          attempts++;
          if (attempts == 1) {
            return const Result<String, AppFailure>.err(
              NetworkFailure.fromTrusted(
                message: 'carrier gateway 503',
                isRetryable: true,
                code: 'carrier_503',
              ),
            );
          }
          return const Result<String, AppFailure>.ok('TRK-500');
        },
      );

      final first = await submit();
      expect(first.isErr, isTrue);
      expect(first.errorOrNull, isA<NetworkFailure>());
      expect(first.errorOrNull!.isRetryable, isTrue);
      expect(await storage.load('create-shipment-5'), isNull);

      final second = await submit();
      expect(attempts, 2);
      expect(second.isOk, isTrue);
      expect(second.valueOrNull, 'TRK-500');
    });

    test('commits and replays non-retryable terminal failures (isRetryable == false) without re-executing action', () async {
      final store = ZfaIdempotencyStore(storage: storage, ownerId: 'worker-1');

      var attempts = 0;
      Future<Result<String, AppFailure>> execute({
        AppFailure Function(Map<String, Object?> wire)? decodeFailure,
      }) => store.executeOnce<String>(
        requestId: 'kyc-check-8',
        context: context(),
        encode: (v) => <String, Object?>{'status': v},
        decode: (w) => w['status']! as String,
        decodeFailure: decodeFailure,
        action: (_) async {
          attempts++;
          return const Result<String, AppFailure>.err(
            PolicyDeniedFailure.fromTrusted(
              message: 'jurisdiction restricted',
              isRetryable: false,
              code: 'geo_blocked',
            ),
          );
        },
      );

      final first = await execute();
      expect(first.isErr, isTrue);
      expect(first.errorOrNull, isA<PolicyDeniedFailure>());
      expect(attempts, 1);

      // Default built-in failure decoder replay.
      final second = await execute();
      expect(attempts, 1);
      expect(second.isErr, isTrue);
      expect(second.errorOrNull, isA<PolicyDeniedFailure>());
      expect(second.errorOrNull!.code, 'geo_blocked');
      expect(second.errorOrNull!.message, 'jurisdiction restricted');
      expect(second.errorOrNull!.isRetryable, isFalse);

      // Custom decodeFailure override hook.
      final third = await execute(
        decodeFailure: (wire) => PolicyDeniedFailure.fromTrusted(
          message: 'custom:${wire['code']}',
          isRetryable: false,
          code: wire['code'] as String?,
        ),
      );
      expect(attempts, 1);
      expect(third.errorOrNull!.message, 'custom:geo_blocked');
    });

    test('short-circuits with CancelledFailure before acquiring lease when ZfaContext is already cancelled', () async {
      final token = CancellationToken()..cancel();
      final store = ZfaIdempotencyStore(storage: storage, ownerId: 'worker-1');

      var called = false;
      final outcome = await store.executeOnce<int>(
        requestId: 'cancelled-req',
        context: context(cancellation: token),
        encode: (v) => <String, Object?>{'v': v},
        decode: (w) => w['v']! as int,
        action: (_) async {
          called = true;
          return const Result<int, AppFailure>.ok(1);
        },
      );

      expect(called, isFalse);
      expect(outcome.isErr, isTrue);
      expect(outcome.errorOrNull, isA<CancelledFailure>());
      expect(await storage.load('cancelled-req'), isNull);
    });

    test('a cooperative abort from the action answers its typed failure and releases the safe lease', () async {
      final store = ZfaIdempotencyStore(storage: storage, ownerId: 'worker-1');
      final token = CancellationToken();

      final outcome = await store.executeOnce<int>(
        requestId: 'aborted-action',
        context: context(cancellation: token),
        replayPolicy: ZfaReplayPolicy.safe,
        encode: (v) => <String, Object?>{'v': v},
        decode: (w) => w['v']! as int,
        action: (ctx) async {
          token.cancel('operator stopped it');
          ctx.throwIfCancelled();
          return const Result<int, AppFailure>.ok(1);
        },
      );

      expect(outcome.isErr, isTrue);
      expect(outcome.errorOrNull, isA<CancelledFailure>());
      expect(outcome.errorOrNull!.message, contains('operator stopped it'));
      expect(await storage.load('aborted-action'), isNull);
    });

    test('renewLease extends active lease only for owning worker and returns false after commit', () async {
      final worker1 = ZfaIdempotencyStore(
        storage: storage,
        ownerId: 'worker-1',
        defaultLeaseDuration: const Duration(milliseconds: 5000),
      );
      final worker2 = ZfaIdempotencyStore(
        storage: storage,
        ownerId: 'worker-2',
        defaultLeaseDuration: const Duration(milliseconds: 5000),
      );

      final gate = Completer<void>();
      final inFlight = worker1.executeOnce<String>(
        requestId: 'long-export',
        context: context(),
        replayPolicy: ZfaReplayPolicy.safe,
        encode: (v) => <String, Object?>{'url': v},
        decode: (w) => w['url']! as String,
        action: (_) async {
          await gate.future;
          return const Result<String, AppFailure>.ok(
            'https://example.test/out.csv',
          );
        },
      );
      await Future<void>.delayed(Duration.zero);

      // Non-owner cannot renew.
      clock.setMillis(4000);
      expect(
        await worker2.renewLease(
          requestId: 'long-export',
          context: context(),
          leaseDuration: const Duration(milliseconds: 10000),
        ),
        isFalse,
      );
      expect((await storage.load('long-export'))!.leaseExpiresAtMillis, 6000);

      // Owner renews at t = 4000ms for +10000ms -> new expiry = 14000ms.
      expect(
        await worker1.renewLease(
          requestId: 'long-export',
          context: context(),
          leaseDuration: const Duration(milliseconds: 10000),
        ),
        isTrue,
      );
      expect((await storage.load('long-export'))!.leaseExpiresAtMillis, 14000);

      // Past original 6000ms expiry (t = 9000ms), Worker 2 is still blocked by renewed lease.
      clock.setMillis(9000);
      final blocked = await worker2.executeOnce<String>(
        requestId: 'long-export',
        context: context(),
        replayPolicy: ZfaReplayPolicy.safe,
        encode: (v) => <String, Object?>{'url': v},
        decode: (w) => w['url']! as String,
        action: (_) async => const Result<String, AppFailure>.ok('stolen'),
      );
      expect(blocked.isErr, isTrue);
      expect(blocked.errorOrNull, isA<ConflictFailure>());

      // Complete Worker 1 and verify renewLease returns false once committed.
      gate.complete();
      final finished = await inFlight;
      expect(finished.isOk, isTrue);

      expect(
        await worker1.renewLease(requestId: 'long-export', context: context()),
        isFalse,
      );
    });

    test('compactOlderThan evicts committed records strictly older than nowMillis - ttl', () async {
      final store = ZfaIdempotencyStore(storage: storage, ownerId: 'worker-1');

      Future<void> commitAt(String id, int atMillis) async {
        clock.setMillis(atMillis);
        await store.executeOnce<int>(
          requestId: id,
          context: context(),
          encode: (v) => <String, Object?>{'v': v},
          decode: (w) => w['v']! as int,
          action: (_) async => const Result<int, AppFailure>.ok(1),
        );
      }

      await commitAt('req-old', 1000);
      await commitAt('req-boundary', 5000);
      await commitAt('req-fresh', 8000);

      // At t = 10000ms with ttl = 5000ms -> cutoff = 5000ms.
      // Only records with completedAtMillis < 5000ms ('req-old') are evicted.
      clock.setMillis(10000);
      final evicted = await store.compactOlderThan(
        const Duration(milliseconds: 5000),
        context: context(),
      );

      expect(evicted, 1);
      expect(await storage.load('req-old'), isNull);
      expect(await storage.load('req-boundary'), isNotNull);
      expect(await storage.load('req-fresh'), isNotNull);
    });

    test('compaction never sweeps an inFlight record, and compactExpired keeps '
        'a record completed exactly at the boundary', () async {
      final store = ZfaIdempotencyStore(storage: storage, ownerId: 'worker-1');

      // An interrupted unsafe lease acquired at t = 1000ms and long since
      // expired: it is the crash fence for a non-idempotent side effect and
      // must survive every sweep regardless of age.
      expect(
        await storage.tryAcquire(
          ZfaIdempotencyRecord.fromTrusted(
            requestId: 'req-in-flight',
            ownerId: 'crashed-worker',
            leaseExpiresAtMillis: 2000,
            status: ZfaIdempotencyStatus.inFlight,
            replayPolicy: ZfaReplayPolicy.unsafe,
          ),
          nowMillis: 1000,
        ),
        isTrue,
      );

      // A committed record at t = 60000ms.
      clock.setMillis(60000);
      await store.executeOnce<int>(
        requestId: 'req-committed',
        context: context(),
        encode: (v) => <String, Object?>{'v': v},
        decode: (w) => w['v']! as int,
        action: (_) async => const Result<int, AppFailure>.ok(1),
      );

      // At t = 90000ms with ttl = 45000ms the cutoff is t = 45000ms: far
      // past the inFlight lease's own expiry, and past nothing committed.
      // The fence survives; so does the committed record.
      clock.setMillis(90000);
      expect(
        await store.compactOlderThan(
          const Duration(seconds: 45),
          context: context(),
        ),
        0,
      );
      expect(await storage.load('req-in-flight'), isNotNull);
      expect(await storage.load('req-committed'), isNotNull);

      // Exact boundary on compactExpired: a record completed AT beforeMillis
      // is NOT evicted (strictly older only).
      final committed = (await storage.load('req-committed'))!;
      expect(
        await storage.compactExpired(
          beforeMillis: committed.completedAtMillis!,
        ),
        0,
      );
      expect(await storage.load('req-committed'), isNotNull);

      // One millisecond past the boundary evicts it — and only it.
      expect(
        await storage.compactExpired(
          beforeMillis: committed.completedAtMillis! + 1,
        ),
        1,
      );
      expect(await storage.load('req-committed'), isNull);
      expect(await storage.load('req-in-flight'), isNotNull);

      // The most aggressive sweep possible — cutoff == now — finds nothing
      // left to evict, because the inFlight crash fence is never eligible
      // no matter how long ago its lease expired (t = 2000ms; it is now
      // t = 90000ms). A sweep that reclaimed it would un-fence a
      // non-idempotent side effect.
      expect(
        await store.compactOlderThan(Duration.zero, context: context()),
        0,
      );
      final fence = (await storage.load('req-in-flight'))!;
      expect(fence.status, ZfaIdempotencyStatus.inFlight);
      expect(fence.replayPolicy, ZfaReplayPolicy.unsafe);
    });

    test('compactExpired evicts a committed record whose completedAtMillis is null', () async {
      await storage.commit(
        ZfaIdempotencyRecord.fromTrusted(
          requestId: 'committed-null-completed',
          ownerId: 'w1',
          leaseExpiresAtMillis: 5000,
          status: ZfaIdempotencyStatus.committed,
          replayPolicy: ZfaReplayPolicy.unsafe,
          completedAtMillis: null,
        ),
      );

      final evicted = await storage.compactExpired(beforeMillis: 10000);

      expect(evicted, 1);
      expect(await storage.load('committed-null-completed'), isNull);
    });

    test('fails closed with StorageFailure when a committed record has missing or corrupt wireOutput', () async {
      await storage.commit(
        ZfaIdempotencyRecord.fromTrusted(
          requestId: 'corrupt-null-wire',
          ownerId: 'w1',
          leaseExpiresAtMillis: 5000,
          status: ZfaIdempotencyStatus.committed,
          replayPolicy: ZfaReplayPolicy.unsafe,
          completedAtMillis: 1000,
        ),
      );

      final store = ZfaIdempotencyStore(storage: storage, ownerId: 'w2');

      final outcome = await store.executeOnce<String>(
        requestId: 'corrupt-null-wire',
        context: context(),
        encode: (v) => <String, Object?>{'v': v},
        decode: (w) => w['v']! as String,
        action: (_) async => const Result<String, AppFailure>.ok('never'),
      );

      expect(outcome.isErr, isTrue);
      expect(outcome.errorOrNull, isA<StorageFailure>());
      expect(outcome.errorOrNull!.isRetryable, isFalse);
    });

    test('the constructor default leases an in-flight record for 30s and renews from it', () async {
      final gate = Completer<void>();
      final store = ZfaIdempotencyStore(storage: storage, ownerId: 'worker-1');

      final inFlight = store.executeOnce<String>(
        requestId: 'default-lease',
        context: context(),
        replayPolicy: ZfaReplayPolicy.safe,
        encode: (v) => <String, Object?>{'v': v},
        decode: (w) => w['v']! as String,
        action: (_) async {
          await gate.future;
          return const Result<String, AppFailure>.ok('done');
        },
      );
      await Future<void>.delayed(Duration.zero);

      expect(
        (await storage.load('default-lease'))!.leaseExpiresAtMillis,
        31000,
      );

      clock.setMillis(16000);
      expect(
        await store.renewLease(requestId: 'default-lease', context: context()),
        isTrue,
      );
      expect(
        (await storage.load('default-lease'))!.leaseExpiresAtMillis,
        46000,
      );

      gate.complete();
      expect((await inFlight).isOk, isTrue);
    });

    test('a throwing encode is a typed StorageFailure and keeps the unsafe crash fence', () async {
      final store = ZfaIdempotencyStore(storage: storage, ownerId: 'worker-1');

      final outcome = await store.executeOnce<int>(
        requestId: 'encode-throws',
        context: context(),
        encode: (_) => throw StateError('encode exploded'),
        decode: (w) => w['v']! as int,
        action: (_) async => const Result<int, AppFailure>.ok(1),
      );

      expect(outcome.isErr, isTrue);
      final failure = outcome.errorOrNull!;
      expect(failure, isA<StorageFailure>());
      expect(failure.code, 'idempotency_encode_failed');
      expect(failure.isRetryable, isFalse);
      expect(failure.message, contains('encode exploded'));

      // unsafe: the acquired record stays in flight as the crash fence.
      final fence = await storage.load('encode-throws');
      expect(fence, isNotNull);
      expect(fence!.status, ZfaIdempotencyStatus.inFlight);
      final replay = await store.executeOnce<int>(
        requestId: 'encode-throws',
        context: context(),
        encode: (v) => <String, Object?>{'v': v},
        decode: (w) => w['v']! as int,
        action: (_) async => const Result<int, AppFailure>.ok(2),
      );
      expect(replay.errorOrNull, isA<InterruptedFailure>());
      expect(replay.errorOrNull!.code, 'unsafe_idempotency_interrupted');
    });

    test(
      'a throwing encode under safe releases the lease for a retry',
      () async {
        final store = ZfaIdempotencyStore(
          storage: storage,
          ownerId: 'worker-1',
        );

        final outcome = await store.executeOnce<int>(
          requestId: 'encode-safe',
          context: context(),
          replayPolicy: ZfaReplayPolicy.safe,
          encode: (_) => throw StateError('encode exploded'),
          decode: (w) => w['v']! as int,
          action: (_) async => const Result<int, AppFailure>.ok(1),
        );

        expect(outcome.errorOrNull!.code, 'idempotency_encode_failed');
        expect(await storage.load('encode-safe'), isNull);

        final retry = await store.executeOnce<int>(
          requestId: 'encode-safe',
          context: context(),
          replayPolicy: ZfaReplayPolicy.safe,
          encode: (v) => <String, Object?>{'v': v},
          decode: (w) => w['v']! as int,
          action: (_) async => const Result<int, AppFailure>.ok(7),
        );
        expect(retry.valueOrNull, 7);
      },
    );

    test('a throwing commit is a typed StorageFailure and keeps the unsafe crash fence', () async {
      final inner = InMemoryIdempotencyStorage();
      final store = ZfaIdempotencyStore(
        storage: _ThrowingCommitStorage(inner),
        ownerId: 'worker-1',
      );

      final outcome = await store.executeOnce<int>(
        requestId: 'commit-throws',
        context: context(),
        encode: (v) => <String, Object?>{'v': v},
        decode: (w) => w['v']! as int,
        action: (_) async => const Result<int, AppFailure>.ok(1),
      );

      expect(outcome.isErr, isTrue);
      final failure = outcome.errorOrNull!;
      expect(failure, isA<StorageFailure>());
      expect(failure.code, 'idempotency_commit_failed');
      expect(failure.isRetryable, isFalse);
      expect(failure.message, contains('commit exploded'));
      final fence = await inner.load('commit-throws');
      expect(fence, isNotNull);
      expect(fence!.status, ZfaIdempotencyStatus.inFlight);
    });

    test('a throwing commit under safe releases the lease', () async {
      final inner = InMemoryIdempotencyStorage();
      final store = ZfaIdempotencyStore(
        storage: _ThrowingCommitStorage(inner),
        ownerId: 'worker-1',
      );

      final outcome = await store.executeOnce<int>(
        requestId: 'commit-safe',
        context: context(),
        replayPolicy: ZfaReplayPolicy.safe,
        encode: (v) => <String, Object?>{'v': v},
        decode: (w) => w['v']! as int,
        action: (_) async => const Result<int, AppFailure>.ok(1),
      );

      expect(outcome.errorOrNull!.code, 'idempotency_commit_failed');
      expect(await inner.load('commit-safe'), isNull);
    });

    test('a throwing commit while caching a terminal failure is reported as a commit failure', () async {
      final inner = InMemoryIdempotencyStorage();
      final store = ZfaIdempotencyStore(
        storage: _ThrowingCommitStorage(inner),
        ownerId: 'worker-1',
      );

      final outcome = await store.executeOnce<int>(
        requestId: 'commit-failure-throws',
        context: context(),
        encode: (v) => <String, Object?>{'v': v},
        decode: (w) => w['v']! as int,
        action: (_) async => const Result<int, AppFailure>.err(
          PolicyDeniedFailure.fromTrusted(
            message: 'denied',
            isRetryable: false,
          ),
        ),
      );

      final failure = outcome.errorOrNull!;
      expect(failure, isA<StorageFailure>());
      expect(failure.code, 'idempotency_commit_failed');
      expect(failure.message, contains('while commit'));
    });

    test('a throwing release never masks the typed failure', () async {
      final store = ZfaIdempotencyStore(
        storage: _ThrowingReleaseStorage(InMemoryIdempotencyStorage()),
        ownerId: 'worker-1',
      );

      final outcome = await store.executeOnce<int>(
        requestId: 'release-throws',
        context: context(),
        replayPolicy: ZfaReplayPolicy.safe,
        encode: (v) => <String, Object?>{'v': v},
        decode: (w) => w['v']! as int,
        action: (_) async => throw StateError('action exploded'),
      );

      expect(outcome.isErr, isTrue);
      expect(outcome.errorOrNull, isA<UnexpectedFailure>());
      expect(outcome.errorOrNull!.message, contains('action exploded'));
    });

    test('a throwing release on the retryable path is labelled release, not encode', () async {
      final store = ZfaIdempotencyStore(
        storage: _ThrowingReleaseStorage(InMemoryIdempotencyStorage()),
        ownerId: 'worker-1',
      );

      final outcome = await store.executeOnce<int>(
        requestId: 'retryable-release-throws',
        context: context(),
        encode: (v) => <String, Object?>{'v': v},
        decode: (w) => w['v']! as int,
        action: (_) async => const Result<int, AppFailure>.err(
          NetworkFailure.fromTrusted(
            message: 'carrier gateway 503',
            isRetryable: true,
            code: 'carrier_503',
          ),
        ),
      );

      expect(outcome.isErr, isTrue);
      final failure = outcome.errorOrNull!;
      expect(failure, isA<StorageFailure>());
      expect(failure.code, 'idempotency_release_failed');
      expect(failure.message, contains('while release'));
    });

    test('a throwing release on the retryable path is not attempted twice under safe', () async {
      final storage = _ThrowingReleaseStorage(InMemoryIdempotencyStorage());
      final store = ZfaIdempotencyStore(storage: storage, ownerId: 'worker-1');

      final outcome = await store.executeOnce<int>(
        requestId: 'retryable-release-throws-once',
        context: context(),
        replayPolicy: ZfaReplayPolicy.safe,
        encode: (v) => <String, Object?>{'v': v},
        decode: (w) => w['v']! as int,
        action: (_) async => const Result<int, AppFailure>.err(
          NetworkFailure.fromTrusted(
            message: 'carrier gateway 503',
            isRetryable: true,
            code: 'carrier_503',
          ),
        ),
      );

      // The release boundary was the failing stage: `_abandonAcquired` must
      // not release the lease a second time. On the unfixed tree this is 2.
      expect(storage.releaseCalls, 1);
      expect(outcome.isErr, isTrue);
      final failure = outcome.errorOrNull!;
      expect(failure, isA<StorageFailure>());
      expect(failure.code, 'idempotency_release_failed');
      expect(failure.message, contains('while release'));
    });

    test('a throwing release on the retryable path under unsafe releases once and keeps the fence', () async {
      final storage = _ThrowingReleaseStorage(InMemoryIdempotencyStorage());
      final store = ZfaIdempotencyStore(storage: storage, ownerId: 'worker-1');

      final outcome = await store.executeOnce<int>(
        requestId: 'retryable-release-throws-unsafe',
        context: context(),
        replayPolicy: ZfaReplayPolicy.unsafe,
        encode: (v) => <String, Object?>{'v': v},
        decode: (w) => w['v']! as int,
        action: (_) async => const Result<int, AppFailure>.err(
          NetworkFailure.fromTrusted(
            message: 'carrier gateway 503',
            isRetryable: true,
            code: 'carrier_503',
          ),
        ),
      );

      // Unsafe never releases in `_abandonAcquired`, so the single direct
      // release attempt is the only one; the fix must not change that path.
      expect(storage.releaseCalls, 1);
      expect(outcome.isErr, isTrue);
      final failure = outcome.errorOrNull!;
      expect(failure, isA<StorageFailure>());
      expect(failure.code, 'idempotency_release_failed');
      expect(failure.message, contains('while release'));
    });
    test('rejects a zero leaseDuration in executeOnce before touching the action or storage', () async {
      final store = ZfaIdempotencyStore(storage: storage, ownerId: 'worker-1');

      var actionCalls = 0;
      final outcome = await store.executeOnce<int>(
        requestId: 'zero-lease',
        context: context(),
        leaseDuration: Duration.zero,
        encode: (v) => <String, Object?>{'v': v},
        decode: (w) => w['v']! as int,
        action: (_) async {
          actionCalls++;
          return const Result<int, AppFailure>.ok(1);
        },
      );

      // A zero lease would create an already-expired fence, so the request is
      // refused before the action runs and before anything is written.
      expect(actionCalls, 0, reason: 'the action must not run');
      expect(outcome.isErr, isTrue);
      final failure = outcome.errorOrNull!;
      expect(failure, isA<PolicyDeniedFailure>());
      expect(failure.code, 'idempotency.invalid_lease');
      expect(failure.isRetryable, isFalse);
      expect(await storage.load('zero-lease'), isNull);
    });

    test('rejects a negative leaseDuration in executeOnce before touching the action or storage', () async {
      final store = ZfaIdempotencyStore(storage: storage, ownerId: 'worker-1');

      var actionCalls = 0;
      final outcome = await store.executeOnce<int>(
        requestId: 'negative-lease',
        context: context(),
        leaseDuration: const Duration(seconds: -1),
        encode: (v) => <String, Object?>{'v': v},
        decode: (w) => w['v']! as int,
        action: (_) async {
          actionCalls++;
          return const Result<int, AppFailure>.ok(1);
        },
      );

      expect(actionCalls, 0, reason: 'the action must not run');
      expect(outcome.isErr, isTrue);
      final failure = outcome.errorOrNull!;
      expect(failure, isA<PolicyDeniedFailure>());
      expect(failure.code, 'idempotency.invalid_lease');
      expect(failure.isRetryable, isFalse);
      expect(await storage.load('negative-lease'), isNull);
    });

    test(
      'renewLease throws ArgumentError for a zero or negative leaseDuration',
      () async {
        final store = ZfaIdempotencyStore(
          storage: storage,
          ownerId: 'worker-1',
        );

        // A non-positive lease is a caller error, not a storage result: renewLease
        // throws ArgumentError.value before it touches storage.
        expect(
          () => store.renewLease(
            requestId: 'zero-renew',
            context: context(),
            leaseDuration: Duration.zero,
          ),
          throwsA(
            isA<ArgumentError>().having(
              (e) => e.message,
              'message',
              contains('must be greater than Duration.zero'),
            ),
          ),
        );
        expect(
          () => store.renewLease(
            requestId: 'negative-renew',
            context: context(),
            leaseDuration: const Duration(seconds: -1),
          ),
          throwsA(
            isA<ArgumentError>().having(
              (e) => e.message,
              'message',
              contains('must be greater than Duration.zero'),
            ),
          ),
        );
        expect(await storage.load('zero-renew'), isNull);
        expect(await storage.load('negative-renew'), isNull);
      },
    );

    test('clearFencedUnsafe clears an abandoned unsafe fence owned by another worker and allows takeover', () async {
      final crashed = ZfaIdempotencyStore(
        storage: storage,
        ownerId: 'worker-crashed',
      );
      final operator = ZfaIdempotencyStore(
        storage: storage,
        ownerId: 'operator',
      );
      final recovery = ZfaIdempotencyStore(
        storage: storage,
        ownerId: 'worker-recovery',
      );

      // Worker A dies mid-flight under the unsafe policy: the record stays
      // inFlight as the permanent crash fence, owned by 'worker-crashed'.
      final crashedOutcome = await crashed.executeOnce<String>(
        requestId: 'fenced-transfer',
        context: context(),
        initialPartialOutput: const <String, Object?>{'step': 'dispatched'},
        encode: (v) => <String, Object?>{'tx': v},
        decode: (w) => w['tx']! as String,
        action: (_) async => throw StateError('worker crash mid-transfer'),
      );
      expect(crashedOutcome.isErr, isTrue);
      expect(crashedOutcome.errorOrNull, isA<UnexpectedFailure>());
      final fence = await storage.load('fenced-transfer');
      expect(fence, isNotNull);
      expect(fence!.status, ZfaIdempotencyStatus.inFlight);
      expect(fence.replayPolicy, ZfaReplayPolicy.unsafe);
      expect(fence.ownerId, 'worker-crashed');

      // The operator (a different ownerId) clears the fence after verifying
      // the external side effect out of band.
      final cleared = await operator.clearFencedUnsafe('fenced-transfer');
      expect(cleared.isOk, isTrue);
      expect(cleared.valueOrNull, isTrue);
      expect(await storage.load('fenced-transfer'), isNull);

      // A subsequent executeOnce by a different owner acquires and succeeds.
      var attempts = 0;
      final recovered = await recovery.executeOnce<String>(
        requestId: 'fenced-transfer',
        context: context(),
        encode: (v) => <String, Object?>{'tx': v},
        decode: (w) => w['tx']! as String,
        action: (_) async {
          attempts++;
          return const Result<String, AppFailure>.ok('tx-completed');
        },
      );
      expect(attempts, 1);
      expect(recovered.isOk, isTrue);
      expect(recovered.valueOrNull, 'tx-completed');
    });

    test(
      'clearFencedUnsafe returns Ok(false) when the requestId is unknown',
      () async {
        final operator = ZfaIdempotencyStore(
          storage: storage,
          ownerId: 'operator',
        );

        final cleared = await operator.clearFencedUnsafe('never-seen');
        expect(cleared.isOk, isTrue);
        expect(cleared.valueOrNull, isFalse);
      },
    );

    test(
      'clearFencedUnsafe refuses a committed record and leaves it intact',
      () async {
        final store = ZfaIdempotencyStore(
          storage: storage,
          ownerId: 'worker-1',
        );
        await store.executeOnce<int>(
          requestId: 'committed-req',
          context: context(),
          encode: (v) => <String, Object?>{'v': v},
          decode: (w) => w['v']! as int,
          action: (_) async => const Result<int, AppFailure>.ok(1),
        );
        final operator = ZfaIdempotencyStore(
          storage: storage,
          ownerId: 'operator',
        );

        final cleared = await operator.clearFencedUnsafe('committed-req');
        expect(cleared.isErr, isTrue);
        expect(cleared.errorOrNull, isA<PolicyDeniedFailure>());
        expect(cleared.errorOrNull!.code, 'idempotency.not_fenced_unsafe');
        // The committed record survives the refusal untouched.
        final still = await storage.load('committed-req');
        expect(still, isNotNull);
        expect(still!.status, ZfaIdempotencyStatus.committed);
      },
    );

    test('clearFencedUnsafe refuses an inFlight safe record', () async {
      await storage.tryAcquire(
        ZfaIdempotencyRecord.fromTrusted(
          requestId: 'safe-in-flight',
          ownerId: 'safe-worker',
          leaseExpiresAtMillis: 2000,
          status: ZfaIdempotencyStatus.inFlight,
          replayPolicy: ZfaReplayPolicy.safe,
        ),
        nowMillis: 1000,
      );
      final operator = ZfaIdempotencyStore(
        storage: storage,
        ownerId: 'operator',
      );

      final cleared = await operator.clearFencedUnsafe('safe-in-flight');
      expect(cleared.isErr, isTrue);
      expect(cleared.errorOrNull, isA<PolicyDeniedFailure>());
      expect(cleared.errorOrNull!.code, 'idempotency.not_fenced_unsafe');
      // The safe fence is NOT cleared by the unsafe-fence cleaner.
      expect(await storage.load('safe-in-flight'), isNotNull);
    });

    test('clearFencedUnsafe returns Err (never a raw throw) when storage.load fails', () async {
      final operator = ZfaIdempotencyStore(
        storage: _ThrowingLoadStorage(InMemoryIdempotencyStorage()),
        ownerId: 'operator',
      );

      Object? raw;
      AppFailure? failure;
      try {
        final cleared = await operator.clearFencedUnsafe('load-exploded');
        expect(cleared.isErr, isTrue);
        failure = cleared.errorOrNull;
      } catch (error) {
        raw = error;
      }
      expect(
        raw,
        isNull,
        reason: 'a raw storage exception must not escape clearFencedUnsafe',
      );
      expect(failure, isA<AppFailure>());
    });

    test('clearFencedUnsafe returns Err (never a raw throw) when storage.release fails', () async {
      final inner = InMemoryIdempotencyStorage();
      await inner.tryAcquire(
        ZfaIdempotencyRecord.fromTrusted(
          requestId: 'release-exploded',
          ownerId: 'worker-crashed',
          leaseExpiresAtMillis: 2000,
          status: ZfaIdempotencyStatus.inFlight,
          replayPolicy: ZfaReplayPolicy.unsafe,
        ),
        nowMillis: 1000,
      );
      final operator = ZfaIdempotencyStore(
        storage: _ThrowingReleaseStorage(inner),
        ownerId: 'operator',
      );

      Object? raw;
      AppFailure? failure;
      try {
        final cleared = await operator.clearFencedUnsafe('release-exploded');
        expect(cleared.isErr, isTrue);
        failure = cleared.errorOrNull;
      } catch (error) {
        raw = error;
      }
      expect(
        raw,
        isNull,
        reason: 'a raw storage exception must not escape clearFencedUnsafe',
      );
      expect(failure, isA<AppFailure>());
    });
  });

  group('ZfaIdempotencyStore wire guards & failure codec', () {
    late _MutableClock clock;

    setUp(() {
      clock = _MutableClock(1000);
    });

    ZfaContext context() =>
        ZfaContext.root(traceId: 'trace-codec', clock: clock);

    Future<ZfaIdempotencyStore> committedStore(
      String requestId,
      Map<String, Object?> wireOutput,
    ) async {
      final storage = InMemoryIdempotencyStorage();
      await storage.commit(
        ZfaIdempotencyRecord.fromTrusted(
          requestId: requestId,
          ownerId: 'w1',
          leaseExpiresAtMillis: 5000,
          status: ZfaIdempotencyStatus.committed,
          replayPolicy: ZfaReplayPolicy.unsafe,
          wireOutput: wireOutput,
          completedAtMillis: 1000,
        ),
      );
      return ZfaIdempotencyStore(storage: storage, ownerId: 'w2');
    }

    Future<Result<String, AppFailure>> replay(ZfaIdempotencyStore store) =>
        store.executeOnce<String>(
          requestId: 'req',
          context: context(),
          encode: (v) => <String, Object?>{'v': v},
          decode: (w) => w['v']! as String,
          action: (_) async => const Result<String, AppFailure>.ok('never'),
        );

    test(
      'lease contention with no visible record is a retryable ConflictFailure',
      () async {
        final store = ZfaIdempotencyStore(
          storage: _ContendingStorage(),
          ownerId: 'w1',
        );
        final outcome = await replay(store);
        expect(outcome.isErr, isTrue);
        expect(outcome.errorOrNull, isA<ConflictFailure>());
        expect(outcome.errorOrNull!.code, 'idempotency_contention');
        expect(outcome.errorOrNull!.isRetryable, isTrue);
      },
    );

    test(
      'a committed ok record whose value is not a map fails closed',
      () async {
        final store = await committedStore('req', <String, Object?>{
          'ok': true,
          'value': 'not-a-map',
        });
        final outcome = await replay(store);
        expect(outcome.errorOrNull, isA<StorageFailure>());
        expect(outcome.errorOrNull!.code, 'corrupt_idempotency_value');
        expect(outcome.errorOrNull!.isRetryable, isFalse);
      },
    );

    test(
      'a committed failure record whose failure is not a map fails closed',
      () async {
        final store = await committedStore('req', <String, Object?>{
          'ok': false,
          'failure': 42,
        });
        final outcome = await replay(store);
        expect(outcome.errorOrNull, isA<StorageFailure>());
        expect(outcome.errorOrNull!.code, 'corrupt_idempotency_failure');
        expect(outcome.errorOrNull!.isRetryable, isFalse);
      },
    );

    test('a committed failure the Zorphy decoder rejects fails closed as '
        'StorageFailure carrying the boundary violation', () async {
      final store = await committedStore('req', <String, Object?>{
        'ok': false,
        'failure': <String, Object?>{'kind': 'martian', 'message': '??'},
      });
      final outcome = await replay(store);
      // Never a silently degraded UnexpectedFailure: the sealed answer is
      // unreadable, so the caller learns exactly that, and where.
      final failure = outcome.errorOrNull!;
      expect(failure, isA<StorageFailure>());
      expect(failure.code, 'corrupt_idempotency_failure');
      expect(failure.isRetryable, isFalse);
      expect(failure.message, contains('/kind'));
      expect(failure.message, contains('martian'));
    });

    test(
      'a committed interrupted failure carrying a non-JSON '
      'partialOutput fails closed instead of reaching the serializer',
      () async {
        // The generated decoder casts each partialOutput entry shallowly, so a
        // hand-built record can carry a DateTime; the store's checked decode
        // must reject it at the boundary (appFailureFromWireChecked).
        final wire =
            AppFailure.interrupted(
                message: 'x',
                partialOutput: <String, Object?>{'ok': 1},
              ).toWire()
              ..['partialOutput'] = <String, Object?>{'when': DateTime(2026)};
        final store = await committedStore('req', <String, Object?>{
          'ok': false,
          'failure': wire,
        });

        final outcome = await replay(store);

        final failure = outcome.errorOrNull!;
        expect(failure, isA<StorageFailure>());
        expect(failure.code, 'corrupt_idempotency_failure');
        expect(failure.isRetryable, isFalse);
        expect(failure.message, contains('/partialOutput/when'));
      },
    );

    test('a committed ok record the caller decoder REJECTS fails closed '
        'instead of throwing across the wire', () async {
      final store = await committedStore('req', <String, Object?>{
        'ok': true,
        'value': <String, Object?>{'v': 'ok'},
      });
      // The shape is a Map, so the structural guard passes; the payload is
      // still wrong for this decoder, which a strict generated `fromWire`
      // signals by throwing.
      final outcome = await store.executeOnce<String>(
        requestId: 'req',
        context: context(),
        encode: (v) => <String, Object?>{'v': v},
        decode: (_) => throw const FormatException('bad schema'),
        action: (_) async => const Result<String, AppFailure>.ok('never'),
      );
      expect(outcome.isErr, isTrue);
      expect(outcome.errorOrNull, isA<StorageFailure>());
      expect(outcome.errorOrNull!.code, 'corrupt_idempotency_value');
      expect(outcome.errorOrNull!.isRetryable, isFalse);
      expect(outcome.errorOrNull!.message, contains('bad schema'));
    });

    test('a throwing decodeFailure fails closed as StorageFailure', () async {
      final store = await committedStore('req', <String, Object?>{
        'ok': false,
        'failure': PolicyDeniedFailure.fromTrusted(
          message: 'geo blocked',
          isRetryable: false,
        ).toWire(),
      });

      final outcome = await store.executeOnce<String>(
        requestId: 'req',
        context: context(),
        encode: (v) => <String, Object?>{'v': v},
        decode: (w) => w['v']! as String,
        decodeFailure: (_) => throw StateError('decodeFailure exploded'),
        action: (_) async => const Result<String, AppFailure>.ok('never'),
      );

      final failure = outcome.errorOrNull!;
      expect(failure, isA<StorageFailure>());
      expect(failure.code, 'corrupt_idempotency_failure');
      expect(failure.isRetryable, isFalse);
      expect(failure.message, contains('decodeFailure exploded'));
    });

    final roundTripCases = <String, AppFailure>{
      'interrupted': InterruptedFailure.fromTrusted(
        message: 'cut',
        isRetryable: false,
        requestId: 'req-9',
        partialOutput: const <String, Object?>{'step': 3},
      ),
      'boundary_violation': BoundaryViolationFailure.fromTrusted(
        message: 'bad',
        isRetryable: false,
        violations: const <FieldViolation>[
          FieldViolation(path: 'amount', expected: '> 0', actual: '-1'),
        ],
      ),
      'composite_abort': CompositeAbortFailure.fromTrusted(
        message: 'unwound',
        isRetryable: false,
        attemptedCompensations: 2,
        failures: <AppFailure>[
          TimeoutFailure.fromTrusted(message: 'slow', isRetryable: true),
          NotFoundFailure.fromTrusted(message: 'gone', isRetryable: false),
        ],
      ),
      'conflict': ConflictFailure.fromTrusted(
        message: 'clash',
        isRetryable: false,
      ),
      'not_found': NotFoundFailure.fromTrusted(
        message: 'absent',
        isRetryable: false,
      ),
      'policy_denied': PolicyDeniedFailure.fromTrusted(
        message: 'denied',
        isRetryable: false,
      ),
      'storage': StorageFailure.fromTrusted(
        message: 'disk',
        isRetryable: false,
      ),
      'cancelled': CancelledFailure.fromTrusted(
        message: 'stopped',
        isRetryable: false,
      ),
    };

    group('the committed failure envelope IS the Zorphy AppFailure codec', () {
      // Drives a terminal failure through executeOnce and hands back the
      // record it sealed. The failure MUST be non-retryable: a retryable one
      // is released, never cached (that is the contract under test next door).
      Future<ZfaIdempotencyRecord> committedRecordOf(AppFailure failure) async {
        final storage = InMemoryIdempotencyStorage();
        final store = ZfaIdempotencyStore(storage: storage, ownerId: 'w1');
        await store.executeOnce<String>(
          requestId: 'envelope',
          context: context(),
          encode: (v) => <String, Object?>{'v': v},
          decode: (w) => w['v']! as String,
          action: (_) async {
            expect(failure.isRetryable, isFalse);
            return Result<String, AppFailure>.err(failure);
          },
        );
        final record = await storage.load('envelope');
        expect(record, isNotNull, reason: 'a terminal failure is cached');
        return record!;
      }

      test('stores the failure under "failure" as failure.toWire()', () async {
        final failure = PolicyDeniedFailure.fromTrusted(
          message: 'geo blocked',
          traceId: 'trace-geo',
          code: 'geo_blocked',
          isRetryable: false,
        );
        final record = await committedRecordOf(failure);
        final wire = record.wireOutput!;
        expect(wire['ok'], isFalse);
        expect(wire['failure'], failure.toWire());
        expect(wire['failure'], <String, Object?>{
          'kind': 'policy_denied_failure',
          'message': 'geo blocked',
          'traceId': 'trace-geo',
          'code': 'geo_blocked',
          'isRetryable': false,
        });
        // The store's private codec must not exist alongside the generated
        // one: the same wire read two ways is the drift this pins out.
        expect(wire.containsKey('error'), isFalse);
      });

      test(
        'a failure Zorphy itself wrote replays as the same variant',
        () async {
          // A record persisted by anything that speaks the standard AppFailure
          // codec (AsyncSlice, a generated backend, another store version).
          final failure = AppFailure.fromWire(<String, Object?>{
            'kind': 'policy_denied_failure',
            'message': 'geo blocked',
            'traceId': 'trace-geo',
            'code': 'geo_blocked',
            'isRetryable': false,
          }).getOrThrow();
          final store = await committedStore('req', <String, Object?>{
            'ok': false,
            'failure': failure.toWire(),
          });
          final outcome = await replay(store);
          expect(outcome.errorOrNull, isA<PolicyDeniedFailure>());
          expect(outcome.errorOrNull!.message, 'geo blocked');
          expect(outcome.errorOrNull!.traceId, 'trace-geo');
          expect(outcome.errorOrNull!.code, 'geo_blocked');
          expect(outcome.errorOrNull!.isRetryable, isFalse);
        },
      );

      test('an unreadable failure fails closed as StorageFailure, never as a '
          'silently degraded UnexpectedFailure', () async {
        for (final corrupt in <Map<String, Object?>>[
          <String, Object?>{'ok': false, 'failure': 'not-a-map'},
          <String, Object?>{'ok': false},
          <String, Object?>{
            'ok': false,
            'failure': <String, Object?>{'kind': 'martian', 'message': '??'},
          },
          // The retired private vocabulary: unreadable by the one codec.
          <String, Object?>{
            'ok': false,
            'error': <String, Object?>{'kind': 'policy_denied', 'message': 'x'},
          },
        ]) {
          final store = await committedStore('req', corrupt);
          final outcome = await replay(store);
          expect(
            outcome.errorOrNull,
            isA<StorageFailure>(),
            reason: 'for $corrupt',
          );
          expect(outcome.errorOrNull!.code, 'corrupt_idempotency_failure');
          expect(outcome.errorOrNull!.isRetryable, isFalse);
        }
      });

      test('traceId survives the cache round trip', () async {
        final failure = TimeoutFailure.fromTrusted(
          message: 'slow',
          traceId: 'trace-timeout',
          isRetryable: false,
        );
        final record = await committedRecordOf(failure);
        final storage = InMemoryIdempotencyStorage();
        await storage.commit(record);
        final store = ZfaIdempotencyStore(storage: storage, ownerId: 'w2');
        var reRan = false;
        final outcome = await store.executeOnce<String>(
          requestId: 'envelope',
          context: context(),
          encode: (v) => <String, Object?>{'v': v},
          decode: (w) => w['v']! as String,
          action: (_) async {
            reRan = true;
            return const Result<String, AppFailure>.ok('never');
          },
        );
        expect(reRan, isFalse);
        expect(outcome.errorOrNull, isA<TimeoutFailure>());
        expect(outcome.errorOrNull!.traceId, 'trace-timeout');
      });
    });

    for (final entry in roundTripCases.entries) {
      test(
        'a committed ${entry.key} failure replays as the same variant',
        () async {
          final storage = InMemoryIdempotencyStorage();
          final store = ZfaIdempotencyStore(storage: storage, ownerId: 'w1');
          var executions = 0;
          Future<Result<String, AppFailure>> run() => store.executeOnce<String>(
            requestId: 'rt-${entry.key}',
            context: context(),
            encode: (v) => <String, Object?>{'v': v},
            decode: (w) => w['v']! as String,
            action: (_) async {
              executions++;
              return Result<String, AppFailure>.err(entry.value);
            },
          );

          final first = await run();
          expect(first.errorOrNull!.runtimeType, entry.value.runtimeType);

          final second = await run();
          expect(executions, 1, reason: 'the replay must not re-run action');
          final replayed = second.errorOrNull!;
          expect(replayed.runtimeType, entry.value.runtimeType);
          expect(replayed.message, entry.value.message);
          expect(replayed.code, entry.value.code);
          expect(replayed.isRetryable, entry.value.isRetryable);
          switch (replayed) {
            case InterruptedFailure():
              final original = entry.value as InterruptedFailure;
              expect(replayed.requestId, original.requestId);
              expect(replayed.partialOutput, original.partialOutput);
            case BoundaryViolationFailure():
              final original = entry.value as BoundaryViolationFailure;
              expect(replayed.violations.length, original.violations.length);
              expect(replayed.violations.single.path, 'amount');
              expect(replayed.violations.single.actual, '-1');
            case CompositeAbortFailure():
              final original = entry.value as CompositeAbortFailure;
              expect(
                replayed.attemptedCompensations,
                original.attemptedCompensations,
              );
              expect(
                replayed.failures.map((f) => f.runtimeType),
                original.failures.map((f) => f.runtimeType),
              );
            default:
              break;
          }
        },
      );
    }
  });
}

/// A storage that refuses every acquire yet reports no record: the lease
/// vanished between the failed CAS and the follow-up read (contention).
final class _ContendingStorage implements ZfaIdempotencyStorage {
  @override
  Future<ZfaIdempotencyRecord?> load(String requestId) async => null;

  @override
  Future<bool> tryAcquire(
    ZfaIdempotencyRecord record, {
    required int nowMillis,
  }) async => false;

  @override
  Future<bool> renew({
    required String requestId,
    required String ownerId,
    required int newLeaseExpiresAtMillis,
  }) async => false;

  @override
  Future<void> commit(ZfaIdempotencyRecord record) async {}

  @override
  Future<void> release(String requestId, {required String ownerId}) async {}

  @override
  Future<int> compactExpired({required int beforeMillis}) async => 0;
}

/// Delegates to [inner] but fails every commit: the storage half of the
/// `executeOnce` boundary.
final class _ThrowingCommitStorage implements ZfaIdempotencyStorage {
  _ThrowingCommitStorage(this.inner);

  final ZfaIdempotencyStorage inner;

  @override
  Future<ZfaIdempotencyRecord?> load(String requestId) => inner.load(requestId);

  @override
  Future<bool> tryAcquire(
    ZfaIdempotencyRecord record, {
    required int nowMillis,
  }) => inner.tryAcquire(record, nowMillis: nowMillis);

  @override
  Future<bool> renew({
    required String requestId,
    required String ownerId,
    required int newLeaseExpiresAtMillis,
  }) => inner.renew(
    requestId: requestId,
    ownerId: ownerId,
    newLeaseExpiresAtMillis: newLeaseExpiresAtMillis,
  );

  @override
  Future<void> commit(ZfaIdempotencyRecord record) async =>
      throw StateError('commit exploded');

  @override
  Future<void> release(String requestId, {required String ownerId}) =>
      inner.release(requestId, ownerId: ownerId);

  @override
  Future<int> compactExpired({required int beforeMillis}) =>
      inner.compactExpired(beforeMillis: beforeMillis);
}

/// Delegates to [inner] but fails every release: the release boundary of
/// `executeOnce`.
///
/// Counts release attempts so a regression that releases a second time is
/// visible: the count must stay 1 when the first attempt is the failing stage.
final class _ThrowingReleaseStorage implements ZfaIdempotencyStorage {
  _ThrowingReleaseStorage(this.inner);

  final ZfaIdempotencyStorage inner;
  int releaseCalls = 0;

  @override
  Future<ZfaIdempotencyRecord?> load(String requestId) => inner.load(requestId);

  @override
  Future<bool> tryAcquire(
    ZfaIdempotencyRecord record, {
    required int nowMillis,
  }) => inner.tryAcquire(record, nowMillis: nowMillis);

  @override
  Future<bool> renew({
    required String requestId,
    required String ownerId,
    required int newLeaseExpiresAtMillis,
  }) => inner.renew(
    requestId: requestId,
    ownerId: ownerId,
    newLeaseExpiresAtMillis: newLeaseExpiresAtMillis,
  );

  @override
  Future<void> commit(ZfaIdempotencyRecord record) => inner.commit(record);

  @override
  Future<void> release(String requestId, {required String ownerId}) async {
    releaseCalls++;
    throw StateError('release exploded');
  }

  @override
  Future<int> compactExpired({required int beforeMillis}) =>
      inner.compactExpired(beforeMillis: beforeMillis);
}

/// Delegates to [inner] but fails every load: the load boundary of
/// `clearFencedUnsafe`.
final class _ThrowingLoadStorage implements ZfaIdempotencyStorage {
  _ThrowingLoadStorage(this.inner);

  final ZfaIdempotencyStorage inner;

  @override
  Future<ZfaIdempotencyRecord?> load(String requestId) async =>
      throw StateError('load exploded');

  @override
  Future<bool> tryAcquire(
    ZfaIdempotencyRecord record, {
    required int nowMillis,
  }) => inner.tryAcquire(record, nowMillis: nowMillis);

  @override
  Future<bool> renew({
    required String requestId,
    required String ownerId,
    required int newLeaseExpiresAtMillis,
  }) => inner.renew(
    requestId: requestId,
    ownerId: ownerId,
    newLeaseExpiresAtMillis: newLeaseExpiresAtMillis,
  );

  @override
  Future<void> commit(ZfaIdempotencyRecord record) => inner.commit(record);

  @override
  Future<void> release(String requestId, {required String ownerId}) =>
      inner.release(requestId, ownerId: ownerId);

  @override
  Future<int> compactExpired({required int beforeMillis}) =>
      inner.compactExpired(beforeMillis: beforeMillis);
}
