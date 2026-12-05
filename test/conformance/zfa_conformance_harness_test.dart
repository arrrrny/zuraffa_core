import 'package:test/test.dart';
import 'package:zuraffa_core/testing.dart';

void main() {
  late List<String> groups;
  late List<String> tests;
  late List<String?> reasons;

  setUp(() {
    groups = <String>[];
    tests = <String>[];
    reasons = <String?>[];
  });

  // A structural equality stand-in for a runner's deep `equals`: iterables
  // compare element-wise regardless of List/Set, maps by key.
  bool structurallyEqual(Object? a, Object? b) {
    if (a is Iterable && b is Iterable) {
      final ai = a.iterator;
      final bi = b.iterator;
      while (true) {
        final an = ai.moveNext();
        final bn = bi.moveNext();
        if (an != bn) return false;
        if (!an) return true;
        if (!structurallyEqual(ai.current, bi.current)) return false;
      }
    }
    if (a is Map && b is Map) {
      if (a.length != b.length) return false;
      for (final e in a.entries) {
        if (!b.containsKey(e.key) || !structurallyEqual(e.value, b[e.key])) {
          return false;
        }
      }
      return true;
    }
    return a == b;
  }

  ZfaConformanceHarness harnessWith() => ZfaConformanceHarness(
    group: (description, body) {
      groups.add(description);
      body();
    },
    test: (description, body) {
      tests.add(description);
      body();
    },
    expectEqual: (actual, expected, {reason}) {
      reasons.add(reason);
      if (!structurallyEqual(actual, expected)) {
        fail('expected $expected but got $actual');
      }
    },
    fail: fail,
  );

  test('group and test hand the description and body to the runner', () async {
    var ran = false;
    final harness = harnessWith();
    harness.group('outer', () {
      harness.test('inner', () {
        ran = true;
      });
    });
    expect(groups, <String>['outer']);
    expect(tests, <String>['inner']);
    expect(ran, isTrue);
  });

  test('expectEqual forwards its reason to the runner', () {
    final harness = harnessWith();
    harness.expectEqual(1, 1, reason: 'why');
    expect(reasons, <String?>['why']);
  });

  test('expectNull accepts null and rejects a value', () {
    final harness = harnessWith();
    harness.expectNull(null);
    expect(() => harness.expectNull(1), throwsA(anything));
  });

  test('expectNotNull accepts a value and fails on null', () {
    final harness = harnessWith();
    harness.expectNotNull(1);
    expect(() => harness.expectNotNull(null), throwsA(anything));
  });

  test('expectTrue and expectFalse accept only their own value', () {
    final harness = harnessWith();
    harness.expectTrue(true);
    harness.expectFalse(false);
    expect(() => harness.expectTrue(false), throwsA(anything));
    expect(() => harness.expectFalse(true), throwsA(anything));
  });

  test('expectEmpty accepts an empty iterable and rejects a populated one', () {
    final harness = harnessWith();
    harness.expectEmpty(const <Object?>[]);
    harness.expectEmpty(const <int>{});
    expect(() => harness.expectEmpty(<int>[1]), throwsA(anything));
  });

  test(
    'expectHasLength accepts the right length and rejects the wrong one',
    () {
      final harness = harnessWith();
      harness.expectHasLength(<int>[1, 2], 2);
      expect(() => harness.expectHasLength(<int>[1, 2], 3), throwsA(anything));
    },
  );

  test('expectNotNull fails through the fail callback with its reason', () {
    String? failedWith;
    final harness = ZfaConformanceHarness(
      group: (_, body) => body(),
      test: (_, body) => body(),
      expectEqual: (actual, expected, {reason}) {},
      fail: (message) {
        failedWith = message;
        throw StateError(message);
      },
    );
    expect(
      () => harness.expectNotNull(null, reason: 'needed'),
      throwsStateError,
    );
    expect(failedWith, 'needed');
  });
}
