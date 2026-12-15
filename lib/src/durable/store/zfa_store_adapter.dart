import 'dart:async';

import 'package:zorphy_annotation/zorphy_annotation.dart';

import '../../runtime/failure/app_failure.dart';
import '../../runtime/failure/result.dart';
import '../../runtime/service/zfa_compute_pool.dart';
import 'zfa_query.dart';
import 'zfa_store.dart';

/// The single-entity operations a [ZfaStoreAdapter] can fail (ZFC-012).
///
/// [FaultInjectingStoreAdapter] queues faults per operation, so a fault armed
/// for [read] never leaks into [upsert] — a test can make exactly the call it
/// means to break fail.
enum ZfaStoreOp {
  /// A single-entity read.
  read,

  /// A whole-type read.
  readAll,

  /// A wire decode through the schema-migration seam.
  decode,

  /// An insert / replace.
  upsert,

  /// A patch application.
  patch,

  /// A delete.
  delete,

  /// An atomic compare-and-set.
  ///
  /// Appended after [delete] on purpose: [ZfaStoreOp] is public, so an external
  /// consumer may iterate or persist `values` by index, and inserting a member
  /// mid-enum renumbers every operation after it.
  compareAndSet,
}

/// The reflection-free `<Entity>MockData.single` seam (ZFC-012).
///
/// zorphy generates `<Entity>MockData` as a static namespace
/// (`single({int seed})`, `list({int count})`, `samplePatch()`). A tear-off of
/// `single` is passed here so the adapter can seed a store without ever naming
/// the generated class — the same explicit seam [ZfaTypeRegistry] uses, valid
/// under AOT where `dart:mirrors` does not exist (AGENTS.md rule 1).
typedef ZfaMockSeedBuilder<T> = T Function({int seed});

/// A typed, failure-carrying adapter over one entity type of a [ZfaStore]
/// (ZFC-012).
///
/// Every operation answers a [Result], never a raw exception: a missing entity
/// is an [Err] carrying [AppFailure.notFound], a malformed seed is an [Err]
/// carrying [AppFailure.storage]. A backing store that does not throw (the
/// in-memory one) still answers through this contract, so a consumer written
/// against the adapter — and a fault-injecting wrapper around it — is the same
/// code whether the entity lives in memory, on disk or behind a wire.
abstract interface class ZfaStoreAdapter<T extends ZorphyEntityBase<Object?>> {
  /// The descriptor every operation resolves keys, patches and codecs through.
  ZorphyEntityDescriptor<T> get descriptor;

  /// Reads the entity stored under [key]: [Ok] carrying the entity, or [Ok]
  /// carrying `null` when nothing is stored under it.
  Future<Result<T?, AppFailure>> read(Object key);

  /// Reads every entity of [descriptor]'s type.
  Future<Result<List<T>, AppFailure>> readAll();

  /// Decodes a persisted wire [raw] map into a [T] through [descriptor]'s
  /// schema-migration seam, upcasting a behind-version payload before
  /// `fromWire` (issue #44).
  ///
  /// A malformed payload answers an [Err] carrying an [AppFailure]; a raw
  /// exception never crosses the adapter boundary.
  ///
  /// [computePool] is the optional offload hook (issue #349): when given, the
  /// decode runs through [ZfaComputePool.run] instead of inline, so a Layer 3
  /// isolate pool keeps a large document off the UI isolate. The work is the
  /// same pure decode either way, and the synchronous provider
  /// ([InlineComputePool]) keeps a test deterministic. A `null` pool decodes
  /// inline, exactly as before.
  Future<Result<T, AppFailure>> decode(
    Map<String, Object?> raw, {
    ZfaComputePool? computePool,
  });

  /// Inserts or replaces [entity], keyed by its principal key.
  Future<Result<T, AppFailure>> upsert(T entity);

  /// Applies [patch] to the entity stored under [key].
  ///
  /// An absent [key] is an [Err] carrying an [NotFoundFailure] with code
  /// `store.missing`.
  Future<Result<T, AppFailure>> patch(Object key, ZorphyPatch<T> patch);

  /// Atomically replaces the entity stored under [key] when [predicate]
  /// accepts the current value.
  ///
  /// [predicate] receives the entity currently stored under [key] (`null` when
  /// nothing is) and decides whether the swap may happen; [next] then builds
  /// the replacement from that same current value. Both run inside one atomic
  /// section of the backing store: an in-memory adapter performs the read, the
  /// check and the write with no suspension point between them, and a durable
  /// backend reaches the same guarantee through the backend itself (one
  /// conditional statement), so two processes or isolates racing on one key
  /// can never both observe the same current value and both write.
  ///
  /// [next] must return an entity whose principal key is [key]; a replacement
  /// keyed elsewhere is refused (code `store.cas.key`) instead of written.
  ///
  /// Answers [Ok] carrying the stored replacement when the swap happened,
  /// [Ok] carrying `null` when [predicate] refused (nothing is written and
  /// [next] is not called), and [Err] carrying an [AppFailure] when the key
  /// cannot be addressed, [predicate] or [next] throws, or the backing store
  /// refuses the write. An unaddressable key answers code
  /// `store.cas.unsupported`; a throwing [predicate] or [next] answers
  /// `store.cas.invalid`.
  Future<Result<T?, AppFailure>> compareAndSet(
    Object key,
    bool Function(T? current) predicate,
    T Function(T? current) next,
  );

  /// Removes the entity stored under [key], reporting whether one was present.
  Future<Result<bool, AppFailure>> delete(Object key);

  /// Applies [mutations] as one unit over the backing store.
  ///
  /// The callback stages [ZfaStoreBatch] operations; nothing is written until
  /// the whole set validates, and a callback that throws discards it. The
  /// answer is the [ZfaStoreMutation] that lists every applied write, so a
  /// durable adapter persists exactly that set (and can flush it in one write)
  /// instead of re-deriving what changed.
  Future<Result<ZfaStoreMutation, AppFailure>> batch(
    void Function(ZfaStoreBatch batch) mutations,
  );

  /// A typed query over this adapter's entity type, filtered by [where] when
  /// one is given.
  ///
  /// The same query a consumer builds from [descriptor] on a [ZfaStore], so a
  /// caller holding only the interface can filter and order without naming a
  /// concrete adapter class.
  ZfaQuery<T> query({ZorphyFilter<T>? where});

  /// A live view of this adapter's entities, filtered by [where] when given.
  ///
  /// The stream emits the current matching list on listen and again after
  /// every mutation of the backing store. Cancelling the subscription stops
  /// the emissions and detaches from the store.
  ///
  /// **Noisy until the per-bucket signals land (A1, #149):** the kernel store
  /// has one global revision, so every mutation of *every* entity type wakes
  /// every watch. The emissions are always correct (a filtered re-read), just
  /// more frequent than the changed bucket requires.
  Stream<List<T>> watch({ZorphyFilter<T>? where});

  /// A reactive view of [query]'s result with backpressure (issue #345).
  ///
  /// Emits the current window on listen and re-evaluates after a mutation that
  /// can change it, but never outruns the consumer: while the subscription is
  /// paused, every change collapses into one pending re-evaluation delivered on
  /// resume, so a slow subscriber never buffers an unbounded queue of stale
  /// lists. [debounce] additionally folds a burst of changes inside the window
  /// into a single emission, and a re-evaluation equal to the last emission is
  /// dropped, so a mutation that does not change the window stays silent.
  ///
  /// [query] must be built against this adapter's backing store (as [query]
  /// builds it); cancelling the subscription detaches from the store.
  Stream<List<T>> watchQuery(
    ZfaQuery<T> query, {
    Duration debounce = Duration.zero,
  });

  /// Loads every entity of [descriptor]'s type.
  ///
  /// The async face of [readAll], typed like it: [Ok] carrying the entities,
  /// or [Err] carrying the [AppFailure] the backing store answered with.
  Future<Result<List<T>, AppFailure>> load();

  /// Releases the resources this adapter holds.
  ///
  /// Idempotent: a second call is a no-op. A caller must not use the adapter
  /// after it completes.
  Future<void> dispose();
}
