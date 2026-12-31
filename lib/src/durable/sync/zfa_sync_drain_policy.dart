import 'package:meta/meta.dart';

/// The backoff shape a [ZfaSyncDrainPolicy] schedules retries with.
///
/// A sealed policy choice, not a `bool` flag: the no-`bool`-parameter doctrine
/// keeps the two schedules distinguishable by name, so a caller never has to
/// read a bare true/false to know whether attempt N waits N or 2^N times the
/// base backoff.
enum ZfaSyncBackoffKind { linear, exponential }

/// When a `ZfaSyncWorker` drains a `ZfaSyncOutbox` (ZFC-013, issue #110).
///
/// The outbox is an accumulator: it can queue a patch and it can flush the
/// queue, but it decides nothing about *when* a drain should happen. That
/// decision is this value type instead of a hard-coded timer, so a test drives
/// one tick deterministically and a host picks the cadence its platform can
/// honour (a foreground app drains on enqueue, a background worker on an
/// interval, a proof harness only when told to).
///
/// The policy carries no clock and starts no timer of its own: the delay it
/// reports ([tickDelay]) is waited on through `ClockService`, so a virtual
/// clock advances it in a test with no real sleep.
@immutable
final class ZfaSyncDrainPolicy {
  /// The largest microsecond count exact on both the VM (64-bit int) and
  /// dart2js (53-bit double), i.e. `2^53 - 1`. An uncapped schedule stops
  /// here instead of multiplying past it, so a persisted attempt count can
  /// never wrap the delay negative (issue #647).
  static const int _maxSafeMicros = 9007199254740991;

  const ZfaSyncDrainPolicy._({
    required this.interval,
    required this.drainsOnEnqueue,
    required this.retryBackoff,
    required this.maxRetryDelay,
    this._backoffKind = ZfaSyncBackoffKind.linear,
  });

  /// The backoff shape this policy schedules retries with.
  final ZfaSyncBackoffKind _backoffKind;

  /// Drain only when an explicit `tick()` is asked for.
  ///
  /// The default: nothing drains behind the caller's back, so an offline queue
  /// is never flushed at a moment the caller cannot observe.
  const ZfaSyncDrainPolicy.manual()
    : this._(
        interval: null,
        drainsOnEnqueue: false,
        retryBackoff: Duration.zero,
        maxRetryDelay: null,
      );

  /// Drain as soon as an entry is queued.
  ///
  /// The foreground cadence: the synchronizing window is open now, so the queue
  /// should not wait for a timer.
  const ZfaSyncDrainPolicy.onEnqueue()
    : this._(
        interval: null,
        drainsOnEnqueue: true,
        retryBackoff: Duration.zero,
        maxRetryDelay: null,
      );

  /// Drain on a repeating [interval] of clock time, with linear backoff.
  ///
  /// [retryBackoff] is the wait a failed drain imposes before the queue is due
  /// again, multiplied by the attempt number (linear backoff: one backoff after
  /// the first failure, two after the second). The default backoff is zero, so
  /// a failure is retried on the very next tick unless the host asks for
  /// tolerance.
  ///
  /// [maxRetryDelay] caps that wait: the attempt count is persisted, so a queue
  /// that keeps failing would otherwise drift toward days between attempts. A
  /// wait is never longer than the cap, and `null` (the default) leaves the
  /// linear schedule unbounded up to [ZfaSyncDrainPolicy._maxSafeMicros].
  ///
  /// For a geometric schedule use [exponential].
  const ZfaSyncDrainPolicy.interval(
    Duration interval, {
    Duration retryBackoff = Duration.zero,
    Duration? maxRetryDelay,
  }) : this._(
         interval: interval,
         drainsOnEnqueue: false,
         retryBackoff: retryBackoff,
         maxRetryDelay: maxRetryDelay,
         backoffKind: ZfaSyncBackoffKind.linear,
       );

  /// Drain on a repeating [interval] of clock time, with exponential backoff.
  ///
  /// The wait after the first failure is [retryBackoff], then doubles:
  /// attempt 1 waits one base, attempt 2 waits two, attempt 3 waits four, and
  /// so on, so a persistently failing queue backs off geometrically instead of
  /// linearly. [maxRetryDelay] caps the schedule; `null` (the default) leaves
  /// it unbounded up to [ZfaSyncDrainPolicy._maxSafeMicros]. Either way the
  /// wait never exceeds the cap and the computation never overflows, so a
  /// persisted attempt count large enough to saturate the schedule returns the
  /// cap rather than a wrapped negative delay.
  const ZfaSyncDrainPolicy.exponential(
    Duration interval, {
    Duration retryBackoff = Duration.zero,
    Duration? maxRetryDelay,
  }) : this._(
         interval: interval,
         drainsOnEnqueue: false,
         retryBackoff: retryBackoff,
         maxRetryDelay: maxRetryDelay,
         backoffKind: ZfaSyncBackoffKind.exponential,
       );

  /// The repeating drain interval, or `null` when the policy is not interval
  /// driven.
  final Duration? interval;

  /// Whether a queue that just grew should drain without waiting.
  ///
  /// A `ZfaSyncWorker` built on such a policy implements this arm: it
  /// subscribes to `ZfaSyncOutbox.enqueue` and drains as soon as a patch is
  /// queued, so the host does not have to call `tick()` after every local
  /// edit.
  final bool drainsOnEnqueue;

  /// The per-attempt wait a failed drain imposes before the queue is due again.
  final Duration retryBackoff;

  /// The ceiling on [retryDelay], or `null` when the schedule is unbounded.
  final Duration? maxRetryDelay;

  /// How long a scheduled tick waits on `ClockService` before draining.
  ///
  /// Zero for [ZfaSyncDrainPolicy.manual] and [ZfaSyncDrainPolicy.onEnqueue]:
  /// both drain on an event, not after a duration.
  Duration get tickDelay => interval ?? Duration.zero;

  /// The wait before attempt number [attemptCount] may drain again.
  ///
  /// Linear in [retryBackoff] by default (attempt 1 waits one backoff, attempt
  /// 3 waits three), geometric when the policy was built with
  /// [ZfaSyncDrainPolicy.exponential]. The result never exceeds
  /// [maxRetryDelay] when one is set — the attempt count is persisted, so an
  /// uncapped multiply would let a queue that keeps failing drift toward days
  /// between attempts, and on the VM a large enough count would wrap the
  /// product negative and retry in a tight loop. The schedule therefore
  /// saturates before it multiplies: at the cap when the count is past the
  /// saturation point, and at [ZfaSyncDrainPolicy._maxSafeMicros] when the
  /// cap is unbounded. A non-positive [attemptCount] waits nothing, so a caller
  /// cannot rewind the schedule with a mis-signed attempt.
  Duration retryDelay(int attemptCount) {
    // Written as `< 1` rather than `<= 0`: the floor is the same, but the
    // boundary sits on the first attempt that *does* wait, so a boundary
    // shifted by one is a value a test can observe instead of a no-op at zero.
    if (attemptCount < 1) return Duration.zero;

    final base = retryBackoff.inMicroseconds;
    final capMicros = maxRetryDelay?.inMicroseconds ?? _maxSafeMicros;
    if (base == 0 || capMicros == 0) return Duration.zero;

    if (_backoffKind == ZfaSyncBackoffKind.exponential) {
      // A cap below the first wait still caps it: the ceiling holds from
      // attempt 1, not only from the doubling onwards.
      if (base > capMicros) return Duration(microseconds: capMicros);
      // Double geometrically, returning the cap the moment the next doubling
      // would reach or pass it. The intermediate `current` stays below the
      // cap (< 2^53), so neither the VM's 64-bit int nor dart2js's 53-bit
      // double can overflow, and the loop exits far before `attemptCount`
      // iterations for any large persisted count.
      var current = base;
      for (var i = 1; i < attemptCount; i++) {
        if (current >= capMicros || current > capMicros ~/ 2) {
          return Duration(microseconds: capMicros);
        }
        current *= 2;
      }
      return Duration(microseconds: current);
    }

    // Linear: saturate before multiplying. Once the count is past the point
    // where the product would reach or pass the cap, the wait is the cap;
    // otherwise the product stays strictly under capMicros <= _maxSafeMicros
    // < 2^53, exact on VM and dart2js, so it cannot wrap. The comparison is
    // strict (`>`) so a cap that is not a multiple of the base still returns
    // the exact linear product while it is under the cap (cap 5s / base 2s:
    // attempt 2 is 4s, not the cap).
    if (capMicros < base || attemptCount > capMicros ~/ base) {
      return Duration(microseconds: capMicros);
    }
    return Duration(microseconds: base * attemptCount);
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ZfaSyncDrainPolicy &&
          other.interval == interval &&
          other.drainsOnEnqueue == drainsOnEnqueue &&
          other.retryBackoff == retryBackoff &&
          other.maxRetryDelay == maxRetryDelay &&
          other._backoffKind == _backoffKind;

  @override
  int get hashCode => Object.hash(
    interval,
    drainsOnEnqueue,
    retryBackoff,
    maxRetryDelay,
    _backoffKind,
  );

  @override
  String toString() {
    final cap = maxRetryDelay;
    return 'ZfaSyncDrainPolicy($_when, retryBackoff: $retryBackoff'
        '${cap == null ? '' : ', maxRetryDelay: $cap'}'
        '${_backoffKind == ZfaSyncBackoffKind.exponential ? ', exponential' : ''})';
  }

  /// The policy's cadence, as a reader-facing label.
  String get _when => interval != null
      ? 'interval: $interval'
      : (drainsOnEnqueue ? 'onEnqueue' : 'manual');
}
