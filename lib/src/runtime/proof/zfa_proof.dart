/// The runtime half of the kernel's proof layer (ZFC-016).
///
/// Only [ZfaSignalLeakDetector] is production surface: `zuraffa_flutter`'s
/// `ZfaSignalBuilder` consumes it under `kDebugMode` / `assert` without
/// importing a testing barrel. The remaining proof machinery (the virtual
/// clock, the seeded-mutant harness and suite, the boundary fuzz runner, the
/// world differential gate and the wire boundary proof) is test-only and lives
/// in `lib/testing.dart` (issue #294).
library;

export 'zfa_signal_leak_detector.dart';
