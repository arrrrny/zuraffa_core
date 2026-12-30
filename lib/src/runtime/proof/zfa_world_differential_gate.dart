import 'package:zorphy_annotation/zorphy_annotation.dart';

import '../failure/result.dart';
import 'zfa_deep_equals.dart';

part 'zfa_world_differential_gate.zorphy.dart';

/// The verdict of a [ZfaWorldDifferentialGate] run (ZFC-016).
enum ZfaDiffVerdict {
  /// Every behavior landed parity or a rehearsed storm.
  pass,

  /// At least one behavior drifted, or a declared storm never fired.
  drift,
}

/// How one behavior's world/real pair classified (ZFC-016).
enum ZfaDiffClass {
  /// Green in both lanes with identical payloads.
  parity,

  /// The world lane landed exactly the declared honest red while the real lane
  /// is green.
  stormProof,

  /// Anything else — red in both lanes, red in the real lane only, green in
  /// both with different payloads, or an undeclared world red.
  drift,
}

/// One behavior the differential gate executes in both bindings (ZFC-016).
///
/// Hand-written because [world] and [real] are closures — behavior a wire codec
/// cannot encode — so this is not plain data despite being immutable.
@immutable
final class ZfaDifferentialBehavior {
  /// Creates a behavior named [name] whose world binding is [world] and whose
  /// real-adapter binding is [real].
  ///
  /// [expectWorldRed] declares that the world binding is *supposed* to land an
  /// honest red — a failure-storm behavior. Such a behavior is storm-proof only
  /// when the world red actually fires and the real lane is green and the
  /// thrown error satisfies [expectWorldError]; a declared storm that never
  /// fires, or throws something other than the declared error, is drift (issue
  /// #669).
  const ZfaDifferentialBehavior({
    required this.name,
    required this.world,
    required this.real,
    this.expectWorldRed = false,
    this.expectWorldError,
  });

  /// The behavior's causal name.
  final String name;

  /// Runs the behavior inside the simulated world.
  final Object? Function() world;

  /// Runs the behavior against the real-adapter harness (no world semantics).
  final Object? Function() real;

  /// Whether the world lane is declared to land an honest red.
  final bool expectWorldRed;

  /// Optional predicate the world lane's thrown error must satisfy for a
  /// declared storm to count as storm-proof. When absent, a declared storm is
  /// under-specified and classified drift, never storm-proof (issue #669).
  final bool Function(Object? worldError)? expectWorldError;
}

/// One behavior's differential comparison row (ZFC-016).
///
/// A Zorphy value archetype — five scalar fields, so equality and the wire
/// codec are generated rather than hand-written.
@ZorphyValue()
@immutable
class $ZfaDiffRow {
  /// Creates a comparison row.
  const $ZfaDiffRow({
    required this.behavior,
    required this.outcome,
    required this.worldPassed,
    required this.realPassed,
    required this.payloadsEqual,
  });

  /// The behavior's name.
  final String behavior;

  /// The classification of the world/real pair.
  final ZfaDiffClass outcome;

  /// Whether the world binding landed green.
  final bool worldPassed;

  /// Whether the real binding landed green.
  final bool realPassed;

  /// Whether both lanes' payloads are equal. Only meaningful when both lanes
  /// are green; `false` otherwise.
  final bool payloadsEqual;
}

/// The differential run's result (ZFC-016).
///
/// A Zorphy value archetype: the row list, the unrehearsed storm names and the
/// verdict are the whole state, so equality and the wire codec are generated.
/// The derived counters and predicates are behavior, not state, so they live in
/// [ZfaDiffReportDerived] beside the archetype.
@ZorphyValue()
@immutable
class $ZfaDiffReport {
  /// Creates a report from its rows, unrehearsed storms and verdict.
  const $ZfaDiffReport({
    required this.rows,
    required this.unrehearsedStorms,
    required this.verdict,
  });

  /// Every behavior's comparison row, in program order.
  final List<ZfaDiffRow> rows;

  /// The names of behaviors declared [ZfaDifferentialBehavior.expectWorldRed]
  /// whose world binding never actually went red.
  final List<String> unrehearsedStorms;

  /// The gate's verdict.
  final ZfaDiffVerdict verdict;
}

/// The classification arithmetic over a [ZfaDiffReport]'s rows.
///
/// Behavior, not state: the generator emits exactly the fields an archetype
/// declares, so a derived getter declared inside the archetype would become a
/// constructor argument and an equality member. It is an extension here so the
/// call site stays `report.parity`.
extension ZfaDiffReportDerived on ZfaDiffReport {
  /// The number of parity rows.
  int get parity => rows.where((r) => r.outcome == ZfaDiffClass.parity).length;

  /// The number of storm-proof rows.
  int get stormProof =>
      rows.where((r) => r.outcome == ZfaDiffClass.stormProof).length;

  /// The number of drift rows.
  int get drift => rows.where((r) => r.outcome == ZfaDiffClass.drift).length;

  /// Whether every declared storm was rehearsed.
  bool get stormsRehearsed => unrehearsedStorms.isEmpty;

  /// Whether the run proves every behavior.
  ///
  /// A run with no rows proves nothing, so an empty program is a **vacuous
  /// pass** — [verdict] is [ZfaDiffVerdict.pass] because nothing drifted, but
  /// no behavior was certified.
  bool get provesBehaviors => rows.isNotEmpty && verdict == ZfaDiffVerdict.pass;
}

/// One binding's outcome, with any raw failure contained (ZFC-016).
///
/// The gate compares outcomes, never raw exceptions: a binding that throws is
/// a red lane, and the thrown object becomes the payload for reporting. This
/// keeps the gate total — no behavior can crash the gate itself.
///
/// Hand-written because [payload] is the object a binding THREW — an arbitrary
/// throwable the wire codec cannot decode back — and because its only
/// constructor is the private `_` funnelled through the [ZfaDiffOutcome.of]
/// factory that runs the closure. A generated `fromTrusted` could not keep that
/// containment, so this stays a hand-written wrapper rather than a value
/// archetype.
@immutable
final class ZfaDiffOutcome {
  const ZfaDiffOutcome._(this.passed, this.payload);

  /// Runs [run], capturing either its value or the object it threw, and
  /// unwrapping a kernel [Result]: an `Err` is a red lane (never a green payload
  /// that could score parity), an `Ok` yields its value (issue #669).
  factory ZfaDiffOutcome.of(Object? Function() run) {
    try {
      final value = run();
      if (value is Result) {
        if (value.isErr) {
          return ZfaDiffOutcome._(false, value.errorOrNull);
        }
        return ZfaDiffOutcome._(true, value.valueOrNull);
      }
      return ZfaDiffOutcome._(true, value);
    } on Object catch (error) {
      return ZfaDiffOutcome._(false, error);
    }
  }

  /// Whether the binding returned instead of throwing.
  final bool passed;

  /// The returned value, or the thrown object when [passed] is false.
  final Object? payload;
}

/// The world differential gate (ZFC-016): the same behaviors must be green
/// against the simulated world AND against the real-adapter harness.
///
/// The gate executes every [ZfaDifferentialBehavior] twice — once through its
/// world binding (virtual clock, latency bands, failure storms) and once
/// through its real binding (the direct harness, no world semantics) — then
/// classifies the pair:
///
/// - [ZfaDiffClass.parity] — green in both lanes with identical payloads. This
///   is the literal proof that the simulation layer did not corrupt the
///   functional outcome.
/// - [ZfaDiffClass.stormProof] — the world lane landed exactly the declared
///   honest red while the real lane is green: the storm did what its schedule
///   declared. Recorded as rehearsed, never silently passed.
/// - [ZfaDiffClass.drift] — everything else: red in both lanes, red in the
///   real lane only, green in both with different payloads, or a world red the
///   program does not explain. Drift fails the gate.
///
/// A declared storm that never fired is reported in
/// [ZfaDiffReport.unrehearsedStorms] and fails the gate: unrehearsed failure
/// semantics are a finding, not a pass.
final class ZfaWorldDifferentialGate {
  /// Creates a gate.
  const ZfaWorldDifferentialGate();

  /// Runs [program] in both bindings and classifies every behavior.
  ZfaDiffReport run(List<ZfaDifferentialBehavior> program) {
    final rows = <ZfaDiffRow>[];
    final unrehearsed = <String>[];
    for (final behavior in program) {
      final world = ZfaDiffOutcome.of(behavior.world);
      final real = ZfaDiffOutcome.of(behavior.real);
      final ZfaDiffClass outcome;
      if (behavior.expectWorldRed && world.passed) {
        // A declared storm that never fired is drift, not parity (issue #669).
        outcome = ZfaDiffClass.drift;
      } else if (world.passed && real.passed) {
        outcome = zfaDeepEquals(world.payload, real.payload)
            ? ZfaDiffClass.parity
            : ZfaDiffClass.drift;
      } else if (!world.passed &&
          real.passed &&
          behavior.expectWorldRed &&
          behavior.expectWorldError != null &&
          behavior.expectWorldError!(world.payload)) {
        // Storm-proof only when the thrown error satisfies the declared
        // predicate; any other throw is drift, never storm-proof (issue #669).
        outcome = ZfaDiffClass.stormProof;
      } else {
        outcome = ZfaDiffClass.drift;
      }
      if (behavior.expectWorldRed && world.passed) {
        unrehearsed.add(behavior.name);
      }
      rows.add(
        ZfaDiffRow.fromTrusted(
          behavior: behavior.name,
          outcome: outcome,
          worldPassed: world.passed,
          realPassed: real.passed,
          payloadsEqual: outcome == ZfaDiffClass.parity,
        ),
      );
    }
    final drifted = rows.any((r) => r.outcome == ZfaDiffClass.drift);
    return ZfaDiffReport.fromTrusted(
      rows: List<ZfaDiffRow>.unmodifiable(rows),
      unrehearsedStorms: List<String>.unmodifiable(unrehearsed),
      verdict: drifted || unrehearsed.isNotEmpty
          ? ZfaDiffVerdict.drift
          : ZfaDiffVerdict.pass,
    );
  }
}
