import 'dart:async';

import 'package:test/test.dart';
import 'package:zuraffa_core/durable.dart';
import 'package:zuraffa_core/testing.dart';

import 'support.dart';

/// A harness that runs every registered body inline and records, IN ORDER,
/// every assertion the suite makes — as a string of the form
/// `method(actual | expected)`.
///
/// The suites are test *libraries*: against a correct backend a deleted or
/// reordered assertion still passes, so "nothing failed" proves nothing about
/// whether the suite actually asserted anything. Recording the assertions and
/// pinning the exact sequence makes each one observable: removing an assertion
/// shortens the trace, a changed literal alters it, and a swapped argument
/// pair reorders it.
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
      // non-null value…')` entry AND a following `equal(true | true)` on the
      // null path, while the happy path records only `equal(true | true)` (see
      // `lib/src/testing/storage_conformance_suites.dart`). A future editor
      // reading an extra `fail(...)` row in a pinned trace should not treat it
      // as a bug — it is the documented null-path signature.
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

  /// Structural equality, the same relation `package:test`'s `expect`
  /// applies: two separately-built empty lists are equal.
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
    if (value is ZfaWalRecord) {
      return 'wal(${value.sequence},${value.status.name})';
    }
    return '$value';
  }
}

void main() {
  group('the suites assert what they claim, in order', () {
    test('idempotency suite: every assertion is present and ordered', () async {
      final harness = _TraceHarness();
      await harness.run(
        () => runIdempotencyStorageConformanceSuite<void>(
          harness: harness.harness,
          openHandle: InMemoryZfaIdempotencyStorage.new,
        ),
      );
      expect(harness.failures, isEmpty);
      expect(harness.trace, const <String>[
        'equal(null | null)',
        'equal([] | [])',
        'equal(true | true)',
        'equal(\'req-1\' | \'req-1\')',
        'equal(ZfaIdempotencyState.inFlight | ZfaIdempotencyState.inFlight)',
        'equal(true | true)',
        'equal(\'worker-1\' | \'worker-1\')',
        'equal(dt(1767268800000) | dt(1767268800000))',
        'equal(null | null)',
        'equal(true | true)',
        'equal(ZfaIdempotencyState.committed | ZfaIdempotencyState.committed)',
        'equal(null | null)',
        'equal(null | null)',
        'equal({\'ok\':true} | {\'ok\':true})',
        'equal([\'req-1\'] | [\'req-1\'])',
        'equal(true | true)',
        'equal({\'req-1\',\'req-2\'} | {\'req-1\',\'req-2\'})',
        'equal(null | null)',
        'equal({\'req-2\'} | {\'req-2\'})',
        'equal({\'req-2\'} | {\'req-2\'})',
        'equal(true | true)',
        'equal({\'a\',\'b\',\'c\'} | {\'a\',\'b\',\'c\'})',
      ]);
    });

    test('journal suite: every assertion is present and ordered', () async {
      final harness = _TraceHarness();
      await harness.run(
        () => runJournalStorageConformanceSuite<void>(
          harness: harness.harness,
          openHandle: InMemoryZfaJournalStorage.new,
        ),
      );
      expect(harness.failures, isEmpty);
      expect(harness.trace, const <String>[
        'equal(-1 | -1)',
        'equal(null | null)',
        'equal([] | [])',
        'equal([] | [])',
        'equal(0 | 0)',
        'equal(1 | 1)',
        'equal(wal(0,pending) | wal(0,pending))',
        'equal(wal(1,pending) | wal(1,pending))',
        'equal(\'Intent#0\' | \'Intent#0\')',
        'equal(\'digest-0\' | \'digest-0\')',
        'equal(true | true)',
        'equal(3 | 3)',
        'equal([0,1,2] | [0,1,2])',
        'equal({\'n\':1} | {\'n\':1})',
        'equal(wal(0,pending) | wal(0,pending))',
        'equal(null | null)',
        'equal(3 | 3)',
        'equal([0,1,2] | [0,1,2])',
        'equal(ZfaWalStatus.committed | ZfaWalStatus.committed)',
        'equal(ZfaWalStatus.committed | ZfaWalStatus.committed)',
        'equal([1,3] | [1,3])',
        'equal(ZfaWalStatus.pending | ZfaWalStatus.pending)',
        'equal(0 | 0)',
        'equal(null | null)',
        'equal([ZfaWalStatus.pending] | [ZfaWalStatus.pending])',
      ]);
    });

    test('outbox suite: every assertion is present and ordered', () async {
      final harness = _TraceHarness();
      await harness.run(
        () => runOutboxStorageConformanceSuite<void, Doc, String>(
          harness: harness.harness,
          openHandle: InMemoryZfaOutboxStorage<Doc, String>.new,
          key: (index) => 'doc-$index',
        ),
      );
      expect(harness.failures, isEmpty);
      expect(harness.trace, const <String>[
        'equal([] | [])',
        'equal([] | [])',
        'equal({\'doc-1\',\'doc-2\'} | {\'doc-1\',\'doc-2\'})',
        'equal({\'title\':\'A\'} | {\'title\':\'A\'})',
        'equal({\'title\':\'B\'} | {\'title\':\'B\'})',
        'equal({\'doc-2\'} | {\'doc-2\'})',
        'equal({\'id\':\'x\',\'title\':\'A\'} | {\'id\':\'x\',\'title\':\'A\'})',
        'equal({\'doc-1\',\'doc-2\'} | {\'doc-1\',\'doc-2\'})',
        'equal([] | [])',
        'equal([] | [])',
        'equal({\'doc-1\'} | {\'doc-1\'})',
        'equal({\'doc-9\'} | {\'doc-9\'})',
      ]);
    });
  });

  group('the reopen branches assert what they claim', () {
    test('idempotency reopen: the tail is pinned', () async {
      final harness = _TraceHarness();
      await harness.run(
        () =>
            runIdempotencyStorageConformanceSuite<
              InMemoryZfaIdempotencyStorage
            >(
              harness: harness.harness,
              openHandle: InMemoryZfaIdempotencyStorage.new,
              createBackingStore: () async => InMemoryZfaIdempotencyStorage(),
              reopenHandle: (backing) => backing,
            ),
      );
      expect(harness.failures, isEmpty);
      expect(harness.trace.length, 26);
      expect(harness.trace.sublist(22), const <String>[
        'equal(true | true)',
        'equal({\'ok\':true} | {\'ok\':true})',
        'equal(ZfaIdempotencyState.committed | ZfaIdempotencyState.committed)',
        'equal([\'req-1\'] | [\'req-1\'])',
      ]);
    });

    test('journal reopen: the tail is pinned', () async {
      final harness = _TraceHarness();
      await harness.run(
        () => runJournalStorageConformanceSuite<InMemoryZfaJournalStorage>(
          harness: harness.harness,
          openHandle: InMemoryZfaJournalStorage.new,
          createBackingStore: () async => InMemoryZfaJournalStorage(),
          reopenHandle: (backing) => backing,
        ),
      );
      expect(harness.failures, isEmpty);
      expect(harness.trace.length, 29);
      expect(harness.trace.sublist(25), const <String>[
        'equal(1 | 1)',
        'equal(2 | 2)',
        'equal({\'k\':\'v\'} | {\'k\':\'v\'})',
        'equal(2 | 2)',
      ]);
    });

    test('outbox reopen: the tail is pinned', () async {
      final harness = _TraceHarness();
      await harness.run(
        () =>
            runOutboxStorageConformanceSuite<
              InMemoryZfaOutboxStorage<Doc, String>,
              Doc,
              String
            >(
              harness: harness.harness,
              openHandle: InMemoryZfaOutboxStorage<Doc, String>.new,
              key: (index) => 'doc-$index',
              createBackingStore: () async =>
                  InMemoryZfaOutboxStorage<Doc, String>(),
              reopenHandle: (backing) => backing,
            ),
      );
      expect(harness.failures, isEmpty);
      expect(harness.trace.length, 15);
      expect(harness.trace.sublist(12), const <String>[
        'equal({\'doc-1\'} | {\'doc-1\'})',
        'equal({\'title\':\'A\'} | {\'title\':\'A\'})',
        'equal({\'doc-7\'} | {\'doc-7\'})',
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
