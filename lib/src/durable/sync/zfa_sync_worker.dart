import 'package:zorphy_annotation/zorphy_annotation.dart';
import 'package:zuraffa_core/runtime.dart';

import 'zfa_sync_drain_policy.dart';
import 'zfa_sync_outbox.dart';

/// The driver a [ZfaSyncOutbox] was missing (ZFC-013, issue #110).
///
/// An outbox accumulates: [ZfaSyncOutbox.enqueue] queues a patch and
/// [ZfaSyncOutbox.flush] drains the queue, but nothing in the kernel called the
/// flush, so [ZfaSyncOutbox.pendingCount] could only grow unless every consumer
/// hand-rolled its own drain loop — and no single place decided *when* a drain
/// is due. This worker is that place. It owns three decisions the outbox does
/// not:
///
/// - **When** to drain, as a [ZfaSyncDrainPolicy] value: [tick] drains now,
///   [scheduledTick] waits out the policy's `tickDelay` first, and the policy —
///   not a hard-coded timer — decides whether a queue should drain on enqueue,
///   on an interval, or only when asked.
/// - **What the remote side holds**, through the `remotePatches` loader: the
///   patches the server applied since the shared base, which
///   [ZfaSyncOutbox.flush] three-way merges against the queue.
/// - **What a failed drain costs**, in durable retry state: a failure stamps
///   every still-pending entry with its next attempt, the instant it becomes
///   due again (the clock's now plus the policy's backoff) and the failure
///   message, so the queue survives a process restart with its backoff intact
///   instead of retrying in a tight loop.
///
/// Every outcome is a `Result`: [tick] returns the outbox's own typed failure
/// and converts a throwing storage backend through `AppFailure.from`, so a
/// caller branches on the failure instead of catching (AGENTS.md rule 4). A
/// failed drain never clears the queue — a lost patch is silent data loss.
///
/// Time comes from the `ClockService` the worker is given and never from
/// `DateTime.now`, so a `ZfaVirtualClock` (through the host's `ClockService`
/// adapter) both advances the retry instant and answers [scheduledTick]'s wait
/// with no real sleep.
final class ZfaSyncWorker<T extends ZorphyEntityBase<K>, K> {
  /// Creates a worker draining [_outbox] on [_policy], reading the remote side
  /// through [_remotePatches] and time from [_clock].
  ZfaSyncWorker({
    required this._outbox,
    required this._clock,
    required this._remotePatches,
    this._policy = const ZfaSyncDrainPolicy.manual(),
  });

  final ZfaSyncOutbox<T, K> _outbox;
  final ClockService _clock;
  final Future<Map<K, ZorphyPatch<T>>> Function() _remotePatches;
  final ZfaSyncDrainPolicy _policy;

  /// The cadence this worker drains on.
  ZfaSyncDrainPolicy get policy => _policy;

  /// Drains the queue once, now.
  ///
  /// Entries whose persisted retry instant is still in the future are left
  /// pending by the outbox (they are not due yet), so a tick after a failure
  /// costs nothing until the backoff has elapsed on the clock.
  ///
  /// Never throws: a typed outbox failure is returned as an `Err`, and a
  /// throwing backend is normalized through [AppFailure.from] into an `Err`
  /// carrying an `UnexpectedFailure`. Either way the queue is kept and its
  /// retry state is stamped, so the next due tick retries the same patches.
  Future<Result<Map<K, ZorphyPatch<T>>, AppFailure>> tick() async {
    final nowMillis = _clock.now().millisecondsSinceEpoch;
    try {
      final outcome = await _outbox.flush(
        await _remotePatches(),
        dueAtMillis: nowMillis,
      );
      if (outcome is Err<Map<K, ZorphyPatch<T>>, AppFailure>) {
        await _stampRetry(outcome.failure, nowMillis);
      }
      return outcome;
    } on Object catch (error, stackTrace) {
      // A backend that throws is a boundary, not an escape hatch: convert it,
      // and hand the caller the same typed `AppFailure` every other failure
      // path reports.
      final failure = AppFailure.from(error, stackTrace);
      await _stampRetry(failure, nowMillis);
      return Result<Map<K, ZorphyPatch<T>>, AppFailure>.err(failure);
    }
  }

  /// Waits out the policy's `tickDelay` on `ClockService`, then [tick]s once.
  ///
  /// The wait is the only difference from [tick]: a virtual clock answers it by
  /// advancing simulated time, so a scheduling test proves the cadence without
  /// sleeping for real.
  Future<Result<Map<K, ZorphyPatch<T>>, AppFailure>> scheduledTick() async {
    await _clock.sleep(_policy.tickDelay);
    return tick();
  }

  /// Stamps the queue's durable retry state after [failure], best effort.
  ///
  /// The queue has already failed here, so a backend that also rejects the
  /// stamp must not turn a typed failure into an escaping exception: the
  /// caller's `Err` is the outcome that matters, and the patches are still
  /// queued either way.
  Future<void> _stampRetry(AppFailure failure, int nowMillis) async {
    try {
      final attempt = await _outbox.nextAttempt;
      await _outbox.recordAttempt(
        failure: failure,
        nextRetryAtMillis:
            nowMillis + _policy.retryDelay(attempt).inMilliseconds,
      );
    } on Object {
      // Best effort by design: see the method doc.
    }
  }
}
