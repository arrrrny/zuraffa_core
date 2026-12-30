part of 'zfa_task_runner.dart';

final class ZfaTaskRegistry {
  final Map<
    String,
    Future<Result<Object?, AppFailure>> Function(
      ZfaTaskRecord record,
      ZfaTaskRunner runner,
      ZfaContext context,
    )
  >
  _hydrators =
      <
        String,
        Future<Result<Object?, AppFailure>> Function(
          ZfaTaskRecord record,
          ZfaTaskRunner runner,
          ZfaContext context,
        )
      >{};

  /// Registers the hydrator for [taskName].
  ///
  /// [buildChildTask] is the child-aware counterpart of [buildTask]: a record
  /// carrying `parentId`/`childKey` (one spawned through
  /// [ZfaPhaseRuntime.childTask]) is rebuilt at its deterministic id with it.
  /// A child record whose registration has no child builder fails
  /// `unregistered_durable_child_task` instead of being re-run as a root task
  /// at a different id.
  void register<I, O>({
    required String taskName,
    required I Function(Map<String, Object?> wire) decodeInitialInput,
    required ZfaTask<I, O> Function(I input) buildTask,
    ZfaTask<I, O> Function(I input, String parentId, String childKey)?
    buildChildTask,
  }) {
    _hydrators[taskName] = (record, runner, context) {
      final input = decodeInitialInput(record.initialWireInput);
      final parentId = record.parentId;
      final childKey = record.childKey;
      if (parentId != null || childKey != null) {
        final buildChild = buildChildTask;
        if (parentId == null || childKey == null || buildChild == null) {
          return Future<Result<Object?, AppFailure>>.value(
            Result<Object?, AppFailure>.err(
              NotFoundFailure.fromTrusted(
                code: 'unregistered_durable_child_task',
                isRetryable: false,
                message:
                    'No child task hydrator registered for '
                    '"${record.taskName}" at "${record.taskId}" '
                    '--> fix: register "${record.taskName}" with '
                    'buildChildTask in ZfaTaskRegistry during '
                    'ZuraffaBootstrap.',
              ),
            ),
          );
        }
        // The key is a persisted id segment: a '/' in it lets this record and
        // a nested child's record share one id, so a resume could replay the
        // wrong task's committed checkpoint. Refuse it before building.
        if (childKey.contains('/')) {
          return Future<Result<Object?, AppFailure>>.value(
            Result<Object?, AppFailure>.err(
              UnexpectedFailure.fromTrusted(
                code: 'child_key_invalid',
                isRetryable: false,
                traceId: context.traceId,
                message:
                    'Child record "${record.taskId}" carries childKey '
                    '"$childKey", which is not one id segment '
                    '--> fix: use a childKey without "/" so a nested child '
                    'cannot share the record.',
              ),
            ),
          );
        }
        final child = buildChild(input, parentId, childKey);
        // The builder must land on the persisted id: a builder that ignores
        // its lineage arguments would run the child elsewhere and leave this
        // record running forever, so every sweep would re-hydrate it and
        // report Ok. Same invariant as ZfaPhaseRuntime.childTask.
        if (child.taskId != record.taskId) {
          return Future<Result<Object?, AppFailure>>.value(
            Result<Object?, AppFailure>.err(
              UnexpectedFailure.fromTrusted(
                code: 'child_task_id_mismatch',
                isRetryable: false,
                traceId: context.traceId,
                message:
                    'Child builder for "${record.taskName}" produced '
                    '"${child.taskId}", not the persisted "${record.taskId}" '
                    '--> fix: build the child with parentId: "$parentId" and '
                    'childKey: "$childKey".',
              ),
            ),
          );
        }
        return runner.runOrResume(child, context);
      }
      // Root recovery rebuilds the task from the persisted record and must
      // refuse a build that no longer matches it: a stale version or a
      // different identity would otherwise be run under a *different* record
      // id, re-running committed work as if it were fresh. Same invariant as
      // the child branch above, which checks the rebuilt child's id.
      final rebuilt = buildTask(input);
      if (rebuilt.version != record.taskVersion) {
        return Future<Result<Object?, AppFailure>>.value(
          Result<Object?, AppFailure>.err(
            UnexpectedFailure.fromTrusted(
              code: 'root_task_version_mismatch',
              isRetryable: false,
              traceId: context.traceId,
              message:
                  'Root builder for "${record.taskName}" is at v${rebuilt.version} '
                  'but the persisted record is at v${record.taskVersion} '
                  '--> fix: build the root task at the persisted version.',
            ),
          ),
        );
      }
      if (rebuilt.taskId != record.taskId) {
        return Future<Result<Object?, AppFailure>>.value(
          Result<Object?, AppFailure>.err(
            UnexpectedFailure.fromTrusted(
              code: 'root_task_id_mismatch',
              isRetryable: false,
              traceId: context.traceId,
              message:
                  'Root builder for "${record.taskName}" produced '
                  '"${rebuilt.taskId}", not the persisted "${record.taskId}" '
                  '--> fix: build the root task so its identity matches the '
                  'persisted record.',
            ),
          ),
        );
      }
      return runner.runOrResume(rebuilt, context);
    };
  }

  Future<Result<Object?, AppFailure>> resumeRecord(
    ZfaTaskRecord record,
    ZfaTaskRunner runner,
    ZfaContext context,
  ) {
    final hydrator = _hydrators[record.taskName];
    if (hydrator == null) {
      return Future<Result<Object?, AppFailure>>.value(
        Result<Object?, AppFailure>.err(
          NotFoundFailure.fromTrusted(
            code: 'unregistered_durable_task',
            isRetryable: false,
            message:
                'No task hydrator registered for "${record.taskName}" '
                '--> fix: register "${record.taskName}" in ZfaTaskRegistry during ZuraffaBootstrap.',
          ),
        ),
      );
    }
    return hydrator(record, runner, context);
  }
}
