import 'package:zuraffa_core/durable.dart';

import 'harness.dart';

part 'task_suite_records.dart';
part 'task_suite_leases.dart';
part 'task_suite_checkpoints.dart';
part 'task_suite_attempts.dart';

/// The owner every fixture in this suite leases as: a fenced write only lands
/// when it names the record's owner.
const String _suiteOwner = 'conformance-owner';

/// Shared contract conformance suite for any [ZfaTaskStorage] implementation
/// (`InMemoryTaskStorage`, `JsonlDurableStorage`, `SqliteDurableStorage`, etc.).
///
/// Provide [createBackingStore] and [openHandle] creating an isolated backing
/// store per test case. When [closeHandle] is also provided, additional tests
/// verify crash-reopen persistence across closed handles on the same backing
/// store.
///
/// One contract, four phases of a task record's life — records, leases,
/// checkpoints, scheduling (plus crash reopen when [closeHandle] is given).
/// Each phase registers from its own file so no single source carries more
/// mutant mass than a mutation shard can absorb; this entry point is what
/// callers see, and its name, signature and registration order are unchanged.
void runTaskStorageConformanceSuite<B>({
  required ZfaConformanceHarness harness,
  required Future<B> Function() createBackingStore,
  required Future<ZfaTaskStorage> Function(B backingStore) openHandle,
  Future<void> Function(ZfaTaskStorage handle)? closeHandle,
}) {
  harness.group('ZfaTaskStorage conformance suite', () {
    _registerTaskRecordTests<B>(
      harness: harness,
      createBackingStore: createBackingStore,
      openHandle: openHandle,
      closeHandle: closeHandle,
    );
    _registerTaskLeaseTests<B>(
      harness: harness,
      createBackingStore: createBackingStore,
      openHandle: openHandle,
    );
    _registerTaskCheckpointTests<B>(
      harness: harness,
      createBackingStore: createBackingStore,
      openHandle: openHandle,
    );
    _registerTaskAttemptTests<B>(
      harness: harness,
      createBackingStore: createBackingStore,
      openHandle: openHandle,
    );
  });
}
