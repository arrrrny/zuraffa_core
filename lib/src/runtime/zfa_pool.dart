import 'dart:async';
import 'dart:collection';

import 'package:meta/meta.dart';

/// Typed failure thrown when a [ZfaPool] is misused (invalid configuration or
/// acquisition after [ZfaPool.close]).
///
/// Sealed by default (AGENTS.md rule 3): the two concrete leaves are the only
/// ways a pool rejects work, so a caller can switch on the exact reason.
sealed class ZfaPoolFailure implements Exception {
  final String message;

  const ZfaPoolFailure(this.message);

  @override
  String toString() => '$runtimeType: $message';
}

/// Thrown when [ZfaPool.withResource] or [ZfaPool.withResources] is invoked
/// after [ZfaPool.close] has been called.
final class ZfaPoolClosedFailure extends ZfaPoolFailure {
  const ZfaPoolClosedFailure()
    : super('Cannot acquire a resource from a closed ZfaPool.');
}

/// Thrown when a [ZfaPool] is constructed with `maxAllocated < 1`.
final class ZfaPoolConfigurationFailure extends ZfaPoolFailure {
  final int maxAllocated;

  const ZfaPoolConfigurationFailure(this.maxAllocated)
    : super('ZfaPool maxAllocated must be >= 1, got $maxAllocated.');
}

/// Point-in-time admission metrics for a [ZfaPool].
///
/// [allocated] slots are in flight, [available] is `maxAllocated - allocated`,
/// [queued] counts waiters, and [maxAllocated] is the configured bound.
@immutable
final class ZfaPoolStats {
  final int allocated;
  final int available;
  final int queued;
  final int maxAllocated;

  const ZfaPoolStats({
    required this.allocated,
    required this.available,
    required this.queued,
    required this.maxAllocated,
  });

  @override
  bool operator ==(Object other) =>
      other is ZfaPoolStats &&
      other.allocated == allocated &&
      other.available == available &&
      other.queued == queued &&
      other.maxAllocated == maxAllocated;

  @override
  int get hashCode => Object.hash(allocated, available, queued, maxAllocated);

  @override
  String toString() =>
      'ZfaPoolStats(allocated: $allocated, available: $available, '
      'queued: $queued, maxAllocated: $maxAllocated)';
}

/// Bounded FIFO concurrency pool modeled on `package:pool` 1.5.3 semantics,
/// reimplemented with no external runtime dependency (AGENTS.md rule 1).
///
/// A durable [ZfaTask] may hold a pool to bound the concurrency of its phases;
/// the pool is ephemeral execution and lives in the runtime domain (ZFC-024).
final class ZfaPool {
  final int _maxAllocated;
  final Queue<Completer<void>> _waiters = Queue<Completer<void>>();
  int _allocated = 0;
  bool _closed = false;
  Completer<void>? _closeCompleter;

  ZfaPool(int maxAllocated) : _maxAllocated = maxAllocated {
    if (maxAllocated < 1) {
      throw ZfaPoolConfigurationFailure(maxAllocated);
    }
  }

  /// Current admission counters.
  ZfaPoolStats get stats => ZfaPoolStats(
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
  Future<T> withResource<T>(FutureOr<T> Function() callback) async {
    await _acquire();
    try {
      return await Future<T>.sync(callback);
    } finally {
      _release();
    }
  }

  /// Executes [callbacks] through [withResource] and returns their results in
  /// input order; if any callback throws, the returned future completes with
  /// that error (all slots are still released).
  Future<List<T>> withResources<T>(Iterable<FutureOr<T> Function()> callbacks) {
    final futures = callbacks
        .map((FutureOr<T> Function() callback) => withResource<T>(callback))
        .toList(growable: false);
    return Future.wait<T>(futures);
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

  Future<void> _acquire() {
    if (_closed) {
      return Future<void>.error(const ZfaPoolClosedFailure());
    }
    if (_allocated < _maxAllocated) {
      _allocated++;
      return Future<void>.value();
    }
    final waiter = Completer<void>();
    _waiters.addLast(waiter);
    return waiter.future;
  }

  void _release() {
    if (_waiters.isNotEmpty) {
      final next = _waiters.removeFirst();
      next.complete();
      return;
    }
    _allocated--;
    if (_closed && _allocated == 0 && !_closeCompleter!.isCompleted) {
      _closeCompleter!.complete();
    }
  }
}
