import 'package:meta/meta.dart';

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
  const ZfaSyncDrainPolicy._({
    required this.interval,
    required this.drainsOnEnqueue,
    required this.retryBackoff,
    required this.maxRetryDelay,
  });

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

  /// Drain on a repeating [interval] of clock time.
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
  /// linear schedule unbounded.
  const ZfaSyncDrainPolicy.interval(
    Duration interval, {
    Duration retryBackoff = Duration.zero,
    Duration? maxRetryDelay,
  }) : this._(
         interval: interval,
         drainsOnEnqueue: false,
         retryBackoff: retryBackoff,
         maxRetryDelay: maxRetryDelay,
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
  /// Linear in [retryBackoff]: attempt 1 waits one backoff, attempt 3 waits
  /// three, and the result never exceeds [maxRetryDelay] when one is set — the
  /// attempt count is persisted, so an uncapped multiply would let a queue that
  /// keeps failing drift toward days between attempts. A non-positive
  /// [attemptCount] waits nothing, so a caller cannot rewind the schedule with
  /// a mis-signed attempt.
  Duration retryDelay(int attemptCount) {
    // Written as `< 1` rather than `<= 0`: the floor is the same, but the
    // boundary sits on the first attempt that *does* wait, so a boundary
    // shifted by one is a value a test can observe instead of a no-op at zero.
    if (attemptCount < 1) return Duration.zero;
    final linear = Duration(
      microseconds: retryBackoff.inMicroseconds * attemptCount,
    );
    final cap = maxRetryDelay;
    return cap != null && linear > cap ? cap : linear;
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ZfaSyncDrainPolicy &&
          other.interval == interval &&
          other.drainsOnEnqueue == drainsOnEnqueue &&
          other.retryBackoff == retryBackoff &&
          other.maxRetryDelay == maxRetryDelay;

  @override
  int get hashCode =>
      Object.hash(interval, drainsOnEnqueue, retryBackoff, maxRetryDelay);

  @override
  String toString() {
    final cap = maxRetryDelay;
    return 'ZfaSyncDrainPolicy($_when, retryBackoff: $retryBackoff'
        '${cap == null ? '' : ', maxRetryDelay: $cap'})';
  }

  /// The policy's cadence, as a reader-facing label.
  String get _when => interval != null
      ? 'interval: $interval'
      : (drainsOnEnqueue ? 'onEnqueue' : 'manual');
}
