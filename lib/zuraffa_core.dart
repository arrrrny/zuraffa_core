/// zuraffa_core — the hand-written runtime kernel of the Zuraffa v8 framework.
///
/// Umbrella barrel: re-exports the ZFC-024 split — `runtime.dart` (stateless
/// execution kernel) and `durable.dart` (crash-recovery engine). The public
/// surface is an allowlist pinned by `test/release/public_surface_test.dart`.
library;

export 'durable.dart';
export 'runtime.dart';
// The framework DI (zuraffa_core#562): the container, the in-memory
// composition-root bootstrap and the owner-id provider, emitted by
// zuraffa_codegen into the kernel's public surface.
export 'src/di/zfa_container.dart';
export 'src/di/zuraffa_bootstrap.dart';
export 'src/di/process_idempotency_owner_provider.dart';

// The zorphy facade bridge types (zuraffa_core#564): the zuraffa_flutter
// facade imports only this barrel and uses these annotation-package types in
// its public API, so the barrel re-exports the curated zorphy_annotation
// surface. The DI half of #564 landed with #562 (commit 702f3ab).
// Issue #2618: do not leak zorphy_annotation's `Field` unqualified — it
// collides with code_builder.Field in zuraffa_codegen's emitters. Consumers
// that need `Field` import package:zorphy_annotation directly.
export 'package:zorphy_annotation/zorphy_annotation.dart' hide Field;

// Layer-3 file_wal entity-persistence (zuraffa_core#604): the rows seam,
// the WAL driver, the shared store adapter and the file_wal mechanism wrapper,
// emitted by zuraffa_codegen into the core target (zuraffa_codegen#1958#604).
export 'src/persistence/persistent_rows.dart'
    show PersistentStoreRows, FileWalRows, WalCorruption;
export 'src/persistence/persistent_store_adapter.dart'
    show PersistentStoreDataSource;
export 'src/persistence/file_wal_store_datasource.dart'
    show FileWalStoreDataSource;
