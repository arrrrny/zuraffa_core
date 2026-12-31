import 'dart:async';

import 'package:zorphy_annotation/zorphy_annotation.dart';

import '../../runtime/context/zfa_clock.dart';
import '../../runtime/failure/app_failure.dart';
import '../../runtime/failure/result.dart';
import '../../runtime/service/telemetry_instrumentation.dart';
import '../../runtime/signals/zfa_signals.dart';
import '../profile/zfa_profile_scope.dart';
import 'zfa_document.dart';
import 'zfa_index.dart';
import 'zfa_principal_key.dart';
import 'zfa_query.dart';
import 'zfa_store_access.dart';
import 'zfa_type_registry.dart';
import 'zfa_watch.dart';
export 'zfa_watch.dart';

part 'zfa_store_revisions.dart';
part 'zfa_store_indexes.dart';
part 'zfa_store_watches.dart';
part 'zfa_store_lifecycle.dart';
part 'zfa_store_batch.dart';
part 'zfa_store_mutation.dart';

/// A reactive, normalized entity store (ZFC-008).
///
/// The store holds entities of many types, each keyed by its principal key and
/// bucketed by [ZorphyEntityDescriptor.typeName] — *normalized*, so an entity
/// is stored exactly once and every reference resolves through its key. All
/// reflection-free: the store never inspects a runtime type, it resolves keys,
/// diffs, patches and wire codecs purely through the registered
/// [ZorphyEntityDescriptor] (AGENTS.md rule 1 — zero `dart:mirrors`).
///
/// ## Reactivity — three scopes, one graph
///
/// Every mutation bumps an owner-keyed [ZfaSignal] revision, at three scopes:
///
///  * the **store-wide** counter ([revision]), read by [read] / [readAll] and
///    exposed for cache keys and assertions;
///  * a **per-type** revision, read by [readAllScoped] / [watchAll] /
///    [watchQuery] — a change of one entity type no longer recomputes a reader
///    of another type;
///  * a **per-key** revision, read by [readScoped] / [watchDocument] — a patch
///    of one `Offer` no longer recomputes the detail screen bound to a
///    different `Offer` (ZFC-008 fan-out fix).
///
/// [read] and [readAll] keep the store-wide subscription on purpose: a reader
/// that does not opt into a narrower scope must not silently change behaviour
/// (this is an opt-in refinement). Opting in is [readScoped], [readAllScoped],
/// [watchDocument], [watchAll] and [watchQuery] — or [batch], which applies N
/// mutations and notifies each touched key once.
///
/// The store is the single owner of its reactive island: pass [owner] to keep
/// the store and every document/query derived from it on one GC root, or let it
/// mint a private one. [dispose] releases that island; a profile minted by
/// [forProfile] owns an island of its own, released by [closeProfile].
///
/// The implementation is spread across parts of this library (revisions,
/// indexes, watches, lifecycle and the staged batch); this file is the facade.
final class ZfaStore implements ZfaProfileScoped<ZfaStore>, ZfaStoreAccess {
  /// Creates a store over [registry], scoping its reactive island to [owner]
  /// (a private owner is minted when none is given).
  ZfaStore({
    required ZfaTypeRegistry registry,
    Object? owner,
    ZfaProfileScope profileScope = ZfaProfileScope.root,
    TelemetryInstrumentation? telemetry,
    ZfaClock clock = const ZfaSystemClock(),
  }) : this._(
         registry,
         owner ?? Object(),
         profileScope,
         <ZfaProfileScope, ZfaStore>{},
         true,
         telemetry,
         clock,
       );

  ZfaStore._(
    this._registry,
    Object owner,
    this._profileScope,
    this._profiles,
    this._isRoot,
    TelemetryInstrumentation? telemetry,
    ZfaClock clock,
  ) : _revisions = _StoreRevisions(owner, telemetry, clock) {
    // Every handle registers itself, root included: one scope is one store
    // whichever handle resolves it, so `forProfile(s)` and
    // `forProfile(other).forProfile(s)` answer the same instance over the
    // same data.
    _profiles[_profileScope] = this;
  }

  final ZfaTypeRegistry _registry;
  final ZfaProfileScope _profileScope;

  /// Whether this handle is the one that minted [_profiles].
  ///
  /// Only the root tears the whole cache down on [dispose]; a profile's
  /// dispose releases its own island and leaves the cache to the root.
  final bool _isRoot;

  /// The isolated stores handed out by [forProfile], one per namespace,
  /// shared by every handle of this store.
  ///
  /// A profile is a separate store (its own data, revisions and indexes), not
  /// a filtered view of this one: isolation cannot be undone by a key
  /// collision, and [closeProfile] tears a profile down as one unit.
  final Map<ZfaProfileScope, ZfaStore> _profiles;

  /// The revision counters, scoped signals and change listeners.
  final _StoreRevisions _revisions;

  /// The secondary-index handles and their maintenance.
  late final _StoreIndexes _indexes = _StoreIndexes(_revisions);

  /// The watch builders and scoped readers.
  late final _StoreWatches _watches = _StoreWatches(this);

  /// The profile cache and dispose path.
  late final _StoreLifecycle _lifecycle = _StoreLifecycle(this);

  bool _disposed = false;

  /// The registry this store resolves descriptors through.
  ZfaTypeRegistry get registry => _registry;

  /// The namespace this store is bound to (issue #345).
  @override
  ZfaProfileScope get profileScope => _profileScope;

  /// The isolated store for [scope], cached per scope (issue #345).
  ///
  /// The handle shares this store's [registry] and profile cache, but owns its
  /// own reactive island, entities, revisions and indexes: a browser profile's
  /// data never leaks into another profile's. One scope resolves to one store
  /// from every handle, so two paths to the same scope see the same records.
  /// Asking for the current scope answers this store. [closeProfile] tears one
  /// down and releases its island.
  @override
  ZfaStore forProfile(ZfaProfileScope scope) => _lifecycle.forProfile(scope);

  /// Releases the store cached for [scope] (issue #345).
  ///
  /// A handle still held afterwards reads empty and refuses mutations, exactly
  /// like any disposed store; the next [forProfile] mints a fresh one. Closing
  /// an unknown scope is a no-op.
  void closeProfile(ZfaProfileScope scope) => _lifecycle.closeProfile(scope);

  /// A monotonically increasing change counter, bumped by every mutation.
  ///
  /// Reactive nodes subscribe to this counter via [read] / [readAll]; it is
  /// exposed so a host can key derived caches off it or assert a mutation
  /// happened without diffing the whole store.

  @override
  int get revision => _revisions.revision;

  /// Number of live per-key revision signals (zuraffa_core#636 test seam).
  ///
  /// A deleted idle key must drop this to zero; a key with a live watcher must
  /// not. The pruning logic itself lives in `_StoreRevisions`.
  @visibleForTesting
  int get keyRevisionCount => _revisions.keyRevisionCount;

  /// Number of live per-index revision signals (zuraffa_core#636 test seam).
  @visibleForTesting
  int get indexRevisionCount => _revisions.indexRevisionCount;

  /// Number of live per-tuple revision signals (zuraffa_core#636 test seam).
  @visibleForTesting
  int get tupleRevisionCount => _revisions.tupleRevisionCount;

  /// Prunes every idle revision signal across all scopes and returns how many
  /// were released (zuraffa_core#636 test seam). A live watcher is never
  /// pruned; the delete path prunes the deleted key on its own.
  @visibleForTesting
  int pruneIdleScopes() => _revisions.pruneIdleScopes();

  /// Registers [listener] to run after every mutation that bumps [revision],
  /// returning a function that removes it again.
  ///
  /// The detachable subscription a live view needs ([ZfaStoreAdapter.watch]): a
  /// [ZfaEffect] re-runs on change but cannot be detached, so a cancelled watch
  /// would stay subscribed to the store forever. The remover is idempotent.
  /// Listeners run in registration order after the mutation's signal
  /// notifications, and the list is snapshotted per mutation, so a listener may
  /// add or remove listeners (itself included) without disturbing the current
  /// dispatch. A listener that throws is reported to the current zone and does
  /// not abort the remaining listeners: the mutation it observed has already
  /// been applied, so escaping from the mutating call would report a failure
  /// that did not happen.
  void Function() onChange(void Function() listener) =>
      _revisions.onChange(listener);

  /// Registers [listener] to run after every committed mutation with the
  /// `(typeName, principalKey, kind)` entries it touched, returning a function
  /// that removes it again.
  ///
  /// The typed companion of [onChange]: one report per committed mutation or
  /// batch, delivered after every scoped revision tick has landed (the S8
  /// drain-once boundary) and carrying no entity instances. A batch touching N
  /// keys is ONE report with N [ZfaStoreKeyRef]s. The remover is idempotent,
  /// and [dispose] clears every subscriber.
  void Function() onCommit(void Function(ZfaStoreCommit commit) listener) =>
      _revisions.onCommit(listener);

  /// Inserts or replaces [entity], keyed by its principal key, and notifies
  /// subscribers.

  @override
  void upsert<T extends ZorphyEntityBase<Object?>>(
    ZorphyEntityDescriptor<T> descriptor,
    T entity,
  ) {
    _ensureOpen();
    final key = descriptor.zfaPrincipalKeyOf(entity);
    _indexes.putRaw<T>(descriptor, key, entity);
    _revisions.notify(descriptor, key, ZfaStoreMutationKind.upsert);
  }

  /// Upserts [records] into the store by type name, resolving the registered
  /// CONCRETE descriptor for [typeName] and decoding every record through its
  /// strict `fromWire` before upserting — the concrete-aware seeding path
  /// (issue #558).
  ///
  /// The generated xray seam (`zfaXraySeedStoreJson`) seeds by entity type
  /// name only and previously upserted through the base-typed descriptor the
  /// registry hands out, which collapsed the concrete mapper to the base type
  /// (`'(Product) => String'` is not a subtype of
  /// `'(ZorphyEntityBase<Object?>) => Object?'`). This resolves the concrete
  /// descriptor and upserts with it, so the concrete codec is used without the
  /// caller naming a type parameter.
  ///
  /// Open-checked: a disposed store refuses the seed before any work, even when
  /// there is nothing to write.
  ///
  /// All-or-nothing twice over: every record is decoded and validated first, and
  /// the upserts are staged into ONE [batch] that validates the whole set and
  /// applies it as a single change — so a bad key in any record leaves the store
  /// exactly as it was, never partially populated (the same guarantee
  /// [InMemoryZfaStore.seedMocks] makes). A [typeName] with no registered entity
  /// descriptor and a record that fails strict decoding both raise a typed
  /// [AppFailure] and leave the store unchanged.
  ///
  /// Returns the number of records upserted.
  int seedFromWire(String typeName, List<Map<String, Object?>> records) {
    _ensureOpen();
    final descriptor = _registry.require(typeName);
    final entities = <ZorphyEntityBase<Object?>>[];
    var index = 0;
    for (final record in records) {
      final entity = descriptor
          .fromWire(record, mode: ZorphyWireMode.strict)
          .fold(
            (entity) => entity,
            (error) => throw AppFailure.boundaryViolation(
              message:
                  'Seed record $index for "$typeName" is not valid wire: $error',
              violations: error.violations,
              code: 'xray.store.seed',
            ),
          );
      entities.add(entity);
      index++;
    }
    batch((b) {
      for (final entity in entities) {
        b.upsert(descriptor, entity);
      }
    });
    return entities.length;
  }

  /// Reads the entity stored under [key] for [descriptor]'s type.
  ///
  /// Inside a [ZfaComputed] / [ZfaEffect] the read subscribes the node to the
  /// store-wide revision, so the node recomputes on the next mutation — of any
  /// type. Use [readScoped] to subscribe to this key alone.
  ///
  /// Throws `AppFailure` with code `key.unsupported` for a key the descriptor
  /// cannot address; use [readResult] to receive that failure as an `Err`
  /// instead.
  T? read<T extends ZorphyEntityBase<Object?>>(
    ZorphyEntityDescriptor<T> descriptor,
    Object key,
  ) {
    _revisions.revision;
    return _indexes.rawRead<T>(descriptor, key);
  }

  /// Reads the entity stored under [key] for [descriptor]'s type as a
  /// [Result], without throwing.
  ///
  /// The non-throwing twin of [read]: it takes the same store-wide revision
  /// subscription, and an unaddressable key — one the descriptor cannot encode
  /// to a principal key, such as a non-finite double or, on a composite
  /// descriptor, a non-map — answers `Err(AppFailure(code:
  /// 'key.unsupported'))` instead of throwing. A missing row answers
  /// `Ok(null)`, exactly as [read] answers `null`.
  Result<T?, AppFailure> readResult<T extends ZorphyEntityBase<Object?>>(
    ZorphyEntityDescriptor<T> descriptor,
    Object key,
  ) {
    _revisions.revision;
    return _indexes.rawReadResult<T>(descriptor, key);
  }

  /// Reads the entity stored under [key], subscribing the reading node to that
  /// key's revision only.
  ///
  /// This is the opt-in narrow read: a node that reads through it recomputes
  /// when *this* key changes and never for a sibling key or another type.
  ///
  /// Throws `AppFailure` with code `key.unsupported` for a key the descriptor
  /// cannot address; use [readScopedResult] to receive that failure as an
  /// `Err` instead.
  @override
  T? readScoped<T extends ZorphyEntityBase<Object?>>(
    ZorphyEntityDescriptor<T> descriptor,
    Object key,
  ) => _watches.readScoped<T>(descriptor, key);

  /// Reads the entity stored under [key], subscribing the reading node to that
  /// key's revision only, as a [Result].
  ///
  /// The non-throwing twin of [readScoped]: an unaddressable key answers
  /// `Err(AppFailure(code: 'key.unsupported'))` before subscribing anything,
  /// so the reading node is never left half-subscribed. A good key behaves
  /// exactly as [readScoped].
  Result<T?, AppFailure> readScopedResult<T extends ZorphyEntityBase<Object?>>(
    ZorphyEntityDescriptor<T> descriptor,
    Object key,
  ) => _watches.readScopedResult<T>(descriptor, key);

  /// Reads every entity of [descriptor]'s type as a growable list.
  ///
  /// Subscribes the reading node to the store-wide revision, as [read] does.
  /// Use [readAllScoped] to subscribe to this type alone.
  List<T> readAll<T extends ZorphyEntityBase<Object?>>(
    ZorphyEntityDescriptor<T> descriptor,
  ) {
    _revisions.revision;
    return _indexes.rawReadAll<T>(descriptor);
  }

  /// Reads every entity of [descriptor]'s type, subscribing the reading node to
  /// that type's revision only.
  ///
  /// Every bucket sharing the type's `typeName` is covered, so a mutation
  /// through a second descriptor of the same type still notifies the reader.
  List<T> readAllScoped<T extends ZorphyEntityBase<Object?>>(
    ZorphyEntityDescriptor<T> descriptor,
  ) => _watches.readAllScoped<T>(descriptor);

  /// A cancellable watch over the single entity stored under [key], recomputed
  /// only when that key changes.
  ///
  /// The watch is the push-style view of [readScoped]: reading its `value`
  /// inside a [ZfaComputed] / [ZfaEffect] subscribes that node, and a mutation
  /// of a sibling key or of another type never notifies it. [ZfaWatch.dispose]
  /// releases the effect behind it, so a screen that mints one watch per row can
  /// let each go when its row does instead of accumulating one live subscription
  /// per row for the owner's lifetime.
  ///
  /// Throws `AppFailure` with code `key.unsupported` for a key the descriptor
  /// cannot address; use [watchDocumentResult] to receive that failure as an
  /// `Err` instead.
  @override
  ZfaWatch<T?> watchDocument<T extends ZorphyEntityBase<Object?>>(
    ZorphyEntityDescriptor<T> descriptor,
    Object key,
  ) => _watches.watchDocument<T>(descriptor, key);

  /// A cancellable watch over the single entity stored under [key], answered as
  /// a [Result] before any subscription is made.
  ///
  /// The non-throwing twin of [watchDocument]: an unaddressable key answers
  /// `Err(AppFailure(code: 'key.unsupported'))` and mints no watch and no
  /// effect, so nothing can emit from a refused scope. A good key behaves
  /// exactly as [watchDocument].
  Result<ZfaWatch<T?>, AppFailure>
  watchDocumentResult<T extends ZorphyEntityBase<Object?>>(
    ZorphyEntityDescriptor<T> descriptor,
    Object key,
  ) => _watches.watchDocumentResult<T>(descriptor, key);

  /// A cancellable watch over every entity of [descriptor]'s type, recomputed
  /// only when that type changes.
  ZfaWatch<List<T>> watchAll<T extends ZorphyEntityBase<Object?>>(
    ZorphyEntityDescriptor<T> descriptor,
  ) => _watches.watchAll<T>(descriptor);

  /// A cancellable watch over [query]'s result, recomputed only when a change
  /// can alter that result.
  ///
  /// With a usable index the watch subscribes to the query's index scope (its
  /// exact tuple, or the index for a prefix/range plan) and to every candidate
  /// key: a mutation that touches none of those scopes does not re-evaluate
  /// it. Without one it falls back to the query's **type** scope, because a
  /// scan's result can change on any mutation of that type (ZFC-A2, #236).
  ZfaWatch<List<T>> watchQuery<T extends ZorphyEntityBase<Object?>>(
    ZfaQuery<T> query,
  ) => _watches.watchQuery<T>(query);

  /// A cancellable watch over a value derived from this store.
  ///
  /// [read] computes the current value once, untracked. [tracked] recomputes
  /// it inside the watch's effect, so it must read through the scoped store
  /// apis ([readScoped], [watchCandidates], …) and never the store-wide
  /// [revision] unless a store-wide subscription is what it wants. The
  /// aggregate watches of a [ZfaQuery] ([ZfaQuery.watchFirst],
  /// [ZfaQuery.watchCount], [ZfaQuery.watchExists]) are built on it.

  @override
  ZfaWatch<R> watchValue<R>(R Function() read, R Function() tracked) =>
      _watches.watchValue<R>(read, tracked);

  /// Subscribes the current reactive node to [descriptor]'s type revision.

  @override
  void subscribeType<T extends ZorphyEntityBase<Object?>>(
    ZorphyEntityDescriptor<T> descriptor,
  ) => _watches.subscribeType<T>(descriptor);

  /// The entities [plan] selects, lazily, without subscribing anything.
  ///
  /// The candidate source every read builds on: a scan walks the buckets of
  /// the plan's `typeName`, an index plan walks that index's candidate keys.
  /// [readCandidates] materializes it; a query's aggregates consume it
  /// without materializing a result list.

  @override
  Iterable<T> candidatesOf<T extends ZorphyEntityBase<Object?>>(
    ZfaQueryPlan<T> plan,
  ) => _watches.candidatesOf<T>(plan);

  /// The entities [plan] selects, without subscribing anything.
  List<T> readCandidates<T extends ZorphyEntityBase<Object?>>(
    ZfaQueryPlan<T> plan,
  ) => _watches.readCandidates<T>(plan);

  /// The entities [plan] selects, subscribing the current reactive node to the
  /// scopes a mutation of which can change that set: the plan's index scope and
  /// every candidate key.

  @override
  Iterable<T> watchCandidates<T extends ZorphyEntityBase<Object?>>(
    ZfaQueryPlan<T> plan,
  ) => _watches.watchCandidates<T>(plan);

  /// The entities [plan] selects, subscribing as [watchCandidates] does.

  @override
  List<T> watchPlan<T extends ZorphyEntityBase<Object?>>(
    ZfaQueryPlan<T> plan,
  ) => _watches.watchPlan<T>(plan);

  /// Applies [patch] to the entity stored under [key] and returns the result,
  /// or `null` when the type bucket or key is absent.

  @override
  T? patch<T extends ZorphyEntityBase<Object?>>(
    ZorphyEntityDescriptor<T> descriptor,
    Object key,
    ZorphyPatch<T> patch,
  ) {
    _ensureOpen();
    // zorphy W4: a no-op patch changes nothing, so it neither applies nor
    // notifies. Reading the row answers the same entity a full apply would.
    if (patch.isEmpty) return _indexes.rawRead<T>(descriptor, key);
    final next = _indexes.patchRaw<T>(descriptor, key, patch);
    if (next == null) return null;
    _revisions.notify(descriptor, key, ZfaStoreMutationKind.patch);
    return next;
  }

  /// Removes the entity stored under [key] and reports whether one was
  /// removed.

  @override
  bool delete<T extends ZorphyEntityBase<Object?>>(
    ZorphyEntityDescriptor<T> descriptor,
    Object key,
  ) {
    _ensureOpen();
    final removed = _indexes.deleteRaw<T>(descriptor, key);
    if (!removed) return false;
    _revisions.notify(descriptor, key, ZfaStoreMutationKind.delete);
    return true;
  }

  /// Applies [mutations] — N upserts, patches and deletes — as ONE change: each
  /// touched key is notified once, each touched type once, and the store-wide
  /// revision is bumped once.
  ///
  /// This is what a refresh pipeline uses when a parsed page lands hundreds of
  /// entities: without it every entity notifies, and every document and query
  /// bound to the store recomputes hundreds of times for one page.
  ///
  /// The batch is STAGED: [mutations] records operations and applies nothing.
  /// When it returns, [ZfaStoreBatch.commit] validates every operation and
  /// applies the whole set as one change. An exception thrown by [mutations]
  /// before it commits discards the staged operations and propagates unchanged
  /// — no write, no notification. A commit is final: when [mutations] committed
  /// the batch and then threw, the applied writes stay applied and the
  /// exception still propagates, because a rollback can no longer be claimed.
  /// A failed validation is thrown as the [AppFailure] the commit answers; use
  /// [batchResult] to fold it instead.
  ZfaStoreMutation batch(void Function(ZfaStoreBatch batch) mutations) =>
      ZfaStoreBatch._run(this, mutations);

  /// The [Result]-returning face of [batch]: a durable phase folds the outcome
  /// instead of catching.
  ///
  /// A failed validation answers `Err` carrying the
  /// `BoundaryViolationFailure` that names every rejected operation, and
  /// applies nothing. A callback that throws before it commits discards the
  /// staged operations and answers `Err` carrying the normalized failure; a
  /// throw after a commit still answers `Err`, but the committed writes stay
  /// applied.
  Result<ZfaStoreMutation, AppFailure> batchResult(
    void Function(ZfaStoreBatch batch) mutations,
  ) => ZfaStoreBatch._runResult(this, mutations);

  /// A typed query over [descriptor]'s type.
  ZfaQuery<T> query<T extends ZorphyEntityBase<Object?>>(
    ZorphyEntityDescriptor<T> descriptor,
  ) => ZfaQuery<T>(this, descriptor);

  /// Decodes a persisted wire [raw] map into a [T] through [descriptor]'s
  /// schema-migration seam (issue #44).
  ///
  /// When the payload's persisted `schemaVersion` is behind
  /// [ZorphyEntityDescriptor.schemaVersion] and the descriptor carries a
  /// [ZorphyEntityDescriptor.migrateWire] upcaster, [raw] is upgraded first.
  /// The upgraded map is stamped with the current `schemaVersion` before
  /// [ZorphyEntityDescriptor.fromWire] runs, so the boundary decodes it
  /// directly instead of migrating a second time — a second pass would read
  /// the already-migrated fields as absent and drop them.
  ///
  /// [mode] is forwarded unchanged to
  /// [ZorphyEntityDescriptor.fromWire]: the default
  /// [ZorphyWireMode.tolerant] is the transport policy (an additive unknown
  /// key from a newer peer is ignored), while a persistence adapter holding a
  /// stored row passes [ZorphyWireMode.strict] to reject contract drift. The
  /// migration above runs before either policy is applied (issue #223).
  ///
  /// A boundary failure is converted to a typed [AppFailure] carrying the
  /// field violations; a raw [TypeError]/[CastError] never crosses this seam
  /// (AGENTS.md rule 4).
  Result<T, AppFailure> decode<T extends ZorphyEntityBase<Object?>>(
    ZorphyEntityDescriptor<T> descriptor,
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
  }) {
    final current = descriptor.schemaVersion;
    final rawVersion = raw['schemaVersion'];
    // A non-int non-null `schemaVersion` is corrupt, not an older version:
    // fail closed here instead of coercing it to v1 and letting `migrateWire`
    // rewrite the record with `current` (issue #703).
    if (rawVersion != null && rawVersion is! int) {
      return Result<T, AppFailure>.err(
        AppFailure.boundaryViolation(
          message:
              'decode failed for ${descriptor.typeName}: /schemaVersion must '
              'be an int, got ${rawVersion.runtimeType}',
          violations: <FieldViolation>[
            FieldViolation(
              path: '/schemaVersion',
              expected: 'an int',
              actual: '${rawVersion.runtimeType}',
              code: 'invalid_schema_version',
            ),
          ],
        ),
      );
    }
    // `rawVersion` is null (omitted, means v1) or an int here.
    final fromVersion = rawVersion is int ? rawVersion : 1;
    final migrate = descriptor.migrateWire;
    var effective = raw;
    if (migrate != null && fromVersion < current) {
      try {
        effective = <String, Object?>{
          ...migrate(raw, fromVersion),
          'schemaVersion': current,
        };
      } on Object catch (error) {
        return Result<T, AppFailure>.err(
          AppFailure.boundaryViolation(
            message:
                'decode failed for ${descriptor.typeName}: '
                'migrateWire threw $error',
            violations: <FieldViolation>[],
          ),
        );
      }
    }
    return descriptor
        .fromWire(effective, mode: mode)
        .fold(
          (value) => Result<T, AppFailure>.ok(value),
          (error) => Result<T, AppFailure>.err(
            AppFailure.boundaryViolation(
              message: 'decode failed for ${descriptor.typeName}',
              violations: error.violations,
            ),
          ),
        );
  }

  /// A reactive handle to the single entity stored under [key], recomputed only
  /// when that key changes.
  ZfaDocument<T> document<T extends ZorphyEntityBase<Object?>>(
    ZorphyEntityDescriptor<T> descriptor,
    Object key,
  ) => ZfaDocument<T>(this, descriptor, key, _revisions.owner);

  /// Closes the store: the stored entities are dropped and every mutation
  /// ([upsert], [patch], [delete], [batch]) is refused with a [StateError].
  ///
  /// Closing publishes the emptied store one last time — the store-wide counter
  /// takes a single final bump and every live per-type / per-key scope is
  /// stamped with it — so a held [ZfaWatch], or any node subscribed to a scoped
  /// read, recomputes once and sees nothing. Publishing is what keeps a disposed
  /// store from retaining a dropped entity through a signal: a signal's cached
  /// value is cleared by notifying it, never by dropping the map that minted it,
  /// and the revision maps are dropped with the store object itself.
  ///
  /// Reads answer empty afterwards, and the counter stops changing because the
  /// next mutation is refused. The reactive island is released when the store's
  /// [owner] is collected, which a disposer reaches by dropping the store: the
  /// store is the island's only strong holder.
  ///
  /// Calling [dispose] twice is a no-op: the second call publishes nothing.
  void dispose() => _lifecycle.dispose();

  void _ensureOpen() {
    if (_disposed) {
      throw StateError('ZfaStore has been disposed');
    }
  }
}
