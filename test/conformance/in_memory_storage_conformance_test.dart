import 'package:test/test.dart';
import 'package:zuraffa_core/durable.dart';
import 'package:zuraffa_core/testing.dart';

/// The `package:test` adapter for the shared conformance harness: registration
/// and assertion delegate straight to the framework, so the suites under
/// `lib/src/testing/` stay free of any test-runner dependency.
const ZfaConformanceHarness harness = ZfaConformanceHarness(
  group: group,
  test: test,
  expectEqual: expect,
  fail: fail,
  addTearDown: addTearDown,
);

void main() {
  // The in-memory stores are the reference implementations every generated
  // backend (JSONL, SQLite) is held to. A handle IS the backing store here, so
  // closing is a no-op and reopening hands back the same instance: the
  // persistence-across-handles cases then pin the reference semantics (state
  // survives a handle cycle) that a real backend must reproduce on disk.
  Future<void> closeHandle(Object handle) async {}

  test(
    'ZfaConformanceHarness.expectNotNull fails through the harness fail hook',
    () {
      String? failedWith;
      final strict = ZfaConformanceHarness(
        group: group,
        test: test,
        expectEqual: expect,
        fail: (message) {
          failedWith = message;
          throw StateError(message);
        },
      );
      // A non-null value passes straight through to expectEqual (no throw).
      strict.expectNotNull('present');
      expect(failedWith, isNull);
      expect(
        () => strict.expectNotNull(null, reason: 'was null'),
        throwsA(
          isA<StateError>().having((e) => e.message, 'message', 'was null'),
        ),
      );
      expect(failedWith, 'was null');
      // Without a reason the default message is used.
      expect(() => strict.expectNotNull(null), throwsA(isA<StateError>()));
      expect(failedWith, 'Expected a non-null value, but received null.');
    },
  );

  group('InMemoryTaskStorage', () {
    runTaskStorageConformanceSuite<InMemoryTaskStorage>(
      harness: harness,
      createBackingStore: () async => InMemoryTaskStorage(),
      openHandle: (storage) async => storage,
      closeHandle: closeHandle,
    );
  });

  group('InMemoryIdempotencyStorage', () {
    runIdempotencyStorageConformanceSuite<InMemoryIdempotencyStorage>(
      harness: harness,
      createBackingStore: () async => InMemoryIdempotencyStorage(),
      openHandle: (storage) async => storage,
      closeHandle: closeHandle,
    );
  });

  group('InMemoryJournalStorage', () {
    runJournalStorageConformanceSuite<InMemoryJournalStorage>(
      harness: harness,
      createBackingStore: () async => InMemoryJournalStorage(),
      openHandle: (storage) async => storage,
      closeHandle: closeHandle,
    );
  });

  group('InMemoryOutboxStorage', () {
    runOutboxStorageConformanceSuite<InMemoryOutboxStorage>(
      harness: harness,
      createBackingStore: () async => InMemoryOutboxStorage(),
      openHandle: (storage) async => storage,
      closeHandle: closeHandle,
    );
  });
}
