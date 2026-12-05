import 'package:zorphy_annotation/zorphy_annotation.dart';

part 'zfa_task_record.zorphy.dart';

/// The lifecycle state of a durable task record (ZFC-014, issue #77).
///
/// A task is born [queued], becomes [running] once a worker claims it, and
/// settles to [done] or [failed]. A restart replays the [running] /
/// [queued] tail; the [done] / [failed] prefix is the durable history the
/// replay must not re-run.
enum ZfaTaskStatus { queued, running, done, failed }

/// One durable task record: the persisted unit a supervisor journals before it
/// runs a task's command (ZFC-014, issue #77).
///
/// This is a zorphy archetype (ZFA010): the `$ZfaTaskRecord` spec carries the
/// fields and zorphy generates the concrete `ZfaTaskRecord` with its wire
/// codec, `copyWith`, value equality and boundary validation, so the record
/// crosses a durability boundary through a generated codec rather than a
/// hand-rolled one. [payload] is the task's JSON-encoded input; [attempt] is
/// the number of times the task has been dispatched (0 on first mint).
@ZorphyValue()
@immutable
abstract class $ZfaTaskRecord {
  /// The stable, unique id of the task.
  final String taskId;

  /// The task's kind (the handler family that runs it).
  final String kind;

  /// The task's JSON-encoded input payload.
  final String payload;

  /// The task's lifecycle state.
  final ZfaTaskStatus status;

  /// How many times the task has been dispatched (0 on first mint).
  final int attempt;

  /// Creates a task record for [taskId] of [kind] carrying [payload] in
  /// [status] after [attempt] dispatches.
  const $ZfaTaskRecord({
    required this.taskId,
    required this.kind,
    required this.payload,
    required this.status,
    required this.attempt,
  });
}
