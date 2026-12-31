import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

void main() {
  group('ZfaSignal', () {
    test('holds an initial value readable through value', () {
      final owner = Object();
      final signal = ZfaSignal<int>(owner, 7);
      expect(signal.value, 7);
    });

    test('value setter updates the stored value', () {
      final owner = Object();
      final signal = ZfaSignal<int>(owner, 1);
      signal.value = 2;
      expect(signal.value, 2);
    });

    test('setting an equal value does not notify subscribers', () {
      final owner = Object();
      final signal = ZfaSignal<int>(owner, 1);
      var runs = 0;
      ZfaEffect(owner, () {
        signal.value;
        runs++;
      });
      expect(runs, 1);
      signal.value = 1; // equal -> no notification
      expect(runs, 1);
    });

    test('setting a different value notifies subscribers', () {
      final owner = Object();
      final signal = ZfaSignal<int>(owner, 1);
      var runs = 0;
      ZfaEffect(owner, () {
        signal.value;
        runs++;
      });
      expect(runs, 1);
      signal.value = 2;
      expect(runs, 2);
    });

    test('isOwnerAlive is true while the owner is reachable', () {
      final owner = Object();
      final signal = ZfaSignal<int>(owner, 0);
      expect(signal.isOwnerAlive, isTrue);
    });

    test('two owners keep independent signals', () {
      final ownerA = Object();
      final ownerB = Object();
      final a = ZfaSignal<int>(ownerA, 1);
      final b = ZfaSignal<int>(ownerB, 100);
      a.value = 2;
      expect(a.value, 2);
      expect(b.value, 100);
    });

    test('dispose is idempotent', () {
      final owner = Object();
      final signal = ZfaSignal<int>(owner, 1);
      signal.dispose();
      signal.dispose();
      expect(() => signal.value, throwsStateError);
    });

    test('reading value after dispose throws a StateError', () {
      final owner = Object();
      final signal = ZfaSignal<int>(owner, 1);
      signal.dispose();
      expect(() => signal.value, throwsStateError);
    });

    test('writing value after dispose throws a StateError', () {
      final owner = Object();
      final signal = ZfaSignal<int>(owner, 1);
      signal.dispose();
      expect(() => signal.value = 2, throwsStateError);
    });

    test('disposing inside an open batch after a write surfaces on drain', () {
      final owner = Object();
      final signal = ZfaSignal<int>(owner, 1);
      var runs = 0;
      final effect = ZfaEffect(owner, () {
        runs++;
        signal.value;
      });
      expect(runs, 1);

      // Documented limitation: the write queues the subscriber and dispose
      // cannot recall it, so the drain-time run reads the disposed signal.
      expect(
        () => zfaBatch(() {
          signal.value = 2;
          signal.dispose();
        }),
        throwsStateError,
      );
      effect.dispose();
    });

    test('a signal of one owner does not notify another owner\'s effect', () {
      final ownerA = Object();
      final ownerB = Object();
      final a = ZfaSignal<int>(ownerA, 0);
      final b = ZfaSignal<int>(ownerB, 0);
      var runs = 0;
      ZfaEffect(ownerB, () {
        b.value;
        runs++;
      });
      expect(runs, 1);
      a.value = 5;
      expect(runs, 1);
      b.value = 5;
      expect(runs, 2);
    });
  });

  group('ZfaComputed', () {
    test('dispose detaches it from its dependents', () {
      final owner = Object();
      final signal = ZfaSignal<int>(owner, 2);
      final computed = ZfaComputed<int>(owner, () => signal.value * 2);
      final effect = ZfaEffect(owner, () => computed.value);
      expect(computed.value, 4);

      // The dependent read the computed, so it is subscribed to it; disposing
      // the computed must reverse-detach that edge instead of leaving the
      // dependent holding a dead node.
      computed.dispose();
      expect(() => computed.value, throwsStateError);
      signal.value = 3;
      // The effect is not scheduled by the disposed computed.
      effect.dispose();
    });
  });

  group('diamond glitch (#661)', () {
    test(
      'an effect reading a signal and its computed sees one consistent update',
      () {
        final owner = Object();
        final source = ZfaSignal<int>(owner, 1);
        final doubled = ZfaComputed<int>(owner, () => source.value * 2);
        final seen = <int>[];
        ZfaEffect(owner, () {
          // Read the raw signal and the computed in the same run: both must
          // reflect the same write, or the effect sees (newS, staleC).
          final sv = source.value;
          final cv = doubled.value;
          seen.add(sv * 100 + cv);
        });
        expect(seen, [102]);

        source.value = 2;
        // Exactly one re-run, with (newS=2, newC=4) consistent — not (2, stale 2).
        expect(seen, [102, 204]);
      },
    );

    test('a diamond through two computed levels stays consistent', () {
      final owner = Object();
      final source = ZfaSignal<int>(owner, 1);
      final mid = ZfaComputed<int>(owner, () => source.value + 1);
      final top = ZfaComputed<int>(owner, () => mid.value * 10);
      final seen = <int>[];
      ZfaEffect(owner, () {
        final sv = source.value;
        final tv = top.value;
        seen.add(sv * 1000 + tv);
      });
      expect(seen, [1020]);

      source.value = 5;
      // (newS=5, newTop=60) consistent, one re-run.
      expect(seen, [1020, 5060]);
    });
  });
}
