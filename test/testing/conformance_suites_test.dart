import 'package:test/test.dart';
import 'package:zuraffa_core/durable.dart';
import 'package:zuraffa_core/testing.dart';

/// Drives the two storage conformance suites against the kernel's own
/// in-memory backends.
///
/// The suites are shipped to consumers (`SqliteDurableStorage`,
/// `JsonlDurableStorage`, `zuraffa_codegen`'s emitted adapters) so their
/// contract is only real if some backend is proven against it. Nothing in this
/// package ran them before, which meant a suite could lose a setup write and
/// still claim conformance: no test observed the state the write produced.
const ZfaConformanceHarness _harness = ZfaConformanceHarness(
  group: group,
  test: test,
  expectEqual: expect,
  fail: fail,
  addTearDown: addTearDown,
);

void main() {
  runTaskStorageConformanceSuite<void>(
    harness: _harness,
    createBackingStore: () async {},
    openHandle: (_) async => InMemoryTaskStorage(),
  );
  runOutboxStorageConformanceSuite<void>(
    harness: _harness,
    createBackingStore: () async {},
    openHandle: (_) async => InMemoryOutboxStorage(),
  );
}
