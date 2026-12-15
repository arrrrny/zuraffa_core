import 'dart:async';

import 'package:zorphy_annotation/zorphy_annotation.dart';

import '../../runtime/failure/app_failure.dart';
import '../../runtime/failure/result.dart';
import '../../runtime/service/zfa_compute_pool.dart';
import 'zfa_query.dart';
import 'zfa_store.dart';
import 'zfa_store_adapter.dart';

/// A [ZfaStoreAdapter] that surfaces queued faults as typed [AppFailure]s
/// (ZFC-012).
///
/// The decorator wraps any [ZfaStoreAdapter] and arms faults per
/// [ZfaStoreOp]: [inject] queues one failure for the next call of that
/// operation, and the fault is consumed by exactly that call — the delegate is
/// never reached, and the following call runs normally. Faults are FIFO per
/// operation, so a test can arm two reads and see them surface in order.
///
/// This is the failure-path seam the rest of the kernel is written against: a
/// cache, a sync outbox or a controller is exercised against the same typed
/// [AppFailure] a real backend would produce, with no bespoke stub per test.
final class FaultInjectingStoreAdapter<T extends ZorphyEntityBase<Object?>>
    implements ZfaStoreAdapter<T> {
  /// Creates an injecting wrapper around [delegate].
  FaultInjectingStoreAdapter(this.delegate);

  /// The adapter this wrapper delegates to once its fault queue is empty.
  final ZfaStoreAdapter<T> delegate;

  final Map<ZfaStoreOp, List<AppFailure>> _faults =
      <ZfaStoreOp, List<AppFailure>>{};

  @override
  ZorphyEntityDescriptor<T> get descriptor => delegate.descriptor;

  /// Queues [failure] for the next [op] call.
  ///
  /// The very [AppFailure] instance is returned to the caller (not a copy), so
  /// a test can assert `same(failure)` and a trace id planted on it survives.
  void inject(ZfaStoreOp op, AppFailure failure) {
    _faults.putIfAbsent(op, () => <AppFailure>[]).add(failure);
  }

  /// How many faults are currently queued for [op].
  int queuedFaults(ZfaStoreOp op) => _faults[op]?.length ?? 0;

  @override
  Future<Result<T?, AppFailure>> read(Object key) async {
    final fault = _take(ZfaStoreOp.read);
    if (fault != null) return Result<T?, AppFailure>.err(fault);
    return delegate.read(key);
  }

  @override
  Future<Result<List<T>, AppFailure>> readAll() async {
    final fault = _take(ZfaStoreOp.readAll);
    if (fault != null) return Result<List<T>, AppFailure>.err(fault);
    return delegate.readAll();
  }

  @override
  Future<Result<T, AppFailure>> decode(
    Map<String, Object?> raw, {
    ZfaComputePool? computePool,
  }) async {
    final fault = _take(ZfaStoreOp.decode);
    if (fault != null) return Result<T, AppFailure>.err(fault);
    return delegate.decode(raw, computePool: computePool);
  }

  @override
  Future<Result<T, AppFailure>> upsert(T entity) async {
    final fault = _take(ZfaStoreOp.upsert);
    if (fault != null) return Result<T, AppFailure>.err(fault);
    return delegate.upsert(entity);
  }

  @override
  Future<Result<T, AppFailure>> patch(Object key, ZorphyPatch<T> patch) async {
    final fault = _take(ZfaStoreOp.patch);
    if (fault != null) return Result<T, AppFailure>.err(fault);
    return delegate.patch(key, patch);
  }

  @override
  Future<Result<T?, AppFailure>> compareAndSet(
    Object key,
    bool Function(T? current) predicate,
    T Function(T? current) next,
  ) async {
    final fault = _take(ZfaStoreOp.compareAndSet);
    if (fault != null) return Result<T?, AppFailure>.err(fault);
    return delegate.compareAndSet(key, predicate, next);
  }

  @override
  Future<Result<bool, AppFailure>> delete(Object key) async {
    final fault = _take(ZfaStoreOp.delete);
    if (fault != null) return Result<bool, AppFailure>.err(fault);
    return delegate.delete(key);
  }

  /// Delegated unfaulted: [ZfaStoreOp] arms typed failures for the
  /// single-entity operations, and a batch's own validation/rollback is the
  /// failure seam it exposes.
  @override
  Future<Result<ZfaStoreMutation, AppFailure>> batch(
    void Function(ZfaStoreBatch batch) mutations,
  ) => delegate.batch(mutations);

  /// Delegated unfaulted: a query is a synchronous read handle, not a
  /// [Result]-returning operation, so [ZfaStoreOp] has nothing to arm.
  @override
  ZfaQuery<T> query({ZorphyFilter<T>? where}) => delegate.query(where: where);

  /// Delegated unfaulted: [ZfaStoreOp] arms a typed [AppFailure] for the
  /// [Result]-returning operations only, and a stream is not one.
  @override
  Stream<List<T>> watch({ZorphyFilter<T>? where}) =>
      delegate.watch(where: where);

  /// Delegated unfaulted, for the same reason as [watch]: a stream is not a
  /// [Result]-returning operation, so there is no fault to surface.
  @override
  Stream<List<T>> watchQuery(
    ZfaQuery<T> query, {
    Duration debounce = Duration.zero,
  }) => delegate.watchQuery(query, debounce: debounce);

  /// Consumes a queued [ZfaStoreOp.readAll] fault, exactly like [readAll]:
  /// [load] is the async face of the same whole-type read and returns the same
  /// [Result] shape, so a fault armed for one surfaces through the other.
  @override
  Future<Result<List<T>, AppFailure>> load() async {
    final fault = _take(ZfaStoreOp.readAll);
    if (fault != null) return Result<List<T>, AppFailure>.err(fault);
    return delegate.load();
  }

  @override
  Future<void> dispose() => delegate.dispose();

  /// Dequeues the next fault armed for [op], or `null` when none is.
  AppFailure? _take(ZfaStoreOp op) {
    final queue = _faults[op];
    if (queue == null) return null;
    if (queue.isEmpty) return null;
    return queue.removeAt(0);
  }
}
