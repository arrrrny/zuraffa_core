import 'package:test/test.dart';
import 'package:zuraffa_core/durable.dart';
import 'package:zuraffa_core/testing.dart';

import 'support.dart';

/// The in-memory backends hold their state in the instance a handle is opened
/// over, so opening a second handle on the same backing store is a real
/// "reopen": these tests exercise the reopen branches every durable adapter
/// will run.
void main() {
  final harness = ZfaConformanceHarness(
    group: group,
    test: test,
    expectEqual: expect,
    fail: fail,
  );

  group('InMemoryZfaIdempotencyStorage reopen', () {
    runIdempotencyStorageConformanceSuite<InMemoryZfaIdempotencyStorage>(
      harness: harness,
      openHandle: InMemoryZfaIdempotencyStorage.new,
      createBackingStore: () async => InMemoryZfaIdempotencyStorage(),
      reopenHandle: (backing) => backing,
    );
  });

  group('InMemoryZfaJournalStorage reopen', () {
    runJournalStorageConformanceSuite<InMemoryZfaJournalStorage>(
      harness: harness,
      openHandle: InMemoryZfaJournalStorage.new,
      createBackingStore: () async => InMemoryZfaJournalStorage(),
      reopenHandle: (backing) => backing,
    );
  });

  group('InMemoryZfaOutboxStorage reopen', () {
    runOutboxStorageConformanceSuite<
      InMemoryZfaOutboxStorage<Doc, String>,
      Doc,
      String
    >(
      harness: harness,
      openHandle: InMemoryZfaOutboxStorage<Doc, String>.new,
      key: (index) => 'doc-$index',
      createBackingStore: () async => InMemoryZfaOutboxStorage<Doc, String>(),
      reopenHandle: (backing) => backing,
    );
  });
}
