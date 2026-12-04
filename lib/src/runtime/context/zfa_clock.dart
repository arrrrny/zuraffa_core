/// Kernel clock seam used by deterministic execution and durable cleanup.
abstract interface class ZfaClock {
  DateTime get now;
}

/// Wall-clock implementation for normal application contexts.
final class ZfaSystemClock implements ZfaClock {
  const ZfaSystemClock();

  @override
  DateTime get now => DateTime.now();
}
