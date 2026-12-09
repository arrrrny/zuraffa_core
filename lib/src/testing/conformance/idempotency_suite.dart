import 'package:zuraffa_core/durable.dart';

import 'harness.dart';
import 'idempotency/committed_records.dart';
import 'idempotency/lease_acquisition.dart';
import 'idempotency/lease_ownership.dart';

/// Shared contract conformance suite for any [ZfaIdempotencyStorage]
/// implementation (`InMemoryIdempotencyStorage`, `JsonlDurableStorage`,
/// `SqliteDurableStorage`, etc.).
///
/// One contract, three phases of a record's life — acquisition, ownership, and
/// committed state (compaction, plus the crash fence that outlives a handle).
/// Each phase registers from its own file so no single source carries more
/// mutant mass than a mutation shard can absorb; this entry point is what
/// callers see, and its name, signature and registration order are unchanged.
void runIdempotencyStorageConformanceSuite<B>({
  required ZfaConformanceHarness harness,
  required Future<B> Function() createBackingStore,
  required Future<ZfaIdempotencyStorage> Function(B backingStore) openHandle,
  Future<void> Function(ZfaIdempotencyStorage handle)? closeHandle,
}) {
  harness.group('ZfaIdempotencyStorage conformance suite', () {
    registerIdempotencyLeaseAcquisitionTests<B>(
      harness: harness,
      createBackingStore: createBackingStore,
      openHandle: openHandle,
    );
    registerIdempotencyLeaseOwnershipTests<B>(
      harness: harness,
      createBackingStore: createBackingStore,
      openHandle: openHandle,
    );
    registerIdempotencyCommittedRecordTests<B>(
      harness: harness,
      createBackingStore: createBackingStore,
      openHandle: openHandle,
      closeHandle: closeHandle,
    );
  });
}
