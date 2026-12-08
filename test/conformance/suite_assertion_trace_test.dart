import 'dart:async';

import 'package:test/test.dart';
import 'package:zuraffa_core/durable.dart';
import 'package:zuraffa_core/testing.dart';

/// A harness that runs every registered body inline and records, IN ORDER,
/// every assertion the suite makes — as a string of the form
/// `method(actual | expected)`.
///
/// The suites are test *libraries*: against a correct backend a deleted or
/// reordered assertion still passes, so "nothing failed" proves nothing about
/// whether the suite actually asserted anything. Recording the assertions and
/// pinning the exact sequence makes each one observable: removing an assertion
/// shortens the trace, a changed literal alters it, and a swapped argument
/// pair reorders it. This is the assertion-strength evidence the scenario
/// suites alone cannot carry (issue #105, ported from closed PR #103's
/// `suite_assertion_trace_test.dart` onto dev.7's async record-based seams).
///
/// The pins below are therefore intentionally brittle, and their churn is
/// expected rather than a regression: adding, removing, reordering or
/// re-wording one assertion in a suite reddens that suite's pinned trace, and
/// the remedy is to re-pin the trace in the same change. A future editor
/// treating such a red as breakage would be reverting the very property these
/// pins exist to hold (issue #132).
final class _TraceHarness {
  final trace = <String>[];
  final failures = <String>[];

  late final ZfaConformanceHarness harness = ZfaConformanceHarness(
    group: (_, body) => body(),
    test: (description, body) => _bodies.add((description, body)),
    expectEqual: (actual, expected, {reason}) {
      trace.add('equal(${_fmt(actual)} | ${_fmt(expected)})');
      if (!_deepEquals(actual, expected)) {
        throw TestFailure(
          'expected ${_fmt(expected)} but got ${_fmt(actual)}'
          '${reason == null ? '' : ' — $reason'}',
        );
      }
    },
    fail: (message) {
      // A `fail(...)` row is not always a defect in the suite under test:
      // `ZfaConformanceHarness.expectNotNull` records a `fail('Expected a
      // non-null value…')` entry on the null path. A future editor reading an
      // extra `fail(...)` row in a pinned trace should not treat it as a bug —
      // it is the documented null-path signature.
      trace.add('fail(${_fmt(message)})');
      throw TestFailure(message);
    },
  );

  final _bodies = <(String, FutureOr<void> Function())>[];

  /// Runs [suite], then executes every registered body, recording failures.
  Future<void> run(void Function() suite) async {
    suite();
    for (final (description, body) in _bodies) {
      try {
        await body();
      } on Object catch (error) {
        failures.add('$description: $error');
      }
    }
  }

  /// Structural equality, the same relation `package:test`'s `expect` applies:
  /// two separately-built empty lists are equal.
  static bool _deepEquals(Object? a, Object? b) => equals(b).matches(a, {});

  static String _fmt(Object? value) {
    if (value == null) return 'null';
    if (value is String) return "'$value'";
    if (value is bool || value is int || value is double) return '$value';
    if (value is Set) {
      final items = value.map(_fmt).toList()..sort();
      return '{${items.join(',')}}';
    }
    if (value is List) return '[${value.map(_fmt).join(',')}]';
    if (value is Map) {
      final entries =
          value.entries
              .map((entry) => '${_fmt(entry.key)}:${_fmt(entry.value)}')
              .toList()
            ..sort();
      return '{${entries.join(',')}}';
    }
    if (value is DateTime) return 'dt(${value.millisecondsSinceEpoch})';
    if (value is ZfaTaskRecord) return 'task(${value.taskId})';
    if (value is ZfaTaskCheckpoint) {
      return 'cp(${value.taskId},${value.phaseName},${value.status.name})';
    }
    if (value is ZfaIdempotencyRecord) {
      return 'idem(${value.requestId},${value.status.name})';
    }
    if (value is ZfaWalRecord) {
      return 'wal(${value.sequence},${value.status.name})';
    }
    if (value is ZfaOutboxEntry) return 'out(${value.entryId})';
    return '$value';
  }
}

void main() {
  group('the suites assert what they claim, in order', () {
    test('task suite: every assertion is present and ordered', () async {
      final harness = _TraceHarness();
      await harness.run(
        () => runTaskStorageConformanceSuite<InMemoryTaskStorage>(
          harness: harness.harness,
          createBackingStore: () async => InMemoryTaskStorage(),
          openHandle: (storage) async => storage,
          closeHandle: (_) async {},
        ),
      );
      expect(harness.failures, isEmpty);
      expect(harness.trace, const <String>[
        'equal(null | null)',
        'equal([] | [])',
        'equal([] | [])',
        "equal('CheckoutOrder:ord1' | 'CheckoutOrder:ord1')",
        'equal(1 | 1)',
        'equal(task(CheckoutOrder:ord1) | task(CheckoutOrder:ord1))',
        'equal(task(CheckoutOrder:ord1) | task(CheckoutOrder:ord1))',
        'equal(1 | 1)',
        'equal([task(CheckoutOrder:ord1)] | [task(CheckoutOrder:ord1)])',
        'equal(task(CheckoutOrder:ord1) | task(CheckoutOrder:ord1))',
        'equal([] | [])',
        "equal({'Task:aborting','Task:running'} | {'Task:aborting','Task:running'})",
        'equal(cp(FulfillOrder:ord42,reserve_inventory,pending) | cp(FulfillOrder:ord42,reserve_inventory,pending))',
        'equal(ZfaCheckpointStatus.committed | ZfaCheckpointStatus.committed)',
        "equal({'reservationId':'res42'} | {'reservationId':'res42'})",
        "equal({'receiptId':'rcpt42'} | {'receiptId':'rcpt42'})",
        'equal(cp(FulfillOrder:ord42,reserve_inventory,committed) | cp(FulfillOrder:ord42,reserve_inventory,committed))',
        'equal(cp(FulfillOrder:ord42,capture_payment,committed) | cp(FulfillOrder:ord42,capture_payment,committed))',
        'equal(null | null)',
        'equal([] | [])',
        'equal(null | null)',
        'equal([] | [])',
        'equal(1 | 1)',
        'equal(1 | 1)',
        'equal(task(job3) | task(job3))',
        'equal([cp(job3,step_1,committed)] | [cp(job3,step_1,committed)])',
        'equal(task(jobrunning) | task(jobrunning))',
        'equal(1 | 1)',
        'equal([cp(MemoTask:1,memo,committed)] | [cp(MemoTask:1,memo,committed)])',
        'equal(task(ReopenTask:1) | task(ReopenTask:1))',
        'equal(cp(ReopenTask:1,p1,committed) | cp(ReopenTask:1,p1,committed))',
      ]);
    });

    test('idempotency suite: every assertion is present and ordered', () async {
      final harness = _TraceHarness();
      await harness.run(
        () => runIdempotencyStorageConformanceSuite<InMemoryIdempotencyStorage>(
          harness: harness.harness,
          createBackingStore: () async => InMemoryIdempotencyStorage(),
          openHandle: (storage) async => storage,
          closeHandle: (_) async {},
        ),
      );
      expect(harness.failures, isEmpty);
      expect(harness.trace, const <String>[
        'equal(null | null)',
        'equal(true | true)',
        'equal(idem(req1,inFlight) | idem(req1,inFlight))',
        'equal(false | false)',
        'equal(true | true)',
        'equal(true | true)',
        'equal(true | true)',
        'equal(false | false)',
        'equal(idem(reqsafe,inFlight) | idem(reqsafe,inFlight))',
        'equal(true | true)',
        'equal(idem(reqsafe,inFlight) | idem(reqsafe,inFlight))',
        'equal(false | false)',
        'equal(idem(reqsafe,inFlight) | idem(reqsafe,inFlight))',
        'equal(true | true)',
        'equal(true | true)',
        'equal(true | true)',
        'equal(idem(requnsafe,inFlight) | idem(requnsafe,inFlight))',
        'equal(false | false)',
        'equal(idem(requnsafe,inFlight) | idem(requnsafe,inFlight))',
        'equal(true | true)',
        'equal(idem(requnsafe,inFlight) | idem(requnsafe,inFlight))',
        'equal(false | false)',
        'equal(true | true)',
        'equal(idem(reqrenew,inFlight) | idem(reqrenew,inFlight))',
        'equal(false | false)',
        'equal(idem(reqrenew,inFlight) | idem(reqrenew,inFlight))',
        'equal(false | false)',
        'equal(idem(reqrenew,inFlight) | idem(reqrenew,inFlight))',
        'equal(true | true)',
        'equal(idem(reqrenew,inFlight) | idem(reqrenew,inFlight))',
        'equal(false | false)',
        'equal(false | false)',
        'equal(idem(reqrenew,inFlight) | idem(reqrenew,inFlight))',
        'equal(true | true)',
        'equal(idem(reqrenew,inFlight) | idem(reqrenew,inFlight))',
        'equal(true | true)',
        'equal(idem(reqrenew,committed) | idem(reqrenew,committed))',
        'equal(false | false)',
        'equal(idem(reqrenew,committed) | idem(reqrenew,committed))',
        'equal(false | false)',
        'equal(idem(reqrenew,committed) | idem(reqrenew,committed))',
        'equal(1 | 1)',
        'equal(null | null)',
        'equal(idem(reqrenew,committed) | idem(reqrenew,committed))',
        'equal(1 | 1)',
        'equal(null | null)',
        'equal(true | true)',
        'equal(idem(reqrel,inFlight) | idem(reqrel,inFlight))',
        'equal(idem(reqrel,inFlight) | idem(reqrel,inFlight))',
        'equal(null | null)',
        'equal(true | true)',
        'equal(idem(reqrel,inFlight) | idem(reqrel,inFlight))',
        'equal(false | false)',
        'equal(idem(reqrel,inFlight) | idem(reqrel,inFlight))',
        'equal(true | true)',
        'equal(idem(reqrel,inFlight) | idem(reqrel,inFlight))',
        'equal(idem(reqsealed,committed) | idem(reqsealed,committed))',
        'equal(1 | 1)',
        'equal(null | null)',
        'equal(idem(reqsealed,committed) | idem(reqsealed,committed))',
        'equal(1 | 1)',
        'equal(null | null)',
        'equal(true | true)',
        'equal([0,true] | [0,true])',
        'equal([1,null,true] | [1,null,true])',
        'equal([0,true] | [0,true])',
        'equal([1,null,true] | [1,null,true])',
        'equal([idem(activeinflight,inFlight),true,600] | [idem(activeinflight,inFlight),true,600])',
        'equal(idem(reopencommitted,committed) | idem(reopencommitted,committed))',
        'equal(true | true)',
        'equal(true | true)',
        'equal([true,false] | [true,false])',
        'equal(idem(reopencommitted,committed) | idem(reopencommitted,committed))',
        'equal(idem(reopenfenced,inFlight) | idem(reopenfenced,inFlight))',
        'equal(false | false)',
      ]);
    });

    test('journal suite: every assertion is present and ordered', () async {
      final harness = _TraceHarness();
      await harness.run(
        () => runJournalStorageConformanceSuite<InMemoryJournalStorage>(
          harness: harness.harness,
          createBackingStore: () async => InMemoryJournalStorage(),
          openHandle: (storage) async => storage,
          closeHandle: (_) async {},
        ),
      );
      expect(harness.failures, isEmpty);
      expect(harness.trace, const <String>[
        'equal(0 | 0)',
        'equal([] | [])',
        'equal([] | [])',
        'equal(3 | 3)',
        'equal(3 | 3)',
        'equal([wal(1,pending),wal(2,pending),wal(3,pending)] | [wal(1,pending),wal(2,pending),wal(3,pending)])',
        'equal([wal(1,pending),wal(2,pending),wal(3,pending)] | [wal(1,pending),wal(2,pending),wal(3,pending)])',
        'equal([2,3] | [2,3])',
        'equal([wal(1,committed),wal(2,pending),wal(3,pending)] | [wal(1,committed),wal(2,pending),wal(3,pending)])',
        'equal([wal(3,pending)] | [wal(3,pending)])',
        'equal([wal(2,pending)] | [wal(2,pending)])',
        'equal([ZfaWalStatus.committed,ZfaWalStatus.pending] | [ZfaWalStatus.committed,ZfaWalStatus.pending])',
        'equal([wal(2,pending)] | [wal(2,pending)])',
        'equal(3 | 3)',
        'equal([wal(2,pending),wal(3,pending)] | [wal(2,pending),wal(3,pending)])',
        'equal(7 | 7)',
        'equal(wal(7,pending) | wal(7,pending))',
        'equal([wal(7,pending)] | [wal(7,pending)])',
      ]);
    });

    test('outbox suite: every assertion is present and ordered', () async {
      final harness = _TraceHarness();
      await harness.run(
        () => runOutboxStorageConformanceSuite<InMemoryOutboxStorage>(
          harness: harness.harness,
          createBackingStore: () async => InMemoryOutboxStorage(),
          openHandle: (storage) async => storage,
          closeHandle: (_) async {},
        ),
      );
      expect(harness.failures, isEmpty);
      expect(harness.trace, const <String>[
        'equal([] | [])',
        'equal([out(out1),out(out2)] | [out(out1),out(out2)])',
        'equal([out(out2)] | [out(out2)])',
        'equal([out(out2)] | [out(out2)])',
        'equal([out(outmerged)] | [out(outmerged)])',
        'equal([out(outdelivered),out(outpending)] | [out(outdelivered),out(outpending)])',
        'equal([out(outpending)] | [out(outpending)])',
        'equal([out(outpending)] | [out(outpending)])',
        'equal([out(outpending)] | [out(outpending)])',
      ]);
    });
  });

  test('a removed assertion is detected: the trace is one entry shorter', () {
    final harness = _TraceHarness();
    harness.run(
      () => harness.harness.test('noop', () {
        harness.harness.expectEqual(1, 1);
      }),
    );
    expect(harness.trace, const <String>['equal(1 | 1)']);
    expect(harness.failures, isEmpty);
  });

  test('a mismatched assertion surfaces as a recorded failure', () {
    final harness = _TraceHarness();
    harness.run(
      () => harness.harness.test('mismatch', () {
        harness.harness.expectEqual(1, 2);
      }),
    );
    expect(harness.trace, const <String>['equal(1 | 2)']);
    expect(harness.failures, hasLength(1));
  });
}
