import 'dart:async';

import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

/// Forces a garbage collection by allocating until a probe [WeakReference] is
/// cleared, yielding to the event loop between rounds. The Dart VM exposes no
/// explicit `System.gc`; allocation pressure plus a yield is the supported way
/// to provoke one from a test.
///
/// Returns whether the probe was actually collected within the bounded retry
/// budget. The result is a fact the test asserts (see the negative/positive
/// flows), never a reason to skip: a skipped verdict hid real reclamation
/// regressions (issue #717).
Future<bool> _forceGc() async {
  final probe = WeakReference<Object>(Object());
  for (var round = 0; round < 200 && probe.target != null; round++) {
    final sink = <Object>[];
    for (var i = 0; i < 2000; i++) {
      sink.add(Object());
    }
    await Future<void>.delayed(Duration.zero);
  }
  return probe.target == null;
}

/// Builds a signal/computed/effect island owned by a fresh owner, registers weak
/// references to every node with the production [ZfaSignalLeakDetector], and
/// returns — so no strong reference to the owner or the nodes survives this
/// call. The local detector this file used to carry is gone: the production
/// detector is the single implementation under test (issue #696).
void _buildSignalAndComputed(ZfaSignalLeakDetector detector) {
  final Object owner = Object();
  final signal = ZfaSignal<int>(owner, 1);
  final computed = ZfaComputed<int>(owner, () => signal.value * 2);
  // Touch the graph so every node is wired up and subscribed.
  computed.value;
  ZfaEffect(owner, () => computed.value);
  detector
    ..watch(signal)
    ..watch(computed);
}

/// Builds a two-signal island with a computed and an effect over them.
void _buildWholeIsland(ZfaSignalLeakDetector detector) {
  final Object owner = Object();
  final a = ZfaSignal<int>(owner, 0);
  final b = ZfaSignal<int>(owner, 0);
  final sum = ZfaComputed<int>(owner, () => a.value + b.value);
  sum.value;
  final effect = ZfaEffect(owner, () => sum.value);
  detector
    ..watch(a)
    ..watch(b)
    ..watch(sum)
    ..watch(effect);
}

void main() {
  group('ZfaSignalLeakDetector (production)', () {
    test('zero retained references after the owner is collected', () async {
      final detector = ZfaSignalLeakDetector();
      _buildSignalAndComputed(detector);
      var collected = false;
      final report = await detector.verify(() async {
        collected = await _forceGc();
      });
      expect(
        collected,
        isTrue,
        reason:
            'collection pressure did not observe a GC; the reclamation '
            'assertion taken without one would be a false negative, so this is '
            'a red here rather than a skip',
      );
      expect(report.watchedCount, 2);
      expect(report.retained, isEmpty);
      expect(report.passed, isTrue);
    });

    test('a node kept alive by the caller reports a dead owner', () async {
      Object? owner = Object();
      final signal = ZfaSignal<int>(owner, 1);
      expect(signal.isOwnerAlive, isTrue);
      owner = null;
      // Deterministic, GC-free half of the proof: while the owner is alive
      // the node reports it; the reclamation of the owner is asserted below.
      final collected = await _forceGc();
      expect(
        collected,
        isTrue,
        reason:
            'collection pressure did not observe a GC; the owner '
            'reclamation assertion taken without one would be a false '
            'negative, so this is a red here rather than a skip',
      );
      // The caller still holds `signal`, so the node survives; only the owner
      // is gone, which the weak back-reference reports.
      expect(signal.isOwnerAlive, isFalse);
    });

    test('a collected owner releases its whole reactive island', () async {
      final detector = ZfaSignalLeakDetector();
      _buildWholeIsland(detector);
      var collected = false;
      final report = await detector.verify(() async {
        collected = await _forceGc();
      });
      expect(
        collected,
        isTrue,
        reason:
            'collection pressure did not observe a GC; the reclamation '
            'assertion taken without one would be a false negative, so this is '
            'a red here rather than a skip',
      );
      expect(report.watchedCount, 4);
      expect(report.retained, isEmpty);
      expect(report.passed, isTrue);
    });

    test('a retained owner keeps its island reported retained (negative)', () async {
      // Deterministic negative control: with the owner strongly held and
      // nothing collected, the island is retained by construction, so the
      // production detector must report it — proving the reclamation
      // assertions above are not vacuous.
      final Object owner = Object();
      final signal = ZfaSignal<int>(owner, 1);
      final computed = ZfaComputed<int>(owner, () => signal.value * 2);
      computed.value;
      final detector = ZfaSignalLeakDetector()
        ..watch(signal)
        ..watch(computed);
      final report = await detector.verify(() async {
        expect(
          await _forceGc(),
          isTrue,
          reason:
              'collection pressure did not observe a GC; the negative-control '
              'assertion taken without one would be a false negative, so this '
              'is a red here rather than a skip',
        );
      });
      expect(
        report.retained,
        isNotEmpty,
        reason: 'a strongly held owner retains its island',
      );
      expect(report.retained, containsAll(<int>[0, 1]));
      expect(owner, isNotNull);
    });
  });
}
