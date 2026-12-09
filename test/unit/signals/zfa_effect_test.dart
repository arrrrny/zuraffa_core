import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

void main() {
  group('ZfaEffect', () {
    test('runs once immediately on creation', () {
      final owner = Object();
      final source = ZfaSignal<int>(owner, 1);
      var runs = 0;
      ZfaEffect(owner, () {
        source.value;
        runs++;
      });
      expect(runs, 1);
    });

    test('re-runs when a read signal changes', () {
      final owner = Object();
      final source = ZfaSignal<int>(owner, 1);
      var runs = 0;
      ZfaEffect(owner, () {
        source.value;
        runs++;
      });
      source.value = 2;
      expect(runs, 2);
    });

    test('does not re-run for an equal value assignment', () {
      final owner = Object();
      final source = ZfaSignal<int>(owner, 1);
      var runs = 0;
      ZfaEffect(owner, () {
        source.value;
        runs++;
      });
      source.value = 1;
      expect(runs, 1);
    });

    test('re-subscribes to the signals it reads on each run', () {
      final owner = Object();
      final toggle = ZfaSignal<bool>(owner, true);
      final a = ZfaSignal<int>(owner, 0);
      final b = ZfaSignal<int>(owner, 0);
      var seen = -1;
      ZfaEffect(owner, () => seen = toggle.value ? a.value : b.value);
      expect(seen, 0);
      b.value = 9; // not a dependency yet
      expect(seen, 0);
      toggle.value = false;
      expect(seen, 9);
    });

    test('reads the same signal twice without double-subscribing', () {
      final owner = Object();
      final source = ZfaSignal<int>(owner, 1);
      var runs = 0;
      ZfaEffect(owner, () {
        source.value;
        source.value;
        runs++;
      });
      expect(runs, 1);
      source.value = 2;
      expect(runs, 2, reason: 'one re-run, not two');
    });

    test('dispose releases the effect: no later change runs it again', () {
      final owner = Object();
      final source = ZfaSignal<int>(owner, 1);
      var runs = 0;
      final effect = ZfaEffect(owner, () {
        source.value;
        runs++;
      });
      expect(runs, 1);
      expect(effect.isDisposed, isFalse);

      effect.dispose();
      expect(effect.isDisposed, isTrue);

      source.value = 2;
      expect(runs, 1, reason: 'a released effect never re-runs');
      expect(effect.dispose, returnsNormally, reason: 'idempotent');
      expect(effect.isDisposed, isTrue);
    });

    test('dispose of a queued effect drops the pending run', () {
      final owner = Object();
      final source = ZfaSignal<int>(owner, 1);
      var runs = 0;
      final effect = ZfaEffect(owner, () {
        source.value;
        runs++;
      });
      expect(runs, 1);

      zfaBatch(() {
        source.value = 2; // schedules the effect — the drain is deferred
        effect.dispose(); // ... and the release drops the queued run
      });
      expect(runs, 1, reason: 'the pending run left with the release');
    });

    test('isOwnerAlive is true while the owner is reachable', () {
      final owner = Object();
      final e = ZfaEffect(owner, () {});
      expect(e.isOwnerAlive, isTrue);
    });
  });
}
