import 'dart:async';

import 'package:test/test.dart';
import 'package:zuraffa_core/durable.dart';
import 'package:zuraffa_core/testing.dart';

/// Meta-test for the outbox storage conformance suite.
///
/// A conformance suite is only real if a broken backend is rejected: a suite
/// of vacuous checks is equally green, and a backend that passes every clause
/// is a clause the suite does not assert. This test runs the whole suite
/// through a recording harness against (a) the reference backend, which every
/// case must accept, and (b) a backend that drops an entry's idempotency key
/// (`requestId`), which must be rejected with `TestFailure` on the clause that
/// pins it.
///
/// The broken adapter is the negative half of the suite in the same shape the
/// storage conformance negative tests use: one wrapper that breaks exactly one
/// contract clause — here, the write path drops the key a re-delivered entry
/// carries so the receiver cannot recognise it.
///
/// The recording harness delegates registration and assertion to `package:test`
/// but runs each case itself and records which cases rejected, so one caller
/// can execute a whole suite and collect every rejection without the first
/// aborting the run. `ZfaConformanceHarness` is `final` (the kernel's
/// sealed-by-default rule), so it is constructed here, never implemented.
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
    fail: (message) => throw TestFailure(message),
  );

  int get registeredCount => _tests.length;

  /// The names of the suite cases that rejected, executed one by one.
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

/// The outbox suite's case that pins the stored entry whole, `requestId`
/// included — the clause dropping the idempotency key breaks.
const String _outboxEnqueue =
    'ZfaOutboxStorage conformance suite enqueues pending entries in FIFO '
    'order, upserts by key, marks delivered, and compacts delivered';

/// The number of cases the outbox suite registers. Pinned on the control run
/// so the recorder cannot pass vacuously by registering nothing.
const int _outboxCaseCount = 6;

/// The outbox backend that drops an entry's idempotency key.
///
/// `requestId` is the idempotency key a re-delivered entry carries so the
/// receiver recognises it; persisting it emptied is the key dropped. The only
/// deviation from a correct backend is on write: the key is not stored.
final class _DropsIdempotencyKey implements ZfaOutboxStorage {
  _DropsIdempotencyKey(this._inner);
  final InMemoryOutboxStorage _inner;

  @override
  Future<void> enqueue(ZfaOutboxEntry entry) =>
      _inner.enqueue(entry.copyWith(requestId: ''));

  @override
  Future<void> upsert(ZfaOutboxEntry entry) =>
      _inner.upsert(entry.copyWith(requestId: ''));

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

void main() {
  test('conformance suite passes against valid InMemoryOutbox and fails when '
      'adapter drops idempotency key', () async {
    // Control: the reference backend is accepted by every registered case, so
    // the recorder itself is not spuriously rejecting and the rejection below
    // is attributable to the broken clause and not to the harness. The case
    // count is pinned so the control cannot pass vacuously by registering
    // nothing.
    final control = _SuiteRecorder();
    runOutboxStorageConformanceSuite<InMemoryOutboxStorage>(
      harness: control.harness,
      createBackingStore: () async => InMemoryOutboxStorage(),
      openHandle: (inner) async => inner,
      closeHandle: (_) async {},
    );
    expect(control.registeredCount, _outboxCaseCount);
    final controlFailures = await control.failures();
    expect(
      controlFailures,
      isEmpty,
      reason: 'the suite rejected the valid InMemoryOutboxStorage',
    );

    // Meta-RED: the adapter that drops the idempotency key is rejected — the
    // conformance helper threw `TestFailure` on the clause that pins it. The
    // key is part of the stored entry the suite compares whole, so dropping it
    // on the write path cannot survive a whole-record comparison.
    final broken = _SuiteRecorder();
    runOutboxStorageConformanceSuite<InMemoryOutboxStorage>(
      harness: broken.harness,
      createBackingStore: () async => InMemoryOutboxStorage(),
      openHandle: (inner) async => _DropsIdempotencyKey(inner),
      closeHandle: (_) async {},
    );
    expect(broken.registeredCount, _outboxCaseCount);
    final brokenFailures = await broken.failures();
    expect(
      brokenFailures,
      contains(_outboxEnqueue),
      reason:
          'the suite ACCEPTED a backend that drops an entry\'s idempotency '
          'key in "$_outboxEnqueue" — the clause it breaks is not asserted there',
    );
    expect(
      brokenFailures,
      isNotEmpty,
      reason:
          'the suite ACCEPTED a backend that drops an entry\'s idempotency '
          'key — the suite has no teeth',
    );
  });
}
