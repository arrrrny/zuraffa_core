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

  const $ZfaTaskRecord({
    required this.taskId,
    required this.taskName,
    required this.taskVersion,
    required this.status,
    required this.initialWireInput,
    required this.ownerId,
    required this.leaseExpiresAtMillis,
  });
}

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
