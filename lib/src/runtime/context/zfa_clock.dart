/// Kernel clock seam used by deterministic execution and durable cleanup.
abstract interface class ZfaClock {
  /// The current instant.
  DateTime get now;

  /// The current instant in epoch milliseconds — the unit every durable lease
  /// (`leaseExpiresAtMillis`) and retention cutoff is expressed in.
  int get nowMillis;

  /// Waits for [duration] of this clock's time.
  ///
  /// A retry layer waits through this seam, never through a bare timer: the
  /// wall clock really waits, while a [ZfaVirtualClock] advances simulated
  /// time and returns at once, so a proof of a backoff runs in microseconds
  /// and replays exactly.
  Future<void> sleep(Duration duration);
}

/// Wall-clock implementation for normal application contexts.
final class ZfaSystemClock implements ZfaClock {
  const ZfaSystemClock();

  @override
  DateTime get now => DateTime.now();

  @override
  int get nowMillis => DateTime.now().millisecondsSinceEpoch;

  @override
  Future<void> sleep(Duration duration) => Future<void>.delayed(duration);
}
