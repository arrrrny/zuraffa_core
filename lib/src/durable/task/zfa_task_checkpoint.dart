import 'package:zorphy_annotation/zorphy_annotation.dart';

part 'zfa_task_checkpoint.zorphy.dart';

enum ZfaTaskStatus { running, aborting, completed, failed, aborted }

enum ZfaCheckpointStatus { pending, committed }

@ZorphyValue()
@immutable
class $ZfaTaskRecord {
  final String taskId;
  final String taskName;
  final int taskVersion;
  final ZfaTaskStatus status;
  final Map<String, Object?> initialWireInput;

  const $ZfaTaskRecord({
    required this.taskId,
    required this.taskName,
    required this.taskVersion,
    required this.status,
    required this.initialWireInput,
  });

  ZfaTaskRecord copyWith({ZfaTaskStatus? status}) => ZfaTaskRecord.fromTrusted(
    taskId: taskId,
    taskName: taskName,
    taskVersion: taskVersion,
    status: status ?? this.status,
    initialWireInput: initialWireInput,
  );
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

  ZfaTaskCheckpoint commit(Map<String, Object?> outputWire) =>
      ZfaTaskCheckpoint.fromTrusted(
        taskId: taskId,
        taskName: taskName,
        taskVersion: taskVersion,
        phaseName: phaseName,
        phaseIndex: phaseIndex,
        status: ZfaCheckpointStatus.committed,
        wireInput: wireInput,
        wireOutput: Map<String, Object?>.unmodifiable(outputWire),
        traceId: traceId,
      );
}
