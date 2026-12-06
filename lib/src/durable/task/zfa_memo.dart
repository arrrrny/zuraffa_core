import 'zfa_task_checkpoint.dart';
import 'zfa_task_storage.dart';

/// Deterministic, version-scoped memoization over [ZfaTaskStorage].
final class ZfaMemo {
  static const String prefix = '__memo:';
  final ZfaTaskStorage storage;

  const ZfaMemo(this.storage);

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
    final negativeCount = existing.where((cp) => cp.phaseIndex < 0).length;
    await storage.saveCheckpoint(
      ZfaTaskCheckpoint.fromTrusted(
        taskId: taskId,
        taskName: taskName,
        taskVersion: taskVersion,
        phaseName: fullPhaseName,
        phaseIndex: -(negativeCount + 1),
        status: ZfaCheckpointStatus.committed,
        wireInput: const <String, Object?>{},
        wireOutput: toWire(value),
      ),
    );
    return value;
  }
}
