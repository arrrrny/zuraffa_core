import 'dart:async';

import 'package:test/test.dart';
import 'package:zuraffa_core/testing.dart';
import 'package:zuraffa_core/runtime.dart' show NetworkFailure, Result;

void main() {
  group('ZfaWorldDifferentialGate', () {
    const gate = ZfaWorldDifferentialGate();

    ZfaDifferentialBehavior behavior({
      required String name,
      required Object? Function() world,
      required Object? Function() real,
      bool expectWorldRed = false,
      bool Function(Object? worldError)? expectWorldError,
    }) => ZfaDifferentialBehavior(
      name: name,
      world: world,
      real: real,
      expectWorldRed: expectWorldRed,
      expectWorldError: expectWorldError,
    );

    test('green in both lanes with equal payloads is parity', () {
      final report = gate.run(<ZfaDifferentialBehavior>[
        behavior(name: 'load', world: () => 42, real: () => 42),
      ]);
      expect(report.rows, hasLength(1));
      final row = report.rows.single;
      expect(row.behavior, 'load');
      expect(row.outcome, ZfaDiffClass.parity);
      expect(row.worldPassed, isTrue);
      expect(row.realPassed, isTrue);
      expect(row.payloadsEqual, isTrue);
      expect(report.parity, 1);
      expect(report.stormProof, 0);
      expect(report.drift, 0);
      expect(report.unrehearsedStorms, isEmpty);
      expect(report.stormsRehearsed, isTrue);
      expect(report.verdict, ZfaDiffVerdict.pass);
      expect(report.provesBehaviors, isTrue);
    });

    test('structurally-equal collections in both lanes are parity', () {
      // `==` on lists/maps is identity; the gate must compare structurally so
      // two equal-but-distinct collections do not read as drift.
      final report = gate.run(<ZfaDifferentialBehavior>[
        behavior(
          name: 'list',
          world: () => <Object?>[1, 2, 3],
          real: () => <Object?>[1, 2, 3],
        ),
        behavior(
          name: 'map',
          world: () => <String, Object?>{
            'a': 1,
            'b': <Object?>[2, 3],
          },
          real: () => <String, Object?>{
            'a': 1,
            'b': <Object?>[2, 3],
          },
        ),
      ]);
      expect(report.rows.every((r) => r.payloadsEqual), isTrue);
      expect(report.parity, 2);
      expect(report.drift, 0);
      expect(report.verdict, ZfaDiffVerdict.pass);
      expect(report.provesBehaviors, isTrue);
    });

    test('green in both lanes with different payloads is drift', () {
      final report = gate.run(<ZfaDifferentialBehavior>[
        behavior(name: 'load', world: () => 42, real: () => 43),
      ]);
      final row = report.rows.single;
      expect(row.outcome, ZfaDiffClass.drift);
      expect(row.worldPassed, isTrue);
      expect(row.realPassed, isTrue);
      expect(row.payloadsEqual, isFalse);
      expect(report.verdict, ZfaDiffVerdict.drift);
    });

    test('a declared world-only red is storm-proof', () {
      final report = gate.run(<ZfaDifferentialBehavior>[
        behavior(
          name: 'storm',
          world: () => throw StateError('injected storm'),
          real: () => 'ok',
          expectWorldRed: true,
          expectWorldError: (e) => e is StateError,
        ),
      ]);
      final row = report.rows.single;
      expect(row.outcome, ZfaDiffClass.stormProof);
      expect(row.worldPassed, isFalse);
      expect(row.realPassed, isTrue);
      expect(report.stormProof, 1);
      expect(report.unrehearsedStorms, isEmpty);
      expect(report.verdict, ZfaDiffVerdict.pass);
    });

    test('an undeclared world-only red is drift', () {
      final report = gate.run(<ZfaDifferentialBehavior>[
        behavior(
          name: 'unexplained',
          world: () => throw StateError('boom'),
          real: () => 'ok',
        ),
      ]);
      expect(report.rows.single.outcome, ZfaDiffClass.drift);
      expect(report.drift, 1);
      expect(report.verdict, ZfaDiffVerdict.drift);
      expect(
        report.provesBehaviors,
        isFalse,
        reason: 'a non-empty drift run proves nothing',
      );
    });

    test('red in both lanes is drift', () {
      final report = gate.run(<ZfaDifferentialBehavior>[
        behavior(
          name: 'both-red',
          world: () => throw StateError('w'),
          real: () => throw StateError('r'),
          expectWorldRed: true,
        ),
      ]);
      final row = report.rows.single;
      expect(row.outcome, ZfaDiffClass.drift);
      expect(row.worldPassed, isFalse);
      expect(row.realPassed, isFalse);
      expect(row.payloadsEqual, isFalse);
    });

    test('a declared storm that never fired is drift, not parity', () {
      final report = gate.run(<ZfaDifferentialBehavior>[
        behavior(
          name: 'no-storm',
          world: () => 'green',
          real: () => 'green',
          expectWorldRed: true,
        ),
      ]);
      // A declared storm that never fired must not be scored parity: the world
      // lane did not land the red the program declared, so the pair is drift.
      expect(report.rows.single.outcome, ZfaDiffClass.drift);
      expect(report.unrehearsedStorms, <String>['no-storm']);
      expect(report.stormsRehearsed, isFalse);
      expect(
        report.verdict,
        ZfaDiffVerdict.drift,
        reason: 'a declared-but-never-fired storm is not a pass',
      );
    });

    test('a lane returning an Err Result is red, not parity', () {
      // A binding that returns a kernel Result.Err must be a red lane, not a
      // green one: two lanes both returning Err(same failure) must not score
      // parity (the old ZfaDiffOutcome.of treated the Err as a value).
      final failure = const NetworkFailure(message: 'storm');
      final report = gate.run(<ZfaDifferentialBehavior>[
        behavior(
          name: 'both-err',
          world: () => Result<int, NetworkFailure>.err(failure),
          real: () => Result<int, NetworkFailure>.err(failure),
        ),
      ]);
      final row = report.rows.single;
      expect(row.worldPassed, isFalse);
      expect(row.realPassed, isFalse);
      expect(row.outcome, ZfaDiffClass.drift);
      expect(report.verdict, ZfaDiffVerdict.drift);
    });

    test('a lane returning an Ok Result yields its value for parity', () {
      final report = gate.run(<ZfaDifferentialBehavior>[
        behavior(
          name: 'both-ok',
          world: () => Result<int, NetworkFailure>.ok(42),
          real: () => Result<int, NetworkFailure>.ok(42),
        ),
      ]);
      final row = report.rows.single;
      expect(row.worldPassed, isTrue);
      expect(row.realPassed, isTrue);
      expect(row.outcome, ZfaDiffClass.parity);
      expect(row.payloadsEqual, isTrue);
      expect(report.verdict, ZfaDiffVerdict.pass);
    });

    test(
      'a declared storm with no declared error is drift, not storm-proof',
      () {
        // expectWorldRed without an expectWorldError predicate is under-specified:
        // the gate cannot claim the throw was the rehearsed storm, so it is drift.
        final report = gate.run(<ZfaDifferentialBehavior>[
          behavior(
            name: 'under-specified',
            world: () => throw StateError('injected storm'),
            real: () => 'ok',
            expectWorldRed: true,
          ),
        ]);
        expect(report.rows.single.outcome, ZfaDiffClass.drift);
        expect(report.verdict, ZfaDiffVerdict.drift);
      },
    );

    test('a world throw that is not the declared storm error is drift, not storm-proof', () {
      // A declared storm must name its error; a throw that does not satisfy
      // expectWorldError is an undeclared bug, not the rehearsed storm.
      final report = gate.run(<ZfaDifferentialBehavior>[
        behavior(
          name: 'wrong-error',
          world: () => throw StateError('not the storm'),
          real: () => 'ok',
          expectWorldRed: true,
          expectWorldError: (e) => e is TimeoutException,
        ),
      ]);
      expect(report.rows.single.outcome, ZfaDiffClass.drift);
      expect(report.verdict, ZfaDiffVerdict.drift);
    });

    test(
      'a binding that returns an Ok Result is parity and unwraps to the value',
      () {
        // ZfaDiffOutcome.of unwraps a kernel Result: an Ok yields its value
        // (issue #669) so a binding that already answers a Result compares as a
        // plain value instead of reading as a throwable payload.
        final report = gate.run(<ZfaDifferentialBehavior>[
          behavior(
            name: 'ok-result',
            world: () => Result.ok(<String, Object?>{'a': 1}),
            real: () => Result.ok(<String, Object?>{'a': 1}),
          ),
        ]);
        expect(report.rows.single.outcome, ZfaDiffClass.parity);
        expect(report.rows.single.realPassed, isTrue);
        expect(report.rows.single.payloadsEqual, isTrue);
        expect(report.verdict, ZfaDiffVerdict.pass);
      },
    );

    test('an empty program is a vacuous pass, reported as such', () {
      final report = gate.run(const <ZfaDifferentialBehavior>[]);
      expect(report.rows, isEmpty);
      expect(report.verdict, ZfaDiffVerdict.pass);
      expect(report.stormsRehearsed, isTrue);
      expect(report.provesBehaviors, isFalse);
    });
  });
}
