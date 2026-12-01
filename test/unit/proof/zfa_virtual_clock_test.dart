import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

void main() {
  group('ZfaVirtualClock', () {
    test('a seed derives a stable epoch and never reads the wall clock', () {
      final a = ZfaVirtualClock(7);
      final b = ZfaVirtualClock(7);
      expect(a.epoch, b.epoch);
      expect(a.now, a.epoch);
      expect(a.now, isA<DateTime>());
      expect(a.now.isUtc, isTrue);
    });

    test('the seed epoch is 2026-01-01Z plus one second per seed unit', () {
      final clock = ZfaVirtualClock(3);
      expect(clock.epoch, DateTime.utc(2026, 1, 1, 0, 0, 3));
      expect(ZfaVirtualClock(0).epoch, DateTime.utc(2026, 1, 1));
    });

    test('a negative seed is normalized into the same deterministic band', () {
      expect(ZfaVirtualClock(-1).epoch, ZfaVirtualClock(0x7fffffff).epoch);
    });

    test('atEpoch pins the epoch explicitly', () {
      final epoch = DateTime.utc(2030, 5, 4, 3, 2, 1);
      final clock = ZfaVirtualClock.atEpoch(epoch);
      expect(clock.epoch, epoch);
      expect(clock.now, epoch);
      expect(clock.elapsed, Duration.zero);
    });

    test('advance moves time forward and reports the new instant', () {
      final clock = ZfaVirtualClock.atEpoch(DateTime.utc(2026));
      final moved = clock.advance(const Duration(seconds: 5));
      expect(moved, DateTime.utc(2026, 1, 1, 0, 0, 5));
      expect(clock.now, moved);
      expect(clock.elapsed, const Duration(seconds: 5));
    });

    test('advance clamps a non-positive duration to zero movement', () {
      final clock = ZfaVirtualClock.atEpoch(DateTime.utc(2026));
      expect(clock.advance(Duration.zero), DateTime.utc(2026));
      expect(
        clock.advance(const Duration(seconds: -9)),
        DateTime.utc(2026),
        reason: 'virtual time never runs backward',
      );
      expect(clock.elapsed, Duration.zero);
    });

    test('elapsed is measured from the epoch, not the last advance', () {
      final clock = ZfaVirtualClock.atEpoch(DateTime.utc(2026));
      clock.advance(const Duration(milliseconds: 1500));
      clock.advance(const Duration(milliseconds: 500));
      expect(clock.elapsed, const Duration(seconds: 2));
    });

    test('a zero-millisecond epoch derivation is exact (sub-second seeds)', () {
      final clock = ZfaVirtualClock(1);
      expect(clock.epoch.millisecond, 0);
      expect(clock.epoch.second, 1);
    });
  });
}
