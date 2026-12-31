import 'dart:async';

import 'package:zorphy_annotation/zorphy_annotation.dart';

import '../../runtime/failure/app_failure.dart';
import '../../runtime/failure/result.dart';
import '../../runtime/service/zfa_compute_pool.dart';
import '../../runtime/signals/zfa_signals.dart';
import 'zfa_query.dart';
import 'zfa_store.dart';
import 'zfa_store_adapter.dart';
import 'zfa_principal_key.dart';

/// An in-memory [ZfaStoreAdapter] over one entity type of a [ZfaStore]
/// (ZFC-012).
///
/// The adapter is the failure-carrying face of the kernel's normalized store:
/// every read, write and delete goes through the [ZfaStore] the adapter was
/// built over, so the store's reactivity ([ZfaDocument], [ZfaQuery] and any
/// [ZfaComputed] reading them) still fires on every mutation the adapter
/// performs.
///
/// ## Seeding from `<Entity>MockData`
///
/// [seedMocks] takes a tear-off of the generated `<Entity>MockData.single` and
/// writes `count` deterministic entities into the store — the mock-first
/// consumer's one call from an empty store to a populated one. Generation is
/// deterministic (`single(seed: index)` for `index` in `0..count-1`), so a test
/// that seeds and a test that asserts the same seeds agree without a fixture.
final class InMemoryZfaStore<T extends ZorphyEntityBase<Object?>>
    implements ZfaStoreAdapter<T> {
  /// Creates an adapter over [_store]'s bucket for [_descriptor]'s type.
  /// Not `const`: the adapter tracks its live watch controllers so [dispose]
  /// can complete them, and a const constructor cannot hold that mutable set.
  InMemoryZfaStore({required this._store, required this._descriptor});

  final ZfaStore _store;
  final ZorphyEntityDescriptor<T> _descriptor;

  /// The store this adapter reads and writes through.
  ZfaStore get store => _store;

  @override
  ZorphyEntityDescriptor<T> get descriptor => _descriptor;

  /// Seeds `count` entities built from [mockSeed] and returns them.
  ///
  /// Entity `index` is `mockSeed(seed: index)`, so the seed sequence is the
  /// deterministic `0, 1, …, count - 1` the generated `<Entity>MockData.single`
  /// and `.list` both walk.
  ///
  /// The whole batch is built and every principal key is resolved **before the
  /// first write**, so a refused request never half-populates a store: a
  /// negative [count] (code `store.seed.invalid`), a [mockSeed] that throws on
  /// any index (also `store.seed.invalid`), and an entity whose principal key
  /// the descriptor cannot resolve (code `store.seed.unsupported`) all leave
  /// the store exactly as it was. A typed refusal beats a silent one, and a
  /// partial seeding is never a state a caller has to reason about. The writes
  /// commit through a single `batchResult`, so the revision bumps once per
  /// seeding and a batch refused at validation commits nothing.
  Future<Result<List<T>, AppFailure>> seedMocks(
    ZfaMockSeedBuilder<T> mockSeed, {
    int count = 10,
  }) async {
    if (count < 0) {
      return Result<List<T>, AppFailure>.err(
        AppFailure.storage(
          message: 'seedMocks refuses a negative count ($count)',
          code: 'store.seed.invalid',
        ),
      );
    }
    final seeded = <T>[];
    for (var index = 0; index < count; index++) {
      try {
        seeded.add(mockSeed(seed: index));
      } on Object catch (error, stackTrace) {
        return Result<List<T>, AppFailure>.err(
          _storageFailure(
            'seedMocks could not build seed $index',
            error,
            stackTrace,
            code: 'store.seed.invalid',
          ),
        );
      }
    }
    // Resolve every key while the store is still untouched: a descriptor that
    // cannot address one entity must not leave `0..k-1` committed.
    for (var index = 0; index < count; index++) {
      try {
        _descriptor.zfaPrincipalKeyOf(seeded[index]);
      } on Object catch (error, stackTrace) {
        return Result<List<T>, AppFailure>.err(
          _storageFailure(
            'seedMocks could not persist seed $index',
            error,
            stackTrace,
            code: 'store.seed.unsupported',
          ),
        );
      }
    }
    if (seeded.isEmpty) {
      return Result<List<T>, AppFailure>.ok(const <Never>[]);
    }
    final committed = _store.batchResult((batch) {
      for (final entity in seeded) {
        batch.upsert<T>(_descriptor, entity);
      }
    });
    return committed.fold(
      (_) => Result<List<T>, AppFailure>.ok(List<T>.unmodifiable(seeded)),
      (failure) => Result<List<T>, AppFailure>.err(
        AppFailure.storage(
          message: 'seedMocks could not commit batch: ${failure.message}',
          code: 'store.seed.invalid',
        ),
      ),
    );
  }

  /// Normalizes a raw throw from the backing store into a typed [AppFailure].
  ///
  /// The breadth at every call site is deliberate, not a stray `catch (e)`:
  /// this is a kernel boundary (AGENTS.md rule 4), and a descriptor mis-wire
  /// can throw anything — a `StateError` from a key accessor, a `TypeError`
  /// from `applyPatch`, or an unexpected error from a generated field
  /// accessor. `on Object` is the only bound that keeps the "never a raw
  /// exception" promise for an unknown throw site; narrowing to a type list
  /// would let the next unanticipated throw cross the boundary instead.
  AppFailure _storageFailure(
    String operation,
    Object error,
    StackTrace stackTrace, {
    required String code,
  }) => AppFailure.storage(
    message: '$operation: ${AppFailure.from(error, stackTrace).message}',
    code: code,
  );

  @override
  Future<Result<T?, AppFailure>> read(Object key) async {
    // `ZfaStore.read` digests the key, and the digest throws for a key kind the
    // codec refuses; the adapter's contract is a `Result`, never a raw throw.
    try {
      return Result<T?, AppFailure>.ok(_store.read<T>(_descriptor, key));
    } on Object catch (error, stackTrace) {
      return Result<T?, AppFailure>.err(
        _storageFailure(
          'read failed',
          error,
          stackTrace,
          code: 'store.read.unsupported',
        ),
      );
    }
  }

  @override
  Future<Result<List<T>, AppFailure>> readAll() async =>
      Result<List<T>, AppFailure>.ok(
        List<T>.unmodifiable(_store.readAll<T>(_descriptor)),
      );

  /// Decodes a persisted row through the store's migration seam.
  ///
  /// A stored row is a persistence read, not a transport frame, so it is
  /// decoded with [ZorphyWireMode.strict]: a key the entity does not declare
  /// is contract drift and answers an [Err] instead of being silently dropped
  /// (issue #223). The store migrates a behind-version payload before the
  /// strict validation runs.
  ///
  /// [computePool] is the optional offload hook (issue #349): when given, the
  /// same pure decode runs through [ZfaComputePool.run] instead of inline, so
  /// an isolate-backed provider keeps a large document off the UI isolate. A
  /// `null` pool decodes inline, and [InlineComputePool] keeps a test
  /// deterministic.
  @override
  Future<Result<T, AppFailure>> decode(
    Map<String, Object?> raw, {
    ZfaComputePool? computePool,
  }) async {
    final pool = computePool;
    if (pool == null) {
      return _decodeInline(raw);
    }
    final outcome = await pool.run<Map<String, Object?>, Result<T, AppFailure>>(
      raw,
      _decodeInline,
    );
    return outcome.fold((decoded) => decoded, Err<T, AppFailure>.new);
  }

  Result<T, AppFailure> _decodeInline(Map<String, Object?> raw) =>
      _store.decode<T>(_descriptor, raw, mode: ZorphyWireMode.strict);

  @override
  Future<Result<T, AppFailure>> upsert(T entity) async {
    // `ZfaStore.upsert` resolves the principal key through the descriptor and
    // throws when it cannot address the entity; a mis-wired descriptor must
    // answer an `Err`, not a raw `StateError`.
    try {
      _store.upsert<T>(_descriptor, entity);
    } on Object catch (error, stackTrace) {
      return Result<T, AppFailure>.err(
        _storageFailure(
          'upsert failed',
          error,
          stackTrace,
          code: 'store.upsert.unsupported',
        ),
      );
    }
    return Result<T, AppFailure>.ok(entity);
  }

  @override
  Future<Result<T, AppFailure>> patch(Object key, ZorphyPatch<T> patch) async {
    final T? next;
    try {
      // `ZfaStore.patch` throws from `descriptor.applyPatch` when a patch value
      // has the wrong runtime type — reachable straight from decoded wire data.
      next = _store.patch<T>(_descriptor, key, patch);
    } on Object catch (error, stackTrace) {
      return Result<T, AppFailure>.err(
        _storageFailure(
          'patch failed',
          error,
          stackTrace,
          code: 'store.patch.invalid',
        ),
      );
    }
    if (next == null) {
      return Result<T, AppFailure>.err(
        AppFailure.notFound(
          message: 'No ${_descriptor.typeName} is stored under "$key"',
          code: 'store.missing',
        ),
      );
    }
    return Result<T, AppFailure>.ok(next);
  }

  /// Compares and swaps one entity with no suspension point in between.
  ///
  /// The read, [predicate], [next] and write run in one synchronous section,
  /// so no other task on this isolate can observe or change the row between
  /// the value [predicate] accepted and the write of [next]'s result. That is
  /// the whole atomicity an in-memory store can offer; a backend shared by
  /// several processes reaches the same guarantee with one conditional
  /// statement.
  ///
  /// The read is untracked on purpose: a conditional write performed inside a
  /// reactive node must not subscribe that node to the revision the write is
  /// about to bump, or its own write re-enters it.
  ///
  /// A key the descriptor cannot address answers code `store.cas.unsupported`
  /// (the same split [read] and [delete] make), while a throwing [predicate] or
  /// [next] answers `store.cas.invalid` — so an operator reading a failure can
  /// tell a bad key from a bad callback.
  @override
  Future<Result<T?, AppFailure>> compareAndSet(
    Object key,
    bool Function(T? current) predicate,
    T Function(T? current) next,
  ) async {
    final T? current;
    final String keyDigest;
    try {
      keyDigest = zfaPrincipalKeyDigest(_descriptor, key);
      current = zfaUntracked(() => _store.read<T>(_descriptor, key));
    } on Object catch (error, stackTrace) {
      return Result<T?, AppFailure>.err(
        _storageFailure(
          'compareAndSet failed',
          error,
          stackTrace,
          code: 'store.cas.unsupported',
        ),
      );
    }
    try {
      if (!predicate(current)) {
        return Result<T?, AppFailure>.ok(null);
      }
      final replacement = next(current);
      if (keyDigest !=
          zfaPrincipalKeyDigest(
            _descriptor,
            _descriptor.zfaPrincipalKeyOf(replacement),
          )) {
        return Result<T?, AppFailure>.err(
          AppFailure.storage(
            message:
                'compareAndSet under "$key" built a '
                '${_descriptor.typeName} keyed elsewhere',
            code: 'store.cas.key',
          ),
        );
      }
      _store.upsert<T>(_descriptor, replacement);
      return Result<T?, AppFailure>.ok(replacement);
    } on Object catch (error, stackTrace) {
      return Result<T?, AppFailure>.err(
        _storageFailure(
          'compareAndSet failed',
          error,
          stackTrace,
          code: 'store.cas.invalid',
        ),
      );
    }
  }

  @override
  Future<Result<bool, AppFailure>> delete(Object key) async {
    // Same boundary guarantee as [read]: an unaddressable key is a typed
    // failure, not a thrown digest.
    try {
      return Result<bool, AppFailure>.ok(_store.delete<T>(_descriptor, key));
    } on Object catch (error, stackTrace) {
      return Result<bool, AppFailure>.err(
        _storageFailure(
          'delete failed',
          error,
          stackTrace,
          code: 'store.delete.unsupported',
        ),
      );
    }
  }

  /// Stages [mutations] on the backing store and commits them as one change.
  ///
  /// The store's own [ZfaStore.batchResult] is the unit: a failed validation
  /// answers its `Err` with nothing applied, and a callback that throws is
  /// folded into an `Err` here. The store also folds a disposed-store or
  /// mid-commit failure into an `Err` (issue #671) instead of throwing, so a
  /// non-validation failure is mapped to this adapter's `StorageFailure` and a
  /// validation failure passes through untouched. A durable adapter persists
  /// [ZfaStoreMutation.entries] after the commit; this in-memory one has
  /// nothing to flush.
  @override
  Future<Result<ZfaStoreMutation, AppFailure>> batch(
    void Function(ZfaStoreBatch batch) mutations,
  ) async {
    try {
      final result = _store.batchResult(mutations);
      // The store folds dispose/mid-commit/callback failures into an `Err`
      // instead of throwing (issue #671); map a non-validation failure to the
      // adapter's `StorageFailure` and pass a validation failure through.
      if (result.isErr && result.errorOrNull is! BoundaryViolationFailure) {
        return Result<ZfaStoreMutation, AppFailure>.err(
          AppFailure.storage(
            message: 'batch failed: ${result.errorOrNull!.message}',
            code: 'store.batch.failed',
          ),
        );
      }
      return result;
    } on Object catch (error, stackTrace) {
      // Live, not dead: `batchResult` can throw while mapping an unprintable
      // callback error (AppFailure.from -> toString), and that must still
      // yield a StorageFailure, never a raw throw (the master-merge regression
      // test). Restored after 335e8eb wrongly removed it as "provably dead".
      return Result<ZfaStoreMutation, AppFailure>.err(
        _storageFailure(
          'batch failed',
          error,
          stackTrace,
          code: 'store.batch.failed',
        ),
      );
    }
  }

  @override
  ZfaQuery<T> query({ZorphyFilter<T>? where}) {
    final base = _store.query<T>(_descriptor);
    return where == null ? base : base.where(where);
  }

  @override
  Stream<List<T>> watch({ZorphyFilter<T>? where}) {
    late final StreamController<List<T>> controller;
    controller = StreamController<List<T>>(
      onListen: () {
        // watch() after dispose already closed this controller, and dispose()
        // closes every controller it registered: a late listener gets a done
        // stream, nothing to register.
        if (_disposed) return;
        void emit() => controller.add(query(where: where).all());
        _watches[controller] = _store.onChange(emit);
        emit();
      },
      onCancel: () {
        _watches.remove(controller)?.call();
        // A cancelled subscription is finished: close the controller so a
        // store listener this cancel failed to release cannot add to it.
        unawaited(controller.close());
      },
    );
    if (_disposed) {
      // Refuse after dispose: a watch registered now would be completed by
      // nobody, so it closes at once instead.
      unawaited(controller.close());
    } else {
      _watches[controller] = null;
    }
    return controller.stream;
  }

  /// A backpressured live view of [query]'s window (issue #345).
  ///
  /// The store's own [ZfaStore.watchQuery] does the scoped recomputation: the
  /// watch subscribes to the query's index/type scopes, so a mutation outside
  /// them never re-evaluates the window. This adapter adds the stream contract
  /// on top of it:
  ///
  /// * a paused subscription sets a single pending flag instead of buffering
  ///   one list per change; the flag is flushed once on resume;
  /// * [debounce] restarts a timer per window change, so a burst emits once;
  /// * a re-evaluation deep-equal to the last emission is dropped.
  ///
  /// The debounce is driven by a [ZfaEffect] observing the query's own watch,
  /// not by a store-wide listener: only a change of the watched window re-arms
  /// the timer, so a mutation outside the window cannot reset it. The effect
  /// and the watch are disposed when the subscription is cancelled (or the
  /// adapter is), and the controller is closed on cancel, so a cancelled
  /// stream leaves nothing subscribed and emits nothing — not from a late
  /// dispatcher snapshot and not from a zombie timer.
  @override
  Stream<List<T>> watchQuery(
    ZfaQuery<T> query, {
    Duration debounce = Duration.zero,
  }) {
    late final StreamController<List<T>> controller;
    ZfaWatch<List<T>>? watch;
    ZfaEffect? debounceEffect;
    Timer? timer;
    List<T>? last;
    var pending = false;
    var cancelled = false;
    var initialWindow = true;

    bool sameAsLast(List<T> next) {
      final previous = last;
      if (previous == null || previous.length != next.length) return false;
      for (var index = 0; index < next.length; index++) {
        if (previous[index] != next[index]) return false;
      }
      return true;
    }

    void emitValue(List<T> window) {
      timer?.cancel();
      timer = null;
      // A cancelled watch must not emit: the effect and the timer are disposed
      // in [detach], and a dispatcher snapshot that still reaches here has to
      // be refused rather than reading the detached watch (`watch!.value` on
      // null) or adding to a controller that was closed on cancel.
      if (cancelled || watch == null || controller.isClosed) return;
      if (controller.isPaused) {
        pending = true;
        return;
      }
      pending = false;
      if (sameAsLast(window)) return;
      last = window;
      controller.add(window);
    }

    void scheduleValue(List<T> window) {
      if (cancelled || watch == null || controller.isClosed) return;
      if (debounce == Duration.zero) {
        emitValue(window);
        return;
      }
      timer?.cancel();
      timer = Timer(debounce, () => emitValue(window));
    }

    void detach() {
      cancelled = true;
      timer?.cancel();
      timer = null;
      // Releasing the effect stops the debounce source and disposing the watch
      // stops the query recompute; both before the controller is closed by
      // [onCancel], so nothing can fire after this point.
      debounceEffect?.dispose();
      debounceEffect = null;
      watch?.dispose();
      watch = null;
    }

    controller = StreamController<List<T>>(
      onListen: () {
        // The controller is already closed when the adapter is disposed: the
        // constructor closes one built after dispose, and dispose() closes
        // every controller it registered. A late listener gets that done
        // stream; there is nothing to register and nothing to close again.
        if (_disposed) return;
        final liveWatch = _store.watchQuery(query);
        watch = liveWatch;
        _watches[controller] = detach;
        // The effect's first run emits the initial window immediately; every
        // later run reads the watch (subscribing the effect to it) and
        // debounces a change of the window. Reading [liveWatch] here — a
        // non-null local the effect owns — is what subscribes it, including
        // the debounced path where the emission itself is deferred.
        debounceEffect = ZfaEffect(liveWatch, () {
          final List<T> window = liveWatch.value;
          if (initialWindow) {
            initialWindow = false;
            emitValue(window);
          } else {
            scheduleValue(window);
          }
        });
      },
      onResume: () {
        if (!pending) return;
        final live = watch;
        if (live == null || cancelled || controller.isClosed) return;
        emitValue(live.value);
      },
      // Releasing the registration disposes the effect and the watch, and
      // closing the controller means a late emit from a dispatcher snapshot
      // after this cancel is refused instead of buffered on a stream nobody
      // listens to — and a pending debounce timer cannot become a zombie that
      // fires on the detached watch.
      onCancel: () {
        _watches.remove(controller)?.call();
        unawaited(controller.close());
      },
    );
    if (_disposed) {
      unawaited(controller.close());
    } else {
      _watches[controller] = null;
    }
    return controller.stream;
  }

  /// The live watch controllers and their store-listener `stop` callbacks, so
  /// [dispose] can complete them and release every listener: a listener
  /// awaiting the next update would otherwise wait forever on an adapter that
  /// is gone, and the store would keep one listener closure per watch.
  final Map<StreamController<List<T>>, void Function()?> _watches =
      <StreamController<List<T>>, void Function()?>{};

  bool _disposed = false;

  /// The in-memory adapter's store is already the loaded state, so [load] is
  /// [readAll]: every entity of [descriptor]'s type, typed as a [Result].
  @override
  Future<Result<List<T>, AppFailure>> load() => readAll();

  /// Completes every live [watch] stream and releases their controllers: an
  /// in-memory adapter owns no backing data (the [ZfaStore] owns it and
  /// outlives the adapter), but a watch listener would wait forever on an
  /// adapter that is gone. Calling it twice is fine.
  ///
  /// Closing a controller completes only when its done event is delivered: a
  /// paused subscription defers that forever, so the closes are bounded
  /// instead of awaited one by one, and each watch's store listener is
  /// stopped here (closing does not invoke `onCancel`).
  @override
  Future<void> dispose() async {
    _disposed = true;
    final watches = <StreamController<List<T>>>[..._watches.keys];
    for (final controller in watches) {
      _watches.remove(controller)?.call();
    }
    await Future.wait<void>(<Future<void>>[
      for (final controller in watches) controller.close(),
    ]).timeout(const Duration(seconds: 1), onTimeout: () => const <void>[]);
  }
}
