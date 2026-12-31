import 'dart:async';

import 'zfa_task_checkpoint.dart';
import 'zfa_task_storage.dart';

/// Deterministic, version-scoped memoization over [ZfaTaskStorage].
///
/// The memo write is owner-fenced like any other checkpoint: a fenced-off write
/// (a superseded owner) only costs a recompute next time, so the value is still
/// returned — the runner's own committed-checkpoint write is what turns a lost
/// lease into a typed failure.
final class ZfaMemo {
  static const String prefix = '__memo:';
  final ZfaTaskStorage storage;
  final String ownerId;

  /// Per-taskId serialized tails for memo checkpoint slot allocation.
  ///
  /// A memo slot is minted from the checkpoint list it read, so concurrent
  /// `getOrCompute` calls must allocate + save one at a time per `taskId`;
  /// user `compute()` still runs concurrently. The tail never carries a
  /// failure forward, and finished `taskId` entries are dropped.
  static final Expando<Map<String, Future<void>>> _tails =
      Expando<Map<String, Future<void>>>();

  const ZfaMemo(this.storage, {required this.ownerId});

  Future<T> getOrCompute<T>({
    required String taskId,
    required String taskName,
    required int taskVersion,
    required String memoKey,
    required Map<String, Object?> Function(T value) toWire,
    required T Function(Map<String, Object?> wire) fromWire,
    required Future<T> Function() compute,
  }) async {
    final fullPhaseName =
        '$prefix'
        'v$taskVersion:$memoKey';
    final existing = await storage.loadCheckpoints(taskId);
    for (final checkpoint in existing) {
      if (checkpoint.phaseName == fullPhaseName &&
          checkpoint.status == ZfaCheckpointStatus.committed &&
          checkpoint.wireOutput != null) {
        return fromWire(checkpoint.wireOutput!);
      }
    }

    final value = await compute();

    // Serialize only the check-and-save slot allocation per taskId: re-read
    // the checkpoints after compute() so a concurrent writer cannot be
    // overwritten, and mint at (min negative index) - 1 so the slot is always
    // unique even with gaps. If the key committed while compute() ran, reuse
    // that slot instead of minting a second one.
    final tails = _tails[this] ??= <String, Future<void>>{};
    final previous = tails[taskId];
    Object? allocationError;
    StackTrace? allocationStack;
    T? reuseValue;
    final tail = (previous ?? Future<void>.value()).then<void>((_) async {
      try {
        final latest = await storage.loadCheckpoints(taskId);
        final committed = latest.where(
          (cp) =>
              cp.phaseName == fullPhaseName &&
              cp.status == ZfaCheckpointStatus.committed &&
              cp.wireOutput != null,
        );
        if (committed.isNotEmpty) {
          reuseValue = fromWire(committed.first.wireOutput!);
          return;
        }
        var minIndex = 0;
        for (final cp in latest) {
          if (cp.phaseIndex < minIndex) minIndex = cp.phaseIndex;
        }
        await storage.saveCheckpoint(
          ZfaTaskCheckpoint.fromTrusted(
            taskId: taskId,
            taskName: taskName,
            taskVersion: taskVersion,
            phaseName: fullPhaseName,
            phaseIndex: minIndex - 1,
            status: ZfaCheckpointStatus.committed,
            wireInput: const <String, Object?>{},
            wireOutput: toWire(value),
          ),
          ownerId: ownerId,
        );
      } on Object catch (error, stack) {
        allocationError = error;
        allocationStack = stack;
      }
    });
    tails[taskId] = tail;
    try {
      await tail;
    } finally {
      if (identical(tails[taskId], tail)) {
        unawaited(tails.remove(taskId));
      }
    }
    if (allocationError != null) {
      Error.throwWithStackTrace(allocationError!, allocationStack!);
    }
    return reuseValue ?? value;
  }
}
