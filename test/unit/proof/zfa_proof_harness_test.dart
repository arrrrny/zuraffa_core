import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

/// A program under test with one seedable defect: when [faulty] it doubles the
/// input instead of returning it unchanged.
int doublingWhen(int input, {required bool faulty}) =>
    faulty ? input * 2 : input;

/// One deliberate mutant in the proof harness's table (ZFC-016 AC1).
final class _DoublingMutant implements ZfaSeededMutant {
  const _DoublingMutant();

  @override
  String get id => 'MT-001';

  @override
  String get description => 'doubles instead of returning the input';

  @override
  Map<String, Object?> observe(ZfaMutantVariant variant) => <String, Object?>{
    'doublingWhen': doublingWhen(7, faulty: variant == ZfaMutantVariant.mutant),
  };
}

/// A mutant the probe suite cannot distinguish: it ignores the variant.
final class _BlindMutant implements ZfaSeededMutant {
  const _BlindMutant();

  @override
  String get id => 'MT-002';

  @override
  String get description => 'not exercised by any probe';

  @override
  Map<String, Object?> observe(ZfaMutantVariant variant) =>
      const <String, Object?>{'doublingWhen': 7};
}

void main() {
  group('ZfaProofHarness — seeded mutants', () {
    final harness = ZfaProofHarness(
      mutants: const <ZfaSeededMutant>[_DoublingMutant(), _TwinMutant()],
    );

    test('every seeded mutant is killed by the probe suite', () {
      final report = harness.run();
      expect(report.mutants, hasLength(2));
      final row = report.mutants.first;
      expect(row.id, 'MT-001');
      expect(row.description, 'doubles instead of returning the input');
      expect(row.killed, isTrue);
      expect(report.killedCount, 2);
      expect(report.survivedCount, 0);
      expect(report.score, 1.0);
      expect(report.passed, isTrue);
      expect(report.certified, isTrue);
    });

    test('a mutant no probe distinguishes survives', () {
      final report = ZfaProofHarness(
        mutants: const <ZfaSeededMutant>[_BlindMutant()],
      ).run();
      expect(report.mutants.single.killed, isFalse);
      expect(report.survivedCount, 1);
      expect(report.score, 0.0);
      expect(report.passed, isFalse);
      expect(report.certified, isFalse);
    });

    test('a partly-killed table scores killed / total, never rounded up', () {
      final report = ZfaProofHarness(
        mutants: const <ZfaSeededMutant>[_DoublingMutant(), _BlindMutant()],
      ).run();
      expect(report.score, 0.5);
      expect(report.passed, isFalse);
      expect(report.certified, isFalse);
    });

    test('an empty mutant table is a vacuous pass, never a certification', () {
      final report = ZfaProofHarness(mutants: const <ZfaSeededMutant>[]).run();
      expect(report.mutants, isEmpty);
      expect(report.score, 0.0);
      expect(report.passed, isTrue);
      expect(report.certified, isFalse);
    });

    test('a blank mutant id is refused with a diagnosable error', () {
      expect(
        () =>
            ZfaProofHarness(mutants: const <ZfaSeededMutant>[_BlankIdMutant()]),
        throwsA(
          isA<ArgumentError>()
              .having((e) => e.message, 'message', 'blank mutant id')
              .having((e) => e.name, 'name', 'mutants')
              .having((e) => e.invalidValue, 'invalidValue', '  '),
        ),
      );
    });

    test('a duplicated mutant id is refused with a diagnosable error', () {
      expect(
        () => ZfaProofHarness(
          mutants: const <ZfaSeededMutant>[_DoublingMutant(), _TwinMutant()],
        ),
        returnsNormally,
        reason: 'distinct ids are accepted',
      );
      expect(
        () => ZfaProofHarness(
          mutants: <ZfaSeededMutant>[
            const _DoublingMutant(),
            _AliasedMutant('MT-001'),
          ],
        ),
        throwsA(
          isA<ArgumentError>()
              .having((e) => e.message, 'message', 'duplicate mutant id')
              .having((e) => e.name, 'name', 'mutants')
              .having((e) => e.invalidValue, 'invalidValue', 'MT-001'),
        ),
      );
    });

    test('deep equality handles maps, lists and scalars', () {
      final report = ZfaProofHarness(
        mutants: const <ZfaSeededMutant>[
          _PayloadMutant(
            id: 'PE-0',
            original: <String, Object?>{
              'x': 1,
              'y': <Object?>[1, 2],
            },
            mutated: <String, Object?>{
              'x': 1,
              'y': <Object?>[1, 2],
            },
          ),
          _PayloadMutant(
            id: 'PE-1',
            original: <String, Object?>{'x': 1},
            mutated: <String, Object?>{'x': 1, 'y': 2},
          ),
          _PayloadMutant(
            id: 'PE-2',
            original: <String, Object?>{'x': 1},
            mutated: <String, Object?>{'y': 1},
          ),
          _PayloadMutant(
            id: 'PE-3',
            original: <String, Object?>{'x': 1},
            mutated: <Object?>[1],
          ),
          _PayloadMutant(
            id: 'PE-4',
            original: <String, Object?>{'x': 1},
            mutated: <String, Object?>{'x': 2},
          ),
          _PayloadMutant(
            id: 'PE-5',
            original: <String, Object?>{
              'x': <Object?>[1, 2],
            },
            mutated: <String, Object?>{
              'x': <Object?>[1, 2, 3],
            },
          ),
          _PayloadMutant(
            id: 'PE-6',
            original: <String, Object?>{
              'x': <Object?>[1, 2],
            },
            mutated: <String, Object?>{
              'x': <Object?>[1, 3],
            },
          ),
          _PayloadMutant(
            id: 'PE-7',
            original: <String, Object?>{'x': 1},
            mutated: <String, Object?>{'x': '1'},
          ),
        ],
      ).run();
      final killed = report.mutants.map((row) => row.killed).toList();
      expect(killed, <bool>[false, true, true, true, true, true, true, true]);
    });
  });
}

/// The same defect under a second id — the harness scores per table row.
final class _TwinMutant implements ZfaSeededMutant {
  const _TwinMutant();

  @override
  String get id => 'MT-009';

  @override
  String get description => 'a second seeded defect';

  @override
  Map<String, Object?> observe(ZfaMutantVariant variant) => <String, Object?>{
    'doublingWhen': doublingWhen(
      11,
      faulty: variant == ZfaMutantVariant.mutant,
    ),
  };
}

/// The doubling defect registered under an arbitrary id (ZFC-016 duplicate
/// guard fixture).
final class _AliasedMutant implements ZfaSeededMutant {
  const _AliasedMutant(this.id);

  @override
  final String id;

  @override
  String get description => 'aliased defect';

  @override
  Map<String, Object?> observe(ZfaMutantVariant variant) => <String, Object?>{
    'doublingWhen': doublingWhen(5, faulty: variant == ZfaMutantVariant.mutant),
  };
}

final class _BlankIdMutant implements ZfaSeededMutant {
  const _BlankIdMutant();

  @override
  String get id => '  ';

  @override
  String get description => 'blank';

  @override
  Map<String, Object?> observe(ZfaMutantVariant variant) =>
      const <String, Object?>{};
}

/// A mutant whose two variants are fixed payloads (ZFC-016 deep-equality rows).
final class _PayloadMutant implements ZfaSeededMutant {
  const _PayloadMutant({
    required this.id,
    required this.original,
    required this.mutated,
  });

  @override
  final String id;

  final Object? original;
  final Object? mutated;

  @override
  String get description => 'fixed payload pair';

  @override
  Map<String, Object?> observe(ZfaMutantVariant variant) => <String, Object?>{
    'payload': variant == ZfaMutantVariant.mutant ? mutated : original,
  };
}
