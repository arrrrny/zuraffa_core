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
}
