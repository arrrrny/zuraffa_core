import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

void main() {
  group('ZfaComputed', () {
    test('computes lazily and caches the value', () {
      final owner = Object();
      final source = ZfaSignal<int>(owner, 1);
      var computes = 0;
      final doubled = ZfaComputed<int>(owner, () {
        computes += 1;
        return source.value * 2;
      });
      // Lazy: not computed until read.
      expect(computes, 0);
      expect(doubled.value, 2);
      expect(doubled.value, 2);
      expect(computes, 1, reason: 'cached until a dependency changes');
    });

    test('recomputes when a dependency signal changes', () {
      final owner = Object();
      final source = ZfaSignal<int>(owner, 1);
      final doubled = ZfaComputed<int>(owner, () => source.value * 2);
      expect(doubled.value, 2);
      source.value = 5;
      expect(doubled.value, 10);
    });

    test('chains through another computed', () {
      final owner = Object();
      final source = ZfaSignal<int>(owner, 1);
      final plusOne = ZfaComputed<int>(owner, () => source.value + 1);
      final timesTen = ZfaComputed<int>(owner, () => plusOne.value * 10);
      expect(timesTen.value, 20);
      source.value = 4;
      expect(timesTen.value, 50);
    });

    test('re-subscribes to the signals it reads on each recompute', () {
      final owner = Object();
      final toggle = ZfaSignal<bool>(owner, true);
      final a = ZfaSignal<int>(owner, 10);
      final b = ZfaSignal<int>(owner, 100);
      var computes = 0;
      final picked = ZfaComputed<int>(owner, () {
        computes += 1;
        return toggle.value ? a.value : b.value;
      });
      expect(picked.value, 10);
      expect(computes, 1);
      // Changing b while it is NOT a dependency must not recompute. The count
      // is the assertion, not the value: a stale subscription recomputes and
      // still answers the right number, because the branch it takes did not
      // change — the bookkeeping is the only observable.
      b.value = 101;
      expect(picked.value, 10);
      expect(computes, 1, reason: 'b was never read, so b cannot schedule');
      // Flip the toggle: now b is the dependency.
      toggle.value = false;
      expect(picked.value, 101);
      expect(computes, 2);
      // Changing a while it is NOT a dependency must not recompute.
      a.value = 11;
      expect(picked.value, 101);
      expect(
        computes,
        2,
        reason: 'the recompute dropped its subscription to a',
      );
      toggle.value = true;
      expect(picked.value, 11);
      expect(computes, 3);
    });

    test('isOwnerAlive is true while the owner is reachable', () {
      final owner = Object();
      final c = ZfaComputed<int>(owner, () => 1);
      expect(c.isOwnerAlive, isTrue);
    });

    test('a computed read inside an effect feeds the effect', () {
      final owner = Object();
      final source = ZfaSignal<int>(owner, 2);
      final triple = ZfaComputed<int>(owner, () => source.value * 3);
      var runs = 0;
      var last = 0;
      ZfaEffect(owner, () {
        runs += 1;
        last = triple.value;
      });
      expect(runs, 1);
      expect(last, 6);
      source.value = 4;
      expect(runs, 2);
      expect(last, 12);
    });
  });

  test('dispose drops dependencies and reading it afterwards throws', () {
    final owner = Object();
    final source = ZfaSignal<int>(owner, 1);
    var computes = 0;
    final doubled = ZfaComputed<int>(owner, () {
      computes += 1;
      return source.value * 2;
    });
    expect(doubled.value, 2);

    doubled.dispose();
    doubled.dispose(); // idempotent
    expect(() => doubled.value, throwsStateError);

    source.value = 2;
    expect(computes, 1, reason: 'a disposed computed is never recomputed');
  });

  group('cycle detection (#661)', () {
    test('a cyclic ZfaComputed throws StateError instead of recursing', () {
      final owner = Object();
      late final ZfaComputed<int> a;
      late final ZfaComputed<int> b;
      a = ZfaComputed<int>(owner, () => b.value + 1);
      b = ZfaComputed<int>(owner, () => a.value + 1);
      // Before the guard this recursed to StackOverflowError; it must throw
      // the dedicated StateError('Cyclic ZfaComputed evaluation').
      expect(() => a.value, throwsStateError);
      expect(() => b.value, throwsStateError);
    });

    test('a longer cycle through three computeds throws StateError', () {
      final owner = Object();
      late final ZfaComputed<int> x;
      late final ZfaComputed<int> y;
      late final ZfaComputed<int> z;
      x = ZfaComputed<int>(owner, () => y.value + 1);
      y = ZfaComputed<int>(owner, () => z.value + 1);
      z = ZfaComputed<int>(owner, () => x.value + 1);
      expect(() => x.value, throwsStateError);
    });
  });
}
