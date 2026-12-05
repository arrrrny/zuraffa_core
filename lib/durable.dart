/// zuraffa_core durable substrate — the persistent effect domain.
///
/// Storage seams, the write-ahead journal, the sync outbox, the cache seam and
/// the type-registry descriptors. The durable domain MAY import the runtime
/// domain; the reverse is forbidden (`test/release/durable_runtime_boundary_test.dart`).
/// Re-exported in full by `lib/zuraffa_core.dart`.
library;

export 'src/durable/cache/cache_policy.dart';
export 'src/durable/cache/zfa_store_cache_middleware.dart';
export 'src/durable/store/zfa_document.dart';
export 'src/durable/store/zfa_query.dart';
export 'src/durable/store/zfa_store.dart';
export 'src/durable/store/zfa_store_adapter.dart';
export 'src/durable/store/zfa_type_registry.dart';
export 'src/durable/store/in_memory_zfa_store.dart';
export 'src/durable/store/fault_injecting_store_adapter.dart';
export 'src/durable/idempotency/zfa_idempotency_store.dart';
export 'src/durable/sync/zfa_sync_outbox.dart';
export 'src/durable/wal/zfa_supervisor.dart';
export 'src/durable/wal/zfa_wal_journal.dart';
