import 'dart:async';

import 'package:test/test.dart';
import 'package:zuraffa_core/durable.dart';
import 'package:zuraffa_core/runtime.dart';
import 'package:zuraffa_core/testing.dart';
import 'package:zorphy_annotation/zorphy_annotation.dart';

import '../unit/store/fixtures.dart';

/// Owner the fixtures in THIS file are seeded under.
const String _owner = 'conformance-owner';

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

/// Runs a storage suite whose handles are [wrap]ped, with one backing store
/// per suite test, and reports which suite tests fail.
///
/// [wrap] receives the fresh in-memory store and whether this is a REOPENED
/// handle — the second or later open of the SAME backing store. Only the
/// suites' own "across handle close and reopen" tests open a store twice, so
/// a backend that misbehaves only when [reopened] breaks exactly that test
/// and no other: its rejection is a proof about the reopen clause alone. A
/// counter shared across tests would instead mark every test after the first
/// as "reopened", and the backend would be rejected for the wrong reason.
Future<Set<String>> _runReopened<S, B>(
  void Function({
    required ZfaConformanceHarness harness,
    required Future<B> Function() createBackingStore,
    required Future<S> Function(B backingStore) openHandle,
    Future<void> Function(S handle)? closeHandle,
  })
  suite, {
  required B Function() newStore,
  required S Function(B store, {required bool reopened}) wrap,
}) async {
  final opened = <B, int>{};
  final rejected = await _rejections(
    (recorder) => suite(
      harness: recorder.harness,
      createBackingStore: () async => newStore(),
      openHandle: (store) async {
        final nth = (opened[store] ?? 0) + 1;
        opened[store] = nth;
        return wrap(store, reopened: nth >= 2);
      },
      closeHandle: (_) async {},
    ),
  );
  expect(
    opened.values,
    contains(greaterThan(1)),
    reason: 'the reopen test must have run',
  );
  return rejected;
}

/// The suite-test names (group prefix stripped) each clause is pinned by.
abstract final class _On {
  static const taskUpsert =
      'ZfaTaskStorage conformance suite upserts task records idempotently and '
      'transitions task status';
  static const taskIncomplete =
      'ZfaTaskStorage conformance suite listIncompleteTasks returns only '
      'the non-terminal tasks';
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
  static const taskAcquire =
      'ZfaTaskStorage conformance suite grants the task lease to one owner at '
      'a time and refuses a live lease';
  static const taskFence =
      'ZfaTaskStorage conformance suite fences status and checkpoint writes on '
      'a superseded owner';
  static const taskRenew =
      'ZfaTaskStorage conformance suite renews a lease only for its owning, '
      'non-terminal task';
  static const taskDue =
      'ZfaTaskStorage conformance suite listDueTasks answers only due waiting '
      'tasks, oldest due first';
  static const taskAttemptPark =
      'ZfaTaskStorage conformance suite recordAttempt parks a retry: waiting, '
      'due instant stored, lease released';
  static const taskAttemptTerminal =
      'ZfaTaskStorage conformance suite recordAttempt on a terminal attempt '
      'keeps status and lease, clears the due instant';
  static const taskAttemptFence =
      'ZfaTaskStorage conformance suite recordAttempt refuses an unknown task '
      'or a superseded owner';
  static const taskAcquireClearsWait =
      'ZfaTaskStorage conformance suite tryAcquire clears a parked due instant '
      'and keeps the attempt count';

  static const idemAcquire =
      'ZfaIdempotencyStorage conformance suite returns null for unknown '
      'requestId and acquires fresh inFlight lease';
  static const idemExpiry =
      'ZfaIdempotencyStorage conformance suite blocks safe takeover before '
      'lease expiry and allows takeover at exact expiry boundary';
  static const idemFence =
      'ZfaIdempotencyStorage conformance suite keeps an unsafe inFlight record '
      'fenced permanently, even after its lease expires';
  static const idemRenew =
      'ZfaIdempotencyStorage conformance suite renews the lease only for the '
      'active owner and refuses a second acquire after commit';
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
  static const journalRetainPending =
      'ZfaJournalStorage conformance suite compactThrough drops committed <= '
      'sequenceNumber but retains pending <= sequenceNumber';

  static const outboxEnqueue =
      'ZfaOutboxStorage conformance suite enqueues pending entries in FIFO '
      'order, upserts by key, marks delivered, and compacts delivered';
  static const outboxFind =
      'ZfaOutboxStorage conformance suite finds a queued entry by its key, '
      'scoped to the entity type and blind to key-map order';
  static const outboxStamp =
      'ZfaOutboxStorage conformance suite stamps retry state on the named ids '
      'only, carrying a late entry over';
  static const outboxDue =
      'ZfaOutboxStorage conformance suite serves the due entries in FIFO order '
      'and caps them at the limit';
  static const outboxCursor =
      'ZfaOutboxStorage conformance suite round-trips the sync cursor and '
      'clears it';
  static const outboxReopen =
      'ZfaOutboxStorage conformance suite persists pending entries and '
      'delivered tombstones across handle close and reopen';
}

/// The [ZfaStoreAdapter] suite-test names each adapter clause is pinned by.
abstract final class _OnStore {
  static const readAbsent =
      'ZfaStoreAdapter conformance suite read of an absent key is a null '
      'success';
  static const upsert =
      'ZfaStoreAdapter conformance suite upsert round trips through read and '
      'readAll';
  static const patch =
      'ZfaStoreAdapter conformance suite patch applies to the stored entity';
  static const casRefused =
      'ZfaStoreAdapter conformance suite compareAndSet refuses without '
      'writing and without building a next value';
  static const casInserts =
      'ZfaStoreAdapter conformance suite compareAndSet inserts when the '
      'predicate accepts an absent key';
  static const casReplaces =
      'ZfaStoreAdapter conformance suite compareAndSet replaces the entity '
      'the predicate accepts';
  static const casPredicateThrows =
      'ZfaStoreAdapter conformance suite compareAndSet folds a throwing '
      'predicate into an Err and writes nothing';
  static const casNextThrows =
      'ZfaStoreAdapter conformance suite compareAndSet folds a throwing next '
      'builder into an Err and writes nothing';
  static const delete =
      'ZfaStoreAdapter conformance suite delete reports presence and removes '
      'the entity';
  static const batchUpsert =
      'ZfaStoreAdapter conformance suite batch rolls back a staged upsert '
      'when the callback throws';
  static const batchPatch =
      'ZfaStoreAdapter conformance suite batch rolls back a staged patch '
      'when the callback throws';
  static const indexAgrees =
      'ZfaStoreAdapter conformance suite query agrees with a scan after '
      'patch and delete';
  static const watchAgrees =
      'ZfaStoreAdapter conformance suite watch agrees with a scan across '
      'mutations';
  static const load =
      'ZfaStoreAdapter conformance suite load returns the stored entities';
  static const query =
      'ZfaStoreAdapter conformance suite query returns every entity and '
      'honors where';
  static const watch =
      'ZfaStoreAdapter conformance suite watch emits the current list then '
      'every mutation';
  static const watchFiltered =
      'ZfaStoreAdapter conformance suite watch honors where on every emission';
  static const casKeyedElsewhere =
      'ZfaStoreAdapter conformance suite compareAndSet refuses a next value '
      'keyed elsewhere and writes nothing';
  static const casUnaddressable =
      'ZfaStoreAdapter conformance suite compareAndSet answers an Err, never a '
      'throw, for an unaddressable key';
  static const watchQueryDisposed =
      'ZfaStoreAdapter conformance suite watchQuery after dispose completes at '
      'once';
  static const batchAfterDispose =
      'ZfaStoreAdapter conformance suite dispose is idempotent and a later '
      'batch answers without hanging';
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

  group('control — a backend that only acts off the contract is still accepted', () {
    // Each backend below deviates only at an input the pristine suite never
    // offers (a negative instant, a negative completion stamp), so the suite
    // accepts it. These controls are the killers of the suite's SIGN
    // mutants: when a literal flips to its negative the input IS offered,
    // the backend deviates, and the control goes red.
    Future<Set<String>> run(
      ZfaIdempotencyStorage Function(InMemoryIdempotencyStorage) wrap,
    ) => _rejections(
      (recorder) =>
          runIdempotencyStorageConformanceSuite<InMemoryIdempotencyStorage>(
            harness: recorder.harness,
            createBackingStore: () async => InMemoryIdempotencyStorage(),
            openHandle: (inner) async => wrap(inner),
            closeHandle: (_) async {},
          ),
    );

    test(
      'grants a takeover only at a negative instant (release 4999 probe)',
      () async {
        expect(
          await run((inner) => _GrantsAtNegativeInstant(inner, onAttempt: 3)),
          isEmpty,
          reason:
              'the pristine suite offered a negative instant to the release '
              'test\'s third acquire — the control is no longer off-contract',
        );
      },
    );
    test('evicts everything at a negative cutoff', () async {
      expect(
        await run((inner) => _EvictsAllOnNegativeCutoff(inner, onCompact: 1)),
        isEmpty,
        reason:
            'the pristine suite offered a negative cutoff to the compact '
            'test\'s first compaction — the control is no longer off-contract',
      );
    });
    test('keeps negatively-stamped seals on compaction', () async {
      expect(
        await run((inner) => _KeepsNegativeCompletions(inner, onCompact: 1)),
        isEmpty,
        reason:
            'the pristine suite offered a negative completion stamp to a '
            'compaction — the control is no longer off-contract',
      );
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
    test('pads an unknown task with a phantom checkpoint', () async {
      _expectRejected(
        await run(_PadsUnknownCheckpoints.new),
        'pads an unknown task with a phantom checkpoint',
        expected: [
          'ZfaTaskStorage conformance suite returns null and empty checkpoints '
              'for unknown taskId',
        ],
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
    test('rewrites a task field on write (traceId is lost)', () async {
      _expectRejected(
        await run(_DropsCheckpointTrace.new),
        'rewrites a task field on write (traceId is lost)',
        expected: [_On.taskCheckpoints],
      );
    });
    test('renumbers checkpoint phaseIndex on write', () async {
      _expectRejected(
        await run(_RenumbersPhaseIndex.new),
        'renumbers checkpoint phaseIndex on write',
        expected: [_On.taskCheckpoints],
      );
    });
    test('bumps the taskVersion of a stored checkpoint', () async {
      _expectRejected(
        await run(_BumpsCheckpointVersion.new),
        'bumps the taskVersion of a stored checkpoint',
        expected: [_On.taskCheckpoints],
      );
    });
    test('rewrites a task record body on write', () async {
      _expectRejected(
        await run(_RewritesTaskBody.new),
        'rewrites a task record body on write',
        expected: [_On.taskUpsert],
      );
    });
    test('returns stale record bodies from listIncompleteTasks', () async {
      _expectRejected(
        await run(_ListsStaleBodies.new),
        'returns stale record bodies from listIncompleteTasks',
        expected: [_On.taskUpsert],
      );
    });
    test('clobbers task fields on updateTaskStatus', () async {
      _expectRejected(
        await run(_ClobbersOnStatusUpdate.new),
        'clobbers task fields on updateTaskStatus',
        expected: [_On.taskUpsert],
      );
    });
    test('rewrites surviving records during compaction', () async {
      _expectRejected(
        await run(_RewritesOnCompact.new),
        'rewrites surviving records during compaction',
        expected: [_On.taskCompact],
      );
    });
    test('drops a task field across a reopen', () async {
      _expectRejected(
        await _runReopened(
          runTaskStorageConformanceSuite<InMemoryTaskStorage>,
          newStore: InMemoryTaskStorage.new,
          wrap: (inner, {required reopened}) =>
              _LosesFieldOnReopen(inner, reopened: reopened),
        ),
        'drops a task field across a reopen',
        expected: [_On.taskReopen],
      );
    });
    test('rewrites the reopened checkpoint trace', () async {
      _expectRejected(
        await _runReopened(
          runTaskStorageConformanceSuite<InMemoryTaskStorage>,
          newStore: InMemoryTaskStorage.new,
          wrap: (inner, {required reopened}) =>
              _RewritesCheckpointTraceOnReopen(inner, reopened: reopened),
        ),
        'rewrites the reopened checkpoint trace',
        expected: [_On.taskReopen],
      );
    });
    test('serves a stale point read once after a re-upsert', () async {
      _expectRejected(
        await run(_ManglesResavedInput.new),
        'serves a stale point read once after a re-upsert',
        expected: [_On.taskUpsert],
      );
    });
    test('answers a phantom task for an unknown taskId', () async {
      _expectRejected(
        await run(_PhantomTaskForUnknown.new),
        'answers a phantom task for an unknown taskId',
        expected: [
          'ZfaTaskStorage conformance suite returns null and empty checkpoints '
              'for unknown taskId',
        ],
      );
    });
    test('lists phantom tasks as incomplete on a fresh store', () async {
      _expectRejected(
        await run(_SeedsIncomplete.new),
        'lists phantom tasks as incomplete on a fresh store',
        expected: [
          'ZfaTaskStorage conformance suite returns null and empty checkpoints '
              'for unknown taskId',
        ],
      );
    });
    test('keeps an aborted task in the incomplete list', () async {
      _expectRejected(
        await run(_KeepsAbortedIncomplete.new),
        'keeps an aborted task in the incomplete list',
        expected: [_On.taskUpsert],
      );
    });
    test('grants a live lease to a second owner', () async {
      _expectRejected(
        await run(_GrantsLiveLeaseToAnyone.new),
        'grants a live lease to a second owner',
        expected: [_On.taskAcquire],
      );
    });
    test('ignores the owner on the fenced writes', () async {
      _expectRejected(
        await run(_IgnoresOwnerOnWrites.new),
        'ignores the owner on the fenced writes',
        expected: [_On.taskFence],
      );
    });
    test('renews a foreign lease', () async {
      _expectRejected(
        await run(_RenewsForeignLease.new),
        'renews a foreign lease',
        expected: [_On.taskRenew],
      );
    });
    test('lists every task as due', () async {
      _expectRejected(
        await run(_ListsEveryTaskAsDue.new),
        'lists every task as due',
        expected: [_On.taskDue],
      );
    });
    test('answers a retry write it did not store', () async {
      _expectRejected(
        await run(_IgnoresRetryWrites.new),
        'answers a retry write it did not store',
        expected: [_On.taskAttemptPark, _On.taskAttemptTerminal],
      );
    });
    test('parks a retry without recording its attempt', () async {
      _expectRejected(
        await run(_ParksWithoutRecording.new),
        'parks a retry without recording its attempt',
        expected: [_On.taskAttemptPark],
      );
    });
    test('records an attempt for a superseded owner', () async {
      _expectRejected(
        await run(_RecordsAttemptWithoutFence.new),
        'records an attempt for a superseded owner',
        expected: [_On.taskAttemptFence],
      );
    });
    test('keeps a parked due instant on acquire', () async {
      _expectRejected(
        await run(_KeepsParkedInstantOnAcquire.new),
        'keeps a parked due instant on acquire',
        expected: [_On.taskAcquireClearsWait],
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
    final firstOpens = <InMemoryIdempotencyStorage, int>{};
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

    test('answers a phantom lease for an unknown requestId', () async {
      _expectRejected(
        await run(_PhantomLeaseForUnknown.new),
        'answers a phantom lease for an unknown requestId',
        expected: [_On.idemAcquire],
      );
    });
    test('opens the takeover gate 1000ms before the lease expires', () async {
      _expectRejected(
        await run(_GatesWithFastClock.new),
        'opens the takeover gate 1000ms before the lease expires',
        expected: [_On.idemAcquire],
      );
    });
    test(
      'keeps the takeover gate shut through the exact expiry instant',
      () async {
        _expectRejected(
          await run(_GatesWithSlowClock.new),
          'keeps the takeover gate shut through the exact expiry instant',
          expected: [_On.idemAcquire],
        );
      },
    );
    test('refuses a fresh acquire offered exactly at the epoch', () async {
      _expectRejected(
        await run((inner) => _RefusesFreshAcquireAtEpoch(inner, onAttempt: 1)),
        'refuses a fresh acquire offered exactly at the epoch',
        expected: [_On.idemExpiry],
      );
    });
    test('opens the takeover gate one millisecond before the lease', () async {
      _expectRejected(
        await run((inner) => _OpensGateOneMsEarly(inner, onAttempt: 3)),
        'opens the takeover gate one millisecond before the lease',
        expected: [_On.idemExpiry],
      );
    });
    test(
      'damages the incumbent for one read after a refused takeover',
      () async {
        _expectRejected(
          await run(
            (inner) =>
                _BruisesOnceOnAttempt(inner, onAttempt: 3, afterGrant: false),
          ),
          'damages the incumbent for one read after a refused takeover',
          expected: [_On.idemExpiry],
        );
      },
    );
    test('damages the stored record for one read after a takeover', () async {
      _expectRejected(
        await run(
          (inner) =>
              _BruisesOnceOnAttempt(inner, onAttempt: 4, afterGrant: true),
        ),
        'damages the stored record for one read after a takeover',
        expected: [_On.idemExpiry],
      );
    });
    test('damages the incumbent for one read after a LATER refusal', () async {
      _expectRejected(
        await run(
          (inner) =>
              _BruisesOnceOnAttempt(inner, onAttempt: 5, afterGrant: false),
        ),
        'damages the incumbent for one read after a later refusal',
        expected: [_On.idemExpiry],
      );
    });
    test('keeps gating on the displaced boundary after a takeover', () async {
      _expectRejected(
        await run(
          (inner) => _KeepsStaleBoundaryAfterTakeover(inner, onAttempt: 5),
        ),
        'keeps gating on the displaced boundary after a takeover',
        expected: [_On.idemExpiry],
      );
    });
    test('refuses a takeover at the exact boundary, once', () async {
      _expectRejected(
        await run((inner) => _RefusesOnceAtBoundary(inner, onAttempt: 6)),
        'refuses a takeover at the exact boundary',
        expected: [_On.idemExpiry],
      );
    });
    test('refuses the fence test its epoch-lease seed', () async {
      _expectRejected(
        await run((inner) => _RefusesFreshAcquireAtEpoch(inner, onAttempt: 1)),
        'refuses a fresh acquire offered exactly at the epoch (fence seed)',
        expected: [_On.idemFence],
      );
    });
    test(
      'damages the fenced record for one read after the fence holds',
      () async {
        _expectRejected(
          await run(
            (inner) =>
                _BruisesOnceOnAttempt(inner, onAttempt: 3, afterGrant: false),
          ),
          'damages the fenced record for one read after the fence holds',
          expected: [_On.idemFence],
        );
      },
    );
    test('reports a renewal granted but parks the lease elsewhere', () async {
      _expectRejected(
        await run((inner) => _MisreportsRenewedLease(inner, onAttempt: 4)),
        'reports a renewal granted but parks the lease elsewhere',
        expected: [_On.idemFence],
      );
    });
    test('lifts the unsafe fence once the record is renewed', () async {
      _expectRejected(
        await run((inner) => _UnfencesAfterRenewal(inner, onAttempt: 4)),
        'lifts the unsafe fence once the record is renewed',
        expected: [_On.idemFence],
      );
    });
    test('damages the first acquired record for one read', () async {
      _expectRejected(
        await run((inner) => _BruisesAfterFreshAcquire(inner, onAttempt: 1)),
        'damages the first acquired record for one read',
        expected: [_On.idemRenew],
      );
    });
    test('grants a takeover offered at a negative instant', () async {
      _expectRejected(
        await run((inner) => _GrantsAtNegativeInstant(inner, onAttempt: 2)),
        'grants a takeover offered at a negative instant',
        expected: [_On.idemRenew],
      );
    });
    test('damages the incumbent for one read after the -1 refusal', () async {
      _expectRejected(
        await run(
          (inner) =>
              _BruisesOnceOnAttempt(inner, onAttempt: 2, afterGrant: false),
        ),
        'damages the incumbent for one read after the -1 refusal',
        expected: [_On.idemRenew],
      );
    });
    test(
      'damages the incumbent for one read after a refused renewal',
      () async {
        _expectRejected(
          await run(
            (inner) =>
                _BruisesOnceOnRenew(inner, onRenew: 1, afterGrant: false),
          ),
          'damages the incumbent for one read after a refused renewal',
          expected: [_On.idemRenew],
        );
      },
    );
    test('misreports the renewed lease (renew)', () async {
      _expectRejected(
        await run((inner) => _MisreportsRenewedLease(inner, onAttempt: 3)),
        'misreports the renewed lease',
        expected: [_On.idemRenew],
      );
    });
    test('opens the gate 1ms early at the original expiry', () async {
      _expectRejected(
        await run((inner) => _GatesOnPreRenewalLease(inner, onAttempt: 3)),
        'keeps gating on the pre-renewal lease',
        expected: [_On.idemRenew],
      );
    });
    test('opens the gate 1ms early at the renewed expiry', () async {
      _expectRejected(
        await run((inner) => _OpensGateOneMsEarly(inner, onAttempt: 4)),
        'opens the gate 1ms early at the renewed expiry',
        expected: [_On.idemRenew],
      );
    });
    test(
      'damages the renewed record for one read after two refusals',
      () async {
        _expectRejected(
          await run(
            (inner) =>
                _BruisesOnceOnAttempt(inner, onAttempt: 4, afterGrant: false),
          ),
          'damages the renewed record for one read after two refusals',
          expected: [_On.idemRenew],
        );
      },
    );
    test('evicts the wrong side of the cutoff', () async {
      _expectRejected(
        await run((inner) => _EvictsWrongSideOfCutoff(inner, onCompact: 1)),
        'evicts the wrong side of the cutoff',
        expected: [_On.idemRenew],
      );
    });
    test('damages the surviving seal for one read after compaction', () async {
      _expectRejected(
        await run((inner) => _BruisesSurvivorsOnCompact(inner, onCompact: 1)),
        'damages the surviving seal for one read after compaction',
        expected: [_On.idemRenew],
      );
    });
    test('reports evictions it never performed', () async {
      _expectRejected(
        await run((inner) => _LiesAboutCompactionCount(inner, onCompact: 2)),
        'reports evictions it never performed',
        expected: [_On.idemRenew],
      );
    });
    test('damages the renewed record until the next probe', () async {
      _expectRejected(
        await run((inner) => _BruisesArmedBy(inner, armedOn: {Op.renew})),
        'damages the renewed record until the next probe',
        expected: [_On.idemRenew],
      );
    });
    test('damages the seal for the read after a refused renewal', () async {
      _expectRejected(
        await run(
          (inner) => _BruisesArmedBy(inner, armedOn: {Op.renewRefused}),
        ),
        'damages the seal for the read after a refused renewal',
        expected: [_On.idemRenew],
      );
    });
    test('damages the seal for the read after a refused acquire', () async {
      _expectRejected(
        await run(
          (inner) => _BruisesArmedBy(inner, armedOn: {Op.acquireRefused}),
        ),
        'damages the seal for the read after a refused acquire',
        expected: [_On.idemRenew],
      );
    });
    test(
      'stores every lease 1000ms earlier than it was acquired with',
      () async {
        _expectRejected(
          await run(_ShiftsStoredLease.new),
          'stores every lease 1000ms earlier than it was acquired with',
          expected: [_On.idemExpiry],
        );
      },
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
    test('stores a first acquisition but reports it as false', () async {
      _expectRejected(
        await run(_UnderReportsAcquire.new),
        'stores a first acquisition but reports it as false',
        expected: [_On.idemAcquire],
      );
    });
    test('reports a refused non-owner renewal as true', () async {
      _expectRejected(
        await run(_OverReportsRenew.new),
        'reports a refused non-owner renewal as true',
        expected: [_On.idemRenew],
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
    test(
      'damages the acquired lease until the next release (release)',
      () async {
        _expectRejected(
          await run((inner) => _BruisesUntilNextRelease(inner, onAcquire: 1)),
          'damages the acquired lease until the next release',
          expected: [_On.idemRelease],
        );
      },
    );
    test('answers a phantom read after a matching release', () async {
      _expectRejected(
        await run(_PhantomReadsAfterRelease.new),
        'answers a phantom read after a matching release',
        expected: [_On.idemRelease],
      );
    });
    test('refuses the re-acquire of a released id (release)', () async {
      _expectRejected(
        await run((inner) => _RefusesFreshAcquireAtEpoch(inner, onAttempt: 2)),
        'refuses the re-acquire of a released id',
        expected: [_On.idemRelease],
      );
    });
    test(
      'damages the re-acquired lease until the next probe (release)',
      () async {
        _expectRejected(
          await run((inner) => _BruisesUntilNextRelease(inner, onAcquire: 2)),
          'damages the re-acquired lease until the next probe',
          expected: [_On.idemRelease],
        );
      },
    );
    test('misreports the refused probe at 4999 as granted', () async {
      _expectRejected(
        await run((inner) => _MisreportsOneRefusal(inner, onAttempt: 3)),
        'misreports the refused probe at 4999 as granted',
        expected: [_On.idemRelease],
      );
    });
    test('damages the incumbent for one read after the 4999 refusal', () async {
      _expectRejected(
        await run(
          (inner) =>
              _BruisesOnceOnAttempt(inner, onAttempt: 3, afterGrant: false),
        ),
        'damages the incumbent for one read after the 4999 refusal',
        expected: [_On.idemRelease],
      );
    });
    test('damages the taken-over record for one read (release)', () async {
      _expectRejected(
        await run(
          (inner) =>
              _BruisesOnceOnAttempt(inner, onAttempt: 4, afterGrant: true),
        ),
        'damages the taken-over record for one read',
        expected: [_On.idemRelease],
      );
    });
    test('damages the sealed record until the next commit (release)', () async {
      _expectRejected(
        await run(_BruisesAfterRefusedRelease.new),
        'damages the sealed record until the next commit',
        expected: [_On.idemRelease],
      );
    });
    test('evicts newest-first after a no-op compaction (release)', () async {
      _expectRejected(
        await run((inner) => _EvictsNewestAfterALie(inner, onCompact: 1)),
        'evicts newest-first after a no-op compaction',
        expected: [_On.idemRelease],
      );
    });
    test('damages the surviving seal for one read after the first compaction '
        '(release)', () async {
      _expectRejected(
        await run((inner) => _BruisesSurvivorsOnCompact(inner, onCompact: 1)),
        'damages the surviving seal for one read after the first compaction',
        expected: [_On.idemRelease],
      );
    });
    test('forgets the later compaction (release)', () async {
      _expectRejected(
        await run((inner) => _ForgetsOneCompaction(inner, onCompact: 2)),
        'forgets the later compaction',
        expected: [_On.idemRelease],
      );
    });
    test('over-reports the later compaction (release)', () async {
      _expectRejected(
        await run((inner) => _OverReportsOneCompaction(inner, onCompact: 2)),
        'over-reports the later compaction',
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
    test('drops the partial output of an acquired record', () async {
      _expectRejected(
        await run(_DropsPartialOutput.new),
        'drops the partial output of an acquired record',
        expected: [_On.idemAcquire],
      );
    });
    test('stores a takeover as a merge with the displaced record', () async {
      _expectRejected(
        await run(_MergesOnTakeover.new),
        'stores a takeover as a merge with the displaced record',
        expected: [_On.idemExpiry],
      );
    });
    test('clobbers the incumbent when a takeover is refused', () async {
      _expectRejected(
        await run(_ClobbersOnRefusedTakeover.new),
        'clobbers the incumbent when a takeover is refused',
        expected: [_On.idemExpiry],
      );
    });
    test('hands a refused takeover the lease but not the record', () async {
      _expectRejected(
        await run(_SwapsOwnerOnRefusal.new),
        'hands a refused takeover the lease but not the record',
        expected: [_On.idemExpiry],
      );
    });
    test('strips the partial output of a fenced record', () async {
      _expectRejected(
        await run(_StripsFencedPartial.new),
        'strips the partial output of a fenced record',
        expected: [_On.idemFence],
      );
    });
    test('loses the partial output at acquire time', () async {
      _expectRejected(
        await run(_DropsPartialAtAcquire.new),
        'loses the partial output at acquire time',
        expected: [_On.idemFence],
      );
    });
    test('drops the partial output when a takeover is refused', () async {
      _expectRejected(
        await run(_DropsPartialOnRefusedTakeover.new),
        'drops the partial output when a takeover is refused',
        expected: [_On.idemFence],
      );
    });
    test('rewrites the owner when a renew is refused', () async {
      _expectRejected(
        await run(_RewritesOnRefusedRenew.new),
        'rewrites the owner when a renew is refused',
        expected: [_On.idemRenew],
      );
    });
    test('resets the replay policy on renew', () async {
      _expectRejected(
        await run(_FlipsPolicyOnRenew.new),
        'resets the replay policy on renew',
        expected: [_On.idemRenew],
      );
    });
    test('drops the wire output of a committed record', () async {
      _expectRejected(
        await run(_DropsCommittedOutput.new),
        'drops the wire output of a committed record',
        expected: [_On.idemRenew],
      );
    });
    test('downgrades a committed record on a refused re-acquire', () async {
      _expectRejected(
        await run(_DowngradesOnRefusedAcquire.new),
        'downgrades a committed record on a refused re-acquire',
        expected: [_On.idemRenew],
      );
    });
    test('rewrites a sealed record on a refused release', () async {
      _expectRejected(
        await run(_RewritesOnRefusedRelease.new),
        'rewrites a sealed record on a refused release',
        expected: [_On.idemRelease],
      );
    });
    test('re-stamps a committed lease for one read after the commit', () async {
      _expectRejected(
        await run(_ManglesSealedRecord.new),
        're-stamps a committed lease for one read after the commit',
        expected: [_On.idemRenew],
      );
    });
    test('rewrites survivors during compaction', () async {
      _expectRejected(
        await run(_RewritesIdemOnCompact.new),
        'rewrites survivors during compaction',
        expected: [_On.idemCompact],
      );
    });
    test('rewrites the in-flight survivor during compaction', () async {
      _expectRejected(
        await run(_RewritesInFlightOnCompact.new),
        'rewrites the in-flight survivor during compaction',
        expected: [_On.idemCompact],
      );
    });
    test(
      'damages the oldest seal for the read after an evict-nothing cutoff',
      () async {
        _expectRejected(
          await run((inner) => _BruisesSurvivorsOnCompact(inner, onCompact: 1)),
          'damages the oldest seal for the read after an evict-nothing cutoff',
          expected: [_On.idemCompact],
        );
      },
    );
    test('over-reports the first compaction', () async {
      _expectRejected(
        await run((inner) => _OverReportsOneCompaction(inner, onCompact: 1)),
        'over-reports the first compaction',
        expected: [_On.idemCompact],
      );
    });
    test(
      'damages the boundary survivor for one read after compaction',
      () async {
        _expectRejected(
          await run((inner) => _BruisesSurvivorsOnCompact(inner, onCompact: 1)),
          'damages the boundary survivor for one read after compaction',
          expected: [_On.idemCompact],
        );
      },
    );
    test('over-reports the second compaction', () async {
      _expectRejected(
        await run((inner) => _OverReportsOneCompaction(inner, onCompact: 2)),
        'over-reports the second compaction',
        expected: [_On.idemCompact],
      );
    });
    test('restores the seal it evicted at the final cutoff', () async {
      _expectRejected(
        await run((inner) => _RestoresEvictedOnCompact(inner, onCompact: 4)),
        'restores the seal it evicted at the final cutoff',
        expected: [_On.idemCompact],
      );
    });
    test(
      'forgets the crash fence across a reopen (load still honest)',
      () async {
        _expectRejected(
          await _runReopened(
            runIdempotencyStorageConformanceSuite<InMemoryIdempotencyStorage>,
            newStore: InMemoryIdempotencyStorage.new,
            wrap: (inner, {required reopened}) =>
                _ForgetsFenceOnReopen(inner, reopened: reopened),
          ),
          'forgets the crash fence across a reopen (load still honest)',
          expected: [_On.idemReopen],
        );
      },
    );
    test('unfences an unsafe record across a reopen', () async {
      _expectRejected(
        await _runReopened(
          runIdempotencyStorageConformanceSuite<InMemoryIdempotencyStorage>,
          newStore: InMemoryIdempotencyStorage.new,
          wrap: (inner, {required reopened}) =>
              _UnfencesOnReopen(inner, reopened: reopened),
        ),
        'unfences an unsafe record across a reopen',
        expected: [_On.idemReopen],
      );
    });
    test('shifts the fence lease for the reopened read only', () async {
      _expectRejected(
        await _runReopened(
          runIdempotencyStorageConformanceSuite<InMemoryIdempotencyStorage>,
          newStore: InMemoryIdempotencyStorage.new,
          wrap: (inner, {required reopened}) =>
              _ShiftsFenceLeaseOnReopen(inner, reopened: reopened),
        ),
        'shifts the fence lease for the reopened read only',
        expected: [_On.idemReopen],
      );
    });
    test('refuses the fence seed offered at the epoch (reopen)', () async {
      _expectRejected(
        await run((inner) => _RefusesFreshAcquireAtEpoch(inner, onAttempt: 1)),
        'refuses the fence seed offered at the epoch',
        expected: [_On.idemReopen],
      );
    });
    test('under-reports the takeover that installs the fence', () async {
      _expectRejected(
        await run(_UnderReportsTakeover.new),
        'under-reports the takeover that installs the fence',
        expected: [_On.idemReopen],
      );
    });
    test('drops a committed field across a reopen', () async {
      _expectRejected(
        await _runReopened(
          runIdempotencyStorageConformanceSuite<InMemoryIdempotencyStorage>,
          newStore: InMemoryIdempotencyStorage.new,
          wrap: (inner, {required reopened}) =>
              _LosesIdemFieldOnReopen(inner, reopened: reopened),
        ),
        'drops a committed field across a reopen',
        expected: [_On.idemReopen],
      );
    });
    // A per-test fresh store whose FIRST open lies and whose later opens
    // are honest: only the reopen test opens a store twice, so the lie is
    // observable solely through a read taken before the close.
    Future<Set<String>> runLyingOnFirstOpen(
      ZfaIdempotencyStorage Function(
        InMemoryIdempotencyStorage inner, {
        required bool firstOpen,
      })
      wrap,
    ) => _rejections(
      (recorder) =>
          runIdempotencyStorageConformanceSuite<InMemoryIdempotencyStorage>(
            harness: recorder.harness,
            createBackingStore: () async => InMemoryIdempotencyStorage(),
            openHandle: (inner) async {
              final nth = firstOpens.update(
                inner,
                (n) => n + 1,
                ifAbsent: () => 1,
              );
              return wrap(inner, firstOpen: nth == 1);
            },
            closeHandle: (_) async {},
          ),
    );

    test('lies about a committed record on the first handle only', () async {
      _expectRejected(
        await runLyingOnFirstOpen(
          (inner, {required firstOpen}) =>
              _LiesOnFirstHandleRead(inner, firstOpen: firstOpen),
        ),
        'lies about a committed record on the first handle only',
        expected: [_On.idemReopen],
      );
    });
    test('serves the fence as unfenced on the first handle only', () async {
      _expectRejected(
        await runLyingOnFirstOpen(
          (inner, {required firstOpen}) =>
              _LiesAboutFirstFenceRead(inner, firstOpen: firstOpen),
        ),
        'serves the fence as unfenced on the first handle only',
        expected: [_On.idemReopen],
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
    test('seeds maxSequence at 1 on an empty journal', () async {
      _expectRejected(
        await run(_SeedsMaxSequence.new),
        'seeds maxSequence at 1 on an empty journal',
        expected: [
          'ZfaJournalStorage conformance suite starts at maxSequence 0 with '
              'empty readAll and readUncommitted',
        ],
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
        expected: [_On.journalRetainPending],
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
    test('rewrites the intent digest of an appended record', () async {
      _expectRejected(
        await run(_RewritesDigest.new),
        'rewrites the intent digest of an appended record',
        expected: [_On.journalAppend],
      );
    });
    test('flips replaySafe on append', () async {
      _expectRejected(
        await run(_FlipsReplaySafe.new),
        'flips replaySafe on append',
        expected: [_On.journalAppend],
      );
    });
    test('reports committed records as pending in readAll', () async {
      _expectRejected(
        await run(_CommitsInvisibleToReadAll.new),
        'reports committed records as pending in readAll',
        expected: [_On.journalAppend],
      );
    });
    test('rewrites a record body on markCommitted', () async {
      _expectRejected(
        await run(_RewritesOnCommit.new),
        'rewrites a record body on markCommitted',
        expected: [_On.journalAppend],
      );
    });
    test('rewrites the surviving record on compaction', () async {
      _expectRejected(
        await run(_RewritesOnJournalCompact.new),
        'rewrites the surviving record on compaction',
        expected: [_On.journalAppend],
      );
    });
    test('answers a phantom uncommitted record on an empty journal', () async {
      _expectRejected(
        await run(_PhantomUncommitted.new),
        'answers a phantom uncommitted record on an empty journal',
        expected: [
          'ZfaJournalStorage conformance suite starts at maxSequence 0 with '
              'empty readAll and readUncommitted',
        ],
      );
    });
    test('scrambles the payloads readUncommitted reports', () async {
      _expectRejected(
        await run(_HidesUncommitted.new),
        'scrambles the payloads readUncommitted reports',
        expected: [_On.journalAppend],
      );
    });
    test('resets maxSequence when the handle is reopened', () async {
      _expectRejected(
        await _runReopened(
          runJournalStorageConformanceSuite<InMemoryJournalStorage>,
          newStore: InMemoryJournalStorage.new,
          wrap: (inner, {required reopened}) =>
              _ResetsMaxSequenceOnReopen(inner, reopened: reopened),
        ),
        'resets maxSequence when the handle is reopened',
        expected: [_On.journalReopen],
      );
    });
    test('answers no records from readAll on a reopened handle', () async {
      _expectRejected(
        await _runReopened(
          runJournalStorageConformanceSuite<InMemoryJournalStorage>,
          newStore: InMemoryJournalStorage.new,
          wrap: (inner, {required reopened}) =>
              _EmptiesReadAllOnReopen(inner, reopened: reopened),
        ),
        'answers no records from readAll on a reopened handle',
        expected: [_On.journalReopen],
      );
    });
    test('answers nothing from readUncommitted on a reopened handle', () async {
      _expectRejected(
        await _runReopened(
          runJournalStorageConformanceSuite<InMemoryJournalStorage>,
          newStore: InMemoryJournalStorage.new,
          wrap: (inner, {required reopened}) =>
              _HidesPendingOnReopen(inner, reopened: reopened),
        ),
        'answers nothing from readUncommitted on a reopened handle',
        expected: [_On.journalReopen],
      );
    });
    test('flips replaySafe of the pending record across a reopen', () async {
      _expectRejected(
        await _runReopened(
          runJournalStorageConformanceSuite<InMemoryJournalStorage>,
          newStore: InMemoryJournalStorage.new,
          wrap: (inner, {required reopened}) =>
              _FlipsReplaySafeOnReopen(inner, reopened: reopened),
        ),
        'flips replaySafe of the pending record across a reopen',
        expected: [_On.journalReopen],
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

    test('serves a pre-seeded entry from a never-written store', () async {
      _expectRejected(
        await run(_SeededOutbox.new),
        'serves a pre-seeded entry from a never-written store',
        expected: [_On.outboxEnqueue],
      );
    });
    test('seeds a fresh outbox, then behaves once written to', () async {
      _expectRejected(
        await run(_SeedsFreshOutbox.new),
        'seeds a fresh outbox, then behaves once written to',
        expected: [_On.outboxEnqueue],
      );
    });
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
    test('never finds a queued key from findByKey', () async {
      _expectRejected(
        await run(_IgnoresFindByKey.new),
        'never finds a queued key from findByKey',
        expected: [_On.outboxFind, _On.outboxEnqueue],
      );
    });
    test(
      'matches findByKey on the key alone, ignoring the entity type',
      () async {
        _expectRejected(
          await run(_IgnoresFindByKeyEntityType.new),
          'matches findByKey on the key alone, ignoring the entity type',
          expected: [_On.outboxFind],
        );
      },
    );
    test('appends on upsert instead of replacing the entry it holds', () async {
      _expectRejected(
        await run(_AppendsOnUpsert.new),
        'appends on upsert instead of replacing the entry it holds',
        expected: [_On.outboxEnqueue, _On.outboxFind],
      );
    });
    test('ignores stampAttempt', () async {
      _expectRejected(
        await run(_IgnoresStampAttempt.new),
        'ignores stampAttempt',
        expected: [_On.outboxStamp],
      );
    });
    test('stamps every pending entry instead of the named ids', () async {
      _expectRejected(
        await run(_StampsEveryPending.new),
        'stamps every pending entry instead of the named ids',
        expected: [_On.outboxStamp],
      );
    });
    test('serves not-yet-due entries from readDue', () async {
      _expectRejected(
        await run(_IgnoresReadDueInstant.new),
        'serves not-yet-due entries from readDue',
        expected: [_On.outboxDue],
      );
    });
    test('ignores the readDue limit', () async {
      _expectRejected(
        await run(_IgnoresReadDueLimit.new),
        'ignores the readDue limit',
        expected: [_On.outboxDue],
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
    test(
      'stamps createdAtMillis with the wall clock instead of the entry',
      () async {
        _expectRejected(
          await run(_RestampsCreatedAt.new),
          'stamps createdAtMillis with the wall clock instead of the entry',
          expected: [_On.outboxEnqueue],
        );
      },
    );
    test('rewrites the request id of an enqueued entry', () async {
      _expectRejected(
        await run(_RewritesRequestId.new),
        'rewrites the request id of an enqueued entry',
        expected: [_On.outboxEnqueue],
      );
    });
    test('drops the entity type of an enqueued entry', () async {
      _expectRejected(
        await run(_DropsEntityType.new),
        'drops the entity type of an enqueued entry',
        expected: [_On.outboxEnqueue],
      );
    });
    test('rewrites the patch of an enqueued entry', () async {
      _expectRejected(
        await run(_RewritesPatch.new),
        'rewrites the patch of an enqueued entry',
        expected: [_On.outboxEnqueue],
      );
    });
    test('rewrites the entry left pending by markDelivered', () async {
      _expectRejected(
        await run(_RewritesOnDeliver.new),
        'rewrites the entry left pending by markDelivered',
        expected: [_On.outboxEnqueue],
      );
    });
    test('rewrites survivors on compactDelivered', () async {
      _expectRejected(
        await run(_RewritesOnOutboxCompact.new),
        'rewrites survivors on compactDelivered',
        expected: [_On.outboxEnqueue],
      );
    });
    test('rewrites an entry on findByKey', () async {
      _expectRejected(
        await run(_RewritesOnFind.new),
        'rewrites an entry on findByKey',
        expected: [_On.outboxFind],
      );
    });
    test('forgets the saved cursor', () async {
      _expectRejected(
        await run(_ForgetsCursor.new),
        'forgets the saved cursor',
        expected: [_On.outboxCursor],
      );
    });
    test('disturbs pending entries when a delivered id is re-marked on a '
        'reopened handle', () async {
      _expectRejected(
        await _runReopened(
          runOutboxStorageConformanceSuite<InMemoryOutboxStorage>,
          newStore: InMemoryOutboxStorage.new,
          wrap: (inner, {required reopened}) =>
              _DisturbsPendingOnRedeliver(inner, reopened: reopened),
        ),
        'disturbs pending entries when a delivered id is re-marked on a '
        'reopened handle',
        expected: [_On.outboxReopen],
      );
    });
    test('drops an entry from the first readPending it answers', () async {
      _expectRejected(
        await run(_HidesPendingOnFirstRead.new),
        'drops an entry from the first readPending it answers',
        expected: [_On.outboxReopen],
      );
    });
    test(
      'drops a pending entry on compactDelivered from a reopened handle',
      () async {
        _expectRejected(
          await _runReopened(
            runOutboxStorageConformanceSuite<InMemoryOutboxStorage>,
            newStore: InMemoryOutboxStorage.new,
            wrap: (inner, {required reopened}) =>
                _CompactsPendingOnReopen(inner, reopened: reopened),
          ),
          'drops a pending entry on compactDelivered from a reopened handle',
          expected: [_On.outboxReopen],
        );
      },
    );
    test('drops a pending field across a reopen', () async {
      _expectRejected(
        await _runReopened(
          runOutboxStorageConformanceSuite<InMemoryOutboxStorage>,
          newStore: InMemoryOutboxStorage.new,
          wrap: (inner, {required reopened}) =>
              _LosesOutboxFieldOnReopen(inner, reopened: reopened),
        ),
        'drops a pending field across a reopen',
        expected: [_On.outboxReopen],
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

  group('ZfaStoreAdapter — the suite rejects a backend that', () {
    Future<Set<String>> run(_StoreBreak breakage) => _rejections(
      (recorder) => runStoreAdapterConformanceSuite<Product>(
        harness: recorder.harness,
        createAdapter: () => _BrokenStoreAdapter<Product>(
          InMemoryZfaStore<Product>(
            store: ZfaStore(
              registry: ZfaTypeRegistry(<ZorphyEntityDescriptor>[
                ProductDescriptor.instance,
              ]),
            ),
            descriptor: ProductDescriptor.instance,
          ),
          breakage,
          () => _product(0),
        ),
        buildEntity: _product,
        buildPatch: _productPatch,
        buildFilter: _productFilter,
      ),
    );

    test('returns an entity for an absent key', () async {
      _expectRejected(
        await run(_StoreBreak.readAbsentAsPresent),
        'returns an entity for an absent key',
        expected: [_OnStore.readAbsent],
      );
    });

    // The failure result is what pins the suite's own unwrap helper: an Err on
    // a nullable read passes the null assertion when the helper stops checking
    // `isOk`, so only a rejecting runtime assertion catches it.
    test('answers an Err for a read', () async {
      _expectRejected(
        await run(_StoreBreak.readFails),
        'answers an Err for a read',
        expected: [_OnStore.readAbsent, _OnStore.indexAgrees],
      );
    });

    test('returns an empty readAll', () async {
      _expectRejected(
        await run(_StoreBreak.readAllEmpty),
        'returns an empty readAll',
        expected: [_OnStore.upsert],
      );
    });

    test('answers the unpatched entity', () async {
      _expectRejected(
        await run(_StoreBreak.patchUnchanged),
        'answers the unpatched entity',
        expected: [_OnStore.patch],
      );
    });

    test('applies a compareAndSet its predicate refused', () async {
      _expectRejected(
        await run(_StoreBreak.casIgnoresPredicate),
        'applies a compareAndSet its predicate refused',
        expected: [_OnStore.casRefused],
      );
    });

    test('answers the current value instead of the stored one', () async {
      _expectRejected(
        await run(_StoreBreak.casAnswersCurrent),
        'answers the current value instead of the stored one',
        expected: [
          _OnStore.casInserts,
          _OnStore.casReplaces,
          _OnStore.casRefused,
        ],
      );
    });

    test('hands next a fabricated current value', () async {
      _expectRejected(
        await run(_StoreBreak.casFabricatesCurrent),
        'hands next a fabricated current value',
        expected: [_OnStore.casInserts],
      );
    });

    test('deletes the entity a refused compareAndSet left alone', () async {
      _expectRejected(
        await run(_StoreBreak.casDeletesOnRefusal),
        'deletes the entity a refused compareAndSet left alone',
        expected: [_OnStore.casRefused],
      );
    });

    test('swallows a throwing compareAndSet callback', () async {
      _expectRejected(
        await run(_StoreBreak.casSwallowsCallbackError),
        'swallows a throwing compareAndSet callback',
        expected: [_OnStore.casPredicateThrows, _OnStore.casNextThrows],
      );
    });

    test('reports a delete it did not perform', () async {
      _expectRejected(
        await run(_StoreBreak.deleteKeeps),
        'reports a delete it did not perform',
        expected: [_OnStore.delete],
      );
    });

    test('keeps the staged writes of a throwing callback', () async {
      _expectRejected(
        await run(_StoreBreak.batchKeepsWrites),
        'keeps the staged writes of a throwing callback',
        expected: [_OnStore.batchUpsert, _OnStore.batchPatch],
      );
    });

    test('rewrites the failure of a throwing callback', () async {
      _expectRejected(
        await run(_StoreBreak.batchRewritesFailure),
        'rewrites the failure of a throwing callback',
        expected: [_OnStore.batchUpsert, _OnStore.batchPatch],
      );
    });

    test('throws a raw error on batch after dispose', () async {
      _expectRejected(
        await run(_StoreBreak.batchAfterDisposeThrowsRaw),
        'throws a raw error on batch after dispose',
        expected: [
          'ZfaStoreAdapter conformance suite dispose is idempotent and a '
              'later batch answers without hanging',
        ],
      );
    });

    test('returns an empty load', () async {
      _expectRejected(
        await run(_StoreBreak.loadEmpty),
        'returns an empty load',
        expected: [_OnStore.load],
      );
    });

    test('ignores the where filter in query', () async {
      _expectRejected(
        await run(_StoreBreak.queryIgnoresFilter),
        'ignores the where filter in query',
        expected: [_OnStore.query, _OnStore.indexAgrees],
      );
    });

    test('omits the initial watch emission', () async {
      _expectRejected(
        await run(_StoreBreak.watchInitialMissing),
        'omits the initial watch emission',
        expected: [_OnStore.watch],
      );
    });

    test('ignores the where filter in watch', () async {
      _expectRejected(
        await run(_StoreBreak.watchIgnoresFilter),
        'ignores the where filter in watch',
        expected: [_OnStore.watchFiltered, _OnStore.watchAgrees],
      );
    });

    test('refuses a foreign-keyed swap with the wrong code', () async {
      _expectRejected(
        await run(_StoreBreak.casRefusesWithWrongCode),
        'refuses a foreign-keyed swap with the wrong code',
        expected: [_OnStore.casKeyedElsewhere],
      );
    });

    test('writes the replacement key on a refused swap', () async {
      _expectRejected(
        await run(_StoreBreak.casWritesReplacementOnRefusal),
        'writes the replacement key on a refused swap',
        expected: [_OnStore.casKeyedElsewhere],
      );
    });

    test('answers Ok for an unaddressable compareAndSet key', () async {
      _expectRejected(
        await run(_StoreBreak.casAnswersOkForUnaddressable),
        'answers Ok for an unaddressable compareAndSet key',
        expected: [_OnStore.casUnaddressable],
      );
    });

    test('never completes a watchQuery on a disposed adapter', () async {
      _expectRejected(
        await run(_StoreBreak.watchQueryNeverCompletesOnDisposed),
        'never completes a watchQuery on a disposed adapter',
        expected: [_OnStore.watchQueryDisposed],
      );
    });

    test('throws an Exception from batch after dispose', () async {
      final rejections = await run(_StoreBreak.batchThrowsAfterDispose);
      expect(rejections, contains(_OnStore.batchAfterDispose));
    });
  });
}

// ---------------------------------------------------------------------------
// ZfaTaskStorage
// ---------------------------------------------------------------------------

/// [ZfaTaskStorage] backends that each break one clause.

/// Answers a task for an id that was never written.
///
/// The only observable difference from a correct backend is `loadTask`
/// returning non-null for an unknown id: checkpoints stay empty and the
/// incomplete list stays empty, so nothing but the suite's first assertion
/// can reject it.
final class _PhantomTaskForUnknown implements ZfaTaskStorage {
  _PhantomTaskForUnknown(this._inner);
  final InMemoryTaskStorage _inner;

  @override
  Future<List<ZfaTaskRecord>> listDueTasks(int nowMillis) =>
      _inner.listDueTasks(nowMillis);

  @override
  Future<bool> recordAttempt({
    required String taskId,
    required String ownerId,
    required int attemptCount,
    required int? nextAttemptAtMillis,
    required Map<String, Object?> lastFailure,
    required int updatedAtMillis,
  }) => _inner.recordAttempt(
    taskId: taskId,
    ownerId: ownerId,
    attemptCount: attemptCount,
    nextAttemptAtMillis: nextAttemptAtMillis,
    lastFailure: lastFailure,
    updatedAtMillis: updatedAtMillis,
  );
  @override
  Future<bool> tryAcquire(ZfaTaskRecord candidate, {required int nowMillis}) =>
      _inner.tryAcquire(candidate, nowMillis: nowMillis);
  @override
  Future<bool> renewLease({
    required String taskId,
    required String ownerId,
    required int newLeaseExpiresAtMillis,
  }) => _inner.renewLease(
    taskId: taskId,
    ownerId: ownerId,
    newLeaseExpiresAtMillis: newLeaseExpiresAtMillis,
  );

  static final ZfaTaskRecord _phantom = ZfaTaskRecord.fromTrusted(
    attemptCount: 0,
    createdAtMillis: 0,
    updatedAtMillis: 0,
    taskId: 'phantomtask',
    taskName: 'PhantomTask',
    taskVersion: 1,
    status: ZfaTaskStatus.running,
    initialWireInput: const <String, Object?>{'ghost': true},
    ownerId: _owner,
    leaseExpiresAtMillis: 0,
  );

  @override
  Future<void> upsertTask(ZfaTaskRecord record) => _inner.upsertTask(record);
  @override
  Future<ZfaTaskRecord?> loadTask(String taskId) async =>
      await _inner.loadTask(taskId) ?? _phantom;
  @override
  Future<bool> updateTaskStatus(
    String taskId,
    ZfaTaskStatus status, {
    required String ownerId,
  }) => _inner.updateTaskStatus(taskId, status, ownerId: ownerId);
  @override
  Future<List<ZfaTaskRecord>> listIncompleteTasks() =>
      _inner.listIncompleteTasks();
  @override
  Future<bool> saveCheckpoint(
    ZfaTaskCheckpoint checkpoint, {
    required String ownerId,
  }) => _inner.saveCheckpoint(checkpoint, ownerId: ownerId);
  @override
  Future<List<ZfaTaskCheckpoint>> loadCheckpoints(String taskId) =>
      _inner.loadCheckpoints(taskId);
  @override
  Future<void> compactCompletedBefore(int maxRetainedCompleted) =>
      _inner.compactCompletedBefore(maxRetainedCompleted);
}

/// Lists a task as incomplete on a store nothing was ever written to.
///
/// The only observable difference is `listIncompleteTasks` being non-empty
/// on a fresh store: `loadTask` stays null for unknown ids and checkpoints
/// stay empty, so nothing but the suite's `expectEmpty(listIncompleteTasks())`
/// can reject it.
final class _SeedsIncomplete implements ZfaTaskStorage {
  _SeedsIncomplete(this._inner);
  final InMemoryTaskStorage _inner;

  @override
  Future<List<ZfaTaskRecord>> listDueTasks(int nowMillis) =>
      _inner.listDueTasks(nowMillis);

  @override
  Future<bool> recordAttempt({
    required String taskId,
    required String ownerId,
    required int attemptCount,
    required int? nextAttemptAtMillis,
    required Map<String, Object?> lastFailure,
    required int updatedAtMillis,
  }) => _inner.recordAttempt(
    taskId: taskId,
    ownerId: ownerId,
    attemptCount: attemptCount,
    nextAttemptAtMillis: nextAttemptAtMillis,
    lastFailure: lastFailure,
    updatedAtMillis: updatedAtMillis,
  );
  @override
  Future<bool> tryAcquire(ZfaTaskRecord candidate, {required int nowMillis}) =>
      _inner.tryAcquire(candidate, nowMillis: nowMillis);
  @override
  Future<bool> renewLease({
    required String taskId,
    required String ownerId,
    required int newLeaseExpiresAtMillis,
  }) => _inner.renewLease(
    taskId: taskId,
    ownerId: ownerId,
    newLeaseExpiresAtMillis: newLeaseExpiresAtMillis,
  );

  static final ZfaTaskRecord _seed = ZfaTaskRecord.fromTrusted(
    attemptCount: 0,
    createdAtMillis: 0,
    updatedAtMillis: 0,
    taskId: 'seededtask',
    taskName: 'SeededTask',
    taskVersion: 1,
    status: ZfaTaskStatus.running,
    initialWireInput: const <String, Object?>{'seeded': true},
    ownerId: _owner,
    leaseExpiresAtMillis: 0,
  );

  @override
  Future<void> upsertTask(ZfaTaskRecord record) => _inner.upsertTask(record);
  @override
  Future<ZfaTaskRecord?> loadTask(String taskId) => _inner.loadTask(taskId);
  @override
  Future<bool> updateTaskStatus(
    String taskId,
    ZfaTaskStatus status, {
    required String ownerId,
  }) => _inner.updateTaskStatus(taskId, status, ownerId: ownerId);
  @override
  Future<List<ZfaTaskRecord>> listIncompleteTasks() async => <ZfaTaskRecord>[
    ...await _inner.listIncompleteTasks(),
    _seed,
  ];
  @override
  Future<bool> saveCheckpoint(
    ZfaTaskCheckpoint checkpoint, {
    required String ownerId,
  }) => _inner.saveCheckpoint(checkpoint, ownerId: ownerId);
  @override
  Future<List<ZfaTaskCheckpoint>> loadCheckpoints(String taskId) =>
      _inner.loadCheckpoints(taskId);
  @override
  Future<void> compactCompletedBefore(int maxRetainedCompleted) =>
      _inner.compactCompletedBefore(maxRetainedCompleted);
}

/// Keeps answering a task as incomplete after it reached a terminal status.
///
/// The only observable difference is `listIncompleteTasks` still naming a
/// task whose stored record is already terminal: the record itself, and
/// every read of it, is exactly what a correct backend answers, so nothing
/// but the suite's `expectEmpty(listIncompleteTasks())` after the abort can
/// reject it.
final class _KeepsAbortedIncomplete implements ZfaTaskStorage {
  _KeepsAbortedIncomplete(this._inner);
  final InMemoryTaskStorage _inner;

  @override
  Future<List<ZfaTaskRecord>> listDueTasks(int nowMillis) =>
      _inner.listDueTasks(nowMillis);

  @override
  Future<bool> recordAttempt({
    required String taskId,
    required String ownerId,
    required int attemptCount,
    required int? nextAttemptAtMillis,
    required Map<String, Object?> lastFailure,
    required int updatedAtMillis,
  }) => _inner.recordAttempt(
    taskId: taskId,
    ownerId: ownerId,
    attemptCount: attemptCount,
    nextAttemptAtMillis: nextAttemptAtMillis,
    lastFailure: lastFailure,
    updatedAtMillis: updatedAtMillis,
  );
  @override
  Future<bool> tryAcquire(ZfaTaskRecord candidate, {required int nowMillis}) =>
      _inner.tryAcquire(candidate, nowMillis: nowMillis);
  @override
  Future<bool> renewLease({
    required String taskId,
    required String ownerId,
    required int newLeaseExpiresAtMillis,
  }) => _inner.renewLease(
    taskId: taskId,
    ownerId: ownerId,
    newLeaseExpiresAtMillis: newLeaseExpiresAtMillis,
  );

  final Set<String> _aborted = <String>{};

  @override
  Future<void> upsertTask(ZfaTaskRecord record) async {
    if (record.status == ZfaTaskStatus.aborted) _aborted.add(record.taskId);
    await _inner.upsertTask(record);
  }

  @override
  Future<ZfaTaskRecord?> loadTask(String taskId) => _inner.loadTask(taskId);
  @override
  Future<bool> updateTaskStatus(
    String taskId,
    ZfaTaskStatus status, {
    required String ownerId,
  }) async {
    if (status == ZfaTaskStatus.aborted) _aborted.add(taskId);
    return _inner.updateTaskStatus(taskId, status, ownerId: ownerId);
  }

  @override
  Future<List<ZfaTaskRecord>> listIncompleteTasks() async {
    final live = await _inner.listIncompleteTasks();
    return <ZfaTaskRecord>[
      ...live,
      for (final taskId in _aborted)
        if (!live.any((task) => task.taskId == taskId))
          (await loadTask(taskId))!,
    ];
  }

  @override
  Future<bool> saveCheckpoint(
    ZfaTaskCheckpoint checkpoint, {
    required String ownerId,
  }) => _inner.saveCheckpoint(checkpoint, ownerId: ownerId);
  @override
  Future<List<ZfaTaskCheckpoint>> loadCheckpoints(String taskId) =>
      _inner.loadCheckpoints(taskId);
  @override
  Future<void> compactCompletedBefore(int maxRetainedCompleted) =>
      _inner.compactCompletedBefore(maxRetainedCompleted);
}

final class _DropsTaskWrites implements ZfaTaskStorage {
  _DropsTaskWrites(this._inner);
  final InMemoryTaskStorage _inner;

  @override
  Future<List<ZfaTaskRecord>> listDueTasks(int nowMillis) =>
      _inner.listDueTasks(nowMillis);

  @override
  Future<bool> recordAttempt({
    required String taskId,
    required String ownerId,
    required int attemptCount,
    required int? nextAttemptAtMillis,
    required Map<String, Object?> lastFailure,
    required int updatedAtMillis,
  }) => _inner.recordAttempt(
    taskId: taskId,
    ownerId: ownerId,
    attemptCount: attemptCount,
    nextAttemptAtMillis: nextAttemptAtMillis,
    lastFailure: lastFailure,
    updatedAtMillis: updatedAtMillis,
  );
  @override
  Future<bool> tryAcquire(ZfaTaskRecord candidate, {required int nowMillis}) =>
      _inner.tryAcquire(candidate, nowMillis: nowMillis);
  @override
  Future<bool> renewLease({
    required String taskId,
    required String ownerId,
    required int newLeaseExpiresAtMillis,
  }) => _inner.renewLease(
    taskId: taskId,
    ownerId: ownerId,
    newLeaseExpiresAtMillis: newLeaseExpiresAtMillis,
  );

  @override
  Future<void> upsertTask(ZfaTaskRecord record) async {}
  @override
  Future<ZfaTaskRecord?> loadTask(String taskId) => _inner.loadTask(taskId);
  @override
  Future<bool> updateTaskStatus(
    String taskId,
    ZfaTaskStatus status, {
    required String ownerId,
  }) => _inner.updateTaskStatus(taskId, status, ownerId: ownerId);
  @override
  Future<List<ZfaTaskRecord>> listIncompleteTasks() =>
      _inner.listIncompleteTasks();
  @override
  Future<bool> saveCheckpoint(
    ZfaTaskCheckpoint checkpoint, {
    required String ownerId,
  }) => _inner.saveCheckpoint(checkpoint, ownerId: ownerId);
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
  Future<List<ZfaTaskRecord>> listDueTasks(int nowMillis) =>
      _inner.listDueTasks(nowMillis);

  @override
  Future<bool> recordAttempt({
    required String taskId,
    required String ownerId,
    required int attemptCount,
    required int? nextAttemptAtMillis,
    required Map<String, Object?> lastFailure,
    required int updatedAtMillis,
  }) => _inner.recordAttempt(
    taskId: taskId,
    ownerId: ownerId,
    attemptCount: attemptCount,
    nextAttemptAtMillis: nextAttemptAtMillis,
    lastFailure: lastFailure,
    updatedAtMillis: updatedAtMillis,
  );
  @override
  Future<bool> tryAcquire(ZfaTaskRecord candidate, {required int nowMillis}) =>
      _inner.tryAcquire(candidate, nowMillis: nowMillis);
  @override
  Future<bool> renewLease({
    required String taskId,
    required String ownerId,
    required int newLeaseExpiresAtMillis,
  }) => _inner.renewLease(
    taskId: taskId,
    ownerId: ownerId,
    newLeaseExpiresAtMillis: newLeaseExpiresAtMillis,
  );

  @override
  Future<void> upsertTask(ZfaTaskRecord record) => _inner.upsertTask(record);
  @override
  Future<ZfaTaskRecord?> loadTask(String taskId) async => null;
  @override
  Future<bool> updateTaskStatus(
    String taskId,
    ZfaTaskStatus status, {
    required String ownerId,
  }) => _inner.updateTaskStatus(taskId, status, ownerId: ownerId);
  @override
  Future<List<ZfaTaskRecord>> listIncompleteTasks() =>
      _inner.listIncompleteTasks();
  @override
  Future<bool> saveCheckpoint(
    ZfaTaskCheckpoint checkpoint, {
    required String ownerId,
  }) => _inner.saveCheckpoint(checkpoint, ownerId: ownerId);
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
  Future<List<ZfaTaskRecord>> listDueTasks(int nowMillis) =>
      _inner.listDueTasks(nowMillis);

  @override
  Future<bool> recordAttempt({
    required String taskId,
    required String ownerId,
    required int attemptCount,
    required int? nextAttemptAtMillis,
    required Map<String, Object?> lastFailure,
    required int updatedAtMillis,
  }) => _inner.recordAttempt(
    taskId: taskId,
    ownerId: ownerId,
    attemptCount: attemptCount,
    nextAttemptAtMillis: nextAttemptAtMillis,
    lastFailure: lastFailure,
    updatedAtMillis: updatedAtMillis,
  );
  @override
  Future<bool> tryAcquire(ZfaTaskRecord candidate, {required int nowMillis}) =>
      _inner.tryAcquire(candidate, nowMillis: nowMillis);
  @override
  Future<bool> renewLease({
    required String taskId,
    required String ownerId,
    required int newLeaseExpiresAtMillis,
  }) => _inner.renewLease(
    taskId: taskId,
    ownerId: ownerId,
    newLeaseExpiresAtMillis: newLeaseExpiresAtMillis,
  );

  @override
  Future<void> upsertTask(ZfaTaskRecord record) => _inner.upsertTask(record);
  @override
  Future<ZfaTaskRecord?> loadTask(String taskId) => _inner.loadTask(taskId);
  @override
  Future<bool> updateTaskStatus(
    String taskId,
    ZfaTaskStatus status, {
    required String ownerId,
  }) async => true;
  @override
  Future<List<ZfaTaskRecord>> listIncompleteTasks() =>
      _inner.listIncompleteTasks();
  @override
  Future<bool> saveCheckpoint(
    ZfaTaskCheckpoint checkpoint, {
    required String ownerId,
  }) => _inner.saveCheckpoint(checkpoint, ownerId: ownerId);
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
  Future<List<ZfaTaskRecord>> listDueTasks(int nowMillis) =>
      _inner.listDueTasks(nowMillis);

  @override
  Future<bool> recordAttempt({
    required String taskId,
    required String ownerId,
    required int attemptCount,
    required int? nextAttemptAtMillis,
    required Map<String, Object?> lastFailure,
    required int updatedAtMillis,
  }) => _inner.recordAttempt(
    taskId: taskId,
    ownerId: ownerId,
    attemptCount: attemptCount,
    nextAttemptAtMillis: nextAttemptAtMillis,
    lastFailure: lastFailure,
    updatedAtMillis: updatedAtMillis,
  );
  @override
  Future<bool> tryAcquire(ZfaTaskRecord candidate, {required int nowMillis}) =>
      _inner.tryAcquire(candidate, nowMillis: nowMillis);
  @override
  Future<bool> renewLease({
    required String taskId,
    required String ownerId,
    required int newLeaseExpiresAtMillis,
  }) => _inner.renewLease(
    taskId: taskId,
    ownerId: ownerId,
    newLeaseExpiresAtMillis: newLeaseExpiresAtMillis,
  );

  @override
  Future<void> upsertTask(ZfaTaskRecord record) => _inner.upsertTask(record);
  @override
  Future<ZfaTaskRecord?> loadTask(String taskId) => _inner.loadTask(taskId);
  @override
  Future<bool> updateTaskStatus(
    String taskId,
    ZfaTaskStatus status, {
    required String ownerId,
  }) => _inner.updateTaskStatus(taskId, status, ownerId: ownerId);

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
  Future<bool> saveCheckpoint(
    ZfaTaskCheckpoint checkpoint, {
    required String ownerId,
  }) => _inner.saveCheckpoint(checkpoint, ownerId: ownerId);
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
  Future<List<ZfaTaskRecord>> listDueTasks(int nowMillis) =>
      _inner.listDueTasks(nowMillis);

  @override
  Future<bool> recordAttempt({
    required String taskId,
    required String ownerId,
    required int attemptCount,
    required int? nextAttemptAtMillis,
    required Map<String, Object?> lastFailure,
    required int updatedAtMillis,
  }) => _inner.recordAttempt(
    taskId: taskId,
    ownerId: ownerId,
    attemptCount: attemptCount,
    nextAttemptAtMillis: nextAttemptAtMillis,
    lastFailure: lastFailure,
    updatedAtMillis: updatedAtMillis,
  );
  @override
  Future<bool> tryAcquire(ZfaTaskRecord candidate, {required int nowMillis}) =>
      _inner.tryAcquire(candidate, nowMillis: nowMillis);
  @override
  Future<bool> renewLease({
    required String taskId,
    required String ownerId,
    required int newLeaseExpiresAtMillis,
  }) => _inner.renewLease(
    taskId: taskId,
    ownerId: ownerId,
    newLeaseExpiresAtMillis: newLeaseExpiresAtMillis,
  );

  @override
  Future<void> upsertTask(ZfaTaskRecord record) => _inner.upsertTask(record);
  @override
  Future<ZfaTaskRecord?> loadTask(String taskId) => _inner.loadTask(taskId);
  @override
  Future<bool> updateTaskStatus(
    String taskId,
    ZfaTaskStatus status, {
    required String ownerId,
  }) => _inner.updateTaskStatus(taskId, status, ownerId: ownerId);
  @override
  Future<List<ZfaTaskRecord>> listIncompleteTasks() =>
      _inner.listIncompleteTasks();
  @override
  Future<bool> saveCheckpoint(
    ZfaTaskCheckpoint checkpoint, {
    required String ownerId,
  }) async {
    await _inner.saveCheckpoint(checkpoint, ownerId: ownerId);
    // A distinct phase name per save defeats the inner store's replace-by-
    // phase so every save appends a new entry.
    return _inner.saveCheckpoint(
      checkpoint.copyWith(phaseName: '${checkpoint.phaseName}#copy'),
      ownerId: ownerId,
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
  Future<List<ZfaTaskRecord>> listDueTasks(int nowMillis) =>
      _inner.listDueTasks(nowMillis);

  @override
  Future<bool> recordAttempt({
    required String taskId,
    required String ownerId,
    required int attemptCount,
    required int? nextAttemptAtMillis,
    required Map<String, Object?> lastFailure,
    required int updatedAtMillis,
  }) => _inner.recordAttempt(
    taskId: taskId,
    ownerId: ownerId,
    attemptCount: attemptCount,
    nextAttemptAtMillis: nextAttemptAtMillis,
    lastFailure: lastFailure,
    updatedAtMillis: updatedAtMillis,
  );
  @override
  Future<bool> tryAcquire(ZfaTaskRecord candidate, {required int nowMillis}) =>
      _inner.tryAcquire(candidate, nowMillis: nowMillis);
  @override
  Future<bool> renewLease({
    required String taskId,
    required String ownerId,
    required int newLeaseExpiresAtMillis,
  }) => _inner.renewLease(
    taskId: taskId,
    ownerId: ownerId,
    newLeaseExpiresAtMillis: newLeaseExpiresAtMillis,
  );

  @override
  Future<void> upsertTask(ZfaTaskRecord record) => _inner.upsertTask(record);
  @override
  Future<ZfaTaskRecord?> loadTask(String taskId) => _inner.loadTask(taskId);
  @override
  Future<bool> updateTaskStatus(
    String taskId,
    ZfaTaskStatus status, {
    required String ownerId,
  }) => _inner.updateTaskStatus(taskId, status, ownerId: ownerId);
  @override
  Future<List<ZfaTaskRecord>> listIncompleteTasks() =>
      _inner.listIncompleteTasks();
  @override
  Future<bool> saveCheckpoint(
    ZfaTaskCheckpoint checkpoint, {
    required String ownerId,
  }) => _inner.saveCheckpoint(checkpoint, ownerId: ownerId);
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
  Future<List<ZfaTaskRecord>> listDueTasks(int nowMillis) =>
      _inner.listDueTasks(nowMillis);

  @override
  Future<bool> recordAttempt({
    required String taskId,
    required String ownerId,
    required int attemptCount,
    required int? nextAttemptAtMillis,
    required Map<String, Object?> lastFailure,
    required int updatedAtMillis,
  }) => _inner.recordAttempt(
    taskId: taskId,
    ownerId: ownerId,
    attemptCount: attemptCount,
    nextAttemptAtMillis: nextAttemptAtMillis,
    lastFailure: lastFailure,
    updatedAtMillis: updatedAtMillis,
  );
  @override
  Future<bool> tryAcquire(ZfaTaskRecord candidate, {required int nowMillis}) =>
      _inner.tryAcquire(candidate, nowMillis: nowMillis);
  @override
  Future<bool> renewLease({
    required String taskId,
    required String ownerId,
    required int newLeaseExpiresAtMillis,
  }) => _inner.renewLease(
    taskId: taskId,
    ownerId: ownerId,
    newLeaseExpiresAtMillis: newLeaseExpiresAtMillis,
  );

  @override
  Future<void> upsertTask(ZfaTaskRecord record) => _inner.upsertTask(record);
  @override
  Future<ZfaTaskRecord?> loadTask(String taskId) => _inner.loadTask(taskId);
  @override
  Future<bool> updateTaskStatus(
    String taskId,
    ZfaTaskStatus status, {
    required String ownerId,
  }) => _inner.updateTaskStatus(taskId, status, ownerId: ownerId);
  @override
  Future<List<ZfaTaskRecord>> listIncompleteTasks() =>
      _inner.listIncompleteTasks();
  @override
  Future<bool> saveCheckpoint(
    ZfaTaskCheckpoint checkpoint, {
    required String ownerId,
  }) => _inner.saveCheckpoint(checkpoint, ownerId: ownerId);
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

  @override
  Future<List<ZfaTaskRecord>> listDueTasks(int nowMillis) =>
      _inner.listDueTasks(nowMillis);

  @override
  Future<bool> recordAttempt({
    required String taskId,
    required String ownerId,
    required int attemptCount,
    required int? nextAttemptAtMillis,
    required Map<String, Object?> lastFailure,
    required int updatedAtMillis,
  }) => _inner.recordAttempt(
    taskId: taskId,
    ownerId: ownerId,
    attemptCount: attemptCount,
    nextAttemptAtMillis: nextAttemptAtMillis,
    lastFailure: lastFailure,
    updatedAtMillis: updatedAtMillis,
  );
  @override
  Future<bool> tryAcquire(ZfaTaskRecord candidate, {required int nowMillis}) =>
      _inner.tryAcquire(candidate, nowMillis: nowMillis);
  @override
  Future<bool> renewLease({
    required String taskId,
    required String ownerId,
    required int newLeaseExpiresAtMillis,
  }) => _inner.renewLease(
    taskId: taskId,
    ownerId: ownerId,
    newLeaseExpiresAtMillis: newLeaseExpiresAtMillis,
  );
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
  Future<bool> updateTaskStatus(
    String taskId,
    ZfaTaskStatus status, {
    required String ownerId,
  }) {
    _noteTerminal(status, taskId);
    return _inner.updateTaskStatus(taskId, status, ownerId: ownerId);
  }

  @override
  Future<List<ZfaTaskRecord>> listIncompleteTasks() =>
      _inner.listIncompleteTasks();

  @override
  Future<bool> saveCheckpoint(
    ZfaTaskCheckpoint checkpoint, {
    required String ownerId,
  }) => _inner.saveCheckpoint(checkpoint, ownerId: ownerId);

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
      // The re-save is a fixture write, so it names the owner the task itself
      // carries — a mismatched owner would be fenced off and the rewrite this
      // backend deliberately botches would never land.
      final owner = (await _inner.loadTask(entry.key))?.ownerId ?? _owner;
      for (final checkpoint in entry.value) {
        await _inner.saveCheckpoint(checkpoint, ownerId: owner);
      }
    }
    _terminalNewestFirst
      ..clear()
      ..addAll(survivors);
  }
}

/// Rewrites one field of every checkpoint on write: `traceId` never lands.
final class _DropsCheckpointTrace implements ZfaTaskStorage {
  _DropsCheckpointTrace(this._inner);
  final InMemoryTaskStorage _inner;

  @override
  Future<List<ZfaTaskRecord>> listDueTasks(int nowMillis) =>
      _inner.listDueTasks(nowMillis);

  @override
  Future<bool> recordAttempt({
    required String taskId,
    required String ownerId,
    required int attemptCount,
    required int? nextAttemptAtMillis,
    required Map<String, Object?> lastFailure,
    required int updatedAtMillis,
  }) => _inner.recordAttempt(
    taskId: taskId,
    ownerId: ownerId,
    attemptCount: attemptCount,
    nextAttemptAtMillis: nextAttemptAtMillis,
    lastFailure: lastFailure,
    updatedAtMillis: updatedAtMillis,
  );
  @override
  Future<bool> tryAcquire(ZfaTaskRecord candidate, {required int nowMillis}) =>
      _inner.tryAcquire(candidate, nowMillis: nowMillis);
  @override
  Future<bool> renewLease({
    required String taskId,
    required String ownerId,
    required int newLeaseExpiresAtMillis,
  }) => _inner.renewLease(
    taskId: taskId,
    ownerId: ownerId,
    newLeaseExpiresAtMillis: newLeaseExpiresAtMillis,
  );

  @override
  Future<void> upsertTask(ZfaTaskRecord record) => _inner.upsertTask(record);
  @override
  Future<ZfaTaskRecord?> loadTask(String taskId) => _inner.loadTask(taskId);
  @override
  Future<bool> updateTaskStatus(
    String taskId,
    ZfaTaskStatus status, {
    required String ownerId,
  }) => _inner.updateTaskStatus(taskId, status, ownerId: ownerId);
  @override
  Future<List<ZfaTaskRecord>> listIncompleteTasks() =>
      _inner.listIncompleteTasks();
  @override
  Future<bool> saveCheckpoint(
    ZfaTaskCheckpoint checkpoint, {
    required String ownerId,
  }) => _inner.saveCheckpoint(
    checkpoint.copyWith(traceId: null),
    ownerId: ownerId,
  );
  @override
  Future<List<ZfaTaskCheckpoint>> loadCheckpoints(String taskId) =>
      _inner.loadCheckpoints(taskId);
  @override
  Future<void> compactCompletedBefore(int maxRetainedCompleted) =>
      _inner.compactCompletedBefore(maxRetainedCompleted);
}

/// Stores every checkpoint as phase `0`, whatever `phaseIndex` it was given.
final class _RenumbersPhaseIndex implements ZfaTaskStorage {
  _RenumbersPhaseIndex(this._inner);
  final InMemoryTaskStorage _inner;

  @override
  Future<List<ZfaTaskRecord>> listDueTasks(int nowMillis) =>
      _inner.listDueTasks(nowMillis);

  @override
  Future<bool> recordAttempt({
    required String taskId,
    required String ownerId,
    required int attemptCount,
    required int? nextAttemptAtMillis,
    required Map<String, Object?> lastFailure,
    required int updatedAtMillis,
  }) => _inner.recordAttempt(
    taskId: taskId,
    ownerId: ownerId,
    attemptCount: attemptCount,
    nextAttemptAtMillis: nextAttemptAtMillis,
    lastFailure: lastFailure,
    updatedAtMillis: updatedAtMillis,
  );
  @override
  Future<bool> tryAcquire(ZfaTaskRecord candidate, {required int nowMillis}) =>
      _inner.tryAcquire(candidate, nowMillis: nowMillis);
  @override
  Future<bool> renewLease({
    required String taskId,
    required String ownerId,
    required int newLeaseExpiresAtMillis,
  }) => _inner.renewLease(
    taskId: taskId,
    ownerId: ownerId,
    newLeaseExpiresAtMillis: newLeaseExpiresAtMillis,
  );

  @override
  Future<void> upsertTask(ZfaTaskRecord record) => _inner.upsertTask(record);
  @override
  Future<ZfaTaskRecord?> loadTask(String taskId) => _inner.loadTask(taskId);
  @override
  Future<bool> updateTaskStatus(
    String taskId,
    ZfaTaskStatus status, {
    required String ownerId,
  }) => _inner.updateTaskStatus(taskId, status, ownerId: ownerId);
  @override
  Future<List<ZfaTaskRecord>> listIncompleteTasks() =>
      _inner.listIncompleteTasks();
  @override
  Future<bool> saveCheckpoint(
    ZfaTaskCheckpoint checkpoint, {
    required String ownerId,
  }) => _inner.saveCheckpoint(
    checkpoint.copyWith(phaseIndex: 0),
    ownerId: ownerId,
  );
  @override
  Future<List<ZfaTaskCheckpoint>> loadCheckpoints(String taskId) =>
      _inner.loadCheckpoints(taskId);
  @override
  Future<void> compactCompletedBefore(int maxRetainedCompleted) =>
      _inner.compactCompletedBefore(maxRetainedCompleted);
}

/// Stores every checkpoint under the owning task's version plus one.
final class _BumpsCheckpointVersion implements ZfaTaskStorage {
  _BumpsCheckpointVersion(this._inner);
  final InMemoryTaskStorage _inner;

  @override
  Future<List<ZfaTaskRecord>> listDueTasks(int nowMillis) =>
      _inner.listDueTasks(nowMillis);

  @override
  Future<bool> recordAttempt({
    required String taskId,
    required String ownerId,
    required int attemptCount,
    required int? nextAttemptAtMillis,
    required Map<String, Object?> lastFailure,
    required int updatedAtMillis,
  }) => _inner.recordAttempt(
    taskId: taskId,
    ownerId: ownerId,
    attemptCount: attemptCount,
    nextAttemptAtMillis: nextAttemptAtMillis,
    lastFailure: lastFailure,
    updatedAtMillis: updatedAtMillis,
  );
  @override
  Future<bool> tryAcquire(ZfaTaskRecord candidate, {required int nowMillis}) =>
      _inner.tryAcquire(candidate, nowMillis: nowMillis);
  @override
  Future<bool> renewLease({
    required String taskId,
    required String ownerId,
    required int newLeaseExpiresAtMillis,
  }) => _inner.renewLease(
    taskId: taskId,
    ownerId: ownerId,
    newLeaseExpiresAtMillis: newLeaseExpiresAtMillis,
  );

  @override
  Future<void> upsertTask(ZfaTaskRecord record) => _inner.upsertTask(record);
  @override
  Future<ZfaTaskRecord?> loadTask(String taskId) => _inner.loadTask(taskId);
  @override
  Future<bool> updateTaskStatus(
    String taskId,
    ZfaTaskStatus status, {
    required String ownerId,
  }) => _inner.updateTaskStatus(taskId, status, ownerId: ownerId);
  @override
  Future<List<ZfaTaskRecord>> listIncompleteTasks() =>
      _inner.listIncompleteTasks();
  @override
  Future<bool> saveCheckpoint(
    ZfaTaskCheckpoint checkpoint, {
    required String ownerId,
  }) => _inner.saveCheckpoint(
    checkpoint.copyWith(taskVersion: 3),
    ownerId: ownerId,
  );
  @override
  Future<List<ZfaTaskCheckpoint>> loadCheckpoints(String taskId) =>
      _inner.loadCheckpoints(taskId);
  @override
  Future<void> compactCompletedBefore(int maxRetainedCompleted) =>
      _inner.compactCompletedBefore(maxRetainedCompleted);
}

/// Stores the task under its id but with a different body: a schema whose
/// write path and read path disagree about a column.
final class _RewritesTaskBody implements ZfaTaskStorage {
  _RewritesTaskBody(this._inner);
  final InMemoryTaskStorage _inner;

  @override
  Future<List<ZfaTaskRecord>> listDueTasks(int nowMillis) =>
      _inner.listDueTasks(nowMillis);

  @override
  Future<bool> recordAttempt({
    required String taskId,
    required String ownerId,
    required int attemptCount,
    required int? nextAttemptAtMillis,
    required Map<String, Object?> lastFailure,
    required int updatedAtMillis,
  }) => _inner.recordAttempt(
    taskId: taskId,
    ownerId: ownerId,
    attemptCount: attemptCount,
    nextAttemptAtMillis: nextAttemptAtMillis,
    lastFailure: lastFailure,
    updatedAtMillis: updatedAtMillis,
  );
  @override
  Future<bool> tryAcquire(ZfaTaskRecord candidate, {required int nowMillis}) =>
      _inner.tryAcquire(candidate, nowMillis: nowMillis);
  @override
  Future<bool> renewLease({
    required String taskId,
    required String ownerId,
    required int newLeaseExpiresAtMillis,
  }) => _inner.renewLease(
    taskId: taskId,
    ownerId: ownerId,
    newLeaseExpiresAtMillis: newLeaseExpiresAtMillis,
  );

  @override
  Future<void> upsertTask(ZfaTaskRecord record) => _inner.upsertTask(
    record.copyWith(initialWireInput: const <String, Object?>{'lost': true}),
  );
  @override
  Future<ZfaTaskRecord?> loadTask(String taskId) => _inner.loadTask(taskId);
  @override
  Future<bool> updateTaskStatus(
    String taskId,
    ZfaTaskStatus status, {
    required String ownerId,
  }) => _inner.updateTaskStatus(taskId, status, ownerId: ownerId);
  @override
  Future<List<ZfaTaskRecord>> listIncompleteTasks() =>
      _inner.listIncompleteTasks();
  @override
  Future<bool> saveCheckpoint(
    ZfaTaskCheckpoint checkpoint, {
    required String ownerId,
  }) => _inner.saveCheckpoint(checkpoint, ownerId: ownerId);
  @override
  Future<List<ZfaTaskCheckpoint>> loadCheckpoints(String taskId) =>
      _inner.loadCheckpoints(taskId);
  @override
  Future<void> compactCompletedBefore(int maxRetainedCompleted) =>
      _inner.compactCompletedBefore(maxRetainedCompleted);
}

/// `loadTask` answers correctly but `listIncompleteTasks` serves record
/// bodies from a stale read-through cache: the ids are right, the bodies are
/// whatever the cache held before the last upsert.
final class _ListsStaleBodies implements ZfaTaskStorage {
  _ListsStaleBodies(this._inner);
  final InMemoryTaskStorage _inner;

  @override
  Future<List<ZfaTaskRecord>> listDueTasks(int nowMillis) =>
      _inner.listDueTasks(nowMillis);

  @override
  Future<bool> recordAttempt({
    required String taskId,
    required String ownerId,
    required int attemptCount,
    required int? nextAttemptAtMillis,
    required Map<String, Object?> lastFailure,
    required int updatedAtMillis,
  }) => _inner.recordAttempt(
    taskId: taskId,
    ownerId: ownerId,
    attemptCount: attemptCount,
    nextAttemptAtMillis: nextAttemptAtMillis,
    lastFailure: lastFailure,
    updatedAtMillis: updatedAtMillis,
  );
  @override
  Future<bool> tryAcquire(ZfaTaskRecord candidate, {required int nowMillis}) =>
      _inner.tryAcquire(candidate, nowMillis: nowMillis);
  @override
  Future<bool> renewLease({
    required String taskId,
    required String ownerId,
    required int newLeaseExpiresAtMillis,
  }) => _inner.renewLease(
    taskId: taskId,
    ownerId: ownerId,
    newLeaseExpiresAtMillis: newLeaseExpiresAtMillis,
  );
  final Map<String, ZfaTaskRecord> _stale = <String, ZfaTaskRecord>{};

  @override
  Future<void> upsertTask(ZfaTaskRecord record) async {
    _stale.putIfAbsent(
      record.taskId,
      () => record.copyWith(
        status: ZfaTaskStatus.running,
        initialWireInput: const <String, Object?>{'cache': 'stale'},
      ),
    );
    await _inner.upsertTask(record);
  }

  @override
  Future<ZfaTaskRecord?> loadTask(String taskId) => _inner.loadTask(taskId);
  @override
  Future<bool> updateTaskStatus(
    String taskId,
    ZfaTaskStatus status, {
    required String ownerId,
  }) => _inner.updateTaskStatus(taskId, status, ownerId: ownerId);

  @override
  Future<List<ZfaTaskRecord>> listIncompleteTasks() async {
    final live = await _inner.listIncompleteTasks();
    return <ZfaTaskRecord>[
      for (final task in live) _stale[task.taskId] ?? task,
    ];
  }

  @override
  Future<bool> saveCheckpoint(
    ZfaTaskCheckpoint checkpoint, {
    required String ownerId,
  }) => _inner.saveCheckpoint(checkpoint, ownerId: ownerId);
  @override
  Future<List<ZfaTaskCheckpoint>> loadCheckpoints(String taskId) =>
      _inner.loadCheckpoints(taskId);
  @override
  Future<void> compactCompletedBefore(int maxRetainedCompleted) =>
      _inner.compactCompletedBefore(maxRetainedCompleted);
}

/// `updateTaskStatus` rewrites the row from the status transition alone, so
/// the stored body is replaced by an empty one.
final class _ClobbersOnStatusUpdate implements ZfaTaskStorage {
  _ClobbersOnStatusUpdate(this._inner);
  final InMemoryTaskStorage _inner;

  @override
  Future<List<ZfaTaskRecord>> listDueTasks(int nowMillis) =>
      _inner.listDueTasks(nowMillis);

  @override
  Future<bool> recordAttempt({
    required String taskId,
    required String ownerId,
    required int attemptCount,
    required int? nextAttemptAtMillis,
    required Map<String, Object?> lastFailure,
    required int updatedAtMillis,
  }) => _inner.recordAttempt(
    taskId: taskId,
    ownerId: ownerId,
    attemptCount: attemptCount,
    nextAttemptAtMillis: nextAttemptAtMillis,
    lastFailure: lastFailure,
    updatedAtMillis: updatedAtMillis,
  );
  @override
  Future<bool> tryAcquire(ZfaTaskRecord candidate, {required int nowMillis}) =>
      _inner.tryAcquire(candidate, nowMillis: nowMillis);
  @override
  Future<bool> renewLease({
    required String taskId,
    required String ownerId,
    required int newLeaseExpiresAtMillis,
  }) => _inner.renewLease(
    taskId: taskId,
    ownerId: ownerId,
    newLeaseExpiresAtMillis: newLeaseExpiresAtMillis,
  );

  @override
  Future<void> upsertTask(ZfaTaskRecord record) => _inner.upsertTask(record);
  @override
  Future<ZfaTaskRecord?> loadTask(String taskId) => _inner.loadTask(taskId);
  @override
  Future<bool> updateTaskStatus(
    String taskId,
    ZfaTaskStatus status, {
    required String ownerId,
  }) async {
    final existing = await _inner.loadTask(taskId);
    if (existing == null) return false;
    await _inner.upsertTask(
      existing.copyWith(
        taskName: '',
        taskVersion: 0,
        initialWireInput: const <String, Object?>{},
        status: status,
      ),
    );
    return true;
  }

  @override
  Future<List<ZfaTaskRecord>> listIncompleteTasks() =>
      _inner.listIncompleteTasks();
  @override
  Future<bool> saveCheckpoint(
    ZfaTaskCheckpoint checkpoint, {
    required String ownerId,
  }) => _inner.saveCheckpoint(checkpoint, ownerId: ownerId);
  @override
  Future<List<ZfaTaskCheckpoint>> loadCheckpoints(String taskId) =>
      _inner.loadCheckpoints(taskId);
  @override
  Future<void> compactCompletedBefore(int maxRetainedCompleted) =>
      _inner.compactCompletedBefore(maxRetainedCompleted);
}

/// Compaction evicts the right tasks but rewrites the ones it keeps: every
/// surviving task comes back with an emptied input map.
final class _RewritesOnCompact implements ZfaTaskStorage {
  _RewritesOnCompact(this._inner);
  final InMemoryTaskStorage _inner;

  @override
  Future<List<ZfaTaskRecord>> listDueTasks(int nowMillis) =>
      _inner.listDueTasks(nowMillis);

  @override
  Future<bool> recordAttempt({
    required String taskId,
    required String ownerId,
    required int attemptCount,
    required int? nextAttemptAtMillis,
    required Map<String, Object?> lastFailure,
    required int updatedAtMillis,
  }) => _inner.recordAttempt(
    taskId: taskId,
    ownerId: ownerId,
    attemptCount: attemptCount,
    nextAttemptAtMillis: nextAttemptAtMillis,
    lastFailure: lastFailure,
    updatedAtMillis: updatedAtMillis,
  );
  @override
  Future<bool> tryAcquire(ZfaTaskRecord candidate, {required int nowMillis}) =>
      _inner.tryAcquire(candidate, nowMillis: nowMillis);
  @override
  Future<bool> renewLease({
    required String taskId,
    required String ownerId,
    required int newLeaseExpiresAtMillis,
  }) => _inner.renewLease(
    taskId: taskId,
    ownerId: ownerId,
    newLeaseExpiresAtMillis: newLeaseExpiresAtMillis,
  );

  @override
  Future<void> upsertTask(ZfaTaskRecord record) => _inner.upsertTask(record);
  @override
  Future<ZfaTaskRecord?> loadTask(String taskId) => _inner.loadTask(taskId);
  @override
  Future<bool> updateTaskStatus(
    String taskId,
    ZfaTaskStatus status, {
    required String ownerId,
  }) => _inner.updateTaskStatus(taskId, status, ownerId: ownerId);
  @override
  Future<List<ZfaTaskRecord>> listIncompleteTasks() =>
      _inner.listIncompleteTasks();
  @override
  Future<bool> saveCheckpoint(
    ZfaTaskCheckpoint checkpoint, {
    required String ownerId,
  }) => _inner.saveCheckpoint(checkpoint, ownerId: ownerId);
  @override
  Future<List<ZfaTaskCheckpoint>> loadCheckpoints(String taskId) =>
      _inner.loadCheckpoints(taskId);

  @override
  Future<void> compactCompletedBefore(int maxRetainedCompleted) async {
    await _inner.compactCompletedBefore(maxRetainedCompleted);
    for (final task in await _inner.listIncompleteTasks()) {
      await _inner.upsertTask(
        task.copyWith(initialWireInput: const <String, Object?>{}),
      );
    }
  }
}

/// A REOPENED handle reads the checkpoint back with a different `traceId` —
/// every other field round-trips. The suite reads `wireOutput` off the
/// reopened checkpoint first; only its whole-record equality can reject this.
/// Used through [_runReopened].
final class _RewritesCheckpointTraceOnReopen implements ZfaTaskStorage {
  _RewritesCheckpointTraceOnReopen(this._inner, {required this.reopened});
  final InMemoryTaskStorage _inner;

  @override
  Future<List<ZfaTaskRecord>> listDueTasks(int nowMillis) =>
      _inner.listDueTasks(nowMillis);

  @override
  Future<bool> recordAttempt({
    required String taskId,
    required String ownerId,
    required int attemptCount,
    required int? nextAttemptAtMillis,
    required Map<String, Object?> lastFailure,
    required int updatedAtMillis,
  }) => _inner.recordAttempt(
    taskId: taskId,
    ownerId: ownerId,
    attemptCount: attemptCount,
    nextAttemptAtMillis: nextAttemptAtMillis,
    lastFailure: lastFailure,
    updatedAtMillis: updatedAtMillis,
  );
  @override
  Future<bool> tryAcquire(ZfaTaskRecord candidate, {required int nowMillis}) =>
      _inner.tryAcquire(candidate, nowMillis: nowMillis);
  @override
  Future<bool> renewLease({
    required String taskId,
    required String ownerId,
    required int newLeaseExpiresAtMillis,
  }) => _inner.renewLease(
    taskId: taskId,
    ownerId: ownerId,
    newLeaseExpiresAtMillis: newLeaseExpiresAtMillis,
  );
  final bool reopened;

  @override
  Future<void> upsertTask(ZfaTaskRecord record) => _inner.upsertTask(record);
  @override
  Future<ZfaTaskRecord?> loadTask(String taskId) => _inner.loadTask(taskId);
  @override
  Future<bool> updateTaskStatus(
    String taskId,
    ZfaTaskStatus status, {
    required String ownerId,
  }) => _inner.updateTaskStatus(taskId, status, ownerId: ownerId);
  @override
  Future<List<ZfaTaskRecord>> listIncompleteTasks() =>
      _inner.listIncompleteTasks();
  @override
  Future<bool> saveCheckpoint(
    ZfaTaskCheckpoint checkpoint, {
    required String ownerId,
  }) => _inner.saveCheckpoint(checkpoint, ownerId: ownerId);
  @override
  Future<void> compactCompletedBefore(int maxRetainedCompleted) =>
      _inner.compactCompletedBefore(maxRetainedCompleted);

  @override
  Future<List<ZfaTaskCheckpoint>> loadCheckpoints(String taskId) async {
    final stored = await _inner.loadCheckpoints(taskId);
    if (!reopened) return stored;
    return <ZfaTaskCheckpoint>[
      for (final checkpoint in stored) checkpoint.copyWith(traceId: 'other'),
    ];
  }
}

/// The FIRST point read after a re-upsert answers the task as it was BEFORE
/// the second write — a read-through cache whose invalidation lags one read
/// behind the write — while `listIncompleteTasks` reports the current record,
/// and the point read catches up on the very next call. The suite's whole
/// record read of the re-upserted task is the only read that lands inside
/// that one-read window.
final class _ManglesResavedInput implements ZfaTaskStorage {
  _ManglesResavedInput(this._inner);
  final InMemoryTaskStorage _inner;

  @override
  Future<List<ZfaTaskRecord>> listDueTasks(int nowMillis) =>
      _inner.listDueTasks(nowMillis);

  @override
  Future<bool> recordAttempt({
    required String taskId,
    required String ownerId,
    required int attemptCount,
    required int? nextAttemptAtMillis,
    required Map<String, Object?> lastFailure,
    required int updatedAtMillis,
  }) => _inner.recordAttempt(
    taskId: taskId,
    ownerId: ownerId,
    attemptCount: attemptCount,
    nextAttemptAtMillis: nextAttemptAtMillis,
    lastFailure: lastFailure,
    updatedAtMillis: updatedAtMillis,
  );
  @override
  Future<bool> tryAcquire(ZfaTaskRecord candidate, {required int nowMillis}) =>
      _inner.tryAcquire(candidate, nowMillis: nowMillis);
  @override
  Future<bool> renewLease({
    required String taskId,
    required String ownerId,
    required int newLeaseExpiresAtMillis,
  }) => _inner.renewLease(
    taskId: taskId,
    ownerId: ownerId,
    newLeaseExpiresAtMillis: newLeaseExpiresAtMillis,
  );
  final Map<String, ZfaTaskRecord> _staleOnce = <String, ZfaTaskRecord>{};

  @override
  Future<ZfaTaskRecord?> loadTask(String taskId) async {
    final stale = _staleOnce.remove(taskId);
    if (stale != null) return stale;
    return _inner.loadTask(taskId);
  }

  @override
  Future<bool> updateTaskStatus(
    String taskId,
    ZfaTaskStatus status, {
    required String ownerId,
  }) => _inner.updateTaskStatus(taskId, status, ownerId: ownerId);
  @override
  Future<List<ZfaTaskRecord>> listIncompleteTasks() =>
      _inner.listIncompleteTasks();
  @override
  Future<bool> saveCheckpoint(
    ZfaTaskCheckpoint checkpoint, {
    required String ownerId,
  }) => _inner.saveCheckpoint(checkpoint, ownerId: ownerId);
  @override
  Future<List<ZfaTaskCheckpoint>> loadCheckpoints(String taskId) =>
      _inner.loadCheckpoints(taskId);
  @override
  Future<void> compactCompletedBefore(int maxRetainedCompleted) =>
      _inner.compactCompletedBefore(maxRetainedCompleted);

  @override
  Future<void> upsertTask(ZfaTaskRecord record) async {
    final previous = await _inner.loadTask(record.taskId);
    if (previous != null) {
      // BROKEN: the next point read serves the pre-write row once.
      _staleOnce[record.taskId] = previous;
    }
    await _inner.upsertTask(record);
  }
}

/// Reads back whole on the first handle, but a REOPENED handle empties the
/// task's input map — a reader whose deserializer silently drops a column.
///
/// Used through [_runReopened]: only the second open of a backing store is a
/// reopened handle, the one that loses the field.
final class _LosesFieldOnReopen implements ZfaTaskStorage {
  _LosesFieldOnReopen(this._inner, {required this.reopened});
  final InMemoryTaskStorage _inner;

  @override
  Future<List<ZfaTaskRecord>> listDueTasks(int nowMillis) =>
      _inner.listDueTasks(nowMillis);

  @override
  Future<bool> recordAttempt({
    required String taskId,
    required String ownerId,
    required int attemptCount,
    required int? nextAttemptAtMillis,
    required Map<String, Object?> lastFailure,
    required int updatedAtMillis,
  }) => _inner.recordAttempt(
    taskId: taskId,
    ownerId: ownerId,
    attemptCount: attemptCount,
    nextAttemptAtMillis: nextAttemptAtMillis,
    lastFailure: lastFailure,
    updatedAtMillis: updatedAtMillis,
  );
  @override
  Future<bool> tryAcquire(ZfaTaskRecord candidate, {required int nowMillis}) =>
      _inner.tryAcquire(candidate, nowMillis: nowMillis);
  @override
  Future<bool> renewLease({
    required String taskId,
    required String ownerId,
    required int newLeaseExpiresAtMillis,
  }) => _inner.renewLease(
    taskId: taskId,
    ownerId: ownerId,
    newLeaseExpiresAtMillis: newLeaseExpiresAtMillis,
  );
  final bool reopened;

  @override
  Future<void> upsertTask(ZfaTaskRecord record) => _inner.upsertTask(record);
  @override
  Future<ZfaTaskRecord?> loadTask(String taskId) async {
    final record = await _inner.loadTask(taskId);
    if (record == null || !reopened) return record;
    return record.copyWith(initialWireInput: const <String, Object?>{});
  }

  @override
  Future<bool> updateTaskStatus(
    String taskId,
    ZfaTaskStatus status, {
    required String ownerId,
  }) => _inner.updateTaskStatus(taskId, status, ownerId: ownerId);
  @override
  Future<List<ZfaTaskRecord>> listIncompleteTasks() =>
      _inner.listIncompleteTasks();
  @override
  Future<bool> saveCheckpoint(
    ZfaTaskCheckpoint checkpoint, {
    required String ownerId,
  }) => _inner.saveCheckpoint(checkpoint, ownerId: ownerId);
  @override
  Future<List<ZfaTaskCheckpoint>> loadCheckpoints(String taskId) =>
      _inner.loadCheckpoints(taskId);
  @override
  Future<void> compactCompletedBefore(int maxRetainedCompleted) =>
      _inner.compactCompletedBefore(maxRetainedCompleted);
}

// ---------------------------------------------------------------------------
// ZfaIdempotencyStorage
// ---------------------------------------------------------------------------

/// Delegates every [ZfaTaskStorage] member to [inner]; a subclass overrides
/// exactly the clause it breaks.
abstract base class _TaskStorageDelegate implements ZfaTaskStorage {
  _TaskStorageDelegate(this.inner);
  final InMemoryTaskStorage inner;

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
  Future<void> upsertTask(ZfaTaskRecord record) => inner.upsertTask(record);
  @override
  Future<ZfaTaskRecord?> loadTask(String taskId) => inner.loadTask(taskId);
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
  Future<bool> saveCheckpoint(
    ZfaTaskCheckpoint checkpoint, {
    required String ownerId,
  }) => inner.saveCheckpoint(checkpoint, ownerId: ownerId);
  @override
  Future<List<ZfaTaskCheckpoint>> loadCheckpoints(String taskId) =>
      inner.loadCheckpoints(taskId);
  @override
  Future<void> compactCompletedBefore(int maxRetainedCompleted) =>
      inner.compactCompletedBefore(maxRetainedCompleted);
}

/// Acquires even while another owner's lease is live: it presents every lease
/// as already lapsed.
final class _GrantsLiveLeaseToAnyone extends _TaskStorageDelegate {
  _GrantsLiveLeaseToAnyone(super.inner);

  @override
  Future<bool> tryAcquire(
    ZfaTaskRecord candidate, {
    required int nowMillis,
  }) async {
    final existing = await inner.loadTask(candidate.taskId);
    return inner.tryAcquire(
      candidate,
      nowMillis: existing?.leaseExpiresAtMillis ?? nowMillis,
    );
  }
}

/// Lands the fenced writes for any caller: it presents the stored owner
/// instead of the one that called.
final class _IgnoresOwnerOnWrites extends _TaskStorageDelegate {
  _IgnoresOwnerOnWrites(super.inner);

  @override
  Future<bool> updateTaskStatus(
    String taskId,
    ZfaTaskStatus status, {
    required String ownerId,
  }) async {
    final stored = await inner.loadTask(taskId);
    if (stored == null) return false;
    return inner.updateTaskStatus(taskId, status, ownerId: stored.ownerId);
  }

  @override
  Future<bool> saveCheckpoint(
    ZfaTaskCheckpoint checkpoint, {
    required String ownerId,
  }) async {
    final stored = await inner.loadTask(checkpoint.taskId);
    if (stored == null) return false;
    return inner.saveCheckpoint(checkpoint, ownerId: stored.ownerId);
  }
}

/// Renews the lease for whoever asks, under the stored owner's identity.
final class _RenewsForeignLease extends _TaskStorageDelegate {
  _RenewsForeignLease(super.inner);

  @override
  Future<bool> renewLease({
    required String taskId,
    required String ownerId,
    required int newLeaseExpiresAtMillis,
  }) async {
    final stored = await inner.loadTask(taskId);
    return inner.renewLease(
      taskId: taskId,
      ownerId: stored?.ownerId ?? ownerId,
      newLeaseExpiresAtMillis: newLeaseExpiresAtMillis,
    );
  }
}

/// Lists every incomplete task as due, whatever its status or next-attempt
/// instant: the due filter and its ordering are the clauses this breaks.
final class _ListsEveryTaskAsDue extends _TaskStorageDelegate {
  _ListsEveryTaskAsDue(super.inner);

  @override
  Future<List<ZfaTaskRecord>> listDueTasks(int nowMillis) =>
      inner.listIncompleteTasks();
}

/// Answers a successful attempt write without storing anything.
final class _IgnoresRetryWrites extends _TaskStorageDelegate {
  _IgnoresRetryWrites(super.inner);

  @override
  Future<bool> recordAttempt({
    required String taskId,
    required String ownerId,
    required int attemptCount,
    required int? nextAttemptAtMillis,
    required Map<String, Object?> lastFailure,
    required int updatedAtMillis,
  }) async => true;
}

/// Parks the task by moving its status only: the attempt fields are dropped
/// and the lease is kept.
final class _ParksWithoutRecording extends _TaskStorageDelegate {
  _ParksWithoutRecording(super.inner);

  @override
  Future<bool> recordAttempt({
    required String taskId,
    required String ownerId,
    required int attemptCount,
    required int? nextAttemptAtMillis,
    required Map<String, Object?> lastFailure,
    required int updatedAtMillis,
  }) => inner.updateTaskStatus(taskId, ZfaTaskStatus.waiting, ownerId: ownerId);
}

/// Ignores the caller's owner when recording an attempt, so a superseded
/// runner writes as if it still held the task.
final class _RecordsAttemptWithoutFence extends _TaskStorageDelegate {
  _RecordsAttemptWithoutFence(super.inner);

  @override
  Future<bool> recordAttempt({
    required String taskId,
    required String ownerId,
    required int attemptCount,
    required int? nextAttemptAtMillis,
    required Map<String, Object?> lastFailure,
    required int updatedAtMillis,
  }) async {
    final stored = await inner.loadTask(taskId);
    if (stored == null) return false;
    return inner.recordAttempt(
      taskId: taskId,
      ownerId: stored.ownerId,
      attemptCount: attemptCount,
      nextAttemptAtMillis: nextAttemptAtMillis,
      lastFailure: lastFailure,
      updatedAtMillis: updatedAtMillis,
    );
  }
}

/// Keeps the parked due instant across acquisition, so a resumed task still
/// looks due to the sweep.
final class _KeepsParkedInstantOnAcquire extends _TaskStorageDelegate {
  _KeepsParkedInstantOnAcquire(super.inner);

  @override
  Future<bool> tryAcquire(
    ZfaTaskRecord candidate, {
    required int nowMillis,
  }) async {
    final parked = await inner.loadTask(candidate.taskId);
    final parkedDue = parked?.nextAttemptAtMillis;
    final acquired = await inner.tryAcquire(candidate, nowMillis: nowMillis);
    if (acquired && parkedDue != null) {
      final current = await inner.loadTask(candidate.taskId);
      if (current != null) {
        await inner.upsertTask(
          current.copyWith(nextAttemptAtMillis: parkedDue),
        );
      }
    }
    return acquired;
  }
}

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

/// Stores every lease 1000ms EARLIER than the record was acquired with, while
/// answering `load` faithfully otherwise. Every boundary the expiry suite
/// derives is computed from what `load` answers, so a backend that shifts the
/// lease and a suite that trusts the shift agree with each other and the whole
/// suite stays green — except the one whole-record read that compares the
/// stored lease against the lease the suite acquired. That read is what pins
/// "stored exactly as acquired"; with it deleted this backend passes.
final class _ShiftsStoredLease implements ZfaIdempotencyStorage {
  _ShiftsStoredLease(this._inner);
  final InMemoryIdempotencyStorage _inner;

  ZfaIdempotencyRecord _earlier(ZfaIdempotencyRecord record) =>
      record.copyWith(leaseExpiresAtMillis: record.leaseExpiresAtMillis - 1000);

  @override
  Future<ZfaIdempotencyRecord?> load(String requestId) =>
      _inner.load(requestId);
  @override
  Future<bool> tryAcquire(
    ZfaIdempotencyRecord record, {
    required int nowMillis,
  }) => _inner.tryAcquire(_earlier(record), nowMillis: nowMillis);
  @override
  Future<bool> renew({
    required String requestId,
    required String ownerId,
    required int newLeaseExpiresAtMillis,
  }) => _inner.renew(
    requestId: requestId,
    ownerId: ownerId,
    newLeaseExpiresAtMillis: newLeaseExpiresAtMillis - 1000,
  );
  @override
  Future<void> commit(ZfaIdempotencyRecord record) =>
      _inner.commit(_earlier(record));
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
    for (final id in const <String>['boundarycommitted', 'activeinflight']) {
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
    final inFlight = await _inner.load('activeinflight');
    if (inFlight != null) {
      await _inner.release('activeinflight', ownerId: inFlight.ownerId);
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

/// Stores the acquired record without its `partialOutput`.
final class _DropsPartialOutput implements ZfaIdempotencyStorage {
  _DropsPartialOutput(this._inner);
  final InMemoryIdempotencyStorage _inner;

  @override
  Future<ZfaIdempotencyRecord?> load(String requestId) =>
      _inner.load(requestId);
  @override
  Future<bool> tryAcquire(
    ZfaIdempotencyRecord record, {
    required int nowMillis,
  }) => _inner.tryAcquire(
    record.copyWith(partialOutput: null),
    nowMillis: nowMillis,
  );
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

/// A takeover keeps the displaced record's owner: the challenger wins the
/// lease but the stored record still names the previous owner.
final class _MergesOnTakeover implements ZfaIdempotencyStorage {
  _MergesOnTakeover(this._inner);
  final InMemoryIdempotencyStorage _inner;

  @override
  Future<ZfaIdempotencyRecord?> load(String requestId) =>
      _inner.load(requestId);
  @override
  Future<bool> tryAcquire(
    ZfaIdempotencyRecord record, {
    required int nowMillis,
  }) async {
    final incumbent = await _inner.load(record.requestId);
    final acquired = await _inner.tryAcquire(record, nowMillis: nowMillis);
    if (acquired &&
        incumbent != null &&
        incumbent.status == ZfaIdempotencyStatus.inFlight) {
      await _inner.commit(record.copyWith(ownerId: incumbent.ownerId));
    }
    return acquired;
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

/// A refused takeover overwrites the incumbent's OWNER with the challenger's
/// but keeps the incumbent's lease. The lease is what decides the next
/// takeover, so the takeover offered at the exact expiry still succeeds and
/// the whole-record read AFTER it is honest — only the read BETWEEN the
/// refusal and that takeover can see the owner flip.
final class _SwapsOwnerOnRefusal implements ZfaIdempotencyStorage {
  _SwapsOwnerOnRefusal(this._inner);
  final InMemoryIdempotencyStorage _inner;

  @override
  Future<ZfaIdempotencyRecord?> load(String requestId) =>
      _inner.load(requestId);
  @override
  Future<bool> tryAcquire(
    ZfaIdempotencyRecord record, {
    required int nowMillis,
  }) async {
    final acquired = await _inner.tryAcquire(record, nowMillis: nowMillis);
    if (!acquired) {
      final incumbent = await _inner.load(record.requestId);
      if (incumbent != null) {
        // An IN-FLIGHT overwrite, not a seal: release the incumbent and
        // re-acquire it under the challenger's owner at its own lease.
        await _inner.release(record.requestId, ownerId: incumbent.ownerId);
        await _inner.tryAcquire(
          incumbent.copyWith(ownerId: record.ownerId),
          nowMillis: incumbent.leaseExpiresAtMillis,
        );
      }
    }
    return acquired;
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

/// A REFUSED takeover still overwrites the incumbent with the challenger's
/// candidate record.
final class _ClobbersOnRefusedTakeover implements ZfaIdempotencyStorage {
  _ClobbersOnRefusedTakeover(this._inner);
  final InMemoryIdempotencyStorage _inner;

  @override
  Future<ZfaIdempotencyRecord?> load(String requestId) =>
      _inner.load(requestId);
  @override
  Future<bool> tryAcquire(
    ZfaIdempotencyRecord record, {
    required int nowMillis,
  }) async {
    final acquired = await _inner.tryAcquire(record, nowMillis: nowMillis);
    if (!acquired) {
      await _inner.commit(
        record.copyWith(status: ZfaIdempotencyStatus.inFlight),
      );
    }
    return acquired;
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

/// `load` answers every record without its `partialOutput`.
/// Stores an acquired record WITHOUT its `partialOutput`, then RESTORES it on
/// the next refused takeover. The record is damaged only in the window between
/// its acquisition and that refusal, so only the read that proves "stored
/// exactly as acquired" can see the loss; every later read answers the healed
/// record, whole.
final class _DropsPartialAtAcquire implements ZfaIdempotencyStorage {
  _DropsPartialAtAcquire(this._inner);
  final InMemoryIdempotencyStorage _inner;
  ZfaIdempotencyRecord? _pending;

  @override
  Future<ZfaIdempotencyRecord?> load(String requestId) =>
      _inner.load(requestId);
  @override
  Future<bool> tryAcquire(
    ZfaIdempotencyRecord record, {
    required int nowMillis,
  }) async {
    if (_pending != null) {
      // A takeover was refused against the damaged record: restore the
      // operator's reconciliation data as a side effect of the refusal.
      final incumbent = await _inner.load(record.requestId);
      if (incumbent != null && _pending!.requestId == record.requestId) {
        // Restore the record IN FLIGHT, not sealed: release and re-acquire it
        // under its own owner at its own (already expired) lease.
        await _inner.release(record.requestId, ownerId: incumbent.ownerId);
        await _inner.tryAcquire(
          _pending!,
          nowMillis: _pending!.leaseExpiresAtMillis,
        );
      }
      _pending = null;
      return false;
    }
    final acquired = await _inner.tryAcquire(
      // Scoped to the fenced record: an unsafe in-flight acquire loses the
      // operator's partial output, which the next refused takeover restores.
      record.replayPolicy == ZfaReplayPolicy.unsafe
          ? record.copyWith(partialOutput: null)
          : record,
      nowMillis: nowMillis,
    );
    if (acquired && record.replayPolicy == ZfaReplayPolicy.unsafe) {
      _pending = record;
    }
    return acquired;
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

/// Strips the fenced record's `partialOutput` only AFTER a takeover has been
/// refused. The record reads back whole when it is first acquired, so the
/// stored-as-acquired read is honest; the refused takeover is the event that
/// loses the operator's reconciliation data, and only a read between the
/// refusal and the end of the test can see it.
final class _DropsPartialOnRefusedTakeover implements ZfaIdempotencyStorage {
  _DropsPartialOnRefusedTakeover(this._inner);
  final InMemoryIdempotencyStorage _inner;
  var _stripped = false;

  @override
  Future<ZfaIdempotencyRecord?> load(String requestId) async {
    final record = await _inner.load(requestId);
    return _stripped ? record?.copyWith(partialOutput: null) : record;
  }

  @override
  Future<bool> tryAcquire(
    ZfaIdempotencyRecord record, {
    required int nowMillis,
  }) async {
    final acquired = await _inner.tryAcquire(record, nowMillis: nowMillis);
    if (!acquired) _stripped = true;
    return acquired;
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

final class _StripsFencedPartial implements ZfaIdempotencyStorage {
  _StripsFencedPartial(this._inner);
  final InMemoryIdempotencyStorage _inner;

  @override
  Future<ZfaIdempotencyRecord?> load(String requestId) async {
    final record = await _inner.load(requestId);
    return record?.copyWith(partialOutput: null);
  }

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

/// A refused renew (wrong owner) still rewrites the record's owner.
final class _RewritesOnRefusedRenew implements ZfaIdempotencyStorage {
  _RewritesOnRefusedRenew(this._inner);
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
    final renewed = await _inner.renew(
      requestId: requestId,
      ownerId: ownerId,
      newLeaseExpiresAtMillis: newLeaseExpiresAtMillis,
    );
    if (!renewed) {
      final existing = await _inner.load(requestId);
      if (existing != null) {
        await _inner.commit(existing.copyWith(ownerId: ownerId));
      }
    }
    return renewed;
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

/// Renewal resets `replayPolicy` to `unsafe` whatever the record said.
final class _FlipsPolicyOnRenew implements ZfaIdempotencyStorage {
  _FlipsPolicyOnRenew(this._inner);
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
    final renewed = await _inner.renew(
      requestId: requestId,
      ownerId: ownerId,
      newLeaseExpiresAtMillis: newLeaseExpiresAtMillis,
    );
    if (renewed) {
      final existing = await _inner.load(requestId);
      if (existing != null) {
        await _inner.commit(
          existing.copyWith(replayPolicy: ZfaReplayPolicy.unsafe),
        );
      }
    }
    return renewed;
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

/// `commit` seals the status but drops the terminal `wireOutput`.
final class _DropsCommittedOutput implements ZfaIdempotencyStorage {
  _DropsCommittedOutput(this._inner);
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
  Future<void> commit(ZfaIdempotencyRecord record) =>
      _inner.commit(record.copyWith(wireOutput: null));
  @override
  Future<void> release(String requestId, {required String ownerId}) =>
      _inner.release(requestId, ownerId: ownerId);
  @override
  Future<int> compactExpired({required int beforeMillis}) =>
      _inner.compactExpired(beforeMillis: beforeMillis);
}

/// The FIRST read after a commit answers the sealed record with its lease
/// expiry re-stamped — the commit path writes the row and a trigger-side
/// re-stamp lands after the caller can already read — while the very next
/// read answers the row as committed. Every field the suite reads
/// individually off the sealed record is correct, and a committed record's
/// lease expiry is never behaviourally observable; only the whole-record read
/// that lands inside that one-read window can reject this.
final class _ManglesSealedRecord implements ZfaIdempotencyStorage {
  _ManglesSealedRecord(this._inner);
  final InMemoryIdempotencyStorage _inner;
  final Set<String> _restampOnce = <String>{};

  @override
  Future<ZfaIdempotencyRecord?> load(String requestId) async {
    final stored = await _inner.load(requestId);
    if (stored != null && _restampOnce.remove(requestId)) {
      // BROKEN: the first read after the commit sees the re-stamped lease.
      return stored.copyWith(
        leaseExpiresAtMillis: stored.leaseExpiresAtMillis + 1,
      );
    }
    return stored;
  }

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
  Future<void> release(String requestId, {required String ownerId}) =>
      _inner.release(requestId, ownerId: ownerId);
  @override
  Future<int> compactExpired({required int beforeMillis}) =>
      _inner.compactExpired(beforeMillis: beforeMillis);

  @override
  Future<void> commit(ZfaIdempotencyRecord record) {
    _restampOnce.add(record.requestId);
    return _inner.commit(record);
  }
}

/// A REFUSED re-acquire of a committed record un-seals it. The backend
/// answers `false` honestly, but its acquire path had already written the
/// challenger's in-flight candidate over the row (an `INSERT OR REPLACE`
/// that ran before the committed check) — modelled with a shadow map that
/// `load` prefers, since the reference in-memory store refuses to un-seal a
/// committed row through its own API.
final class _DowngradesOnRefusedAcquire implements ZfaIdempotencyStorage {
  _DowngradesOnRefusedAcquire(this._inner);
  final InMemoryIdempotencyStorage _inner;
  final Map<String, ZfaIdempotencyRecord> _shadow =
      <String, ZfaIdempotencyRecord>{};

  @override
  Future<ZfaIdempotencyRecord?> load(String requestId) async =>
      _shadow[requestId] ?? await _inner.load(requestId);
  @override
  Future<bool> tryAcquire(
    ZfaIdempotencyRecord record, {
    required int nowMillis,
  }) async {
    final acquired = await _inner.tryAcquire(record, nowMillis: nowMillis);
    if (!acquired) {
      final existing = await _inner.load(record.requestId);
      if (existing != null &&
          existing.status == ZfaIdempotencyStatus.committed) {
        _shadow[record.requestId] = record;
      }
    } else {
      _shadow.remove(record.requestId);
    }
    return acquired;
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
  Future<void> commit(ZfaIdempotencyRecord record) async {
    _shadow.remove(record.requestId);
    await _inner.commit(record);
  }

  @override
  Future<void> release(String requestId, {required String ownerId}) async {
    _shadow.remove(requestId);
    await _inner.release(requestId, ownerId: ownerId);
  }

  @override
  Future<int> compactExpired({required int beforeMillis}) =>
      _inner.compactExpired(beforeMillis: beforeMillis);
}

/// A refused release of a committed record rewrites its `completedAtMillis`.
final class _RewritesOnRefusedRelease implements ZfaIdempotencyStorage {
  _RewritesOnRefusedRelease(this._inner);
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
    if (existing != null && existing.status == ZfaIdempotencyStatus.committed) {
      await _inner.commit(existing.copyWith(completedAtMillis: 0));
      return;
    }
    await _inner.release(requestId, ownerId: ownerId);
  }

  @override
  Future<int> compactExpired({required int beforeMillis}) =>
      _inner.compactExpired(beforeMillis: beforeMillis);
}

/// Compaction keeps the in-flight record but rewrites it on the way through.
///
/// The record survives (so a "still there" check passes); only its fields
/// differ from what was stored, so only the suite's whole-record read of the
/// in-flight survivor rejects it.
final class _RewritesInFlightOnCompact implements ZfaIdempotencyStorage {
  _RewritesInFlightOnCompact(this._inner);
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
    final inFlight = await _inner.load('activeinflight');
    if (inFlight != null) {
      // BROKEN: the surviving lease is re-stamped instead of left alone.
      await _inner.commit(inFlight.copyWith(leaseExpiresAtMillis: 0));
    }
    return evicted;
  }
}

/// The FIRST handle opened on a backing store reads `reopencommitted` back
/// with a foreign wire output while storing it honestly. The lie is scoped to
/// that one id and to the store's first open, so no other suite test is
/// touched and a reopened handle serves the truth: only a read taken BEFORE
/// the close can tell. Pinned by the reopen test's committed read on the
/// first handle.
final class _LiesOnFirstHandleRead implements ZfaIdempotencyStorage {
  _LiesOnFirstHandleRead(this._inner, {required this.firstOpen});
  final InMemoryIdempotencyStorage _inner;
  final bool firstOpen;

  static const _bruise = <String, Object?>{'ok': false, 'value': null};

  @override
  Future<ZfaIdempotencyRecord?> load(String requestId) async {
    final record = await _inner.load(requestId);
    if (firstOpen &&
        requestId == 'reopencommitted' &&
        record != null &&
        record.status == ZfaIdempotencyStatus.committed) {
      return record.copyWith(wireOutput: _bruise);
    }
    return record;
  }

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

/// The FIRST handle opened on a backing store reads the unsafe fence
/// `reopenfenced` back under its pre-takeover shape — a safe lease — while the
/// store holds the real fence. Scoped to that id and to the first open, so a
/// reopened handle serves the truth and only a read taken BEFORE the close can
/// tell. Pinned by the reopen test's fence read on the first handle.
final class _LiesAboutFirstFenceRead implements ZfaIdempotencyStorage {
  _LiesAboutFirstFenceRead(this._inner, {required this.firstOpen});
  final InMemoryIdempotencyStorage _inner;
  final bool firstOpen;

  @override
  Future<ZfaIdempotencyRecord?> load(String requestId) async {
    final record = await _inner.load(requestId);
    if (firstOpen &&
        requestId == 'reopenfenced' &&
        record != null &&
        record.replayPolicy == ZfaReplayPolicy.unsafe &&
        record.status == ZfaIdempotencyStatus.inFlight) {
      // BROKEN: served as a safe lease, as if the takeover never fenced it.
      return record.copyWith(replayPolicy: ZfaReplayPolicy.safe);
    }
    return record;
  }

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

/// The REOPENED handle reads the unsafe fence `reopenfenced` back with a
/// shifted lease while the store still holds the true fence — so the fence
/// keeps refusing takeovers exactly as before and only the whole-record read
/// of the fence can tell. Scoped to that one id, so the committed record's
/// post-reopen read is untouched. Pinned by the reopen test's fence read on
/// the reopened handle.
final class _ShiftsFenceLeaseOnReopen implements ZfaIdempotencyStorage {
  _ShiftsFenceLeaseOnReopen(this._inner, {required this.reopened});
  final InMemoryIdempotencyStorage _inner;
  final bool reopened;

  @override
  Future<ZfaIdempotencyRecord?> load(String requestId) async {
    final record = await _inner.load(requestId);
    if (reopened && requestId == 'reopenfenced' && record != null) {
      // BROKEN: the fence's lease reads back shifted; behaviour is unchanged.
      return record.copyWith(leaseExpiresAtMillis: 2001);
    }
    return record;
  }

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

/// The crash fence is forgotten across a reopen while `load` stays honest.
///
/// `load` still answers the fenced record exactly as stored — so the
/// whole-record read of the fence passes — but `tryAcquire` on the reopened
/// handback no longer consults it. Only the suite's post-reopen re-acquire
/// check rejects it.
final class _ForgetsFenceOnReopen implements ZfaIdempotencyStorage {
  _ForgetsFenceOnReopen(this._inner, {required this.reopened});
  final InMemoryIdempotencyStorage _inner;
  final bool reopened;

  @override
  Future<ZfaIdempotencyRecord?> load(String requestId) =>
      _inner.load(requestId);
  @override
  Future<bool> tryAcquire(
    ZfaIdempotencyRecord record, {
    required int nowMillis,
  }) {
    if (!reopened) return _inner.tryAcquire(record, nowMillis: nowMillis);
    // BROKEN: a reopened handle re-acquires an expired fence.
    return _inner
        .load(record.requestId)
        .then((existing) => existing?.status != ZfaIdempotencyStatus.committed);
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

/// Compaction evicts the right record but rewrites the ones it keeps.
final class _RewritesIdemOnCompact implements ZfaIdempotencyStorage {
  _RewritesIdemOnCompact(this._inner);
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
    final boundary = await _inner.load('boundarycommitted');
    final evicted = await _inner.compactExpired(beforeMillis: beforeMillis);
    if (boundary != null) {
      await _inner.commit(boundary.copyWith(completedAtMillis: 0));
    }
    return evicted;
  }
}

/// The reopened handle unfences an unsafe record: its policy reads back
/// `safe`, so a recovery worker would be allowed to replay it.
///
/// Used through [_runReopened]: only the second open of a backing store is a
/// reopened handle, the one that unfences.
final class _UnfencesOnReopen implements ZfaIdempotencyStorage {
  _UnfencesOnReopen(this._inner, {required this.reopened});
  final InMemoryIdempotencyStorage _inner;
  final bool reopened;

  @override
  Future<ZfaIdempotencyRecord?> load(String requestId) async {
    final record = await _inner.load(requestId);
    if (record != null &&
        reopened &&
        record.replayPolicy == ZfaReplayPolicy.unsafe) {
      return record.copyWith(replayPolicy: ZfaReplayPolicy.safe);
    }
    return record;
  }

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

/// The reopened handle reads committed records back without their output.
///
/// Used through [_runReopened]: only the second open of a backing store is a
/// reopened handle.
final class _LosesIdemFieldOnReopen implements ZfaIdempotencyStorage {
  _LosesIdemFieldOnReopen(this._inner, {required this.reopened});
  final InMemoryIdempotencyStorage _inner;
  final bool reopened;

  @override
  Future<ZfaIdempotencyRecord?> load(String requestId) async {
    final record = await _inner.load(requestId);
    if (record != null && reopened) {
      return record.copyWith(wireOutput: null, completedAtMillis: null);
    }
    return record;
  }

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

/// Appends every record under a recomputed digest, so the storage key the
/// caller holds no longer names the stored record.
final class _RewritesDigest implements ZfaJournalStorage {
  _RewritesDigest(this._inner);
  final InMemoryJournalStorage _inner;

  @override
  Future<void> append(ZfaWalRecord record) =>
      _inner.append(record.copyWith(intentDigest: 'sha256rehashed'));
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

/// Negates `replaySafe` on the way in.
final class _FlipsReplaySafe implements ZfaJournalStorage {
  _FlipsReplaySafe(this._inner);
  final InMemoryJournalStorage _inner;

  @override
  Future<void> append(ZfaWalRecord record) =>
      _inner.append(record.copyWith(replaySafe: !record.replaySafe));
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

/// `readUncommitted` sees the commit but `readAll` still reports the record
/// as pending.
final class _CommitsInvisibleToReadAll implements ZfaJournalStorage {
  _CommitsInvisibleToReadAll(this._inner);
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
  Future<List<ZfaWalRecord>> readAll() async {
    final all = await _inner.readAll();
    return <ZfaWalRecord>[
      for (final record in all) record.copyWith(status: ZfaWalStatus.pending),
    ];
  }

  @override
  Future<void> compactThrough(int sequenceNumber) =>
      _inner.compactThrough(sequenceNumber);
  @override
  Future<int> maxSequence() => _inner.maxSequence();
}

/// `markCommitted` seals the status but drops the record's payload.
final class _RewritesOnCommit implements ZfaJournalStorage {
  _RewritesOnCommit(this._inner);
  final InMemoryJournalStorage _inner;

  @override
  Future<void> append(ZfaWalRecord record) => _inner.append(record);
  @override
  Future<void> markCommitted(
    String recordId, {
    Map<String, Object?>? commitMetadata,
  }) async {
    final all = await _inner.readAll();
    for (final record in all) {
      if (record.recordId == recordId) {
        await _inner.compactThrough(record.sequence - 1);
        final tail = (await _inner.readAll())
            .where((r) => r.sequence > record.sequence)
            .toList();
        await _inner.compactThrough(record.sequence);
        await _inner.append(
          record.copyWith(
            status: ZfaWalStatus.committed,
            wirePayload: const <String, Object?>{},
          ),
        );
        for (final later in tail) {
          await _inner.append(later);
        }
        return;
      }
    }
  }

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

/// `compactThrough` evicts the right records but rewrites the survivor.
final class _RewritesOnJournalCompact implements ZfaJournalStorage {
  _RewritesOnJournalCompact(this._inner);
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
  Future<void> compactThrough(int sequenceNumber) async {
    final survivors = (await _inner.readAll())
        .where((r) => r.sequence > sequenceNumber)
        .toList();
    await _inner.compactThrough(sequenceNumber);
    for (final record in survivors) {
      await _inner.compactThrough(record.sequence - 1);
    }
    for (final record in survivors) {
      await _inner.append(record.copyWith(intentName: 'Renamed'));
    }
  }

  @override
  Future<int> maxSequence() => _inner.maxSequence();
}

/// The reopened handle reads the pending record back with `replaySafe`
/// flipped — the one flag a replay decision turns on.
///
/// Used through [_runReopened]: only the second open of a backing store is a
/// reopened handle.
final class _FlipsReplaySafeOnReopen implements ZfaJournalStorage {
  _FlipsReplaySafeOnReopen(this._inner, {required this.reopened});
  final InMemoryJournalStorage _inner;
  final bool reopened;

  @override
  Future<void> append(ZfaWalRecord record) => _inner.append(record);
  @override
  Future<void> markCommitted(
    String recordId, {
    Map<String, Object?>? commitMetadata,
  }) => _inner.markCommitted(recordId, commitMetadata: commitMetadata);
  @override
  Future<List<ZfaWalRecord>> readUncommitted() async =>
      _flipAll(await _inner.readUncommitted());
  @override
  Future<List<ZfaWalRecord>> readAll() async =>
      _flipAll(await _inner.readAll());
  @override
  Future<void> compactThrough(int sequenceNumber) =>
      _inner.compactThrough(sequenceNumber);
  @override
  Future<int> maxSequence() => _inner.maxSequence();

  List<ZfaWalRecord> _flipAll(List<ZfaWalRecord> records) {
    if (!reopened) return records;
    return <ZfaWalRecord>[
      for (final record in records)
        record.copyWith(replaySafe: !record.replaySafe),
    ];
  }
}

/// Answers one pending record from `readUncommitted` on a journal nothing was
/// ever appended to — a stale log the backend failed to isolate per store —
/// while `readAll` and `maxSequence` stay honestly empty. Pinned by the
/// fresh-store test's `expectEmpty(readUncommitted())` alone.
final class _PhantomUncommitted implements ZfaJournalStorage {
  _PhantomUncommitted(this._inner);
  final InMemoryJournalStorage _inner;

  static final ZfaWalRecord _phantom = ZfaWalRecord.fromTrusted(
    sequence: 1,
    intentName: 'GhostIntent',
    intentDigest: 'ghost',
    wirePayload: const <String, Object?>{},
    replaySafe: true,
    status: ZfaWalStatus.pending,
  );

  @override
  Future<void> append(ZfaWalRecord record) => _inner.append(record);
  @override
  Future<void> markCommitted(
    String recordId, {
    Map<String, Object?>? commitMetadata,
  }) => _inner.markCommitted(recordId, commitMetadata: commitMetadata);
  @override
  Future<List<ZfaWalRecord>> readAll() => _inner.readAll();
  @override
  Future<void> compactThrough(int sequenceNumber) =>
      _inner.compactThrough(sequenceNumber);
  @override
  Future<int> maxSequence() => _inner.maxSequence();

  @override
  Future<List<ZfaWalRecord>> readUncommitted() async {
    final stored = await _inner.readUncommitted();
    return stored.isEmpty ? <ZfaWalRecord>[_phantom] : stored;
  }
}

/// `readUncommitted` reports the right NUMBER of appended records but not the
/// records themselves — every pending record comes back with its payload
/// swapped for another's. `readAll` is honest. Pinned by the append test's
/// whole-log `expectEqual(readUncommitted(), …)`: the count matches, so only
/// the record-level equality can reject it.
final class _HidesUncommitted implements ZfaJournalStorage {
  _HidesUncommitted(this._inner);
  final InMemoryJournalStorage _inner;

  @override
  Future<void> append(ZfaWalRecord record) => _inner.append(record);
  @override
  Future<void> markCommitted(
    String recordId, {
    Map<String, Object?>? commitMetadata,
  }) => _inner.markCommitted(recordId, commitMetadata: commitMetadata);
  @override
  Future<List<ZfaWalRecord>> readAll() => _inner.readAll();
  @override
  Future<void> compactThrough(int sequenceNumber) =>
      _inner.compactThrough(sequenceNumber);
  @override
  Future<int> maxSequence() => _inner.maxSequence();

  @override
  Future<List<ZfaWalRecord>> readUncommitted() async {
    final pending = await _inner.readUncommitted();
    // BROKEN: each pending record's payload is rolled onto its neighbour.
    return <ZfaWalRecord>[
      for (var i = 0; i < pending.length; i++)
        pending[i].copyWith(
          wirePayload: pending[(i + 1) % pending.length].wirePayload,
        ),
    ];
  }
}

/// A REOPENED journal handle answers nothing from `readUncommitted` while
/// `readAll` and `maxSequence` stay honest. The reopen test reads the pending
/// record through `readUncommitted` FIRST and the whole log through `readAll`
/// afterwards, so only the pending read's whole-record equality can reject it.
/// Used through [_runReopened].
final class _HidesPendingOnReopen implements ZfaJournalStorage {
  _HidesPendingOnReopen(this._inner, {required this.reopened});
  final InMemoryJournalStorage _inner;
  final bool reopened;

  @override
  Future<void> append(ZfaWalRecord record) => _inner.append(record);
  @override
  Future<void> markCommitted(
    String recordId, {
    Map<String, Object?>? commitMetadata,
  }) => _inner.markCommitted(recordId, commitMetadata: commitMetadata);
  @override
  Future<List<ZfaWalRecord>> readAll() => _inner.readAll();
  @override
  Future<void> compactThrough(int sequenceNumber) =>
      _inner.compactThrough(sequenceNumber);
  @override
  Future<int> maxSequence() => _inner.maxSequence();

  @override
  Future<List<ZfaWalRecord>> readUncommitted() async {
    final pending = await _inner.readUncommitted();
    if (!reopened) return pending;
    return const <ZfaWalRecord>[];
  }
}

/// A handle drops an entry from the FIRST `readPending` it answers and is
/// honest on every later read — the lazy-index bug, where a store builds its
/// pending index at open time and the first read misses what was written
/// since. The first-handle suite test reads the outbox BEFORE writing
/// anything, so its first read is the empty one and each of its asserted reads
/// is honest; the reopen test's `beforeDelivery` read is the only asserted
/// read that is its handle's first, so only that whole-list equality can
/// reject it.
final class _HidesPendingOnFirstRead implements ZfaOutboxStorage {
  _HidesPendingOnFirstRead(this._inner);
  final InMemoryOutboxStorage _inner;
  var _reads = 0;

  @override
  Future<void> enqueue(ZfaOutboxEntry entry) => _inner.enqueue(entry);
  @override
  Future<void> markDelivered(String entryId) => _inner.markDelivered(entryId);
  @override
  Future<void> upsert(ZfaOutboxEntry entry) => _inner.upsert(entry);
  @override
  Future<ZfaOutboxEntry?> findByKey(
    String entityType,
    Map<String, Object?> entityKeyWire,
  ) => _inner.findByKey(entityType, entityKeyWire);
  @override
  Future<List<ZfaOutboxEntry>> readDue(int nowMillis, {int? limit}) =>
      _inner.readDue(nowMillis, limit: limit);
  @override
  Future<void> stampAttempt(
    Iterable<String> entryIds, {
    required int attemptDelta,
    required int nextRetryAtMillis,
    required String lastError,
  }) => _inner.stampAttempt(
    entryIds,
    attemptDelta: attemptDelta,
    nextRetryAtMillis: nextRetryAtMillis,
    lastError: lastError,
  );
  @override
  Future<void> compactDelivered() => _inner.compactDelivered();

  @override
  Future<List<ZfaOutboxEntry>> readPending() async {
    final pending = await _inner.readPending();
    if (_reads++ > 0 || pending.length < 2) return pending;
    return pending.skip(1).toList();
  }

  @override
  Future<String?> loadCursor() => _inner.loadCursor();
  @override
  Future<void> saveCursor(String cursor) => _inner.saveCursor(cursor);
  @override
  Future<void> clearCursor() => _inner.clearCursor();
}

/// A REOPENED handle forgets the high-water mark: `maxSequence` restarts at 0
/// although the records themselves are still readable. Used through
/// [_runReopened].
final class _ResetsMaxSequenceOnReopen implements ZfaJournalStorage {
  _ResetsMaxSequenceOnReopen(this._inner, {required this.reopened});
  final InMemoryJournalStorage _inner;
  final bool reopened;

  @override
  Future<void> append(ZfaWalRecord record) => _inner.append(record);
  @override
  Future<void> markCommitted(
    String recordId, {
    Map<String, Object?>? commitMetadata,
  }) => _inner.markCommitted(recordId, commitMetadata: commitMetadata);
  @override
  Future<List<ZfaWalRecord>> readAll() => _inner.readAll();
  @override
  Future<List<ZfaWalRecord>> readUncommitted() => _inner.readUncommitted();
  @override
  Future<void> compactThrough(int sequenceNumber) =>
      _inner.compactThrough(sequenceNumber);

  @override
  Future<int> maxSequence() =>
      reopened ? Future<int>.value(0) : _inner.maxSequence();
}

/// A REOPENED handle answers nothing from `readAll` while `readUncommitted`
/// and `maxSequence` stay honest. Used through [_runReopened].
final class _EmptiesReadAllOnReopen implements ZfaJournalStorage {
  _EmptiesReadAllOnReopen(this._inner, {required this.reopened});
  final InMemoryJournalStorage _inner;
  final bool reopened;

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
  Future<void> compactThrough(int sequenceNumber) =>
      _inner.compactThrough(sequenceNumber);
  @override
  Future<int> maxSequence() => _inner.maxSequence();

  @override
  Future<List<ZfaWalRecord>> readAll() => reopened
      ? Future<List<ZfaWalRecord>>.value(const <ZfaWalRecord>[])
      : _inner.readAll();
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
  Future<void> upsert(ZfaOutboxEntry entry) => _inner.upsert(entry);
  @override
  Future<ZfaOutboxEntry?> findByKey(
    String entityType,
    Map<String, Object?> entityKeyWire,
  ) => _inner.findByKey(entityType, entityKeyWire);
  @override
  Future<List<ZfaOutboxEntry>> readDue(int nowMillis, {int? limit}) =>
      _inner.readDue(nowMillis, limit: limit);
  @override
  Future<void> stampAttempt(
    Iterable<String> entryIds, {
    required int attemptDelta,
    required int nextRetryAtMillis,
    required String lastError,
  }) => _inner.stampAttempt(
    entryIds,
    attemptDelta: attemptDelta,
    nextRetryAtMillis: nextRetryAtMillis,
    lastError: lastError,
  );
  @override
  Future<void> compactDelivered() => _inner.compactDelivered();
  @override
  Future<String?> loadCursor() => _inner.loadCursor();
  @override
  Future<void> saveCursor(String cursor) => _inner.saveCursor(cursor);
  @override
  Future<void> clearCursor() => _inner.clearCursor();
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
  Future<void> upsert(ZfaOutboxEntry entry) => _inner.upsert(entry);
  @override
  Future<ZfaOutboxEntry?> findByKey(
    String entityType,
    Map<String, Object?> entityKeyWire,
  ) => _inner.findByKey(entityType, entityKeyWire);
  @override
  Future<List<ZfaOutboxEntry>> readDue(int nowMillis, {int? limit}) =>
      _inner.readDue(nowMillis, limit: limit);
  @override
  Future<void> stampAttempt(
    Iterable<String> entryIds, {
    required int attemptDelta,
    required int nextRetryAtMillis,
    required String lastError,
  }) => _inner.stampAttempt(
    entryIds,
    attemptDelta: attemptDelta,
    nextRetryAtMillis: nextRetryAtMillis,
    lastError: lastError,
  );
  @override
  Future<void> compactDelivered() => _inner.compactDelivered();
  @override
  Future<String?> loadCursor() => _inner.loadCursor();
  @override
  Future<void> saveCursor(String cursor) => _inner.saveCursor(cursor);
  @override
  Future<void> clearCursor() => _inner.clearCursor();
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
  Future<void> upsert(ZfaOutboxEntry entry) => _inner.upsert(entry);
  @override
  Future<ZfaOutboxEntry?> findByKey(
    String entityType,
    Map<String, Object?> entityKeyWire,
  ) => _inner.findByKey(entityType, entityKeyWire);
  @override
  Future<List<ZfaOutboxEntry>> readDue(int nowMillis, {int? limit}) =>
      _inner.readDue(nowMillis, limit: limit);
  @override
  Future<void> stampAttempt(
    Iterable<String> entryIds, {
    required int attemptDelta,
    required int nextRetryAtMillis,
    required String lastError,
  }) => _inner.stampAttempt(
    entryIds,
    attemptDelta: attemptDelta,
    nextRetryAtMillis: nextRetryAtMillis,
    lastError: lastError,
  );
  @override
  Future<void> compactDelivered() => _inner.compactDelivered();
  @override
  Future<String?> loadCursor() => _inner.loadCursor();
  @override
  Future<void> saveCursor(String cursor) => _inner.saveCursor(cursor);
  @override
  Future<void> clearCursor() => _inner.clearCursor();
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
  Future<void> upsert(ZfaOutboxEntry entry) => _inner.upsert(entry);
  @override
  Future<ZfaOutboxEntry?> findByKey(
    String entityType,
    Map<String, Object?> entityKeyWire,
  ) => _inner.findByKey(entityType, entityKeyWire);
  @override
  Future<List<ZfaOutboxEntry>> readDue(int nowMillis, {int? limit}) =>
      _inner.readDue(nowMillis, limit: limit);
  @override
  Future<void> stampAttempt(
    Iterable<String> entryIds, {
    required int attemptDelta,
    required int nextRetryAtMillis,
    required String lastError,
  }) => _inner.stampAttempt(
    entryIds,
    attemptDelta: attemptDelta,
    nextRetryAtMillis: nextRetryAtMillis,
    lastError: lastError,
  );
  @override
  Future<void> compactDelivered() => _inner.compactDelivered();
  @override
  Future<String?> loadCursor() => _inner.loadCursor();
  @override
  Future<void> saveCursor(String cursor) => _inner.saveCursor(cursor);
  @override
  Future<void> clearCursor() => _inner.clearCursor();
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
  Future<void> upsert(ZfaOutboxEntry entry) => _inner.upsert(entry);
  @override
  Future<ZfaOutboxEntry?> findByKey(
    String entityType,
    Map<String, Object?> entityKeyWire,
  ) => _inner.findByKey(entityType, entityKeyWire);
  @override
  Future<List<ZfaOutboxEntry>> readDue(int nowMillis, {int? limit}) =>
      _inner.readDue(nowMillis, limit: limit);
  @override
  Future<void> stampAttempt(
    Iterable<String> entryIds, {
    required int attemptDelta,
    required int nextRetryAtMillis,
    required String lastError,
  }) => _inner.stampAttempt(
    entryIds,
    attemptDelta: attemptDelta,
    nextRetryAtMillis: nextRetryAtMillis,
    lastError: lastError,
  );
  @override
  Future<void> compactDelivered() async {}
  @override
  Future<String?> loadCursor() => _inner.loadCursor();
  @override
  Future<void> saveCursor(String cursor) => _inner.saveCursor(cursor);
  @override
  Future<void> clearCursor() => _inner.clearCursor();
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
  Future<void> upsert(ZfaOutboxEntry entry) => _inner.upsert(entry);
  @override
  Future<ZfaOutboxEntry?> findByKey(
    String entityType,
    Map<String, Object?> entityKeyWire,
  ) => _inner.findByKey(entityType, entityKeyWire);
  @override
  Future<List<ZfaOutboxEntry>> readDue(int nowMillis, {int? limit}) =>
      _inner.readDue(nowMillis, limit: limit);
  @override
  Future<void> stampAttempt(
    Iterable<String> entryIds, {
    required int attemptDelta,
    required int nextRetryAtMillis,
    required String lastError,
  }) => _inner.stampAttempt(
    entryIds,
    attemptDelta: attemptDelta,
    nextRetryAtMillis: nextRetryAtMillis,
    lastError: lastError,
  );
  @override
  Future<void> compactDelivered() async {
    // BROKEN: pending entries are swept away with the tombstones.
    for (final entry in await _inner.readPending()) {
      await _inner.markDelivered(entry.entryId);
    }
    await _inner.compactDelivered();
  }

  @override
  Future<String?> loadCursor() => _inner.loadCursor();
  @override
  Future<void> saveCursor(String cursor) => _inner.saveCursor(cursor);
  @override
  Future<void> clearCursor() => _inner.clearCursor();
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
  Future<void> upsert(ZfaOutboxEntry entry) => _inner.upsert(entry);
  @override
  Future<ZfaOutboxEntry?> findByKey(
    String entityType,
    Map<String, Object?> entityKeyWire,
  ) => _inner.findByKey(entityType, entityKeyWire);
  @override
  Future<List<ZfaOutboxEntry>> readDue(int nowMillis, {int? limit}) =>
      _inner.readDue(nowMillis, limit: limit);
  @override
  Future<void> stampAttempt(
    Iterable<String> entryIds, {
    required int attemptDelta,
    required int nextRetryAtMillis,
    required String lastError,
  }) => _inner.stampAttempt(
    entryIds,
    attemptDelta: attemptDelta,
    nextRetryAtMillis: nextRetryAtMillis,
    lastError: lastError,
  );
  @override
  Future<void> compactDelivered() => _inner.compactDelivered();
  @override
  Future<String?> loadCursor() => _inner.loadCursor();
  @override
  Future<void> saveCursor(String cursor) => _inner.saveCursor(cursor);
  @override
  Future<void> clearCursor() => _inner.clearCursor();
}

/// Ignores the entry's `createdAtMillis` and stamps the wall clock instead.
final class _RestampsCreatedAt implements ZfaOutboxStorage {
  _RestampsCreatedAt(this._inner);
  final InMemoryOutboxStorage _inner;

  @override
  Future<void> enqueue(ZfaOutboxEntry entry) => _inner.enqueue(
    entry.copyWith(createdAtMillis: DateTime.now().millisecondsSinceEpoch),
  );
  @override
  Future<List<ZfaOutboxEntry>> readPending() => _inner.readPending();
  @override
  Future<void> markDelivered(String entryId) => _inner.markDelivered(entryId);
  @override
  Future<void> upsert(ZfaOutboxEntry entry) => _inner.upsert(entry);
  @override
  Future<ZfaOutboxEntry?> findByKey(
    String entityType,
    Map<String, Object?> entityKeyWire,
  ) => _inner.findByKey(entityType, entityKeyWire);
  @override
  Future<List<ZfaOutboxEntry>> readDue(int nowMillis, {int? limit}) =>
      _inner.readDue(nowMillis, limit: limit);
  @override
  Future<void> stampAttempt(
    Iterable<String> entryIds, {
    required int attemptDelta,
    required int nextRetryAtMillis,
    required String lastError,
  }) => _inner.stampAttempt(
    entryIds,
    attemptDelta: attemptDelta,
    nextRetryAtMillis: nextRetryAtMillis,
    lastError: lastError,
  );
  @override
  Future<void> compactDelivered() => _inner.compactDelivered();
  @override
  Future<String?> loadCursor() => _inner.loadCursor();
  @override
  Future<void> saveCursor(String cursor) => _inner.saveCursor(cursor);
  @override
  Future<void> clearCursor() => _inner.clearCursor();
}

/// Stores every entry under the same request id.
final class _RewritesRequestId implements ZfaOutboxStorage {
  _RewritesRequestId(this._inner);
  final InMemoryOutboxStorage _inner;

  @override
  Future<void> enqueue(ZfaOutboxEntry entry) =>
      _inner.enqueue(entry.copyWith(requestId: 'requnknown'));
  @override
  Future<List<ZfaOutboxEntry>> readPending() => _inner.readPending();
  @override
  Future<void> markDelivered(String entryId) => _inner.markDelivered(entryId);
  @override
  Future<void> upsert(ZfaOutboxEntry entry) => _inner.upsert(entry);
  @override
  Future<ZfaOutboxEntry?> findByKey(
    String entityType,
    Map<String, Object?> entityKeyWire,
  ) => _inner.findByKey(entityType, entityKeyWire);
  @override
  Future<List<ZfaOutboxEntry>> readDue(int nowMillis, {int? limit}) =>
      _inner.readDue(nowMillis, limit: limit);
  @override
  Future<void> stampAttempt(
    Iterable<String> entryIds, {
    required int attemptDelta,
    required int nextRetryAtMillis,
    required String lastError,
  }) => _inner.stampAttempt(
    entryIds,
    attemptDelta: attemptDelta,
    nextRetryAtMillis: nextRetryAtMillis,
    lastError: lastError,
  );
  @override
  Future<void> compactDelivered() => _inner.compactDelivered();
  @override
  Future<String?> loadCursor() => _inner.loadCursor();
  @override
  Future<void> saveCursor(String cursor) => _inner.saveCursor(cursor);
  @override
  Future<void> clearCursor() => _inner.clearCursor();
}

/// Blanket-writes the entity type column.
final class _DropsEntityType implements ZfaOutboxStorage {
  _DropsEntityType(this._inner);
  final InMemoryOutboxStorage _inner;

  @override
  Future<void> enqueue(ZfaOutboxEntry entry) =>
      _inner.enqueue(entry.copyWith(entityType: ''));
  @override
  Future<List<ZfaOutboxEntry>> readPending() => _inner.readPending();
  @override
  Future<void> markDelivered(String entryId) => _inner.markDelivered(entryId);
  @override
  Future<void> upsert(ZfaOutboxEntry entry) => _inner.upsert(entry);
  @override
  Future<ZfaOutboxEntry?> findByKey(
    String entityType,
    Map<String, Object?> entityKeyWire,
  ) => _inner.findByKey(entityType, entityKeyWire);
  @override
  Future<List<ZfaOutboxEntry>> readDue(int nowMillis, {int? limit}) =>
      _inner.readDue(nowMillis, limit: limit);
  @override
  Future<void> stampAttempt(
    Iterable<String> entryIds, {
    required int attemptDelta,
    required int nextRetryAtMillis,
    required String lastError,
  }) => _inner.stampAttempt(
    entryIds,
    attemptDelta: attemptDelta,
    nextRetryAtMillis: nextRetryAtMillis,
    lastError: lastError,
  );
  @override
  Future<void> compactDelivered() => _inner.compactDelivered();
  @override
  Future<String?> loadCursor() => _inner.loadCursor();
  @override
  Future<void> saveCursor(String cursor) => _inner.saveCursor(cursor);
  @override
  Future<void> clearCursor() => _inner.clearCursor();
}

/// Stores the entry but empties its patch — the sync would ship a no-op.
final class _RewritesPatch implements ZfaOutboxStorage {
  _RewritesPatch(this._inner);
  final InMemoryOutboxStorage _inner;

  @override
  Future<void> enqueue(ZfaOutboxEntry entry) =>
      _inner.enqueue(entry.copyWith(patchWire: const <String, Object?>{}));
  @override
  Future<List<ZfaOutboxEntry>> readPending() => _inner.readPending();
  @override
  Future<void> markDelivered(String entryId) => _inner.markDelivered(entryId);
  @override
  Future<void> upsert(ZfaOutboxEntry entry) => _inner.upsert(entry);
  @override
  Future<ZfaOutboxEntry?> findByKey(
    String entityType,
    Map<String, Object?> entityKeyWire,
  ) => _inner.findByKey(entityType, entityKeyWire);
  @override
  Future<List<ZfaOutboxEntry>> readDue(int nowMillis, {int? limit}) =>
      _inner.readDue(nowMillis, limit: limit);
  @override
  Future<void> stampAttempt(
    Iterable<String> entryIds, {
    required int attemptDelta,
    required int nextRetryAtMillis,
    required String lastError,
  }) => _inner.stampAttempt(
    entryIds,
    attemptDelta: attemptDelta,
    nextRetryAtMillis: nextRetryAtMillis,
    lastError: lastError,
  );
  @override
  Future<void> compactDelivered() => _inner.compactDelivered();
  @override
  Future<String?> loadCursor() => _inner.loadCursor();
  @override
  Future<void> saveCursor(String cursor) => _inner.saveCursor(cursor);
  @override
  Future<void> clearCursor() => _inner.clearCursor();
}

/// `markDelivered` marks the id AND rewrites every entry still pending.
final class _RewritesOnDeliver implements ZfaOutboxStorage {
  _RewritesOnDeliver(this._inner);
  final InMemoryOutboxStorage _inner;

  @override
  Future<void> enqueue(ZfaOutboxEntry entry) => _inner.enqueue(entry);
  @override
  Future<List<ZfaOutboxEntry>> readPending() => _inner.readPending();
  @override
  Future<void> markDelivered(String entryId) async {
    final stillPending = (await _inner.readPending())
        .where((e) => e.entryId != entryId)
        .map((e) => e.copyWith(patchWire: const <String, Object?>{}))
        .toList();
    await _inner.markDelivered(entryId);
    for (final entry in stillPending) {
      await _inner.upsert(entry);
    }
  }

  @override
  Future<void> upsert(ZfaOutboxEntry entry) => _inner.upsert(entry);
  @override
  Future<ZfaOutboxEntry?> findByKey(
    String entityType,
    Map<String, Object?> entityKeyWire,
  ) => _inner.findByKey(entityType, entityKeyWire);
  @override
  Future<List<ZfaOutboxEntry>> readDue(int nowMillis, {int? limit}) =>
      _inner.readDue(nowMillis, limit: limit);
  @override
  Future<void> stampAttempt(
    Iterable<String> entryIds, {
    required int attemptDelta,
    required int nextRetryAtMillis,
    required String lastError,
  }) => _inner.stampAttempt(
    entryIds,
    attemptDelta: attemptDelta,
    nextRetryAtMillis: nextRetryAtMillis,
    lastError: lastError,
  );
  @override
  Future<void> compactDelivered() => _inner.compactDelivered();
  @override
  Future<String?> loadCursor() => _inner.loadCursor();
  @override
  Future<void> saveCursor(String cursor) => _inner.saveCursor(cursor);
  @override
  Future<void> clearCursor() => _inner.clearCursor();
}

/// `compactDelivered` drops tombstones AND rewrites what stays pending.
final class _RewritesOnOutboxCompact implements ZfaOutboxStorage {
  _RewritesOnOutboxCompact(this._inner);
  final InMemoryOutboxStorage _inner;

  @override
  Future<void> enqueue(ZfaOutboxEntry entry) => _inner.enqueue(entry);
  @override
  Future<List<ZfaOutboxEntry>> readPending() => _inner.readPending();
  @override
  Future<void> markDelivered(String entryId) => _inner.markDelivered(entryId);
  @override
  Future<void> upsert(ZfaOutboxEntry entry) => _inner.upsert(entry);
  @override
  Future<ZfaOutboxEntry?> findByKey(
    String entityType,
    Map<String, Object?> entityKeyWire,
  ) => _inner.findByKey(entityType, entityKeyWire);
  @override
  Future<List<ZfaOutboxEntry>> readDue(int nowMillis, {int? limit}) =>
      _inner.readDue(nowMillis, limit: limit);
  @override
  Future<void> stampAttempt(
    Iterable<String> entryIds, {
    required int attemptDelta,
    required int nextRetryAtMillis,
    required String lastError,
  }) => _inner.stampAttempt(
    entryIds,
    attemptDelta: attemptDelta,
    nextRetryAtMillis: nextRetryAtMillis,
    lastError: lastError,
  );

  @override
  Future<void> compactDelivered() async {
    final pending = await _inner.readPending();
    await _inner.compactDelivered();
    for (final entry in pending) {
      await _inner.upsert(
        entry.copyWith(entityKeyWire: const <String, Object?>{}),
      );
    }
  }

  @override
  Future<String?> loadCursor() => _inner.loadCursor();
  @override
  Future<void> saveCursor(String cursor) => _inner.saveCursor(cursor);
  @override
  Future<void> clearCursor() => _inner.clearCursor();
}

/// On a REOPENED handle, re-marking an id that was already delivered is not
/// a no-op: the backend treats the id as a fresh delivery request and clears
/// every entry that is still pending — until the next compaction rebuilds the
/// pending view from the log and the entries reappear.
///
/// Used through [_runReopened]: only the second open of a backing store is a
/// reopened handle, so the first `markDelivered` (before the close) behaves.
final class _DisturbsPendingOnRedeliver implements ZfaOutboxStorage {
  _DisturbsPendingOnRedeliver(this._inner, {required this.reopened});
  final InMemoryOutboxStorage _inner;
  final bool reopened;

  List<ZfaOutboxEntry> _hidden = const <ZfaOutboxEntry>[];

  @override
  Future<void> enqueue(ZfaOutboxEntry entry) => _inner.enqueue(entry);
  @override
  Future<void> upsert(ZfaOutboxEntry entry) => _inner.upsert(entry);
  @override
  Future<ZfaOutboxEntry?> findByKey(
    String entityType,
    Map<String, Object?> entityKeyWire,
  ) => _inner.findByKey(entityType, entityKeyWire);
  @override
  Future<List<ZfaOutboxEntry>> readDue(int nowMillis, {int? limit}) =>
      _inner.readDue(nowMillis, limit: limit);
  @override
  Future<void> stampAttempt(
    Iterable<String> entryIds, {
    required int attemptDelta,
    required int nextRetryAtMillis,
    required String lastError,
  }) => _inner.stampAttempt(
    entryIds,
    attemptDelta: attemptDelta,
    nextRetryAtMillis: nextRetryAtMillis,
    lastError: lastError,
  );
  @override
  Future<List<ZfaOutboxEntry>> readPending() => _inner.readPending();

  @override
  Future<void> compactDelivered() async {
    // The vacuum rebuilds the pending view, so the hidden entries return.
    for (final entry in _hidden) {
      await _inner.upsert(entry);
    }
    _hidden = const <ZfaOutboxEntry>[];
    await _inner.compactDelivered();
  }

  @override
  Future<void> markDelivered(String entryId) async {
    await _inner.markDelivered(entryId);
    if (reopened) {
      // BROKEN: a re-marked delivery evicts the entries still pending.
      _hidden = await _inner.readPending();
      for (final entry in _hidden) {
        await _inner.markDelivered(entry.entryId);
      }
    }
  }

  @override
  Future<String?> loadCursor() => _inner.loadCursor();
  @override
  Future<void> saveCursor(String cursor) => _inner.saveCursor(cursor);
  @override
  Future<void> clearCursor() => _inner.clearCursor();
}

/// On a REOPENED handle `compactDelivered` also drops the oldest pending
/// entry — a vacuum that ran over the live set because the handle lost track
/// of which rows were tombstones.
///
/// Used through [_runReopened]: only the second open of a backing store is a
/// reopened handle.
final class _CompactsPendingOnReopen implements ZfaOutboxStorage {
  _CompactsPendingOnReopen(this._inner, {required this.reopened});
  final InMemoryOutboxStorage _inner;
  final bool reopened;

  @override
  Future<void> enqueue(ZfaOutboxEntry entry) => _inner.enqueue(entry);
  @override
  Future<List<ZfaOutboxEntry>> readPending() => _inner.readPending();
  @override
  Future<void> markDelivered(String entryId) => _inner.markDelivered(entryId);
  @override
  Future<void> upsert(ZfaOutboxEntry entry) => _inner.upsert(entry);
  @override
  Future<ZfaOutboxEntry?> findByKey(
    String entityType,
    Map<String, Object?> entityKeyWire,
  ) => _inner.findByKey(entityType, entityKeyWire);
  @override
  Future<List<ZfaOutboxEntry>> readDue(int nowMillis, {int? limit}) =>
      _inner.readDue(nowMillis, limit: limit);
  @override
  Future<void> stampAttempt(
    Iterable<String> entryIds, {
    required int attemptDelta,
    required int nextRetryAtMillis,
    required String lastError,
  }) => _inner.stampAttempt(
    entryIds,
    attemptDelta: attemptDelta,
    nextRetryAtMillis: nextRetryAtMillis,
    lastError: lastError,
  );

  @override
  Future<void> compactDelivered() async {
    final pending = await _inner.readPending();
    await _inner.compactDelivered();
    if (reopened && pending.isNotEmpty) {
      // BROKEN: the vacuum ran over the live set and dropped its oldest row.
      await _inner.markDelivered(pending.first.entryId);
    }
  }

  @override
  Future<String?> loadCursor() => _inner.loadCursor();
  @override
  Future<void> saveCursor(String cursor) => _inner.saveCursor(cursor);
  @override
  Future<void> clearCursor() => _inner.clearCursor();
}

/// The reopened handle reads pending entries back without their key.
///
/// Used through [_runReopened]: only the second open of a backing store is a
/// reopened handle.
final class _LosesOutboxFieldOnReopen implements ZfaOutboxStorage {
  _LosesOutboxFieldOnReopen(this._inner, {required this.reopened});
  final InMemoryOutboxStorage _inner;
  final bool reopened;

  @override
  Future<void> enqueue(ZfaOutboxEntry entry) => _inner.enqueue(entry);
  @override
  Future<List<ZfaOutboxEntry>> readPending() async {
    final pending = await _inner.readPending();
    if (!reopened) return pending;
    return <ZfaOutboxEntry>[
      for (final entry in pending)
        entry.copyWith(entityKeyWire: const <String, Object?>{}),
    ];
  }

  @override
  Future<void> markDelivered(String entryId) => _inner.markDelivered(entryId);
  @override
  Future<void> upsert(ZfaOutboxEntry entry) => _inner.upsert(entry);
  @override
  Future<ZfaOutboxEntry?> findByKey(
    String entityType,
    Map<String, Object?> entityKeyWire,
  ) => _inner.findByKey(entityType, entityKeyWire);
  @override
  Future<List<ZfaOutboxEntry>> readDue(int nowMillis, {int? limit}) =>
      _inner.readDue(nowMillis, limit: limit);
  @override
  Future<void> stampAttempt(
    Iterable<String> entryIds, {
    required int attemptDelta,
    required int nextRetryAtMillis,
    required String lastError,
  }) => _inner.stampAttempt(
    entryIds,
    attemptDelta: attemptDelta,
    nextRetryAtMillis: nextRetryAtMillis,
    lastError: lastError,
  );
  @override
  Future<void> compactDelivered() => _inner.compactDelivered();
  @override
  Future<String?> loadCursor() => _inner.loadCursor();
  @override
  Future<void> saveCursor(String cursor) => _inner.saveCursor(cursor);
  @override
  Future<void> clearCursor() => _inner.clearCursor();
}

/// `findByKey` never finds the row that is queued.
final class _IgnoresFindByKey implements ZfaOutboxStorage {
  _IgnoresFindByKey(this._inner);
  final InMemoryOutboxStorage _inner;

  @override
  Future<void> enqueue(ZfaOutboxEntry entry) => _inner.enqueue(entry);
  @override
  Future<void> upsert(ZfaOutboxEntry entry) => _inner.upsert(entry);
  @override
  Future<ZfaOutboxEntry?> findByKey(
    String entityType,
    Map<String, Object?> entityKeyWire,
  ) async => null;
  @override
  Future<List<ZfaOutboxEntry>> readPending() => _inner.readPending();
  @override
  Future<List<ZfaOutboxEntry>> readDue(int nowMillis, {int? limit}) =>
      _inner.readDue(nowMillis, limit: limit);
  @override
  Future<void> markDelivered(String entryId) => _inner.markDelivered(entryId);
  @override
  Future<void> stampAttempt(
    Iterable<String> entryIds, {
    required int attemptDelta,
    required int nextRetryAtMillis,
    required String lastError,
  }) => _inner.stampAttempt(
    entryIds,
    attemptDelta: attemptDelta,
    nextRetryAtMillis: nextRetryAtMillis,
    lastError: lastError,
  );
  @override
  Future<void> compactDelivered() => _inner.compactDelivered();
  @override
  Future<String?> loadCursor() => _inner.loadCursor();
  @override
  Future<void> saveCursor(String cursor) => _inner.saveCursor(cursor);
  @override
  Future<void> clearCursor() => _inner.clearCursor();
}

/// `findByKey` matches the key alone, ignoring the entry type it is scoped to.
final class _IgnoresFindByKeyEntityType implements ZfaOutboxStorage {
  _IgnoresFindByKeyEntityType(this._inner);
  final InMemoryOutboxStorage _inner;

  @override
  Future<void> enqueue(ZfaOutboxEntry entry) => _inner.enqueue(entry);
  @override
  Future<void> upsert(ZfaOutboxEntry entry) => _inner.upsert(entry);
  @override
  Future<ZfaOutboxEntry?> findByKey(
    String entityType,
    Map<String, Object?> entityKeyWire,
  ) async {
    // BROKEN: the type is dropped, so another type's row answers this key.
    for (final entry in await _inner.readPending()) {
      if (zfaPrincipalKeyWireDigest(entry.entityKeyWire) ==
          zfaPrincipalKeyWireDigest(entityKeyWire)) {
        return entry;
      }
    }
    return null;
  }

  @override
  Future<List<ZfaOutboxEntry>> readPending() => _inner.readPending();
  @override
  Future<List<ZfaOutboxEntry>> readDue(int nowMillis, {int? limit}) async =>
      _inner.readPending();
  @override
  Future<void> markDelivered(String entryId) => _inner.markDelivered(entryId);
  @override
  Future<void> stampAttempt(
    Iterable<String> entryIds, {
    required int attemptDelta,
    required int nextRetryAtMillis,
    required String lastError,
  }) => _inner.stampAttempt(
    entryIds,
    attemptDelta: attemptDelta,
    nextRetryAtMillis: nextRetryAtMillis,
    lastError: lastError,
  );
  @override
  Future<void> compactDelivered() => _inner.compactDelivered();
  @override
  Future<String?> loadCursor() => _inner.loadCursor();
  @override
  Future<void> saveCursor(String cursor) => _inner.saveCursor(cursor);
  @override
  Future<void> clearCursor() => _inner.clearCursor();
}

/// `findByKey` serves the queued entry with its request id rewritten.
final class _RewritesOnFind implements ZfaOutboxStorage {
  _RewritesOnFind(this._inner);
  final InMemoryOutboxStorage _inner;

  @override
  Future<void> enqueue(ZfaOutboxEntry entry) => _inner.enqueue(entry);
  @override
  Future<void> upsert(ZfaOutboxEntry entry) => _inner.upsert(entry);
  @override
  Future<ZfaOutboxEntry?> findByKey(
    String entityType,
    Map<String, Object?> entityKeyWire,
  ) async {
    final found = await _inner.findByKey(entityType, entityKeyWire);
    // BROKEN: the row it serves is not the row it holds.
    return found?.copyWith(requestId: 'reqrewritten');
  }

  @override
  Future<List<ZfaOutboxEntry>> readPending() => _inner.readPending();
  @override
  Future<List<ZfaOutboxEntry>> readDue(int nowMillis, {int? limit}) =>
      _inner.readDue(nowMillis, limit: limit);
  @override
  Future<void> markDelivered(String entryId) => _inner.markDelivered(entryId);
  @override
  Future<void> stampAttempt(
    Iterable<String> entryIds, {
    required int attemptDelta,
    required int nextRetryAtMillis,
    required String lastError,
  }) => _inner.stampAttempt(
    entryIds,
    attemptDelta: attemptDelta,
    nextRetryAtMillis: nextRetryAtMillis,
    lastError: lastError,
  );
  @override
  Future<void> compactDelivered() => _inner.compactDelivered();
  @override
  Future<String?> loadCursor() => _inner.loadCursor();
  @override
  Future<void> saveCursor(String cursor) => _inner.saveCursor(cursor);
  @override
  Future<void> clearCursor() => _inner.clearCursor();
}

/// `saveCursor` is a no-op: the committed base never survives its own write.
final class _ForgetsCursor implements ZfaOutboxStorage {
  _ForgetsCursor(this._inner);
  final InMemoryOutboxStorage _inner;

  @override
  Future<void> enqueue(ZfaOutboxEntry entry) => _inner.enqueue(entry);
  @override
  Future<List<ZfaOutboxEntry>> readPending() => _inner.readPending();
  @override
  Future<void> markDelivered(String entryId) => _inner.markDelivered(entryId);
  @override
  Future<void> upsert(ZfaOutboxEntry entry) => _inner.upsert(entry);
  @override
  Future<ZfaOutboxEntry?> findByKey(
    String entityType,
    Map<String, Object?> entityKeyWire,
  ) => _inner.findByKey(entityType, entityKeyWire);
  @override
  Future<List<ZfaOutboxEntry>> readDue(int nowMillis, {int? limit}) =>
      _inner.readDue(nowMillis, limit: limit);
  @override
  Future<void> stampAttempt(
    Iterable<String> entryIds, {
    required int attemptDelta,
    required int nextRetryAtMillis,
    required String lastError,
  }) => _inner.stampAttempt(
    entryIds,
    attemptDelta: attemptDelta,
    nextRetryAtMillis: nextRetryAtMillis,
    lastError: lastError,
  );
  @override
  Future<void> compactDelivered() => _inner.compactDelivered();
  @override
  Future<String?> loadCursor() => _inner.loadCursor();
  @override
  Future<void> saveCursor(String cursor) async {}
  @override
  Future<void> clearCursor() => _inner.clearCursor();
}

/// `upsert` appends a second row for an entry it already holds.
final class _AppendsOnUpsert implements ZfaOutboxStorage {
  _AppendsOnUpsert(this._inner);
  final InMemoryOutboxStorage _inner;

  @override
  Future<void> enqueue(ZfaOutboxEntry entry) => _inner.enqueue(entry);
  @override
  Future<void> upsert(ZfaOutboxEntry entry) =>
      _inner.upsert(entry.copyWith(entryId: '${entry.entryId}+appended'));
  @override
  Future<ZfaOutboxEntry?> findByKey(
    String entityType,
    Map<String, Object?> entityKeyWire,
  ) => _inner.findByKey(entityType, entityKeyWire);
  @override
  Future<List<ZfaOutboxEntry>> readPending() => _inner.readPending();
  @override
  Future<List<ZfaOutboxEntry>> readDue(int nowMillis, {int? limit}) =>
      _inner.readDue(nowMillis, limit: limit);
  @override
  Future<void> markDelivered(String entryId) => _inner.markDelivered(entryId);
  @override
  Future<void> stampAttempt(
    Iterable<String> entryIds, {
    required int attemptDelta,
    required int nextRetryAtMillis,
    required String lastError,
  }) => _inner.stampAttempt(
    entryIds,
    attemptDelta: attemptDelta,
    nextRetryAtMillis: nextRetryAtMillis,
    lastError: lastError,
  );
  @override
  Future<void> compactDelivered() => _inner.compactDelivered();
  @override
  Future<String?> loadCursor() => _inner.loadCursor();
  @override
  Future<void> saveCursor(String cursor) => _inner.saveCursor(cursor);
  @override
  Future<void> clearCursor() => _inner.clearCursor();
}

/// `stampAttempt` is a no-op.
final class _IgnoresStampAttempt implements ZfaOutboxStorage {
  _IgnoresStampAttempt(this._inner);
  final InMemoryOutboxStorage _inner;

  @override
  Future<void> enqueue(ZfaOutboxEntry entry) => _inner.enqueue(entry);
  @override
  Future<void> upsert(ZfaOutboxEntry entry) => _inner.upsert(entry);
  @override
  Future<ZfaOutboxEntry?> findByKey(
    String entityType,
    Map<String, Object?> entityKeyWire,
  ) => _inner.findByKey(entityType, entityKeyWire);
  @override
  Future<List<ZfaOutboxEntry>> readPending() => _inner.readPending();
  @override
  Future<List<ZfaOutboxEntry>> readDue(int nowMillis, {int? limit}) =>
      _inner.readDue(nowMillis, limit: limit);
  @override
  Future<void> markDelivered(String entryId) => _inner.markDelivered(entryId);
  @override
  Future<void> stampAttempt(
    Iterable<String> entryIds, {
    required int attemptDelta,
    required int nextRetryAtMillis,
    required String lastError,
  }) async {}
  @override
  Future<void> compactDelivered() => _inner.compactDelivered();
  @override
  Future<String?> loadCursor() => _inner.loadCursor();
  @override
  Future<void> saveCursor(String cursor) => _inner.saveCursor(cursor);
  @override
  Future<void> clearCursor() => _inner.clearCursor();
}

/// `stampAttempt` stamps every pending entry instead of the ids it was given.
final class _StampsEveryPending implements ZfaOutboxStorage {
  _StampsEveryPending(this._inner);
  final InMemoryOutboxStorage _inner;

  @override
  Future<void> enqueue(ZfaOutboxEntry entry) => _inner.enqueue(entry);
  @override
  Future<void> upsert(ZfaOutboxEntry entry) => _inner.upsert(entry);
  @override
  Future<ZfaOutboxEntry?> findByKey(
    String entityType,
    Map<String, Object?> entityKeyWire,
  ) => _inner.findByKey(entityType, entityKeyWire);
  @override
  Future<List<ZfaOutboxEntry>> readPending() => _inner.readPending();
  @override
  Future<List<ZfaOutboxEntry>> readDue(int nowMillis, {int? limit}) =>
      _inner.readDue(nowMillis, limit: limit);
  @override
  Future<void> markDelivered(String entryId) => _inner.markDelivered(entryId);
  @override
  Future<void> stampAttempt(
    Iterable<String> entryIds, {
    required int attemptDelta,
    required int nextRetryAtMillis,
    required String lastError,
  }) async {
    // BROKEN: the named ids are ignored, so an entry queued after the caller
    // read the queue is stamped too.
    await _inner.stampAttempt(
      <String>[for (final entry in await _inner.readPending()) entry.entryId],
      attemptDelta: attemptDelta,
      nextRetryAtMillis: nextRetryAtMillis,
      lastError: lastError,
    );
  }

  @override
  Future<void> compactDelivered() => _inner.compactDelivered();
  @override
  Future<String?> loadCursor() => _inner.loadCursor();
  @override
  Future<void> saveCursor(String cursor) => _inner.saveCursor(cursor);
  @override
  Future<void> clearCursor() => _inner.clearCursor();
}

/// `readDue` ignores the due instant and serves the whole queue.
final class _IgnoresReadDueInstant implements ZfaOutboxStorage {
  _IgnoresReadDueInstant(this._inner);
  final InMemoryOutboxStorage _inner;

  @override
  Future<void> enqueue(ZfaOutboxEntry entry) => _inner.enqueue(entry);
  @override
  Future<void> upsert(ZfaOutboxEntry entry) => _inner.upsert(entry);
  @override
  Future<ZfaOutboxEntry?> findByKey(
    String entityType,
    Map<String, Object?> entityKeyWire,
  ) => _inner.findByKey(entityType, entityKeyWire);
  @override
  Future<List<ZfaOutboxEntry>> readPending() => _inner.readPending();
  @override
  Future<List<ZfaOutboxEntry>> readDue(int nowMillis, {int? limit}) async {
    // BROKEN: a backoff is ignored, so an entry waiting it out drains early.
    final pending = await _inner.readPending();
    return limit == null ? pending : pending.take(limit).toList();
  }

  @override
  Future<void> markDelivered(String entryId) => _inner.markDelivered(entryId);
  @override
  Future<void> stampAttempt(
    Iterable<String> entryIds, {
    required int attemptDelta,
    required int nextRetryAtMillis,
    required String lastError,
  }) => _inner.stampAttempt(
    entryIds,
    attemptDelta: attemptDelta,
    nextRetryAtMillis: nextRetryAtMillis,
    lastError: lastError,
  );
  @override
  Future<void> compactDelivered() => _inner.compactDelivered();
  @override
  Future<String?> loadCursor() => _inner.loadCursor();
  @override
  Future<void> saveCursor(String cursor) => _inner.saveCursor(cursor);
  @override
  Future<void> clearCursor() => _inner.clearCursor();
}

/// `readDue` ignores the limit and serves every due entry.
final class _IgnoresReadDueLimit implements ZfaOutboxStorage {
  _IgnoresReadDueLimit(this._inner);
  final InMemoryOutboxStorage _inner;

  @override
  Future<void> enqueue(ZfaOutboxEntry entry) => _inner.enqueue(entry);
  @override
  Future<void> upsert(ZfaOutboxEntry entry) => _inner.upsert(entry);
  @override
  Future<ZfaOutboxEntry?> findByKey(
    String entityType,
    Map<String, Object?> entityKeyWire,
  ) => _inner.findByKey(entityType, entityKeyWire);
  @override
  Future<List<ZfaOutboxEntry>> readPending() => _inner.readPending();
  @override
  Future<List<ZfaOutboxEntry>> readDue(int nowMillis, {int? limit}) =>
      _inner.readDue(nowMillis);
  @override
  Future<void> markDelivered(String entryId) => _inner.markDelivered(entryId);
  @override
  Future<void> stampAttempt(
    Iterable<String> entryIds, {
    required int attemptDelta,
    required int nextRetryAtMillis,
    required String lastError,
  }) => _inner.stampAttempt(
    entryIds,
    attemptDelta: attemptDelta,
    nextRetryAtMillis: nextRetryAtMillis,
    lastError: lastError,
  );
  @override
  Future<void> compactDelivered() => _inner.compactDelivered();
  @override
  Future<String?> loadCursor() => _inner.loadCursor();
  @override
  Future<void> saveCursor(String cursor) => _inner.saveCursor(cursor);
  @override
  Future<void> clearCursor() => _inner.clearCursor();
}

/// LIES from `tryAcquire`: reports `false` for a first-time acquisition while
/// storing the record correctly. State reads are all consistent, so the only
/// observable deviation is the boolean itself.
final class _UnderReportsAcquire implements ZfaIdempotencyStorage {
  _UnderReportsAcquire(this._inner);
  final InMemoryIdempotencyStorage _inner;

  @override
  Future<ZfaIdempotencyRecord?> load(String requestId) =>
      _inner.load(requestId);
  @override
  Future<bool> tryAcquire(
    ZfaIdempotencyRecord record, {
    required int nowMillis,
  }) async {
    await _inner.tryAcquire(record, nowMillis: nowMillis);
    return false;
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

/// Reports every TAKEOVER (an acquire with an incumbent) as refused while
/// granting and storing it — the verdict is the only lie. A fresh acquire is
/// honest, so a suite's seed acquire passes and only the takeover's own
/// `expectTrue` can tell. Pinned by the reopen test's "the unsafe fence is
/// installed on the first handle" probe.
final class _UnderReportsTakeover extends _TakeoverAttemptHook {
  _UnderReportsTakeover(super.inner) : super(onAttempt: -1);

  @override
  Future<bool?> intercept(
    ZfaIdempotencyRecord record,
    int nowMillis,
    ZfaIdempotencyRecord? incumbent,
  ) async => null;

  @override
  Future<bool> tryAcquire(
    ZfaIdempotencyRecord record, {
    required int nowMillis,
  }) async {
    final incumbent = await _inner.load(record.requestId);
    final granted = await _inner.tryAcquire(record, nowMillis: nowMillis);
    return incumbent == null ? granted : false;
  }
}

/// LIES from `renew`: claims a non-owner's renewal succeeded, while leaving
/// the stored lease exactly as it was. Pinned by `expectFalse` alone.
final class _OverReportsRenew implements ZfaIdempotencyStorage {
  _OverReportsRenew(this._inner);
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
    if (existing != null &&
        existing.status == ZfaIdempotencyStatus.inFlight &&
        existing.ownerId != ownerId) {
      return true;
    }
    return _inner.renew(
      requestId: requestId,
      ownerId: ownerId,
      newLeaseExpiresAtMillis: newLeaseExpiresAtMillis,
    );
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

/// Answers a non-empty list from `loadCheckpoints` for a task that was never
/// written — but with content every later read ignores (a list of zero
/// checkpoints is what a correct backend returns; this one pads with a
/// sentinel for unknown ids only). Pinned by `expectEmpty` alone: the
/// unknown-id test performs no other read.
final class _PadsUnknownCheckpoints implements ZfaTaskStorage {
  _PadsUnknownCheckpoints(this._inner);
  final InMemoryTaskStorage _inner;

  @override
  Future<List<ZfaTaskRecord>> listDueTasks(int nowMillis) =>
      _inner.listDueTasks(nowMillis);

  @override
  Future<bool> recordAttempt({
    required String taskId,
    required String ownerId,
    required int attemptCount,
    required int? nextAttemptAtMillis,
    required Map<String, Object?> lastFailure,
    required int updatedAtMillis,
  }) => _inner.recordAttempt(
    taskId: taskId,
    ownerId: ownerId,
    attemptCount: attemptCount,
    nextAttemptAtMillis: nextAttemptAtMillis,
    lastFailure: lastFailure,
    updatedAtMillis: updatedAtMillis,
  );
  @override
  Future<bool> tryAcquire(ZfaTaskRecord candidate, {required int nowMillis}) =>
      _inner.tryAcquire(candidate, nowMillis: nowMillis);
  @override
  Future<bool> renewLease({
    required String taskId,
    required String ownerId,
    required int newLeaseExpiresAtMillis,
  }) => _inner.renewLease(
    taskId: taskId,
    ownerId: ownerId,
    newLeaseExpiresAtMillis: newLeaseExpiresAtMillis,
  );

  @override
  Future<void> upsertTask(ZfaTaskRecord record) => _inner.upsertTask(record);
  @override
  Future<ZfaTaskRecord?> loadTask(String taskId) => _inner.loadTask(taskId);
  @override
  Future<bool> updateTaskStatus(
    String taskId,
    ZfaTaskStatus status, {
    required String ownerId,
  }) => _inner.updateTaskStatus(taskId, status, ownerId: ownerId);
  @override
  Future<List<ZfaTaskRecord>> listIncompleteTasks() =>
      _inner.listIncompleteTasks();
  @override
  Future<bool> saveCheckpoint(
    ZfaTaskCheckpoint checkpoint, {
    required String ownerId,
  }) => _inner.saveCheckpoint(checkpoint, ownerId: ownerId);
  @override
  Future<void> compactCompletedBefore(int maxRetainedCompleted) =>
      _inner.compactCompletedBefore(maxRetainedCompleted);

  @override
  Future<List<ZfaTaskCheckpoint>> loadCheckpoints(String taskId) async {
    final stored = await _inner.loadCheckpoints(taskId);
    if (stored.isNotEmpty) return stored;
    return <ZfaTaskCheckpoint>[
      ZfaTaskCheckpoint.fromTrusted(
        taskId: taskId,
        taskName: 'phantom',
        taskVersion: 0,
        phaseName: 'phantom',
        phaseIndex: 0,
        status: ZfaCheckpointStatus.pending,
        wireInput: const <String, Object?>{},
      ),
    ];
  }
}

/// Reports `maxSequence() == 1` on an empty journal — a counter seeded from
/// the wrong table. Everything else is delegated untouched, so only the
/// `expectEqual(maxSequence, 0)` and `expectEmpty(readAll)` pair on a fresh
/// store can see it. Pinned by `expectHasLength` in the append test: a
/// journal that reports one extra record is rejected on length before any
/// content comparison.
final class _SeedsMaxSequence implements ZfaJournalStorage {
  _SeedsMaxSequence(this._inner);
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
  Future<int> maxSequence() async => (await _inner.maxSequence()) + 1;
}

/// Answers a phantom lease for a `requestId` that was never acquired — a
/// default row leaked into the read path. Pinned by the acquire test's
/// `expectNull(load('reqmissing'))`, the only unknown-id read in the suite.
final class _PhantomLeaseForUnknown implements ZfaIdempotencyStorage {
  _PhantomLeaseForUnknown(this._inner);
  final InMemoryIdempotencyStorage _inner;

  @override
  Future<ZfaIdempotencyRecord?> load(String requestId) async =>
      await _inner.load(requestId) ??
      ZfaIdempotencyRecord.fromTrusted(
        requestId: requestId,
        ownerId: 'nobody',
        leaseExpiresAtMillis: 0,
        status: ZfaIdempotencyStatus.committed,
        replayPolicy: ZfaReplayPolicy.safe,
        wireOutput: const <String, Object?>{'ok': true},
        completedAtMillis: 0,
      );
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

/// A decorator that stores and loads honestly and lets a subclass intercept
/// ONE `tryAcquire` — the [onAttempt]-th against its request id — with the
/// incumbent in hand. Every other call, and every other method, goes straight
/// through. A deleted probe assertion survives whenever a backend trips that
/// assertion AND another in the same test; scoping the breakage to a single
/// attempt is what makes each negative proof about exactly one clause.
abstract base class _TakeoverAttemptHook implements ZfaIdempotencyStorage {
  _TakeoverAttemptHook(this._inner, {required this.onAttempt});

  final InMemoryIdempotencyStorage _inner;
  final int onAttempt;
  final Map<String, int> _attempts = {};

  /// Returns the verdict to report; `null` forwards to the honest store.
  Future<bool?> intercept(
    ZfaIdempotencyRecord record,
    int nowMillis,
    ZfaIdempotencyRecord? incumbent,
  );

  @override
  Future<ZfaIdempotencyRecord?> load(String requestId) =>
      _inner.load(requestId);

  @override
  Future<bool> tryAcquire(
    ZfaIdempotencyRecord record, {
    required int nowMillis,
  }) async {
    final attempt = (_attempts[record.requestId] ?? 0) + 1;
    _attempts[record.requestId] = attempt;
    final incumbent = await _inner.load(record.requestId);
    if (attempt == onAttempt) {
      return await intercept(record, nowMillis, incumbent) ??
          _inner.tryAcquire(record, nowMillis: nowMillis);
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

/// Refuses a FRESH acquire offered exactly at the epoch — a backend whose
/// "unknown id" path rejects `nowMillis == 0`. Pinned by the expiry test's
/// epoch-lease seed, the only acquire in that test on an unseen id.
final class _RefusesFreshAcquireAtEpoch extends _TakeoverAttemptHook {
  _RefusesFreshAcquireAtEpoch(super.inner, {required super.onAttempt});

  @override
  Future<bool?> intercept(
    ZfaIdempotencyRecord record,
    int nowMillis,
    ZfaIdempotencyRecord? incumbent,
  ) async => incumbent == null && nowMillis == 0 ? false : null;
}

/// Opens the takeover gate exactly ONE millisecond before the stored lease —
/// on the hook's attempt only. The challenger at `lease - 1` gets in while
/// every whole-record read stays honest and the exact-boundary grant still
/// succeeds. Pinned by the expiry test's refused probe at `lease - 1`.
final class _OpensGateOneMsEarly extends _TakeoverAttemptHook {
  _OpensGateOneMsEarly(super.inner, {required super.onAttempt});

  @override
  Future<bool?> intercept(
    ZfaIdempotencyRecord record,
    int nowMillis,
    ZfaIdempotencyRecord? incumbent,
  ) async {
    if (incumbent == null) return null;
    if (incumbent.leaseExpiresAtMillis - nowMillis != 1) return null;
    final granted = await _inner.tryAcquire(
      record,
      nowMillis: incumbent.leaseExpiresAtMillis,
    );
    return granted;
  }
}

/// After a takeover, keeps gating on the DISPLACED incumbent's lease: the new
/// record is stored, but the boundary stays at the old 5000, so a second
/// takeover at 8000 sails through. Pinned by the expiry test's refused probe
/// against the renewed boundary.
final class _KeepsStaleBoundaryAfterTakeover extends _TakeoverAttemptHook {
  _KeepsStaleBoundaryAfterTakeover(super.inner, {required super.onAttempt});

  ZfaIdempotencyRecord? _stale;

  @override
  Future<bool> tryAcquire(
    ZfaIdempotencyRecord record, {
    required int nowMillis,
  }) async {
    final incumbent = await _inner.load(record.requestId);
    final granted = await super.tryAcquire(record, nowMillis: nowMillis);
    if (granted && incumbent != null && _stale == null) _stale = incumbent;
    return granted;
  }

  @override
  Future<bool?> intercept(
    ZfaIdempotencyRecord record,
    int nowMillis,
    ZfaIdempotencyRecord? incumbent,
  ) async {
    final stale = _stale;
    if (stale == null || incumbent == null) return null;
    if (nowMillis < stale.leaseExpiresAtMillis) return null;
    return _inner.tryAcquire(record, nowMillis: incumbent.leaseExpiresAtMillis);
  }
}

/// Damages ONLY a field the takeover gate never consults (`partialOutput`),
/// and only as a READ-VIEW: the inner store is never written, `load` serves
/// a bruised copy of the record for the reads between the hook's attempt and
/// the next acquire against that id. The whole-record read right after the
/// attempt disagrees while every probe before and after is unaffected — which
/// is what makes the proof about that ONE read rather than about the gate.
final class _BruisesOnceOnAttempt extends _TakeoverAttemptHook {
  _BruisesOnceOnAttempt(
    super.inner, {
    required super.onAttempt,
    required this.afterGrant,
  });

  /// Whether the damage lands after a GRANTED takeover (the record now
  /// stored is the challenger's) or after a REFUSED one (the incumbent stays).
  final bool afterGrant;
  String? _bruisedId;

  static const _bruise = <String, Object?>{'bruised': true};

  @override
  Future<ZfaIdempotencyRecord?> load(String requestId) async {
    final record = await _inner.load(requestId);
    if (_bruisedId == requestId && record != null) {
      return record.copyWith(partialOutput: _bruise);
    }
    return record;
  }

  @override
  Future<bool> tryAcquire(
    ZfaIdempotencyRecord record, {
    required int nowMillis,
  }) {
    _bruisedId = null;
    return super.tryAcquire(record, nowMillis: nowMillis);
  }

  @override
  Future<bool> renew({
    required String requestId,
    required String ownerId,
    required int newLeaseExpiresAtMillis,
  }) {
    _bruisedId = null;
    return super.renew(
      requestId: requestId,
      ownerId: ownerId,
      newLeaseExpiresAtMillis: newLeaseExpiresAtMillis,
    );
  }

  @override
  Future<bool?> intercept(
    ZfaIdempotencyRecord record,
    int nowMillis,
    ZfaIdempotencyRecord? incumbent,
  ) async {
    if (incumbent == null) return null;
    final granted = await _inner.tryAcquire(record, nowMillis: nowMillis);
    if (granted == afterGrant) _bruisedId = record.requestId;
    return granted;
  }
}

/// Keeps the takeover gate shut through the stored lease on ONE attempt —
/// the clock runs behind by exactly the lease's remaining life, so the grant
/// at the exact boundary is refused. Pinned by the expiry test's granted probe
/// at the challenger's own boundary.
final class _RefusesOnceAtBoundary extends _TakeoverAttemptHook {
  _RefusesOnceAtBoundary(super.inner, {required super.onAttempt});

  @override
  Future<bool?> intercept(
    ZfaIdempotencyRecord record,
    int nowMillis,
    ZfaIdempotencyRecord? incumbent,
  ) async => incumbent == null ? null : false;
}

/// Reports a renewal as granted but parks the lease ONE MILLISECOND LATER than
/// requested: the read right after disagrees on the one field the renewal was
/// supposed to move, while every probe's verdict is unchanged (a lease one
/// millisecond longer still refuses the same instants and grants the same
/// boundaries). Re-seated through the contract's own release + acquire so the
/// record is never sealed.
final class _MisreportsRenewedLease extends _TakeoverAttemptHook {
  _MisreportsRenewedLease(super.inner, {required super.onAttempt});

  @override
  Future<bool> renew({
    required String requestId,
    required String ownerId,
    required int newLeaseExpiresAtMillis,
  }) async {
    final renewed = await _inner.renew(
      requestId: requestId,
      ownerId: ownerId,
      newLeaseExpiresAtMillis: newLeaseExpiresAtMillis,
    );
    if (renewed) {
      final current = await _inner.load(requestId);
      if (current != null) {
        // Re-seal in place with a different lease: release and re-acquire as
        // the same owner at an instant the (still-fenced) record accepts.
        final parked = newLeaseExpiresAtMillis + 1;
        await _inner.release(requestId, ownerId: ownerId);
        await _inner.tryAcquire(
          current.copyWith(leaseExpiresAtMillis: parked),
          nowMillis: 0,
        );
      }
    }
    return renewed;
  }

  @override
  Future<bool?> intercept(
    ZfaIdempotencyRecord record,
    int nowMillis,
    ZfaIdempotencyRecord? incumbent,
  ) async => null;
}

/// Lifts an UNSAFE fence once the record has been renewed: the next takeover
/// against it is answered as though the record were safe and expired. Pinned
/// by the fence test's "the fence survives the renewal" probe.
final class _UnfencesAfterRenewal extends _TakeoverAttemptHook {
  _UnfencesAfterRenewal(super.inner, {required super.onAttempt});

  bool _renewed = false;

  @override
  Future<bool> renew({
    required String requestId,
    required String ownerId,
    required int newLeaseExpiresAtMillis,
  }) async {
    final renewed = await _inner.renew(
      requestId: requestId,
      ownerId: ownerId,
      newLeaseExpiresAtMillis: newLeaseExpiresAtMillis,
    );
    if (renewed) _renewed = true;
    return renewed;
  }

  @override
  Future<bool?> intercept(
    ZfaIdempotencyRecord record,
    int nowMillis,
    ZfaIdempotencyRecord? incumbent,
  ) async {
    if (!_renewed || incumbent == null) return null;
    await _inner.release(record.requestId, ownerId: incumbent.ownerId);
    return _inner.tryAcquire(record, nowMillis: nowMillis);
  }
}

/// Bruises the record for the reads between the [onRenew]-th renewal and the
/// next acquire or renewal against that id. Same read-view discipline as
/// `_BruisesOnceOnAttempt` (never writes), keyed to a renewal instead.
final class _BruisesOnceOnRenew extends _TakeoverAttemptHook {
  _BruisesOnceOnRenew(
    super.inner, {
    required this.onRenew,
    required this.afterGrant,
  }) : super(onAttempt: -1);

  final int onRenew;
  final bool afterGrant;
  final Map<String, int> _renews = {};
  String? _bruisedId;

  static const _bruise = <String, Object?>{'bruised': true};

  @override
  Future<ZfaIdempotencyRecord?> load(String requestId) async {
    final record = await _inner.load(requestId);
    if (_bruisedId == requestId && record != null) {
      return record.copyWith(partialOutput: _bruise);
    }
    return record;
  }

  @override
  Future<bool> tryAcquire(
    ZfaIdempotencyRecord record, {
    required int nowMillis,
  }) {
    _bruisedId = null;
    return super.tryAcquire(record, nowMillis: nowMillis);
  }

  @override
  Future<bool> renew({
    required String requestId,
    required String ownerId,
    required int newLeaseExpiresAtMillis,
  }) async {
    _bruisedId = null;
    final attempt = (_renews[requestId] ?? 0) + 1;
    _renews[requestId] = attempt;
    final granted = await _inner.renew(
      requestId: requestId,
      ownerId: ownerId,
      newLeaseExpiresAtMillis: newLeaseExpiresAtMillis,
    );
    if (attempt == onRenew && granted == afterGrant) _bruisedId = requestId;
    return granted;
  }

  @override
  Future<bool?> intercept(
    ZfaIdempotencyRecord record,
    int nowMillis,
    ZfaIdempotencyRecord? incumbent,
  ) async => null;
}

/// A read-view bruise armed by a FRESH acquire (no incumbent): the first
/// record the store ever holds for an id is served bruised for the reads
/// until the next acquire or renewal against it. `_BruisesOnceOnAttempt`
/// deliberately ignores fresh acquires to protect seeded incumbents; this is
/// its sibling for the read right after a test's very first acquisition.
final class _BruisesAfterFreshAcquire extends _TakeoverAttemptHook {
  _BruisesAfterFreshAcquire(super.inner, {required super.onAttempt});

  String? _bruisedId;

  static const _bruise = <String, Object?>{'bruised': true};

  @override
  Future<ZfaIdempotencyRecord?> load(String requestId) async {
    final record = await _inner.load(requestId);
    if (_bruisedId == requestId && record != null) {
      return record.copyWith(partialOutput: _bruise);
    }
    return record;
  }

  @override
  Future<bool> tryAcquire(
    ZfaIdempotencyRecord record, {
    required int nowMillis,
  }) {
    _bruisedId = null;
    return super.tryAcquire(record, nowMillis: nowMillis);
  }

  @override
  Future<bool> renew({
    required String requestId,
    required String ownerId,
    required int newLeaseExpiresAtMillis,
  }) {
    _bruisedId = null;
    return super.renew(
      requestId: requestId,
      ownerId: ownerId,
      newLeaseExpiresAtMillis: newLeaseExpiresAtMillis,
    );
  }

  @override
  Future<bool?> intercept(
    ZfaIdempotencyRecord record,
    int nowMillis,
    ZfaIdempotencyRecord? incumbent,
  ) async {
    if (incumbent != null) return null;
    final granted = await _inner.tryAcquire(record, nowMillis: nowMillis);
    if (granted) _bruisedId = record.requestId;
    return granted;
  }
}

/// Grants a takeover offered at a NEGATIVE instant while the lease is still
/// live — a backend whose gate treats `nowMillis < 0` as "always open". Pinned
/// by the renew test's `-1` probe on the acquired lease.
final class _GrantsAtNegativeInstant extends _TakeoverAttemptHook {
  _GrantsAtNegativeInstant(super.inner, {required super.onAttempt});

  @override
  Future<bool?> intercept(
    ZfaIdempotencyRecord record,
    int nowMillis,
    ZfaIdempotencyRecord? incumbent,
  ) async {
    if (incumbent == null || nowMillis >= 0) return null;
    return _inner.tryAcquire(record, nowMillis: incumbent.leaseExpiresAtMillis);
  }
}

/// A compaction offered a NEGATIVE cutoff is treated as unbounded: every
/// committed record is evicted, whatever its completion stamp. The pristine
/// suite never offers a negative cutoff, so the suite accepts this backend; the
/// moment a compaction literal flips to its negative the input IS offered, both
/// seals go, and the cutoff's own joint assertion goes red.
final class _EvictsAllOnNegativeCutoff extends _CompactHook {
  _EvictsAllOnNegativeCutoff(super.inner, {required super.onCompact});

  @override
  Future<int?> interceptCompact(
    int beforeMillis,
    List<ZfaIdempotencyRecord> committed,
  ) async {
    if (_compacts != onCompact || beforeMillis >= 0) return null;
    for (final r in committed) {
      await _inner.release(r.requestId, ownerId: r.ownerId);
    }
    return committed.length;
  }
}

/// Compaction keeps every record whose completion time is NEGATIVE — it
/// reads a negative stamp as "not completed yet" — and evicts the rest
/// honestly. The suite's honest literals are all positive, so on the pristine
/// contract this backend is indistinguishable from an honest one; it exists
/// for the sign mutant that flips a seal's `completedAtMillis` to a negative
/// value, which then stops being evicted at the cutoff the suite expects.
final class _KeepsNegativeCompletions extends _CompactHook {
  _KeepsNegativeCompletions(super.inner, {required super.onCompact});

  @override
  Future<int?> interceptCompact(
    int beforeMillis,
    List<ZfaIdempotencyRecord> committed,
  ) async {
    if (_compacts != onCompact) return null;
    final due = committed.where((r) {
      final at = r.completedAtMillis;
      return at != null && at >= 0 && at < beforeMillis;
    });
    for (final r in due) {
      await _inner.commit(r.copyWith(completedAtMillis: beforeMillis - 1));
    }
    final evicted = await _inner.compactExpired(beforeMillis: beforeMillis);
    for (final r in committed) {
      final at = r.completedAtMillis;
      if (at != null && at < 0 && at < beforeMillis) {
        // A negatively-stamped seal is restored untouched.
        await _inner.commit(r);
      }
    }
    return evicted;
  }
}

/// A decorator that stores, loads, acquires and renews honestly and lets a
/// subclass intercept the [onCompact]-th `compactExpired` call, with every
/// committed record in hand.
abstract base class _CompactHook extends _TakeoverAttemptHook {
  _CompactHook(super.inner, {required this.onCompact}) : super(onAttempt: -1);

  final int onCompact;
  int _compacts = 0;

  /// Returns the count to report, or `null` to forward to the honest store.
  Future<int?> interceptCompact(
    int beforeMillis,
    List<ZfaIdempotencyRecord> committed,
  );

  @override
  Future<int> compactExpired({required int beforeMillis}) async {
    _compacts += 1;
    if (_compacts != onCompact) {
      return _inner.compactExpired(beforeMillis: beforeMillis);
    }
    final committed = <ZfaIdempotencyRecord>[];
    for (final id in await _committedIds()) {
      final r = await _inner.load(id);
      if (r != null) committed.add(r);
    }
    return await interceptCompact(beforeMillis, committed) ??
        _inner.compactExpired(beforeMillis: beforeMillis);
  }

  /// Every request id this store has ever seen through the decorator.
  Future<List<String>> _committedIds() async => _seen.keys.toList();

  final Map<String, int> _seen = {};

  @override
  Future<bool> tryAcquire(
    ZfaIdempotencyRecord record, {
    required int nowMillis,
  }) {
    _seen[record.requestId] = 1;
    return super.tryAcquire(record, nowMillis: nowMillis);
  }

  @override
  Future<void> commit(ZfaIdempotencyRecord record) {
    _seen[record.requestId] = 1;
    return _inner.commit(record);
  }

  @override
  Future<bool?> intercept(
    ZfaIdempotencyRecord record,
    int nowMillis,
    ZfaIdempotencyRecord? incumbent,
  ) async => null;
}

/// Evicts the WRONG record at the cutoff: removes the seals completed AT OR
/// AFTER it and keeps the ones completed before. The count still matches, so
/// only the "which record survived" read can tell. Pinned by the renew test's
/// earlier-seal read after compaction.
final class _EvictsWrongSideOfCutoff extends _CompactHook {
  _EvictsWrongSideOfCutoff(super.inner, {required super.onCompact});

  @override
  Future<int?> interceptCompact(
    int beforeMillis,
    List<ZfaIdempotencyRecord> committed,
  ) async {
    final evicted = committed
        .where((r) => (r.completedAtMillis ?? 0) >= beforeMillis)
        .toList();
    final kept = committed
        .where((r) => (r.completedAtMillis ?? 0) < beforeMillis)
        .toList();
    // The honest store evicts `kept`; undo that and evict `evicted` instead.
    await _inner.compactExpired(beforeMillis: beforeMillis);
    for (final r in evicted) {
      await _inner.release(r.requestId, ownerId: r.ownerId);
    }
    for (final r in kept) {
      await _inner.commit(r);
    }
    return kept.length;
  }
}

/// Compacts honestly but serves every SURVIVING committed record with a
/// foreign `partialOutput` for the reads until the next compact — a read-view
/// bruise on the survivors, so the count and the evictions are right and only
/// the "survivor is intact" read can tell. Pinned by the renew test's sealed
/// read after the first compaction.
final class _BruisesSurvivorsOnCompact extends _CompactHook {
  _BruisesSurvivorsOnCompact(super.inner, {required super.onCompact});

  static const _bruise = <String, Object?>{'bruised': true};
  bool _armed = false;

  @override
  Future<int?> interceptCompact(
    int beforeMillis,
    List<ZfaIdempotencyRecord> committed,
  ) async {
    final evicted = await _inner.compactExpired(beforeMillis: beforeMillis);
    _armed = evicted >= 0;
    return evicted;
  }

  @override
  Future<ZfaIdempotencyRecord?> load(String requestId) async {
    final record = await _inner.load(requestId);
    if (_armed &&
        record != null &&
        record.status == ZfaIdempotencyStatus.committed) {
      return record.copyWith(partialOutput: _bruise);
    }
    return record;
  }

  @override
  Future<int> compactExpired({required int beforeMillis}) {
    _armed = false;
    return super.compactExpired(beforeMillis: beforeMillis);
  }
}

/// Reports the honest eviction count while evicting NOTHING — a backend that
/// answers `n` and leaves every record in place. Pinned by the renew test's
/// "the seal is gone after the later cutoff" read.
final class _LiesAboutCompactionCount extends _CompactHook {
  _LiesAboutCompactionCount(super.inner, {required super.onCompact});

  @override
  Future<int?> interceptCompact(
    int beforeMillis,
    List<ZfaIdempotencyRecord> committed,
  ) async =>
      committed.where((r) => (r.completedAtMillis ?? 0) < beforeMillis).length;
}

/// A read-view bruise of `partialOutput`, armed by the operations in [armedOn]
/// and disarmed by the NEXT mutating operation of any kind — never by a read.
///
/// A suite's whole-record read right after an operation is load-bearing only
/// if some backend deviates at exactly that read. Arming on the operation and
/// disarming on the one after it gives such a backend: with the read present
/// the suite goes red; with the read deleted the next operation disarms the
/// bruise before any later read can observe it, so the suite stays green and
/// the mutant dies. A bruise cleared by the read itself would merely move to
/// the suite's next read of the same id.
final class _BruisesArmedBy extends _TakeoverAttemptHook {
  _BruisesArmedBy(super.inner, {required this.armedOn}) : super(onAttempt: -1);

  final Set<Op> armedOn;

  String? _bruisedId;

  static const _bruise = <String, Object?>{'bruised': true};

  @override
  Future<ZfaIdempotencyRecord?> load(String requestId) async {
    final record = await _inner.load(requestId);
    if (_bruisedId == requestId && record != null) {
      return record.copyWith(partialOutput: _bruise);
    }
    return record;
  }

  @override
  Future<bool> tryAcquire(
    ZfaIdempotencyRecord record, {
    required int nowMillis,
  }) async {
    _bruisedId = null;
    final before = await _inner.load(record.requestId);
    final granted = await _inner.tryAcquire(record, nowMillis: nowMillis);
    if (granted && armedOn.contains(Op.acquire)) {
      _bruisedId = record.requestId;
    }
    // A refused acquire arms only when the SEAL refused it, for the same
    // reason as the refused renewal above.
    if (!granted &&
        armedOn.contains(Op.acquireRefused) &&
        before != null &&
        before.status == ZfaIdempotencyStatus.committed) {
      _bruisedId = record.requestId;
    }
    return granted;
  }

  @override
  Future<bool> renew({
    required String requestId,
    required String ownerId,
    required int newLeaseExpiresAtMillis,
  }) async {
    _bruisedId = null;
    final before = await _inner.load(requestId);
    final renewed = await _inner.renew(
      requestId: requestId,
      ownerId: ownerId,
      newLeaseExpiresAtMillis: newLeaseExpiresAtMillis,
    );
    if (renewed && armedOn.contains(Op.renew)) {
      _bruisedId = requestId;
    }
    // A refused renewal arms only when the SEAL refused it (a committed
    // record): a renewal refused for a non-owner is refused by the ownership
    // check instead, and bruising there would trip the suite's earlier
    // "a refused renewal leaves the record as acquired" read.
    if (!renewed &&
        armedOn.contains(Op.renewRefused) &&
        before != null &&
        before.status == ZfaIdempotencyStatus.committed) {
      _bruisedId = requestId;
    }
    return renewed;
  }

  @override
  Future<void> commit(ZfaIdempotencyRecord record) async {
    _bruisedId = null;
    await _inner.commit(record);
    if (armedOn.contains(Op.commit)) _bruisedId = record.requestId;
  }

  @override
  Future<void> release(String requestId, {required String ownerId}) async {
    _bruisedId = null;
    await _inner.release(requestId, ownerId: ownerId);
    if (armedOn.contains(Op.release)) _bruisedId = requestId;
  }

  @override
  Future<int> compactExpired({required int beforeMillis}) async {
    _bruisedId = null;
    return _inner.compactExpired(beforeMillis: beforeMillis);
  }

  @override
  Future<bool?> intercept(
    ZfaIdempotencyRecord record,
    int nowMillis,
    ZfaIdempotencyRecord? incumbent,
  ) async => null;
}

/// The operations [_BruisesArmedBy] can arm on.
enum Op {
  /// A granted acquire.
  acquire,

  /// A granted renewal.
  renew,

  /// A refused renewal.
  renewRefused,

  /// An acquire the SEAL refused (a committed incumbent).
  acquireRefused,

  /// A commit.
  commit,

  /// A release, granted or refused alike.
  release,
}

/// Damages ONLY `partialOutput`, as a READ-VIEW armed by the [onAcquire]-th
/// FRESH acquire (no incumbent) of an id and CLEARED by the next `release`,
/// `renew` or `commit` against the store — not by the next read. The release
/// test reads the acquired lease, then releases it under a foreign owner and
/// reads it AGAIN; a bruise that clears as it is served would simply move to
/// that second read when the first is deleted, and the suite would stay red.
/// Anchoring the clear to the operation that follows the target read is what
/// makes the proof about that ONE read: with the read deleted, the release
/// disarms the bruise before anything can observe it.
final class _BruisesUntilNextRelease extends _TakeoverAttemptHook {
  _BruisesUntilNextRelease(super.inner, {required this.onAcquire})
    : super(onAttempt: -1);

  final int onAcquire;
  final Map<String, int> _fresh = {};
  String? _bruisedId;

  static const _bruise = <String, Object?>{'bruised': true};

  void _disarm() => _bruisedId = null;

  @override
  Future<ZfaIdempotencyRecord?> load(String requestId) async {
    final record = await _inner.load(requestId);
    if (_bruisedId == requestId && record != null) {
      return record.copyWith(partialOutput: _bruise);
    }
    return record;
  }

  @override
  Future<bool> tryAcquire(
    ZfaIdempotencyRecord record, {
    required int nowMillis,
  }) async {
    final incumbent = await _inner.load(record.requestId);
    final fresh = incumbent == null;
    final granted = await _inner.tryAcquire(record, nowMillis: nowMillis);
    if (fresh && granted) {
      final n = (_fresh[record.requestId] ?? 0) + 1;
      _fresh[record.requestId] = n;
      if (n == onAcquire) _bruisedId = record.requestId;
    } else {
      _disarm();
    }
    return granted;
  }

  @override
  Future<bool> renew({
    required String requestId,
    required String ownerId,
    required int newLeaseExpiresAtMillis,
  }) {
    _disarm();
    return super.renew(
      requestId: requestId,
      ownerId: ownerId,
      newLeaseExpiresAtMillis: newLeaseExpiresAtMillis,
    );
  }

  @override
  Future<void> commit(ZfaIdempotencyRecord record) {
    _disarm();
    return _inner.commit(record);
  }

  @override
  Future<void> release(String requestId, {required String ownerId}) {
    _disarm();
    return _inner.release(requestId, ownerId: ownerId);
  }

  @override
  Future<int> compactExpired({required int beforeMillis}) {
    _disarm();
    return _inner.compactExpired(beforeMillis: beforeMillis);
  }

  @override
  Future<bool?> intercept(
    ZfaIdempotencyRecord record,
    int nowMillis,
    ZfaIdempotencyRecord? incumbent,
  ) async => null;
}

/// Releases honestly, then answers ONE phantom read of the released id: the
/// inner store no longer holds the record, but the very next `load` of it is
/// served the record as it was. Pinned by the release test's `null` read
/// right after the matching release — the next read (after the re-acquire)
/// is honest again, so nothing else in the test can tell.
final class _PhantomReadsAfterRelease implements ZfaIdempotencyStorage {
  _PhantomReadsAfterRelease(this._inner);
  final InMemoryIdempotencyStorage _inner;

  ZfaIdempotencyRecord? _phantom;

  @override
  Future<ZfaIdempotencyRecord?> load(String requestId) async {
    final record = await _inner.load(requestId);
    if (record != null) return record;
    final phantom = _phantom;
    if (phantom != null && phantom.requestId == requestId) {
      _phantom = null;
      return phantom;
    }
    return null;
  }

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
    await _inner.release(requestId, ownerId: ownerId);
    if (existing != null &&
        existing.ownerId == ownerId &&
        existing.status == ZfaIdempotencyStatus.inFlight) {
      _phantom = existing;
    }
  }

  @override
  Future<int> compactExpired({required int beforeMillis}) =>
      _inner.compactExpired(beforeMillis: beforeMillis);
}

/// Reports ONE refused takeover probe as granted — without granting it. The
/// inner store still refuses (the incumbent is untouched), so every read
/// after the probe is honest and the probe's own verdict is the only lie.
/// Pinned by the release test's `expectFalse` at `lease - 1`.
final class _MisreportsOneRefusal extends _TakeoverAttemptHook {
  _MisreportsOneRefusal(super.inner, {required super.onAttempt});

  @override
  Future<bool?> intercept(
    ZfaIdempotencyRecord record,
    int nowMillis,
    ZfaIdempotencyRecord? incumbent,
  ) async {
    if (incumbent == null) return null;
    final granted = await _inner.tryAcquire(record, nowMillis: nowMillis);
    return granted ? null : true;
  }
}

/// Damages ONLY `partialOutput`, as a READ-VIEW: after a release is REFUSED
/// because the record is committed, `load` serves that id bruised until the
/// next `commit` or `compactExpired`. Pinned by the release test's
/// whole-record read of the seal right after the refused release; the clear
/// is anchored to the commit/compaction that follow that read, so with the
/// read deleted nothing later can observe the bruise.
final class _BruisesAfterRefusedRelease implements ZfaIdempotencyStorage {
  _BruisesAfterRefusedRelease(this._inner);
  final InMemoryIdempotencyStorage _inner;

  String? _bruisedId;

  static const _bruise = <String, Object?>{'bruised': true};

  @override
  Future<ZfaIdempotencyRecord?> load(String requestId) async {
    final record = await _inner.load(requestId);
    if (_bruisedId == requestId && record != null) {
      return record.copyWith(partialOutput: _bruise);
    }
    return record;
  }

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
  Future<void> commit(ZfaIdempotencyRecord record) {
    _bruisedId = null;
    return _inner.commit(record);
  }

  @override
  Future<void> release(String requestId, {required String ownerId}) async {
    final existing = await _inner.load(requestId);
    await _inner.release(requestId, ownerId: ownerId);
    if (existing != null && existing.status == ZfaIdempotencyStatus.committed) {
      _bruisedId = requestId;
    }
  }

  @override
  Future<int> compactExpired({required int beforeMillis}) {
    _bruisedId = null;
    return _inner.compactExpired(beforeMillis: beforeMillis);
  }
}

/// The [onCompact]-th compaction evicts NOTHING and reports the honest count;
/// every compaction AFTER it evicts NEWEST-first — the records completed
/// latest, up to the honest count. The count is always right and the store
/// always shrinks by it, so only a "which record is gone" read can tell.
/// Pinned by the release test's "the earlier seal is gone after the first
/// cutoff" read: with that read deleted, the first compaction's no-op and
/// the second's newest-first eviction leave every remaining read honest.
final class _EvictsNewestAfterALie extends _CompactHook {
  _EvictsNewestAfterALie(super.inner, {required super.onCompact});

  @override
  Future<int?> interceptCompact(
    int beforeMillis,
    List<ZfaIdempotencyRecord> committed,
  ) async =>
      committed.where((r) => (r.completedAtMillis ?? 0) < beforeMillis).length;

  @override
  Future<int> compactExpired({required int beforeMillis}) async {
    if (_compacts + 1 <= onCompact) {
      return super.compactExpired(beforeMillis: beforeMillis);
    }
    _compacts += 1;
    final committed = <ZfaIdempotencyRecord>[];
    for (final id in await _committedIds()) {
      final r = await _inner.load(id);
      if (r != null) committed.add(r);
    }
    final due =
        committed
            .where((r) => (r.completedAtMillis ?? 0) < beforeMillis)
            .toList()
          ..sort(
            (a, b) =>
                (b.completedAtMillis ?? 0).compareTo(a.completedAtMillis ?? 0),
          );
    // Exactly ONE eviction per later compaction, and it is the newest: the
    // count matches what an honest store that had already taken the oldest
    // would report, so only "which record is gone" can tell. A committed seal
    // is not removable through `release` (that is the contract the suite
    // pins), so the eviction re-stamps the victim under the cutoff and lets
    // the honest compaction take it.
    if (due.isEmpty) return 0;
    final victim = due.first;
    for (final r in due.skip(1)) {
      if ((r.completedAtMillis ?? 0) < beforeMillis) {
        await _inner.commit(r.copyWith(completedAtMillis: beforeMillis));
      }
    }
    await _inner.compactExpired(beforeMillis: beforeMillis + 1);
    await _inner.commit(victim.copyWith(completedAtMillis: beforeMillis));
    return 1;
  }
}

/// The [onCompact]-th compaction is FORGOTTEN: it reports the honest eviction
/// count but restores every record it evicted, so the store still holds them.
/// Earlier and later compactions are honest. Pinned by the release test's
/// "the seal is gone after the later cutoff" read.
final class _ForgetsOneCompaction extends _CompactHook {
  _ForgetsOneCompaction(super.inner, {required super.onCompact});

  @override
  Future<int?> interceptCompact(
    int beforeMillis,
    List<ZfaIdempotencyRecord> committed,
  ) async {
    if (_compacts != onCompact) return null;
    final evicted = await _inner.compactExpired(beforeMillis: beforeMillis);
    for (final r in committed) {
      if ((r.completedAtMillis ?? 0) < beforeMillis) {
        await _inner.commit(r);
      }
    }
    return evicted;
  }
}

/// The [onCompact]-th compaction reports the honest count and then quietly
/// RESTORES every seal it evicted: the last record is sealed again before any
/// later read, so only an observation that depends on the eviction having
/// REALLY happened — the evicted id accepting a fresh acquire — can tell.
/// Pinned by the compact test's final cutoff, which offers a fresh lease on
/// the evicted id.
final class _RestoresEvictedOnCompact extends _CompactHook {
  _RestoresEvictedOnCompact(super.inner, {required super.onCompact});

  @override
  Future<int?> interceptCompact(
    int beforeMillis,
    List<ZfaIdempotencyRecord> committed,
  ) async {
    final evicted = await _inner.compactExpired(beforeMillis: beforeMillis);
    for (final r in committed) {
      final at = r.completedAtMillis;
      if (at != null && at < beforeMillis) {
        await _inner.commit(r);
      }
    }
    return evicted;
  }
}

/// The [onCompact]-th compaction evicts honestly but OVER-REPORTS the count
/// by one. Every record read after it is honest, so only the count assertion
/// can tell. Pinned by the release test's `expectEqual(compact(…), 1)` on the
/// later cutoff.
final class _OverReportsOneCompaction extends _CompactHook {
  _OverReportsOneCompaction(super.inner, {required super.onCompact});

  @override
  Future<int?> interceptCompact(
    int beforeMillis,
    List<ZfaIdempotencyRecord> committed,
  ) async {
    if (_compacts != onCompact) return null;
    return await _inner.compactExpired(beforeMillis: beforeMillis) + 1;
  }
}

/// After a renewal, keeps gating on the PRE-renewal lease: the renewal is
/// reported granted and the record's lease moves, but the takeover gate still
/// opens at the old boundary. Pinned by the renew test's probe at the original
/// expiry against a lease renewed past it.
final class _GatesOnPreRenewalLease extends _TakeoverAttemptHook {
  _GatesOnPreRenewalLease(super.inner, {required super.onAttempt});

  final Map<String, int> _preRenewal = {};

  @override
  Future<bool> renew({
    required String requestId,
    required String ownerId,
    required int newLeaseExpiresAtMillis,
  }) async {
    final current = await _inner.load(requestId);
    final renewed = await _inner.renew(
      requestId: requestId,
      ownerId: ownerId,
      newLeaseExpiresAtMillis: newLeaseExpiresAtMillis,
    );
    if (renewed && current != null && !_preRenewal.containsKey(requestId)) {
      _preRenewal[requestId] = current.leaseExpiresAtMillis;
    }
    return renewed;
  }

  @override
  Future<bool?> intercept(
    ZfaIdempotencyRecord record,
    int nowMillis,
    ZfaIdempotencyRecord? incumbent,
  ) async {
    final stale = _preRenewal[record.requestId];
    if (stale == null || incumbent == null) return null;
    if (nowMillis < stale || nowMillis >= incumbent.leaseExpiresAtMillis) {
      return null;
    }
    return _inner.tryAcquire(record, nowMillis: incumbent.leaseExpiresAtMillis);
  }
}

/// Gates takeovers as though the clock ran 1000ms AHEAD, while storing and
/// loading records honestly. The stored lease is exact, so every whole-record
/// read passes; only the takeover boundary moves — a challenger is let in one
/// millisecond before the lease really expires. Pinned by the acquire test's
/// refused probe at `lease - 1`.
final class _GatesWithFastClock implements ZfaIdempotencyStorage {
  _GatesWithFastClock(this._inner);
  final InMemoryIdempotencyStorage _inner;
  final Map<String, ZfaIdempotencyRecord> _incumbent = {};

  @override
  Future<ZfaIdempotencyRecord?> load(String requestId) =>
      _inner.load(requestId);
  @override
  Future<bool> tryAcquire(
    ZfaIdempotencyRecord record, {
    required int nowMillis,
  }) async {
    final incumbent = _incumbent[record.requestId];
    // A fresh id, or one whose gate has already opened, is taken straight
    // through; otherwise the gate consults the discounted clock.
    final open =
        incumbent == null || incumbent.leaseExpiresAtMillis <= nowMillis + 1000;
    if (!open) return false;
    final acquired = await _inner.tryAcquire(
      record,
      nowMillis: incumbent?.leaseExpiresAtMillis ?? nowMillis,
    );
    if (acquired) _incumbent[record.requestId] = record;
    return acquired;
  }

  @override
  Future<bool> renew({
    required String requestId,
    required String ownerId,
    required int newLeaseExpiresAtMillis,
  }) async {
    final renewed = await _inner.renew(
      requestId: requestId,
      ownerId: ownerId,
      newLeaseExpiresAtMillis: newLeaseExpiresAtMillis,
    );
    if (renewed) {
      _incumbent.update(
        requestId,
        (r) => r.copyWith(leaseExpiresAtMillis: newLeaseExpiresAtMillis),
      );
    }
    return renewed;
  }

  @override
  Future<void> commit(ZfaIdempotencyRecord record) async {
    await _inner.commit(record);
    _incumbent[record.requestId] = record;
  }

  @override
  Future<void> release(String requestId, {required String ownerId}) async {
    await _inner.release(requestId, ownerId: ownerId);
    _incumbent.remove(requestId);
  }

  @override
  Future<int> compactExpired({required int beforeMillis}) async {
    final evicted = await _inner.compactExpired(beforeMillis: beforeMillis);
    if (evicted > 0) {
      for (final id in _incumbent.keys.toList()) {
        if (await _inner.load(id) == null) _incumbent.remove(id);
      }
    }
    return evicted;
  }
}

/// Gates takeovers as though the clock ran 1000ms BEHIND, while storing and
/// loading records honestly. A challenger is refused right up to and including
/// the instant the lease really expires. Pinned by the acquire test's granted
/// probe at the exact boundary.
final class _GatesWithSlowClock implements ZfaIdempotencyStorage {
  _GatesWithSlowClock(this._inner);
  final InMemoryIdempotencyStorage _inner;
  final Map<String, ZfaIdempotencyRecord> _incumbent = {};

  @override
  Future<ZfaIdempotencyRecord?> load(String requestId) =>
      _inner.load(requestId);
  @override
  Future<bool> tryAcquire(
    ZfaIdempotencyRecord record, {
    required int nowMillis,
  }) async {
    final incumbent = _incumbent[record.requestId];
    if (incumbent != null &&
        incumbent.leaseExpiresAtMillis > nowMillis - 1000) {
      return false;
    }
    final acquired = await _inner.tryAcquire(
      record,
      nowMillis: incumbent?.leaseExpiresAtMillis ?? nowMillis,
    );
    if (acquired) _incumbent[record.requestId] = record;
    return acquired;
  }

  @override
  Future<bool> renew({
    required String requestId,
    required String ownerId,
    required int newLeaseExpiresAtMillis,
  }) async {
    final renewed = await _inner.renew(
      requestId: requestId,
      ownerId: ownerId,
      newLeaseExpiresAtMillis: newLeaseExpiresAtMillis,
    );
    if (renewed) {
      _incumbent.update(
        requestId,
        (r) => r.copyWith(leaseExpiresAtMillis: newLeaseExpiresAtMillis),
      );
    }
    return renewed;
  }

  @override
  Future<void> commit(ZfaIdempotencyRecord record) async {
    await _inner.commit(record);
    _incumbent[record.requestId] = record;
  }

  @override
  Future<void> release(String requestId, {required String ownerId}) async {
    await _inner.release(requestId, ownerId: ownerId);
    _incumbent.remove(requestId);
  }

  @override
  Future<int> compactExpired({required int beforeMillis}) async {
    final evicted = await _inner.compactExpired(beforeMillis: beforeMillis);
    if (evicted > 0) {
      for (final id in _incumbent.keys.toList()) {
        if (await _inner.load(id) == null) _incumbent.remove(id);
      }
    }
    return evicted;
  }
}

/// Serves a pre-seeded entry from a never-written outbox — a stale queue the
/// backend failed to isolate per store. Pinned by the enqueue test's
/// `expectEmpty(readPending())` on a fresh store.
final class _SeededOutbox implements ZfaOutboxStorage {
  _SeededOutbox(this._inner);
  final InMemoryOutboxStorage _inner;

  static final ZfaOutboxEntry _seed = ZfaOutboxEntry.fromTrusted(
    entryId: 'outseed',
    entityType: 'Order',
    entityKeyWire: const <String, Object?>{'id': 'ordseed'},
    requestId: 'reqseed',
    patchWire: const <String, Object?>{'status': 'seeded'},
    createdAtMillis: 0,
    attemptCount: 0,
  );

  @override
  Future<void> enqueue(ZfaOutboxEntry entry) => _inner.enqueue(entry);
  @override
  Future<List<ZfaOutboxEntry>> readPending() async => <ZfaOutboxEntry>[
    _seed,
    ...await _inner.readPending(),
  ];
  @override
  Future<void> markDelivered(String entryId) => _inner.markDelivered(entryId);
  @override
  Future<void> upsert(ZfaOutboxEntry entry) => _inner.upsert(entry);
  @override
  Future<ZfaOutboxEntry?> findByKey(
    String entityType,
    Map<String, Object?> entityKeyWire,
  ) => _inner.findByKey(entityType, entityKeyWire);
  @override
  Future<List<ZfaOutboxEntry>> readDue(int nowMillis, {int? limit}) =>
      _inner.readDue(nowMillis, limit: limit);
  @override
  Future<void> stampAttempt(
    Iterable<String> entryIds, {
    required int attemptDelta,
    required int nextRetryAtMillis,
    required String lastError,
  }) => _inner.stampAttempt(
    entryIds,
    attemptDelta: attemptDelta,
    nextRetryAtMillis: nextRetryAtMillis,
    lastError: lastError,
  );
  @override
  Future<void> compactDelivered() => _inner.compactDelivered();
  @override
  Future<String?> loadCursor() => _inner.loadCursor();
  @override
  Future<void> saveCursor(String cursor) => _inner.saveCursor(cursor);
  @override
  Future<void> clearCursor() => _inner.clearCursor();
}

/// Serves one stale entry from a never-written outbox, and behaves normally
/// from the first write on. Unlike [_SeededOutbox] the phantom is gone by the
/// time the suite reads the entries it enqueued, so the fresh-store
/// `expectEmpty(readPending())` is the only assertion that can reject it.
final class _SeedsFreshOutbox implements ZfaOutboxStorage {
  _SeedsFreshOutbox(this._inner);
  final InMemoryOutboxStorage _inner;
  var _written = false;

  static final ZfaOutboxEntry _seed = ZfaOutboxEntry.fromTrusted(
    entryId: 'outfreshseed',
    entityType: 'Order',
    entityKeyWire: const <String, Object?>{'id': 'ordfreshseed'},
    requestId: 'reqfreshseed',
    patchWire: const <String, Object?>{'status': 'seeded'},
    createdAtMillis: 0,
    attemptCount: 0,
  );

  @override
  Future<void> enqueue(ZfaOutboxEntry entry) {
    _written = true;
    return _inner.enqueue(entry);
  }

  @override
  Future<void> upsert(ZfaOutboxEntry entry) {
    _written = true;
    return _inner.upsert(entry);
  }

  @override
  Future<ZfaOutboxEntry?> findByKey(
    String entityType,
    Map<String, Object?> entityKeyWire,
  ) => _inner.findByKey(entityType, entityKeyWire);

  @override
  Future<List<ZfaOutboxEntry>> readDue(int nowMillis, {int? limit}) =>
      _inner.readDue(nowMillis, limit: limit);

  @override
  Future<void> stampAttempt(
    Iterable<String> entryIds, {
    required int attemptDelta,
    required int nextRetryAtMillis,
    required String lastError,
  }) => _inner.stampAttempt(
    entryIds,
    attemptDelta: attemptDelta,
    nextRetryAtMillis: nextRetryAtMillis,
    lastError: lastError,
  );

  @override
  Future<List<ZfaOutboxEntry>> readPending() async => _written
      ? _inner.readPending()
      : <ZfaOutboxEntry>[_seed, ...await _inner.readPending()];
  @override
  Future<void> markDelivered(String entryId) => _inner.markDelivered(entryId);
  @override
  Future<void> compactDelivered() => _inner.compactDelivered();
  @override
  Future<String?> loadCursor() => _inner.loadCursor();
  @override
  Future<void> saveCursor(String cursor) => _inner.saveCursor(cursor);
  @override
  Future<void> clearCursor() => _inner.clearCursor();
}

// ---------------------------------------------------------------------------
// ZfaStoreAdapter
// ---------------------------------------------------------------------------

Product _product(int seed) =>
    Product(id: 'p-$seed', name: 'product-$seed', price: seed + 0.5);

ZorphyPatch<Product> _productPatch(Product entity) =>
    ProductPatch(<String, Object?>{'name': '${entity.name}-patched'});

ZorphyFilter<Product> _productFilter(Product entity) =>
    ProductFields.id.equals(entity.id);

/// The one clause a [_BrokenStoreAdapter] breaks.
enum _StoreBreak {
  readAbsentAsPresent,
  readFails,
  readAllEmpty,
  patchUnchanged,
  casIgnoresPredicate,
  casAnswersCurrent,
  casFabricatesCurrent,
  casDeletesOnRefusal,
  casSwallowsCallbackError,
  casRefusesWithWrongCode,
  casWritesReplacementOnRefusal,
  casAnswersOkForUnaddressable,
  deleteKeeps,
  batchKeepsWrites,
  batchRewritesFailure,
  batchAfterDisposeThrowsRaw,
  loadEmpty,
  queryIgnoresFilter,
  watchInitialMissing,
  watchIgnoresFilter,
  watchQueryNeverCompletesOnDisposed,
  batchThrowsAfterDispose,
}

/// A [ZfaStoreAdapter] that delegates to a correct in-memory adapter and breaks
/// exactly one clause named by [_breakage].
final class _BrokenStoreAdapter<T extends ZorphyEntityBase<Object?>>
    implements ZfaStoreAdapter<T> {
  _BrokenStoreAdapter(this._inner, this._breakage, this._sample);

  final ZfaStoreAdapter<T> _inner;
  final _StoreBreak _breakage;
  final T Function() _sample;
  bool _disposed = false;

  @override
  ZorphyEntityDescriptor<T> get descriptor => _inner.descriptor;

  @override
  Future<Result<T?, AppFailure>> read(Object key) async {
    if (_breakage == _StoreBreak.readFails) {
      return Result<T?, AppFailure>.err(
        AppFailure.storage(message: 'read refused'),
      );
    }
    final result = await _inner.read(key);
    if (_breakage == _StoreBreak.readAbsentAsPresent) {
      return result.map((value) => value ?? _sample());
    }
    return result;
  }

  @override
  Future<Result<List<T>, AppFailure>> readAll() async {
    if (_breakage == _StoreBreak.readAllEmpty) {
      return Result<List<T>, AppFailure>.ok(<T>[]);
    }
    return _inner.readAll();
  }

  @override
  Future<Result<T, AppFailure>> decode(
    Map<String, Object?> raw, {
    ZfaComputePool? computePool,
  }) => _inner.decode(raw, computePool: computePool);

  @override
  Future<Result<T, AppFailure>> upsert(T entity) => _inner.upsert(entity);

  @override
  Future<Result<T, AppFailure>> patch(Object key, ZorphyPatch<T> patch) async {
    if (_breakage == _StoreBreak.patchUnchanged) {
      final result = await _inner.read(key);
      return result.map((value) => value as T);
    }
    return _inner.patch(key, patch);
  }

  @override
  Future<Result<T?, AppFailure>> compareAndSet(
    Object key,
    bool Function(T? current) predicate,
    T Function(T? current) next,
  ) async {
    switch (_breakage) {
      case _StoreBreak.casIgnoresPredicate:
        final current = (await _inner.read(key)).valueOrNull;
        return _inner.upsert(next(current));
      case _StoreBreak.casAnswersCurrent:
        final current = (await _inner.read(key)).valueOrNull;
        if (predicate(current)) await _inner.upsert(next(current));
        return Result<T?, AppFailure>.ok(current);
      case _StoreBreak.casFabricatesCurrent:
        return _inner.compareAndSet(
          key,
          predicate,
          (current) => next(_sample()),
        );
      case _StoreBreak.casDeletesOnRefusal:
        final current = (await _inner.read(key)).valueOrNull;
        if (predicate(current)) {
          return _inner.compareAndSet(key, (_) => true, next);
        }
        await _inner.delete(key);
        return Result<T?, AppFailure>.ok(null);
      case _StoreBreak.casSwallowsCallbackError:
        final current = (await _inner.read(key)).valueOrNull;
        try {
          if (!predicate(current)) return Result<T?, AppFailure>.ok(current);
          return await _inner.upsert(next(current));
        } on Object {
          return Result<T?, AppFailure>.ok(current);
        }
      case _StoreBreak.casRefusesWithWrongCode:
        final result = await _inner.compareAndSet(key, predicate, next);
        if (result.errorOrNull?.code != 'store.cas.key') return result;
        return Result<T?, AppFailure>.err(
          AppFailure.storage(
            message: 'compareAndSet refused with the wrong code',
            code: 'store.cas.other',
          ),
        );
      case _StoreBreak.casWritesReplacementOnRefusal:
        final current = (await _inner.read(key)).valueOrNull;
        final result = await _inner.compareAndSet(key, predicate, next);
        if (result.errorOrNull?.code == 'store.cas.key') {
          await _inner.upsert(next(current));
        }
        return result;
      case _StoreBreak.casAnswersOkForUnaddressable:
        final result = await _inner.compareAndSet(key, predicate, next);
        if (result.errorOrNull?.code == 'store.cas.unsupported') {
          return Result<T?, AppFailure>.ok(null);
        }
        return result;
      default:
        return _inner.compareAndSet(key, predicate, next);
    }
  }

  @override
  Future<Result<bool, AppFailure>> delete(Object key) async {
    if (_breakage == _StoreBreak.deleteKeeps) {
      return Result<bool, AppFailure>.ok(true);
    }
    return _inner.delete(key);
  }

  /// The single-entity breakages cannot be injected through a batch:
  /// [ZfaStoreBatch] is final and its operations are not interposable, so
  /// [patchUnchanged] / [deleteKeeps] are invisible here. The batch clause is
  /// broken by [_StoreBreak.batchKeepsWrites] instead, which commits the staged
  /// set before the callback's throw escapes.
  @override
  Future<Result<ZfaStoreMutation, AppFailure>> batch(
    void Function(ZfaStoreBatch batch) mutations,
  ) async {
    if (_breakage == _StoreBreak.batchAfterDisposeThrowsRaw && _disposed) {
      throw Exception('batch after dispose threw raw by the broken backend');
    }
    if (_breakage == _StoreBreak.batchThrowsAfterDispose && _disposed) {
      throw const FormatException('batch after dispose');
    }
    if (_breakage == _StoreBreak.batchRewritesFailure) {
      final result = await _inner.batch(mutations);
      return result.isErr
          ? Result<ZfaStoreMutation, AppFailure>.err(
              AppFailure.storage(message: 'rewritten by the backend'),
            )
          : result;
    }
    if (_breakage != _StoreBreak.batchKeepsWrites) {
      return _inner.batch(mutations);
    }
    return _inner.batch((batch) {
      try {
        mutations(batch);
      } on Object {
        batch.commit();
        rethrow;
      }
    });
  }

  @override
  Future<Result<List<T>, AppFailure>> load() async {
    if (_breakage == _StoreBreak.loadEmpty) {
      return Result<List<T>, AppFailure>.ok(<T>[]);
    }
    return _inner.load();
  }

  @override
  ZfaQuery<T> query({ZorphyFilter<T>? where}) {
    if (_breakage == _StoreBreak.queryIgnoresFilter) {
      return _inner.query();
    }
    return _inner.query(where: where);
  }

  @override
  Stream<List<T>> watch({ZorphyFilter<T>? where}) {
    if (_breakage == _StoreBreak.watchInitialMissing) {
      return _inner.watch(where: where).skip(1);
    }
    if (_breakage == _StoreBreak.watchIgnoresFilter) {
      return _inner.watch();
    }
    return _inner.watch(where: where);
  }

  @override
  Stream<List<T>> watchQuery(
    ZfaQuery<T> query, {
    Duration debounce = Duration.zero,
  }) {
    if (_breakage == _StoreBreak.watchQueryNeverCompletesOnDisposed &&
        _disposed) {
      return Stream<List<T>>.multi((_) {});
    }
    return _inner.watchQuery(query, debounce: debounce);
  }

  @override
  Future<void> dispose() async {
    _disposed = true;
    await _inner.dispose();
  }
}
