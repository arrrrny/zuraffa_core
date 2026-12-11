import 'package:test/test.dart';
import 'package:zuraffa_core/runtime.dart';

void main() {
  group('ZfaSystemClock', () {
    test('sleep waits out the duration', () async {
      final stopwatch = Stopwatch()..start();

      await const ZfaSystemClock().sleep(const Duration(milliseconds: 10));

      expect(stopwatch.elapsedMilliseconds, greaterThanOrEqualTo(5));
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
