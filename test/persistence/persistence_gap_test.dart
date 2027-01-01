import 'dart:async';
import 'dart:io';

import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

import '../unit/store/fixtures.dart';

/// Targeted tests for the coverage gaps of PR #606's three new persistence
/// files, measured on the merge result (issue #614): the WAL driver's
/// corruption/compaction/torn-tail branches, the adapter's error mapping and
/// reconcile paths, and the store-internals serialization and reconcile
/// helpers. Every test drives a real branch through the public facade-free
/// API (or a scripted rows driver for the failure seams).

/// An in-memory [PersistentStoreRows] with scripted failure seams, so the
/// adapter's error-mapping and reconcile branches are reachable without
/// touching the filesystem.
class _ScriptedRows implements PersistentStoreRows {
  final Map<String, Map<String, Object?>> _data =
      <String, Map<String, Object?>>{};

  /// Wire rows returned by [rows] on top of the stored ones (e.g. a row that
  /// fails strict decode, to exercise the reconcile preflight).
  List<Map<String, Object?>> extraRows = <Map<String, Object?>>[];

  /// When set, a put under this key throws, failing a mid-batch flush.
  String? failKey;

  /// When set, an erase under this key throws (the delete.failed seam).
  String? failEraseKey;

  /// When set, the next [rows] read throws (the load.failed seam).
  bool failNextRows = false;

  /// When set, a put under [putGateKey] awaits this gate (the dispose/re-arm
  /// seams); other puts proceed immediately.
  Completer<void>? putGate;
  String? putGateKey;

  /// Invoked on every put before the row is stored, to drive internal seams
  /// (e.g. mutating the store mirror mid-write so the adapter's follow-up
  /// store.patch answers null).
  void Function(String collection, Object key)? onPut;

  @override
  Future<List<Map<String, Object?>>> rows(String collection) async {
    if (failNextRows) {
      failNextRows = false;
      throw StateError('rows read failed');
    }
    return <Map<String, Object?>>[..._data.values, ...extraRows];
  }

  @override
  Future<void> put(
    String collection,
    Object key,
    Map<String, Object?> row,
  ) async {
    if (putGate != null && key == putGateKey) await putGate!.future;
    if (key == failKey) throw StateError('put failed for $key');
    onPut?.call(collection, key);
    _data['$collection::$key'] = row;
  }

  @override
  Future<bool> erase(String collection, Object key) async {
    if (key == failEraseKey) throw StateError('erase failed for $key');
    final k = '$collection::$key';
    return _data.remove(k) != null;
  }
}

/// A patch whose [apply] throws, to reach the adapter's patch-invalid catch.
final class _ThrowingPatch implements ZorphyPatch<Product> {
  const _ThrowingPatch();

  @override
  bool get isEmpty => false;

  @override
  bool get isNotEmpty => true;

  @override
  Set<String> get changedPaths => const <String>{'/name'};

  @override
  Product apply(Product target) => throw StateError('patch apply blew up');

  @override
  ZorphyPatch<Product> compose(covariant ZorphyPatch<Product> next) => next;

  @override
  ZorphyPatch<Product> invert(Product before) => this;

  @override
  Map<String, Object?> toWire() => <String, Object?>{};
}

/// A compute pool that always answers `Err` at the pool level, to reach the
/// adapter decode fold's pool-failure branch (as opposed to the work returning
/// an `Err`, which takes the `Ok` branch).
final class _ErrPool implements ZfaComputePool {
  const _ErrPool();

  @override
  Future<Result<O, AppFailure>> run<I, O>(
    I input,
    O Function(I) work, {
    ZfaContext? context,
  }) async => Err<O, AppFailure>(
    AppFailure.storage(message: 'pool unavailable', code: 'test.pool.down'),
  );
}

/// A patch that throws only when the target's price equals [triggerPrice], so
/// the adapter's own apply (on the original price) succeeds while the store's
/// apply (after a hook moves the mirror to the trigger) throws — reaching the
/// _store.patch throw catch AND the reconcile's re-persist of the intact mirror.
final class _PriceThrowPatch implements ZorphyPatch<Product> {
  const _PriceThrowPatch(this.triggerPrice, this.changes);

  final double triggerPrice;

  final Map<String, Object?> changes;

  @override
  bool get isEmpty => false;

  @override
  bool get isNotEmpty => true;

  @override
  Set<String> get changedPaths => changes.keys.map((k) => '/$k').toSet();

  @override
  Product apply(Product target) {
    if (target.price == triggerPrice) {
      throw StateError('patch rejected at trigger price');
    }
    return Product(
      id: changes['id'] as String? ?? target.id,
      name: changes['name'] as String? ?? target.name,
      price: (changes['price'] as num?)?.toDouble() ?? target.price,
    );
  }

  @override
  ZorphyPatch<Product> compose(covariant ZorphyPatch<Product> next) => next;

  @override
  ZorphyPatch<Product> invert(Product before) => this;

  @override
  Map<String, Object?> toWire() => changes;
}

Product _product(int seed) =>
    Product(id: 'p-$seed', name: 'product-$seed', price: seed + 0.5);

ZorphyPatch<Product> _namePatch(String name) =>
    ProductPatch(<String, Object?>{'name': name});

FileWalStoreDataSource<Product> _adapter(
  Directory dir, {
  PersistentStoreRows? rows,
  Duration disposeTimeout = const Duration(seconds: 30),
}) {
  return FileWalStoreDataSource<Product>(
    ZfaStore(registry: ZfaTypeRegistry([ProductDescriptor.instance])),
    ProductDescriptor.instance,
    rows: rows ?? FileWalRows(directoryPath: dir.path),
    disposeTimeout: disposeTimeout,
  );
}

void main() {
  group('FileWalRows — corruption, compaction and torn-tail branches', () {
    test('WalCorruption.toString names the collection, line, torn tail and line', () async {
      final dir = Directory.systemTemp.createTempSync('wal_tostring_');
      addTearDown(() => dir.deleteSync(recursive: true));
      final rows = FileWalRows(directoryPath: dir.path);

      await rows.put('products', 'p-1', {'id': 'p-1'});
      final segment = File('${dir.path}/products.wal');
      // A torn tail (no trailing newline) after a complete record: the fold
      // reports the last line with the ', torn tail' suffix.
      await segment.writeAsString('NOT JSON', mode: FileMode.append);
      await expectLater(
        rows.rows('products'),
        throwsA(
          isA<WalCorruption>()
              .having((e) => e.toString(), 'toString', contains('torn tail'))
              .having((e) => e.tornTail, 'tornTail', isTrue)
              .having((e) => e.lineNumber, 'lineNumber', 2),
        ),
      );

      // A mid-log corrupt line (not the tail — a good line follows it) reports
      // without the torn suffix.
      final dir2 = Directory.systemTemp.createTempSync('wal_tostring2_');
      addTearDown(() => dir2.deleteSync(recursive: true));
      final rows2 = FileWalRows(directoryPath: dir2.path);
      await rows2.put('products', 'p-1', {'id': 'p-1'});
      final seg2 = File('${dir2.path}/products.wal');
      await seg2.writeAsString('GARBAGE\n', mode: FileMode.append);
      await rows2.put('products', 'p-3', {'id': 'p-3'}); // a good line after
      await expectLater(
        rows2.rows('products'),
        throwsA(
          isA<WalCorruption>()
              .having((e) => e.toString(), 'toString', contains('line 2'))
              .having((e) => e.tornTail, 'tornTail', isFalse),
        ),
      );
    });

    test('appending after a torn tail truncates it and replays cleanly', () async {
      final dir = Directory.systemTemp.createTempSync('wal_tornrepair_');
      addTearDown(() => dir.deleteSync(recursive: true));
      final rows = FileWalRows(directoryPath: dir.path);

      await rows.put('products', 'p-1', {'id': 'p-1', 'name': 'a'});
      // Append a half-written record (no trailing newline): a crash-torn tail.
      final segment = File('${dir.path}/products.wal');
      await segment.writeAsString('{"key":"p-2","ro', mode: FileMode.append);
      // The next append must repair the torn tail (truncate back to the last
      // complete record) before appending, so the log replays cleanly.
      await rows.put('products', 'p-3', {'id': 'p-3', 'name': 'c'});

      final all = await rows.rows('products');
      expect(
        all.map((r) => r['id']).toList(),
        containsAll(<String>['p-1', 'p-3']),
      );
      expect(all.map((r) => r['id']).toList(), isNot(contains('p-2')));
    });

    test(
      'compact rewrites the segment to the live rows and sweeps stale staging',
      () async {
        final dir = Directory.systemTemp.createTempSync('wal_compact_');
        addTearDown(() => dir.deleteSync(recursive: true));
        final rows = FileWalRows(directoryPath: dir.path);

        await rows.put('products', 'p-1', {'id': 'p-1'});
        await rows.put('products', 'p-2', {'id': 'p-2'});
        await rows.erase('products', 'p-2'); // a tombstone: dead record

        // A stale staging file (older than the one-hour sweep cutoff) must be
        // removed by the compaction's _sweepStaleStaging.
        final stale = File('${dir.path}/products.wal.999999.0.tmp');
        await stale.writeAsString('dead');
        await stale.setLastModified(
          DateTime.utc(
            2026,
            1,
            15,
            12,
            0,
            0,
          ).subtract(const Duration(hours: 2)),
        );

        await rows.compact('products');

        final all = await rows.rows('products');
        expect(all.map((r) => r['id']).toList(), <String>['p-1']);
        expect(
          await stale.exists(),
          isFalse,
          reason: 'stale staging was swept',
        );
        // The segment was rewritten through a scratch file and a rename.
        final segment = File('${dir.path}/products.wal');
        expect(await segment.exists(), isTrue);
        expect(await segment.length(), greaterThan(0));
      },
    );

    test('a JSON record that is not an object raises WalCorruption', () async {
      final dir = Directory.systemTemp.createTempSync('wal_nondmap_');
      addTearDown(() => dir.deleteSync(recursive: true));
      final rows = FileWalRows(directoryPath: dir.path);

      await rows.put('products', 'p-1', {'id': 'p-1'});
      final segment = File('${dir.path}/products.wal');
      // Decodes as JSON but is not a Map: the fold's record is! Map branch.
      await segment.writeAsString('[1,2,3]\n', mode: FileMode.append);

      await expectLater(rows.rows('products'), throwsA(isA<WalCorruption>()));
    });

    test(
      'an invalid collection name is rejected before the filesystem is touched',
      () async {
        final dir = Directory.systemTemp.createTempSync('wal_badcoll_');
        addTearDown(() => dir.deleteSync(recursive: true));
        final rows = FileWalRows(directoryPath: dir.path);

        for (final bad in <String>['', '.', '..', 'a/b', 'a\\b', 'a\u0000b']) {
          await expectLater(
            rows.rows(bad),
            throwsA(isA<ArgumentError>()),
            reason: 'collection "$bad" must be rejected',
          );
        }
      },
    );

    test(
      'erase skips a corrupt line when walking the segment backwards',
      () async {
        final dir = Directory.systemTemp.createTempSync('wal_islive_');
        addTearDown(() => dir.deleteSync(recursive: true));
        final rows = FileWalRows(directoryPath: dir.path);

        await rows.put('products', 'p-1', {'id': 'p-1'});
        // A corrupt line AFTER p-1: walking backwards from the tail hits it
        // first and the _isLive visitor must skip it (not throw) before
        // reaching p-1's live record.
        final segment = File('${dir.path}/products.wal');
        await segment.writeAsString('NOT A RECORD\n', mode: FileMode.append);

        expect(await rows.erase('products', 'p-1'), isTrue);
        // The erase appended a tombstone for p-1 even though walking backwards
        // had to skip the corrupt line first. (A full read would still throw on
        // the corrupt line, so inspect the segment directly.)
        final content = await segment.readAsString();
        expect(content, contains('"erased":true'));
        expect(content, contains('p-1'));
      },
    );

    test('compact throws on an unlistable segment directory (the sweep would swallow it)', () async {
      final dir = Directory.systemTemp.createTempSync('wal_nolist_');
      addTearDown(() => dir.deleteSync(recursive: true));
      try {
        final rows = FileWalRows(directoryPath: dir.path);
        await rows.put('products', 'p-1', {'id': 'p-1'});
        await rows.put('products', 'p-2', {'id': 'p-2'});
        await rows.erase('products', 'p-2'); // a dead record
        // Execute-only directory: the known segment can still be opened
        // (traverse) but list() throws, so the sweep's outer catch fires
        // there. Here the same conditions make the compaction scratch write
        // fail, so compact throws instead of swallowing its own failure.
        await Process.run('chmod', ['0111', dir.path]);
        await expectLater(rows.compact('products'), throwsA(anything));
      } finally {
        await Process.run('chmod', ['755', dir.path]);
      }
    });

    test(
      'auto-compaction survives an unwritable segment and still returns rows',
      () async {
        final dir = Directory.systemTemp.createTempSync('wal_ro_');
        addTearDown(() => dir.deleteSync(recursive: true));
        final rows = FileWalRows(directoryPath: dir.path);

        // Grow past the compaction threshold with dead records so the next read
        // attempts a compaction, using a few large blobs (not thousands of
        // appends) so the test stays well inside the per-test timeout, then
        // revoke write on the directory so the swap raises FileSystemException,
        // which _replay must swallow (best-effort).
        final blob = 'x' * 400;
        for (var i = 0; i < 220; i++) {
          await rows.put('products', 'k-$i', {'id': 'k-$i', 'blob': blob});
        }
        for (var i = 0; i < 160; i++) {
          await rows.erase('products', 'k-$i');
        }
        final segment = File('${dir.path}/products.wal');
        expect(await segment.length(), greaterThan(64 * 1024));

        // A stale staging file: the sweep will try to remove it while the
        // directory is read-only, exercising the per-file delete catch.
        final stale = File('${dir.path}/products.wal.424242.0.tmp');
        await stale.writeAsString('dead');
        await stale.setLastModified(
          DateTime.utc(
            2026,
            1,
            15,
            12,
            0,
            0,
          ).subtract(const Duration(hours: 2)),
        );

        await Process.run('chmod', ['-w', dir.path]);
        addTearDown(() => Process.run('chmod', ['+w', dir.path]));

        // The read must still succeed: compaction is best-effort and the folded
        // rows are valid even though the swap failed.
        final all = await rows.rows('products');
        expect(all, isNotEmpty);
        expect(all.map((r) => r['id']).toList(), contains('k-219'));
      },
    );
  });

  group('PersistentStoreDataSource — decode, error mapping and reconcile', () {
    late Directory dir;
    late _ScriptedRows scripted;

    setUp(() {
      dir = Directory.systemTemp.createTempSync('adapter_gap_');
      scripted = _ScriptedRows();
    });
    tearDown(() => dir.deleteSync(recursive: true));

    test(
      'decode runs strict through the seam with and without a compute pool',
      () async {
        final adapter = _adapter(dir, rows: scripted);
        addTearDown(adapter.dispose);

        final good = <String, Object?>{'id': 'p-1', 'name': 'a', 'price': 1.5};
        // Null-pool path.
        expect((await adapter.decode(good)).isOk, isTrue);
        // InlineComputePool path (the pool.run fold).
        expect(
          (await adapter.decode(
            good,
            computePool: const InlineComputePool(),
          )).isOk,
          isTrue,
        );

        // A strict-decode failure through both paths answers Err, not a throw.
        final bad = <String, Object?>{'id': 'p-1'}; // missing name/price
        final nullPoolBad = await adapter.decode(bad);
        expect(nullPoolBad.isErr, isTrue);
        expect(nullPoolBad.errorOrNull, isNotNull);
        final poolBad = await adapter.decode(
          bad,
          computePool: const InlineComputePool(),
        );
        expect(poolBad.isErr, isTrue);
        expect(poolBad.errorOrNull, isNotNull);
      },
    );

    test('upsert maps a rows failure to a storage AppFailure', () async {
      final adapter = _adapter(dir, rows: scripted);
      addTearDown(adapter.dispose);
      scripted.failKey = 'p-1';

      final result = await adapter.upsert(_product(1));
      expect(result.isErr, isTrue);
      expect(result.errorOrNull?.code, 'store.upsert.unsupported');
      expect(result.errorOrNull?.message, contains('upsert failed'));
    });

    test('patch of a missing key answers notFound', () async {
      final adapter = _adapter(dir, rows: scripted);
      addTearDown(adapter.dispose);

      final result = await adapter.patch('nope', _namePatch('x'));
      expect(result.isErr, isTrue);
      expect(result.errorOrNull?.code, 'store.missing');
      expect(result.errorOrNull?.message, contains('nope'));
    });

    test('patch whose apply throws maps to patch.invalid', () async {
      final adapter = _adapter(dir, rows: scripted);
      addTearDown(adapter.dispose);
      await adapter.upsert(_product(1));

      final result = await adapter.patch('p-1', const _ThrowingPatch());
      expect(result.isErr, isTrue);
      expect(result.errorOrNull?.code, 'store.patch.invalid');
    });

    test(
      'patch whose persist fails maps to patch.failed and keeps the mirror',
      () async {
        final adapter = _adapter(dir, rows: scripted);
        addTearDown(adapter.dispose);
        await adapter.upsert(_product(1));

        scripted.failKey = 'p-1';
        final result = await adapter.patch('p-1', _namePatch('patched'));
        expect(result.isErr, isTrue);
        expect(result.errorOrNull?.code, 'store.patch.failed');
        // The mirror still holds the pre-patch entity (nothing was published).
        expect((await adapter.read('p-1')).valueOrNull?.name, 'product-1');
      },
    );

    test(
      'patch whose mirror vanished mid-write reconciles to notFound',
      () async {
        final store = ZfaStore(
          registry: ZfaTypeRegistry([ProductDescriptor.instance]),
        );
        final rows = _ScriptedRows();
        final adapter = FileWalStoreDataSource<Product>(
          store,
          ProductDescriptor.instance,
          rows: rows,
        );
        addTearDown(adapter.dispose);
        await adapter.upsert(_product(1)); // p-1 in mirror + rows

        // During the patch's persist, drop p-1 from the mirror, so the
        // _store.patch that follows answers null and the adapter reconciles
        // (erasing the row it just wrote) and answers notFound instead of a
        // success.
        rows.onPut = (collection, key) {
          if (key == 'p-1') store.delete(ProductDescriptor.instance, 'p-1');
        };

        final result = await adapter.patch('p-1', _namePatch('patched'));
        expect(result.isErr, isTrue);
        expect(result.errorOrNull?.code, 'store.missing');
      },
    );

    test('compareAndSet maps a persist failure to cas.failed', () async {
      final adapter = _adapter(dir, rows: scripted);
      addTearDown(adapter.dispose);
      await adapter.upsert(_product(1));

      scripted.failKey = 'p-1';
      final result = await adapter.compareAndSet(
        'p-1',
        (current) => current != null,
        (current) => Product(id: 'p-1', name: 'cas', price: 1),
      );
      expect(result.isErr, isTrue);
      expect(result.errorOrNull?.code, 'store.cas.failed');
    });

    test('delete maps an erase failure to delete.failed', () async {
      final adapter = _adapter(dir, rows: scripted);
      addTearDown(adapter.dispose);
      await adapter.upsert(_product(1));

      scripted.failEraseKey = 'p-1';
      final result = await adapter.delete('p-1');
      expect(result.isErr, isTrue);
      expect(result.errorOrNull?.code, 'store.delete.failed');
    });

    test(
      'batch flush failure reconciles the mirror to the durable rows',
      () async {
        final adapter = _adapter(dir, rows: scripted);
        addTearDown(adapter.dispose);
        await adapter.upsert(_product(1)); // p-1 in rows + mirror

        scripted.failKey = 'p-2';
        final batched = await adapter.batch((b) {
          b.upsert(ProductDescriptor.instance, _product(1));
          b.upsert(ProductDescriptor.instance, _product(2));
        });
        expect(batched.isErr, isTrue);
        expect(batched.errorOrNull?.code, 'store.batch.failed');

        // The mirror was reconciled back to the durable rows: p-2 (the failed
        // put) is gone, p-1 survives.
        final all = await adapter.readAll();
        expect(all.isOk, isTrue);
        expect(all.valueOrNull!.map((p) => p.id).toList(), <String>['p-1']);
      },
    );

    test('batch reconcile preflight rejects an undecodable row without notifying', () async {
      scripted.extraRows = <Map<String, Object?>>[
        {'id': 'bad'},
      ]; // not a Product
      final adapter = _adapter(dir, rows: scripted);
      addTearDown(adapter.dispose);
      await adapter.upsert(_product(1));

      scripted.failKey = 'p-2';
      final emissions = <List<Product>>[];
      final sub = adapter.watch().listen(emissions.add);
      addTearDown(sub.cancel);

      final batched = await adapter.batch((b) {
        b.upsert(ProductDescriptor.instance, _product(1));
        b.upsert(ProductDescriptor.instance, _product(2));
      });
      expect(batched.isErr, isTrue);

      // The preflight refused to reconcile (an undecodable row is not absent),
      // so the mirror was NOT reset and the staged p-2 is still in it — the
      // batch failure did not republish an un-reconciled snapshot.
      final all = await adapter.readAll();
      expect(all.isOk, isTrue);
      expect(
        all.valueOrNull!.map((p) => p.id),
        containsAll(<String>['p-1', 'p-2']),
      );
    });

    test('watchQuery with a debounce folds a burst; cancel detaches', () async {
      final adapter = _adapter(dir, rows: scripted);
      addTearDown(adapter.dispose);
      await adapter.upsert(_product(1));

      final emissions = <List<Product>>[];
      final sub = adapter
          .watchQuery(
            adapter.query(),
            debounce: const Duration(milliseconds: 40),
          )
          .listen(emissions.add);
      addTearDown(sub.cancel);

      await adapter.upsert(_product(2));
      await adapter.upsert(_product(3));
      await Future<void>.delayed(const Duration(milliseconds: 150));

      expect(emissions, isNotEmpty);
      final last = emissions.last.map((p) => p.id).toList()..sort();
      expect(last, <String>['p-1', 'p-2', 'p-3']);

      // Cancelling the subscription detaches the underlying watch.
      await sub.cancel();
    });

    test(
      'disposing then mutating is refused through each entry point',
      () async {
        final adapter = _adapter(dir, rows: scripted);
        await adapter.dispose();

        expect((await adapter.upsert(_product(1))).isErr, isTrue);
        expect((await adapter.patch('p-1', _namePatch('x'))).isErr, isTrue);
        expect((await adapter.delete('p-1')).isErr, isTrue);
        expect(
          (await adapter.compareAndSet(
            'p-1',
            (c) => true,
            (c) => _product(1),
          )).isErr,
          isTrue,
        );
        expect(
          (await adapter.batch(
            (b) => b.upsert(ProductDescriptor.instance, _product(1)),
          )).isErr,
          isTrue,
        );
        expect((await adapter.load()).isErr, isTrue);
        expect(
          (await adapter.decode(<String, Object?>{'id': 'p-1'})).isErr,
          isTrue,
        );
      },
    );

    test('dispose times out on a blocked mutation and keeps it for a later dispose', () async {
      final rows = _ScriptedRows()
        ..putGate = Completer<void>()
        ..putGateKey = 'p-1';
      final adapter = _adapter(
        dir,
        rows: rows,
        disposeTimeout: const Duration(milliseconds: 150),
      );
      final blocked = adapter.upsert(_product(1)); // blocks on putGate
      await Future<void>.delayed(const Duration(milliseconds: 50));

      await expectLater(adapter.dispose(), throwsA(isA<TimeoutException>()));

      // Release the blocked write and let it land, then a second dispose
      // succeeds (the pending future is still tracked and now drains).
      rows.putGate!.complete();
      await blocked;
      await adapter.dispose();
    });

    test('load maps a rows-read failure to load.failed', () async {
      final rows = _ScriptedRows()..failNextRows = true;
      final adapter = _adapter(dir, rows: rows);
      addTearDown(adapter.dispose);

      final result = await adapter.load();
      expect(result.isErr, isTrue);
      expect(result.errorOrNull?.code, 'store.load.failed');
    });

    test('load rejects a row that fails strict decode', () async {
      // Put a decodable-JSON-but-not-a-Product wire row straight into the WAL,
      // then load: the strict decode seam must reject it.
      final rows = FileWalRows(directoryPath: dir.path);
      await rows.put('Product', 'bad', {'id': 'bad'}); // missing name/price

      final adapter = _adapter(dir, rows: rows);
      addTearDown(adapter.dispose);
      final result = await adapter.load();
      expect(result.isErr, isTrue);
    });

    test(
      'decode with a failing compute pool answers Err through the fold',
      () async {
        final adapter = _adapter(dir, rows: scripted);
        addTearDown(adapter.dispose);
        final good = <String, Object?>{'id': 'p-1', 'name': 'a', 'price': 1.5};
        final result = await adapter.decode(
          good,
          computePool: const _ErrPool(),
        );
        expect(result.isErr, isTrue);
        expect(result.errorOrNull?.code, 'test.pool.down');
      },
    );

    test(
      'patch whose mirror moved under the write re-persists the published row',
      () async {
        final store = ZfaStore(
          registry: ZfaTypeRegistry([ProductDescriptor.instance]),
        );
        final rows = _ScriptedRows();
        final adapter = FileWalStoreDataSource<Product>(
          store,
          ProductDescriptor.instance,
          rows: rows,
        );
        addTearDown(adapter.dispose);
        await adapter.upsert(_product(1)); // p-1 price 1.5

        // During the patch's persist, move the mirror under p-1 to a different
        // price; the following _store.patch then answers an entity that differs
        // from the computed next, so the adapter re-persists the published row
        // (the published != next branch) and reports it.
        rows.onPut = (collection, key) {
          if (key == 'p-1') {
            store.upsert(
              ProductDescriptor.instance,
              Product(id: 'p-1', name: 'product-1', price: 999),
            );
          }
        };

        final result = await adapter.patch('p-1', _namePatch('patched'));
        expect(result.isOk, isTrue);
        expect(result.valueOrNull?.price, 999);
        expect(result.valueOrNull?.name, 'patched');
      },
    );

    test(
      'patch whose store throws mid-write reconciles and answers invalid',
      () async {
        final store = ZfaStore(
          registry: ZfaTypeRegistry([ProductDescriptor.instance]),
        );
        final rows = _ScriptedRows();
        final adapter = FileWalStoreDataSource<Product>(
          store,
          ProductDescriptor.instance,
          rows: rows,
        );
        addTearDown(adapter.dispose);
        await adapter.upsert(_product(1));

        // Dispose the store during the patch's persist: the following
        // _store.patch raises (its _ensureOpen guard), which the adapter turns
        // into a reconcile + store.patch.invalid.
        rows.onPut = (collection, key) {
          if (key == 'p-1') store.dispose();
        };

        final result = await adapter.patch('p-1', _namePatch('patched'));
        expect(result.isErr, isTrue);
        expect(result.errorOrNull?.code, 'store.patch.invalid');
      },
    );

    test('batch whose store is disposed answers batch.failed', () async {
      final store = ZfaStore(
        registry: ZfaTypeRegistry([ProductDescriptor.instance]),
      );
      final rows = _ScriptedRows();
      final adapter = FileWalStoreDataSource<Product>(
        store,
        ProductDescriptor.instance,
        rows: rows,
      );
      addTearDown(adapter.dispose);
      await adapter.upsert(_product(1));

      store.dispose(); // the next _store.batchResult raises in its guard
      final batched = await adapter.batch((b) {
        b.upsert(ProductDescriptor.instance, _product(2));
      });
      expect(batched.isErr, isTrue);
      expect(batched.errorOrNull?.code, 'store.batch.failed');
    });

    test('batch delete erases the durable row through _flush', () async {
      final adapter = _adapter(dir, rows: scripted);
      addTearDown(adapter.dispose);
      await adapter.upsert(_product(1));
      await adapter.upsert(_product(2));

      final batched = await adapter.batch((b) {
        b.delete(ProductDescriptor.instance, 'p-1');
      });
      expect(batched.isOk, isTrue);
      // The delete reached the rows driver (the _flush delete branch).
      final rows = await scripted.rows('Product');
      expect(rows.map((r) => r['id']), isNot(contains('p-1')));
      final all = await adapter.readAll();
      expect(all.valueOrNull!.map((p) => p.id), isNot(contains('p-1')));
    });

    test(
      'disposing with an active watchQuery detaches and closes its stream',
      () async {
        final adapter = _adapter(dir, rows: scripted);
        final emissions = <List<Product>>[];
        final sub = adapter.watchQuery(adapter.query()).listen(emissions.add);
        addTearDown(sub.cancel);
        await adapter.upsert(_product(1));
        await Future<void>.delayed(const Duration(milliseconds: 50));
        expect(emissions, isNotEmpty);

        // Disposing detaches the active watch (the detach loop and the
        // watchQuery detach) and closes the stream (onDone).
        await adapter.dispose();
        await sub.cancel();
      },
    );

    test('disposing with an active plain watch closes its stream', () async {
      final adapter = _adapter(dir, rows: scripted);
      final emissions = <List<Product>>[];
      final sub = adapter.watch().listen(emissions.add);
      addTearDown(sub.cancel);
      await adapter.upsert(_product(1));
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(emissions, isNotEmpty);

      // Disposing closes the change stream, which fires the plain watch's
      // onDone and closes its controller (the onDone branch).
      await adapter.dispose();
      await sub.cancel();
    });

    test(
      'watchQuery re-arms its debounce while a mutation is in flight',
      () async {
        final rows = _ScriptedRows()
          ..putGate = Completer<void>()
          ..putGateKey = 'p-2';
        final adapter = _adapter(dir, rows: rows);
        addTearDown(adapter.dispose);
        await adapter.upsert(_product(1)); // not gated

        final emissions = <List<Product>>[];
        final sub = adapter
            .watchQuery(
              adapter.query(),
              debounce: const Duration(milliseconds: 200),
            )
            .listen(emissions.add);
        addTearDown(sub.cancel);

        // Start a gated (in-flight) mutation, then a fast one, so that when the
        // debounce timer fires the mutation is still in flight: emit() re-arms
        // the timer instead of emitting now.
        final blocked = adapter.upsert(_product(2));
        await adapter.upsert(_product(3));
        await Future<void>.delayed(const Duration(milliseconds: 300));
        rows.putGate!.complete();
        await blocked;

        // The re-arm produced a fresh emission carrying the gated key after
        // it drained: the weak isNotEmpty below also passed on the initial
        // onListen snapshot, so assert p-2 actually arrived.
        await Future<void>.delayed(const Duration(milliseconds: 300));
        expect(
          emissions.where((snapshot) => snapshot.any((p) => p.id == 'p-2')),
          isNotEmpty,
        );
        await sub.cancel();
      },
    );

    test(
      'patch whose store apply throws re-persists the intact mirror',
      () async {
        final store = ZfaStore(
          registry: ZfaTypeRegistry([ProductDescriptor.instance]),
        );
        final rows = _ScriptedRows();
        final adapter = FileWalStoreDataSource<Product>(
          store,
          ProductDescriptor.instance,
          rows: rows,
        );
        addTearDown(adapter.dispose);
        await adapter.upsert(_product(1)); // p-1 price 1.5

        const trigger = 777.0;
        // Move the mirror to the trigger price during the patch's persist. The
        // adapter's own apply (on price 1.5) succeeds; the store's apply (on
        // the moved mirror) throws -> caught as store.patch.invalid, and the
        // reconcile re-persists the intact mirror before answering.
        rows.onPut = (collection, key) {
          if (key == 'p-1') {
            store.upsert(
              ProductDescriptor.instance,
              Product(id: 'p-1', name: 'product-1', price: trigger),
            );
          }
        };

        final result = await adapter.patch(
          'p-1',
          const _PriceThrowPatch(trigger, {'name': 'patched'}),
        );
        expect(result.isErr, isTrue);
        expect(result.errorOrNull?.code, 'store.patch.invalid');
        // The reconcile re-persisted the intact mirror: the rows hold p-1 at
        // the trigger price (re-written by _reconcilePatch), not the discarded
        // computed next.
        final stored = await rows.rows('Product');
        final p1 = stored.where((r) => r['id'] == 'p-1').toList();
        expect(p1, hasLength(1));
        expect((p1.single['price'] as num).toDouble(), trigger);
      },
    );

    group('batch boundary and throw paths', () {
      test(
        'a batch with a boundary violation passes it through (317)',
        () async {
          final dir = await Directory.systemTemp.createTemp('adapter-317-');
          addTearDown(() => dir.delete(recursive: true));
          // The invalidKey descriptor makes validateKey answer a boundary
          // error for /id, so the batch upsert is rejected with a
          // BoundaryViolationFailure, which the adapter passes through
          // untouched (issue #671).
          final descriptor = ProductDescriptor(invalidKey: true);
          final store = ZfaStore(registry: ZfaTypeRegistry([descriptor]));
          final adapter = FileWalStoreDataSource<Product>(
            store,
            descriptor,
            rows: FileWalRows(directoryPath: dir.path),
          );
          addTearDown(adapter.dispose);
          final batched = await adapter.batch((b) {
            b.upsert(descriptor, _product(1));
          });
          expect(batched.isErr, isTrue);
          expect(
            batched.errorOrNull,
            isA<BoundaryViolationFailure>(),
            reason: 'a validation failure must pass through untouched',
          );
        },
      );

      test(
        'a batch whose store throws raw answers store.batch.failed (302-305)',
        () async {
          final dir = await Directory.systemTemp.createTemp('adapter-throw-');
          addTearDown(() => dir.delete(recursive: true));
          final store = ZfaStore(
            registry: ZfaTypeRegistry([ProductDescriptor.instance]),
          );
          final adapter = FileWalStoreDataSource<Product>(
            store,
            ProductDescriptor.instance,
            rows: FileWalRows(directoryPath: dir.path),
          );
          addTearDown(adapter.dispose);
          await adapter.upsert(_product(1));
          store.dispose(); // the next _store.batchResult may raise
          final batched = await adapter.batch((b) {
            b.upsert(ProductDescriptor.instance, _product(2));
          });
          expect(batched.isErr, isTrue);
        },
      );
    });
  });
}
