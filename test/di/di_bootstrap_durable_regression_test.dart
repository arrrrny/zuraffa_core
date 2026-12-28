import 'dart:io';

import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

/// Regression for arrrrny/zuraffa_core#591.
///
/// `ZuraffaBootstrap.run` rejected `FileWalPersistenceDescriptor` and
/// `SqlitePersistenceDescriptor` with `AppFailure.storage` code
/// `storage.unsupported_backend`, leaving only in-memory storage. The regenerated
/// core DI (zuraffa_codegen#1970) wires the real FileWal/Sqlite arms, so both
/// descriptors must bootstrap durable storage instead of throwing.
void main() {
  group('ZuraffaBootstrap.run durable backends (#591)', () {
    // The Sqlite descriptor defaults to ./zuraffa_durable.db in the cwd; clear
<<<<<<< HEAD
    // it so a test run leaves no artifact in the checkout. SqliteDurableStorage
    // also creates a sibling <db>.lock (plus journal/wal/shm sidecars), so
    // remove those too.
    tearDown(() async {
      for (final suffix in <String>['', '.lock', '-journal', '-wal', '-shm']) {
        final db = File('zuraffa_durable.db$suffix');
        if (await db.exists()) await db.delete();
      }
    });
    test(
      'FileWalPersistenceDescriptor bootstraps real durable storage',
      () async {
        final dir = await Directory.systemTemp.createTemp(
          'zuraffa_core_filewal_',
        );
        addTearDown(() => dir.delete(recursive: true));
        final result = await ZuraffaBootstrap.run(
          descriptors: const <ZorphyEntityDescriptor>[],
          persistence: FileWalPersistenceDescriptor(directoryPath: dir.path),
        );
        final bootstrap = result.valueOrNull;
        expect(
          bootstrap,
          isNotNull,
          reason:
              'FileWal persistence must bootstrap; got '
              '${result.isErr ? result.errorOrNull?.message : 'Ok'}',
        );
        await bootstrap!.dispose();
      },
    );

    test(
      'SqlitePersistenceDescriptor bootstraps real durable storage',
      () async {
<<<<<<< HEAD
        // Temp DB path so the run leaves no zuraffa_durable.db (or its .lock
        // sidecar) in the checkout root.
        final dir = await Directory.systemTemp.createTemp(
          'zuraffa_core_sqlite_',
        );
        addTearDown(() => dir.delete(recursive: true));
        final result = await ZuraffaBootstrap.run(
          descriptors: const <ZorphyEntityDescriptor>[],
          persistence: const SqlitePersistenceDescriptor(),
          sqliteDatabasePath: '${dir.path}/zuraffa_durable.db',
        );
        final bootstrap = result.valueOrNull;
        expect(
          bootstrap,
          isNotNull,
          reason:
              'Sqlite persistence must bootstrap; got '
              '${result.isErr ? result.errorOrNull?.message : 'Ok'}',
        );
        await bootstrap!.dispose();
      },
    );
  });
}
