/// zuraffa_core — the hand-written runtime kernel of the Zuraffa v8 framework.
///
/// This is the only hand-written runtime in the stack; `zuraffa`,
/// `zuraffa_flutter` and every plugin are generated from this kernel's
/// descriptor types. The kernel is split by effect domain — the durable
/// substrate (`lib/durable.dart`) and the ephemeral runtime
/// (`lib/runtime.dart`) — and this barrel keeps exporting everything. The
/// public surface below is an allowlist pinned by
/// `test/release/public_surface_test.dart`.
library;

export 'durable.dart';
export 'runtime.dart';
