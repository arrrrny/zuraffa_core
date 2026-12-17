import 'dart:async';

import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

/// A node the caller keeps forever — the detector must report it retained.
final class _Pinned {
  int value = 0;
}

/// Builds a signal/computed/effect island owned by a fresh owner, registers
/// weak references to every node with [detector], and returns — so no strong
/// reference to the owner or the nodes survives this call frame.
void _buildIsland(ZfaSignalLeakDetector detector) {
  final Object owner = Object();
  final signal = ZfaSignal<int>(owner, 1);
  final computed = ZfaComputed<int>(owner, () => signal.value * 2);
  computed.value;
  final effect = ZfaEffect(owner, () => computed.value);
  detector
    ..watch(signal)
    ..watch(computed)
    ..watch(effect);
}

/// Builds an effect owned by a throwaway owner that subscribes to [signal],
/// registers it with [detector], and returns — so neither the owner nor the
/// effect is strongly referenced from the caller afterwards.
void _subscribeAndForget(
  ZfaSignalLeakDetector detector,
  ZfaSignal<int> signal,
) {
  final Object owner = Object();
  final effect = ZfaEffect(owner, () {
    signal.value;
  });
  detector.watch(effect);
}

/// Real collection pressure: allocate until a probe weak reference clears,
/// yielding between rounds. Returns whether a collection was actually observed.
Future<bool> _forceGc() async {
  final probe = WeakReference<Object>(Object());
  for (var round = 0; round < 200 && probe.target != null; round++) {
    final sink = <Object>[];
    for (var i = 0; i < 2000; i++) {
      sink.add(Object());
    }
    sink.length;
    await Future<void>.delayed(Duration.zero);
  }
  return probe.target == null;
}

void main() {
  group('ZfaSignalLeakDetector', () {
    test('a collected island leaves zero retained references', () async {
      final detector = ZfaSignalLeakDetector();
      _buildIsland(detector);
      var collected = false;
      final report = await detector.verify(() async {
        collected = await _forceGc();
      });
      expect(detector.watchedCount, 3);
      expect(report.watchedCount, 3);
      expect(report.retained, isEmpty);
      expect(report.retainedCount, 0);
      expect(report.passed, isTrue);
      expect(report.certified, isTrue);
      // The verdict is what the detector claims; a GC hiccup is reported as a
      // skip rather than a hard red it did not prove (see the existing
      // test/unit/signals/signal_leak_detector_test.dart for the pattern).
      if (!collected) {
        markTestSkipped('GC did not run — inconclusive, not a leak');
      }
    });

    test('a node the caller still holds is reported retained', () async {
      final detector = ZfaSignalLeakDetector();
      final pinned = _Pinned();
      detector.watch(pinned);
      final report = await detector.verify(_forceGc);
      expect(pinned.value, 0);
      expect(report.retained, <int>[0]);
      expect(report.retainedCount, 1);
      expect(report.passed, isFalse);
      expect(report.certified, isFalse);
    });

    test('the report names the exact retained indexes', () async {
      final detector = ZfaSignalLeakDetector();
      final first = _Pinned();
      final third = _Pinned();
      detector
        ..watch(first)
        ..watch(_Pinned())
        ..watch(third);
      expect(first.value + third.value, 0);
      final report = await detector.verify(_forceGc);
      expect(report.retained, containsAll(<int>[0, 2]));
      expect(report.retained, isNot(contains(1)));
    });

    test(
      'a disposed signal is reclaimed while its owner stays alive',
      () async {
        final detector = ZfaSignalLeakDetector();
        final owner = Object();
        // The effect stays alive (owned by `owner`) and holds a dependency edge
        // on the signal until dispose reverse-detaches it.
        final cell = <ZfaSignal<int>>[ZfaSignal<int>(owner, 2)];
        final effect = ZfaEffect(owner, () {
          cell.first.value;
        });
        detector.watch(cell.first);
        cell.first.dispose();
        cell.clear(); // the effect's closure no longer holds the signal
        var collected = false;
        final report = await detector.verify(() async {
          collected = await _forceGc();
        });
        // A GC hiccup is inconclusive, not a leak: check it before asserting,
        // or the retained assertion turns the skip into a red test.
        if (!collected) {
          markTestSkipped('GC did not run — inconclusive, not a leak');
          return;
        }
        // Both stay reachable through the verdict: the owner is the point of
        // the test, and the effect is the subscriber dispose must release.
        // The owner reference is a reachability anchor, not a claim.
        expect(owner, isNotNull);
        expect(effect.isDisposed, isFalse);
        expect(report.watchedCount, 1);
        expect(report.retained, isEmpty);
      },
    );

    test(
      'a disposed signal releases its subscribers while it stays alive',
      () async {
        final detector = ZfaSignalLeakDetector();
        final owner = Object();
        final signal = ZfaSignal<int>(owner, 1);
        _subscribeAndForget(detector, signal);
        signal.dispose();
        var collected = false;
        final report = await detector.verify(() async {
          collected = await _forceGc();
        });
        // A GC hiccup is inconclusive, not a leak: check it before asserting,
        // or the retained assertion turns the skip into a red test.
        if (!collected) {
          markTestSkipped('GC did not run — inconclusive, not a leak');
          return;
        }
        // The owner reference is a reachability anchor, not a claim; the
        // observable version of it is `isOwnerAlive` below.
        expect(owner, isNotNull);
        expect(signal.isOwnerAlive, isTrue); // the signal outlives the verdict
        expect(report.watchedCount, 1);
        expect(report.retained, isEmpty);
      },
    );

    test('an explicitly unwatched node is not reported', () async {
      final detector = ZfaSignalLeakDetector();
      final pinned = _Pinned();
      detector.watch(pinned);
      detector.unwatch(pinned);
      final report = await detector.verify(() async {});
      expect(pinned.value, 0);
      expect(detector.watchedCount, 0);
      expect(report.watchedCount, 0);
      expect(report.retained, isEmpty);
    });

    test('an empty watchlist is a vacuous pass, never certified', () async {
      final detector = ZfaSignalLeakDetector();
      final report = await detector.verify(() async {});
      expect(report.passed, isTrue);
      expect(report.certified, isFalse);
    });

    test('the pressure pass completes before the verdict is taken', () async {
      final detector = ZfaSignalLeakDetector();
      final pinned = _Pinned();
      detector.watch(pinned);
      var pressured = false;
      final reportFuture = detector.verify(() async {
        await Future<void>.delayed(Duration.zero);
        pressured = true;
      });
      expect(pressured, isFalse, reason: 'the callback is still pending');
      final report = await reportFuture;
      expect(
        pressured,
        isTrue,
        reason: 'the verdict follows the pressure pass',
      );
      expect(report.retained, <int>[0]);
    });

    test('unwatching a node that is not watched changes nothing', () async {
      final detector = ZfaSignalLeakDetector();
      final pinned = _Pinned();
      detector.watch(pinned);
      detector.unwatch(_Pinned());
      expect(detector.watchedCount, 1);
      final report = await detector.verify(() async {});
      expect(report.retained, <int>[0]);
      detector.unwatch(pinned);
      expect(detector.watchedCount, 0);
      expect((await detector.verify(() async {})).retained, isEmpty);
    });
  });
}
