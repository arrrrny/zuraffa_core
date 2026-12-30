import 'dart:async';
import 'dart:collection';

import 'package:zorphy_annotation/zorphy_annotation.dart';

import 'context/cancellation_token.dart';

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
/// ## Failures are values, not throws
///
/// Every `Future`-returning method answers on the [Result] channel, so a
/// consumer written against `Result` everywhere else never needs a try/catch
/// around the pool (zuraffa_core#155):
///
/// - work offered to a closed pool is
///   `AppFailure.policyDenied(code: 'pool.closed')` — no acquisition, no
///   dispatch;
/// - a callback that throws is normalized through [AppFailure.from] (an
///   already-typed [AppFailure] is kept as-is);
/// - [close] is a `Future<void>` and cannot fail.
///
/// Construction is the one place a misuse still throws: `maxAllocated < 1`
/// cannot admit a single resource, so it is an [ArgumentError] at the call
/// site — the allowlisted construction-time throw recorded in
/// `docs/migration-v7-usecase-to-v8.md` §4.
final class ZfaPool {
  final int _maxAllocated;
  final Queue<Completer<bool>> _waiters = Queue<Completer<bool>>();
  int _allocated = 0;
  bool _closed = false;
  Completer<void>? _closeCompleter;

  ZfaPool(int maxAllocated, {int? maxQueued}) : _maxAllocated = maxAllocated {
    if (maxAllocated < 1) {
      throw ArgumentError.value(maxAllocated, 'maxAllocated', 'must be >= 1');
    }
    // STUB (scaffold for the #650 red commit): a negative queue bound is
    // rejected, but the bound itself is not enforced yet — the red tests
    // exercise exactly that missing saturation behavior.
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
  /// A closed pool answers `Err` with `code: 'pool.closed'` without running
  /// [callback]; a callback that throws answers `Err` with the normalized
  /// failure, and the slot is released either way.
  Future<Result<T, AppFailure>> withResource<T>(
    FutureOr<T> Function() callback, {
    CancellationToken? cancellationToken,
  }) async {
    // STUB (scaffold for the #650 red commit): the token is accepted but not
    // wired — waiter cancellation is implemented in the following commit,
    // which is exactly what the red tests exercise.
    if (!await _acquire()) {
      return Err<T, AppFailure>(_closedFailure);
    }
    try {
      return Ok<T, AppFailure>(await Future<T>.sync(callback));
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

  /// Waits for one slot, answering `false` when the pool is already closed.
  Future<bool> _acquire() {
    if (_closed) {
      return Future<bool>.value(false);
    }
    if (_allocated < _maxAllocated) {
      _allocated++;
      return Future<bool>.value(true);
    }
    final waiter = Completer<bool>();
    _waiters.addLast(waiter);
    return waiter.future;
  }

  void _release() {
    if (_waiters.isNotEmpty) {
      final next = _waiters.removeFirst();
      next.complete(true);
      return;
    }
    _allocated--;
    if (_closed && _allocated == 0 && !_closeCompleter!.isCompleted) {
      _closeCompleter!.complete();
    }
  }
}
