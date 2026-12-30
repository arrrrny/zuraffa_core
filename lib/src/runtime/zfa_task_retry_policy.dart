import 'dart:math' as math;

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
  }) : assert(maxAttempts >= 1, 'maxAttempts must be >= 1'),
       assert(jitter >= 0 && jitter <= 1, 'jitter is a fraction in 0..1');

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
  }) {
    _validatePolicy(maxAttempts, jitter);
    final baseMicros = retryBackoff.inMicroseconds;
    final capMicros = maxRetryDelay?.inMicroseconds ?? _maxSafeMicros;
    final cap = BigInt.from(capMicros);
    final base = BigInt.from(baseMicros);
    return ZfaTaskRetryPolicy(
      maxAttempts: maxAttempts,
      backoff: (attempt) {
        final micros = base * BigInt.from(attempt);
        if (micros > cap) return Duration(microseconds: capMicros);
        return Duration(microseconds: micros.toInt());
      },
      maxDelay: maxRetryDelay,
      jitter: jitter,
    );
  }

  /// Exponential backoff: attempt `n` waits `initialDelay * factor^(n-1)`,
  /// capped at [maxRetryDelay] when one is given and spread by [jitter] like
  /// [linear].
  ///
  /// [factor] must be finite and `>= 1.0` (a factor below 1 would shrink the
  /// wait) and [initialDelay] must not be negative. The product saturates at
  /// [maxRetryDelay] or `2^53-1` microseconds instead of overflowing, and a
  /// non-positive attempt or a zero [initialDelay] waits nothing, so a huge
  /// attempt still answers a finite, sane wait on VM and web.
  factory ZfaTaskRetryPolicy.exponential({
    int maxAttempts = 3,
    Duration initialDelay = const Duration(seconds: 1),
    double factor = 2.0,
    Duration? maxRetryDelay,
    double jitter = 0,
  }) {
    _validatePolicy(maxAttempts, jitter);
    if (initialDelay < Duration.zero) {
      throw ArgumentError.value(
        initialDelay,
        'initialDelay',
        'must not be negative',
      );
    }
    if (!factor.isFinite || factor < 1.0) {
      throw ArgumentError.value(
        factor,
        'factor',
        'must be finite and >= 1.0',
      );
    }
    final baseMicros = initialDelay.inMicroseconds;
    final capMicros = maxRetryDelay?.inMicroseconds ?? _maxSafeMicros;
    final cap = capMicros.toDouble();
    return ZfaTaskRetryPolicy(
      maxAttempts: maxAttempts,
      backoff: (attempt) {
        if (attempt <= 0) return Duration.zero;
        if (baseMicros == 0) return Duration.zero;
        final scaled = baseMicros * math.pow(factor, attempt - 1);
        if (scaled < cap) return Duration(microseconds: scaled.round());
        return Duration(microseconds: capMicros);
      },
      maxDelay: maxRetryDelay,
      jitter: jitter,
    );
  }

  /// Validates [maxAttempts] and [jitter] at runtime, throwing
  /// [ArgumentError] so the guard survives release/AOT builds where `assert`
  /// is stripped. Called by [linear] and [exponential]; the `const` constructor
  /// keeps its own asserts for debug builds.
  static void _validatePolicy(int maxAttempts, double jitter) {
    if (maxAttempts < 1) {
      throw ArgumentError.value(maxAttempts, 'maxAttempts', 'must be >= 1');
    }
    if (!jitter.isFinite || jitter < 0 || jitter > 1) {
      throw ArgumentError.value(jitter, 'jitter', 'must be a fraction in 0..1');
    }
  }

  /// The largest microsecond count dart2js represents exactly (`2^53 - 1`).
  ///
  /// A schedule past this saturates here instead of wrapping negative on the
  /// VM or rounding on the web: the backoff clamps to it, so a huge attempt
  /// still answers a finite, sane wait.
  static const int _maxSafeMicros = 9007199254740991;

  /// The wait before attempt [attempt] of the task identified by [taskId].
  ///
  /// A non-positive [attempt] waits nothing (a caller cannot rewind the
  /// schedule with a mis-signed attempt). The backoff is capped at [maxDelay],
  /// then spread by [jitter] around the capped value, deterministically per
  /// `(taskId, attempt)`.
  ///
  /// [retryAfter] is the wait the failed call's answer asked for (a
  /// `Retry-After` header, carried by `NetworkFailure.retryAfter`): the answer
  /// is never shorter than it, and it is capped at [maxDelay] like the
  /// backoff. Jitter spreads the backoff only, so it can never pull the wait
  /// below the server's hint.
  Duration delayFor({
    required int attempt,
    required String taskId,
    Duration? retryAfter,
  }) {
    if (attempt < 1) return Duration.zero;
    final scheduled = backoff(attempt);
    final cap = maxDelay;
    final capped = cap != null && scheduled > cap ? cap : scheduled;
    final spread = _spread(capped, taskId: taskId, attempt: attempt);
    if (retryAfter == null) return spread;
    final asked = cap != null && retryAfter > cap ? cap : retryAfter;
    return asked > spread ? asked : spread;
  }

  /// [delay] spread by [jitter] around itself, deterministically per
  /// `(taskId, attempt)`.
  Duration _spread(
    Duration delay, {
    required String taskId,
    required int attempt,
  }) {
    if (jitter == 0 || delay == Duration.zero) return delay;
    final fraction = _jitterSeed(taskId, attempt) / _seedMask;
    final micros = delay.inMicroseconds * (1 + jitter * (fraction * 2 - 1));
    return Duration(microseconds: micros.round());
  }

  /// The mask every FNV-1a step is reduced by: also the largest seed
  /// [_jitterSeed] can answer, so [delayFor]'s fraction reaches exactly `1`.
  ///
  /// 31 bits, not 32, because dart2js evaluates bitwise operators as SIGNED
  /// 32-bit ints: a 32-bit seed could come back negative there and make the
  /// fraction negative, while a 31-bit one is non-negative on every platform.
  static const int _seedMask = 0x7fffffff;

  /// A stable 31-bit seed of `(taskId, attempt)`: FNV-1a over the id's code
  /// units, then the attempt folded in the same way.
  ///
  /// Pure integer arithmetic, so it is identical across platforms, processes
  /// and runs — the determinism the jitter needs.
  static int _jitterSeed(String taskId, int attempt) {
    var hash = 0x811c9dc5;
    for (final unit in taskId.codeUnits) {
      hash = _fnv1aStep(hash ^ unit);
    }
    return _fnv1aStep(hash ^ attempt);
  }

  /// One FNV-1a step: `value * 0x01000193`, modulo 2^31.
  ///
  /// The prime is written as a sum of shifts because the plain product is not
  /// platform-identical: a 32-bit value times 16777619 reaches ~2^56, past the
  /// 2^53 doubles dart2js uses, so the web rounds the product before the mask
  /// while the VM stays exact. Each shift term is a 32-bit operation on the
  /// web and the sum of the terms is below 2^53, so every partial result is
  /// exact on both platforms; the final mask is what makes the residue equal.
  static int _fnv1aStep(int value) {
    final product =
        value +
        (value << 1) +
        (value << 4) +
        (value << 7) +
        (value << 8) +
        (value << 24);
    return product & _seedMask;
  }
}
