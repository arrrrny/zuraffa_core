import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

void main() {
  group('zfaBatch', () {
    test('coalesces multiple writes into a single effect run', () {
      final owner = Object();
      final a = ZfaSignal<int>(owner, 0);
      final b = ZfaSignal<int>(owner, 0);
      var runs = 0;
      var sum = 0;
      ZfaEffect(owner, () {
        sum = a.value + b.value;
        runs++;
      });
      expect(runs, 1);
      zfaBatch(() {
        a.value = 1;
        b.value = 2;
      });
      expect(runs, 2, reason: 'one re-run for the whole batch');
      expect(sum, 3);
    });

    test('a single write outside a batch runs the effect immediately', () {
      final owner = Object();
      final a = ZfaSignal<int>(owner, 0);
      var runs = 0;
      ZfaEffect(owner, () {
        a.value;
        runs++;
      });
      a.value = 1;
      expect(runs, 2);
    });

    test('nested batches flush only at the outermost close', () {
      final owner = Object();
      final a = ZfaSignal<int>(owner, 0);
      var runs = 0;
      ZfaEffect(owner, () {
        a.value;
        runs++;
      });
      expect(runs, 1);
      zfaBatch(() {
        a.value = 1;
        zfaBatch(() {
          a.value = 2;
        });
        expect(runs, 1, reason: 'inner close must not flush');
      });
      expect(runs, 2);
    });

    test(
      'a computed read after a batch sees the final value and recomputes once',
      () {
        final owner = Object();
        final a = ZfaSignal<int>(owner, 0);
        var computes = 0;
        final c = ZfaComputed<int>(owner, () {
          computes += 1;
          return a.value;
        });
        zfaBatch(() {
          a.value = 1;
          a.value = 2;
          a.value = 3;
        });
        expect(c.value, 3);
        expect(computes, 1);
      },
    );

    test('an empty batch is a no-op', () {
      final owner = Object();
      final a = ZfaSignal<int>(owner, 0);
      var runs = 0;
      ZfaEffect(owner, () {
        a.value;
        runs++;
      });
      zfaBatch(() {});
      expect(runs, 1);
    });

    test('an effect that writes another signal cascades within one flush', () {
      final owner = Object();
      final source = ZfaSignal<int>(owner, 0);
      final mirror = ZfaSignal<int>(owner, -1);
      ZfaEffect(owner, () => mirror.value = source.value);
      var observed = -1;
      ZfaEffect(owner, () => observed = mirror.value);
      expect(observed, 0);
      source.value = 42;
      expect(observed, 42);
    });

    test('a deep cascade drains iteratively without overflowing the stack', () {
      // A chain long enough that the old recursive drain (one _drain frame per
      // node) would overflow the Dart stack; the iterative drain must finish it
      // in a single loop. Each effect writes the next signal, so one write at
      // the head cascades through the whole chain.
      const depth = 50000;
      final owner = Object();
      final signals = List<ZfaSignal<int>>.generate(
        depth + 1,
        (i) => ZfaSignal<int>(owner, 0),
      );
      for (var i = 0; i < depth; i++) {
        final current = signals[i];
        final next = signals[i + 1];
        ZfaEffect(owner, () => next.value = current.value);
      }
      signals[0].value = 1;
      expect(signals[depth].value, 1);
    });
  });
}
