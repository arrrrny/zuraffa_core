import 'dart:async';

import 'package:test/test.dart';
import 'package:zuraffa_core/runtime.dart';

void main() {
  group('ZfaSystemClock', () {
    test('sleep waits out the duration', () async {
      final stopwatch = Stopwatch()..start();

      await const ZfaSystemClock().sleep(const Duration(milliseconds: 25));

      // A real sleep is timing-based by nature; the margin is wide enough that
      // a fast host cannot pass it without actually waiting.
      expect(stopwatch.elapsedMilliseconds, greaterThanOrEqualTo(15));
    });

    test('createTimer runs its callback once the duration elapsed', () async {
      final stopwatch = Stopwatch()..start();
      final fired = Completer<void>();

      const ZfaSystemClock().createTimer(
        const Duration(milliseconds: 25),
        fired.complete,
      );
      expect(fired.isCompleted, isFalse, reason: 'a timer never fires at once');

      await fired.future;
      expect(stopwatch.elapsedMilliseconds, greaterThanOrEqualTo(15));
    });

    test('createTimer can be cancelled before it fires', () async {
      var fired = false;

      final timer = const ZfaSystemClock().createTimer(
        const Duration(milliseconds: 10),
        () => fired = true,
      );
      timer.cancel();
      expect(timer.isActive, isFalse);

      await Future<void>.delayed(const Duration(milliseconds: 30));
      expect(fired, isFalse);
    });
  });

  group('ZfaVirtualClock', () {
    test('sleep advances simulated time instead of waiting', () async {
      final clock = ZfaVirtualClock(1);

      await clock.sleep(const Duration(seconds: 5));

      expect(clock.elapsed, const Duration(seconds: 5));
    });
  });
}
