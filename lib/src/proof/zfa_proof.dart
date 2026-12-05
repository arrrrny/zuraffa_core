/// The proof layer of the kernel (ZFC-016): the deterministic machinery a
/// proof needs to show its own strength.
///
/// - [ZfaVirtualClock] — deterministic virtual time, never the wall clock
///   (the kernel's `ZfaClock`, re-exported from the runtime).
/// - [ZfaSignalLeakDetector] — weak-reference leak detection for an owner's
///   reactive island.
/// - [ZfaBoundaryFuzzRunner] — descriptor-derived malformed-input coverage of
///   an entity's wire boundary.
/// - [ZfaWorldDifferentialGate] — world-vs-real parity over a behavior
///   program.
/// - [ZfaProofHarness] — the seeded-mutant table that proves the probe suite
///   can tell a defect from the original.
library;

export 'zfa_boundary_fuzz_runner.dart';
export 'zfa_proof_harness.dart';
export 'zfa_proof_suite.dart';
export 'zfa_signal_leak_detector.dart';
export '../runtime/context/zfa_virtual_clock.dart';
export 'zfa_wire_boundary_proof.dart';
export 'zfa_world_differential_gate.dart';
