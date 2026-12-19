import 'dart:async';

/// Kernel clock seam used by deterministic execution and durable cleanup.
abstract interface class ZfaClock {
  /// The current instant.
  DateTime get now;

  /// The current instant in epoch milliseconds — the unit every durable lease
  /// (`leaseExpiresAtMillis`) and retention cutoff is expressed in.
  int get nowMillis;

  /// Waits out [by] on this clock.
  ///
  /// A retry layer waits through this seam, never through a bare timer: the
  /// wall clock pauses for the duration, while a [ZfaVirtualClock] advances
  /// simulated time and returns at once, so a proof of a backoff runs in
  /// microseconds and replays exactly (zuraffa_core#241).
  Future<void> sleep(Duration by);

  /// Schedules [callback] to run once [by] has elapsed on this clock.
  ///
  /// Unlike [sleep] this is a *cancellable* wait: the returned [Timer] can be
  /// cancelled by its owner, leaving nothing pending when the wait is no
  /// longer wanted (a queued call served early, the losing side of a race).
  /// A [ZfaVirtualClock] fires it when simulated time reaches the due instant,
  /// so a deadline raced against a queue is decided by the same time source
  /// that reads the verdict.
  Timer createTimer(Duration by, void Function() callback);
}

/// Wall-clock implementation for normal application contexts.
final class ZfaSystemClock implements ZfaClock {
  const ZfaSystemClock();

  @override
  DateTime get now => DateTime.now();

  @override
  int get nowMillis => DateTime.now().millisecondsSinceEpoch;

  @override
  Future<void> sleep(Duration by) => Future<void>.delayed(by);

  @override
  Timer createTimer(Duration by, void Function() callback) =>
      Timer(by, callback);
}
