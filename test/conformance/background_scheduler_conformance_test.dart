import 'package:test/test.dart';
import 'package:zuraffa_core/testing.dart';

/// The `package:test` adapter for the shared conformance harness: registration
/// and assertion delegate straight to the framework, so the suites under
/// `lib/src/testing/` stay free of any test-runner dependency.
const ZfaConformanceHarness harness = ZfaConformanceHarness(
  group: group,
  test: test,
  expectEqual: expect,
  fail: fail,
  addTearDown: addTearDown,
);

void main() {
  // The in-memory scheduler is the reference implementation every OS-tier
  // adapter (WorkManager, BGAppRefreshTask, NSBackgroundActivityScheduler) is
  // held to. Each suite test starts from a cleared adapter, so the one shared
  // instance carries no state between cases.
  ZfaBackgroundSchedulerConformanceSuite(
    harness: harness,
    subject: InMemoryBackgroundScheduler(),
  ).run();
}
