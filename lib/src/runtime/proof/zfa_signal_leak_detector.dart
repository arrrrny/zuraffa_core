import 'dart:async';

import 'package:zorphy_annotation/zorphy_annotation.dart';

part 'zfa_signal_leak_detector.zorphy.dart';

/// Provokes a garbage collection so the weak references a
/// [ZfaSignalLeakDetector] holds can be observed after it (ZFC-016).
///
/// The Dart VM exposes no explicit `System.gc`, so the only honest way to
/// collect is to create allocation pressure and yield to the event loop until a
/// probe is reclaimed. Keeping the provocation at the caller means the detector
/// stays deterministic — one provocation, one verdict — and lets a test supply
/// an exact collection instead of hoping the runner schedules one.
typedef ZfaCollectionPressure = Future<void> Function();

/// The verdict of one [ZfaSignalLeakDetector.verify] pass (ZFC-016).
///
/// A Zorphy value archetype: the watched count and the retained indexes are the
/// whole state, so equality, `copyWith` and the wire codec are generated. The
/// derived predicates are behavior, not state, so they live in
/// [ZfaLeakReportDerived] beside the archetype.
@ZorphyValue()
@immutable
class $ZfaLeakReport {
  /// Creates a leak report for [watchedCount] watched nodes, of which
  /// [retained] are still reachable.
  const $ZfaLeakReport({required this.watchedCount, required this.retained});

  /// How many nodes were watched when the verdict was taken.
  final int watchedCount;

  /// The indexes (in watch order) of the watched nodes still reachable when
  /// the verdict was taken. Empty when every watched node was reclaimed.
  final List<int> retained;
}

/// The verdict predicates over a [ZfaLeakReport].
///
/// Behavior, not state: the generator emits exactly the fields an archetype
/// declares, so a derived getter declared inside the archetype would become a
/// constructor argument and an equality member. It is an extension here so the
/// call site stays `report.retainedCount`.
extension ZfaLeakReportDerived on ZfaLeakReport {
  /// How many watched nodes survived the pass.
  int get retainedCount => retained.length;

  /// Whether the pass proved release: no watched node survived it.
  ///
  /// A pass with nothing watched is a **vacuous pass** — it proves nothing —
  /// which is why [certified] is the stronger claim.
  bool get passed => retained.isEmpty;

  /// Whether the pass proves the watched island was reclaimed: at least one
  /// node was watched and none survived.
  bool get certified => watchedCount > 0 && retained.isEmpty;
}

/// Detects signal-graph leaks without confounding them with GC timing
/// (ZFC-016).
///
/// The detector holds only [WeakReference]s to the reactive nodes an owner
/// created; the caller then drops every strong reference, runs a
/// [ZfaCollectionPressure] pass, and [verify] reports which watched nodes the
/// VM reclaimed. The owner is the single GC root of its reactive island
/// ([zfa_signals]), so once the owner dies the whole island — signals,
/// computeds, effects and their subscription links — must be reclaimed with
/// it.
///
/// The detector never decides whether a collection happened: [verify] is only
/// meaningful after a pressure pass that itself observed a collection (the
/// standard probe pattern), so a GC hiccup is never reported as a leak.
final class ZfaSignalLeakDetector {
  /// Creates an empty detector.
  ZfaSignalLeakDetector();

  final List<WeakReference<Object>> _watched = <WeakReference<Object>>[];

  /// Starts watching [node]; it is reported by index in
  /// [ZfaLeakReport.retained] if the collection pass does not reclaim it.
  /// Watching a node that is already watched is a no-op, so the watched set is
  /// the distinct nodes and [watchedCount] never double-counts a single node.
  void watch(Object node) {
    for (final reference in _watched) {
      if (identical(reference.target, node)) return;
    }
    _watched.add(WeakReference<Object>(node));
  }

  /// Stops watching [node]; a node that is not watched is a no-op.
  ///
  /// Taking the node rather than an index means the detector has no positional
  /// state to get wrong: the only way to stop watching something is to name
  /// it, and naming something never watched simply changes nothing.
  void unwatch(Object node) {
    _watched.removeWhere((reference) => identical(reference.target, node));
  }

  /// How many nodes are currently watched.
  int get watchedCount => _watched.length;

  /// Runs [pressure], then reports which watched nodes are still reachable.
  ///
  /// The pressure pass runs before the verdict so a caller that dropped its
  /// last strong reference is checking the state *after* collection, not the
  /// transient state before it. The report is a snapshot: later collection
  /// cannot change a verdict already returned.
  Future<ZfaLeakReport> verify(ZfaCollectionPressure pressure) async {
    await pressure();
    final retained = <int>[];
    for (var i = 0; i < _watched.length; i++) {
      if (_watched[i].target != null) retained.add(i);
    }
    return ZfaLeakReport.fromTrusted(
      watchedCount: _watched.length,
      retained: List<int>.unmodifiable(retained),
    );
  }
}
