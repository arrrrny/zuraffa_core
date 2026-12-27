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
    // it so a test run leaves no artifact in the checkout.
    tearDown(() async {
      final db = File('zuraffa_durable.db');
      if (await db.exists()) await db.delete();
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
        final result = await ZuraffaBootstrap.run(
          descriptors: const <ZorphyEntityDescriptor>[],
          persistence: const SqlitePersistenceDescriptor(),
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
