import 'package:meta/meta.dart';

/// The zero wait of a policy that schedules no backoff.
Duration _noBackoff(int attempt) => Duration.zero;

/// How often a durable task is retried, and how long it waits between
/// attempts (issue #240).
///
/// The policy is declared by the task (`ZfaTask.retryPolicy`, read from the
/// `@ZfaDurableTask` decorator by codegen) and defaulted by the runner
/// registration (`ZfaTaskRunner.retryPolicy`), so a task with no opinion runs
/// under the runner's schedule instead of an implicit one.
///
/// It carries no clock: [delayFor] answers the wait, and the runner adds it to
/// the instant its `ZfaClock` reports. That is what lets a `ZfaVirtualClock`
/// drive a retry with no real sleep.
@immutable
final class ZfaTaskRetryPolicy {
  /// The most attempts a task may make, counting the first run: a retry is
  /// scheduled only while the attempt that just failed is below this bound.
  final int maxAttempts;

  /// The wait before attempt number [backoff]'s argument, as a pure function:
  /// the same attempt always answers the same duration.
  final Duration Function(int attempt) backoff;

  /// The ceiling on [backoff]'s answer, or `null` for no ceiling.
  final Duration? maxDelay;

  /// How much of the delay may be jittered, as a fraction in `0..1`: `0`
  /// leaves the schedule exact, `0.5` spreads it within ±50%.
  ///
  /// The spread is derived from the task id and the attempt number, never
  /// from `Random()`, so two runs of the same task retry at the same instant
  /// (ZFA009, ZFA018) and a proof can pin it.
  final double jitter;

  const ZfaTaskRetryPolicy({
    required this.maxAttempts,
    required this.backoff,
    this.maxDelay,
    this.jitter = 0,
  }) : assert(jitter >= 0 && jitter <= 1, 'jitter is a fraction in 0..1');

  /// One attempt and no retry: the policy a task that declares none runs
  /// under.
  const ZfaTaskRetryPolicy.noRetry()
    : maxAttempts = 1,
      backoff = _noBackoff,
      maxDelay = null,
      jitter = 0;

  /// Linear backoff: attempt `n` waits `n * retryBackoff`, capped at
  /// [maxRetryDelay] when one is given.
  ///
  /// The shape mirrors `ZfaSyncDrainPolicy.retryDelay` (the outbox's durable
  /// retry schedule), expressed here without importing the durable domain: a
  /// runtime policy cannot depend on a durable one.
  factory ZfaTaskRetryPolicy.linear({
    int maxAttempts = 3,
    Duration retryBackoff = const Duration(seconds: 1),
    Duration? maxRetryDelay,
    double jitter = 0,
  }) => ZfaTaskRetryPolicy(
    maxAttempts: maxAttempts,
    backoff: (attempt) =>
        Duration(microseconds: retryBackoff.inMicroseconds * attempt),
    maxDelay: maxRetryDelay,
    jitter: jitter,
  );

  /// The wait before attempt [attempt] of the task identified by [taskId].
  ///
  /// A non-positive [attempt] waits nothing (a caller cannot rewind the
  /// schedule with a mis-signed attempt). The backoff is capped at [maxDelay],
  /// then spread by [jitter] around the capped value, deterministically per
  /// `(taskId, attempt)`.
  Duration delayFor({required int attempt, required String taskId}) {
    if (attempt < 1) return Duration.zero;
    final scheduled = backoff(attempt);
    final cap = maxDelay;
    final capped = cap != null && scheduled > cap ? cap : scheduled;
    if (jitter <= 0 || capped == Duration.zero) return capped;
    final fraction = _jitterSeed(taskId, attempt) / _maxSeed;
    final micros = capped.inMicroseconds * (1 + jitter * (fraction * 2 - 1));
    return Duration(microseconds: micros.round());
  }

  /// The 32-bit mask, also the largest seed [_jitterSeed] can answer.
  static const int _maxSeed = 0xffffffff;

  /// A stable 32-bit seed of `(taskId, attempt)`: FNV-1a over the id's code
  /// units, then the attempt folded in the same way.
  ///
  /// Pure integer arithmetic that stays inside 32 bits, so it is identical
  /// across platforms, processes and runs — the determinism the jitter needs.
  static int _jitterSeed(String taskId, int attempt) {
    var hash = 0x811c9dc5;
    for (final unit in taskId.codeUnits) {
      hash = _fnvStep(hash ^ unit);
    }
    return _fnvStep(hash ^ attempt);
  }

  /// One FNV-1a round: `hash * 0x01000193`, masked to 32 bits.
  ///
  /// The prime is written as a sum of shifts because dart2js has only 53-bit
  /// exact integers: a 32-bit hash times the 24-bit prime reaches ~2^56 and is
  /// rounded before the mask, while every shift term is a 32-bit operation on
  /// both platforms.
  static int _fnvStep(int hash) =>
      (hash +
          (hash << 1) +
          (hash << 4) +
          (hash << 7) +
          (hash << 8) +
          (hash << 24)) &
      _maxSeed;
}
