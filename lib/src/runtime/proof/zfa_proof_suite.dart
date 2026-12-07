import 'package:zorphy_annotation/zorphy_annotation.dart';

import 'zfa_proof_harness.dart';

part 'zfa_proof_suite.zorphy.dart';

/// One named flow in a [ZfaProofSuite] (ZFC-016): a seeded-mutant table under
/// a stable name a report can point at.
///
/// The name is what a failing [ZfaProofSuiteReport] names, so a regression in
/// one flow is diagnosable without bisecting the others.
///
/// Hand-written because its [harness] field is a [ZfaProofHarness] — a behavior
/// object that validates flow ids and executes each seeded mutant — and a wire
/// codec cannot encode that, so this is not plain data.
@immutable
final class ZfaProofFlow {
  /// Creates a flow.
  const ZfaProofFlow(this.name, this.harness);

  /// The stable, non-blank flow name (e.g. `'wire-boundary'`).
  final String name;

  /// The flow's seeded-mutant table.
  final ZfaProofHarness harness;
}

/// The suite-wide verdict (ZFC-016).
///
/// A Zorphy value archetype: the flow names and the two failure id lists are
/// the whole state, so equality, `copyWith` and the wire codec are generated;
/// the derived [ZfaProofSuiteReportCertified.certified] predicate is behavior,
/// not state, so it lives in an extension beside the archetype.
///
/// A suite is certified only when it carries at least one mutant in total,
/// **no** flow is empty, and **no** mutant survived. A non-empty flow with a
/// survivor is a proven gap; an empty flow is a proof that silently stopped
/// proving — both fail closed rather than passing vacuously.
@ZorphyValue()
@immutable
class $ZfaProofSuiteReport {
  /// Creates a report.
  const $ZfaProofSuiteReport({
    required this.flows,
    required this.totalMutants,
    required this.survivingIds,
    required this.emptyFlows,
  });

  /// Every flow name, in registration order.
  final List<String> flows;

  /// The total seeded mutants across all flows.
  final int totalMutants;

  /// `flow:mutant` ids that survived (empty when every mutant was killed).
  final List<String> survivingIds;

  /// Flow names that registered zero mutants (empty when all are non-empty).
  final List<String> emptyFlows;
}

/// The certification predicate over a [ZfaProofSuiteReport].
///
/// Behavior, not state: the generator emits exactly the fields an archetype
/// declares, so a derived getter declared inside the archetype would become a
/// constructor argument and an equality member. It is an extension here so the
/// call site stays `report.certified`.
extension ZfaProofSuiteReportCertified on ZfaProofSuiteReport {
  /// Whether the suite proves every flow: non-empty in total, no empty flow,
  /// and no surviving mutant.
  bool get certified =>
      totalMutants > 0 && emptyFlows.isEmpty && survivingIds.isEmpty;
}

/// Runs a set of named [ZfaProofFlow]s and reports the aggregate verdict
/// (ZFC-016).
///
/// The suite is the single seam a CI gate calls: it runs each flow's
/// [ZfaProofHarness] and folds the per-flow reports into one
/// [ZfaProofSuiteReport], so a proof that stops certifying fails the build
/// with the offending flow and mutant named.
final class ZfaProofSuite {
  /// Creates a suite over [flows].
  ///
  /// Every flow name must be non-blank and unique — an anonymous or duplicated
  /// flow cannot be named in a report, and a report row nobody can point at is
  /// not evidence.
  ZfaProofSuite({required List<ZfaProofFlow> flows})
    : _flows = List<ZfaProofFlow>.unmodifiable(flows) {
    final seen = <String>{};
    for (final flow in _flows) {
      final name = flow.name.trim();
      if (name.isEmpty) {
        throw ArgumentError.value(flow.name, 'flows', 'blank flow name');
      }
      if (!seen.add(name)) {
        throw ArgumentError.value(flow.name, 'flows', 'duplicate flow name');
      }
    }
  }

  final List<ZfaProofFlow> _flows;

  /// Runs every flow's table and aggregates the verdict.
  ZfaProofSuiteReport certifyAll() {
    final surviving = <String>[];
    final empty = <String>[];
    var total = 0;
    for (final flow in _flows) {
      final report = flow.harness.run();
      total += report.mutants.length;
      if (report.mutants.isEmpty) {
        empty.add(flow.name);
      }
      for (final row in report.mutants) {
        if (!row.killed) {
          surviving.add('${flow.name}:${row.id}');
        }
      }
    }
    return ZfaProofSuiteReport.fromTrusted(
      flows: _flows.map((flow) => flow.name).toList(),
      totalMutants: total,
      survivingIds: surviving,
      emptyFlows: empty,
    );
  }
}
