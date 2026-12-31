import 'dart:async';

import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

/// Forces a garbage collection by allocating until a probe [WeakReference] is
/// cleared, yielding to the event loop between rounds. The Dart VM exposes no
/// explicit `System.gc`; allocation pressure plus a yield is the supported way
/// to provoke one from a test.
///
/// Returns whether the probe was actually collected within the bounded retry
/// budget. The result is a fact the test asserts (see `expectAllCollected` and
/// the negative/positive flows), never a reason to skip: a skipped verdict hid
/// real reclamation regressions (issue #717).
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

/// Detects signal-graph leaks: it holds only [WeakReference]s to the reactive
/// nodes an owner created, drops every strong reference, and asserts the VM
/// reclaims all of them once the owner is collected.
class SignalLeakDetector {
  SignalLeakDetector();

  final List<WeakReference<Object>> _watched = <WeakReference<Object>>[];

  void watch(Object node) => _watched.add(WeakReference<Object>(node));

  /// The indexes (in watch order) of the watched nodes still reachable.
  ///
  /// Exposed so a negative control can assert non-empty retention without a
  /// collection: a node kept alive by a strong reference is never reclaimed,
  /// so its weak target is non-null deterministically.
  List<int> get retained => [
    for (var i = 0; i < _watched.length; i++)
      if (_watched[i].target != null) i,
  ];

  /// Asserts every watched node was reclaimed after an observed collection.
  ///
  /// The old implementation skipped when the pressure loop did not observe a
  /// collection — a silent skip that hid real leaks (issue #717). The pressure
  /// result is now asserted: a missed collection under this pressure, in a
  /// test that holds no strong reference, is a red, never an inconclusive
  /// skip.
  Future<void> expectAllCollected() async {
    final collected = await _forceGc();
    expect(
      collected,
      isTrue,
      reason:
          'collection pressure did not observe a GC; the reclamation '
          'assertion taken without one would be a false negative, so this is '
          'a red here rather than a skip',
    );
    for (var i = 0; i < _watched.length; i++) {
      expect(
        _watched[i].target,
        isNull,
        reason: 'reactive node #$i was retained after its owner was collected',
      );
    }
  }
}

/// Builds a signal/computed island owned by a fresh owner, registers weak
/// references to every node with [detector], and returns — so no strong
/// reference to the owner or the nodes survives this call.
void _buildSignalAndComputed(SignalLeakDetector detector) {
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
void _buildWholeIsland(SignalLeakDetector detector) {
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
  group('SignalLeakDetector', () {
    test('zero retained references after the owner is collected', () async {
      final detector = SignalLeakDetector();
      _buildSignalAndComputed(detector);
      await detector.expectAllCollected();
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
      final detector = SignalLeakDetector();
      _buildWholeIsland(detector);
      await detector.expectAllCollected();
    });

    test(
      'a retained owner keeps its island reported retained (negative)',
      () async {
        // Deterministic negative control: with the owner strongly held and
        // nothing collected, the island is retained by construction, so the
        // detector must report it — proving the reclamation assertions above
        // are not vacuous. (File 1's negative omits disposal; this island has
        // no dispose, so the strong owner is the retention root here.)
        final Object owner = Object();
        final signal = ZfaSignal<int>(owner, 1);
        final computed = ZfaComputed<int>(owner, () => signal.value * 2);
        computed.value;
        final detector = SignalLeakDetector()
          ..watch(signal)
          ..watch(computed);
        final collected = await _forceGc();
        expect(collected, isTrue);
        expect(
          detector.retained,
          isNotEmpty,
          reason: 'a strongly held owner retains its island',
        );
        expect(detector.retained, containsAll(<int>[0, 1]));
        expect(owner, isNotNull);
      },
    );
  });
}
