import 'package:zuraffa_core/runtime.dart';

import 'zfa_background_run_outcome.dart';
import 'zfa_background_schedule.dart';

/// The OS-tier background wakeup seam (Layer 1).
///
/// [ZfaBackgroundUseCase] runs in process, while the isolate is alive; it is
/// not an OS-terminated-app scheduler. This port is the closed-app seam an
/// application implements over Android `WorkManager`, iOS
/// `BGAppRefreshTask`/`BGProcessingTask`, macOS
/// `NSBackgroundActivityScheduler`, or a desktop equivalent, with zero Flutter
/// or platform plugin dependencies in the kernel.
///
/// Every method takes the ambient [ZfaContext] as its last argument and
/// answers `Err` with the context's typed abort (cancellation, deadline or
/// budget) instead of throwing, matching the kernel's use-case guarantee.
///
/// The contract every implementation must honor, and that
/// `ZfaBackgroundSchedulerConformanceSuite` proves:
///
/// - a schedule is keyed by [ZfaBackgroundSchedule.id]: registering an
///   existing id replaces it. Wherever a method (or the checkpoint ledger)
///   names a `taskId`, it is that [ZfaBackgroundSchedule.id] of the
///   registration, never [ZfaBackgroundSchedule.taskName];
/// - [schedulePeriodic] rejects a non-positive [ZfaBackgroundSchedule.interval],
///   and both schedule methods reject an empty id or task name, with a
///   `PolicyDeniedFailure`;
/// - [cancel] is idempotent: cancelling an unknown task id is a success, and
///   cancelling a known one also drops its checkpoint and retry bookkeeping;
/// - [cancelAll] drops every registration and its bookkeeping;
/// - [listScheduled] answers the registrations ordered by id.
abstract interface class ZfaBackgroundSchedulerPort {
  /// Registers [schedule] as a periodic wakeup, replacing an existing
  /// registration with the same id.
  Future<Result<void, AppFailure>> schedulePeriodic(
    ZfaBackgroundSchedule schedule,
    ZfaContext context,
  );

  /// Registers [schedule] as a single wakeup, replacing an existing
  /// registration with the same id. [ZfaBackgroundSchedule.interval] is
  /// ignored.
  Future<Result<void, AppFailure>> scheduleOneOff(
    ZfaBackgroundSchedule schedule,
    ZfaContext context,
  );

  /// Cancels [taskId]'s registration and bookkeeping; an unknown id succeeds.
  ///
  /// [taskId] is the [ZfaBackgroundSchedule.id] of the registration.
  Future<Result<void, AppFailure>> cancel(String taskId, ZfaContext context);

  /// Cancels every registration and its bookkeeping.
  Future<Result<void, AppFailure>> cancelAll(ZfaContext context);

  /// Lists the current registrations, ordered by id.
  Future<Result<List<ZfaBackgroundSchedule>, AppFailure>> listScheduled(
    ZfaContext context,
  );
}

/// The two-tier checkpoint bookkeeping a background scheduler keeps beside its
/// port.
///
/// The OS reports a [ZfaBackgroundRunOutcome] after a wakeup; this ledger is
/// what the application's durable state does with it. Kept separate from
/// [ZfaBackgroundSchedulerPort] because the port is the OS-facing scheduling
/// seam while this is the checkpoint seam the foreground tier resumes from.
///
/// A checkpoint-preserving outcome never exhausts the retry budget, no matter
/// how many times it repeats: that is the semantic that keeps a task parked in
/// `checkpointedForForeground` or `requiresUserAuth` resumable instead of
/// being dropped as a failed task.
///
/// Every `taskId` here is the [ZfaBackgroundSchedule.id] of the registration
/// it belongs to, never [ZfaBackgroundSchedule.taskName].
abstract interface class ZfaBackgroundCheckpointLedger {
  /// Persists [payload] as [taskId]'s checkpoint.
  ///
  /// The payload is snapshotted: the map and its nested string-keyed maps and
  /// lists are copied read-only, so a caller mutating them afterwards does not
  /// change what the ledger holds. Opaque values are held by reference.
  void saveCheckpoint(String taskId, Map<String, Object?> payload);

  /// The last checkpoint [taskId] persisted, or `null` when it has none.
  Map<String, Object?>? checkpointOf(String taskId);

  /// How many retryable attempts [taskId] has consumed; `0` when unknown.
  int attemptCountOf(String taskId);

  /// Whether [taskId] is parked until a foreground open.
  bool isParkedForForeground(String taskId);

  /// Applies one run [outcome] to [taskId]'s checkpoint and retry budget.
  ///
  /// A checkpoint-preserving outcome keeps the checkpoint, and only an
  /// outcome that consumes the retry budget raises [attemptCountOf]. The
  /// parking outcomes mark the task for the foreground tier; any other
  /// outcome releases that park, and [completed] releases the checkpoint and
  /// the attempts with it.
  void recordRunOutcome(String taskId, ZfaBackgroundRunOutcome outcome);
}

/// The combined seam a background scheduler supplies to the conformance
/// suite: the scheduling port plus the checkpoint ledger it keeps.
///
/// An OS adapter that delegates checkpointing elsewhere implements
/// [ZfaBackgroundSchedulerPort] alone; this interface is for an adapter the
/// suite can prove end to end.
abstract interface class ZfaBackgroundSchedulerSubject
    implements ZfaBackgroundSchedulerPort, ZfaBackgroundCheckpointLedger {}
