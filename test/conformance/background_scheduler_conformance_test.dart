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
  test('saveCheckpoint snapshots a nested collection, exercising the '
      'ancestors non-null recursion in _snapshotValue', () {
    final scheduler = InMemoryBackgroundScheduler();
    // Nested map/list forces _snapshotValue to recurse with a non-null
    // ancestors set, covering the `ancestors != null` branches (144/149).
    scheduler.saveCheckpoint('t-nested', <String, Object?>{
      'outer': <String, Object?>{
        'inner': <Object?>[
          1,
          2,
          <String, Object?>{'deep': 'map'},
        ],
      },
    });
    expect(scheduler.checkpointOf('t-nested'), isNotNull);
  });

  test('saveCheckpoint rejects a cyclic list payload (the list-cycle branch '
      'of _snapshotValue), distinct from the covered cyclic-map branch', () {
    final scheduler = InMemoryBackgroundScheduler();
    final cyclicList = <Object?>[];
    cyclicList.add(cyclicList); // a list containing itself
    expect(
      () => scheduler.saveCheckpoint('t-cyclic-list', <String, Object?>{
        'p': cyclicList,
      }),
      throwsA(isA<ArgumentError>()),
    );
  });

  // The in-memory scheduler is the reference implementation every OS-tier
  // adapter (WorkManager, BGAppRefreshTask, NSBackgroundActivityScheduler) is
  // held to. Each suite test starts from a cleared adapter, so the one shared
  // instance carries no state between cases.
  ZfaBackgroundSchedulerConformanceSuite(
    harness: harness,
    subject: InMemoryBackgroundScheduler(),
  ).run();
}
