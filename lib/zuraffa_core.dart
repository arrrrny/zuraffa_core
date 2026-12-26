/// zuraffa_core — the hand-written runtime kernel of the Zuraffa v8 framework.
///
/// Umbrella barrel: re-exports the ZFC-024 split — `runtime.dart` (stateless
/// execution kernel) and `durable.dart` (crash-recovery engine). The public
/// surface is an allowlist pinned by `test/release/public_surface_test.dart`.
library;

export 'durable.dart';
export 'runtime.dart';
// The framework DI (zuraffa_core#562): the container, the in-memory
// composition-root bootstrap and the owner-id provider, emitted by
// zuraffa_codegen into the kernel's public surface.
export 'src/di/zfa_container.dart';
export 'src/di/zuraffa_bootstrap.dart';
export 'src/di/process_idempotency_owner_provider.dart';
