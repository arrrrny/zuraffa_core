import 'dart:async';

import 'package:test/test.dart';
import 'package:zuraffa_core/testing.dart';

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

    test('a timer fires when advance reaches its due instant, once', () {
      final clock = ZfaVirtualClock.atEpoch(DateTime.utc(2026));
      var fired = 0;
      final timer = clock.createTimer(
        const Duration(seconds: 5),
        () => fired++,
      );
      expect(timer.tick, 0);

      clock.advance(const Duration(seconds: 4));
      expect(fired, 0, reason: 'not due yet');

      clock.advance(const Duration(seconds: 1));
      expect(fired, 1, reason: 'due exactly at now fires');
      expect(timer.tick, 1);

      clock.advance(const Duration(seconds: 5));
      expect(fired, 1, reason: 'a timer fires once');
      expect(timer.isActive, isFalse);
    });

    test('due timers fire earliest first, whatever their creation order', () {
      final clock = ZfaVirtualClock.atEpoch(DateTime.utc(2026));
      final order = <String>[];
      clock.createTimer(const Duration(seconds: 10), () => order.add('late'));
      clock.createTimer(const Duration(seconds: 5), () => order.add('early'));

      clock.advance(const Duration(seconds: 10));

      expect(order, <String>['early', 'late']);
    });

    test('a cancelled timer never fires', () {
      final clock = ZfaVirtualClock.atEpoch(DateTime.utc(2026));
      var fired = false;
      final timer = clock.createTimer(
        const Duration(seconds: 1),
        () => fired = true,
      );
      expect(timer.isActive, isTrue);

      timer.cancel();
      expect(timer.isActive, isFalse);
      timer.cancel();

      clock.advance(const Duration(seconds: 2));
      expect(fired, isFalse);
    });

    test('a non-positive timer runs on a microtask, not on advance', () async {
      final clock = ZfaVirtualClock.atEpoch(DateTime.utc(2026));
      var zero = false;
      var negative = false;
      final zeroTimer = clock.createTimer(Duration.zero, () => zero = true);
      clock.createTimer(const Duration(seconds: -1), () => negative = true);
      expect(zero, isFalse);

      await Future<void>.delayed(Duration.zero);
      expect(zero, isTrue);
      expect(negative, isTrue);
      expect(zeroTimer.tick, 1);
      expect(
        clock.elapsed,
        Duration.zero,
        reason: 'an immediate timer never moves virtual time',
      );
    });

    test(
      'cancelling an immediate timer before its microtask stops it',
      () async {
        final clock = ZfaVirtualClock.atEpoch(DateTime.utc(2026));
        var fired = false;
        final timer = clock.createTimer(Duration.zero, () => fired = true);

        timer.cancel();
        await Future<void>.delayed(Duration.zero);
        expect(fired, isFalse);
      },
    );

    test(
      'a throwing timer callback does not strand later timers or the clock',
      () {
        final clock = ZfaVirtualClock.atEpoch(DateTime.utc(2026));
        final order = <String>[];
        final errors = <Object>[];
        runZonedGuarded(() {
          clock.createTimer(
            const Duration(seconds: 1),
            () => order.add('first'),
          );
          clock.createTimer(
            const Duration(seconds: 2),
            () => throw StateError('boom'),
          );
          clock.createTimer(
            const Duration(seconds: 3),
            () => order.add('third'),
          );
          clock.advance(const Duration(seconds: 3));
        }, (error, _) => errors.add(error));

        expect(order, <String>[
          'first',
          'third',
        ], reason: 'the timer after the throw still fires');
        expect(errors.single, isA<StateError>());
        expect(
          clock.now,
          DateTime.utc(2026, 1, 1, 0, 0, 3),
          reason: 'the clock finalizes to the target, not the throwing timer',
        );
        expect(clock.elapsed, const Duration(seconds: 3));
      },
    );

    test('a throwing first timer still fires the timers behind it', () {
      final clock = ZfaVirtualClock.atEpoch(DateTime.utc(2026));
      final order = <String>[];
      final errors = <Object>[];
      runZonedGuarded(() {
        clock.createTimer(
          const Duration(seconds: 1),
          () => throw StateError('boom'),
        );
        clock.createTimer(
          const Duration(seconds: 2),
          () => order.add('behind'),
        );
        clock.advance(const Duration(seconds: 2));
      }, (error, _) => errors.add(error));

      expect(order, <String>['behind']);
      expect(errors.single, isA<StateError>());
      expect(clock.now, DateTime.utc(2026, 1, 1, 0, 0, 2));
    });
  });
}
