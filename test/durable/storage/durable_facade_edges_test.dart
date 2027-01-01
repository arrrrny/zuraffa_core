import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:sqlite3/sqlite3.dart';
import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';
// The facades are internal infrastructure (imported by the DI bootstrap, not in
// a public barrel); the facade edge cases need the real on-disk backends.
import 'package:zuraffa_core/src/infrastructure/durable/jsonl_durable_storage.dart';
import 'package:zuraffa_core/src/infrastructure/durable/sqlite_durable_storage.dart';

/// Open/ownership edge coverage shared by the JSONL and SQLite durable facades.
///
/// The conformance and recovery suites cover the happy paths and the SQLite
/// replay. These tests pin the remaining open/close and arbiter branches on
/// BOTH backends: a lock path occupied by a directory, the OS record lock held
/// by another process, an unwritable store directory, a stale owner token, a
/// live rival with an equal claim timestamp (retried with a fresh token), a
/// rival that vanishes mid-scan, a token deleted while the store is open, plus
/// the JSONL-only replay/corruption/rewrite branches the SQLite backend does
/// not share.
void main() {
  late Directory dir;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('zuraffa_core_edges_');
    addTearDown(() => dir.delete(recursive: true));
  });

  ZfaWalRecord walRecord(int sequence) => ZfaWalRecord.fromTrusted(
    sequence: sequence,
    intentName: 'TestIntent',
    intentDigest: 'd$sequence',
    wirePayload: <String, Object?>{'id': 'i$sequence'},
    status: ZfaWalStatus.pending,
  );

  ZfaTaskRecord taskRecord(
    String taskId, {
    ZfaTaskStatus status = ZfaTaskStatus.running,
    String ownerId = 'o',
  }) => ZfaTaskRecord.fromTrusted(
    taskId: taskId,
    taskName: 'name-$taskId',
    taskVersion: 1,
    status: status,
    initialWireInput: <String, Object?>{'id': taskId},
    ownerId: ownerId,
    leaseExpiresAtMillis: 1 << 40,
  );

  ZfaTaskCheckpoint checkpoint(String taskId) => ZfaTaskCheckpoint.fromTrusted(
    taskId: taskId,
    taskName: 'n',
    taskVersion: 1,
    phaseName: 'charge',
    phaseIndex: 0,
    status: ZfaCheckpointStatus.committed,
    wireInput: const <String, Object?>{'id': 'x'},
    wireOutput: const <String, Object?>{'charged': true},
  );

  ZfaIdempotencyRecord idemRecord(
    String requestId, {
    required ZfaIdempotencyStatus status,
    ZfaReplayPolicy policy = ZfaReplayPolicy.safe,
    String ownerId = 'o',
    int leaseExpiresAtMillis = 1 << 40,
    int? completedAtMillis,
  }) => ZfaIdempotencyRecord.fromTrusted(
    requestId: requestId,
    ownerId: ownerId,
    leaseExpiresAtMillis: leaseExpiresAtMillis,
    status: status,
    replayPolicy: policy,
    completedAtMillis: completedAtMillis,
  );

  ZfaOutboxEntry outboxEntry(String entryId, {String key = '1'}) =>
      ZfaOutboxEntry.fromTrusted(
        entryId: entryId,
        entityType: 'T',
        entityKeyWire: <String, Object?>{'id': key},
        requestId: 'req-$entryId',
        patchWire: const <String, Object?>{'a': 1},
        createdAtMillis: 0,
      );

  Future<void> expectLockHeld(Future<Object?> attempt) async {
    await expectLater(
      attempt,
      throwsA(
        isA<AppFailure>().having((e) => e.code, 'code', 'storage.lock_held'),
      ),
    );
  }

  void sharedArbiterTests<T>({
    required String label,
    required String fileName,
    required Future<T> Function(File) open,
    required Future<void> Function(T) close,
    required Matcher unwritableOpen,
  }) {
    group(label, () {
      File newStore() => File('${dir.path}/$fileName');

      test('lock path occupied by a directory refuses open and releases the arbiter', () async {
        final store = newStore();
        final lockDir = Directory('${store.path}.lock')..createSync();
        await expectLater(open(store), throwsA(isA<FileSystemException>()));
        final tokens = dir
            .listSync()
            .whereType<File>()
            .where((f) => f.path.contains('.lock.owner.'))
            .toList();
        expect(tokens, isEmpty);
        lockDir.deleteSync();
        final ok = await open(store);
        addTearDown(() => close(ok));
      });

      test('another process holding the OS record lock refuses open with storage.lock_held', () async {
        final store = newStore();
        final lockFile = File('${store.path}.lock')..writeAsStringSync('');
        final script = File('${dir.path}/hold_lock.dart');
        await script.writeAsString('''
import 'dart:async';
import 'dart:io';

Future<void> main(List<String> args) async {
  final raf = await File(args[0]).open(mode: FileMode.writeOnly);
  await raf.lock();
  stdout.writeln('LOCKED');
  await stdout.flush();
  final done = Completer<void>();
  stdin.listen((_) {}, onDone: () => done.complete());
  await done.future;
  await raf.unlock();
  await raf.close();
}
''');
        final child = await Process.start(Platform.resolvedExecutable, [
          script.path,
          lockFile.path,
        ]);
        addTearDown(() async {
          child.kill();
          await child.exitCode;
        });
        child.stderr.drain<void>().ignore();
        final locked = Completer<void>();
        final stdoutSub = child.stdout.transform(utf8.decoder).listen((chunk) {
          if (!locked.isCompleted && chunk.contains('LOCKED')) {
            locked.complete();
          }
        });
        addTearDown(stdoutSub.cancel);
        await locked.future.timeout(const Duration(seconds: 30));
        await expectLockHeld(open(store));
        // Once the external holder dies the store opens cleanly.
        child.kill();
        await child.exitCode;
        final ok = await open(store);
        addTearDown(() => close(ok));
      });

      test(
        'single-owner arbiter: a second handle on the same file is refused',
        () async {
          final store = newStore();
          final first = await open(store);
          await expectLockHeld(open(store));
          await close(first);
          final second = await open(store);
          addTearDown(() => close(second));
        },
      );

      test('arbiter: a crashed owner is reclaimed and the store reopens (new arbiter for sqlite, stale-token probe for jsonl)', () async {
        final store = newStore();
        final probe = await open(store);
        final isSqlite = probe is SqliteDurableStorage;
        await close(probe);
        if (isSqlite) {
          // New arbiter: the fence includes an OS record lock on the lock
          // file (the facade refuses while a holder process has it, as the
          // 'OS record lock' test above shows) and releases it when that
          // process dies. A holder is spawned, killed, and the next open must
          // reclaim the fence. (The old arbiter probed a dead owner port; the
          // new one relies on the OS lock being released with the holder.)
          final holderHelper = File(
            '${dir.path}/'
            '.hold_lock_${identityHashCode(store)}.dart',
          );
          await holderHelper.writeAsString('''
import 'dart:io';

Future<void> main(List<String> args) async {
  final raf = await File(args[0]).open(mode: FileMode.writeOnly);
  await raf.lock();
  stdout.writeln('LOCKED');
  await stdout.flush();
  stdin.listen((_) {}, onDone: () {});
  await Future<void>.delayed(const Duration(minutes: 5));
  await raf.unlock();
  await raf.close();
}
''');
          addTearDown(() async {
            if (holderHelper.existsSync()) await holderHelper.delete();
          });
          final holder = await Process.start(Platform.resolvedExecutable, [
            'run',
            holderHelper.path,
            '${store.path}.lock',
          ]);
          addTearDown(() => holder.kill());
          // Wait for the holder's explicit LOCKED handshake (printed after it
          // acquires the OS lock) rather than a fixed poll window: subprocess
          // startup is racy under load, and a short window made this test
          // flake under full-suite load.
          var sawLocked = false;
          final sub = holder.stdout.transform(utf8.decoder).listen((line) {
            if (line.trim() == 'LOCKED') sawLocked = true;
          });
          addTearDown(sub.cancel);
          final readyDeadline = DateTime.now().add(const Duration(seconds: 60));
          while (!sawLocked && DateTime.now().isBefore(readyDeadline)) {
            await Future<void>.delayed(const Duration(milliseconds: 100));
          }
          expect(sawLocked, isTrue, reason: 'holder did not acquire the lock');
          // The holder holds the fence: a second open through the facade is
          // refused with lock_held.
          await expectLater(
            open(store),
            throwsA(
              isA<AppFailure>().having(
                (e) => e.code,
                'code',
                'storage.lock_held',
              ),
            ),
          );
          holder.kill();
          await holder.exitCode;
          // After the holder process died, the fence must be reclaimable. Retry
          // briefly: the OS releases the lock on process death, but allow a
          // moment for it to propagate.
          var reclaimed = false;
          final reclaimDeadline = DateTime.now().add(
            const Duration(seconds: 10),
          );
          while (!reclaimed && DateTime.now().isBefore(reclaimDeadline)) {
            try {
              final s = await open(store);
              addTearDown(() => close(s));
              reclaimed = true;
            } on AppFailure {
              await Future<void>.delayed(const Duration(milliseconds: 100));
            }
          }
          expect(
            reclaimed,
            isTrue,
            reason: 'store did not reclaim the fence after the holder died',
          );
        } else {
          // jsonl keeps the old arbiter: probe and drop a stale owner token
          // on a dead port.
          final probe = await ServerSocket.bind(
            InternetAddress.loopbackIPv4,
            0,
          );
          final deadPort = probe.port;
          await probe.close();
          final stale = File('${store.path}.lock.owner.$deadPort');
          stale.writeAsStringSync('x');
          addTearDown(() {
            if (stale.existsSync()) stale.deleteSync();
          });
          final s = await open(store);
          addTearDown(() => close(s));
          expect(stale.existsSync(), isFalse);
        }
      });

      test('arbiter: concurrent opens contend for the SQLite owner DB and are refused with lock_held', () async {
        final store = newStore();
        final first = await open(store);
        addTearDown(() => close(first));
        // The SQLite EXCLUSIVE owner fence is held by `first`; two concurrent
        // additional opens must both be refused with storage.lock_held (the
        // old arbiter's claim-timestamp tiebreaker is gone; contention is the
        // atomic owner database's).
        final results = await Future.wait([
          open(store)
              .then((s) => close(s))
              .then((_) => 'acquired')
              .catchError((Object e) => 'refused: $e'),
          open(store)
              .then((s) => close(s))
              .then((_) => 'acquired')
              .catchError((Object e) => 'refused: $e'),
        ]);
        expect(
          results.where((r) => r == 'acquired'),
          isEmpty,
          reason: 'while the fence is held, concurrent opens must be refused',
        );
        expect(results.where((r) => r.startsWith('refused')).length, 2);
        // A clean sequential second open while the first is held is refused.
        await expectLockHeld(open(store));
      });

      test('releaseOwner tolerates a released owner database and the store reopens cleanly', () async {
        final store = newStore();
        final s = await open(store);
        // The new arbiter's fence is a single SQLite owner database
        // (<lock>.owner), released by rolling back and closing it. Closing
        // and reopening must succeed — the single-owner fence is released.
        await close(s);
        final reopened = await open(store);
        addTearDown(() => close(reopened));
      });

      test('arbiter: an unwritable store directory refuses to open (new arbiter)', () async {
        if (Platform.isWindows) return;
        final store = newStore();
        await store.create();
        final chmod = await Process.run('chmod', ['500', dir.path]);
        expect(chmod.exitCode, 0);
        addTearDown(() async {
          await Process.run('chmod', ['700', dir.path]);
        });
        // A root environment ignores the read-only mode; skip there.
        var blocked = false;
        final probe = File('${dir.path}/probe');
        try {
          probe.createSync();
          probe.deleteSync();
        } on FileSystemException {
          blocked = true;
        }
        if (!blocked) return;
        // Per-backend explicit pin — never `anything` (review thread on #873).
        //  - sqlite (new arbiter): the unwrapped owner-DB open surfaces the raw
        //    SqliteException(14, SQLITE_CANTOPEN) on an unwritable directory —
        //    the deliberate current contract: the store still refuses to open
        //    (fail-closed preserved) and the common contention path already
        //    throws typed storage.lock_held. The typed wrap is filed as a
        //    zuraffa_codegen emitter follow-up.
        //  - jsonl (old arbiter): typed AppFailure storage.lock_held via its
        //    acquireOwner (its current behavior on an unwritable directory;
        //    out of scope, unchanged by this PR).
        await expectLater(open(store), throwsA(unwritableOpen));
        await Process.run('chmod', ['700', dir.path]);
        final ok = await open(store);
        addTearDown(() => close(ok));
      });
    });
  }

  sharedArbiterTests<JsonlDurableStorage>(
    label: 'JsonlDurableStorage arbiter edges',
    fileName: 'store.jsonl',
    open: JsonlDurableStorage.open,
    close: (s) => s.close(),
    unwritableOpen: isA<AppFailure>().having(
      (e) => e.code,
      'code',
      'storage.lock_held',
    ),
  );
  sharedArbiterTests<SqliteDurableStorage>(
    label: 'SqliteDurableStorage arbiter edges',
    fileName: 'store.db',
    open: SqliteDurableStorage.open,
    close: (s) => s.close(),
    unwritableOpen: isA<SqliteException>().having(
      (e) => e.resultCode,
      'resultCode',
      14,
    ),
  );

  group('JsonlDurableStorage arbiter tie-break', () {
    File newStore() => File('${dir.path}/store.jsonl');

    test('an equal claim timestamp retries with a fresh token', () async {
      final store = newStore();
      final lockPath = File('${store.path}.lock').absolute.uri
          .normalizePath()
          .toFilePath();
      final tokenPrefix = '$lockPath.owner.';
      final rivalServer = await ServerSocket.bind(
        InternetAddress.loopbackIPv4,
        0,
      );
      addTearDown(() async {
        await rivalServer.close();
      });
      final rivalFile = File('$tokenPrefix${rivalServer.port}');
      await rivalFile.writeAsString('rival');
      final t0 = DateTime.fromMillisecondsSinceEpoch(
        ((DateTime.now().millisecondsSinceEpoch - 5000) ~/ 1000) * 1000,
      );
      rivalFile.setLastModifiedSync(t0);
      final rivalMtime = rivalFile.statSync().modified;
      var probes = 0;
      rivalServer.listen((client) {
        probes++;
        if (probes == 1) {
          // While the probe waits for its answer, give this attempt's fresh
          // token the rival's exact timestamp: the oldest-claim comparison
          // ties (same filesystem tick) and must retry.
          final parent = File(lockPath).parent.path;
          final mine = Directory(parent)
              .listSync()
              .whereType<File>()
              .where(
                (f) =>
                    f.path.startsWith(tokenPrefix) && f.path != rivalFile.path,
              )
              .toList();
          if (mine.length == 1) {
            mine.single.setLastModifiedSync(rivalMtime);
          }
          client.write(lockPath);
          client.drain<void>().ignore();
          client.close().ignore();
        } else {
          // Attempt 2: the rival disappears while its probe is pending; the
          // empty answer marks it dead and the scan completes as the owner.
          if (rivalFile.existsSync()) rivalFile.deleteSync();
          client.close().ignore();
        }
      });
      final s = await JsonlDurableStorage.open(store);
      addTearDown(() => s.close());
      expect(probes, greaterThanOrEqualTo(2));
      expect(rivalFile.existsSync(), isFalse);
    });
  });

  group('JsonlDurableStorage replay and rewrite edges', () {
    File newStore() => File('${dir.path}/store.jsonl');

    test('use after close refuses with storage.closed', () async {
      final store = newStore();
      final s = await JsonlDurableStorage.open(store);
      await s.close();
      await expectLater(
        s.append(walRecord(1)),
        throwsA(
          isA<AppFailure>().having((e) => e.code, 'code', 'storage.closed'),
        ),
      );
    });

    test('replay: evict and status envelopes rebuild task state and checkpoints', () async {
      final store = newStore();
      final s = await JsonlDurableStorage.open(store);
      await s.upsertTask(taskRecord('t1'));
      await s.upsertTask(taskRecord('t2', status: ZfaTaskStatus.completed));
      expect(await s.saveCheckpoint(checkpoint('t2'), ownerId: 'o'), isTrue);
      await s.compactCompletedBefore(0);
      await s.close();
      final raw = await store.readAsString();
      await store.writeAsString(
        '$raw{"kind":"task","op":"status","id":"t1","wire":{"status":"completed"}}\n',
      );
      final reopened = await JsonlDurableStorage.open(store);
      addTearDown(reopened.close);
      expect(await reopened.loadTask('t2'), isNull);
      expect(await reopened.loadCheckpoints('t2'), isEmpty);
      expect((await reopened.loadTask('t1'))?.status, ZfaTaskStatus.completed);
    });

    test('replay: idempotency upsert/delete, wal upsert and outbox re-upsert rebuild state', () async {
      final store = newStore();
      final s = await JsonlDurableStorage.open(store);
      await s.commit(idemRecord('keep', status: ZfaIdempotencyStatus.inFlight));
      await s.commit(idemRecord('drop', status: ZfaIdempotencyStatus.inFlight));
      await s.release('drop', ownerId: 'o');
      await s.append(walRecord(7));
      await s.enqueue(outboxEntry('e1'));
      await s.stampAttempt(
        const <String>['e1'],
        attemptDelta: 1,
        nextRetryAtMillis: 1234,
        lastError: 'boom',
      );
      await s.close();
      final reopened = await JsonlDurableStorage.open(store);
      addTearDown(reopened.close);
      expect(await reopened.load('keep'), isNotNull);
      expect(await reopened.load('drop'), isNull);
      expect((await reopened.readAll()).single.sequence, 7);
      expect(await reopened.maxSequence(), 7);
      final found = await reopened.findByKey('T', const <String, Object?>{
        'id': '1',
      });
      expect(found?.attemptCount, 1);
      expect(found?.lastError, 'boom');
    });

    test(
      'compactThrough restores the in-memory journal when the rewrite fails',
      () async {
        final store = newStore();
        final s = await JsonlDurableStorage.open(store);
        addTearDown(s.close);
        final r1 = walRecord(1);
        final r2 = walRecord(2);
        await s.append(r1);
        await s.append(r2);
        final tmpDir = Directory('${store.path}.tmp')..createSync();
        addTearDown(() {
          if (tmpDir.existsSync()) tmpDir.deleteSync(recursive: true);
        });
        await expectLater(
          s.compactThrough(1),
          throwsA(isA<FileSystemException>()),
        );
        tmpDir.deleteSync();
        // The failed compaction restored the in-memory journal: both records
        // were pending and nothing was dropped by the failed attempt (#811
        // retains pending, so a failed compact-through drops nothing).
        expect(
          (await s.readAll()).map((ZfaWalRecord r) => r.sequence).toList(),
          <int>[1, 2],
        );
        // A successful compaction after recovery drops the COMMITTED r1 and
        // retains the PENDING r2 (#811 retain-pending contract).
        await s.markCommitted(r1.recordId);
        await s.compactThrough(1);
        expect(
          (await s.readAll()).map((ZfaWalRecord r) => r.sequence).toList(),
          <int>[2],
        );
      },
    );

    test(
      'compactDelivered restores the in-memory outbox when the rewrite fails',
      () async {
        final store = newStore();
        final s = await JsonlDurableStorage.open(store);
        addTearDown(s.close);
        await s.enqueue(outboxEntry('e1'));
        await s.enqueue(outboxEntry('e2', key: '2'));
        await s.markDelivered('e1');
        final tmpDir = Directory('${store.path}.tmp')..createSync();
        addTearDown(() {
          if (tmpDir.existsSync()) tmpDir.deleteSync(recursive: true);
        });
        await expectLater(
          s.compactDelivered(),
          throwsA(isA<FileSystemException>()),
        );
        tmpDir.deleteSync();
        await s.compactDelivered();
        expect(
          (await s.readPending()).map((ZfaOutboxEntry e) => e.entryId).toList(),
          <String>['e2'],
        );
      },
    );

    test('rewrite persists every record kind: tasks, checkpoints, idempotency, delivered outbox, wal and cursor', () async {
      final store = newStore();
      final s = await JsonlDurableStorage.open(store);
      await s.upsertTask(taskRecord('t1'));
      expect(await s.saveCheckpoint(checkpoint('t1'), ownerId: 'o'), isTrue);
      await s.commit(idemRecord('i1', status: ZfaIdempotencyStatus.inFlight));
      await s.enqueue(outboxEntry('e1'));
      await s.markDelivered('e1');
      await s.enqueue(outboxEntry('e2', key: '2'));
      await s.append(walRecord(1));
      await s.saveCursor('cursor-1');
      await s.compactThrough(0);
      await s.close();
      final reopened = await JsonlDurableStorage.open(store);
      addTearDown(reopened.close);
      expect(await reopened.loadTask('t1'), isNotNull);
      expect(await reopened.loadCheckpoints('t1'), hasLength(1));
      expect(await reopened.load('i1'), isNotNull);
      expect(await reopened.loadCursor(), 'cursor-1');
      expect(
        (await reopened.readPending())
            .map((ZfaOutboxEntry e) => e.entryId)
            .toList(),
        <String>['e2'],
      );
    });

    test('tryAcquire: idempotency guard rejects committed/unsafe/valid-lease and acquires expired/new', () async {
      final store = newStore();
      final s = await JsonlDurableStorage.open(store);
      addTearDown(s.close);
      final committed = idemRecord(
        'c1',
        status: ZfaIdempotencyStatus.committed,
        completedAtMillis: 1,
      );
      final unsafe = idemRecord(
        'u1',
        status: ZfaIdempotencyStatus.inFlight,
        policy: ZfaReplayPolicy.unsafe,
      );
      final validLease = idemRecord(
        'v1',
        status: ZfaIdempotencyStatus.inFlight,
      );
      final expiredLease = idemRecord(
        'e1',
        status: ZfaIdempotencyStatus.inFlight,
        leaseExpiresAtMillis: 1000,
      );
      final fresh = idemRecord('n1', status: ZfaIdempotencyStatus.inFlight);
      await s.commit(committed);
      await s.commit(unsafe);
      await s.commit(validLease);
      await s.commit(expiredLease);
      expect(await s.tryAcquire(committed, nowMillis: 5000), isFalse);
      expect(await s.tryAcquire(unsafe, nowMillis: 5000), isFalse);
      expect(await s.tryAcquire(validLease, nowMillis: 5000), isFalse);
      expect(await s.tryAcquire(expiredLease, nowMillis: 5000), isTrue);
      expect(await s.tryAcquire(fresh, nowMillis: 5000), isTrue);
    });
  });

  group('JsonlDurableStorage replay corruption', () {
    File newStore() => File('${dir.path}/store.jsonl');

    Future<void> expectCorrupt(String contents, String messagePart) async {
      final store = newStore();
      await store.writeAsString(contents);
      await expectLater(
        JsonlDurableStorage.open(store),
        throwsA(
          isA<AppFailure>()
              .having((e) => e.code, 'code', 'storage.corrupt_record')
              .having((e) => e.message, 'message', contains(messagePart)),
        ),
      );
      // The refused open released the single-owner lock: a clean retry opens.
      await store.writeAsString('');
      final ok = await JsonlDurableStorage.open(store);
      addTearDown(ok.close);
    }

    test('non-tail invalid JSON refuses and releases the lock', () async {
      await expectCorrupt(
        'not-json\n{"kind":"wal","op":"upsert","id":"w","wire":{}}\n',
        'not JSON',
      );
    });

    test('a decoded non-object line refuses', () async {
      await expectCorrupt('[]\n', 'not an envelope object');
    });

    test('an envelope missing kind/op/id refuses', () async {
      await expectCorrupt('{"kind":"task"}\n', 'envelope without kind/op/id');
    });

    test('an envelope whose wire is not a map refuses', () async {
      await expectCorrupt(
        '{"kind":"task","op":"upsert","id":"x","wire":[]}\n',
        'envelope without a wire map',
      );
    });

    test('a replay apply failure is wrapped as corrupt_record', () async {
      await expectCorrupt(
        '{"kind":"task","op":"upsert","id":"x","wire":{}}\n',
        'Corrupt durable record "x"',
      );
    });

    test('a torn last line is discarded and rewritten away', () async {
      final store = newStore();
      final s = await JsonlDurableStorage.open(store);
      await s.append(walRecord(3));
      await s.close();
      final raw = await store.readAsString();
      await store.writeAsString('$raw{not json');
      final reopened = await JsonlDurableStorage.open(store);
      addTearDown(reopened.close);
      expect((await reopened.readAll()).single.sequence, 3);
      expect(await store.readAsString(), isNot(contains('{not json')));
    });
  });
}
