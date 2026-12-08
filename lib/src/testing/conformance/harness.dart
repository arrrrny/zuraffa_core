import 'dart:async';

import 'package:meta/meta.dart';

/// Registers a nested test group ([description]) whose body registers tests.
typedef ZfaConformanceGroupFn = void Function(
  String description,
  void Function() body,
);

/// Registers one test case named [description].
typedef ZfaConformanceTestFn = void Function(
  String description,
  FutureOr<void> Function() body,
);

/// Registers [callback] to run after the current test completes.
typedef ZfaConformanceTearDownFn = void Function(
  FutureOr<void> Function() callback,
);

/// Asserts [actual] equals [expected].
typedef ZfaConformanceExpectEqualFn = void Function(
  Object? actual,
  Object? expected, {
  String? reason,
});

/// Fails the current test with [message].
typedef ZfaConformanceFailFn = Never Function(String message);

/// Lightweight test-runner adapter so `package:zuraffa_core/testing.dart` stays
/// 100% free of `package:test` runtime dependencies while delegating test
/// registration and deep-equality diagnostics to the caller's test framework.
///
/// A caller wires its own framework in a few lines — for `package:test`:
///
/// ```dart
/// const harness = ZfaConformanceHarness(
///   group: group,
///   test: test,
///   expectEqual: expect,
///   fail: fail,
///   addTearDown: addTearDown,
/// );
/// ```
@immutable
final class ZfaConformanceHarness {
  /// Registers a nested test group.
  final ZfaConformanceGroupFn group;

  /// Registers one test case.
  final ZfaConformanceTestFn test;

  /// Asserts two values are equal.
  final ZfaConformanceExpectEqualFn expectEqual;

  /// Fails the current test.
  final ZfaConformanceFailFn fail;

  /// Registers a teardown callback, when the caller's framework offers one.
  final ZfaConformanceTearDownFn? addTearDown;

  /// Creates a harness over the caller's test framework.
  const ZfaConformanceHarness({
    required this.group,
    required this.test,
    required this.expectEqual,
    required this.fail,
    this.addTearDown,
  });

  /// Asserts [actual] is `null`.
  void expectNull(Object? actual, {String? reason}) {
    expectEqual(actual, null, reason: reason);
  }

  /// Asserts [actual] is not `null`.
  void expectNotNull(Object? actual, {String? reason}) {
    if (actual == null) {
      fail(reason ?? 'Expected a non-null value, but received null.');
    }
  }

  /// Asserts [actual] is `true`.
  void expectTrue(bool actual, {String? reason}) {
    expectEqual(actual, true, reason: reason);
  }

  /// Asserts [actual] is `false`.
  void expectFalse(bool actual, {String? reason}) {
    expectEqual(actual, false, reason: reason);
  }

  /// Asserts [actual] has no elements.
  void expectEmpty(Iterable<Object?> actual, {String? reason}) {
    expectEqual(actual.toList(), const <Object?>[], reason: reason);
  }

  /// Asserts [actual] has exactly [expectedLength] elements.
  void expectHasLength(
    Iterable<Object?> actual,
    int expectedLength, {
    String? reason,
  }) {
    expectEqual(actual.length, expectedLength, reason: reason);
  }
}
