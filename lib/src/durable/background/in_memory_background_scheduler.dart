import 'package:zuraffa_core/runtime.dart';

import 'zfa_background_run_outcome.dart';
import 'zfa_background_schedule.dart';
import 'zfa_background_scheduler_port.dart';

/// The in-memory reference implementation of
/// [ZfaBackgroundSchedulerSubject].
///
/// It models what an OS-tier adapter must guarantee, with no OS at all: a
/// registration table keyed by schedule id, and the two-tier checkpoint
/// ledger beside it. Tests and proofs use it as the semantics every real
/// adapter (`WorkManager`, `BGAppRefreshTask`, `NSBackgroundActivityScheduler`)
/// is held to; it is exported through `package:zuraffa_core/testing.dart`
/// rather than the production barrel.
final class InMemoryBackgroundScheduler
    implements ZfaBackgroundSchedulerSubject {
  final Map<String, ZfaBackgroundSchedule> _scheduled =
      <String, ZfaBackgroundSchedule>{};
  final Map<String, Map<String, Object?>> _checkpoints =
      <String, Map<String, Object?>>{};
  final Map<String, int> _attempts = <String, int>{};
  final Set<String> _parked = <String>{};

  @override
  Future<Result<void, AppFailure>> schedulePeriodic(
    ZfaBackgroundSchedule schedule,
    ZfaContext context,
  ) async {
    final abort = context.abortFailure;
    if (abort != null) return Err<void, AppFailure>(abort);
    if (schedule.interval <= Duration.zero) {
      return Err<void, AppFailure>(
        AppFailure.policyDenied(
          message:
              'a periodic ZfaBackgroundSchedule needs a positive interval '
              '(received ${schedule.interval})',
        ),
      );
    }
    return _register(schedule);
  }

  @override
  Future<Result<void, AppFailure>> scheduleOneOff(
    ZfaBackgroundSchedule schedule,
    ZfaContext context,
  ) async {
    final abort = context.abortFailure;
    if (abort != null) return Err<void, AppFailure>(abort);
    return _register(schedule);
  }

  @override
  Future<Result<void, AppFailure>> cancel(
    String taskId,
    ZfaContext context,
  ) async {
    final abort = context.abortFailure;
    if (abort != null) return Err<void, AppFailure>(abort);
    _forget(taskId);
    return const Ok<void, AppFailure>(null);
  }

  @override
  Future<Result<void, AppFailure>> cancelAll(ZfaContext context) async {
    final abort = context.abortFailure;
    if (abort != null) return Err<void, AppFailure>(abort);
    _scheduled.clear();
    _checkpoints.clear();
    _attempts.clear();
    _parked.clear();
    return const Ok<void, AppFailure>(null);
  }

  @override
  Future<Result<List<ZfaBackgroundSchedule>, AppFailure>> listScheduled(
    ZfaContext context,
  ) async {
    final abort = context.abortFailure;
    if (abort != null) {
      return Err<List<ZfaBackgroundSchedule>, AppFailure>(abort);
    }
    final schedules = _scheduled.values.toList()
      ..sort((left, right) => left.id.compareTo(right.id));
    return Ok<List<ZfaBackgroundSchedule>, AppFailure>(
      List<ZfaBackgroundSchedule>.unmodifiable(schedules),
    );
  }

  @override
  void saveCheckpoint(String taskId, Map<String, Object?> payload) {
    _checkpoints[taskId] = _snapshot(payload);
  }

  /// The deepest nesting [_snapshotValue] descends into before rejecting a
  /// structure. A checkpoint nested past this bound is rejected rather than
  /// recursed into, so a pathologically deep (but acyclic) payload fails as a
  /// typed error instead of risking a stack overflow.
  static const int _maxSnapshotDepth = 64;

  /// A read-only deep copy of [payload]: nested string-keyed maps and lists
  /// are copied recursively, so a caller holding the original containers
  /// cannot mutate the stored checkpoint. Opaque values are held by reference.
  ///
  /// A container that is already being copied (an ancestor cycle) or nested
  /// deeper than [_maxSnapshotDepth] throws an [ArgumentError] instead of
  /// recursing until the stack overflows, so a cyclic or pathologically deep
  /// payload fails as a typed error rather than crashing the caller.
  static Map<String, Object?> _snapshot(
    Map<String, Object?> payload, {
    Set<Object?>? ancestors,
    int depth = 0,
  }) => Map<String, Object?>.unmodifiable(
    payload.map(
      (key, value) => MapEntry(
        key,
        _snapshotValue(value, ancestors: ancestors, depth: depth),
      ),
    ),
  );

  static Object? _snapshotValue(
    Object? value, {
    Set<Object?>? ancestors,
    int depth = 0,
  }) {
    if (depth > _maxSnapshotDepth) {
      throw ArgumentError.value(
        value,
        'value',
        'nested deeper than $_maxSnapshotDepth levels',
      );
    }
    if (value is Map<String, Object?>) {
      if (ancestors?.contains(value) ?? false) {
        throw ArgumentError.value(
          value,
          'value',
          'cyclic map/list structure cannot be snapshotted',
        );
      }
      final next = <Object?>{value};
      if (ancestors != null) next.addAll(ancestors);
      return _snapshot(value, ancestors: next, depth: depth + 1);
    }
    if (value is List<Object?>) {
      if (ancestors?.contains(value) ?? false) {
        throw ArgumentError.value(
          value,
          'value',
          'cyclic map/list structure cannot be snapshotted',
        );
      }
      final next = <Object?>{value};
      if (ancestors != null) next.addAll(ancestors);
      return List<Object?>.unmodifiable(
        value.map(
          (item) => _snapshotValue(item, ancestors: next, depth: depth + 1),
        ),
      );
    }
    return value;
  }

  @override
  Map<String, Object?>? checkpointOf(String taskId) => _checkpoints[taskId];

  @override
  int attemptCountOf(String taskId) => _attempts[taskId] ?? 0;

  @override
  bool isParkedForForeground(String taskId) => _parked.contains(taskId);

  @override
  void recordRunOutcome(String taskId, ZfaBackgroundRunOutcome outcome) {
    if (!outcome.preservesCheckpoint) {
      // Only `completed` is non-preserving: it releases the checkpoint, the
      // retry budget and the park.
      _checkpoints.remove(taskId);
      _attempts.remove(taskId);
      _parked.remove(taskId);
    } else if (outcome.parksForForeground) {
      // A foreground-tier outcome parks the task, keeping its checkpoint.
      _parked.add(taskId);
    }
    // `failedRetryable` preserves the checkpoint and the park and burns one
    // attempt; a non-parking preserving outcome must not drop the park.
    if (outcome.consumesRetryBudget) {
      _attempts[taskId] = attemptCountOf(taskId) + 1;
    }
  }

  Result<void, AppFailure> _register(ZfaBackgroundSchedule schedule) {
    if (schedule.id.isEmpty) {
      return Err<void, AppFailure>(
        AppFailure.policyDenied(
          message: 'a ZfaBackgroundSchedule needs a non-empty id',
        ),
      );
    }
    if (schedule.taskName.isEmpty) {
      return Err<void, AppFailure>(
        AppFailure.policyDenied(
          message: 'a ZfaBackgroundSchedule needs a non-empty taskName',
        ),
      );
    }
    if (schedule.initialDelay.isNegative) {
      return Err<void, AppFailure>(
        AppFailure.policyDenied(
          message:
              'a ZfaBackgroundSchedule needs a non-negative initialDelay '
              '(received ${schedule.initialDelay})',
        ),
      );
    }
    _scheduled[schedule.id] = schedule;
    return const Ok<void, AppFailure>(null);
  }

  void _forget(String taskId) {
    _scheduled.remove(taskId);
    _checkpoints.remove(taskId);
    _attempts.remove(taskId);
    _parked.remove(taskId);
  }
}
