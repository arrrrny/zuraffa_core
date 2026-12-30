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

    test(
      'disposing a queued effect before the drain leaves it unable to run',
      () {
        final owner = Object();
        final source = ZfaSignal<int>(owner, 0);
        var runs = 0;
        final effect = ZfaEffect(owner, () {
          source.value;
          runs++;
        });
        expect(runs, 1);

        zfaBatch(() {
          source.value = 2; // queue the effect
          effect.dispose(); // release it while queued
          expect(
            effect.isQueued,
            isFalse,
            reason: 'dispose must drop the queued effect before the drain',
          );
          source.value =
              3; // further writes must not resurrect the disposed effect
        });
        expect(
          runs,
          1,
          reason: 'a disposed effect must not run from a queued write',
        );

        // A later batch on an unrelated signal must still drain cleanly and the
        // disposed effect must not reappear.
        final other = ZfaSignal<int>(owner, 0);
        var otherRuns = 0;
        ZfaEffect(owner, () {
          other.value;
          otherRuns++;
        });
        expect(otherRuns, 1);
        zfaBatch(() {
          other.value = 1;
          source.value = 4;
        });
        expect(
          otherRuns,
          2,
          reason: 'an unrelated effect still runs after the drain',
        );
        expect(runs, 1, reason: 'the disposed effect never re-runs');
      },
    );

    test('isOwnerAlive is true while the owner is reachable', () {
      final owner = Object();
      final e = ZfaEffect(owner, () {});
      expect(e.isOwnerAlive, isTrue);
    });

    test('a write from an effect does not re-enter that effect (#271)', () {
      final owner = Object();
      final source = ZfaSignal<int>(owner, 0);
      var runs = 0;
      ZfaEffect(owner, () {
        runs++;
        final value = source.value;
        // Bounded: without the self-schedule guard this runs until the guard.
        if (runs < 10) source.value = value + 1;
      });
      expect(runs, 1, reason: 'its own write must not re-enter it');
      expect(source.value, 1, reason: 'the write still landed');
    });

    test('a self-disposed effect cannot re-subscribe by reading a signal', () {
      final owner = Object();
      final trigger = ZfaSignal<int>(owner, 0);
      final source = ZfaSignal<int>(owner, 0);
      var runs = 0;
      ZfaEffect? effect;
      effect = ZfaEffect(owner, () {
        runs++;
        trigger.value;
        if (runs == 2) {
          effect!.dispose();
          source.value; // a read after dispose must not re-subscribe
        }
      });
      expect(runs, 1);
      trigger.value = 1; // the second run releases the effect mid-run
      expect(effect.isDisposed, isTrue);
      source.value = 1; // would re-run the released effect if it re-subscribed
      expect(runs, 2, reason: 'a disposed effect never runs again');
    });

    test('a mid-batch disposed effect is not re-run by a later write', () {
      final owner = Object();
      final trigger = ZfaSignal<int>(owner, 0);
      final source = ZfaSignal<int>(owner, 0);
      var runs = 0;
      ZfaEffect? effect;
      effect = ZfaEffect(owner, () {
        runs++;
        trigger.value;
        if (runs == 2) {
          effect!.dispose();
          source.value; // re-subscription attempt at drain time
        }
      });
      zfaBatch(() {
        trigger.value = 1; // queues the effect; the drain waits for the batch
        source.value = 1; // the effect has not subscribed to source yet
      });
      expect(effect.isDisposed, isTrue);
      source.value = 2; // would re-run the released effect if it re-subscribed
      expect(runs, 2, reason: 'the released effect never runs again');
    });

    test('an effect still re-runs for another writer (#271)', () {
      final owner = Object();
      final source = ZfaSignal<int>(owner, 0);
      var runs = 0;
      ZfaEffect(owner, () {
        source.value;
        runs++;
      });
      expect(runs, 1);
      source.value = 5;
      expect(runs, 2, reason: 'self-suppression is not a general mute');
    });
  });

  group('_drain recovery (#661)', () {
    test('sibling effects keep firing after another effect throws', () {
      final owner = Object();
      final source = ZfaSignal<int>(owner, 0);
      var threw = 0;
      var siblingRuns = 0;
      ZfaEffect(owner, () {
        source.value;
        threw++;
        if (source.value == 2) throw StateError('boom');
      });
      ZfaEffect(owner, () {
        source.value;
        siblingRuns++;
      });
      expect(threw, 1);
      expect(siblingRuns, 1);

      // The throwing effect's error surfaces to the writer, but the sibling
      // must still run: a throw in one node must not strand the queue.
      expect(() => source.value = 2, throwsStateError);
      expect(threw, 2);
      expect(
        siblingRuns,
        2,
        reason: 'the sibling effect ran after the first one threw',
      );
    });

    test('a throwing computed does not strand the queued effects', () {
      final owner = Object();
      final source = ZfaSignal<int>(owner, 0);
      final bad = ZfaComputed<int>(owner, () {
        if (source.value == 2) throw StateError('computed boom');
        return source.value;
      });
      var dependentRuns = 0;
      var siblingRuns = 0;
      // The dependent reads the computed that throws at source==2 ...
      ZfaEffect(owner, () {
        source.value;
        bad.value;
        dependentRuns++;
      });
      // ... the sibling reads only the raw signal and is independent.
      ZfaEffect(owner, () {
        source.value;
        siblingRuns++;
      });
      expect(dependentRuns, 1);
      expect(siblingRuns, 1);

      expect(() => source.value = 2, throwsStateError);
      expect(
        siblingRuns,
        2,
        reason: 'the independent sibling ran after the computed threw',
      );
    });
  });

  group('self-write through ZfaComputed (#661)', () {
    test('an effect writing a signal it reads, via a computed, terminates', () {
      final owner = Object();
      final source = ZfaSignal<int>(owner, 0);
      final mirrored = ZfaComputed<int>(owner, () => source.value);
      final observed = <int>[];
      var runs = 0;
      ZfaEffect(owner, () {
        final sv = source.value;
        final cv = mirrored.value; // the write is routed through this edge
        observed.add(sv * 1000 + cv);
        runs++;
        if (runs < 100000) source.value = sv + 1; // self-write via mirrored
      });
      // The #271 self-write must not re-enter the effect through the computed
      // edge: it terminates instead of looping, in one consistent run.
      expect(runs, 1, reason: 'the self-write must not re-run the effect');
      expect(observed, [0], reason: 'one consistent run at (0, 0)');
      expect(source.value, 1);
    });
  });
}
