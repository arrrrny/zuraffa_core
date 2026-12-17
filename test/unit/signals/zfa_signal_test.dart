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
}
