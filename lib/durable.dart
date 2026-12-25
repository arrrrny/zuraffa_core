/// The durable recovery engine (ZFC-024): the task runner, idempotency
/// leases, the write-ahead journal and supervisor, and the sync outbox.
///
/// Strictly isolated from `runtime.dart`, `link` and `store`: this library
/// imports the runtime kernel and nothing else of the package. Every storage
/// seam is an interface; the in-memory implementations live beside them for
/// proofs and tests, and the disk/DB backends are generated infrastructure.
library;

export 'src/durable/background/zfa_background_run_outcome.dart';
export 'src/durable/background/zfa_background_schedule.dart';
export 'src/durable/background/zfa_background_scheduler_port.dart';
export 'src/durable/cache/cache_policy.dart';
export 'src/durable/cache/zfa_media_cache_service.dart';
export 'src/durable/cache/zfa_store_cache_middleware.dart';
export 'src/durable/canonical_json.dart'
    show zfaCanonicalDigest, zfaCanonicalJson;
export 'src/durable/idempotency/zfa_idempotency_store.dart'
    show
        InMemoryIdempotencyStorage,
        ZfaIdempotencyRecord,
        ZfaIdempotencyRecordCopyWith,
        ZfaIdempotencyRecordLenses,
        ZfaIdempotencyStatus,
        ZfaIdempotencyStorage,
        ZfaIdempotencyStore,
        ZfaIdempotencyStorageProfiles,
        ZfaReplayPolicy;
export 'src/durable/migration/zfa_schema_migration.dart'
    show ZfaSchemaMigration, ZfaSchemaMigrationPlan;
export 'src/durable/module/zfa_module.dart' show ZfaBootstrapBuilder, ZfaModule;
export 'src/durable/observability/zfa_flight_record.dart';
export 'src/durable/observability/zfa_flight_recorder.dart';
export 'src/durable/observability/zfa_incident_bundle.dart';
export 'src/durable/observability/zfa_pii_redaction.dart';
export 'src/durable/profile/zfa_profile_scope.dart'
    show ZfaProfileScope, ZfaProfileScoped;
export 'src/durable/reaction/zfa_wal_reaction_dead_letter.dart'
    show ZfaWalReactionDeadLetter;
export 'src/durable/store/in_memory_zfa_store.dart';
export 'src/durable/store/zfa_document.dart';
export 'src/durable/store/zfa_index.dart'
    show
        ZfaIndexPlanKind,
        ZfaQueryPlan,
        ZfaStoreIndex,
        ZfaStoreIndexTuple,
        zfaStoreIndex;
export 'src/durable/store/zfa_principal_key.dart';
export 'src/durable/store/zfa_query.dart';
export 'src/durable/store/zfa_store.dart';
export 'src/durable/store/zfa_store_adapter.dart';
export 'src/durable/store/zfa_type_registry.dart';
export 'src/durable/supervisor/zfa_supervisor.dart' show ZfaSupervisor;
export 'src/durable/sync/zfa_sync_drain_policy.dart' show ZfaSyncDrainPolicy;
export 'src/durable/sync/zfa_sync_outbox.dart'
    show
        InMemoryOutboxStorage,
        ZfaConflictStrategy,
        ZfaDecodedOutboxMutation,
        ZfaOutboxCodec,
        ZfaOutboxDrain,
        ZfaOutboxEntry,
        ZfaOutboxEntryCopyWith,
        ZfaOutboxEntryLenses,
        ZfaOutboxStorage,
        ZfaSyncConflict,
        ZfaSyncOutbox,
        ZfaOutboxStorageProfiles,
        ZfaSyncTick,
        zfaDecodeOutboxEntry,
        zfaDescriptorOutboxCodec,
        zfaMergeThreeWay,
        zfaSyncIdempotencyKey;
export 'src/durable/sync/zfa_sync_transport.dart'
    show ZfaSyncPull, ZfaSyncTransport;
export 'src/durable/sync/zfa_sync_worker.dart' show ZfaSyncWorker;
export 'src/durable/task/zfa_memo.dart' show ZfaMemo;
export 'src/durable/task/zfa_task_checkpoint.dart'
    show
        ZfaCheckpointStatus,
        ZfaTaskCheckpoint,
        ZfaTaskCheckpointCopyWith,
        ZfaTaskCheckpointLenses,
        ZfaTaskRecord,
        ZfaTaskRecordCopyWith,
        ZfaTaskRecordLenses,
        ZfaTaskStatus,
        zfaDecodeTaskRecord;
export 'src/durable/task/zfa_task_runner.dart'
    show
        ZfaDurableUseCase,
        ZfaPhaseRuntime,
        ZfaTask,
        ZfaTaskPhase,
        ZfaTaskRegistry,
        ZfaTaskResumeOutcome,
        ZfaTaskRunner;
export 'src/durable/task/zfa_task_storage.dart'
    show InMemoryTaskStorage, ZfaTaskStorage, ZfaTaskStorageProfiles;
export 'src/durable/wal/jsonl_journal_storage.dart'
    show InMemoryJournalSegment, JsonlJournalStorage, ZfaJournalSegment;
export 'src/durable/wal/zfa_wal_journal.dart'
    show
        InMemoryJournalStorage,
        ZfaIntentRegistry,
        ZfaJournalStorage,
        ZfaJournalStorageProfiles,
        ZfaJournalStorageDurability,
        ZfaWalJournal,
        ZfaWalRecord,
        ZfaWalRecordCopyWith,
        ZfaWalRecordLenses,
        ZfaWalRecordKey,
        ZfaWalStatus;
