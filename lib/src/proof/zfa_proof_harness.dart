import 'package:meta/meta.dart';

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

/// One mutant's verdict in a harness run (ZFC-016).
@immutable
final class ZfaMutantRow {
  /// Creates a verdict row.
  const ZfaMutantRow({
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
@immutable
final class ZfaProofReport {
  /// Creates a proof report.
  const ZfaProofReport({required this.mutants});

  /// Every mutant's verdict, in table order.
  final List<ZfaMutantRow> mutants;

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
/// mutant — and kills a mutant exactly when the two observed payloads differ.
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
  ZfaProofReport run() {
    final rows = <ZfaMutantRow>[];
    for (final mutant in _mutants) {
      final original = mutant.observe(ZfaMutantVariant.original);
      final mutated = mutant.observe(ZfaMutantVariant.mutant);
      rows.add(
        ZfaMutantRow(
          id: mutant.id,
          description: mutant.description,
          killed: !_deepEquals(original, mutated),
        ),
      );
    }
    return ZfaProofReport(mutants: List<ZfaMutantRow>.unmodifiable(rows));
  }

  static bool _deepEquals(Object? a, Object? b) {
    if (identical(a, b)) return true;
    if (a is Map && b is Map) {
      if (a.length != b.length) return false;
      for (final key in a.keys) {
        if (!b.containsKey(key)) return false;
        if (!_deepEquals(a[key], b[key])) return false;
      }
      return true;
    }
    if (a is List && b is List) {
      if (a.length != b.length) return false;
      for (var i = 0; i < a.length; i++) {
        if (!_deepEquals(a[i], b[i])) return false;
      }
      return true;
    }
    return a == b;
  }
}
