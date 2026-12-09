/// Shared storage contract conformance suites for `zuraffa_core` and
/// `zuraffa_codegen` durable storage backends.
///
/// This library has zero dependency on `package:test`: callers supply test
/// registration and assertion callbacks through a [ZfaConformanceHarness], so
/// the same suites run unchanged under `package:test`, `flutter_test` or any
/// other runner.
library;

export 'src/testing/storage_conformance_suites.dart'
    show
        ZfaConformanceExpectEqualFn,
        ZfaConformanceFailFn,
        ZfaConformanceGroupFn,
        ZfaConformanceHarness,
        ZfaConformanceTearDownFn,
        ZfaConformanceTestFn,
        runIdempotencyStorageConformanceSuite,
        runJournalStorageConformanceSuite,
        runOutboxStorageConformanceSuite,
        runStoreAdapterConformanceSuite,
        runTaskStorageConformanceSuite;
