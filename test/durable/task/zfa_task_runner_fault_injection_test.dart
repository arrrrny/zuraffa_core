import 'package:test/test.dart';
import 'package:zuraffa_core/durable.dart';
import 'package:zuraffa_core/runtime.dart';

/// A task storage that delegates to an in-memory store and can fault on a
/// single call, to pin the runner/memo defensive paths that a healthy store
/// never takes.
final class _FaultyStorage implements ZfaTaskStorage {
  _FaultyStorage(this.inner);

  final ZfaTaskStorage inner;

  /// When set, the next [loadTask] throws (runner 221: a storage throw at the
  /// top of the run escapes the run wrapper as a typed AppFailure).
  bool throwOnLoadTask = false;

  /// When set, the next [loadCheckpoints] throws (memo 105: a checkpoint
  /// allocation failure with no reuse rethrows through the memo tail).
  bool throwOnLoadCheckpoints = false;

  @override
  Future<void> upsertTask(ZfaTaskRecord record) => inner.upsertTask(record);

  @override
  Future<ZfaTaskRecord?> loadTask(String taskId) async {
    if (throwOnLoadTask) throw StateError('loadTask boom');
    return inner.loadTask(taskId);
  }

  @override
  Future<bool> tryAcquire(ZfaTaskRecord candidate, {required int nowMillis}) =>
      inner.tryAcquire(candidate, nowMillis: nowMillis);

  @override
  Future<bool> renewLease({
    required String taskId,
    required String ownerId,
    required int newLeaseExpiresAtMillis,
  }) => inner.renewLease(
    taskId: taskId,
    ownerId: ownerId,
    newLeaseExpiresAtMillis: newLeaseExpiresAtMillis,
  );

  @override
  Future<bool> updateTaskStatus(
    String taskId,
    ZfaTaskStatus status, {
    required String ownerId,
  }) => inner.updateTaskStatus(taskId, status, ownerId: ownerId);

  @override
  Future<List<ZfaTaskRecord>> listIncompleteTasks() =>
      inner.listIncompleteTasks();

  @override
  Future<List<ZfaTaskRecord>> listDueTasks(int nowMillis) =>
      inner.listDueTasks(nowMillis);

  @override
  Future<bool> recordAttempt({
    required String taskId,
    required String ownerId,
    required int attemptCount,
    required int? nextAttemptAtMillis,
    required Map<String, Object?> lastFailure,
    required int updatedAtMillis,
  }) => inner.recordAttempt(
    taskId: taskId,
    ownerId: ownerId,
    attemptCount: attemptCount,
    nextAttemptAtMillis: nextAttemptAtMillis,
    lastFailure: lastFailure,
    updatedAtMillis: updatedAtMillis,
  );

  @override
  Future<bool> saveCheckpoint(
    ZfaTaskCheckpoint checkpoint, {
    required String ownerId,
  }) => inner.saveCheckpoint(checkpoint, ownerId: ownerId);

  @override
  Future<List<ZfaTaskCheckpoint>> loadCheckpoints(String taskId) async {
    if (throwOnLoadCheckpoints) throw StateError('loadCheckpoints boom');
    return inner.loadCheckpoints(taskId);
  }

  @override
  Future<void> compactCompletedBefore(int maxRetainedCompleted) =>
      inner.compactCompletedBefore(maxRetainedCompleted);
}

class _Intent {
  const _Intent(this.id);
  final String id;
}

void main() {
  group('ZfaTaskRunner fault injection', () {
    test('a storage loadTask throw at the run boundary becomes a typed AppFailure (221)', () async {
      final faulty = _FaultyStorage(InMemoryTaskStorage());
      final runner = ZfaTaskRunner(storage: faulty, ownerId: 'owner');
      final task = ZfaTask<_Intent, int>(
        name: 'fault-load',
        version: 1,
        input: const _Intent('i'),
        extractIdentity: (intent) => <String, Object?>{'id': intent.id},
        encodeInitialInput: (intent) => <String, Object?>{
          'n': 0,
          'id': intent.id,
        },
        decodeFinalOutput: (wire) => wire['n']! as int,
        phases: <ZfaTaskPhase<Object?, Object?>>[
          ZfaTaskPhase<Object?, Object?>(
            name: 'work',
            decodeInput: (wire) => wire['n'],
            encodeInput: (i) => <String, Object?>{'n': i},
            decodeOutput: (wire) => wire['n'],
            encodeOutput: (o) => <String, Object?>{'n': o},
            execute: (_, _) async => Ok<Object?, AppFailure>(1),
          ),
        ],
      );
      faulty.throwOnLoadTask = true;
      final outcome = await runner.runOrResume(task, ZfaContext.root());
      expect(outcome.isErr, isTrue);
      expect(outcome.errorOrNull, isA<AppFailure>());
    });

    test('a memo checkpoint allocation failure rethrows through the memo tail (105)', () async {
      final faulty = _FaultyStorage(InMemoryTaskStorage());
      final runner = ZfaTaskRunner(storage: faulty, ownerId: 'owner');
      final task = ZfaTask<_Intent, int>(
        name: 'fault-memo',
        version: 1,
        input: const _Intent('i'),
        extractIdentity: (intent) => <String, Object?>{'id': intent.id},
        encodeInitialInput: (intent) => <String, Object?>{
          'n': 0,
          'id': intent.id,
        },
        decodeFinalOutput: (wire) => wire['n']! as int,
        phases: <ZfaTaskPhase<Object?, Object?>>[
          ZfaTaskPhase<Object?, Object?>(
            name: 'work',
            decodeInput: (wire) => wire['n'],
            encodeInput: (i) => <String, Object?>{'n': i},
            decodeOutput: (wire) => wire['n'],
            encodeOutput: (o) => <String, Object?>{'n': o},
            execute: (_, runtime) async {
              final v = await runtime.memoize<int>(
                key: 'expensive',
                toWire: (value) => <String, Object?>{'v': value},
                fromWire: (wire) => wire['v']! as int,
                compute: () async {
                  // Arm the fault so the memo's checkpoint allocation fails
                  // after compute, with no reuse value to fall back to.
                  faulty.throwOnLoadCheckpoints = true;
                  return 42;
                },
              );
              return Ok<Object?, AppFailure>(v);
            },
          ),
        ],
      );
      final outcome = await runner.runOrResume(task, ZfaContext.root());
      expect(outcome.isErr, isTrue);
    });
  });
}
