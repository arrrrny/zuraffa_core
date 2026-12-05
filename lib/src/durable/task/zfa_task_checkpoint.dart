import 'package:zorphy_annotation/zorphy_annotation.dart';

part 'zfa_task_checkpoint.zorphy.dart';

/// One durable checkpoint of a running task (ZFC-014, issue #77).
///
/// A long-running task journals a checkpoint per completed [sequence] step so a
/// restart resumes from the last durable [phase] rather than replaying the
/// whole task. [data] is the checkpoint's optional JSON-encoded state.
///
/// This is a zorphy archetype (ZFA010): the `$ZfaTaskCheckpoint` spec carries
/// the fields and zorphy generates the concrete `ZfaTaskCheckpoint` with its
/// wire codec, `copyWith`, value equality and boundary validation.
@ZorphyValue()
@immutable
abstract class $ZfaTaskCheckpoint {
  /// The id of the task this checkpoint belongs to.
  final String taskId;

  /// The monotonically increasing step position this checkpoint records.
  final int sequence;

  /// The name of the phase that completed at this checkpoint.
  final String phase;

  /// The checkpoint's optional JSON-encoded state.
  final String? data;

  /// Creates a checkpoint for [taskId] at [sequence] completing [phase] with
  /// optional [data].
  const $ZfaTaskCheckpoint({
    required this.taskId,
    required this.sequence,
    required this.phase,
    this.data,
  });
}
