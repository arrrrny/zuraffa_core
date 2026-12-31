import 'package:test/test.dart';

import 'package:zuraffa_core/src/durable/sync/zfa_sync_outbox.dart';
import 'package:zuraffa_core/src/durable/task/zfa_task_checkpoint.dart';
import 'package:zuraffa_core/src/durable/task/zfa_task_storage.dart';
import 'package:zuraffa_core/src/durable/wal/zfa_wal_journal.dart';

/// The owner these fixtures lease their tasks as.
const String _owner = 'kernel-owner';

/// The assertions the durable kernel's own logic needs but its behaviour tests
/// leave implicit: the storage keys, the digest encoding, the "touch" that keeps
/// a terminal task in the newest compaction slot, the replace-in-place branches
/// past index 0, and the delivery bookkeeping. Each one pins a value a caller
/// (or a restart) can depend on — the mutation sweep reports the corresponding
/// line as a survivor when it is missing.
void main() {
  ZfaWalRecord walRecord({
    required int sequence,
    required String digest,
    ZfaWalStatus status = ZfaWalStatus.pending,
  }) => ZfaWalRecord.fromTrusted(
    sequence: sequence,
    intentName: 'intent',
    intentDigest: digest,
    wirePayload: const <String, Object?>{},
    replaySafe: true,
    status: status,
  );

  group('ZfaWalJournal', () {
    test('recordId is the storage key that names sequence and digest', () {
      expect(walRecord(sequence: 3, digest: 'abc').recordId, 'wal-3-abc');
      expect(walRecord(sequence: 0, digest: '-').recordId, 'wal-0--');
    });

    test('computeIntentDigest emits 16 lowercase hex characters', () {
      // The digest is persisted into every recordId, so its width and alphabet
      // are part of the on-disk format. The FNV-1a product wraps in Dart's
      // 64-bit SIGNED int, so the hex must be taken from the two's complement
      // (unsigned) value — a signed `toRadixString` would emit a 17-character
      // '-63c17d…' and every recordId would carry a stray '-'.
      expect(
        ZfaWalJournal.computeIntentDigest(<String, Object?>{}),
        '08f44b07b5901a25',
      );
      expect(
        ZfaWalJournal.computeIntentDigest(<String, Object?>{'a': 1}),
        '9c3e82dd6fcae8b1',
      );
      expect(
        ZfaWalJournal.computeIntentDigest(<String, Object?>{'k': 0}),
        '521947ff0030ca3a',
      );
      for (final wire in <Map<String, Object?>>[
        <String, Object?>{},
        <String, Object?>{'a': 1},
        <String, Object?>{
          'nested': <String, Object?>{'b': 2},
        },
      ]) {
        expect(
          ZfaWalJournal.computeIntentDigest(wire),
          matches(RegExp(r'^[0-9a-f]{16}$')),
          reason: '$wire',
        );
      }
    });

    test('append replaces an existing record at any index, not only the first', () async {
      final storage = InMemoryJournalStorage();
      final first = walRecord(sequence: 1, digest: 'd1');
      final second = walRecord(sequence: 2, digest: 'd2');
      await storage.append(first);
      await storage.append(second);
      // The second record sits at index 1: a replace-in-place check written as
      // `index == 0` would append a duplicate instead.
      await storage.append(second.copyWith(status: ZfaWalStatus.committed));
      final all = await storage.readAll();
      expect(all, hasLength(2));
      expect(all.last.recordId, second.recordId);
      expect(all.last.status, ZfaWalStatus.committed);
    });

    test('markCommitted flips the named record at any index', () async {
      final storage = InMemoryJournalStorage();
      final first = walRecord(sequence: 1, digest: 'd1');
      final second = walRecord(sequence: 2, digest: 'd2');
      await storage.append(first);
      await storage.append(second);
      await storage.markCommitted(second.recordId);
      final all = await storage.readAll();
      expect(all.first.status, ZfaWalStatus.pending);
      expect(all.last.status, ZfaWalStatus.committed);
    });
  });

  group('InMemoryTaskStorage', () {
    ZfaTaskRecord task(String id, ZfaTaskStatus status) =>
        ZfaTaskRecord.fromTrusted(
          attemptCount: 0,
          createdAtMillis: 0,
          updatedAtMillis: 0,
          taskId: id,
          taskName: 'name-$id',
          taskVersion: 1,
          status: status,
          initialWireInput: const <String, Object?>{},
          ownerId: _owner,
          leaseExpiresAtMillis: 0,
        );

    ZfaTaskCheckpoint cp(String id, String phase, int index, int data) =>
        ZfaTaskCheckpoint.fromTrusted(
          taskId: id,
          taskName: 'name-$id',
          taskVersion: 1,
          phaseName: phase,
          phaseIndex: index,
          status: ZfaCheckpointStatus.committed,
          wireInput: const <String, Object?>{},
          wireOutput: <String, Object?>{'data': data},
        );

    test(
      're-upserting a terminal task touches it into the newest slot',
      () async {
        final storage = InMemoryTaskStorage();
        await storage.upsertTask(task('a', ZfaTaskStatus.completed));
        await storage.upsertTask(task('b', ZfaTaskStatus.completed));
        // `a` settles again: it must move to the newest slot, otherwise the
        // compaction below counts it twice and evicts both tasks.
        await storage.upsertTask(task('a', ZfaTaskStatus.completed));
        await storage.compactCompletedBefore(1);
        expect(await storage.loadTask('a'), isNotNull);
        expect(await storage.loadTask('b'), isNull);
      },
    );

    test('a status update touches the task into the newest slot', () async {
      final storage = InMemoryTaskStorage();
      await storage.upsertTask(task('a', ZfaTaskStatus.running));
      await storage.upsertTask(task('b', ZfaTaskStatus.running));
      await storage.updateTaskStatus(
        'a',
        ZfaTaskStatus.completed,
        ownerId: _owner,
      );
      await storage.upsertTask(task('b', ZfaTaskStatus.completed));
      await storage.updateTaskStatus(
        'a',
        ZfaTaskStatus.completed,
        ownerId: _owner,
      );
      await storage.compactCompletedBefore(1);
      expect(await storage.loadTask('a'), isNotNull);
      expect(await storage.loadTask('b'), isNull);
    });

    test('saveCheckpoint replaces a checkpoint at any index', () async {
      final storage = InMemoryTaskStorage();
      // A checkpoint write is owner-fenced, so the task must be owned first.
      await storage.upsertTask(task('t', ZfaTaskStatus.running));
      // Keyed by phaseIndex: re-saving the SAME index replaces it, and a
      // different index appends (issue #691; the same-name/different-index
      // keeps-both case is pinned by zfa_task_storage_invariant_test.dart).
      await storage.saveCheckpoint(cp('t', 'phase-0', 0, 0), ownerId: _owner);
      await storage.saveCheckpoint(cp('t', 'phase-1', 1, 1), ownerId: _owner);
      await storage.saveCheckpoint(cp('t', 'phase-1', 1, 2), ownerId: _owner);
      final saved = await storage.loadCheckpoints('t');
      expect(saved, hasLength(2));
      expect(saved.last.phaseName, 'phase-1');
      expect(saved.last.wireOutput, {'data': 2});
    });

    test('compaction below the keep count is a no-op, not an error', () async {
      final storage = InMemoryTaskStorage();
      await storage.upsertTask(task('a', ZfaTaskStatus.completed));
      await storage.compactCompletedBefore(5);
      expect(await storage.loadTask('a'), isNotNull);
      await storage.compactCompletedBefore(0);
      expect(await storage.loadTask('a'), isNull);
    });
  });

  group('InMemoryOutboxStorage', () {
    ZfaOutboxEntry entry(String id, int createdAt) =>
        ZfaOutboxEntry.fromTrusted(
          entryId: id,
          entityType: 'Order',
          entityKeyWire: const <String, Object?>{'id': 'k'},
          requestId: 'req-$id',
          patchWire: const <String, Object?>{'total': 1},
          createdAtMillis: createdAt,
          attemptCount: 0,
        );

    test('enqueue replaces a pending entry at any index', () async {
      final storage = InMemoryOutboxStorage();
      await storage.enqueue(entry('a', 1));
      await storage.enqueue(entry('b', 2));
      // `b` sits at index 1: an `index == 0` replace would leave two `b`s.
      await storage.enqueue(entry('b', 3));
      final pending = await storage.readPending();
      expect(pending, hasLength(2));
      expect(pending.last.entryId, 'b');
      expect(pending.last.createdAtMillis, 3);
    });

    test('markDelivered drops the entry from the pending list', () async {
      final storage = InMemoryOutboxStorage();
      await storage.enqueue(entry('a', 1));
      await storage.enqueue(entry('b', 2));
      await storage.markDelivered('a');
      final pending = await storage.readPending();
      expect(pending.map((e) => e.entryId), ['b']);
    });
  });
}
