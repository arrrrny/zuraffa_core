/// Deterministic virtual time for the proof layer (ZFC-016).
library;

import 'dart:async';

import 'zfa_clock.dart';

/// A deterministic virtual clock for time-dependent kernel behaviour (ZFC-016).
///
/// The kernel must be proven without ever reading the wall clock: a proof that
/// depends on [DateTime.now] cannot replay, and one that sleeps burns real
/// time. A [ZfaVirtualClock] is the single time source a proof binds instead:
/// its epoch is derived from a seed (or pinned explicitly), [advance] moves
/// simulated time forward, and neither `DateTime.now` nor any timer is ever
/// consulted.
///
/// The clock is deliberately **not** `@immutable`: like a [Stopwatch] it is a
/// mutable coordination primitive, and the value it coordinates is the current
/// instant, observed through [now].
final class ZfaVirtualClock implements ZfaClock {
  /// A clock whose epoch is derived deterministically from [seed].
  ///
  /// The derivation is pure integer arithmetic — 2026-01-01T00:00:00Z plus one
  /// second per seed unit — so it is stable across platforms, processes and
  /// runs. A negative seed is folded into the same band with a 31-bit mask, so
  /// `-1` and `0x7fffffff` share an epoch.
  ZfaVirtualClock(int seed) : this.atEpoch(_epochOf(seed));

  /// A clock pinned to [epoch]; simulated time starts exactly there.
  ZfaVirtualClock.atEpoch(DateTime epoch)
    : epoch = epoch.toUtc(),
      _now = epoch.toUtc();

  static const int _baseMs = 1767225600000; // 2026-01-01T00:00:00Z

  static DateTime _epochOf(int seed) => DateTime.fromMillisecondsSinceEpoch(
    _baseMs + (seed & 0x7fffffff) * 1000,
    isUtc: true,
  );

  /// The instant simulated time starts at.
  final DateTime epoch;

  DateTime _now;

  /// The waits scheduled through [createTimer] that have not fired or been
  /// cancelled, oldest first.
  final List<_VirtualTimer> _timers = <_VirtualTimer>[];

  /// The current simulated instant. Never reads the wall clock.
  @override
  DateTime get now => _now;

  @override
  int get nowMillis => _now.millisecondsSinceEpoch;

  /// Advances simulated time by [by] instead of pausing: a retry schedule
  /// driven by this clock costs no real wall time (zuraffa_core#241).
  ///
  /// This is what makes a retry backoff provable: the same wait a wall clock
  /// would pay in real seconds is exact virtual time here, with no timer.
  @override
  Future<void> sleep(Duration by) async {
    advance(by);
  }

  /// Schedules [callback] at the instant [by] from now, fired by [advance].
  ///
  /// A non-positive [by] is due at once and runs on the next microtask, like a
  /// zero-duration [Timer]; a positive one waits until simulated time reaches
  /// its due instant. Because nothing advances this clock on its own, a timer
  /// only fires when the proof moves time forward.
  @override
  Timer createTimer(Duration by, void Function() callback) {
    final timer = _VirtualTimer(this, _now.add(by), callback);
    if (by <= Duration.zero) {
      scheduleMicrotask(timer._fire);
    } else {
      _timers.add(timer);
    }
    return timer;
  }

  /// Simulated time elapsed since the [epoch].
  Duration get elapsed => _now.difference(epoch);

  /// Moves simulated time forward by [by] and returns the new instant.
  ///
  /// Every timer whose due instant has been reached fires, in due order,
  /// before this returns. A non-positive [by] is clamped to zero movement:
  /// virtual time never runs backward, so a mis-signed advance can never
  /// rewind a proof.
  /// Moves simulated time forward by [by] and returns the new instant.
  ///
  /// Every timer whose due instant has been reached fires, in due order,
  /// before this returns. A non-positive [by] is clamped to zero movement:
  /// virtual time never runs backward, so a mis-signed advance can never
  /// rewind a proof. A timer callback that throws is reported to the current
  /// zone and does not strand the timers behind it or leave virtual time
  /// short of the target — [now] still ends at the requested instant.
  DateTime advance(Duration by) {
    if (by <= Duration.zero) return _now; // virtual time never runs backward
    final target = _now.add(by);
    while (true) {
      _VirtualTimer? next;
      for (final timer in _timers) {
        if (timer._due.isAfter(target)) continue;
        if (next == null || timer._due.isBefore(next._due)) next = timer;
      }
      if (next == null) break;
      // Step to the timer's due instant before firing, so a callback observes
      // the correct instant and a throw cannot leave `_now` ahead of the work
      // or strand the timers behind it.
      _now = next._due;
      try {
        next._fire();
      } on Object catch (error, stackTrace) {
        Zone.current.handleUncaughtError(error, stackTrace);
      }
    }
    _now = target; // finalize at the requested instant, past any throw
    return _now;
  }
}

/// A wait scheduled on a [ZfaVirtualClock].
///
/// It is a [Timer] so its owner cancels it exactly like a real one; the only
/// difference is who fires it: [ZfaVirtualClock.advance] does, never the
/// event loop.
final class _VirtualTimer implements Timer {
  _VirtualTimer(this._clock, this._due, this._callback);

  final ZfaVirtualClock _clock;
  final DateTime _due;
  final void Function() _callback;

  bool _active = true;
  int _tick = 0;

  @override
  bool get isActive => _active;

  @override
  int get tick => _tick;

  @override
  void cancel() {
    if (!_active) return;
    _active = false;
    _clock._timers.remove(this);
  }

  void _fire() {
    if (!_active) return;
    _active = false;
    _clock._timers.remove(this);
    _tick++;
    _callback();
  }
}
