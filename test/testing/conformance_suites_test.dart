import 'package:test/test.dart';
import 'package:zuraffa_core/durable.dart';
import 'package:zuraffa_core/testing.dart';

/// Drives the two storage conformance suites against the kernel's own
/// in-memory backends, and pins what the run observed.
///
/// The suites are shipped to consumers (`SqliteDurableStorage`,
/// `JsonlDurableStorage`, `zuraffa_codegen`'s emitted adapters) so their
/// contract is only real if some backend is proven against it. Nothing in this
/// package ran them before, which meant a suite could lose a setup write and
/// still claim conformance: no test observed the state the write produced.
///
/// Two properties are invisible from inside a suite and are pinned here
/// instead, because the mutant sweep found them and no assertion in the suite
/// could have:
///
/// * **How many assertions ran.** Deleting an assertion can only make a suite
///   pass, so a deleted `harness.expectEqual(...)` survives every check it
///   would have made. [_assertions] is the floor that turns that into a
///   failure.
/// * **The literals the suite compares against.** A fixture literal that
///   appears both in the constructed record and in the expected record is
///   invisible to a whole-record comparison — `createdAtMillis: 10` flipped to
///   `-10` still round-trips. Recording every expected value and every failure
///   reason means a flipped owner, id or label has to disagree with the pinned
///   contract below.
void main() {
  var assertions = 0;
  final expectedValues = <Object?>[];
  final reasons = <String>[];

  final harness = ZfaConformanceHarness(
    group: group,
    test: test,
    expectEqual: (actual, expected, {reason}) {
      assertions++;
      expectedValues.add(expected);
      if (reason != null) reasons.add(reason);
      expect(actual, expected, reason: reason);
    },
    fail: fail,
    addTearDown: addTearDown,
  );

  runTaskStorageConformanceSuite<void>(
    harness: harness,
    createBackingStore: () async {},
    openHandle: (_) async => InMemoryTaskStorage(),
  );
  runOutboxStorageConformanceSuite<void>(
    harness: harness,
    createBackingStore: () async {},
    openHandle: (_) async => InMemoryOutboxStorage(),
  );

  tearDownAll(() {
    // The exact number of comparisons both suites make. It is deliberately a
    // pin, not a floor: a suite that gains a case raises it here in the same
    // change, and a suite that silently loses a check fails.
    expect(
      assertions,
      114,
      reason:
          'the two suites make 114 comparisons; a deleted assertion is a '
          'deleted check, so the count is pinned',
    );

    // The owner the task suite leases as. It appears on both sides of every
    // task comparison, so only an outside observer can tell a flipped literal.
    expect(
      expectedValues,
      contains('conformance-owner'),
      reason: 'the task suite leases as the documented owner',
    );

    // The outbox suite's repeated label. It is a failure-message fragment, so
    // nothing observes it but this pin.
    final joined = reasons.join('\n');
    // Five probes spell the label out; a flipped separator in any one of them
    // has to show up as a missing occurrence, so the count is pinned too.
    expect(
      RegExp('blind to key-map order').allMatches(joined).length,
      5,
      reason: 'the key lookup proves a set comparison, not a map order',
    );
    for (final fragment in <String>[
      'absent key',
      'reordered key',
      'second key of the same type',
      'other type',
      'delivered key',
    ]) {
      expect(
        joined,
        contains(fragment),
        reason: 'the key-map-order case "$fragment" is one of the five probes',
      );
    }

    // The cursor round-trip's probes: each saved base is read back by name, so
    // a flipped label is a probe the pin loses. The cursor case has no broken
    // backend entry in the rejection suite of its own beyond
    // `_ForgetsCursor`, which is why the reasons are pinned here.
    for (final fragment in <String>[
      'round-trips the sync cursor and clears it: initial',
      'round-trips the sync cursor and clears it: saved',
      'round-trips the sync cursor and clears it: advanced',
      'round-trips the sync cursor and clears it: cleared',
    ]) {
      expect(
        joined,
        contains(fragment),
        reason: 'the cursor round-trip "$fragment" is a probe',
      );
    }
  });
}
