import 'dart:io';

import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';
// Internal infrastructure: the facades are imported by the DI bootstrap, not
// exported through the umbrella, so the tests reach them via src (same pattern
// as residual_lines_test.dart).
import 'package:zuraffa_core/src/infrastructure/durable/jsonl_durable_storage.dart';
import 'package:zuraffa_core/src/infrastructure/durable/sqlite_durable_storage.dart';

// The shared `Product` fixture (defined under test/unit/store, imported
// relatively so the residual-coverage file stays self-contained).
import '../../unit/store/fixtures.dart';

/// Residual-coverage tests for PR #873 (fix/issue-652): the coverage gate was
/// at 99.94%, failing on six reachable lines in hand-written sources. Each
/// test drives one line through the public/facade API with deterministic
/// setup (no lib change, no exemptions — the exemption manifest is generated
/// facades only, per AGENTS.md rule 7):
///
///  - task_records.dart 65-66: `_migrate` refuses a non-integer
///    `durable_meta.schema_version` with `storage.corrupt_record`.
///  - durable_shared.dart 135: `acquireOwner`'s stale-token reclaim catches
///    the `FileSystemException` when the token vanished between the listing
///    and the reclaim delete (another isolate reclaimed it first).
///  - durable_shared.dart 251: `releaseOwner` catches the `FileSystemException`
///    when the owner token is already gone (released by a crash / prior owner).
///  - in_memory_zfa_store.dart 367: the `query` ternary's filter branch
///    (`base.where(where)`), driven through the adapter over a seeded
///    in-memory store (both the `where == null` and the filter branch).
void main() {
  late Directory dir;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('zuraffa_core_cov873_');
    addTearDown(() => dir.delete(recursive: true));
  });

  File sqliteStore() => File('${dir.path}/store.db');
  File jsonlStore() => File('${dir.path}/store.jsonl');

  group('PR #873 coverage gaps', () {
    test(
      'corrupt schema_version (non-integer) is refused (task_records 65-66)',
      () async {
        final store = sqliteStore();
        final s = await SqliteDurableStorage.open(store);
        addTearDown(s.close);
        // Rewind the stamp to a non-integer so the next open's _migrate takes
        // the "not an integer" branch (65-66) instead of a migration.
        s.database.execute(
          "UPDATE durable_meta SET value = 'not-an-int' WHERE key = 'schema_version'",
        );
        await s.close();
        await expectLater(
          SqliteDurableStorage.open(store),
          throwsA(
            isA<AppFailure>().having(
              (e) => e.code,
              'code',
              'storage.corrupt_record',
            ),
          ),
        );
      },
    );

    test('stale-token reclaim with a vanished token is caught '
        '(durable_shared 135)', () async {
      final store = jsonlStore();
      // A fake previous owner on port P that answers a WRONG identity (so
      // the probe says "not mine" -> stale) but removes the stale token the
      // moment the probe connects. The reclaim loop lists the token, probes
      // it (our listener deletes it), then tries to delete it again -> ENOENT
      // -> the FileSystemException catch (135). Ordering is guaranteed by the
      // listener: it deletes before answering, so the reclaim delete always
      // lands after the token is gone.
      final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      final port = server.port;
      final stale = File('${store.path}.lock.owner.$port');
      server.listen((socket) async {
        await stale.delete();
        try {
          socket.write('not-the-owner');
        } catch (_) {
          // The probe socket may already be gone; ownerAnswers treats a
          // closed/no-answer probe as stale anyway.
        }
      });
      addTearDown(server.close);
      stale.writeAsStringSync('x');
      addTearDown(() {
        if (stale.existsSync()) stale.deleteSync();
      });

      final s = await JsonlDurableStorage.open(store);
      addTearDown(s.close);
      expect(s, isNotNull);
    });

    test(
      'releaseOwner tolerates an already-gone owner token (durable_shared 251)',
      () async {
        final store = jsonlStore();
        final s = await JsonlDurableStorage.open(store);
        addTearDown(s.close);
        // Remove the arbiter's owner token before closing: close's
        // releaseOwner deletes it, gets ENOENT, and must not throw.
        final owners = dir.listSync().whereType<File>().where(
          (f) => f.path.startsWith('${store.path}.lock.owner.'),
        );
        for (final owner in owners) {
          await owner.delete();
        }
        await expectLater(s.close(), completes);
      },
    );

    test('InMemoryZfaStore.query covers both ternary branches '
        '(in_memory_zfa_store 367)', () {
      final store = ZfaStore(
        registry: ZfaTypeRegistry(<ZorphyEntityDescriptor>[
          ProductDescriptor.instance,
        ]),
      );
      final adapter = InMemoryZfaStore<Product>(
        store: store,
        descriptor: ProductDescriptor.instance,
      );
      store.upsert<Product>(
        ProductDescriptor.instance,
        const Product(id: 'p1', name: 'A', price: 1),
      );
      store.upsert<Product>(
        ProductDescriptor.instance,
        const Product(id: 'p2', name: 'B', price: 2),
      );
      // where == null branch (line 367, first branch).
      expect(adapter.query().all(), hasLength(2));
      // where != null branch (line 367, second branch).
      expect(
        adapter.query(where: ProductFields.id.equals('p2')).all(),
        hasLength(1),
      );
    });
  });
}
