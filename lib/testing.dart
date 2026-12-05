/// Shared storage contract conformance suites for `zuraffa_core` and
/// `zuraffa_codegen` durable storage backends.
///
/// This library has zero dependency on `package:test`; callers supply test
/// registration and assertion callbacks via [ZfaConformanceHarness].
library;

export 'src/testing/storage_conformance_suites.dart'
    show
        ZfaConformanceHarness,
        runIdempotencyStorageConformanceSuite,
        runJournalStorageConformanceSuite,
        runOutboxStorageConformanceSuite,
        ZfaConformancePatch;
