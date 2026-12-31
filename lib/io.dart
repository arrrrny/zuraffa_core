/// zuraffa_core native/IO entrypoint (issue #684).
///
/// The platform-bound half of the kernel: the generated DI bootstrap that
/// opens real FileWal/Sqlite storage (`dart:io` + `package:sqlite3`, which
/// lowers to `dart:ffi`), the Layer-3 file_wal persistence
/// rows/adapter/WAL-datasource tier, and the link tier (`SocketZfaLink` needs
/// `dart:io`). The platform-free barrels (`runtime.dart` minus the link tier,
/// `durable.dart`, the DI container and the owner-id provider, and the curated
/// zorphy_annotation surface) are re-exported here so the native entrypoint
/// carries full access. The web-safe umbrella is
/// `package:zuraffa_core/zuraffa_core.dart`.
library;

export 'runtime.dart';
export 'src/runtime/link/zfa_link.dart';
export 'src/di/zuraffa_bootstrap.dart';
export 'src/persistence/persistent_rows.dart'
    show PersistentStoreRows, FileWalRows, WalCorruption;
export 'src/persistence/persistent_store_adapter.dart'
    show PersistentStoreDataSource;
export 'src/persistence/file_wal_store_datasource.dart'
    show FileWalStoreDataSource;
export 'durable.dart';
export 'src/di/zfa_container.dart';
export 'src/di/process_idempotency_owner_provider.dart';

export 'package:zorphy_annotation/zorphy_annotation.dart' hide Field;
