import 'dart:async';

import 'package:test/test.dart';

import 'package:zuraffa_core/durable.dart';
import 'package:zuraffa_core/runtime.dart';

/// The owner these fixtures lease their tasks as.
const String _owner = 'runner-owner';

/// One durable task with a single phase whose body is [execute]: the phase
/// runtime under test is the one the runner binds for it.
ZfaTask<int, int> _task({
  required Future<Result<int, AppFailure>> Function(ZfaPhaseRuntime runtime)
  execute,
}) => ZfaTask<int, int>(
  name: 'PhaseLeaseRenewal',
  version: 1,
  input: 1,
  extractIdentity: (input) => <String, Object?>{'n': input},
  encodeInitialInput: (input) => <String, Object?>{'n': input},
  decodeFinalOutput: (wire) => wire['n']! as int,
  phases: <ZfaTaskPhase<Object?, Object?>>[
    ZfaTaskPhase<int, int>(
      name: 'longPhase',
      decodeInput: (wire) => wire['n']! as int,
      encodeInput: (input) => <String, Object?>{'n': input},
      decodeOutput: (wire) => wire['n']! as int,
      encodeOutput: (output) => <String, Object?>{'n': output},
      execute: (input, runtime) => execute(runtime),
    ),
  ],
);

/// Holds the real event loop for [total] in [step] slices while advancing the
/// virtual clock with it: lease arithmetic reads the context clock, so the
/// simulated instant has to move with the wall time the renewal cadence runs
/// on.
Future<void> _workFor(
  ZfaVirtualClock clock,
  Duration total, {
  Duration step = const Duration(milliseconds: 50),
}) async {
  var elapsed = Duration.zero;
  while (elapsed < total) {
    await Future<void>.delayed(step);
    clock.advance(step);
    elapsed += step;
  }
}

/// A timer created during a run, with the duration it was scheduled for.
typedef _CapturedTimer = ({Duration duration, Timer timer});

/// Runs [task] inside a zone that records every timer it creates, so a test
/// can prove the renewal timer was scheduled AND is cancelled on every ending.
Future<({Result<int, AppFailure> result, List<_CapturedTimer> timers})>
_runCapturingTimers(
  ZfaTaskRunner runner,
  ZfaTask<int, int> task,
  ZfaContext context,
) async {
  final timers = <_CapturedTimer>[];
  late Result<int, AppFailure> result;
  await runZoned(
    () async {
      result = await runner.runOrResume(task, context);
    },
    zoneSpecification: ZoneSpecification(
      createTimer: (self, parent, zone, duration, callback) {
        final timer = parent.createTimer(zone, duration, callback);
        timers.add((duration: duration, timer: timer));
        return timer;
      },
    ),
  );
  return (result: result, timers: timers);
}

/// The renewal timer ran (one was scheduled at [interval]) and nothing is
/// still pending: a leaked timer would still be active after the work ended.
void _expectNoRenewalTimerLeft(List<_CapturedTimer> timers, Duration interval) {
  expect(
    timers.where((captured) => captured.duration == interval),
    isNotEmpty,
    reason: 'the renewal timer must actually have been scheduled',
  );
  expect(
    timers.where((captured) => captured.timer.isActive),
    isEmpty,
    reason: 'every renewal timer is cancelled when the work ends',
  );
}

/// Storage whose lease renewal can be made to throw once or held open until
/// the test releases it: a backend fault during a renewal must read as a lost
/// lease, and a refusal released after the work ended must still be seen.
final class _ControlledRenewStorage implements ZfaTaskStorage {
  _ControlledRenewStorage(this._inner);

  final ZfaTaskStorage _inner;

  bool throwOnRenew = false;

  /// A renewal that enters while this is pending waits for it to complete.
  Completer<void>? holdRenewal;

  /// Completed when a renewal is waiting on [holdRenewal].
  final Completer<void> renewalEntered = Completer<void>();

  /// Whether the held renewal answers false once [holdRenewal] completes.
  bool refuseHeldRenewal = false;

  @override
  Future<void> upsertTask(ZfaTaskRecord record) => _inner.upsertTask(record);

  @override
  Future<ZfaTaskRecord?> loadTask(String taskId) => _inner.loadTask(taskId);

  @override
  Future<bool> tryAcquire(ZfaTaskRecord candidate, {required int nowMillis}) =>
      _inner.tryAcquire(candidate, nowMillis: nowMillis);

  @override
  Future<bool> renewLease({
    required String taskId,
    required String ownerId,
    required int newLeaseExpiresAtMillis,
  }) async {
    if (throwOnRenew) {
      throwOnRenew = false;
      throw StateError('lease backend unavailable');
    }
    final held = holdRenewal;
    if (held != null) {
      if (!renewalEntered.isCompleted) renewalEntered.complete();
      await held.future;
      if (refuseHeldRenewal) return false;
    }
    return _inner.renewLease(
      taskId: taskId,
      ownerId: ownerId,
      newLeaseExpiresAtMillis: newLeaseExpiresAtMillis,
    );
  }

  @override
  Future<bool> updateTaskStatus(
    String taskId,
    ZfaTaskStatus status, {
    required String ownerId,
  }) => _inner.updateTaskStatus(taskId, status, ownerId: ownerId);

  @override
  Future<List<ZfaTaskRecord>> listIncompleteTasks() =>
      _inner.listIncompleteTasks();

  @override
  Future<List<ZfaTaskRecord>> listDueTasks(int nowMillis) =>
      _inner.listDueTasks(nowMillis);

  @override
  Future<bool> recordAttempt({
    required String taskId,
    required String ownerId,
    required int attemptCount,
    required int? nextAttemptAtMillis,
    required Map<String, Object?> lastFailure,
    required int updatedAtMillis,
  }) => _inner.recordAttempt(
    taskId: taskId,
    ownerId: ownerId,
    attemptCount: attemptCount,
    nextAttemptAtMillis: nextAttemptAtMillis,
    lastFailure: lastFailure,
    updatedAtMillis: updatedAtMillis,
  );

  @override
  Future<bool> saveCheckpoint(
    ZfaTaskCheckpoint checkpoint, {
    required String ownerId,
  }) => _inner.saveCheckpoint(checkpoint, ownerId: ownerId);

  @override
  Future<List<ZfaTaskCheckpoint>> loadCheckpoints(String taskId) =>
      _inner.loadCheckpoints(taskId);

  @override
  Future<void> compactCompletedBefore(int maxRetainedCompleted) =>
      _inner.compactCompletedBefore(maxRetainedCompleted);
}

void main() {
  group('the phase renewal cadence', () {
    test('defaults to half the lease, clamped to a floor', () {
      expect(
        ZfaTaskRunner.minLeaseRenewalInterval,
        const Duration(milliseconds: 10),
      );
      expect(
        ZfaTaskRunner.phaseLeaseRenewalInterval(const Duration(seconds: 30)),
        const Duration(seconds: 15),
      );
      expect(
        ZfaTaskRunner.phaseLeaseRenewalInterval(
          const Duration(milliseconds: 4),
        ),
        ZfaTaskRunner.minLeaseRenewalInterval,
        reason: 'a lease shorter than the floor must not become a busy timer',
      );
      expect(
        ZfaTaskRunner.phaseLeaseRenewalInterval(Duration.zero),
        ZfaTaskRunner.minLeaseRenewalInterval,
      );
    });
  });

  group('withLeaseRenewal', () {
    test(
      'a phase longer than two leases renews and commits its checkpoint',
      () async {
        final storage = InMemoryTaskStorage();
        final clock = ZfaVirtualClock(1000);
        final runner = ZfaTaskRunner(
          storage: storage,
          ownerId: _owner,
          leaseDuration: const Duration(milliseconds: 120),
        );
        int? leaseAtStart;
        int? leaseAtEnd;
        var observedExtensions = 0;
        late String taskId;

        final task = _task(
          execute: (runtime) {
            taskId = runtime.taskId;
            return runtime.withLeaseRenewal<int>(() async {
              leaseAtStart = (await storage.loadTask(runtime.taskId))!
                  .leaseExpiresAtMillis;
              var previous = leaseAtStart!;
              for (var i = 0; i < 8; i++) {
                await Future<void>.delayed(const Duration(milliseconds: 50));
                clock.advance(const Duration(milliseconds: 50));
                final extended = (await storage.loadTask(runtime.taskId))!
                    .leaseExpiresAtMillis;
                if (extended > previous) {
                  observedExtensions++;
                  previous = extended;
                }
              }
              leaseAtEnd = (await storage.loadTask(runtime.taskId))!
                  .leaseExpiresAtMillis;
              return Result<int, AppFailure>.ok(42);
            });
          },
        );

        final result = await runner.runOrResume(
          task,
          ZfaContext.root(clock: clock),
        );

        expect(result.valueOrNull, 42);
        expect(leaseAtEnd, greaterThan(leaseAtStart!));
        expect(
          observedExtensions,
          greaterThanOrEqualTo(2),
          reason: 'the work spans 400ms, more than three 120ms leases',
        );
        expect(
          (await storage.loadTask(taskId))!.status,
          ZfaTaskStatus.completed,
        );
        final checkpoint = (await storage.loadCheckpoints(taskId)).single;
        expect(checkpoint.phaseName, 'longPhase');
        expect(checkpoint.status, ZfaCheckpointStatus.committed);
        expect(checkpoint.wireOutput, <String, Object?>{'n': 42});
      },
    );

    test('an explicit interval overrides the default cadence', () async {
      final storage = InMemoryTaskStorage();
      final clock = ZfaVirtualClock(2000);
      final runner = ZfaTaskRunner(
        storage: storage,
        ownerId: _owner,
        leaseDuration: const Duration(seconds: 1),
      );
      int? leaseAtStart;
      int? leaseAtEnd;

      final task = _task(
        execute: (runtime) => runtime.withLeaseRenewal<int>(() async {
          leaseAtStart = (await storage.loadTask(runtime.taskId))!
              .leaseExpiresAtMillis;
          await _workFor(clock, const Duration(milliseconds: 200));
          leaseAtEnd = (await storage.loadTask(runtime.taskId))!
              .leaseExpiresAtMillis;
          return Result<int, AppFailure>.ok(1);
        }, interval: const Duration(milliseconds: 30)),
      );

      final result = await runner.runOrResume(
        task,
        ZfaContext.root(clock: clock),
      );

      expect(result.valueOrNull, 1);
      expect(
        leaseAtEnd,
        greaterThan(leaseAtStart!),
        reason: 'the default half-second cadence would not fire inside 200ms',
      );
    });

    test('an explicit interval is clamped to the busy-timer floor', () async {
      final runner = ZfaTaskRunner(
        storage: InMemoryTaskStorage(),
        ownerId: _owner,
        leaseDuration: const Duration(milliseconds: 100),
      );

      final run = await _runCapturingTimers(
        runner,
        _task(
          execute: (runtime) => runtime.withLeaseRenewal<int>(() async {
            await Future<void>.delayed(const Duration(milliseconds: 60));
            return Result<int, AppFailure>.ok(1);
          }, interval: Duration.zero),
        ),
        ZfaContext.root(clock: ZfaVirtualClock(6000)),
      );

      expect(run.result.valueOrNull, 1);
      expect(
        run.timers.where(
          (captured) =>
              captured.duration < ZfaTaskRunner.minLeaseRenewalInterval,
        ),
        isEmpty,
        reason: 'a zero explicit interval must not spin zero-delay timers',
      );
      _expectNoRenewalTimerLeft(
        run.timers,
        ZfaTaskRunner.minLeaseRenewalInterval,
      );
    });

    test(
      'a refused renewal returns the typed lease-superseded failure',
      () async {
        final storage = InMemoryTaskStorage();
        final clock = ZfaVirtualClock(3000);
        final runner = ZfaTaskRunner(
          storage: storage,
          ownerId: _owner,
          leaseDuration: const Duration(milliseconds: 100),
        );
        Result<int, AppFailure>? observed;

        final task = _task(
          execute: (runtime) async {
            observed = await runtime.withLeaseRenewal<int>(() async {
              // A terminal record has no renew-able lease: every renewal now
              // answers false, and the answer must be the typed conflict, not
              // the work's Ok.
              await storage.updateTaskStatus(
                runtime.taskId,
                ZfaTaskStatus.failed,
                ownerId: _owner,
              );
              await Future<void>.delayed(const Duration(milliseconds: 160));
              return Result<int, AppFailure>.ok(7);
            });
            return observed!;
          },
        );

        final outcome = await runner.runOrResume(
          task,
          ZfaContext.root(clock: clock),
        );

        expect(observed, isNotNull);
        expect(observed!.isErr, isTrue);
        expect(observed!.errorOrNull, isA<ConflictFailure>());
        expect(observed!.errorOrNull!.code, 'task_lease_superseded');
        expect(observed!.errorOrNull!.message, contains('no longer leased'));
        expect(observed!.errorOrNull!.message, contains(_owner));
        expect(outcome.isErr, isTrue);
        expect(outcome.errorOrNull!.code, 'task_lease_superseded');
      },
    );

    test('a throwing renewal is a lost lease, not an escaping error', () async {
      final storage = _ControlledRenewStorage(InMemoryTaskStorage());
      final clock = ZfaVirtualClock(4000);
      final runner = ZfaTaskRunner(
        storage: storage,
        ownerId: _owner,
        leaseDuration: const Duration(milliseconds: 100),
      );
      Result<int, AppFailure>? observed;

      final task = _task(
        execute: (runtime) async {
          observed = await runtime.withLeaseRenewal<int>(() async {
            storage.throwOnRenew = true;
            await Future<void>.delayed(const Duration(milliseconds: 160));
            return Result<int, AppFailure>.ok(9);
          });
          return observed!;
        },
      );

      final outcome = await runner.runOrResume(
        task,
        ZfaContext.root(clock: clock),
      );

      expect(observed!.isErr, isTrue);
      expect(observed!.errorOrNull!.code, 'task_lease_superseded');
      expect(outcome.isErr, isTrue);
    });

    test(
      'a refusal that lands after the work finishes cannot commit',
      () async {
        final storage = _ControlledRenewStorage(InMemoryTaskStorage());
        final clock = ZfaVirtualClock(6000);
        final runner = ZfaTaskRunner(
          storage: storage,
          ownerId: _owner,
          leaseDuration: const Duration(milliseconds: 100),
        );
        storage.refuseHeldRenewal = true;
        final workFinished = Completer<void>();
        late String taskId;

        final task = _task(
          execute: (runtime) async {
            taskId = runtime.taskId;
            return runtime.withLeaseRenewal<int>(() async {
              // Held from inside the work: the runner's own pre-phase
              // renewal must not wait on the gate.
              storage.holdRenewal = Completer<void>();
              // Returns while the first renewal is still awaiting storage:
              // its refusal resolves only after the work is over.
              await storage.renewalEntered.future;
              workFinished.complete();
              return Result<int, AppFailure>.ok(42);
            });
          },
        );

        final run = runner.runOrResume(task, ZfaContext.root(clock: clock));
        await workFinished.future;
        // Let the helper's post-work path run before the refusal resolves:
        // without awaiting the in-flight renewal it returns the work's Ok
        // here, and the runner commits the checkpoint.
        await Future<void>.delayed(Duration.zero);
        storage.holdRenewal!.complete();

        final outcome = await run;
        expect(outcome.isErr, isTrue);
        expect(outcome.errorOrNull!.code, 'task_lease_superseded');
        final committed = (await storage.loadCheckpoints(taskId)).where(
          (checkpoint) => checkpoint.status == ZfaCheckpointStatus.committed,
        );
        expect(committed, isEmpty);
        expect(
          (await storage.loadTask(taskId))!.status,
          isNot(ZfaTaskStatus.completed),
        );
      },
    );
  });

  group('no renewal timer outlives the work', () {
    const lease = Duration(milliseconds: 100);
    final interval = ZfaTaskRunner.phaseLeaseRenewalInterval(lease);

    test('when the work throws', () async {
      final runner = ZfaTaskRunner(
        storage: InMemoryTaskStorage(),
        ownerId: _owner,
        leaseDuration: lease,
      );
      final run = await _runCapturingTimers(
        runner,
        _task(
          execute: (runtime) => runtime.withLeaseRenewal<int>(() async {
            await Future<void>.delayed(const Duration(milliseconds: 130));
            throw StateError('work exploded');
          }),
        ),
        ZfaContext.root(clock: ZfaVirtualClock(5000)),
      );

      expect(run.result.isErr, isTrue);
      expect(run.result.errorOrNull!.message, contains('work exploded'));
      _expectNoRenewalTimerLeft(run.timers, interval);
    });

    test('when the work returns Err', () async {
      final runner = ZfaTaskRunner(
        storage: InMemoryTaskStorage(),
        ownerId: _owner,
        leaseDuration: lease,
      );
      final run = await _runCapturingTimers(
        runner,
        _task(
          execute: (runtime) => runtime.withLeaseRenewal<int>(() async {
            await Future<void>.delayed(const Duration(milliseconds: 130));
            return Result<int, AppFailure>.err(
              NetworkFailure.fromTrusted(
                message: 'work unavailable',
                isRetryable: true,
              ),
            );
          }),
        ),
        ZfaContext.root(clock: ZfaVirtualClock(5000)),
      );

      expect(run.result.isErr, isTrue);
      expect(run.result.errorOrNull, isA<NetworkFailure>());
      _expectNoRenewalTimerLeft(run.timers, interval);
    });

    test('when the context is cancelled', () async {
      final token = CancellationToken();
      final runner = ZfaTaskRunner(
        storage: InMemoryTaskStorage(),
        ownerId: _owner,
        leaseDuration: lease,
      );
      final run = await _runCapturingTimers(
        runner,
        _task(
          execute: (runtime) => runtime.withLeaseRenewal<int>(() async {
            await Future<void>.delayed(const Duration(milliseconds: 60));
            token.cancel('operator cancelled');
            await Future<void>.delayed(const Duration(milliseconds: 70));
            runtime.context.throwIfCancelled();
            return Result<int, AppFailure>.ok(1);
          }),
        ),
        ZfaContext.root(clock: ZfaVirtualClock(5000), cancellation: token),
      );

      expect(run.result.isErr, isTrue);
      expect(run.result.errorOrNull!.message, contains('cancelled'));
      _expectNoRenewalTimerLeft(run.timers, interval);
    });
  });
}
