part of 'background_scheduler_conformance_suite.dart';

extension _ConformanceSuitePlumbing on ZfaBackgroundSchedulerConformanceSuite {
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
