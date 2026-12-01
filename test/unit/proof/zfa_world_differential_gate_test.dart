import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

void main() {
  group('ZfaWorldDifferentialGate', () {
    const gate = ZfaWorldDifferentialGate();

    ZfaDifferentialBehavior behavior({
      required String name,
      required Object? Function() world,
      required Object? Function() real,
      bool expectWorldRed = false,
    }) => ZfaDifferentialBehavior(
      name: name,
      world: world,
      real: real,
      expectWorldRed: expectWorldRed,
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

    test('a declared storm that never fired is reported as unrehearsed', () {
      final report = gate.run(<ZfaDifferentialBehavior>[
        behavior(
          name: 'no-storm',
          world: () => 'green',
          real: () => 'green',
          expectWorldRed: true,
        ),
      ]);
      expect(report.rows.single.outcome, ZfaDiffClass.parity);
      expect(report.unrehearsedStorms, <String>['no-storm']);
      expect(report.stormsRehearsed, isFalse);
      expect(
        report.verdict,
        ZfaDiffVerdict.drift,
        reason: 'a declared-but-never-fired storm is not a pass',
      );
    });

    test('an empty program is a vacuous pass, reported as such', () {
      final report = gate.run(const <ZfaDifferentialBehavior>[]);
      expect(report.rows, isEmpty);
      expect(report.verdict, ZfaDiffVerdict.pass);
      expect(report.stormsRehearsed, isTrue);
      expect(report.provesBehaviors, isFalse);
    });
  });
}
