import 'dart:async';

import 'package:zorphy_annotation/zorphy_annotation.dart';

import 'package:zuraffa_core/runtime.dart';

import '../canonical_json.dart';
import 'zfa_memo.dart';
import 'zfa_task_checkpoint.dart';
import 'zfa_task_storage.dart';

abstract interface class ZfaPhaseRuntime {
  ZfaContext get context;
  String get taskId;
  String get phaseName;

  String idempotencyKey([String? suffix]);

  /// Extends this task's lease, so a phase that outlives
  /// [ZfaTaskRunner.leaseDuration] keeps its ownership instead of letting the
  /// next runner acquire the task mid-phase.
  ///
  /// Returns `false` when the lease is already lost (the task is terminal or
  /// another owner holds it): the phase's side effects are then unrecordable
  /// and the runner stops instead of writing a fenced checkpoint.
  Future<bool> renewLease();

  Future<T> memoize<T>({
    required String key,
    required Map<String, Object?> Function(T value) toWire,
    required T Function(Map<String, Object?> wire) fromWire,
    required Future<T> Function() compute,
  });

  /// Runs (or resumes) a child task of this task at the deterministic id
  /// `'$taskId/$childKey'`.
  ///
  /// The child is a full durable task: it leases its own record, checkpoints
  /// its own phases and replays a completed answer, so re-running a fan-out
  /// phase after a crash does not re-run a child that already committed.
  ///
  /// This task's lease is renewed for the WHOLE child run, not only before it:
  /// a child that outlives one lease cannot hand the parent to another owner
  /// mid-fan-out. If a renewal fails the child's answer is reported as a
  /// superseded lease, because it can no longer be recorded on this task.
  ///
  /// [build] receives the parent id and the child key the child MUST carry as
  /// its `parentId`/`childKey`; a child built at any other id is refused with
  /// `child_task_id_mismatch`, because a non-deterministic id would run the
  /// same work twice on resume.
  ///
  /// The parent's lease is renewed before the child runs: a fan-out of N
  /// children outlives one lease, and a lapsed lease would let another owner
  /// take the parent mid-fan-out. A lost lease is a `ConflictFailure`.
  ///
  /// A child parked by its own retry is never run before its due instant, and
  /// reports a retryable `child_task_waiting` failure instead: the child owns
  /// its retry budget, so the phase loop parks the parent until then rather
  /// than compensating a parent whose child is still scheduled to run.
  Future<Result<O, AppFailure>> childTask<I, O>({
    required String childKey,
    required ZfaTask<I, O> Function(String parentId, String childKey) build,
  });
}

final class ZfaTaskPhase<I, O> {
  final String name;
  final I Function(Map<String, Object?> wire) decodeInput;
  final Map<String, Object?> Function(I input) encodeInput;
  final O Function(Map<String, Object?> wire) decodeOutput;
  final Map<String, Object?> Function(O output) encodeOutput;
  final Future<Result<O, AppFailure>> Function(I input, ZfaPhaseRuntime runtime)
  execute;
  final Future<Result<void, AppFailure>> Function(
    O committedOutput,
    ZfaPhaseRuntime runtime,
  )?
  compensate;
  final Future<Result<void, AppFailure>> Function(
    I pendingInput,
    ZfaPhaseRuntime runtime,
  )?
  compensatePending;

  const ZfaTaskPhase({
    required this.name,
    required this.decodeInput,
    required this.encodeInput,
    required this.decodeOutput,
    required this.encodeOutput,
    required this.execute,
    this.compensate,
    this.compensatePending,
  });

  /// A phase whose input and output are the same archetype [T], with its wire
  /// plumbing derived from ONE codec pair instead of hand-written.
  ///
  /// [decodeInput] and [encodeOutput] describe [T]'s single wire shape: a
  /// zorphy archetype's `fromWire` inverts its `toWire`, so the same decoder
  /// serves the committed output a compensation reads and the same encoder
  /// serves the pending input one records. A [T] whose input and output wire
  /// shapes differ cannot use this factory.
  static ZfaTaskPhase<T, T> typed<T>({
    required String name,
    required T Function(Map<String, Object?> wire) decodeInput,
    required Map<String, Object?> Function(T output) encodeOutput,
    required Future<Result<T, AppFailure>> Function(
      T input,
      ZfaPhaseRuntime runtime,
    )
    execute,
    Future<Result<void, AppFailure>> Function(
      T committedOutput,
      ZfaPhaseRuntime runtime,
    )?
    compensate,
    Future<Result<void, AppFailure>> Function(
      T pendingInput,
      ZfaPhaseRuntime runtime,
    )?
    compensatePending,
  }) => ZfaTaskPhase<T, T>(
    name: name,
    decodeInput: decodeInput,
    encodeInput: (input) => encodeOutput(input),
    decodeOutput: (wire) => decodeInput(wire),
    encodeOutput: encodeOutput,
    execute: execute,
    compensate: compensate,
    compensatePending: compensatePending,
  );

  /// This phase with its callbacks erased to the wire-level `Object?` shape
  /// [ZfaTask.phases] stores, WITHOUT a runtime downcast.
  ///
  /// A `ZfaTaskPhase<int, int>` assigned to a `List<ZfaTaskPhase<Object?, Object?>>`
  /// is accepted at compile time (covariant generics) but its field reads then
  /// carry the erased static type, so invoking `phase.execute` on the stored
  /// element throws a `TypeError` on the first call. Each erased callback here
  /// CLOSES OVER the typed one instead, so the only casts are the explicit
  /// `as I` / `as O` on values the phase itself produced or validated.
  ZfaTaskPhase<Object?, Object?> get erased {
    final typedDecodeInput = decodeInput;
    final typedEncodeInput = encodeInput;
    final typedDecodeOutput = decodeOutput;
    final typedEncodeOutput = encodeOutput;
    final typedExecute = execute;
    final typedCompensate = compensate;
    final typedCompensatePending = compensatePending;
    return ZfaTaskPhase<Object?, Object?>(
      name: name,
      decodeInput: (Map<String, Object?> wire) => typedDecodeInput(wire),
      encodeInput: (Object? input) => typedEncodeInput(input as I),
      decodeOutput: (Map<String, Object?> wire) => typedDecodeOutput(wire),
      encodeOutput: (Object? output) => typedEncodeOutput(output as O),
      execute: (Object? input, ZfaPhaseRuntime runtime) =>
          typedExecute(input as I, runtime),
      compensate: typedCompensate == null
          ? null
          : (Object? output, ZfaPhaseRuntime runtime) =>
                typedCompensate(output as O, runtime),
      compensatePending: typedCompensatePending == null
          ? null
          : (Object? input, ZfaPhaseRuntime runtime) =>
                typedCompensatePending(input as I, runtime),
    );
  }
}

final class ZfaTask<I, O> {
  final String name;
  final int version;
  final I input;
  final Map<String, Object?> Function(I input) extractIdentity;
  final Map<String, Object?> Function(I input) encodeInitialInput;
  final O Function(Map<String, Object?> wire) decodeFinalOutput;
  final List<ZfaTaskPhase<Object?, Object?>> phases;

  /// The task that spawned this one through [ZfaPhaseRuntime.childTask], or
  /// `null` for a root task.
  final String? parentId;

  /// This task's stable key within [parentId], or `null` for a root task.
  final String? childKey;

  /// The retry schedule this task declares, or `null` to run under the
  /// runner's registered default ([ZfaTaskRunner.retryPolicy]).
  ///
  /// Codegen emits it from the `@ZfaDurableTask` decorator, so a task's
  /// declaration is the one place its retry shape is decided.
  final ZfaTaskRetryPolicy? retryPolicy;

  /// [phases] may hold typed phases (`ZfaTaskPhase<Map<String, Object?>, …>`):
  /// each one is erased once here, so the runner only ever invokes callbacks
  /// whose argument types match the values they receive.
  ///
  /// The lineage rules are checked at RUNTIME, not with asserts: a release
  /// build persists task ids too, so a half lineage or an ambiguous child key
  /// must be refused there as well.
  ZfaTask({
    required this.name,
    required this.version,
    required this.input,
    required this.extractIdentity,
    required this.encodeInitialInput,
    required this.decodeFinalOutput,
    required List<ZfaTaskPhase<Object?, Object?>> phases,
    this.parentId,
    this.childKey,
    this.retryPolicy,
  }) : phases = List<ZfaTaskPhase<Object?, Object?>>.unmodifiable(
         phases.map((phase) => phase.erased),
       ) {
    if ((parentId == null) != (childKey == null)) {
      throw ArgumentError(
        'parentId and childKey are declared together: a task is either a '
        'root or one child of a named parent',
      );
    }
    final key = childKey;
    if (key == null) return;
    if (key.isEmpty) {
      throw ArgumentError('a child task needs a non-empty childKey');
    }
    // The key is one segment of the persisted id: '/' would make 'P/a' + 'b'
    // and 'P' + 'a/b' the same durable record, and a resume would replay the
    // wrong task's committed checkpoint.
    if (key.contains('/')) {
      throw ArgumentError.value(
        key,
        'childKey',
        'must not contain "/": the child id is "<parentId>/<childKey>" and a '
            'slash makes it ambiguous with a nested child',
      );
    }
  }

  /// The persisted task key.
  ///
  /// A root task is keyed by name, version, and the canonical encoding of the
  /// identity map [extractIdentity] derives from [input]. A child task is keyed
  /// by its lineage alone: `'$parentId/$childKey'` is deterministic, so every
  /// retry of a fan-out phase addresses the same child record and resumes it
  /// instead of running its work again.
  ///
  /// The encoding is shared with the WAL intent digest
  /// ([zfaCanonicalJson], zuraffa_core#152): the two used to carry private
  /// copies, and a fix that landed in one forked replay identity.
  String get taskId {
    final parent = parentId;
    if (parent != null) return '$parent/$childKey';
    return '$name@v$version#${zfaCanonicalJson(extractIdentity(input))}';
  }
}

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
      return runner.runOrResume(buildTask(input), context);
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

/// The outcome of ONE resume attempt — what [ZfaTaskRunner.resumeOne] reports
/// about the task it just re-drove.
///
/// It is not the wire row a bootstrap publishes: that is the Zorphy
/// [ZfaTaskResumeOutcome] archetype, whose `failureWire` replaces the live
/// [Result] here. This one carries the attempt's own [result] because the
/// caller is the process that ran it.
///
/// [status] is the task's status **after** the attempt, read back from storage,
/// so a report never has to guess whether the attempt landed. [result] is the
/// attempt's own result: `ok` only for a task that completed, `err` for an
/// aborted/compensated/failed one.
final class ZfaTaskResumeOutcome {
  final String taskId;
  final String taskName;
  final ZfaTaskStatus status;
  final Result<Object?, AppFailure> result;

  const ZfaTaskResumeOutcome({
    required this.taskId,
    required this.taskName,
    required this.status,
    required this.result,
  });
}

final class ZfaTaskRunner {
  final ZfaTaskStorage storage;
  final ZfaTaskRegistry? registry;

  /// Identifies this runner as the task's owner. The host supplies it (a
  /// process/replica id) — never `traceId`, which is per-operation.
  final String ownerId;

  /// How long one lease lasts. Renewed between phases and, through
  /// [ZfaPhaseRuntime.renewLease], by a phase that runs long.
  final Duration leaseDuration;

  /// The retry schedule a task that declares none runs under: the runner
  /// registration's default, overridden per task by [ZfaTask.retryPolicy].
  final ZfaTaskRetryPolicy retryPolicy;

  late final ZfaMemo memo = ZfaMemo(storage, ownerId: ownerId);

  /// One tail future per taskId, so concurrent [runOrResume] calls on THIS
  /// runner are serialized. The lease alone cannot exclude them: [tryAcquire]
  /// is re-entrant for the same owner, and the same runner is one owner.
  final Map<String, Future<void>> _inFlight = <String, Future<void>>{};

  /// Whether [drainAndClose] has stopped this runner from accepting work.
  bool _closed = false;

  /// Stops accepting new work and waits up to [timeout] for the runs this
  /// runner already owns to finish (issue #345).
  ///
  /// The runner is closed FIRST, so a run started after this call is refused:
  /// a shutdown that kept accepting work could never drain. A task already
  /// executing is never torn down mid-phase (its side effects would be left
  /// half-applied); when the budget expires the runner answers
  /// [ZfaDrainOutcome.timedOut] and the remaining tasks keep running to their
  /// own settle. The tail futures never complete with an error, so a failed
  /// task still counts as drained.
  Future<ZfaDrainOutcome> drainAndClose(Duration timeout) {
    _closed = true;
    final pending = _inFlight.values.toList(growable: false);
    return zfaAwaitDrain(
      pending.isEmpty ? null : Future.wait<void>(pending).then<void>((_) {}),
      timeout,
    );
  }

  /// How many `taskId`s this runner is running or has a call queued behind.
  ///
  /// The coalescing queue in [runOrResume] is invisible from outside, and its
  /// correctness has two halves worth pinning: the entry must be released when
  /// the run it belongs to finishes, and a run must release ONLY its own entry
  /// while another call still holds one.
  @visibleForTesting
  int get inFlightTaskCount => _inFlight.length;

  ZfaTaskRunner({
    required this.storage,
    required this.ownerId,
    this.registry,
    this.leaseDuration = const Duration(seconds: 30),
    this.retryPolicy = const ZfaTaskRetryPolicy.noRetry(),
  });

  /// Re-drives every incomplete task, one [ZfaTaskResumeOutcome] per task,
  /// sorted by `taskId`.
  ///
  /// The fan-out is deliberately NOT here: the generated bootstrap owns the
  /// bounded/concurrent sweep and drives [resumeOne] through `ZfaPool`, so the
  /// kernel exposes the per-task entry point only.
  Future<List<ZfaTaskResumeOutcome>> resumeAll(ZfaContext context) async {
    // Fail fast on a misconfigured runner: an empty store would otherwise
    // report a clean sweep while every future task silently finds no hydrator.
    _requireRegistry();
    final incomplete = List<ZfaTaskRecord>.of(
      await storage.listIncompleteTasks(),
    )..sort((a, b) => a.taskId.compareTo(b.taskId));

    final nowMillis = context.clock.nowMillis;
    final outcomes = <ZfaTaskResumeOutcome>[];
    for (final record in incomplete) {
      // A parked retry is resumed by its due instant, not by the sweep: the
      // sweep would otherwise retry it immediately and defeat the backoff.
      // Every other incomplete status is resumed regardless of any stale
      // attempt stamp.
      if (record.status == ZfaTaskStatus.waiting &&
          (record.nextAttemptAtMillis ?? 0) > nowMillis) {
        continue;
      }
      outcomes.add(await resumeOne(record, context));
    }
    return outcomes;
  }

  /// Resumes every waiting task whose next attempt is due, one
  /// [ZfaTaskResumeOutcome] per task, in [ZfaTaskStorage.listDueTasks] order.
  ///
  /// The scheduled half of the retry loop: [resumeAll] skips a waiting task
  /// that is not due yet, and this reads exactly the due ones. [pool] bounds
  /// how many resume at once; without one they resume one at a time. A closed
  /// pool resumes nothing and answers an empty list.
  Future<List<ZfaTaskResumeOutcome>> resumeDue(
    ZfaContext context, {
    ZfaPool? pool,
  }) async {
    _requireRegistry();
    final due = await storage.listDueTasks(context.clock.nowMillis);
    if (pool == null) {
      final outcomes = <ZfaTaskResumeOutcome>[];
      for (final record in due) {
        outcomes.add(await resumeOne(record, context));
      }
      return outcomes;
    }
    final pooled = await pool.withResources<ZfaTaskResumeOutcome>(
      due.map(
        (record) =>
            () => resumeOne(record, context),
      ),
    );
    return pooled.valueOrNull ?? const <ZfaTaskResumeOutcome>[];
  }

  ZfaTaskRegistry _requireRegistry() {
    final activeRegistry = registry;
    if (activeRegistry == null) {
      throw StateError(
        'ZfaTaskRunner.resumeAll requires a configured ZfaTaskRegistry '
        '--> fix: pass registry: ZfaTaskRegistry() to ZfaTaskRunner.',
      );
    }
    return activeRegistry;
  }

  /// Refuses new work once [drainAndClose] has closed this runner.
  void _ensureOpen() {
    if (_closed) {
      throw StateError('ZfaTaskRunner has been closed by drainAndClose');
    }
  }

  /// Re-drives ONE persisted task and reports its [ZfaTaskResumeOutcome].
  ///
  /// A hydrator that throws is reported as a retryable `err`, never rethrown.
  Future<ZfaTaskResumeOutcome> resumeOne(
    ZfaTaskRecord record,
    ZfaContext context,
  ) async {
    _ensureOpen();
    final activeRegistry = _requireRegistry();
    Result<Object?, AppFailure> result;
    try {
      result = await activeRegistry.resumeRecord(record, this, context);
    } on Object catch (error) {
      result = Result<Object?, AppFailure>.err(
        UnexpectedFailure.fromTrusted(
          message: 'Recovery sweep failed for "${record.taskId}": $error',
          traceId: context.traceId,
          code: 'durable_recovery_threw',
          isRetryable: true,
        ),
      );
    }

    // The sweep is the startup recovery path: one storage error (a transient
    // backend failure, one corrupt row) must degrade this task's report, not
    // abort every task after it. The pre-attempt status is the fallback.
    ZfaTaskRecord? settled;
    try {
      settled = await storage.loadTask(record.taskId);
    } on Object {
      settled = null;
    }
    return ZfaTaskResumeOutcome(
      taskId: record.taskId,
      taskName: record.taskName,
      status: settled?.status ?? record.status,
      result: result,
    );
  }

  /// Runs (or resumes) [task], one run at a time per `taskId`.
  ///
  /// Two concurrent calls on one runner share [ownerId], and the lease is
  /// deliberately re-entrant for its holder, so without this queue both would
  /// acquire and both would execute phase 0. The second call waits for the
  /// first and then sees its outcome (a completed task replays its answer).
  Future<Result<O, AppFailure>> runOrResume<I, O>(
    ZfaTask<I, O> task,
    ZfaContext context,
  ) {
    _ensureOpen();
    final previous = _inFlight[task.taskId];
    final settled = Completer<void>();
    _inFlight[task.taskId] = settled.future;
    Future<Result<O, AppFailure>> run() async {
      if (previous != null) await previous;
      return _runOrResume(task, context);
    }

    return run().whenComplete(() {
      settled.complete();
      if (identical(_inFlight[task.taskId], settled.future)) {
        _inFlight.remove(task.taskId);
      }
    });
  }

  Future<Result<O, AppFailure>> _runOrResume<I, O>(
    ZfaTask<I, O> task,
    ZfaContext context,
  ) async {
    final initialWire = task.encodeInitialInput(task.input);
    final existingTask = await storage.loadTask(task.taskId);

    if (existingTask != null && existingTask.taskVersion != task.version) {
      return Result<O, AppFailure>.err(
        ConflictFailure.fromTrusted(
          code: 'task_version_mismatch',
          isRetryable: false,
          message:
              'Task "${task.taskId}" persisted at v${existingTask.taskVersion} '
              'cannot resume under v${task.version}.',
        ),
      );
    }

    // A parked retry is resumed by its due instant, never by an early caller:
    // acquiring it clears `nextAttemptAtMillis` and would defeat the backoff.
    // `resumeAll` skips it and `resumeDue` reads only due ones, but a parent
    // re-entering its child calls straight in here.
    if (existingTask != null &&
        existingTask.status == ZfaTaskStatus.waiting &&
        (existingTask.nextAttemptAtMillis ?? 0) > context.clock.nowMillis) {
      return Result<O, AppFailure>.err(
        ConflictFailure.fromTrusted(
          code: 'task_waiting_not_due',
          isRetryable: true,
          traceId: context.traceId,
          message:
              'Task "${task.taskId}" is parked for a retry at '
              '${existingTask.nextAttemptAtMillis} and is not due at '
              '${context.clock.nowMillis} '
              '--> fix: resume it through ZfaTaskRunner.resumeDue once it is '
              'due, or leave it to the recovery sweep.',
        ),
      );
    }

    // A completed task carries its answer in its final checkpoint: reading it
    // needs no ownership, so the replay runs before the lease is touched.
    // Every other status must win the lease first — that is what stops two
    // runners from both executing phase 0.
    final resumedFrom = existingTask?.status;
    final acquisition = resumedFrom == ZfaTaskStatus.completed
        ? Result<ZfaTaskRecord?, AppFailure>.ok(existingTask)
        : await _acquireOrContend(task, existingTask, initialWire, context);
    if (acquisition.isErr) {
      return Result<O, AppFailure>.err(acquisition.errorOrNull!);
    }
    final owned = acquisition.valueOrNull;

    final existingCheckpoints = await storage.loadCheckpoints(task.taskId);
    final byIndex = <int, ZfaTaskCheckpoint>{};
    for (final checkpoint in existingCheckpoints) {
      if (checkpoint.phaseIndex < 0) continue;
      byIndex[checkpoint.phaseIndex] = checkpoint;
    }

    if (owned?.status == ZfaTaskStatus.completed) {
      final lastIndex = task.phases.length - 1;
      if (lastIndex < 0) {
        return Result<O, AppFailure>.ok(task.decodeFinalOutput(initialWire));
      }
      final last = byIndex[lastIndex];
      if (last != null &&
          last.status == ZfaCheckpointStatus.committed &&
          last.wireOutput != null) {
        return Result<O, AppFailure>.ok(
          task.decodeFinalOutput(last.wireOutput!),
        );
      }
      // A completed task must have a committed final checkpoint carrying its
      // output (the save-then-complete ordering guarantees it). Its absence is
      // storage corruption: surface it instead of silently re-running every
      // phase.
      return Result<O, AppFailure>.err(
        StorageFailure.fromTrusted(
          code: 'task_completed_missing_checkpoint',
          isRetryable: false,
          message:
              'Task "${task.taskId}" is marked completed but its final '
              'checkpoint (phase $lastIndex) is missing or uncommitted.',
        ),
      );
    }

    if (resumedFrom == ZfaTaskStatus.aborting) {
      final abortOutcome = await _compensateReverse(
        task: task,
        checkpointsByIndex: byIndex,
        startFromIndex: task.phases.length - 1,
        context: context,
        reason: 'resumed_abort_sweep',
        terminalStatus: ZfaTaskStatus.aborted,
      );
      return abortOutcome.fold(
        (_) => Result<O, AppFailure>.err(
          InterruptedFailure.fromTrusted(
            message: 'Task aborted during recovery sweep',
            traceId: context.traceId,
            isRetryable: false,
            code: 'interrupted_unsafe_in_flight',
          ),
        ),
        (failure) => Result<O, AppFailure>.err(failure),
      );
    }

    if (resumedFrom == ZfaTaskStatus.compensationFailed) {
      // Only the compensation is retried — never the phases — and only from
      // the highest checkpoint still awaiting one, so a compensation that
      // already succeeded is not run a second time.
      final retryOutcome = await _compensateReverse(
        task: task,
        checkpointsByIndex: byIndex,
        startFromIndex: _highestUncompensatedIndex(task, byIndex),
        context: context,
        reason: 'resumed_compensation_retry',
        terminalStatus: ZfaTaskStatus.aborted,
      );
      return retryOutcome.fold(
        (_) => Result<O, AppFailure>.err(
          InterruptedFailure.fromTrusted(
            message:
                'Task "${task.taskId}" was compensated after a failed '
                'compensation round; it is aborted.',
            traceId: context.traceId,
            isRetryable: false,
            code: 'interrupted_compensated',
          ),
        ),
        (failure) => Result<O, AppFailure>.err(failure),
      );
    }

    var currentWire = initialWire;

    for (var index = 0; index < task.phases.length; index++) {
      final phase = task.phases[index];
      final prior = byIndex[index];
      if (prior != null &&
          prior.status == ZfaCheckpointStatus.committed &&
          prior.wireOutput != null) {
        currentWire = prior.wireOutput!;
        continue;
      }

      try {
        context.throwIfCancelled();
      } on ZfaContextAbortedException catch (aborted) {
        final failure = aborted.failure;
        final abortOutcome = await _compensateReverse(
          task: task,
          checkpointsByIndex: byIndex,
          startFromIndex: index - 1,
          context: context,
          reason: failure.message,
          terminalStatus: ZfaTaskStatus.aborted,
        );
        return abortOutcome.fold(
          (_) => Result<O, AppFailure>.err(failure),
          (compensationFailure) =>
              Result<O, AppFailure>.err(compensationFailure),
        );
      }

      // Renewed between phases: a phase that ran long enough to lapse the
      // lease would otherwise let another owner acquire the task mid-run.
      if (!await _renewLease(task.taskId, context)) {
        return Result<O, AppFailure>.err(
          _leaseSuperseded(task.taskId, context),
        );
      }

      final pending = ZfaTaskCheckpoint.fromTrusted(
        taskId: task.taskId,
        taskName: task.name,
        taskVersion: task.version,
        phaseName: phase.name,
        phaseIndex: index,
        status: ZfaCheckpointStatus.pending,
        wireInput: currentWire,
        traceId: context.traceId,
      );
      if (!await storage.saveCheckpoint(pending, ownerId: ownerId)) {
        return Result<O, AppFailure>.err(
          _leaseSuperseded(task.taskId, context),
        );
      }
      byIndex[index] = pending;

      final runtime = _BoundPhaseRuntime(
        context: context,
        taskId: task.taskId,
        taskName: task.name,
        taskVersion: task.version,
        phaseName: phase.name,
        memo: memo,
        leaseDuration: leaseDuration,
        renewLeaseAt: _renewLeaseAt(task.taskId),
        runner: this,
      );

      late Result<Object?, AppFailure> stepResult;
      try {
        final typedInput = phase.decodeInput(currentWire);
        stepResult = await phase.execute(typedInput, runtime);
      } on AppFailure catch (failure) {
        stepResult = Result<Object?, AppFailure>.err(failure);
      } on Object catch (error) {
        stepResult = Result<Object?, AppFailure>.err(
          UnexpectedFailure.fromTrusted(
            message: 'Phase "${phase.name}" threw: $error',
            traceId: context.traceId,
            isRetryable: false,
          ),
        );
      }

      if (stepResult.isErr) {
        final failure = stepResult.errorOrNull!;
        final nowMillis = context.clock.nowMillis;
        final parkedChildDueMillis = runtime.parkedChildDueMillis;
        if (parkedChildDueMillis != null) {
          // A parked child is not this task's failure: the child owns its
          // retry budget, so this task parks until the child's next attempt
          // is due and does not spend one of its own attempts. Compensating
          // here would roll back a parent whose child is still scheduled to
          // run, and the child's side effects would land after the rollback.
          final recorded = await storage.recordAttempt(
            taskId: task.taskId,
            ownerId: ownerId,
            attemptCount: owned?.attemptCount ?? 0,
            nextAttemptAtMillis: parkedChildDueMillis,
            lastFailure: failure.toWire(),
            updatedAtMillis: nowMillis,
          );
          if (!recorded) {
            return Result<O, AppFailure>.err(
              _leaseSuperseded(task.taskId, context),
            );
          }
          return Result<O, AppFailure>.err(failure);
        }
        final policy = task.retryPolicy ?? retryPolicy;
        final attempt = (owned?.attemptCount ?? 0) + 1;
        final canRetry = failure.isRetryable && attempt < policy.maxAttempts;
        final recorded = await storage.recordAttempt(
          taskId: task.taskId,
          ownerId: ownerId,
          attemptCount: attempt,
          nextAttemptAtMillis: canRetry
              ? nowMillis +
                    policy
                        .delayFor(attempt: attempt, taskId: task.taskId)
                        .inMilliseconds
              : null,
          lastFailure: failure.toWire(),
          updatedAtMillis: nowMillis,
        );
        if (!recorded) {
          return Result<O, AppFailure>.err(
            _leaseSuperseded(task.taskId, context),
          );
        }
        // A retry is scheduled, not rolled back: the committed checkpoints
        // (the memo) stay intact, nothing is compensated, and the caller
        // receives the failure the next attempt will re-enter from.
        if (canRetry) return Result<O, AppFailure>.err(failure);
        final abortOutcome = await _compensateReverse(
          task: task,
          checkpointsByIndex: byIndex,
          startFromIndex: index,
          context: context,
          reason: failure.message,
          terminalStatus: ZfaTaskStatus.failed,
        );
        return abortOutcome.fold(
          (_) => Result<O, AppFailure>.err(failure),
          (compensationFailure) =>
              Result<O, AppFailure>.err(compensationFailure),
        );
      }

      final nextWire = phase.encodeOutput(stepResult.valueOrNull);
      final committed = ZfaTaskCheckpoint.fromTrusted(
        taskId: pending.taskId,
        taskName: pending.taskName,
        taskVersion: pending.taskVersion,
        phaseName: pending.phaseName,
        phaseIndex: pending.phaseIndex,
        status: ZfaCheckpointStatus.committed,
        wireInput: pending.wireInput,
        wireOutput: Map<String, Object?>.unmodifiable(nextWire),
        traceId: pending.traceId,
      );
      if (!await storage.saveCheckpoint(committed, ownerId: ownerId)) {
        return Result<O, AppFailure>.err(
          _leaseSuperseded(task.taskId, context),
        );
      }
      byIndex[index] = committed;
      currentWire = nextWire;
    }

    if (!await storage.updateTaskStatus(
      task.taskId,
      ZfaTaskStatus.completed,
      ownerId: ownerId,
    )) {
      return Result<O, AppFailure>.err(_leaseSuperseded(task.taskId, context));
    }
    return Result<O, AppFailure>.ok(task.decodeFinalOutput(currentWire));
  }

  /// Wins the task's lease, or reports the contention.
  ///
  /// The `ok` value is the record the run resumed **from** — its status is the
  /// resumption status (`running`, `aborting` or `compensationFailed`), which
  /// is what decides whether phases run or a reverse sweep resumes.
  Future<Result<ZfaTaskRecord?, AppFailure>> _acquireOrContend<I, O>(
    ZfaTask<I, O> task,
    ZfaTaskRecord? existingTask,
    Map<String, Object?> initialWire,
    ZfaContext context,
  ) async {
    final nowMillis = context.clock.nowMillis;
    final resumedFrom = existingTask?.status;
    final candidate = ZfaTaskRecord.fromTrusted(
      taskId: task.taskId,
      taskName: task.name,
      taskVersion: task.version,
      // A task resumed from a reverse sweep keeps unwinding; every other
      // resumption runs phases.
      status:
          resumedFrom == ZfaTaskStatus.aborting ||
              resumedFrom == ZfaTaskStatus.compensationFailed
          ? ZfaTaskStatus.aborting
          : ZfaTaskStatus.running,
      initialWireInput: initialWire,
      ownerId: ownerId,
      leaseExpiresAtMillis: nowMillis + leaseDuration.inMilliseconds,
      parentId: task.parentId,
      childKey: task.childKey,
      attemptCount: 0,
      createdAtMillis: nowMillis,
      updatedAtMillis: nowMillis,
    );

    if (await storage.tryAcquire(candidate, nowMillis: nowMillis)) {
      return Result<ZfaTaskRecord?, AppFailure>.ok(existingTask ?? candidate);
    }

    // Lost the race: the winner may have finished the task in the meantime,
    // in which case its answer is replayable rather than a contention.
    final settled = await storage.loadTask(task.taskId);
    if (settled?.status == ZfaTaskStatus.completed) {
      return Result<ZfaTaskRecord?, AppFailure>.ok(settled);
    }
    return Result<ZfaTaskRecord?, AppFailure>.err(
      ConflictFailure.fromTrusted(
        code: 'task_lease_contention',
        isRetryable: true,
        traceId: context.traceId,
        message:
            'Task "${task.taskId}" is leased to owner '
            '"${settled?.ownerId ?? 'unknown'}" until '
            '${settled?.leaseExpiresAtMillis ?? 0} millis '
            '--> fix: retry once the lease lapses, or let the owning '
            'runner finish.',
      ),
    );
  }

  /// Extends this runner's lease on [taskId] by one [leaseDuration].
  Future<bool> _renewLease(String taskId, ZfaContext context) => _renewLeaseAt(
    taskId,
  )(context.clock.nowMillis + leaseDuration.inMilliseconds);

  /// The same renewal, as the absolute expiry [ZfaPhaseRuntime.renewLease]
  /// passes in.
  Future<bool> Function(int newLeaseExpiresAtMillis) _renewLeaseAt(
    String taskId,
  ) =>
      (int newLeaseExpiresAtMillis) => storage.renewLease(
        taskId: taskId,
        ownerId: ownerId,
        newLeaseExpiresAtMillis: newLeaseExpiresAtMillis,
      );

  /// The cadence at which a parent's lease is renewed while one of its
  /// children runs: a third of [leaseDuration], so at least two renewals land
  /// inside every lease window.
  @visibleForTesting
  static Duration childLeaseRenewalInterval(Duration leaseDuration) =>
      Duration(microseconds: leaseDuration.inMicroseconds ~/ 3);

  ConflictFailure _leaseSuperseded(String taskId, ZfaContext context) =>
      ConflictFailure.fromTrusted(
        code: 'task_lease_superseded',
        isRetryable: false,
        traceId: context.traceId,
        message:
            'Task "$taskId" is no longer leased to owner "$ownerId": a new '
            'owner took over, so this write was fenced off instead of '
            'overwriting its progress.',
      );

  /// The highest phase index whose compensation has NOT succeeded yet, or `-1`.
  int _highestUncompensatedIndex<I, O>(
    ZfaTask<I, O> task,
    Map<int, ZfaTaskCheckpoint> checkpointsByIndex,
  ) {
    for (var index = task.phases.length - 1; index >= 0; index--) {
      final checkpoint = checkpointsByIndex[index];
      if (checkpoint == null) continue;
      if (_needsCompensation(task.phases[index], checkpoint)) return index;
    }
    return -1;
  }

  /// Whether [checkpoint] still awaits a compensation this phase declares.
  static bool _needsCompensation(
    ZfaTaskPhase<Object?, Object?> phase,
    ZfaTaskCheckpoint checkpoint,
  ) {
    if (checkpoint.status == ZfaCheckpointStatus.compensated) return false;
    if (checkpoint.status == ZfaCheckpointStatus.committed) {
      return checkpoint.wireOutput != null && phase.compensate != null;
    }
    return phase.compensatePending != null;
  }

  Future<Result<void, AppFailure>> _compensateReverse<I, O>({
    required ZfaTask<I, O> task,
    required Map<int, ZfaTaskCheckpoint> checkpointsByIndex,
    required int startFromIndex,
    required ZfaContext context,
    required String reason,
    required ZfaTaskStatus terminalStatus,
  }) async {
    if (!await storage.updateTaskStatus(
      task.taskId,
      ZfaTaskStatus.aborting,
      ownerId: ownerId,
    )) {
      return Result<void, AppFailure>.err(
        _leaseSuperseded(task.taskId, context),
      );
    }
    final cleanupContext = context.withoutCancellation();
    final failures = <AppFailure>[];
    var attempted = 0;

    for (var index = startFromIndex; index >= 0; index--) {
      final phase = task.phases[index];
      final checkpoint = checkpointsByIndex[index];
      if (checkpoint == null) continue;
      if (!_needsCompensation(phase, checkpoint)) continue;

      // Renewed before every compensation, mirroring the phase loop: a sweep
      // that outlives the lease would otherwise let another owner take over
      // after this compensation's side effect, and the retry would run that
      // non-idempotent compensation again from the still-unmarked checkpoint.
      if (!await _renewLease(task.taskId, cleanupContext)) {
        return Result<void, AppFailure>.err(
          _leaseSuperseded(task.taskId, cleanupContext),
        );
      }

      final runtime = _BoundPhaseRuntime(
        context: cleanupContext,
        taskId: task.taskId,
        taskName: task.name,
        taskVersion: task.version,
        phaseName: '${phase.name}:compensate',
        memo: memo,
        leaseDuration: leaseDuration,
        renewLeaseAt: _renewLeaseAt(task.taskId),
        runner: this,
      );

      attempted++;
      Result<void, AppFailure> compensation;
      try {
        if (checkpoint.status == ZfaCheckpointStatus.committed) {
          final output = phase.decodeOutput(checkpoint.wireOutput!);
          compensation = await phase.compensate!(output, runtime);
        } else {
          final input = phase.decodeInput(checkpoint.wireInput);
          compensation = await phase.compensatePending!(input, runtime);
        }
      } on AppFailure catch (failure) {
        compensation = Result<void, AppFailure>.err(failure);
      } on Object catch (error) {
        compensation = Result<void, AppFailure>.err(
          UnexpectedFailure.fromTrusted(
            message: 'Compensation for "${phase.name}" threw: $error',
            traceId: cleanupContext.traceId,
            isRetryable: false,
          ),
        );
      }

      if (compensation.isErr) {
        failures.add(compensation.errorOrNull!);
        continue;
      }

      // Record the progress: a compensation that already succeeded must never
      // be run again by the retry, because its side effect is not idempotent.
      if (!await storage.saveCheckpoint(
        checkpoint.copyWith(status: ZfaCheckpointStatus.compensated),
        ownerId: ownerId,
      )) {
        return Result<void, AppFailure>.err(
          _leaseSuperseded(task.taskId, context),
        );
      }
    }

    // The settle write is fenced too, but renewing first keeps the verdict
    // honest: a lease that lapsed during a long sweep is reported as lost
    // instead of being blamed on a storage failure.
    if (!await _renewLease(task.taskId, cleanupContext)) {
      return Result<void, AppFailure>.err(
        _leaseSuperseded(task.taskId, cleanupContext),
      );
    }

    // A half-undone task is NOT terminal: it parks in `compensationFailed` so
    // `listIncompleteTasks` returns it and the next sweep retries exactly the
    // compensations that failed.
    final settledStatus = failures.isEmpty
        ? terminalStatus
        : ZfaTaskStatus.compensationFailed;
    if (!await storage.updateTaskStatus(
      task.taskId,
      settledStatus,
      ownerId: ownerId,
    )) {
      return Result<void, AppFailure>.err(
        _leaseSuperseded(task.taskId, context),
      );
    }

    if (failures.isNotEmpty) {
      return Result<void, AppFailure>.err(
        CompositeAbortFailure.fromTrusted(
          message: reason,
          traceId: cleanupContext.traceId,
          isRetryable: false,
          code: 'composite_abort_failure',
          failures: List<AppFailure>.unmodifiable(failures),
          attemptedCompensations: attempted,
        ),
      );
    }
    return const Result<void, AppFailure>.ok(null);
  }
}

final class _BoundPhaseRuntime implements ZfaPhaseRuntime {
  @override
  final ZfaContext context;
  @override
  final String taskId;
  final String taskName;
  final int taskVersion;
  @override
  final String phaseName;
  final ZfaMemo memo;
  final Duration leaseDuration;
  final Future<bool> Function(int newLeaseExpiresAtMillis) renewLeaseAt;
  final ZfaTaskRunner runner;

  /// The due instant of a child this phase left parked, or `null`.
  ///
  /// [childTask] sets it when the child it refused to run (still waiting for
  /// its retry) or just ran (parked by its own retry) sits in
  /// [ZfaTaskStatus.waiting]: the child owns its retry schedule, so the phase
  /// loop parks this task until that instant instead of compensating it.
  int? get parkedChildDueMillis => _parkedChildDueMillis;
  int? _parkedChildDueMillis;

  _BoundPhaseRuntime({
    required this.context,
    required this.taskId,
    required this.taskName,
    required this.taskVersion,
    required this.phaseName,
    required this.memo,
    required this.leaseDuration,
    required this.renewLeaseAt,
    required this.runner,
  });

  @override
  Future<bool> renewLease() =>
      renewLeaseAt(context.clock.nowMillis + leaseDuration.inMilliseconds);

  @override
  Future<Result<O, AppFailure>> childTask<I, O>({
    required String childKey,
    required ZfaTask<I, O> Function(String parentId, String childKey) build,
  }) async {
    // Renewed before the child runs: a fan-out of N children outlives one
    // lease, and a lapsed lease would let another owner take the parent
    // between two children.
    if (!await renewLease()) {
      return Result<O, AppFailure>.err(
        runner._leaseSuperseded(taskId, context),
      );
    }
    final child = build(taskId, childKey);
    final expectedId = '$taskId/$childKey';
    if (child.taskId != expectedId) {
      return Result<O, AppFailure>.err(
        UnexpectedFailure.fromTrusted(
          code: 'child_task_id_mismatch',
          isRetryable: false,
          traceId: context.traceId,
          message:
              'Child task for key "$childKey" was built at "${child.taskId}" '
              'instead of "$expectedId" '
              '--> fix: build the child with parentId: "$taskId" and '
              'childKey: "$childKey", so a resumed parent replays it.',
        ),
      );
    }
    // A child parked by its own retry owns its schedule: running it again
    // before its due instant would defeat the backoff. The parent reports the
    // wait instead, and the phase loop parks itself until then.
    final parkedChild = await runner.storage.loadTask(expectedId);
    final parkedChildDueMillis = parkedChild?.nextAttemptAtMillis;
    if (parkedChild != null &&
        parkedChild.status == ZfaTaskStatus.waiting &&
        parkedChildDueMillis != null &&
        parkedChildDueMillis > context.clock.nowMillis) {
      return _parkedChildFailure(expectedId, parkedChildDueMillis);
    }
    // ... and kept renewed WHILE the child runs: one child can outlive a
    // lease too, and the renewal above covers only the gap between children.
    // A failed renewal means another owner took the parent, so the child's
    // answer is no longer recordable and is reported as a superseded lease.
    var parentLeaseLost = false;
    final renewalStop = Completer<void>();
    Timer? renewalTimer;
    // The renewal cadence runs on the WALL clock, never on `context.clock`:
    // the context is also the child's time source, and a virtual clock's
    // `sleep` advances simulated time, so renewing through it would leap the
    // child's deadlines and due comparisons forward. The wait is cancellable:
    // `finally` completes [renewalStop] and cancels the pending timer, so no
    // renewal closure outlives the child. A renewal that throws is treated as
    // a lost lease instead of escaping as an unhandled async error.
    final renewal = () async {
      final interval = ZfaTaskRunner.childLeaseRenewalInterval(leaseDuration);
      while (!renewalStop.isCompleted) {
        final tick = Completer<void>();
        renewalTimer = Timer(interval, () {
          if (!tick.isCompleted) tick.complete();
        });
        await Future.any<void>(<Future<void>>[tick.future, renewalStop.future]);
        renewalTimer?.cancel();
        if (renewalStop.isCompleted) return;
        try {
          if (!await renewLease()) {
            parentLeaseLost = true;
            return;
          }
        } on Object {
          parentLeaseLost = true;
          return;
        }
      }
    }();
    unawaited(renewal);
    try {
      final childResult = await runner.runOrResume(child, context);
      if (parentLeaseLost) {
        return Result<O, AppFailure>.err(
          runner._leaseSuperseded(taskId, context),
        );
      }
      if (childResult.isErr) {
        // The child answered a retryable failure and parked itself: remember
        // the wait so the loop suspends this task instead of failing it.
        final settledChild = await runner.storage.loadTask(expectedId);
        if (settledChild != null &&
            settledChild.status == ZfaTaskStatus.waiting) {
          _parkedChildDueMillis =
              settledChild.nextAttemptAtMillis ?? context.clock.nowMillis;
        }
      }
      return childResult;
    } finally {
      if (!renewalStop.isCompleted) renewalStop.complete();
      renewalTimer?.cancel();
    }
  }

  /// The report of a child parked until [dueMillis], with the wait recorded
  /// for the phase loop.
  Result<O, AppFailure> _parkedChildFailure<O>(String childId, int dueMillis) {
    _parkedChildDueMillis = dueMillis;
    return Result<O, AppFailure>.err(
      ConflictFailure.fromTrusted(
        code: 'child_task_waiting',
        isRetryable: true,
        traceId: context.traceId,
        message:
            'Child task "$childId" is parked until $dueMillis millis '
            '--> fix: let its retry run at that instant; the parent resumes '
            'then instead of compensating a child that is still scheduled.',
      ),
    );
  }

  @override
  String idempotencyKey([String? suffix]) =>
      suffix == null ? '$taskId:$phaseName' : '$taskId:$phaseName:$suffix';

  @override
  Future<T> memoize<T>({
    required String key,
    required Map<String, Object?> Function(T value) toWire,
    required T Function(Map<String, Object?> wire) fromWire,
    required Future<T> Function() compute,
  }) => memo.getOrCompute<T>(
    taskId: taskId,
    taskName: taskName,
    taskVersion: taskVersion,
    memoKey: '$phaseName:$key',
    toWire: toWire,
    fromWire: fromWire,
    compute: compute,
  );
}

/// Standalone declarative durable workflow base class.
abstract base class ZfaDurableUseCase<I extends ZorphyIntentBase, O> {
  final ZfaTaskRunner runner;

  const ZfaDurableUseCase(this.runner);

  ZfaTask<I, O> buildTask(I input);

  Future<Result<O, AppFailure>> call(I input, ZfaContext context) =>
      runner.runOrResume(buildTask(input), context);

  ZfaUseCase<I, O> toUseCase() => _DurableUseCaseAdapter<I, O>(this);
}

final class _DurableUseCaseAdapter<I extends ZorphyIntentBase, O>
    extends ZfaUseCase<I, O> {
  final ZfaDurableUseCase<I, O> durable;

  _DurableUseCaseAdapter(this.durable);

  @override
  Future<O> execute(I intent, ZfaContext context) async {
    final result = await durable.call(intent, context);
    return result.fold((value) => value, (failure) => throw failure);
  }
}
