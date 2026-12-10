import 'dart:async';

import 'package:test/test.dart';
import 'package:zuraffa_core/durable.dart';
import 'package:zuraffa_core/testing.dart';
import 'package:zorphy_annotation/zorphy_annotation.dart';

import '../unit/store/fixtures.dart';

/// A [ZfaConformanceHarness] whose assertions record what they were asked
/// instead of judging it, so the harness's own convenience helpers can be
/// pinned one call at a time.
final class _Recording {
  /// What each `expectEqual` call received, flattened to comparable terms:
  /// the actual and the expected as deep lists, plus the reason.
  final List<List<Object?>> calls = <List<Object?>>[];

  ZfaConformanceHarness get harness => ZfaConformanceHarness(
    group: (description, body) => body(),
    test: (description, body) {},
    expectEqual: (actual, expected, {reason}) =>
        calls.add(<Object?>[_deep(actual), _deep(expected), reason]),
    fail: (message) {
      calls.add(<Object?>['FAIL', message]);
      throw TestFailure(message);
    },
  );

  static Object? _deep(Object? value) =>
      value is Iterable ? value.map(_deep).toList() : value;
}

void main() {
  late _Recording rec;
  late ZfaConformanceHarness harness;

  setUp(() {
    rec = _Recording();
    harness = rec.harness;
  });

  group('ZfaConformanceHarness convenience helpers', () {
    test('expectNull asserts equality against null', () {
      harness.expectNull(null);
      harness.expectNull(1, reason: 'a value is not null');

      expect(rec.calls, <List<Object?>>[
        <Object?>[null, null, null],
        <Object?>[1, null, 'a value is not null'],
      ]);
    });

    test('expectNotNull passes a value through without judging it', () {
      harness.expectNotNull(0);
      harness.expectNotNull(false);
      harness.expectNotNull('');

      expect(rec.calls, isEmpty);
    });

    test('expectNotNull fails on null, with the given reason', () {
      expect(
        () => harness.expectNotNull(null, reason: 'the record is missing'),
        throwsA(
          isA<TestFailure>().having(
            (failure) => failure.message,
            'message',
            'the record is missing',
          ),
        ),
      );
      expect(rec.calls, <List<Object?>>[
        <Object?>['FAIL', 'the record is missing'],
      ]);
    });

    test('expectNotNull fails on null with a default reason', () {
      expect(
        () => harness.expectNotNull(null),
        throwsA(
          isA<TestFailure>().having(
            (failure) => failure.message,
            'message',
            'Expected a non-null value, but received null.',
          ),
        ),
      );
    });

    test(
      'expectTrue and expectFalse assert equality against their boolean',
      () {
        harness.expectTrue(true);
        harness.expectTrue(false, reason: 'acquire must report true');
        harness.expectFalse(false);
        harness.expectFalse(true, reason: 'renew must report false');

        expect(rec.calls, <List<Object?>>[
          <Object?>[true, true, null],
          <Object?>[false, true, 'acquire must report true'],
          <Object?>[false, false, null],
          <Object?>[true, false, 'renew must report false'],
        ]);
      },
    );

    test('expectEmpty materialises the iterable and compares it to []', () {
      harness.expectEmpty(const <int>[]);
      harness.expectEmpty(const <int>[1, 2].where((_) => true));

      expect(rec.calls, <List<Object?>>[
        <Object?>[<int>[], <Object?>[], null],
        <Object?>[
          <int>[1, 2],
          <Object?>[],
          null,
        ],
      ]);
    });

    test('expectEmpty forwards its reason', () {
      harness.expectEmpty(const <int>[
        3,
      ], reason: 'a fresh store lists nothing incomplete');

      expect(rec.calls, <List<Object?>>[
        <Object?>[
          <int>[3],
          <Object?>[],
          'a fresh store lists nothing incomplete',
        ],
      ]);
    });

    test('expectHasLength compares the iterable length to the expectation', () {
      harness.expectHasLength(const <int>[], 0);
      harness.expectHasLength(const <int>[1, 2, 3], 3);

      expect(rec.calls, <List<Object?>>[
        <Object?>[0, 0, null],
        <Object?>[3, 3, null],
      ]);
    });

    test('expectHasLength reports a length mismatch through expectEqual', () {
      harness.expectHasLength(
        const <int>[1, 2],
        3,
        reason: 'two checkpoints were saved',
      );

      expect(rec.calls, <List<Object?>>[
        <Object?>[2, 3, 'two checkpoints were saved'],
      ]);
    });
  });

  // The suite's `create()` disposes every adapter it builds, through the
  // runner's teardown hook, so a backend holding real handles does not leak one
  // per case. That registration is a void call, so a mutant that deletes it
  // changes nothing unless a test counts what the suite registered — which is
  // what this does: one teardown, run, per case it ran.
  group('the adapter suite disposes what it creates', () {
    test('every executed case registers exactly one adapter teardown', () async {
      final teardowns = <FutureOr<void> Function()>[];
      final bodies = <FutureOr<void> Function()>[];
      final runner = ZfaConformanceHarness(
        group: (description, body) => body(),
        test: (description, body) => bodies.add(body),
        expectEqual: (actual, expected, {reason}) {},
        fail: (message) => throw TestFailure(message),
        addTearDown: teardowns.add,
      );

      runStoreAdapterConformanceSuite<Product>(
        harness: runner,
        createAdapter: () => InMemoryZfaStore<Product>(
          store: ZfaStore(
            registry: ZfaTypeRegistry(<ZorphyEntityDescriptor>[
              ProductDescriptor.instance,
            ]),
          ),
          descriptor: ProductDescriptor.instance,
        ),
        buildEntity: (seed) =>
            Product(id: 'p-$seed', name: 'product-$seed', price: seed + 0.5),
        buildPatch: (entity) =>
            ProductPatch(<String, Object?>{'name': '${entity.name}-patched'}),
        buildFilter: (entity) => ProductFields.id.equals(entity.id),
      );

      expect(bodies, isNotEmpty, reason: 'the suite must register its cases');
      for (final body in bodies) {
        await body();
      }
      expect(
        teardowns,
        hasLength(bodies.length),
        reason:
            'each case builds its own adapter, so each must hand its disposal '
            'to the runner',
      );
      // The callbacks are real disposals, not empty registrations.
      for (final teardown in teardowns) {
        await teardown();
      }
    });
  });
}
