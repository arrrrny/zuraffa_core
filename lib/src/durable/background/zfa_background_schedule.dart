import 'package:zorphy_annotation/zorphy_annotation.dart';

part 'zfa_background_schedule.zorphy.dart';

/// How a background scheduler spaces retries after a
/// [ZfaBackgroundRunOutcome.failedRetryable] run.
///
/// Layer 1 computes no wall-clock delay itself: the OS scheduler owns the
/// wakeup, so the policy is a declaration the OS-tier adapter reads when it
/// places the next attempt.
enum ZfaBackgroundBackoffPolicy {
  /// Retry at the schedule's own cadence, with no extra delay.
  none,

  /// Grow the delay linearly with the attempt number.
  linear,

  /// Double the delay per attempt.
  exponential,
}

/// One registered background wakeup: what to run, how often, and under which
/// device conditions.
///
/// A [ZorphyValue], so it crosses a wire or persistence boundary through the
/// generated codec instead of a hand-rolled one. [interval] is the periodic
/// cadence; [ZfaBackgroundSchedulerPort.scheduleOneOff] ignores it, and
/// [ZfaBackgroundSchedulerPort.schedulePeriodic] rejects a non-positive one.
///
/// The requirement flags are the OS scheduler's constraints, not kernel
/// behavior: a port implementation hands them to WorkManager /
/// BGProcessingTask / NSBackgroundActivityScheduler, which decide whether the
/// device state permits the wakeup.
@ZorphyValue()
@immutable
class $ZfaBackgroundSchedule {
  /// Stable identity of this registration: scheduling an existing [id]
  /// replaces it instead of adding a second wakeup.
  final String id;

  /// The task the wakeup runs.
  final String taskName;

  /// Period between periodic wakeups.
  final Duration interval;

  /// Delay before the first wakeup.
  final Duration initialDelay;

  /// Whether the wakeup needs network connectivity.
  final bool requiresNetwork;

  /// Whether the wakeup needs an unmetered connection.
  final bool requiresUnmetered;

  /// Whether the wakeup needs the device to be charging.
  final bool requiresCharging;

  /// The retry curve the OS-tier adapter applies after a retryable failure.
  final ZfaBackgroundBackoffPolicy backoffPolicy;

  const $ZfaBackgroundSchedule({
    required this.id,
    required this.taskName,
    required this.interval,
    this.initialDelay = Duration.zero,
    this.requiresNetwork = false,
    this.requiresUnmetered = false,
    this.requiresCharging = false,
    this.backoffPolicy = ZfaBackgroundBackoffPolicy.none,
  });
}
