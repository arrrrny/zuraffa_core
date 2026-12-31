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

  /// The waits scheduled through [createTimer] that have not fired, held in a
  /// binary min-heap keyed by (due, sequence). A cancelled entry stays in the
  /// heap (lazy deletion) and is skipped when it reaches the top, so cancelling
  /// is O(1) instead of a linear removal.
  final List<_VirtualTimer> _heap = <_VirtualTimer>[];

  /// Monotonic creation counter — the sequence half of the heap key, which
  /// breaks (due) ties in creation order.
  int _sequence = 0;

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
    final timer = _VirtualTimer(_now.add(by), callback, _sequence++);
    if (by <= Duration.zero) {
      scheduleMicrotask(timer._fire);
    } else {
      _heapPush(timer);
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
  /// rewind a proof. A timer callback that throws is reported to the current
  /// zone and does not strand the timers behind it or leave virtual time
  /// short of the target — [now] still ends at the requested instant.
  DateTime advance(Duration by) {
    if (by <= Duration.zero) return _now; // virtual time never runs backward
    final target = _now.add(by);
    while (_heap.isNotEmpty) {
      final next = _heap.first;
      if (next._due.isAfter(target)) break;
      _heapPopMin();
      if (!next._active) continue;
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
    // Finalize at the requested instant, past any throw, without rewinding a
    // nested advance a callback may have made past it.
    if (_now.isBefore(target)) _now = target;
    return _now;
  }

  /// Inserts [timer] at the heap's end and sifts it up to its (due, sequence)
  /// position — O(log n).
  void _heapPush(_VirtualTimer timer) {
    _heap.add(timer);
    _siftUp(_heap.length - 1);
  }

  /// Removes and returns the heap minimum — O(log n).
  _VirtualTimer _heapPopMin() {
    final root = _heap.first;
    final last = _heap.removeLast();
    if (_heap.isNotEmpty) {
      _heap[0] = last;
      _siftDown(0);
    }
    return root;
  }

  /// Sifts the entry at [index] up while it is smaller than its parent.
  void _siftUp(int index) {
    final timer = _heap[index];
    while (index > 0) {
      final parentIndex = (index - 1) >> 1;
      if (!_heapBefore(timer, _heap[parentIndex])) break;
      _heap[index] = _heap[parentIndex];
      index = parentIndex;
    }
    _heap[index] = timer;
  }

  /// Sifts the entry at [index] down while it is larger than a child.
  void _siftDown(int index) {
    final timer = _heap[index];
    final size = _heap.length;
    while (true) {
      final left = 2 * index + 1;
      if (left >= size) break;
      final right = left + 1;
      var child = left;
      if (right < size && _heapBefore(_heap[right], _heap[left])) child = right;
      if (!_heapBefore(_heap[child], timer)) break;
      _heap[index] = _heap[child];
      index = child;
    }
    _heap[index] = timer;
  }

  /// Whether [a] must pop before [b]: an earlier due instant wins, and equal
  /// dues fall back to the earlier creation sequence — the stable (due,
  /// sequence) order the linear scan produced for ties.
  static bool _heapBefore(_VirtualTimer a, _VirtualTimer b) =>
      a._due.isBefore(b._due) ||
      (a._due == b._due && a._sequence < b._sequence);
}

/// A wait scheduled on a [ZfaVirtualClock].
///
/// It is a [Timer] so its owner cancels it exactly like a real one; the only
/// difference is who fires it: [ZfaVirtualClock.advance] does, never the
/// event loop.
final class _VirtualTimer implements Timer {
  _VirtualTimer(this._due, this._callback, this._sequence);

  final DateTime _due;
  final void Function() _callback;

  /// Creation order — the tiebreaker in the clock's heap key.
  final int _sequence;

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
    // Lazy deletion: the entry stays in the heap and is skipped when it
    // reaches the top, so cancelling never shifts the heap.
  }

  void _fire() {
    if (!_active) return;
    _active = false;
    _tick++;
    _callback();
  }
}
