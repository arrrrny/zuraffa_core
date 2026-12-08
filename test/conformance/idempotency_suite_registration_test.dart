import 'package:test/test.dart';
import 'package:zuraffa_core/durable.dart';
import 'package:zuraffa_core/testing.dart';

/// The idempotency suite is registered one FILE per phase of a record's life,
/// so its entry point is a composition of three calls and nothing in the tests
/// they register can observe the difference between "this phase ran" and "this
/// phase was dropped". A phase silently missing still leaves a green run — the
/// mutation gate proved it: `builtin.function.removeVoidCall2` deletes a
/// single registration call and the suite stayed green, because the tests that
/// answer for that phase were never registered to fail.
///
/// This inventory is the answer: register the suite against a harness that
/// only RECORDS what it is asked to register, and pin the count. Deleting any
/// phase from the entry point now costs a red test, and adding a test to a
/// phase is a deliberate act that updates this number in the same change.
void main() {
  test('the idempotency suite registers every phase of the contract', () {
    final registered = <String>[];
    final recording = ZfaConformanceHarness(
      group: (description, body) => body(),
      test: (description, body) => registered.add(description),
      expectEqual: (actual, expected, {reason}) {},
      fail: (message) => throw StateError(message),
    );

    runIdempotencyStorageConformanceSuite<InMemoryIdempotencyStorage>(
      harness: recording,
      createBackingStore: () async => InMemoryIdempotencyStorage(),
      openHandle: (storage) async => storage,
      closeHandle: (handle) async {},
    );

    // Three lease-acquisition tests, two lease-ownership tests, and the two
    // committed-state tests (compaction, plus close/reopen for a closable
    // handle) — the contract's seven, in the order the phases register them.
    expect(registered, hasLength(7));
  });
}
