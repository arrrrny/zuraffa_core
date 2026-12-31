import 'package:test/test.dart';

import 'package:zuraffa_core/durable.dart';
import 'package:zuraffa_core/runtime.dart';

const String _owner = 'memo-throw-owner';

/// Forwards every storage call to [inner] except [saveCheckpoint], which throws
/// a raw error — the memo's checkpoint write failing, the path that surfaces
/// as the memo's allocation error (`zfa_memo.dart:104-106`).
final class _ThrowingSaveStorage implements ZfaTaskStorage {
  _ThrowingSaveStorage(this._inner);

  final InMemoryTaskStorage _inner;

  @override
  Future<List<ZfaTaskCheckpoint>> loadCheckpoints(String taskId) =>
      _inner.loadCheckpoints(taskId);

  @override
  Future<bool> saveCheckpoint(
    ZfaTaskCheckpoint checkpoint, {
    required String ownerId,
  }) async => throw StateError('checkpoint save failed');

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

void main() {
  group('ZfaMemo checkpoint failure (#847)', () {
    test(
      'a checkpoint save that throws surfaces as the memo allocation error',
      () async {
        final inner = InMemoryTaskStorage();
        await inner.upsertTask(
          ZfaTaskRecord.fromTrusted(
            attemptCount: 0,
            createdAtMillis: 0,
            updatedAtMillis: 0,
            taskId: 'task',
            taskName: 'thing',
            taskVersion: 1,
            status: ZfaTaskStatus.running,
            initialWireInput: const <String, Object?>{},
            ownerId: _owner,
            leaseExpiresAtMillis: 0,
          ),
        );
        final memo = ZfaMemo(_ThrowingSaveStorage(inner), ownerId: _owner);

        await expectLater(
          memo.getOrCompute<int>(
            taskId: 'task',
            taskName: 'thing',
            taskVersion: 1,
            memoKey: 'answer',
            toWire: (v) => <String, Object?>{'v': v},
            fromWire: (w) => w['v']! as int,
            compute: () async => 42,
          ),
          throwsA(isA<StateError>()),
        );
      },
    );
  });
}
