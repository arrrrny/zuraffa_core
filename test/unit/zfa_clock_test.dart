import 'package:test/test.dart';
import 'package:zuraffa_core/runtime.dart';
import 'package:zuraffa_core/testing.dart';

void main() {
  group('ZfaSystemClock', () {
    test('sleep waits out the duration', () async {
      final stopwatch = Stopwatch()..start();

      await const ZfaSystemClock().sleep(const Duration(milliseconds: 25));

      // A real sleep is timing-based by nature; the margin is wide enough that
      // a fast host cannot pass it without actually waiting.
      expect(stopwatch.elapsedMilliseconds, greaterThanOrEqualTo(15));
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
