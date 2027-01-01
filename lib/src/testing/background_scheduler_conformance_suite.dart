/// The reusable background-scheduler conformance suite every
/// [ZfaBackgroundSchedulerPort] implementation runs.
///
/// An OS-tier adapter drifts silently because nothing exercises it the same
/// way twice: a schedule keyed by task name instead of id, a cancel that
/// leaves a checkpoint behind, a `checkpointedForForeground` run that burns
/// the retry budget until the task is dropped. [ZfaBackgroundSchedulerConformanceSuite]
/// pins those contracts once, in the kernel, and each implementation supplies
/// only the [ZfaBackgroundSchedulerSubject] adapter that knows how to reach it.
///
/// Like the storage conformance suites, this library has zero dependency on
/// `package:test`: [ZfaConformanceHarness] carries the caller's framework, so
/// the same suite runs under `package:test`, `flutter_test` or any other
/// runner.
library;

import 'package:meta/meta.dart';

import '../durable/background/zfa_background_run_outcome.dart';
import '../durable/background/zfa_background_schedule.dart';
import '../durable/background/zfa_background_scheduler_port.dart';
import '../runtime/context/zfa_context.dart';
import '../runtime/failure/app_failure.dart';
import '../runtime/failure/result.dart';
import 'conformance/harness.dart';

/// The background-scheduler conformance checklist, run through a
/// caller-supplied [ZfaConformanceHarness].
@immutable
final class ZfaBackgroundSchedulerConformanceSuite {
  /// Creates the suite for [subject], registering into [harness].
  const ZfaBackgroundSchedulerConformanceSuite({
    required this.harness,
    required this.subject,
  });

  /// The caller's test-framework adapter.
  final ZfaConformanceHarness harness;

  /// The implementation under test.
  final ZfaBackgroundSchedulerSubject subject;

  /// Registers the conformance checks as tests in [harness].
  ///
  /// Every case starts by clearing the shared [subject], so the cases are
  /// independent of each other's leftovers.
  void run() {
    harness.group('ZfaBackgroundScheduler conformance suite', () {
      harness.test('starts with no scheduled tasks', () async {
        await _reset();
        harness.expectEmpty(
          _listed(await subject.listScheduled(_liveContext()), 'listScheduled'),
        );
      });

      harness.test('schedules a periodic task and lists it', () async {
        await _reset();
        final schedule = _schedule('periodic-sync');
        _expectOk(
          await subject.schedulePeriodic(schedule, _liveContext()),
          'schedulePeriodic',
        );
        final listed = _listed(
          await subject.listScheduled(_liveContext()),
          'listScheduled',
        );
        harness.expectHasLength(listed, 1);
        harness.expectEqual(listed.single, schedule);
        harness.expectTrue(listed.single.id == 'periodic-sync');
      });

      harness.test('schedules a one-off task and lists it', () async {
        await _reset();
        final schedule = _schedule('one-off-warmup');
        _expectOk(
          await subject.scheduleOneOff(schedule, _liveContext()),
          'scheduleOneOff',
        );
        final listed = _listed(
          await subject.listScheduled(_liveContext()),
          'listScheduled',
        );
        harness.expectHasLength(listed, 1);
        harness.expectEqual(listed.single, schedule);
        harness.expectTrue(listed.single.id == 'one-off-warmup');
      });

      harness.test('replaces a registration with the same id instead of '
          'duplicating it', () async {
        await _reset();
        _expectOk(
          await subject.schedulePeriodic(
            _schedule('same-id', interval: const Duration(minutes: 15)),
            _liveContext(),
          ),
          'schedulePeriodic(first)',
        );
        _expectOk(
          await subject.schedulePeriodic(
            _schedule('same-id', interval: const Duration(minutes: 30)),
            _liveContext(),
          ),
          'schedulePeriodic(replacement)',
        );
        final listed = _listed(
          await subject.listScheduled(_liveContext()),
          'listScheduled',
        );
        harness.expectHasLength(listed, 1);
        harness.expectEqual(
          listed.single.interval,
          const Duration(minutes: 30),
        );
        // The replacement is cross-kind too: a one-off replaces the periodic
        // registration carrying the same id.
        final oneOff = _schedule('same-id', taskName: 'one-off-warmup');
        _expectOk(
          await subject.scheduleOneOff(oneOff, _liveContext()),
          'scheduleOneOff(replacement)',
        );
        final afterOneOff = _listed(
          await subject.listScheduled(_liveContext()),
          'listScheduled',
        );
        harness.expectHasLength(afterOneOff, 1);
        harness.expectEqual(afterOneOff.single, oneOff);
        harness.expectTrue(afterOneOff.single.taskName == 'one-off-warmup');
      });

      harness.test('lists registrations ordered by id', () async {
        await _reset();
        _expectOk(
          await subject.schedulePeriodic(_schedule('b-task'), _liveContext()),
          'schedulePeriodic(b)',
        );
        _expectOk(
          await subject.schedulePeriodic(_schedule('a-task'), _liveContext()),
          'schedulePeriodic(a)',
        );
        final listed = _listed(
          await subject.listScheduled(_liveContext()),
          'listScheduled',
        );
        harness.expectEqual(
          listed.map((schedule) => schedule.id).toList(),
          <String>['a-task', 'b-task'],
        );
      });

      harness.test('rejects a non-positive periodic interval', () async {
        await _reset();
        for (final interval in <Duration>[
          Duration.zero,
          const Duration(minutes: -1),
        ]) {
          final failure = _expectErr(
            await subject.schedulePeriodic(
              _schedule('bad-interval', interval: interval),
              _liveContext(),
            ),
            'schedulePeriodic($interval)',
          );
          harness.expectTrue(
            failure is PolicyDeniedFailure,
            reason: 'expected PolicyDeniedFailure, got $failure',
          );
        }
        harness.expectEmpty(
          _listed(await subject.listScheduled(_liveContext()), 'listScheduled'),
        );
      });

      harness.test('rejects an empty id or task name', () async {
        await _reset();
        final idFailure = _expectErr(
          await subject.schedulePeriodic(_schedule(''), _liveContext()),
          'schedulePeriodic(empty id)',
        );
        harness.expectTrue(
          idFailure is PolicyDeniedFailure,
          reason: 'expected PolicyDeniedFailure, got $idFailure',
        );
        // Relaxed from an exact prose match: the message wording is not a
        // contract, the denial type is. A non-empty reason is still required.
        harness.expectTrue(
          idFailure.message.isNotEmpty,
          reason: 'a denied schedule should carry a reason',
        );
        final oneOffIdFailure = _expectErr(
          await subject.scheduleOneOff(_schedule(''), _liveContext()),
          'scheduleOneOff(empty id)',
        );
        harness.expectTrue(
          oneOffIdFailure is PolicyDeniedFailure,
          reason: 'expected PolicyDeniedFailure, got $oneOffIdFailure',
        );
        final periodicNameFailure = _expectErr(
          await subject.schedulePeriodic(
            _schedule('named', taskName: ''),
            _liveContext(),
          ),
          'schedulePeriodic(empty taskName)',
        );
        harness.expectTrue(
          periodicNameFailure is PolicyDeniedFailure,
          reason: 'expected PolicyDeniedFailure, got $periodicNameFailure',
        );
        // Relaxed from an exact prose match: the message wording is not a
        // contract, the denial type is. A non-empty reason is still required.
        harness.expectTrue(
          periodicNameFailure.message.isNotEmpty,
          reason: 'a denied schedule should carry a reason',
        );
        final nameFailure = _expectErr(
          await subject.scheduleOneOff(
            _schedule('named', taskName: ''),
            _liveContext(),
          ),
          'scheduleOneOff(empty taskName)',
        );
        harness.expectTrue(
          nameFailure is PolicyDeniedFailure,
          reason: 'expected PolicyDeniedFailure, got $nameFailure',
        );
        harness.expectEmpty(
          _listed(await subject.listScheduled(_liveContext()), 'listScheduled'),
        );
      });

      harness.test('cancels one task and its bookkeeping, idempotently for '
          'an unknown id', () async {
        await _reset();
        const cancelId = 'cancel-me';
        _expectOk(
          await subject.schedulePeriodic(_schedule(cancelId), _liveContext()),
          'schedulePeriodic',
        );
        // The registration is real before its bookkeeping is touched: the
        // listed id drives every ledger below and the cancel itself, so a
        // dropped schedule call fails on `.single` instead of passing an
        // empty-list cancel.
        final registeredId = _listed(
          await subject.listScheduled(_liveContext()),
          'listScheduled',
        ).single.id;
        subject.saveCheckpoint(registeredId, <String, Object?>{'step': 'one'});
        subject.recordRunOutcome(
          registeredId,
          ZfaBackgroundRunOutcome.failedRetryable,
        );
        subject.recordRunOutcome(
          registeredId,
          ZfaBackgroundRunOutcome.checkpointedForForeground,
        );
        // The bookkeeping is real before the cancel: the checkpoint is
        // stored, one retry was burned and the task is parked. A cancel that
        // keys on a different id, or that forgets a ledger, then shows up as
        // a wrong value below instead of a silent pass.
        harness.expectNotNull(subject.checkpointOf(registeredId));
        harness.expectEqual(subject.attemptCountOf(registeredId), 1);
        harness.expectTrue(subject.isParkedForForeground(registeredId));
        _expectOk(await subject.cancel(registeredId, _liveContext()), 'cancel');
        harness.expectEmpty(
          _listed(await subject.listScheduled(_liveContext()), 'listScheduled'),
        );
        harness.expectNull(subject.checkpointOf(registeredId));
        harness.expectEqual(subject.attemptCountOf(registeredId), 0);
        harness.expectFalse(subject.isParkedForForeground(registeredId));
        _expectOk(
          await subject.cancel(cancelId, _liveContext()),
          'cancel(unknown id)',
        );
      });

      harness.test("cancelling one task leaves a 'keep-me' task isolated", () async {
        await _reset();
        const keepId = 'keep-me';
        const doomedId = 'cancel-me';
        _expectOk(
          await subject.schedulePeriodic(_schedule(keepId), _liveContext()),
          'schedulePeriodic(keep-me)',
        );
        _expectOk(
          await subject.schedulePeriodic(_schedule(doomedId), _liveContext()),
          'schedulePeriodic(cancel-me)',
        );
        // Both registrations are real before the cancel: a cancel that keys on
        // the wrong id, or that cancels everything, shows up here instead of
        // passing on an empty-list cancel.
        final before = _listed(
          await subject.listScheduled(_liveContext()),
          'listScheduled',
        );
        harness.expectHasLength(
          before,
          2,
          reason: 'two tasks scheduled before the cancel',
        );
        _expectOk(
          await subject.cancel(doomedId, _liveContext()),
          'cancel(doomedId)',
        );
        final after = _listed(
          await subject.listScheduled(_liveContext()),
          'listScheduled',
        );
        harness.expectHasLength(
          after,
          1,
          reason: "cancelling 'cancel-me' must not cancel 'keep-me'",
        );
        harness.expectEqual(
          after.single.id,
          keepId,
          reason: "the 'keep-me' task must survive a cancel of another task",
        );
        harness.expectEqual(
          after.single.interval,
          const Duration(minutes: 15),
          reason: "the 'keep-me' task must be left untouched",
        );
        // The isolated task is still cancellable on its own.
        _expectOk(
          await subject.cancel(keepId, _liveContext()),
          'cancel(keepId)',
        );
        harness.expectEmpty(
          _listed(await subject.listScheduled(_liveContext()), 'listScheduled'),
        );
      });

      harness.test(
        'cancelAll drops every registration and its bookkeeping',
        () async {
          await _reset();
          const aId = 'all-a';
          const bId = 'all-b';
          _expectOk(
            await subject.schedulePeriodic(_schedule(aId), _liveContext()),
            'schedulePeriodic(a)',
          );
          _expectOk(
            await subject.scheduleOneOff(_schedule(bId), _liveContext()),
            'scheduleOneOff(b)',
          );
          subject.saveCheckpoint(aId, <String, Object?>{'step': 'a'});
          subject.saveCheckpoint(bId, <String, Object?>{'step': 'b'});
          subject.recordRunOutcome(
            aId,
            ZfaBackgroundRunOutcome.failedRetryable,
          );
          subject.recordRunOutcome(
            aId,
            ZfaBackgroundRunOutcome.checkpointedForForeground,
          );
          subject.recordRunOutcome(
            bId,
            ZfaBackgroundRunOutcome.failedRetryable,
          );
          subject.recordRunOutcome(
            bId,
            ZfaBackgroundRunOutcome.checkpointedForForeground,
          );
          // Both registrations, both checkpoints and both retry/park ledgers
          // are real before the sweep: a cancelAll that misses one, or a
          // ledger keyed on a different id, is then a wrong value, not a
          // silent pass.
          harness.expectHasLength(
            _listed(
              await subject.listScheduled(_liveContext()),
              'listScheduled',
            ),
            2,
          );
          harness.expectNotNull(subject.checkpointOf(aId));
          harness.expectNotNull(subject.checkpointOf(bId));
          harness.expectEqual(subject.attemptCountOf(aId), 1);
          harness.expectTrue(subject.isParkedForForeground(aId));
          harness.expectEqual(subject.attemptCountOf(bId), 1);
          harness.expectTrue(subject.isParkedForForeground(bId));
          _expectOk(await subject.cancelAll(_liveContext()), 'cancelAll');
          harness.expectEmpty(
            _listed(
              await subject.listScheduled(_liveContext()),
              'listScheduled',
            ),
          );
          harness.expectNull(subject.checkpointOf(aId));
          harness.expectNull(subject.checkpointOf(bId));
          harness.expectEqual(subject.attemptCountOf(aId), 0);
          harness.expectFalse(subject.isParkedForForeground(aId));
          harness.expectEqual(subject.attemptCountOf(bId), 0);
          harness.expectFalse(subject.isParkedForForeground(bId));
        },
      );

      harness.test('a cancelled context aborts every operation with its '
          'typed failure', () async {
        await _reset();
        final context = _cancelledContext();
        final schedule = _schedule('cancelled');
        _expectCancelled(
          await subject.schedulePeriodic(schedule, context),
          'schedulePeriodic',
        );
        _expectCancelled(
          await subject.scheduleOneOff(schedule, context),
          'scheduleOneOff',
        );
        _expectCancelled(await subject.cancel('cancelled', context), 'cancel');
        _expectCancelled(await subject.cancelAll(context), 'cancelAll');
        _expectCancelled(await subject.listScheduled(context), 'listScheduled');
        // Nothing was registered behind the abort.
        harness.expectEmpty(
          _listed(await subject.listScheduled(_liveContext()), 'listScheduled'),
        );
      });

      harness.test('checkpointedForForeground preserves the checkpoint and '
          'never exhausts retries', () async {
        await _reset();
        const taskId = 'checkpointed-task';
        final payload = <String, Object?>{'step': 'verify'};
        subject.saveCheckpoint(taskId, payload);
        payload['step'] = 'mutated after save';
        for (var run = 0; run < 5; run++) {
          subject.recordRunOutcome(
            taskId,
            ZfaBackgroundRunOutcome.checkpointedForForeground,
          );
        }
        harness.expectEqual(subject.checkpointOf(taskId), <String, Object?>{
          'step': 'verify',
        });
        harness.expectEqual(subject.attemptCountOf(taskId), 0);
        harness.expectTrue(subject.isParkedForForeground(taskId));
      });

      harness.test('saveCheckpoint snapshots nested maps and lists', () async {
        await _reset();
        const taskId = 'nested-snapshot-task';
        final nested = <String, Object?>{'step': 'verify'};
        final steps = <Object?>['open', 1];
        subject.saveCheckpoint(taskId, <String, Object?>{
          'nested': nested,
          'steps': steps,
        });
        nested['step'] = 'mutated after save';
        steps.add('mutated after save');
        // The originals really changed; the snapshot assertions below are
        // then about detachment, not about a mutation that never happened.
        harness.expectTrue(nested['step'] == 'mutated after save');
        harness.expectHasLength(steps, 3);
        final stored = subject.checkpointOf(taskId)!;
        harness.expectEqual(stored['nested'], <String, Object?>{
          'step': 'verify',
        });
        harness.expectEqual(stored['steps'], <Object?>['open', 1]);
      });

      harness.test('a retryable failure after a park PRESERVES the park and '
          'keeps the checkpoint', () async {
        await _reset();
        const taskId = 'parked-task';
        subject.saveCheckpoint(taskId, <String, Object?>{'step': 'resume'});
        subject.recordRunOutcome(
          taskId,
          ZfaBackgroundRunOutcome.checkpointedForForeground,
        );
        harness.expectTrue(subject.isParkedForForeground(taskId));
        subject.recordRunOutcome(
          taskId,
          ZfaBackgroundRunOutcome.failedRetryable,
        );
        // Corrected contract (fix #180, #895): only `completed`/
        // non-preserving outcomes release the park. `failedRetryable`
        // preserves it while burning one attempt and keeping the checkpoint.
        harness.expectTrue(subject.isParkedForForeground(taskId));
        harness.expectEqual(subject.attemptCountOf(taskId), 1);
        harness.expectEqual(subject.checkpointOf(taskId), <String, Object?>{
          'step': 'resume',
        });
      });

      harness.test('requiresUserAuth preserves the checkpoint and never '
          'exhausts retries', () async {
        await _reset();
        const taskId = 'auth-paused-task';
        subject.saveCheckpoint(taskId, <String, Object?>{'step': 'sign-in'});
        for (var run = 0; run < 5; run++) {
          subject.recordRunOutcome(
            taskId,
            ZfaBackgroundRunOutcome.requiresUserAuth,
          );
        }
        harness.expectEqual(subject.checkpointOf(taskId), <String, Object?>{
          'step': 'sign-in',
        });
        harness.expectEqual(subject.attemptCountOf(taskId), 0);
        harness.expectTrue(subject.isParkedForForeground(taskId));
      });

      harness.test('failedRetryable preserves the checkpoint and burns one '
          'retry per run', () async {
        await _reset();
        const taskId = 'retryable-task';
        subject.saveCheckpoint(taskId, <String, Object?>{'step': 'drain'});
        for (var run = 0; run < 3; run++) {
          subject.recordRunOutcome(
            taskId,
            ZfaBackgroundRunOutcome.failedRetryable,
          );
        }
        harness.expectEqual(subject.attemptCountOf(taskId), 3);
        harness.expectEqual(subject.checkpointOf(taskId), <String, Object?>{
          'step': 'drain',
        });
        harness.expectFalse(subject.isParkedForForeground(taskId));
      });

      harness.test('completed releases the checkpoint, the retries and the '
          'park', () async {
        await _reset();
        const taskId = 'completed-task';
        subject.saveCheckpoint(taskId, <String, Object?>{'step': 'last'});
        subject.recordRunOutcome(
          taskId,
          ZfaBackgroundRunOutcome.failedRetryable,
        );
        subject.recordRunOutcome(
          taskId,
          ZfaBackgroundRunOutcome.checkpointedForForeground,
        );
        // The checkpoint, the park and the burned retry are observable before
        // the release: `completed` clearing them cannot hide a run outcome or
        // a save that never happened.
        harness.expectNotNull(subject.checkpointOf(taskId));
        harness.expectTrue(subject.isParkedForForeground(taskId));
        harness.expectEqual(subject.attemptCountOf(taskId), 1);
        subject.recordRunOutcome(taskId, ZfaBackgroundRunOutcome.completed);
        harness.expectNull(subject.checkpointOf(taskId));
        harness.expectEqual(subject.attemptCountOf(taskId), 0);
        harness.expectFalse(subject.isParkedForForeground(taskId));
      });
    });
  }

  ZfaContext _liveContext() => ZfaContext.root();

  ZfaContext _cancelledContext() {
    final context = ZfaContext.root();
    context.cancellation.cancel('cancelled by the conformance suite');
    return context;
  }

  ZfaBackgroundSchedule _schedule(
    String id, {
    String taskName = 'sync-outbox',
    Duration interval = const Duration(minutes: 15),
  }) => ZfaBackgroundSchedule(
    id: id,
    taskName: taskName,
    interval: interval,
    initialDelay: const Duration(seconds: 30),
    requiresNetwork: true,
    backoffPolicy: ZfaBackgroundBackoffPolicy.exponential,
  );

  Future<void> _reset() async {
    _expectOk(await subject.cancelAll(_liveContext()), 'cancelAll(reset)');
  }

  void _expectOk<T>(Result<T, AppFailure> result, String what) {
    harness.expectTrue(
      result.isOk,
      reason: '$what answered Err(${result.errorOrNull})',
    );
  }

  AppFailure _expectErr<T>(Result<T, AppFailure> result, String what) {
    harness.expectTrue(
      result.isErr,
      reason: '$what answered Ok(${result.valueOrNull})',
    );
    return result.errorOrNull!;
  }

  List<ZfaBackgroundSchedule> _listed(
    Result<List<ZfaBackgroundSchedule>, AppFailure> result,
    String what,
  ) {
    harness.expectTrue(
      result.isOk,
      reason: '$what answered Err(${result.errorOrNull})',
    );
    return result.valueOrNull!;
  }

  void _expectCancelled<T>(Result<T, AppFailure> result, String what) {
    final failure = _expectErr(result, '$what(cancelled context)');
    harness.expectTrue(
      failure is CancelledFailure,
      reason: 'expected CancelledFailure, got $failure',
    );
  }
}
