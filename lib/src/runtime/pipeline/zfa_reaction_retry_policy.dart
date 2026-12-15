import 'package:meta/meta.dart';

/// The zero wait of a policy that schedules no backoff.
Duration _noBackoff(int attempt) => Duration.zero;

/// How often a failing reaction hop is retried, and how long it waits between
/// attempts (zuraffa_core#241).
///
/// It is applied only to a retryable [AppFailure] ([AppFailure.isRetryable]),
/// and the wait is spent on [ZfaContext.clock] so a [ZfaVirtualClock] drives
/// the schedule with no real sleep. It carries no clock: [delayFor] answers the
/// wait, and the bus advances the context's clock by it.
@immutable
final class ZfaReactionRetryPolicy {
  const ZfaReactionRetryPolicy({
    required this.maxAttempts,
    this.backoff = _noBackoff,
  });

  /// The most dispatches a hop may make, counting the first.
  ///
  /// Must be at least `1`; [ZfaReactionBus.onSuccess] rejects a policy below
  /// that, the way it rejects a `maxDepth` below one.
  final int maxAttempts;

  /// The wait before the next attempt, as a pure function of the 1-based
  /// attempt that just failed.
  final Duration Function(int attempt) backoff;

  /// The wait after failed attempt [attempt]; nothing before the first one.
  Duration delayFor(int attempt) =>
      attempt < 1 ? Duration.zero : backoff(attempt);
}
