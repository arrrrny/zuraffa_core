import 'dart:io';

import 'package:test/test.dart';
import 'package:zuraffa_core/testing.dart';
// The facades are internal infrastructure (imported by the DI bootstrap, not in
// a public barrel); the conformance suites need the real on-disk backends.
import 'package:zuraffa_core/src/infrastructure/durable/jsonl_durable_storage.dart';
import 'package:zuraffa_core/src/infrastructure/durable/sqlite_durable_storage.dart';

/// Runs the storage conformance suites against the real JSONL and SQLite
/// durable facades (#605).
///
/// The suites are the shipped contract for `JsonlDurableStorage`,
/// `SqliteDurableStorage` and the codegen-emitted adapters; the kernel's own
/// in-memory backends (see `conformance_suites_test.dart`) do not exercise the
/// on-disk backends' JSONL/SQLite persistence, WAL/idempotency replay, or the
/// outbox cursor. Each case gets a fresh temp file, opened and closed around
/// it, so the facades' single-owner lock is never contended.
void main() {
  final harness = ZfaConformanceHarness(
    group: group,
    test: test,
    expectEqual: (actual, expected, {reason}) =>
        expect(actual, expected, reason: reason),
    fail: fail,
    addTearDown: addTearDown,
  );

  Future<Directory> tempDir() async {
    final dir = await Directory.systemTemp.createTemp('zuraffa_core_facade_');
    addTearDown(() => dir.delete(recursive: true));
    return dir;
  }

  void registerJsonl() {
    runTaskStorageConformanceSuite<File>(
      harness: harness,
      // A fresh file per case: the facade persists to disk and the suite must
      // start each test from empty (the in-memory backends get a fresh store).
      createBackingStore: () async {
        final dir = await tempDir();
        return File('${dir.path}/store.jsonl');
      },
      openHandle: (f) async => await JsonlDurableStorage.open(f),
      closeHandle: (handle) => (handle as JsonlDurableStorage).close(),
    );
    runOutboxStorageConformanceSuite<File>(
      harness: harness,
      createBackingStore: () async {
        final dir = await tempDir();
        return File('${dir.path}/store.jsonl');
      },
      openHandle: (f) async => await JsonlDurableStorage.open(f),
      closeHandle: (handle) => (handle as JsonlDurableStorage).close(),
    );
    runIdempotencyStorageConformanceSuite<File>(
      harness: harness,
      createBackingStore: () async {
        final dir = await tempDir();
        return File('${dir.path}/idempotency.jsonl');
      },
      openHandle: (f) async => await JsonlDurableStorage.open(f),
      closeHandle: (handle) => (handle as JsonlDurableStorage).close(),
    );
    runJournalStorageConformanceSuite<File>(
      harness: harness,
      createBackingStore: () async {
        final dir = await tempDir();
        return File('${dir.path}/journal.jsonl');
      },
      openHandle: (f) async => await JsonlDurableStorage.open(f),
      closeHandle: (handle) => (handle as JsonlDurableStorage).close(),
    );
  }

  void registerSqlite() {
    runTaskStorageConformanceSuite<File>(
      harness: harness,
      createBackingStore: () async {
        final dir = await tempDir();
        return File('${dir.path}/store.db');
      },
      openHandle: (f) async => await SqliteDurableStorage.open(f),
      closeHandle: (handle) => (handle as SqliteDurableStorage).close(),
    );
    runOutboxStorageConformanceSuite<File>(
      harness: harness,
      createBackingStore: () async {
        final dir = await tempDir();
        return File('${dir.path}/store.db');
      },
      openHandle: (f) async => await SqliteDurableStorage.open(f),
      closeHandle: (handle) => (handle as SqliteDurableStorage).close(),
    );
    runIdempotencyStorageConformanceSuite<File>(
      harness: harness,
      createBackingStore: () async {
        final dir = await tempDir();
        return File('${dir.path}/idempotency.db');
      },
      openHandle: (f) async => await SqliteDurableStorage.open(f),
      closeHandle: (handle) => (handle as SqliteDurableStorage).close(),
    );
    runJournalStorageConformanceSuite<File>(
      harness: harness,
      createBackingStore: () async {
        final dir = await tempDir();
        return File('${dir.path}/journal.db');
      },
      openHandle: (f) async => await SqliteDurableStorage.open(f),
      closeHandle: (handle) => (handle as SqliteDurableStorage).close(),
    );
  }

  group('JsonlDurableStorage conformance', registerJsonl);
  group('SqliteDurableStorage conformance', registerSqlite);
}
