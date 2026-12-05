/// Kernel clock seam used by deterministic execution and durable cleanup.
abstract interface class ZfaClock {
  /// The current instant.
  DateTime get now;

  /// The current instant in epoch milliseconds — the unit every durable lease
  /// (`leaseExpiresAtMillis`) and retention cutoff is expressed in.
  int get nowMillis;
}

/// Wall-clock implementation for normal application contexts.
final class ZfaSystemClock implements ZfaClock {
  const ZfaSystemClock();

  @override
  DateTime get now => DateTime.now();

  @override
  int get nowMillis => DateTime.now().millisecondsSinceEpoch;
}
