import 'package:zorphy_annotation/zorphy_annotation.dart';

part 'zfa_task_checkpoint.zorphy.dart';

/// Where a durable task stands.
///
/// [compensationFailed] is deliberately **non-terminal**: at least one
/// compensation of the reverse sweep failed, so the task's side effects are
/// half-undone and the task must be revisited — `listIncompleteTasks` returns
/// it and `ZfaTaskRunner.resumeAll` re-enters only the compensation, never the
/// phases.
enum ZfaTaskStatus {
  running,
  aborting,
  completed,
  failed,
  aborted,
  compensationFailed,

  /// A retryable attempt failed and the next one is scheduled: the task is
  /// parked with its committed checkpoints intact (no compensation ran), and
  /// `ZfaTaskRecord.nextAttemptAtMillis` says when it is due again.
  ///
  /// Deliberately **non-terminal**: `listIncompleteTasks` returns it, a
  /// recovery sweep skips it while it is not due, and `resumeDue` re-enters it
  /// once it is.
  waiting,
}

/// Where a single phase checkpoint stands.
///
/// [compensated] marks a phase whose compensation already succeeded: the
/// checkpoint keeps its `wireInput`/`wireOutput`, and a resumed reverse sweep
/// skips it so a non-idempotent compensation is never run twice.
enum ZfaCheckpointStatus { pending, committed, compensated }

@ZorphyValue()
@immutable
class $ZfaTaskRecord {
  final String taskId;
  final String taskName;
  final int taskVersion;
  final ZfaTaskStatus status;
  final Map<String, Object?> initialWireInput;

  /// The owner currently holding this task's lease.
  final String ownerId;

  /// Epoch millis at which [ownerId]'s lease lapses. The lease is active
  /// strictly while `leaseExpiresAtMillis > nowMillis`.
  final int leaseExpiresAtMillis;

  /// The task that spawned this one through `ZfaPhaseRuntime.childTask`, or
  /// `null` for a root task.
  ///
  /// Persisted lineage: a recovery sweep rebuilds an incomplete child at its
  /// deterministic `parentId/childKey` id from these two fields, so it is
  /// resumed instead of being re-run as a fresh root task.
  final String? parentId;

  /// This task's stable key within [parentId], or `null` for a root task.
  final String? childKey;

  /// How many attempts this task has made, the one that just failed included.
  ///
  /// A fresh record is `0`; every failed attempt (retried or terminal) records
  /// its number here, so a task that exhausted its policy reads
  /// `attemptCount == maxAttempts`.
  final int attemptCount;

  /// The instant the next attempt is due, or `null` when the task is not
  /// waiting for one.
  ///
  /// Set together with [ZfaTaskStatus.waiting] and read by
  /// `ZfaTaskStorage.listDueTasks`; a terminal attempt clears it.
  final int? nextAttemptAtMillis;

  /// The wire map (`AppFailure.toWire`) of the last failure recorded on this
  /// record, or `null` when no attempt has failed.
  final Map<String, Object?>? lastFailure;

  /// When this record first appeared, in epoch millis.
  final int createdAtMillis;

  /// When this record last changed, in epoch millis.
  final int updatedAtMillis;

  const $ZfaTaskRecord({
    required this.taskId,
    required this.taskName,
    required this.taskVersion,
    required this.status,
    required this.initialWireInput,
    required this.ownerId,
    required this.leaseExpiresAtMillis,
    this.parentId,
    this.childKey,
    this.attemptCount = 0,
    this.nextAttemptAtMillis,
    this.lastFailure,
    this.createdAtMillis = 0,
    this.updatedAtMillis = 0,
  });
}

/// Decodes one persisted [ZfaTaskRecord], defaulting the lease fields that a
/// row persisted by an earlier release does not carry.
///
/// [ZfaTaskRecord.ownerId] and [ZfaTaskRecord.leaseExpiresAtMillis] were added
/// after the type was already published on the `8.0.0-dev.N` line and both are
/// required wire fields, so the generated `fromWire` rejects a legacy row with
/// `/ownerId expected=String actual=null` (and the same for the lease). Task
/// rows are exactly the state that must survive an upgrade, so a
/// `ZfaTaskStorage` backend decodes its rows through this function instead of
/// the generated `fromWire`: an absent owner is no owner (`''`) and an absent
/// lease is expired (`0`) — what the record meant before the lease existed.
/// [InMemoryTaskStorage] holds objects rather than wire maps and is unaffected.
ZorphyBoundaryResult<ZfaTaskRecord> zfaDecodeTaskRecord(
  Map<String, Object?> wire,
) => ZfaTaskRecord.fromWire(<String, Object?>{
  // The retry bookkeeping (#240) defaults first and the row overrides it:
  // a row persisted before the fields existed attempted zero times and has
  // no timestamps, and its absent keys must not turn into a BoundaryErr.
  'attemptCount': 0,
  'createdAtMillis': 0,
  'updatedAtMillis': 0,
  ...wire,
  if (!wire.containsKey('ownerId')) 'ownerId': '',
  if (!wire.containsKey('leaseExpiresAtMillis')) 'leaseExpiresAtMillis': 0,
});

@ZorphyValue()
@immutable
class $ZfaTaskCheckpoint {
  final String taskId;
  final String taskName;
  final int taskVersion;
  final String phaseName;
  final int phaseIndex;
  final ZfaCheckpointStatus status;
  final Map<String, Object?> wireInput;
  final Map<String, Object?>? wireOutput;
  final String? traceId;

  const $ZfaTaskCheckpoint({
    required this.taskId,
    required this.taskName,
    required this.taskVersion,
    required this.phaseName,
    required this.phaseIndex,
    required this.status,
    required this.wireInput,
    this.wireOutput,
    this.traceId,
  });
}
