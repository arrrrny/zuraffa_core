/// The durable recovery engine (ZFC-024): the task runner, idempotency
/// leases, the write-ahead journal and supervisor, and the sync outbox.
///
/// Strictly isolated from `runtime.dart`, `link` and `store`: this library
/// imports the runtime kernel and nothing else of the package. Every storage
/// seam is an interface; the in-memory implementations live beside them for
/// proofs and tests, and the disk/DB backends are generated infrastructure.
library;

export 'src/durable/idempotency/zfa_idempotency_store.dart'
    show
        InMemoryIdempotencyStorage,
        ZfaIdempotencyRecord,
        ZfaIdempotencyStatus,
        ZfaIdempotencyStorage,
        ZfaIdempotencyStore,
        ZfaReplayPolicy;
export 'src/durable/supervisor/zfa_supervisor.dart' show ZfaSupervisor;
export 'src/durable/sync/zfa_sync_outbox.dart'
    show
        InMemoryOutboxStorage,
        ZfaConflictStrategy,
        ZfaDecodedOutboxMutation,
        ZfaOutboxCodec,
        ZfaOutboxEntry,
        ZfaOutboxStorage,
        ZfaSyncOutbox,
        zfaMergeThreeWay;
export 'src/durable/task/zfa_memo.dart' show ZfaMemo;
export 'src/durable/task/zfa_task_checkpoint.dart'
    show ZfaCheckpointStatus, ZfaTaskCheckpoint, ZfaTaskRecord, ZfaTaskStatus;
export 'src/durable/task/zfa_task_runner.dart'
    show
        ZfaDurableUseCase,
        ZfaPhaseRuntime,
        ZfaTask,
        ZfaTaskPhase,
        ZfaTaskRegistry,
        ZfaTaskRunner;
export 'src/durable/task/zfa_task_storage.dart'
    show InMemoryTaskStorage, ZfaTaskStorage;
export 'src/durable/wal/zfa_wal_journal.dart'
    show
        InMemoryJournalStorage,
        ZfaIntentRegistry,
        ZfaJournalStorage,
        ZfaWalJournal,
        ZfaWalRecord,
        ZfaWalRecordKey,
        ZfaWalStatus;
