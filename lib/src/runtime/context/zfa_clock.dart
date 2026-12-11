/// Kernel clock seam used by deterministic execution and durable cleanup.
abstract interface class ZfaClock {
  /// The current instant.
  DateTime get now;

  /// The current instant in epoch milliseconds — the unit every durable lease
  /// (`leaseExpiresAtMillis`) and retention cutoff is expressed in.
  int get nowMillis;

  /// Waits out [by] on this clock.
  ///
  /// A real clock pauses for the duration; a virtual clock advances simulated
  /// time instead, so a retry schedule driven by this seam runs with no real
  /// sleep (zuraffa_core#241).
  Future<void> sleep(Duration by);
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
}
