/// zuraffa_core — the hand-written runtime kernel of the Zuraffa v8 framework.
///
/// Umbrella barrel: re-exports the ZFC-024 split — `runtime.dart` (stateless
/// execution kernel) and `durable.dart` (crash-recovery engine). The public
/// surface is an allowlist pinned by `test/release/public_surface_test.dart`.
library;

export 'durable.dart';
export 'runtime.dart';
