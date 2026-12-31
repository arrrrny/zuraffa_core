import 'dart:async';

import 'package:test/test.dart';
import 'package:zuraffa_core/durable.dart';
import 'package:zuraffa_core/runtime.dart';
import 'package:zuraffa_core/testing.dart';

/// Meta-test for the background-scheduler conformance suite.
///
/// A conformance suite is only real if a broken adapter is rejected: a suite
/// of vacuous checks is equally green, and an adapter that passes every case
/// is a clause the suite does not assert. This test runs the whole suite
/// through a recording harness against (a) the reference adapter, which every
/// case must accept, and (b) an adapter that ignores cancellation — a live
/// `cancel`/`cancelAll` leaves the registration and its checkpoint/retry
/// bookkeeping in place — which must be rejected with `TestFailure` on the
/// cancel-drops-bookkeeping clauses.
///
/// The broken adapter honours a cancelled *context* (it answers the context's
/// typed abort) but never performs the cancellation *request*. The suite uses
/// `cancelAll` as its per-case reset, so an adapter that ignores it also leaves
/// registrations between cases; the suite's negative tests accept such
/// incidental rejections, and the two cancel clauses below are the named ones.
///
/// The recording harness delegates registration and assertion to `package:test`
/// but runs each case itself and records which cases rejected, so one caller
/// can execute a whole suite and collect every rejection without the first
/// aborting the run. `ZfaConformanceHarness` is `final` (the kernel's
/// sealed-by-default rule), so it is constructed here, never implemented.
final class _SuiteRecorder {
  final Map<String, FutureOr<void> Function()> _tests =
      <String, FutureOr<void> Function()>{};
  final List<String> _groupStack = <String>[];

  ZfaConformanceHarness get harness => ZfaConformanceHarness(
    group: (description, body) {
      _groupStack.add(description);
      try {
        body();
      } finally {
        _groupStack.removeLast();
      }
    },
    test: (description, body) {
      final name = '${_groupStack.join(' ')} $description'.trim();
      if (_tests.containsKey(name)) {
        throw StateError('duplicate suite test name: $name');
      }
      _tests[name] = body;
    },
    expectEqual: expect,
    fail: (message) => throw TestFailure(message),
  );

  int get registeredCount => _tests.length;

  /// The names of the suite cases that rejected, executed one by one.
  Future<Set<String>> failures() async {
    final failed = <String>{};
    for (final entry in _tests.entries) {
      try {
        await entry.value();
      } on Object {
        failed.add(entry.key);
      }
    }
    return failed;
  }
}

/// The scheduler suite's cases that pin "cancel drops the registration and its
/// bookkeeping" — the clauses an adapter that ignores cancellation breaks.
const String _cancelOne =
    'ZfaBackgroundScheduler conformance suite cancels one task and its '
    'bookkeeping, idempotently for an unknown id';
const String _cancelAll =
    'ZfaBackgroundScheduler conformance suite cancelAll drops every '
    'registration and its bookkeeping';

/// The number of cases the scheduler suite registers. Pinned on the control run
/// so the recorder cannot pass vacuously by registering nothing. Tracks the
/// suite's live case count — the suite was strengthened past the original 16
/// (cancel isolation, checkpoint, retry/park and auth cases) and the pin
/// follows, so a new suite case cannot slip in unregistered unnoticed.
const int _schedulerCaseCount = 17;

/// The scheduler adapter that ignores cancellation.
///
/// A live `cancel`/`cancelAll` is a no-op on the registration and the
/// checkpoint/retry ledger: the bookkeeping survives the cancel, which is the
/// clause break. The only other behaviour is honouring a cancelled context by
/// answering its typed abort, exactly like the reference adapter — so the
/// suite's cancelled-context handling is not what the rejection attributes to.
final class _IgnoresCancellation implements ZfaBackgroundSchedulerSubject {
  _IgnoresCancellation(this._inner);
  final InMemoryBackgroundScheduler _inner;

  @override
  Future<Result<void, AppFailure>> schedulePeriodic(
    ZfaBackgroundSchedule schedule,
    ZfaContext context,
  ) => _inner.schedulePeriodic(schedule, context);

  @override
  Future<Result<void, AppFailure>> scheduleOneOff(
    ZfaBackgroundSchedule schedule,
    ZfaContext context,
  ) => _inner.scheduleOneOff(schedule, context);

  @override
  Future<Result<void, AppFailure>> cancel(
    String taskId,
    ZfaContext context,
  ) async {
    final abort = context.abortFailure;
    if (abort != null) return Err<void, AppFailure>(abort);
    // The cancellation is ignored: the registration and its bookkeeping stay.
    return const Ok<void, AppFailure>(null);
  }

  @override
  Future<Result<void, AppFailure>> cancelAll(ZfaContext context) async {
    final abort = context.abortFailure;
    if (abort != null) return Err<void, AppFailure>(abort);
    // The cancellation is ignored: every registration and its bookkeeping stay.
    return const Ok<void, AppFailure>(null);
  }

  @override
  Future<Result<List<ZfaBackgroundSchedule>, AppFailure>> listScheduled(
    ZfaContext context,
  ) => _inner.listScheduled(context);

  @override
  void saveCheckpoint(String taskId, Map<String, Object?> payload) =>
      _inner.saveCheckpoint(taskId, payload);

  @override
  Map<String, Object?>? checkpointOf(String taskId) =>
      _inner.checkpointOf(taskId);

  @override
  int attemptCountOf(String taskId) => _inner.attemptCountOf(taskId);

  @override
  bool isParkedForForeground(String taskId) =>
      _inner.isParkedForForeground(taskId);

  @override
  void recordRunOutcome(String taskId, ZfaBackgroundRunOutcome outcome) =>
      _inner.recordRunOutcome(taskId, outcome);
}

void main() {
  test('conformance suite passes against valid scheduler and fails when '
      'adapter ignores cancellation', () async {
    // Control: the reference adapter is accepted by every registered case, so
    // the recorder itself is not spuriously rejecting and the rejection below
    // is attributable to the broken clause and not to the harness. The case
    // count is pinned so the control cannot pass vacuously by registering
    // nothing.
    final control = _SuiteRecorder();
    ZfaBackgroundSchedulerConformanceSuite(
      harness: control.harness,
      subject: InMemoryBackgroundScheduler(),
    ).run();
    expect(control.registeredCount, _schedulerCaseCount);
    final controlFailures = await control.failures();
    expect(
      controlFailures,
      isEmpty,
      reason: 'the suite rejected the valid InMemoryBackgroundScheduler',
    );

    // Meta-RED: the adapter that ignores cancellation is rejected — the
    // conformance helper threw `TestFailure` on the cancel-drops-bookkeeping
    // clauses. A cancel that leaves the registration and its ledger behind
    // cannot survive the suite's post-cancel assertions.
    final broken = _SuiteRecorder();
    ZfaBackgroundSchedulerConformanceSuite(
      harness: broken.harness,
      subject: _IgnoresCancellation(InMemoryBackgroundScheduler()),
    ).run();
    expect(broken.registeredCount, _schedulerCaseCount);
    final brokenFailures = await broken.failures();
    expect(
      brokenFailures,
      contains(_cancelOne),
      reason:
          'the suite ACCEPTED an adapter that ignores cancellation in '
          '"$_cancelOne" — the clause it breaks is not asserted there',
    );
    expect(
      brokenFailures,
      contains(_cancelAll),
      reason:
          'the suite ACCEPTED an adapter that ignores cancellation in '
          '"$_cancelAll" — the clause it breaks is not asserted there',
    );
    expect(
      brokenFailures,
      isNotEmpty,
      reason:
          'the suite ACCEPTED an adapter that ignores cancellation — the '
          'suite has no teeth',
    );
  });
}
