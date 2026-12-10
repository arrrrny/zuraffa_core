/// Shared storage contract conformance suites for `zuraffa_core` and
/// `zuraffa_codegen` durable storage backends.
///
/// This library has zero dependency on `package:test`: callers supply test
/// registration and assertion callbacks through a [ZfaConformanceHarness], so
/// the same suites run unchanged under `package:test`, `flutter_test` or any
/// other runner.
///
/// The suites are one file per storage interface. They share nothing but the
/// harness, and keeping them apart keeps each file's mutant mass inside a
/// mutation shard's ideal slice: as one 1,549-line file the idempotency suite
/// alone carried 193 mutants, twice the mass of an ideal `zuraffa_core` shard,
/// which made its shard the tail of every sweep.
library;

export 'conformance/harness.dart';
export 'conformance/idempotency_suite.dart';
export 'conformance/journal_suite.dart';
export 'conformance/outbox_suite.dart';
export 'conformance/store_adapter_suite.dart';
export 'conformance/task_suite.dart';
