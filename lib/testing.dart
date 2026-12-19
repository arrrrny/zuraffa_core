/// The testing surface of `zuraffa_core`: shared storage contract conformance
/// suites plus the test-only proof, fuzz and fault-injection harnesses.
///
/// This library has zero dependency on `package:test`: callers supply test
/// registration and assertion callbacks through a [ZfaConformanceHarness], so
/// the same suites run unchanged under `package:test`, `flutter_test` or any
/// other runner.
///
/// `ZfaSignalLeakDetector` is deliberately NOT exported here: it stays in
/// `runtime.dart` because `zuraffa_flutter` consumes it under `kDebugMode` /
/// `assert` without importing a testing barrel (issue #294).
library;

export 'src/durable/background/in_memory_background_scheduler.dart';
export 'src/durable/store/fault_injecting_store_adapter.dart';
export 'src/runtime/context/zfa_virtual_clock.dart';
export 'src/runtime/proof/zfa_boundary_fuzz_runner.dart';
export 'src/runtime/proof/zfa_proof_harness.dart';
export 'src/runtime/proof/zfa_proof_suite.dart';
export 'src/runtime/proof/zfa_wire_boundary_proof.dart';
export 'src/runtime/proof/zfa_world_differential_gate.dart';
export 'src/testing/background_scheduler_conformance_suite.dart';
export 'src/testing/config_providers.dart'
    show
        InMemoryAppVersionPolicySource,
        InMemoryFeatureFlagCache,
        InMemoryFeatureFlagSource;
export 'src/testing/mock_scenario_policy.dart';
export 'src/testing/platform_conformance_suite.dart';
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
export 'src/testing/telemetry_sink_providers.dart'
    show NoopTelemetrySink, RecordingTelemetrySink;
export 'src/testing/zfa_incident_replay.dart';
