import 'package:zorphy_annotation/zorphy_annotation.dart';

import 'zfa_deep_equals.dart';

part 'zfa_proof_harness.zorphy.dart';

/// Which of a mutant's two executions is running (ZFC-016).
enum ZfaMutantVariant {
  /// The unmodified program.
  original,

  /// The program with the seeded defect applied.
  mutant,
}

/// One deliberate mutant in a proof harness's table (ZFC-016 AC1).
///
/// A seeded mutant is a named, reproducible defect a proof must be able to
/// distinguish from the unmodified program. It is *seeded* rather than
/// generated: the table is a reviewed artifact, so the proof's strength is a
/// property of the repository, not of a random sweep.
///
/// The harness executes [observe] twice per mutant — once with
/// [ZfaMutantVariant.original] and once with [ZfaMutantVariant.mutant] — and
/// compares the two payloads. Equal payloads mean the probe suite cannot tell
/// the mutant from the original: the mutant **survived**, and the proof has a
/// gap there.
@immutable
abstract interface class ZfaSeededMutant {
  /// The stable, document-order mutant id (e.g. `MT-001`).
  String get id;

  /// What the seeded defect is, in one line.
  String get description;

  /// Runs the probes under [variant] and returns this mutant's observed
  /// payload.
  Map<String, Object?> observe(ZfaMutantVariant variant);
}

/// A mutant that pins a baseline invariant its ORIGINAL run must satisfy for a
/// kill to count (issue #669).
///
/// Kept as a separate capability rather than a member of [ZfaSeededMutant] so
/// the many existing mutants that `implements` the base need not implement it.
/// The harness kills such a mutant only when the original holds [baseline] AND
/// differs from the mutant run; without a baseline, a dual-red or wrong-direction
/// pair could score a kill that does not demonstrate the seeded defect.
abstract interface class ZfaBaselineMutant implements ZfaSeededMutant {
  /// Invariant the original payload must satisfy for a kill to count.
  bool Function(Map<String, Object?> original) get baseline;
}

/// One mutant's verdict in a harness run (ZFC-016).
///
/// A Zorphy value archetype — three fields and nothing else, so equality, the
/// lenses and the wire codec are generated rather than hand-written.
@ZorphyValue()
@immutable
class $ZfaMutantRow {
  /// Creates a verdict row.
  const $ZfaMutantRow({
    required this.id,
    required this.description,
    required this.killed,
  });

  /// The mutant's stable id.
  final String id;

  /// The mutant's one-line description.
  final String description;

  /// Whether the probe suite distinguished the mutant from the original.
  final bool killed;
}

/// The proof harness's run report (ZFC-016).
///
/// A Zorphy value archetype: the mutant table is the whole state, so equality
/// and the wire codec are generated. The derived counters are behavior, not
/// state, so they live in [ZfaProofReportDerived] beside the archetype.
@ZorphyValue()
@immutable
class $ZfaProofReport {
  /// Creates a proof report.
  const $ZfaProofReport({required this.mutants});

  /// Every mutant's verdict, in table order.
  final List<ZfaMutantRow> mutants;
}

/// The kill arithmetic over a [ZfaProofReport]'s mutant table.
///
/// Behavior, not state: the generator emits exactly the fields an archetype
/// declares, so a derived getter declared inside the archetype would become a
/// constructor argument and an equality member. It is an extension here so the
/// call site stays `report.killedCount`.
extension ZfaProofReportDerived on ZfaProofReport {
  /// The number of killed mutants.
  int get killedCount => mutants.where((row) => row.killed).length;

  /// The number of surviving mutants.
  int get survivedCount => mutants.length - killedCount;

  /// The kill score (`killed / total`), or `0.0` for an empty table.
  double get score => mutants.isEmpty ? 0.0 : killedCount / mutants.length;

  /// Whether every mutant in the table was killed.
  ///
  /// An empty table is a **vacuous pass**: nothing survived because nothing
  /// was attempted. That is why [certified] is the stronger claim — it also
  /// requires a non-empty table.
  bool get passed => survivedCount == 0;

  /// Whether the run proves the program: at least one mutant was seeded and
  /// every seeded mutant was killed.
  bool get certified => mutants.isNotEmpty && survivedCount == 0;
}

/// The seeded-mutant proof harness (ZFC-016 AC1).
///
/// The harness runs a table of [ZfaSeededMutant]s, each twice — original and
/// mutant — and kills a mutant exactly when the original holds its
/// [ZfaBaselineMutant] baseline (when it has one) and the two observed
/// payloads differ.
/// A survivor is a proven gap in the probe suite: the suite ran, the defect
/// was live, and nothing noticed.
///
/// The harness is deliberately independent of the mutation gate
/// (`scripts/mutation_gate.sh`, ZFC-017): the gate sweeps the whole kernel with
/// `mutation_test`; the harness is the in-suite table a proof carries with it,
/// so a regression that weakens the probes is visible in `dart test` alone.
final class ZfaProofHarness {
  /// Creates a harness over [mutants].
  ///
  /// Every mutant id must be non-blank and unique — an anonymous or duplicated
  /// mutant cannot be addressed in a report, and a report row nobody can point
  /// at is not evidence.
  ZfaProofHarness({required List<ZfaSeededMutant> mutants})
    : _mutants = List<ZfaSeededMutant>.unmodifiable(mutants) {
    final seen = <String>{};
    for (final mutant in _mutants) {
      final id = mutant.id.trim();
      if (id.isEmpty) {
        throw ArgumentError.value(mutant.id, 'mutants', 'blank mutant id');
      }
      if (!seen.add(id)) {
        throw ArgumentError.value(mutant.id, 'mutants', 'duplicate mutant id');
      }
    }
  }

  final List<ZfaSeededMutant> _mutants;

  /// Runs every mutant's two variants and reports which the probes killed.
  ///
  /// A mutant is killed only when the original holds its [ZfaBaselineMutant]
  /// baseline AND the two payloads differ; without a baseline the original is
  /// assumed honest, so a dual-red / wrong-direction pair cannot score a kill
  /// that does not demonstrate the seeded defect (issue #669).
  ZfaProofReport run() {
    final rows = <ZfaMutantRow>[];
    for (final mutant in _mutants) {
      final original = mutant.observe(ZfaMutantVariant.original);
      final mutated = mutant.observe(ZfaMutantVariant.mutant);
      final baseline = mutant is ZfaBaselineMutant ? mutant.baseline : null;
      final baselineHolds = baseline?.call(original) ?? true;
      rows.add(
        ZfaMutantRow.fromTrusted(
          id: mutant.id,
          description: mutant.description,
          killed: baselineHolds && !zfaDeepEquals(original, mutated),
        ),
      );
    }
    return ZfaProofReport.fromTrusted(
      mutants: List<ZfaMutantRow>.unmodifiable(rows),
    );
  }
}
