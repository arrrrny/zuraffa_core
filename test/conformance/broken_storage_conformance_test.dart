import 'dart:async';

import 'package:test/test.dart';
import 'package:zuraffa_core/durable.dart';
import 'package:zuraffa_core/testing.dart';

/// The negative half of the storage conformance suites.
///
/// `in_memory_storage_conformance_test.dart` proves the suites PASS against the
/// reference backends. That alone cannot tell a load-bearing suite from one
/// that asserts nothing: a suite of vacuous checks is equally green. This file
/// is the proof the suites REJECT. Each case wraps a correct in-memory backend
/// and breaks exactly one contract clause — the method-level contracts
/// documented on `ZfaTaskStorage`, `ZfaIdempotencyStorage`, `ZfaJournalStorage`
/// and `ZfaOutboxStorage`, which every real backend (JSONL, SQLite) must
/// satisfy — and its suite must go red. A broken backend that passes is a
/// clause the suite does not assert.
///
/// The control group runs the same suites through the same recording harness
/// against an unbroken backend and must see zero failures, so every rejection
/// below is attributable to the broken clause and not to the harness.

/// A real [ZfaConformanceHarness] whose registration callbacks record into
/// tables instead of running tests, so one caller can execute a whole suite and
/// collect every failure without the first one aborting the run. The assertion
/// callbacks delegate to `package:test`, so a rejection is a genuine
/// deep-equality failure.
///
/// [ZfaConformanceHarness] is `final` (the kernel's sealed-by-default rule), so
/// it is constructed here, never implemented.
final class _SuiteRecorder {
  final Map<String, FutureOr<void> Function()> _tests =
      <String, FutureOr<void> Function()>{};
  final List<String> _groupStack = <String>[];

  ZfaConformanceHarness get harness => ZfaConformanceHarness(
    group: (description, body) {
      _groupStack.add(description);
      try {
        body();
      } finally {
        _groupStack.removeLast();
      }
    },
    test: (description, body) {
      final name = '${_groupStack.join(' ')} $description'.trim();
      if (_tests.containsKey(name)) {
        throw StateError('duplicate suite test name: $name');
      }
      _tests[name] = body;
    },
    expectEqual: expect,
    fail: _fail,
  );

  static Never _fail(String message) => throw TestFailure(message);

  int get registeredCount => _tests.length;

  /// The names of the suite tests that fail, executed one by one.
  Future<Set<String>> failures() async {
    final failed = <String>{};
    for (final entry in _tests.entries) {
      try {
        await entry.value();
      } on Object {
        failed.add(entry.key);
      }
    }
    return failed;
  }
}

/// Registers one whole suite through a fresh recorder and reports which of its
/// tests fail.
Future<Set<String>> _rejections(
  void Function(_SuiteRecorder recorder) register,
) async {
  final recorder = _SuiteRecorder();
  register(recorder);
  return recorder.failures();
}

/// Asserts the suite tests named in [expected] — the ones whose assertions
/// pin the clause [breakage] breaks — are among the [rejections].
///
/// Requiring the targeted tests, and not merely a non-empty set, is what makes
/// each case a proof about ITS clause: a backend that breaks one clause often
/// trips several suite tests incidentally, and "something went red" would let
/// a case pass on an assertion that has nothing to do with the clause named.
void _expectRejected(
  Set<String> rejections,
  String breakage, {
  required List<String> expected,
}) {
  for (final test in expected) {
    expect(
      rejections,
      contains(test),
      reason:
          'the suite ACCEPTED a backend that $breakage in "$test" — the '
          'clause it breaks is not asserted there',
    );
  }
  expect(
    rejections,
    isNotEmpty,
    reason:
        'the suite ACCEPTED a backend that $breakage — the clause it '
        'breaks is not asserted by the suite',
  );
}

/// The suite-test names (group prefix stripped) each clause is pinned by.
abstract final class _On {
  static const taskUpsert =
      'ZfaTaskStorage conformance suite upserts task records idempotently and '
      'transitions task status';
  static const taskIncomplete =
      'ZfaTaskStorage conformance suite listIncompleteTasks returns only '
      'running and aborting tasks';
  static const taskCheckpoints =
      'ZfaTaskStorage conformance suite saves and updates phase checkpoints by '
      '(taskId, phaseName) without duplicates';
  static const taskCompact =
      'ZfaTaskStorage conformance suite compactCompletedBefore evicts oldest '
      'terminal tasks and checkpoints while retaining recent and incomplete '
      'tasks';
  static const taskReopen =
      'ZfaTaskStorage conformance suite persists tasks and checkpoints across '
      'handle close and reopen';

  static const idemAcquire =
      'ZfaIdempotencyStorage conformance suite returns null for unknown '
      'requestId and acquires fresh inFlight lease';
  static const idemExpiry =
      'ZfaIdempotencyStorage conformance suite blocks safe takeover before '
      'lease expiry and allows takeover at exact expiry boundary';
  static const idemFence =
      'ZfaIdempotencyStorage conformance suite crash-fences unsafe inFlight '
      'records permanently even after lease expiry';
  static const idemRenew =
      'ZfaIdempotencyStorage conformance suite renews lease only for active '
      'owner and rejects re-acquire after commit';
  static const idemRelease =
      'ZfaIdempotencyStorage conformance suite release removes inFlight record '
      'only for matching owner and never removes committed records';
  static const idemCompact =
      'ZfaIdempotencyStorage conformance suite compactExpired evicts committed '
      'records strictly older than beforeMillis while preserving boundary and '
      'inFlight records';
  static const idemReopen =
      'ZfaIdempotencyStorage conformance suite persists committed outputs and '
      'unsafe crash fences across handle close and reopen';

  static const journalAppend =
      'ZfaJournalStorage conformance suite appends WAL records, tracks '
      'maxSequence, marks committed, and compacts through sequenceNumber';
  static const journalReopen =
      'ZfaJournalStorage conformance suite retains uncommitted records and '
      'maxSequence across handle close and reopen';

  static const outboxEnqueue =
      'ZfaOutboxStorage conformance suite enqueues pending entries in FIFO '
      'order, marks delivered, replaces pending, and compacts delivered';
  static const outboxReopen =
      'ZfaOutboxStorage conformance suite persists pending entries and '
      'delivered tombstones across handle close and reopen';
}

void main() {
  group('control — an unbroken backend is accepted by every suite', () {
    test('ZfaTaskStorage', () async {
      final rejected = await _rejections(
        (recorder) => runTaskStorageConformanceSuite<InMemoryTaskStorage>(
          harness: recorder.harness,
          createBackingStore: () async => InMemoryTaskStorage(),
          openHandle: (inner) async => inner,
          closeHandle: (_) async {},
        ),
      );
      expect(rejected, isEmpty);
    });
    test('ZfaIdempotencyStorage', () async {
      final rejected = await _rejections(
        (recorder) =>
            runIdempotencyStorageConformanceSuite<InMemoryIdempotencyStorage>(
              harness: recorder.harness,
              createBackingStore: () async => InMemoryIdempotencyStorage(),
              openHandle: (inner) async => inner,
              closeHandle: (_) async {},
            ),
      );
      expect(rejected, isEmpty);
    });
    test('ZfaJournalStorage', () async {
      final rejected = await _rejections(
        (recorder) => runJournalStorageConformanceSuite<InMemoryJournalStorage>(
          harness: recorder.harness,
          createBackingStore: () async => InMemoryJournalStorage(),
          openHandle: (inner) async => inner,
          closeHandle: (_) async {},
        ),
      );
      expect(rejected, isEmpty);
    });
    test('ZfaOutboxStorage', () async {
      final rejected = await _rejections(
        (recorder) => runOutboxStorageConformanceSuite<InMemoryOutboxStorage>(
          harness: recorder.harness,
          createBackingStore: () async => InMemoryOutboxStorage(),
          openHandle: (inner) async => inner,
          closeHandle: (_) async {},
        ),
      );
      expect(rejected, isEmpty);
    });
  });

  group('ZfaTaskStorage — the suite rejects a backend that', () {
    Future<Set<String>> run(
      ZfaTaskStorage Function(InMemoryTaskStorage inner) wrap,
    ) => _rejections(
      (recorder) => runTaskStorageConformanceSuite<InMemoryTaskStorage>(
        harness: recorder.harness,
        createBackingStore: () async => InMemoryTaskStorage(),
        openHandle: (inner) async => wrap(inner),
        closeHandle: (_) async {},
      ),
    );

    test('drops the task write (upsertTask is a no-op)', () async {
      _expectRejected(
        await run(_DropsTaskWrites.new),
        'drops the task write (upsertTask is a no-op)',
        expected: [_On.taskUpsert],
      );
    });
    test('returns null from loadTask for a stored task', () async {
      _expectRejected(
        await run(_ForgetsTasks.new),
        'returns null from loadTask for a stored task',
        expected: [_On.taskUpsert],
      );
    });
    test('ignores updateTaskStatus', () async {
      _expectRejected(
        await run(_IgnoresStatusUpdates.new),
        'ignores updateTaskStatus',
        expected: [_On.taskUpsert],
      );
    });
    test('lists terminal tasks as incomplete', () async {
      _expectRejected(
        await run(_ListsTerminalAsIncomplete.new),
        'lists terminal tasks as incomplete',
        expected: [_On.taskIncomplete],
      );
    });
    test('appends checkpoints instead of replacing by phaseName', () async {
      _expectRejected(
        await run(_DuplicatesCheckpoints.new),
        'appends checkpoints instead of replacing by phaseName',
        expected: [_On.taskCheckpoints],
      );
    });
    test('returns no checkpoints', () async {
      _expectRejected(
        await run(_ForgetsCheckpoints.new),
        'returns no checkpoints',
        expected: [_On.taskCheckpoints],
      );
    });
    test('never evicts on compaction', () async {
      _expectRejected(
        await run(_NeverCompacts.new),
        'never evicts on compaction',
        expected: [_On.taskCompact],
      );
    });
    test('evicts the newest terminal task instead of the oldest', () async {
      _expectRejected(
        await run(_EvictsNewestFirst.new),
        'evicts the newest terminal task instead of the oldest',
        expected: [_On.taskCompact],
      );
    });
    test('loses its state when the handle is reopened', () async {
      // The suite opens a handle, writes, closes it and opens a second handle
      // on the same backing store. A backend that hands back a FRESH store on
      // the second open is one that persisted nothing.
      var opens = 0;
      final rejected = await _rejections(
        (recorder) => runTaskStorageConformanceSuite<void>(
          harness: recorder.harness,
          createBackingStore: () async {},
          openHandle: (_) async {
            opens++;
            return InMemoryTaskStorage();
          },
          closeHandle: (_) async {},
        ),
      );
      expect(opens, greaterThan(1), reason: 'the reopen test must have run');
      _expectRejected(
        rejected,
        'loses its state when the handle is reopened',
        expected: [_On.taskReopen],
      );
    });
  });

  group('ZfaIdempotencyStorage — the suite rejects a backend that', () {
    Future<Set<String>> run(
      ZfaIdempotencyStorage Function(InMemoryIdempotencyStorage inner) wrap,
    ) => _rejections(
      (recorder) =>
          runIdempotencyStorageConformanceSuite<InMemoryIdempotencyStorage>(
            harness: recorder.harness,
            createBackingStore: () async => InMemoryIdempotencyStorage(),
            openHandle: (inner) async => wrap(inner),
            closeHandle: (_) async {},
          ),
    );

    test('forgets acquired leases (load returns null)', () async {
      _expectRejected(
        await run(_ForgetsLeases.new),
        'forgets acquired leases (load returns null)',
        expected: [_On.idemAcquire, _On.idemRenew, _On.idemRelease],
      );
    });
    test('always reports tryAcquire as false', () async {
      _expectRejected(
        await run(_NeverAcquires.new),
        'always reports tryAcquire as false',
        expected: [_On.idemAcquire],
      );
    });
    test('allows safe takeover before lease expiry', () async {
      _expectRejected(
        await run(_AllowsEarlyTakeover.new),
        'allows safe takeover before lease expiry',
        expected: [_On.idemExpiry],
      );
    });
    test('blocks safe takeover at the exact expiry boundary', () async {
      _expectRejected(
        await run(_BlocksExactExpiryTakeover.new),
        'blocks safe takeover at the exact expiry boundary',
        expected: [_On.idemExpiry],
      );
    });
    test(
      'lets an unsafe in-flight record be re-acquired after lease expiry',
      () async {
        _expectRejected(
          await run(_ReacquiresUnsafe.new),
          'lets an unsafe in-flight record be re-acquired after lease expiry',
          expected: [_On.idemFence],
        );
      },
    );
    test('re-acquires a committed record', () async {
      _expectRejected(
        await run(_ReacquiresCommitted.new),
        're-acquires a committed record',
        expected: [_On.idemRenew],
      );
    });
    test('lets a non-owner renew the lease', () async {
      _expectRejected(
        await run(_RenewsForAnyone.new),
        'lets a non-owner renew the lease',
        expected: [_On.idemRenew],
      );
    });
    test('ignores renew (never extends the lease)', () async {
      _expectRejected(
        await run(_IgnoresRenew.new),
        'ignores renew (never extends the lease)',
        expected: [_On.idemRenew],
      );
    });
    test('renews a committed record', () async {
      _expectRejected(
        await run(_RenewsCommitted.new),
        'renews a committed record',
        expected: [_On.idemRenew],
      );
    });
    test('lets a non-owner release an in-flight lease', () async {
      _expectRejected(
        await run(_ReleasesForAnyone.new),
        'lets a non-owner release an in-flight lease',
        expected: [_On.idemRelease],
      );
    });
    test('lets release remove a committed record', () async {
      _expectRejected(
        await run(_ReleasesCommitted.new),
        'lets release remove a committed record',
        expected: [_On.idemRelease],
      );
    });
    test('ignores release (never removes in-flight records)', () async {
      _expectRejected(
        await run(_IgnoresRelease.new),
        'ignores release (never removes in-flight records)',
        expected: [_On.idemRelease],
      );
    });
    test('evicts committed records at the compaction boundary', () async {
      _expectRejected(
        await run(_EvictsBoundaryRecord.new),
        'evicts committed records at the compaction boundary',
        expected: [_On.idemCompact],
      );
    });
    test('evicts in-flight records during compaction', () async {
      _expectRejected(
        await run(_EvictsInFlight.new),
        'evicts in-flight records during compaction',
        expected: [_On.idemCompact],
      );
    });
    test('never evicts on compaction', () async {
      _expectRejected(
        await run(_NeverEvicts.new),
        'never evicts on compaction',
        expected: [_On.idemCompact],
      );
    });
    test('never commits (leaves records in-flight)', () async {
      _expectRejected(
        await run(_NeverCommits.new),
        'never commits (leaves records in-flight)',
        expected: [_On.idemRenew],
      );
    });
    test('loses its state when the handle is reopened', () async {
      var opens = 0;
      final rejected = await _rejections(
        (recorder) => runIdempotencyStorageConformanceSuite<void>(
          harness: recorder.harness,
          createBackingStore: () async {},
          openHandle: (_) async {
            opens++;
            return InMemoryIdempotencyStorage();
          },
          closeHandle: (_) async {},
        ),
      );
      expect(opens, greaterThan(1), reason: 'the reopen test must have run');
      _expectRejected(
        rejected,
        'loses its state when the handle is reopened',
        expected: [_On.idemReopen],
      );
    });
  });

  group('ZfaJournalStorage — the suite rejects a backend that', () {
    Future<Set<String>> run(
      ZfaJournalStorage Function(InMemoryJournalStorage inner) wrap,
    ) => _rejections(
      (recorder) => runJournalStorageConformanceSuite<InMemoryJournalStorage>(
        harness: recorder.harness,
        createBackingStore: () async => InMemoryJournalStorage(),
        openHandle: (inner) async => wrap(inner),
        closeHandle: (_) async {},
      ),
    );

    test('drops appends (append is a no-op)', () async {
      _expectRejected(
        await run(_DropsAppends.new),
        'drops appends (append is a no-op)',
        expected: [_On.journalAppend],
      );
    });
    test('stops tracking maxSequence', () async {
      _expectRejected(
        await run(_ForgetsMaxSequence.new),
        'stops tracking maxSequence',
        expected: [_On.journalAppend],
      );
    });
    test('ignores markCommitted', () async {
      _expectRejected(
        await run(_IgnoresMarkCommitted.new),
        'ignores markCommitted',
        expected: [_On.journalAppend],
      );
    });
    test('reports committed records as uncommitted', () async {
      _expectRejected(
        await run(_CommittedAsUncommitted.new),
        'reports committed records as uncommitted',
        expected: [_On.journalAppend],
      );
    });
    test('never evicts on compaction', () async {
      _expectRejected(
        await run(_JournalNeverCompacts.new),
        'never evicts on compaction',
        expected: [_On.journalAppend],
      );
    });
    test('drops the boundary sequence on compaction', () async {
      _expectRejected(
        await run(_DropsBoundarySequence.new),
        'drops the boundary sequence on compaction',
        expected: [_On.journalAppend],
      );
    });
    test('returns no records from readAll', () async {
      _expectRejected(
        await run(_ForgetsJournalRecords.new),
        // The reopen test reads back through `readUncommitted`, so a
        // readAll-only breakage is pinned by the append test alone.
        'returns no records from readAll',
        expected: [_On.journalAppend],
      );
    });
    test('loses its state when the handle is reopened', () async {
      var opens = 0;
      final rejected = await _rejections(
        (recorder) => runJournalStorageConformanceSuite<void>(
          harness: recorder.harness,
          createBackingStore: () async {},
          openHandle: (_) async {
            opens++;
            return InMemoryJournalStorage();
          },
          closeHandle: (_) async {},
        ),
      );
      expect(opens, greaterThan(1), reason: 'the reopen test must have run');
      _expectRejected(
        rejected,
        'loses its state when the handle is reopened',
        expected: [_On.journalReopen],
      );
    });
  });

  group('ZfaOutboxStorage — the suite rejects a backend that', () {
    Future<Set<String>> run(
      ZfaOutboxStorage Function(InMemoryOutboxStorage inner) wrap,
    ) => _rejections(
      (recorder) => runOutboxStorageConformanceSuite<InMemoryOutboxStorage>(
        harness: recorder.harness,
        createBackingStore: () async => InMemoryOutboxStorage(),
        openHandle: (inner) async => wrap(inner),
        closeHandle: (_) async {},
      ),
    );

    test('drops enqueues (enqueue is a no-op)', () async {
      _expectRejected(
        await run(_DropsEnqueues.new),
        'drops enqueues (enqueue is a no-op)',
        expected: [_On.outboxEnqueue],
      );
    });
    test('returns no pending entries', () async {
      _expectRejected(
        await run(_ForgetsPending.new),
        'returns no pending entries',
        expected: [_On.outboxEnqueue],
      );
    });
    test('ignores markDelivered', () async {
      _expectRejected(
        await run(_IgnoresMarkDelivered.new),
        'ignores markDelivered',
        expected: [_On.outboxEnqueue],
      );
    });
    test('throws on an unknown markDelivered id', () async {
      _expectRejected(
        await run(_ThrowsOnDuplicateDelivery.new),
        'throws on an unknown markDelivered id',
        expected: [_On.outboxEnqueue],
      );
    });
    test('ignores replacePending', () async {
      _expectRejected(
        await run(_IgnoresReplacePending.new),
        'ignores replacePending',
        expected: [_On.outboxEnqueue],
      );
    });
    test('appends on replacePending instead of replacing', () async {
      _expectRejected(
        await run(_AppendsOnReplace.new),
        'appends on replacePending instead of replacing',
        expected: [_On.outboxEnqueue],
      );
    });
    test('evicts pending entries on compaction', () async {
      _expectRejected(
        await run(_CompactsPending.new),
        'evicts pending entries on compaction',
        expected: [_On.outboxEnqueue],
      );
    });
    test('serves pending entries LIFO instead of FIFO', () async {
      _expectRejected(
        await run(_ServesLifo.new),
        'serves pending entries LIFO instead of FIFO',
        expected: [_On.outboxEnqueue],
      );
    });
    test('loses its state when the handle is reopened', () async {
      var opens = 0;
      final rejected = await _rejections(
        (recorder) => runOutboxStorageConformanceSuite<void>(
          harness: recorder.harness,
          createBackingStore: () async {},
          openHandle: (_) async {
            opens++;
            return InMemoryOutboxStorage();
          },
          closeHandle: (_) async {},
        ),
      );
      expect(opens, greaterThan(1), reason: 'the reopen test must have run');
      _expectRejected(
        rejected,
        'loses its state when the handle is reopened',
        expected: [_On.outboxReopen],
      );
    });

    // NOT a rejection, and deliberately so. "compactDelivered drops every
    // delivered tombstone" is unobservable through the [ZfaOutboxStorage]
    // interface: a tombstone is write-only state (`markDelivered` adds it,
    // `compactDelivered` clears it, nothing ever reads it back), so no suite
    // assertion can tell a compacting backend from a non-compacting one. The
    // observable half of the clause — compaction never touches pending
    // entries — is pinned just above. This control is inverted on purpose:
    // should tombstones ever become observable, it goes red and the clause
    // must then be asserted by the suite instead.
    test(
      'ACCEPTS a no-op compactDelivered (tombstones are unobservable)',
      () async {
        final rejected = await run(_NeverCompactsTombstones.new);
        expect(rejected, isEmpty);
      },
    );
  });
}

// ---------------------------------------------------------------------------
// ZfaTaskStorage
// ---------------------------------------------------------------------------

/// [ZfaTaskStorage] backends that each break one clause.
final class _DropsTaskWrites implements ZfaTaskStorage {
  _DropsTaskWrites(this._inner);
  final InMemoryTaskStorage _inner;

  @override
  Future<void> upsertTask(ZfaTaskRecord record) async {}
  @override
  Future<ZfaTaskRecord?> loadTask(String taskId) => _inner.loadTask(taskId);
  @override
  Future<void> updateTaskStatus(String taskId, ZfaTaskStatus status) =>
      _inner.updateTaskStatus(taskId, status);
  @override
  Future<List<ZfaTaskRecord>> listIncompleteTasks() =>
      _inner.listIncompleteTasks();
  @override
  Future<void> saveCheckpoint(ZfaTaskCheckpoint checkpoint) =>
      _inner.saveCheckpoint(checkpoint);
  @override
  Future<List<ZfaTaskCheckpoint>> loadCheckpoints(String taskId) =>
      _inner.loadCheckpoints(taskId);
  @override
  Future<void> compactCompletedBefore(int maxRetainedCompleted) =>
      _inner.compactCompletedBefore(maxRetainedCompleted);
}

/// Forgets every task: writes land, but nothing reads them back.
final class _ForgetsTasks implements ZfaTaskStorage {
  _ForgetsTasks(this._inner);
  final InMemoryTaskStorage _inner;

  @override
  Future<void> upsertTask(ZfaTaskRecord record) => _inner.upsertTask(record);
  @override
  Future<ZfaTaskRecord?> loadTask(String taskId) async => null;
  @override
  Future<void> updateTaskStatus(String taskId, ZfaTaskStatus status) =>
      _inner.updateTaskStatus(taskId, status);
  @override
  Future<List<ZfaTaskRecord>> listIncompleteTasks() =>
      _inner.listIncompleteTasks();
  @override
  Future<void> saveCheckpoint(ZfaTaskCheckpoint checkpoint) =>
      _inner.saveCheckpoint(checkpoint);
  @override
  Future<List<ZfaTaskCheckpoint>> loadCheckpoints(String taskId) =>
      _inner.loadCheckpoints(taskId);
  @override
  Future<void> compactCompletedBefore(int maxRetainedCompleted) =>
      _inner.compactCompletedBefore(maxRetainedCompleted);
}

/// Accepts `updateTaskStatus` and does nothing with it.
final class _IgnoresStatusUpdates implements ZfaTaskStorage {
  _IgnoresStatusUpdates(this._inner);
  final InMemoryTaskStorage _inner;

  @override
  Future<void> upsertTask(ZfaTaskRecord record) => _inner.upsertTask(record);
  @override
  Future<ZfaTaskRecord?> loadTask(String taskId) => _inner.loadTask(taskId);
  @override
  Future<void> updateTaskStatus(String taskId, ZfaTaskStatus status) async {}
  @override
  Future<List<ZfaTaskRecord>> listIncompleteTasks() =>
      _inner.listIncompleteTasks();
  @override
  Future<void> saveCheckpoint(ZfaTaskCheckpoint checkpoint) =>
      _inner.saveCheckpoint(checkpoint);
  @override
  Future<List<ZfaTaskCheckpoint>> loadCheckpoints(String taskId) =>
      _inner.loadCheckpoints(taskId);
  @override
  Future<void> compactCompletedBefore(int maxRetainedCompleted) =>
      _inner.compactCompletedBefore(maxRetainedCompleted);
}

/// Reports terminal (completed / failed / aborted) tasks as still incomplete.
final class _ListsTerminalAsIncomplete implements ZfaTaskStorage {
  _ListsTerminalAsIncomplete(this._inner);
  final InMemoryTaskStorage _inner;

  @override
  Future<void> upsertTask(ZfaTaskRecord record) => _inner.upsertTask(record);
  @override
  Future<ZfaTaskRecord?> loadTask(String taskId) => _inner.loadTask(taskId);
  @override
  Future<void> updateTaskStatus(String taskId, ZfaTaskStatus status) =>
      _inner.updateTaskStatus(taskId, status);

  @override
  Future<List<ZfaTaskRecord>> listIncompleteTasks() async {
    final all = await _inner.listIncompleteTasks();
    final terminal = <ZfaTaskRecord>[];
    for (final id in const <String>[
      'Task:completed',
      'Task:failed',
      'Task:aborted',
    ]) {
      final record = await _inner.loadTask(id);
      if (record != null) terminal.add(record);
    }
    return <ZfaTaskRecord>[...all, ...terminal];
  }

  @override
  Future<void> saveCheckpoint(ZfaTaskCheckpoint checkpoint) =>
      _inner.saveCheckpoint(checkpoint);
  @override
  Future<List<ZfaTaskCheckpoint>> loadCheckpoints(String taskId) =>
      _inner.loadCheckpoints(taskId);
  @override
  Future<void> compactCompletedBefore(int maxRetainedCompleted) =>
      _inner.compactCompletedBefore(maxRetainedCompleted);
}

/// Saves a checkpoint twice, so re-saving a phase appends instead of
/// replacing by `(taskId, phaseName)`.
final class _DuplicatesCheckpoints implements ZfaTaskStorage {
  _DuplicatesCheckpoints(this._inner);
  final InMemoryTaskStorage _inner;

  @override
  Future<void> upsertTask(ZfaTaskRecord record) => _inner.upsertTask(record);
  @override
  Future<ZfaTaskRecord?> loadTask(String taskId) => _inner.loadTask(taskId);
  @override
  Future<void> updateTaskStatus(String taskId, ZfaTaskStatus status) =>
      _inner.updateTaskStatus(taskId, status);
  @override
  Future<List<ZfaTaskRecord>> listIncompleteTasks() =>
      _inner.listIncompleteTasks();
  @override
  Future<void> saveCheckpoint(ZfaTaskCheckpoint checkpoint) async {
    await _inner.saveCheckpoint(checkpoint);
    // A distinct phase name per save defeats the inner store's replace-by-
    // phase so every save appends a new entry.
    await _inner.saveCheckpoint(
      checkpoint.copyWith(phaseName: '${checkpoint.phaseName}#copy'),
    );
  }

  @override
  Future<List<ZfaTaskCheckpoint>> loadCheckpoints(String taskId) =>
      _inner.loadCheckpoints(taskId);
  @override
  Future<void> compactCompletedBefore(int maxRetainedCompleted) =>
      _inner.compactCompletedBefore(maxRetainedCompleted);
}

/// Always answers `[]` from `loadCheckpoints`.
final class _ForgetsCheckpoints implements ZfaTaskStorage {
  _ForgetsCheckpoints(this._inner);
  final InMemoryTaskStorage _inner;

  @override
  Future<void> upsertTask(ZfaTaskRecord record) => _inner.upsertTask(record);
  @override
  Future<ZfaTaskRecord?> loadTask(String taskId) => _inner.loadTask(taskId);
  @override
  Future<void> updateTaskStatus(String taskId, ZfaTaskStatus status) =>
      _inner.updateTaskStatus(taskId, status);
  @override
  Future<List<ZfaTaskRecord>> listIncompleteTasks() =>
      _inner.listIncompleteTasks();
  @override
  Future<void> saveCheckpoint(ZfaTaskCheckpoint checkpoint) =>
      _inner.saveCheckpoint(checkpoint);
  @override
  Future<List<ZfaTaskCheckpoint>> loadCheckpoints(String taskId) async =>
      const <ZfaTaskCheckpoint>[];
  @override
  Future<void> compactCompletedBefore(int maxRetainedCompleted) =>
      _inner.compactCompletedBefore(maxRetainedCompleted);
}

/// `compactCompletedBefore` is a no-op.
final class _NeverCompacts implements ZfaTaskStorage {
  _NeverCompacts(this._inner);
  final InMemoryTaskStorage _inner;

  @override
  Future<void> upsertTask(ZfaTaskRecord record) => _inner.upsertTask(record);
  @override
  Future<ZfaTaskRecord?> loadTask(String taskId) => _inner.loadTask(taskId);
  @override
  Future<void> updateTaskStatus(String taskId, ZfaTaskStatus status) =>
      _inner.updateTaskStatus(taskId, status);
  @override
  Future<List<ZfaTaskRecord>> listIncompleteTasks() =>
      _inner.listIncompleteTasks();
  @override
  Future<void> saveCheckpoint(ZfaTaskCheckpoint checkpoint) =>
      _inner.saveCheckpoint(checkpoint);
  @override
  Future<List<ZfaTaskCheckpoint>> loadCheckpoints(String taskId) =>
      _inner.loadCheckpoints(taskId);
  @override
  Future<void> compactCompletedBefore(int maxRetainedCompleted) async {}
}

/// Evicts the NEWEST terminal tasks first instead of the oldest.
///
/// It keeps its own terminal order (newest first) and evicts from the front of
/// that list, so with `maxRetainedCompleted = 1` the OLDEST terminal task
/// survives and the newest ones go.
final class _EvictsNewestFirst implements ZfaTaskStorage {
  _EvictsNewestFirst(this._inner);
  final InMemoryTaskStorage _inner;
  final List<String> _terminalNewestFirst = <String>[];

  void _noteTerminal(ZfaTaskStatus status, String taskId) {
    if (status == ZfaTaskStatus.completed ||
        status == ZfaTaskStatus.failed ||
        status == ZfaTaskStatus.aborted) {
      _terminalNewestFirst
        ..remove(taskId)
        ..insert(0, taskId);
    }
  }

  @override
  Future<void> upsertTask(ZfaTaskRecord record) {
    _noteTerminal(record.status, record.taskId);
    return _inner.upsertTask(record);
  }

  @override
  Future<ZfaTaskRecord?> loadTask(String taskId) => _inner.loadTask(taskId);

  @override
  Future<void> updateTaskStatus(String taskId, ZfaTaskStatus status) {
    _noteTerminal(status, taskId);
    return _inner.updateTaskStatus(taskId, status);
  }

  @override
  Future<List<ZfaTaskRecord>> listIncompleteTasks() =>
      _inner.listIncompleteTasks();

  @override
  Future<void> saveCheckpoint(ZfaTaskCheckpoint checkpoint) =>
      _inner.saveCheckpoint(checkpoint);

  @override
  Future<List<ZfaTaskCheckpoint>> loadCheckpoints(String taskId) =>
      _inner.loadCheckpoints(taskId);

  @override
  Future<void> compactCompletedBefore(int maxRetainedCompleted) async {
    final keepCount = maxRetainedCompleted < 0 ? 0 : maxRetainedCompleted;
    if (_terminalNewestFirst.length <= keepCount) return;
    // Evict from the FRONT of a newest-first list: the newest go, the oldest
    // stay. The inner store is then compacted fully and refilled with exactly
    // the survivors so its own order cannot leak through.
    final evict = _terminalNewestFirst.sublist(
      0,
      _terminalNewestFirst.length - keepCount,
    );
    final survivors = <String>[];
    for (final id in _terminalNewestFirst) {
      if (!evict.contains(id)) survivors.add(id);
    }
    final keptTasks = <ZfaTaskRecord>[];
    final keptCheckpoints = <String, List<ZfaTaskCheckpoint>>{};
    for (final id in survivors) {
      final record = await _inner.loadTask(id);
      if (record != null) keptTasks.add(record);
      keptCheckpoints[id] = await _inner.loadCheckpoints(id);
    }
    await _inner.compactCompletedBefore(0);
    for (final record in keptTasks) {
      await _inner.upsertTask(record);
    }
    for (final entry in keptCheckpoints.entries) {
      for (final checkpoint in entry.value) {
        await _inner.saveCheckpoint(checkpoint);
      }
    }
    _terminalNewestFirst
      ..clear()
      ..addAll(survivors);
  }
}

// ---------------------------------------------------------------------------
// ZfaIdempotencyStorage
// ---------------------------------------------------------------------------

/// Forgets every lease: `load` always answers null.
final class _ForgetsLeases implements ZfaIdempotencyStorage {
  _ForgetsLeases(this._inner);
  final InMemoryIdempotencyStorage _inner;

  @override
  Future<ZfaIdempotencyRecord?> load(String requestId) async => null;
  @override
  Future<bool> tryAcquire(
    ZfaIdempotencyRecord record, {
    required int nowMillis,
  }) => _inner.tryAcquire(record, nowMillis: nowMillis);
  @override
  Future<bool> renew({
    required String requestId,
    required String ownerId,
    required int newLeaseExpiresAtMillis,
  }) => _inner.renew(
    requestId: requestId,
    ownerId: ownerId,
    newLeaseExpiresAtMillis: newLeaseExpiresAtMillis,
  );
  @override
  Future<void> commit(ZfaIdempotencyRecord record) => _inner.commit(record);
  @override
  Future<void> release(String requestId, {required String ownerId}) =>
      _inner.release(requestId, ownerId: ownerId);
  @override
  Future<int> compactExpired({required int beforeMillis}) =>
      _inner.compactExpired(beforeMillis: beforeMillis);
}

/// Answers `false` from `tryAcquire` without storing anything.
final class _NeverAcquires implements ZfaIdempotencyStorage {
  _NeverAcquires(InMemoryIdempotencyStorage _);

  @override
  Future<ZfaIdempotencyRecord?> load(String requestId) async => null;
  @override
  Future<bool> tryAcquire(
    ZfaIdempotencyRecord record, {
    required int nowMillis,
  }) async => false;
  @override
  Future<bool> renew({
    required String requestId,
    required String ownerId,
    required int newLeaseExpiresAtMillis,
  }) async => false;
  @override
  Future<void> commit(ZfaIdempotencyRecord record) async {}
  @override
  Future<void> release(String requestId, {required String ownerId}) async {}
  @override
  Future<int> compactExpired({required int beforeMillis}) async => 0;
}

/// Ignores the lease clock: any takeover of a safe in-flight record succeeds,
/// even one millisecond before expiry.
final class _AllowsEarlyTakeover implements ZfaIdempotencyStorage {
  _AllowsEarlyTakeover(this._inner);
  final InMemoryIdempotencyStorage _inner;

  @override
  Future<ZfaIdempotencyRecord?> load(String requestId) =>
      _inner.load(requestId);
  @override
  Future<bool> tryAcquire(
    ZfaIdempotencyRecord record, {
    required int nowMillis,
  }) async {
    final existing = await _inner.load(record.requestId);
    if (existing != null &&
        existing.status == ZfaIdempotencyStatus.inFlight &&
        existing.replayPolicy == ZfaReplayPolicy.safe) {
      await _inner.commit(record);
      return true;
    }
    return _inner.tryAcquire(record, nowMillis: nowMillis);
  }

  @override
  Future<bool> renew({
    required String requestId,
    required String ownerId,
    required int newLeaseExpiresAtMillis,
  }) => _inner.renew(
    requestId: requestId,
    ownerId: ownerId,
    newLeaseExpiresAtMillis: newLeaseExpiresAtMillis,
  );
  @override
  Future<void> commit(ZfaIdempotencyRecord record) => _inner.commit(record);
  @override
  Future<void> release(String requestId, {required String ownerId}) =>
      _inner.release(requestId, ownerId: ownerId);
  @override
  Future<int> compactExpired({required int beforeMillis}) =>
      _inner.compactExpired(beforeMillis: beforeMillis);
}

/// Uses `>=` for the active-lease check, so the exact expiry boundary is
/// still blocked and the takeover only succeeds one millisecond later.
final class _BlocksExactExpiryTakeover implements ZfaIdempotencyStorage {
  _BlocksExactExpiryTakeover(this._inner);
  final InMemoryIdempotencyStorage _inner;

  @override
  Future<ZfaIdempotencyRecord?> load(String requestId) =>
      _inner.load(requestId);
  @override
  Future<bool> tryAcquire(
    ZfaIdempotencyRecord record, {
    required int nowMillis,
  }) async {
    final existing = await _inner.load(record.requestId);
    if (existing == null) {
      await _inner.commit(record);
      return true;
    }
    if (existing.status == ZfaIdempotencyStatus.committed) return false;
    if (existing.replayPolicy == ZfaReplayPolicy.unsafe) return false;
    // BROKEN: off-by-one. `>=` blocks the takeover at exactly
    // `nowMillis == leaseExpiresAtMillis`.
    if (existing.leaseExpiresAtMillis >= nowMillis) return false;
    await _inner.commit(record);
    return true;
  }

  @override
  Future<bool> renew({
    required String requestId,
    required String ownerId,
    required int newLeaseExpiresAtMillis,
  }) => _inner.renew(
    requestId: requestId,
    ownerId: ownerId,
    newLeaseExpiresAtMillis: newLeaseExpiresAtMillis,
  );
  @override
  Future<void> commit(ZfaIdempotencyRecord record) => _inner.commit(record);
  @override
  Future<void> release(String requestId, {required String ownerId}) =>
      _inner.release(requestId, ownerId: ownerId);
  @override
  Future<int> compactExpired({required int beforeMillis}) =>
      _inner.compactExpired(beforeMillis: beforeMillis);
}

/// Lets an expired unsafe in-flight record be taken over like a safe one.
final class _ReacquiresUnsafe implements ZfaIdempotencyStorage {
  _ReacquiresUnsafe(this._inner);
  final InMemoryIdempotencyStorage _inner;

  @override
  Future<ZfaIdempotencyRecord?> load(String requestId) =>
      _inner.load(requestId);
  @override
  Future<bool> tryAcquire(
    ZfaIdempotencyRecord record, {
    required int nowMillis,
  }) async {
    final existing = await _inner.load(record.requestId);
    if (existing != null &&
        existing.status == ZfaIdempotencyStatus.inFlight &&
        existing.replayPolicy == ZfaReplayPolicy.unsafe) {
      // BROKEN: the crash fence is dropped once the lease has expired.
      if (existing.leaseExpiresAtMillis <= nowMillis) {
        await _inner.commit(record);
        return true;
      }
      return false;
    }
    return _inner.tryAcquire(record, nowMillis: nowMillis);
  }

  @override
  Future<bool> renew({
    required String requestId,
    required String ownerId,
    required int newLeaseExpiresAtMillis,
  }) => _inner.renew(
    requestId: requestId,
    ownerId: ownerId,
    newLeaseExpiresAtMillis: newLeaseExpiresAtMillis,
  );
  @override
  Future<void> commit(ZfaIdempotencyRecord record) => _inner.commit(record);
  @override
  Future<void> release(String requestId, {required String ownerId}) =>
      _inner.release(requestId, ownerId: ownerId);
  @override
  Future<int> compactExpired({required int beforeMillis}) =>
      _inner.compactExpired(beforeMillis: beforeMillis);
}

/// Lets a committed record be re-acquired once its lease has passed.
final class _ReacquiresCommitted implements ZfaIdempotencyStorage {
  _ReacquiresCommitted(this._inner);
  final InMemoryIdempotencyStorage _inner;

  @override
  Future<ZfaIdempotencyRecord?> load(String requestId) =>
      _inner.load(requestId);
  @override
  Future<bool> tryAcquire(
    ZfaIdempotencyRecord record, {
    required int nowMillis,
  }) async {
    final existing = await _inner.load(record.requestId);
    if (existing != null &&
        existing.status == ZfaIdempotencyStatus.committed &&
        existing.leaseExpiresAtMillis <= nowMillis) {
      await _inner.commit(record);
      return true;
    }
    return _inner.tryAcquire(record, nowMillis: nowMillis);
  }

  @override
  Future<bool> renew({
    required String requestId,
    required String ownerId,
    required int newLeaseExpiresAtMillis,
  }) => _inner.renew(
    requestId: requestId,
    ownerId: ownerId,
    newLeaseExpiresAtMillis: newLeaseExpiresAtMillis,
  );
  @override
  Future<void> commit(ZfaIdempotencyRecord record) => _inner.commit(record);
  @override
  Future<void> release(String requestId, {required String ownerId}) =>
      _inner.release(requestId, ownerId: ownerId);
  @override
  Future<int> compactExpired({required int beforeMillis}) =>
      _inner.compactExpired(beforeMillis: beforeMillis);
}

/// `renew` skips the ownership check: any owner may extend an in-flight lease.
final class _RenewsForAnyone implements ZfaIdempotencyStorage {
  _RenewsForAnyone(this._inner);
  final InMemoryIdempotencyStorage _inner;

  @override
  Future<ZfaIdempotencyRecord?> load(String requestId) =>
      _inner.load(requestId);
  @override
  Future<bool> tryAcquire(
    ZfaIdempotencyRecord record, {
    required int nowMillis,
  }) => _inner.tryAcquire(record, nowMillis: nowMillis);

  @override
  Future<bool> renew({
    required String requestId,
    required String ownerId,
    required int newLeaseExpiresAtMillis,
  }) async {
    final existing = await _inner.load(requestId);
    if (existing == null || existing.status != ZfaIdempotencyStatus.inFlight) {
      return false;
    }
    // BROKEN: `ownerId` is never compared with `existing.ownerId`.
    await _inner.commit(
      existing.copyWith(leaseExpiresAtMillis: newLeaseExpiresAtMillis),
    );
    return true;
  }

  @override
  Future<void> commit(ZfaIdempotencyRecord record) => _inner.commit(record);
  @override
  Future<void> release(String requestId, {required String ownerId}) =>
      _inner.release(requestId, ownerId: ownerId);
  @override
  Future<int> compactExpired({required int beforeMillis}) =>
      _inner.compactExpired(beforeMillis: beforeMillis);
}

/// `renew` reports success but never writes the new expiry.
final class _IgnoresRenew implements ZfaIdempotencyStorage {
  _IgnoresRenew(this._inner);
  final InMemoryIdempotencyStorage _inner;

  @override
  Future<ZfaIdempotencyRecord?> load(String requestId) =>
      _inner.load(requestId);
  @override
  Future<bool> tryAcquire(
    ZfaIdempotencyRecord record, {
    required int nowMillis,
  }) => _inner.tryAcquire(record, nowMillis: nowMillis);
  @override
  Future<bool> renew({
    required String requestId,
    required String ownerId,
    required int newLeaseExpiresAtMillis,
  }) async {
    final existing = await _inner.load(requestId);
    return existing != null &&
        existing.status == ZfaIdempotencyStatus.inFlight &&
        existing.ownerId == ownerId;
  }

  @override
  Future<void> commit(ZfaIdempotencyRecord record) => _inner.commit(record);
  @override
  Future<void> release(String requestId, {required String ownerId}) =>
      _inner.release(requestId, ownerId: ownerId);
  @override
  Future<int> compactExpired({required int beforeMillis}) =>
      _inner.compactExpired(beforeMillis: beforeMillis);
}

/// `renew` also succeeds on a committed record.
final class _RenewsCommitted implements ZfaIdempotencyStorage {
  _RenewsCommitted(this._inner);
  final InMemoryIdempotencyStorage _inner;

  @override
  Future<ZfaIdempotencyRecord?> load(String requestId) =>
      _inner.load(requestId);
  @override
  Future<bool> tryAcquire(
    ZfaIdempotencyRecord record, {
    required int nowMillis,
  }) => _inner.tryAcquire(record, nowMillis: nowMillis);
  @override
  Future<bool> renew({
    required String requestId,
    required String ownerId,
    required int newLeaseExpiresAtMillis,
  }) async {
    final existing = await _inner.load(requestId);
    if (existing == null || existing.ownerId != ownerId) return false;
    // BROKEN: committed records are renewed too.
    return true;
  }

  @override
  Future<void> commit(ZfaIdempotencyRecord record) => _inner.commit(record);
  @override
  Future<void> release(String requestId, {required String ownerId}) =>
      _inner.release(requestId, ownerId: ownerId);
  @override
  Future<int> compactExpired({required int beforeMillis}) =>
      _inner.compactExpired(beforeMillis: beforeMillis);
}

/// `release` skips the ownership check: any owner may drop an in-flight lease.
final class _ReleasesForAnyone implements ZfaIdempotencyStorage {
  _ReleasesForAnyone(this._inner);
  final InMemoryIdempotencyStorage _inner;

  @override
  Future<ZfaIdempotencyRecord?> load(String requestId) =>
      _inner.load(requestId);
  @override
  Future<bool> tryAcquire(
    ZfaIdempotencyRecord record, {
    required int nowMillis,
  }) => _inner.tryAcquire(record, nowMillis: nowMillis);
  @override
  Future<bool> renew({
    required String requestId,
    required String ownerId,
    required int newLeaseExpiresAtMillis,
  }) => _inner.renew(
    requestId: requestId,
    ownerId: ownerId,
    newLeaseExpiresAtMillis: newLeaseExpiresAtMillis,
  );

  @override
  Future<void> commit(ZfaIdempotencyRecord record) => _inner.commit(record);
  @override
  Future<void> release(String requestId, {required String ownerId}) async {
    // BROKEN: `ownerId` is never compared with the stored owner.
    final existing = await _inner.load(requestId);
    if (existing != null && existing.status == ZfaIdempotencyStatus.inFlight) {
      await _inner.release(requestId, ownerId: existing.ownerId);
    }
  }

  @override
  Future<int> compactExpired({required int beforeMillis}) =>
      _inner.compactExpired(beforeMillis: beforeMillis);
}

/// `release` also removes committed records.
final class _ReleasesCommitted implements ZfaIdempotencyStorage {
  _ReleasesCommitted(this._inner);
  final InMemoryIdempotencyStorage _inner;

  @override
  Future<ZfaIdempotencyRecord?> load(String requestId) =>
      _inner.load(requestId);
  @override
  Future<bool> tryAcquire(
    ZfaIdempotencyRecord record, {
    required int nowMillis,
  }) => _inner.tryAcquire(record, nowMillis: nowMillis);
  @override
  Future<bool> renew({
    required String requestId,
    required String ownerId,
    required int newLeaseExpiresAtMillis,
  }) => _inner.renew(
    requestId: requestId,
    ownerId: ownerId,
    newLeaseExpiresAtMillis: newLeaseExpiresAtMillis,
  );
  @override
  Future<void> commit(ZfaIdempotencyRecord record) => _inner.commit(record);
  @override
  Future<void> release(String requestId, {required String ownerId}) async {
    final existing = await _inner.load(requestId);
    // BROKEN: the committed seal is not protected.
    if (existing != null && existing.ownerId == ownerId) {
      // Re-seal as in-flight so the reference `release` accepts it.
      await _inner.commit(
        existing.copyWith(status: ZfaIdempotencyStatus.inFlight),
      );
      await _inner.release(requestId, ownerId: ownerId);
    }
  }

  @override
  Future<int> compactExpired({required int beforeMillis}) =>
      _inner.compactExpired(beforeMillis: beforeMillis);
}

/// `release` is a no-op.
final class _IgnoresRelease implements ZfaIdempotencyStorage {
  _IgnoresRelease(this._inner);
  final InMemoryIdempotencyStorage _inner;

  @override
  Future<ZfaIdempotencyRecord?> load(String requestId) =>
      _inner.load(requestId);
  @override
  Future<bool> tryAcquire(
    ZfaIdempotencyRecord record, {
    required int nowMillis,
  }) => _inner.tryAcquire(record, nowMillis: nowMillis);
  @override
  Future<bool> renew({
    required String requestId,
    required String ownerId,
    required int newLeaseExpiresAtMillis,
  }) => _inner.renew(
    requestId: requestId,
    ownerId: ownerId,
    newLeaseExpiresAtMillis: newLeaseExpiresAtMillis,
  );
  @override
  Future<void> commit(ZfaIdempotencyRecord record) => _inner.commit(record);
  @override
  Future<void> release(String requestId, {required String ownerId}) async {}
  @override
  Future<int> compactExpired({required int beforeMillis}) =>
      _inner.compactExpired(beforeMillis: beforeMillis);
}

/// `compactExpired` uses `<=`, so a record completed exactly at
/// `beforeMillis` is evicted too.
final class _EvictsBoundaryRecord implements ZfaIdempotencyStorage {
  _EvictsBoundaryRecord(this._inner);
  final InMemoryIdempotencyStorage _inner;

  @override
  Future<ZfaIdempotencyRecord?> load(String requestId) =>
      _inner.load(requestId);
  @override
  Future<bool> tryAcquire(
    ZfaIdempotencyRecord record, {
    required int nowMillis,
  }) => _inner.tryAcquire(record, nowMillis: nowMillis);
  @override
  Future<bool> renew({
    required String requestId,
    required String ownerId,
    required int newLeaseExpiresAtMillis,
  }) => _inner.renew(
    requestId: requestId,
    ownerId: ownerId,
    newLeaseExpiresAtMillis: newLeaseExpiresAtMillis,
  );
  @override
  Future<void> commit(ZfaIdempotencyRecord record) => _inner.commit(record);
  @override
  Future<void> release(String requestId, {required String ownerId}) =>
      _inner.release(requestId, ownerId: ownerId);
  @override
  Future<int> compactExpired({required int beforeMillis}) async {
    // BROKEN: `<=` instead of `<`.
    var evicted = await _inner.compactExpired(beforeMillis: beforeMillis);
    for (final id in const <String>['boundary-committed', 'active-in-flight']) {
      final record = await _inner.load(id);
      if (record == null) continue;
      final completedAt = record.completedAtMillis;
      if (completedAt != null && completedAt <= beforeMillis) {
        await _inner.release(id, ownerId: record.ownerId);
        evicted++;
      }
    }
    return evicted;
  }
}

/// `compactExpired` also evicts in-flight records whose lease has passed.
final class _EvictsInFlight implements ZfaIdempotencyStorage {
  _EvictsInFlight(this._inner);
  final InMemoryIdempotencyStorage _inner;

  @override
  Future<ZfaIdempotencyRecord?> load(String requestId) =>
      _inner.load(requestId);
  @override
  Future<bool> tryAcquire(
    ZfaIdempotencyRecord record, {
    required int nowMillis,
  }) => _inner.tryAcquire(record, nowMillis: nowMillis);
  @override
  Future<bool> renew({
    required String requestId,
    required String ownerId,
    required int newLeaseExpiresAtMillis,
  }) => _inner.renew(
    requestId: requestId,
    ownerId: ownerId,
    newLeaseExpiresAtMillis: newLeaseExpiresAtMillis,
  );
  @override
  Future<void> commit(ZfaIdempotencyRecord record) => _inner.commit(record);
  @override
  Future<void> release(String requestId, {required String ownerId}) =>
      _inner.release(requestId, ownerId: ownerId);
  @override
  Future<int> compactExpired({required int beforeMillis}) async {
    final evicted = await _inner.compactExpired(beforeMillis: beforeMillis);
    // BROKEN: an in-flight record is treated as garbage once its lease is in
    // the past.
    final inFlight = await _inner.load('active-in-flight');
    if (inFlight != null) {
      await _inner.release('active-in-flight', ownerId: inFlight.ownerId);
      return evicted + 1;
    }
    return evicted;
  }
}

/// `compactExpired` is a no-op that reports zero evictions.
final class _NeverEvicts implements ZfaIdempotencyStorage {
  _NeverEvicts(this._inner);
  final InMemoryIdempotencyStorage _inner;

  @override
  Future<ZfaIdempotencyRecord?> load(String requestId) =>
      _inner.load(requestId);
  @override
  Future<bool> tryAcquire(
    ZfaIdempotencyRecord record, {
    required int nowMillis,
  }) => _inner.tryAcquire(record, nowMillis: nowMillis);
  @override
  Future<bool> renew({
    required String requestId,
    required String ownerId,
    required int newLeaseExpiresAtMillis,
  }) => _inner.renew(
    requestId: requestId,
    ownerId: ownerId,
    newLeaseExpiresAtMillis: newLeaseExpiresAtMillis,
  );
  @override
  Future<void> commit(ZfaIdempotencyRecord record) => _inner.commit(record);
  @override
  Future<void> release(String requestId, {required String ownerId}) =>
      _inner.release(requestId, ownerId: ownerId);
  @override
  Future<int> compactExpired({required int beforeMillis}) async => 0;
}

/// `commit` stores the record but never seals it: the status stays `inFlight`.
final class _NeverCommits implements ZfaIdempotencyStorage {
  _NeverCommits(this._inner);
  final InMemoryIdempotencyStorage _inner;

  @override
  Future<ZfaIdempotencyRecord?> load(String requestId) =>
      _inner.load(requestId);
  @override
  Future<bool> tryAcquire(
    ZfaIdempotencyRecord record, {
    required int nowMillis,
  }) => _inner.tryAcquire(record, nowMillis: nowMillis);
  @override
  Future<bool> renew({
    required String requestId,
    required String ownerId,
    required int newLeaseExpiresAtMillis,
  }) => _inner.renew(
    requestId: requestId,
    ownerId: ownerId,
    newLeaseExpiresAtMillis: newLeaseExpiresAtMillis,
  );
  @override
  Future<void> commit(ZfaIdempotencyRecord record) async {
    // BROKEN: the status is never sealed. The record is written back through
    // the lease path, which keeps it `inFlight`.
    final existing = await _inner.load(record.requestId);
    if (existing != null) {
      await _inner.release(record.requestId, ownerId: existing.ownerId);
    }
    await _inner.tryAcquire(
      record.copyWith(status: ZfaIdempotencyStatus.inFlight),
      nowMillis: 1 << 62,
    );
  }

  @override
  Future<void> release(String requestId, {required String ownerId}) =>
      _inner.release(requestId, ownerId: ownerId);
  @override
  Future<int> compactExpired({required int beforeMillis}) =>
      _inner.compactExpired(beforeMillis: beforeMillis);
}

// ---------------------------------------------------------------------------
// ZfaJournalStorage
// ---------------------------------------------------------------------------

/// [ZfaJournalStorage] backends that each break one clause.
final class _DropsAppends implements ZfaJournalStorage {
  _DropsAppends(this._inner);
  final InMemoryJournalStorage _inner;

  @override
  Future<void> append(ZfaWalRecord record) async {}
  @override
  Future<void> markCommitted(
    String recordId, {
    Map<String, Object?>? commitMetadata,
  }) => _inner.markCommitted(recordId, commitMetadata: commitMetadata);
  @override
  Future<List<ZfaWalRecord>> readUncommitted() => _inner.readUncommitted();
  @override
  Future<List<ZfaWalRecord>> readAll() => _inner.readAll();
  @override
  Future<void> compactThrough(int sequenceNumber) =>
      _inner.compactThrough(sequenceNumber);
  @override
  Future<int> maxSequence() => _inner.maxSequence();
}

/// `maxSequence` always answers 0.
final class _ForgetsMaxSequence implements ZfaJournalStorage {
  _ForgetsMaxSequence(this._inner);
  final InMemoryJournalStorage _inner;

  @override
  Future<void> append(ZfaWalRecord record) => _inner.append(record);
  @override
  Future<void> markCommitted(
    String recordId, {
    Map<String, Object?>? commitMetadata,
  }) => _inner.markCommitted(recordId, commitMetadata: commitMetadata);
  @override
  Future<List<ZfaWalRecord>> readUncommitted() => _inner.readUncommitted();
  @override
  Future<List<ZfaWalRecord>> readAll() => _inner.readAll();
  @override
  Future<void> compactThrough(int sequenceNumber) =>
      _inner.compactThrough(sequenceNumber);
  @override
  Future<int> maxSequence() async => 0;
}

/// `markCommitted` is a no-op.
final class _IgnoresMarkCommitted implements ZfaJournalStorage {
  _IgnoresMarkCommitted(this._inner);
  final InMemoryJournalStorage _inner;

  @override
  Future<void> append(ZfaWalRecord record) => _inner.append(record);
  @override
  Future<void> markCommitted(
    String recordId, {
    Map<String, Object?>? commitMetadata,
  }) async {}
  @override
  Future<List<ZfaWalRecord>> readUncommitted() => _inner.readUncommitted();
  @override
  Future<List<ZfaWalRecord>> readAll() => _inner.readAll();
  @override
  Future<void> compactThrough(int sequenceNumber) =>
      _inner.compactThrough(sequenceNumber);
  @override
  Future<int> maxSequence() => _inner.maxSequence();
}

/// `readUncommitted` ignores the committed status and reports everything.
final class _CommittedAsUncommitted implements ZfaJournalStorage {
  _CommittedAsUncommitted(this._inner);
  final InMemoryJournalStorage _inner;

  @override
  Future<void> append(ZfaWalRecord record) => _inner.append(record);
  @override
  Future<void> markCommitted(
    String recordId, {
    Map<String, Object?>? commitMetadata,
  }) => _inner.markCommitted(recordId, commitMetadata: commitMetadata);
  @override
  Future<List<ZfaWalRecord>> readUncommitted() => _inner.readAll();
  @override
  Future<List<ZfaWalRecord>> readAll() => _inner.readAll();
  @override
  Future<void> compactThrough(int sequenceNumber) =>
      _inner.compactThrough(sequenceNumber);
  @override
  Future<int> maxSequence() => _inner.maxSequence();
}

/// `compactThrough` is a no-op.
final class _JournalNeverCompacts implements ZfaJournalStorage {
  _JournalNeverCompacts(this._inner);
  final InMemoryJournalStorage _inner;

  @override
  Future<void> append(ZfaWalRecord record) => _inner.append(record);
  @override
  Future<void> markCommitted(
    String recordId, {
    Map<String, Object?>? commitMetadata,
  }) => _inner.markCommitted(recordId, commitMetadata: commitMetadata);
  @override
  Future<List<ZfaWalRecord>> readUncommitted() => _inner.readUncommitted();
  @override
  Future<List<ZfaWalRecord>> readAll() => _inner.readAll();
  @override
  Future<void> compactThrough(int sequenceNumber) async {}
  @override
  Future<int> maxSequence() => _inner.maxSequence();
}

/// `compactThrough(n)` evicts through `n + 1` instead of stopping at `n`
/// (the inclusive boundary is off by one).
final class _DropsBoundarySequence implements ZfaJournalStorage {
  _DropsBoundarySequence(this._inner);
  final InMemoryJournalStorage _inner;

  @override
  Future<void> append(ZfaWalRecord record) => _inner.append(record);
  @override
  Future<void> markCommitted(
    String recordId, {
    Map<String, Object?>? commitMetadata,
  }) => _inner.markCommitted(recordId, commitMetadata: commitMetadata);
  @override
  Future<List<ZfaWalRecord>> readUncommitted() => _inner.readUncommitted();
  @override
  Future<List<ZfaWalRecord>> readAll() => _inner.readAll();
  @override
  Future<void> compactThrough(int sequenceNumber) =>
      _inner.compactThrough(sequenceNumber + 1);
  @override
  Future<int> maxSequence() => _inner.maxSequence();
}

/// `readAll` always answers an empty list.
final class _ForgetsJournalRecords implements ZfaJournalStorage {
  _ForgetsJournalRecords(this._inner);
  final InMemoryJournalStorage _inner;

  @override
  Future<void> append(ZfaWalRecord record) => _inner.append(record);
  @override
  Future<void> markCommitted(
    String recordId, {
    Map<String, Object?>? commitMetadata,
  }) => _inner.markCommitted(recordId, commitMetadata: commitMetadata);
  @override
  Future<List<ZfaWalRecord>> readUncommitted() => _inner.readUncommitted();
  @override
  Future<List<ZfaWalRecord>> readAll() async => const <ZfaWalRecord>[];
  @override
  Future<void> compactThrough(int sequenceNumber) =>
      _inner.compactThrough(sequenceNumber);
  @override
  Future<int> maxSequence() => _inner.maxSequence();
}

// ---------------------------------------------------------------------------
// ZfaOutboxStorage
// ---------------------------------------------------------------------------

/// `enqueue` is a no-op.
final class _DropsEnqueues implements ZfaOutboxStorage {
  _DropsEnqueues(this._inner);
  final InMemoryOutboxStorage _inner;

  @override
  Future<void> enqueue(ZfaOutboxEntry entry) async {}
  @override
  Future<List<ZfaOutboxEntry>> readPending() => _inner.readPending();
  @override
  Future<void> markDelivered(String entryId) => _inner.markDelivered(entryId);
  @override
  Future<void> replacePending(List<ZfaOutboxEntry> entries) =>
      _inner.replacePending(entries);
  @override
  Future<void> compactDelivered() => _inner.compactDelivered();
}

/// `readPending` always answers an empty list.
final class _ForgetsPending implements ZfaOutboxStorage {
  _ForgetsPending(this._inner);
  final InMemoryOutboxStorage _inner;

  @override
  Future<void> enqueue(ZfaOutboxEntry entry) => _inner.enqueue(entry);
  @override
  Future<List<ZfaOutboxEntry>> readPending() async => const <ZfaOutboxEntry>[];
  @override
  Future<void> markDelivered(String entryId) => _inner.markDelivered(entryId);
  @override
  Future<void> replacePending(List<ZfaOutboxEntry> entries) =>
      _inner.replacePending(entries);
  @override
  Future<void> compactDelivered() => _inner.compactDelivered();
}

/// `markDelivered` is a no-op.
final class _IgnoresMarkDelivered implements ZfaOutboxStorage {
  _IgnoresMarkDelivered(this._inner);
  final InMemoryOutboxStorage _inner;

  @override
  Future<void> enqueue(ZfaOutboxEntry entry) => _inner.enqueue(entry);
  @override
  Future<List<ZfaOutboxEntry>> readPending() => _inner.readPending();
  @override
  Future<void> markDelivered(String entryId) async {}
  @override
  Future<void> replacePending(List<ZfaOutboxEntry> entries) =>
      _inner.replacePending(entries);
  @override
  Future<void> compactDelivered() => _inner.compactDelivered();
}

/// `markDelivered` throws on an id that is not pending (not idempotent).
final class _ThrowsOnDuplicateDelivery implements ZfaOutboxStorage {
  _ThrowsOnDuplicateDelivery(this._inner);
  final InMemoryOutboxStorage _inner;

  @override
  Future<void> enqueue(ZfaOutboxEntry entry) => _inner.enqueue(entry);
  @override
  Future<List<ZfaOutboxEntry>> readPending() => _inner.readPending();
  @override
  Future<void> markDelivered(String entryId) async {
    final pending = await _inner.readPending();
    // BROKEN: an already-delivered id is rejected instead of ignored.
    if (!pending.any((e) => e.entryId == entryId)) {
      throw StateError('entry $entryId is not pending');
    }
    await _inner.markDelivered(entryId);
  }

  @override
  Future<void> replacePending(List<ZfaOutboxEntry> entries) =>
      _inner.replacePending(entries);
  @override
  Future<void> compactDelivered() => _inner.compactDelivered();
}

/// `replacePending` is a no-op.
final class _IgnoresReplacePending implements ZfaOutboxStorage {
  _IgnoresReplacePending(this._inner);
  final InMemoryOutboxStorage _inner;

  @override
  Future<void> enqueue(ZfaOutboxEntry entry) => _inner.enqueue(entry);
  @override
  Future<List<ZfaOutboxEntry>> readPending() => _inner.readPending();
  @override
  Future<void> markDelivered(String entryId) => _inner.markDelivered(entryId);
  @override
  Future<void> replacePending(List<ZfaOutboxEntry> entries) async {}
  @override
  Future<void> compactDelivered() => _inner.compactDelivered();
}

/// `replacePending` appends instead of replacing the pending set.
final class _AppendsOnReplace implements ZfaOutboxStorage {
  _AppendsOnReplace(this._inner);
  final InMemoryOutboxStorage _inner;

  @override
  Future<void> enqueue(ZfaOutboxEntry entry) => _inner.enqueue(entry);
  @override
  Future<List<ZfaOutboxEntry>> readPending() => _inner.readPending();
  @override
  Future<void> markDelivered(String entryId) => _inner.markDelivered(entryId);
  @override
  Future<void> replacePending(List<ZfaOutboxEntry> entries) async {
    for (final entry in entries) {
      await _inner.enqueue(entry);
    }
  }

  @override
  Future<void> compactDelivered() => _inner.compactDelivered();
}

/// `compactDelivered` is a no-op.
final class _NeverCompactsTombstones implements ZfaOutboxStorage {
  _NeverCompactsTombstones(this._inner);
  final InMemoryOutboxStorage _inner;

  @override
  Future<void> enqueue(ZfaOutboxEntry entry) => _inner.enqueue(entry);
  @override
  Future<List<ZfaOutboxEntry>> readPending() => _inner.readPending();
  @override
  Future<void> markDelivered(String entryId) => _inner.markDelivered(entryId);
  @override
  Future<void> replacePending(List<ZfaOutboxEntry> entries) =>
      _inner.replacePending(entries);
  @override
  Future<void> compactDelivered() async {}
}

/// `compactDelivered` also drops every pending entry.
final class _CompactsPending implements ZfaOutboxStorage {
  _CompactsPending(this._inner);
  final InMemoryOutboxStorage _inner;

  @override
  Future<void> enqueue(ZfaOutboxEntry entry) => _inner.enqueue(entry);
  @override
  Future<List<ZfaOutboxEntry>> readPending() => _inner.readPending();
  @override
  Future<void> markDelivered(String entryId) => _inner.markDelivered(entryId);
  @override
  Future<void> replacePending(List<ZfaOutboxEntry> entries) =>
      _inner.replacePending(entries);
  @override
  Future<void> compactDelivered() async {
    // BROKEN: pending entries are swept away with the tombstones.
    await _inner.replacePending(const <ZfaOutboxEntry>[]);
    await _inner.compactDelivered();
  }
}

/// `readPending` serves entries newest-first instead of FIFO.
final class _ServesLifo implements ZfaOutboxStorage {
  _ServesLifo(this._inner);
  final InMemoryOutboxStorage _inner;

  @override
  Future<void> enqueue(ZfaOutboxEntry entry) => _inner.enqueue(entry);
  @override
  Future<List<ZfaOutboxEntry>> readPending() async {
    final pending = await _inner.readPending();
    return pending.reversed.toList();
  }

  @override
  Future<void> markDelivered(String entryId) => _inner.markDelivered(entryId);
  @override
  Future<void> replacePending(List<ZfaOutboxEntry> entries) =>
      _inner.replacePending(entries);
  @override
  Future<void> compactDelivered() => _inner.compactDelivered();
}
