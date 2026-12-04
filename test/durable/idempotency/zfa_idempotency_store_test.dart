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
}

void main() {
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

    test(
      'executes action once, commits wireOutput, and replays cached result across workers',
      () async {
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
      },
    );

    test(
      'enforces strict > lease expiry boundary for ZfaReplayPolicy.safe takeover',
      () async {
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
      },
    );

    test(
      'permanently crash-fences ZfaReplayPolicy.unsafe operations and returns InterruptedFailure with partialOutput',
      () async {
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
        await expectLater(
          () => worker1.executeOnce<String>(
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
          ),
          throwsStateError,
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
      },
    );

    test(
      'releases lease on unhandled exception when ZfaReplayPolicy.safe is specified',
      () async {
        final store = ZfaIdempotencyStore(
          storage: storage,
          ownerId: 'worker-1',
        );

        var attempts = 0;
        await expectLater(
          () => store.executeOnce<int>(
            requestId: 'idempotent-recompute',
            context: context(),
            replayPolicy: ZfaReplayPolicy.safe,
            encode: (v) => <String, Object?>{'total': v},
            decode: (w) => w['total']! as int,
            action: (_) async {
              attempts++;
              throw StateError('transient worker panic');
            },
          ),
          throwsStateError,
        );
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
      },
    );

    test(
      'releases lease on retryable failure (isRetryable == true) so subsequent retry succeeds',
      () async {
        final store = ZfaIdempotencyStore(
          storage: storage,
          ownerId: 'worker-1',
        );

        var attempts = 0;
        Future<Result<String, AppFailure>> submit() =>
            store.executeOnce<String>(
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
      },
    );

    test(
      'commits and replays non-retryable terminal failures (isRetryable == false) without re-executing action',
      () async {
        final store = ZfaIdempotencyStore(
          storage: storage,
          ownerId: 'worker-1',
        );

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
      },
    );

    test(
      'short-circuits with CancelledFailure before acquiring lease when ZfaContext is already cancelled',
      () async {
        final token = CancellationToken()..cancel();
        final store = ZfaIdempotencyStore(
          storage: storage,
          ownerId: 'worker-1',
        );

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
      },
    );

    test(
      'renewLease extends active lease only for owning worker and returns false after commit',
      () async {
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
        expect(
          (await storage.load('long-export'))!.leaseExpiresAtMillis,
          14000,
        );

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
          await worker1.renewLease(
            requestId: 'long-export',
            context: context(),
          ),
          isFalse,
        );
      },
    );

    test(
      'compactOlderThan evicts committed records strictly older than nowMillis - ttl',
      () async {
        final store = ZfaIdempotencyStore(
          storage: storage,
          ownerId: 'worker-1',
        );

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
      },
    );

    test(
      'compactExpired evicts a committed record whose completedAtMillis is null',
      () async {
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
      },
    );

    test(
      'fails closed with StorageFailure when a committed record has missing or corrupt wireOutput',
      () async {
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
      },
    );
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
      'a committed error record whose error is not a map fails closed',
      () async {
        final store = await committedStore('req', <String, Object?>{
          'ok': false,
          'error': 42,
        });
        final outcome = await replay(store);
        expect(outcome.errorOrNull, isA<StorageFailure>());
        expect(outcome.errorOrNull!.code, 'corrupt_idempotency_error');
        expect(outcome.errorOrNull!.isRetryable, isFalse);
      },
    );

    test('an unknown failure kind decodes as UnexpectedFailure', () async {
      final store = await committedStore('req', <String, Object?>{
        'ok': false,
        'error': <String, Object?>{'kind': 'martian', 'message': '??'},
      });
      final outcome = await replay(store);
      expect(outcome.errorOrNull, isA<UnexpectedFailure>());
      expect(outcome.errorOrNull!.message, '??');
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
