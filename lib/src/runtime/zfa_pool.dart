import 'dart:async';
import 'dart:collection';

import 'package:zorphy_annotation/zorphy_annotation.dart';

import 'context/cancellation_token.dart';
import 'context/zfa_context.dart';
import 'failure/app_failure.dart';
import 'failure/result.dart';

part 'zfa_pool.zorphy.dart';

/// Point-in-time admission metrics for a [ZfaPool].
///
/// [allocated] slots are in flight, [available] is `maxAllocated - allocated`,
/// [queued] counts waiters, and [maxAllocated] is the configured bound.
@ZorphyValue()
@immutable
class $ZfaPoolStats {
  final int allocated;
  final int available;
  final int queued;
  final int maxAllocated;

  const $ZfaPoolStats({
    required this.allocated,
    required this.available,
    required this.queued,
    required this.maxAllocated,
  });
}

/// Bounded FIFO concurrency pool modeled on `package:pool` 1.5.3 semantics,
/// reimplemented with no external runtime dependency (AGENTS.md rule 1).
///
/// A durable [ZfaTask] may hold a pool to bound the concurrency of its phases;
/// the pool is ephemeral execution and lives in the runtime domain (ZFC-024).
///
/// [maxQueued] bounds the waiter queue: when it is set and the queue already
/// holds that many waiters, an offer that cannot be admitted directly is
/// refused with `pool.saturated` instead of growing the queue without bound.
/// When it is `null` the queue stays unbounded (the previous behaviour).
///
/// A [CancellationToken] cancels a waiter while it is QUEUED: it leaves the
/// queue and its callback never runs. Cancellation never aborts a callback
/// that has already started running — only waiting is cancellable.
///
/// ## Failures are values, not throws
///
/// Every `Future`-returning method answers on the [Result] channel, so a
/// consumer written against `Result` everywhere else never needs a try/catch
/// around the pool (zuraffa_core#155):
///
/// - work offered to a closed pool is
///   `AppFailure.policyDenied(code: 'pool.closed')` — no acquisition, no
///   dispatch;
/// - work refused by a full waiter queue is
///   `AppFailure.policyDenied(code: 'pool.saturated')`;
/// - a waiter cancelled while queued answers `AppFailure.cancelled`;
/// - a callback that throws is normalized through [AppFailure.from] (an
///   already-typed [AppFailure] is kept as-is);
/// - [close] is a `Future<void>` and cannot fail.
///
/// Construction is the one place a misuse still throws: `maxAllocated < 1`
/// cannot admit a single resource and a negative `maxQueued` cannot express a
/// bound, so either is an [ArgumentError] at the call site — the allowlisted
/// construction-time throw recorded in
/// `docs/migration-v7-usecase-to-v8.md` §4.

/// One queued acquisition: the completer its future resolves with, a latched
/// [cancelled] flag, and the token detach cleared once the future resolves.
/// Top-level (Dart has no nested classes) and library-private.
final class _PoolWaiter {
  final Completer<bool> completer = Completer<bool>();
  bool cancelled = false;
  void Function()? detach;
}

final class ZfaPool {
  final int _maxAllocated;
  final int? _maxQueued;
  final Queue<_PoolWaiter> _waiters = Queue<_PoolWaiter>();
  int _allocated = 0;
  bool _closed = false;
  Completer<void>? _closeCompleter;

  ZfaPool(int maxAllocated, {int? maxQueued})
    : _maxAllocated = maxAllocated,
      _maxQueued = maxQueued {
    if (maxAllocated < 1) {
      throw ArgumentError.value(maxAllocated, 'maxAllocated', 'must be >= 1');
    }
    if (maxQueued != null && maxQueued < 0) {
      throw ArgumentError.value(maxQueued, 'maxQueued', 'must be >= 0');
    }
  }

  /// Current admission counters.
  ZfaPoolStats get stats => ZfaPoolStats.fromTrusted(
    allocated: _allocated,
    available: _maxAllocated - _allocated,
    queued: _waiters.length,
    maxAllocated: _maxAllocated,
  );

  /// Whether [close] has been initiated.
  bool get isClosed => _closed;

  /// Acquires one pool slot in FIFO order, runs [callback], and guarantees the
  /// slot is released on completion as well as on a synchronous or asynchronous
  /// throw.
  ///
  /// When [cancellationToken] is cancelled while the call is WAITING for a
  /// slot, the waiter leaves the queue and the answer is `Err` with the
  /// `cancelled` failure — the callback never runs. A token cancelled after
  /// the callback started does not abort it (only waiting is cancellable). A
  /// pool with a full waiter queue ([maxQueued] reached) answers `Err` with
  /// `code: 'pool.saturated'` without queuing or running the callback; a
  /// closed pool answers `Err` with `code: 'pool.closed'`.
  Future<Result<T, AppFailure>> withResource<T>(
    FutureOr<T> Function() callback, {
    CancellationToken? cancellationToken,
  }) async {
    final acquired = await _acquire(cancellationToken: cancellationToken);
    if (acquired case Err<bool, AppFailure>(:final failure)) {
      return Err<T, AppFailure>(failure);
    }
    if (acquired case Ok<bool, AppFailure>(:final value) when !value) {
      return Err<T, AppFailure>(
        cancellationToken?.isCancelled == true
            ? AppFailure.cancelled(
                message: 'ZfaPool acquisition cancelled while queued.',
              )
            : _closedFailure,
      );
    }
    try {
      return Ok<T, AppFailure>(await Future<T>.sync(callback));
    } on ZfaContextAbortedException catch (aborted) {
      return Err<T, AppFailure>(aborted.failure);
    } on Object catch (error, stackTrace) {
      return Err<T, AppFailure>(AppFailure.from(error, stackTrace));
    } finally {
      _release();
    }
  }

  /// Executes [callbacks] through [withResource] and returns their values in
  /// input order, or the first failure in input order. Every callback still
  /// runs to completion, so a later callback's failure never short-circuits an
  /// earlier one.
  ///
  /// When [cancellationToken] is cancelled, the callbacks still QUEUED at that
  /// point are removed from the queue and answer `Err` with the `cancelled`
  /// failure without running; callbacks already running are unaffected.
  Future<Result<List<T>, AppFailure>> withResources<T>(
    Iterable<FutureOr<T> Function()> callbacks, {
    CancellationToken? cancellationToken,
  }) async {
    final futures = callbacks
        .map(
          (FutureOr<T> Function() callback) =>
              withResource<T>(callback, cancellationToken: cancellationToken),
        )
        .toList(growable: false);
    final values = <T>[];
    for (final result in await Future.wait<Result<T, AppFailure>>(futures)) {
      switch (result) {
        case Ok<T, AppFailure>(:final value):
          values.add(value);
        case Err<T, AppFailure>(:final failure):
          return Err<List<T>, AppFailure>(failure);
      }
    }
    return Ok<List<T>, AppFailure>(values);
  }

  /// Stops accepting new acquisitions and completes once all in-flight and
  /// already-queued work has drained. Calling it again returns the same future.
  Future<void> close() {
    if (_closed) {
      return _closeCompleter!.future;
    }
    _closed = true;
    final completer = Completer<void>();
    _closeCompleter = completer;
    if (_allocated == 0 && _waiters.isEmpty) {
      completer.complete();
    }
    return completer.future;
  }

  /// The typed failure a closed pool answers with.
  static AppFailure get _closedFailure => AppFailure.policyDenied(
    message: 'Cannot acquire a resource from a closed ZfaPool.',
    code: 'pool.closed',
  );

  /// Waits for one slot, answering `Ok(true)` once admitted and `Ok(false)`
  /// when the pool closed before admission or a queued waiter was cancelled,
  /// or `Err` with the typed refusal (cancelled before admission, or the
  /// waiter queue full under [maxQueued]).
  Future<Result<bool, AppFailure>> _acquire({
    CancellationToken? cancellationToken,
  }) async {
    if (cancellationToken?.isCancelled == true) {
      return Err<bool, AppFailure>(
        AppFailure.cancelled(
          message: 'ZfaPool acquisition cancelled before admission.',
        ),
      );
    }
    if (_closed) {
      return Ok<bool, AppFailure>(false);
    }
    if (_allocated < _maxAllocated) {
      _allocated++;
      return Ok<bool, AppFailure>(true);
    }
    if (_maxQueued != null && _waiters.length >= _maxQueued) {
      return Err<bool, AppFailure>(
        AppFailure.policyDenied(
          message: 'ZfaPool waiter queue is full.',
          code: 'pool.saturated',
        ),
      );
    }
    final waiter = _PoolWaiter();
    _waiters.addLast(waiter);
    if (cancellationToken != null) {
      waiter.detach = cancellationToken.addCancelListener(() {
        waiter.cancelled = true;
        _waiters.remove(waiter);
        if (!waiter.completer.isCompleted) waiter.completer.complete(false);
      });
    }
    final admitted = await waiter.completer.future;
    waiter.detach?.call();
    return Ok<bool, AppFailure>(admitted);
  }

  void _release() {
    // A cancelled waiter is already out of the queue (its cancel listener
    // removed it), so the head is always live — no skip needed.
    if (_waiters.isNotEmpty) {
      final next = _waiters.removeFirst();
      next.completer.complete(true);
      return;
    }
    _allocated--;
    if (_closed && _allocated == 0 && !_closeCompleter!.isCompleted) {
      _closeCompleter!.complete();
    }
  }
}
