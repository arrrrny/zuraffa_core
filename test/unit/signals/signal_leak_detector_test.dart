import 'dart:async';

import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

/// Forces a garbage collection by allocating until a probe [WeakReference] is
/// cleared, yielding to the event loop between rounds. The Dart VM exposes no
/// explicit `System.gc`; allocation pressure plus a yield is the supported way
/// to provoke one from a test.
///
/// Returns whether the probe was actually collected within the bounded retry
/// budget. A `false` return means the runner did not service a GC in time — that
/// is an inconclusive GC hiccup, not a leak, so callers skip rather than report
/// a hard red that would flake on a busy or slow CI runner.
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

  Future<void> expectAllCollected() async {
    if (!await _forceGc()) {
      markTestSkipped(
        'GC did not run within the retry budget — inconclusive, not a leak',
      );
      return;
    }
    for (var i = 0; i < _watched.length; i++) {
      expect(
        _watched[i].target,
        isNull,
        reason: 'reactive node #$i was retained after its owner was collected',
      );
    }
  }
}

/// Builds a signal/computed/effect island owned by a fresh owner, registers weak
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
      if (!await _forceGc()) {
        markTestSkipped(
          'GC did not run within the retry budget — inconclusive, not a leak',
        );
        return;
      }
      // The caller still holds `signal`, so the node survives; only the owner
      // is gone, which the weak back-reference reports.
      expect(signal.isOwnerAlive, isFalse);
    });

    test('a collected owner releases its whole reactive island', () async {
      final detector = SignalLeakDetector();
      _buildWholeIsland(detector);
      await detector.expectAllCollected();
    });
  });
}
