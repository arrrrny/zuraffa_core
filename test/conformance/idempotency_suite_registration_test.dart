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
/// only RECORDS what it is asked to register, and pin the ordered list.
/// Deleting any phase from the entry point now costs a red test, and adding a
/// test to a phase is a deliberate act that updates this list in the same
/// change.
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
    // handle) — the contract's seven, in the exact order the phases register
    // them. The literal list, not a count: a reorder changes the registered
    // contract as surely as a deletion, and `hasLength` cannot see it.
    expect(registered, const <String>[
      'returns null for unknown requestId and acquires fresh inFlight lease',
      'blocks safe takeover before lease expiry and allows takeover at exact '
          'expiry boundary',
      'keeps an unsafe inFlight record fenced permanently, even after its '
          'lease expires',
      'renews the lease only for the active owner and refuses a second '
          'acquire after commit',
      'release removes inFlight record only for matching owner and never '
          'removes committed records',
      'compactExpired evicts committed records strictly older than '
          'beforeMillis while preserving boundary and inFlight records',
      'persists committed outputs and unsafe crash fences across handle '
          'close and reopen',
    ]);
  });
}
