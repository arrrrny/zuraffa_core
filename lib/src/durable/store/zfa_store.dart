import 'dart:async';

import 'package:zorphy_annotation/zorphy_annotation.dart';

import '../../runtime/failure/app_failure.dart';
import '../../runtime/failure/result.dart';
import '../../runtime/signals/zfa_signals.dart';
import '../profile/zfa_profile_scope.dart';
import 'zfa_document.dart';
import 'zfa_index.dart';
import 'zfa_principal_key.dart';
import 'zfa_query.dart';
import 'zfa_type_registry.dart';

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
/// mint a private one. [dispose] releases that island.
final class ZfaStore {
  /// Creates a store over [registry], scoping its reactive island to [owner]
  /// (a private owner is minted when none is given).
  ZfaStore({
    required ZfaTypeRegistry registry,
    Object? owner,
    ZfaProfileScope profileScope = ZfaProfileScope.root,
  }) : this._(registry, owner ?? Object(), profileScope);

  ZfaStore._(this._registry, this._owner, this._profileScope)
    : _revision = ZfaSignal<int>(_owner, 0);

  final ZfaTypeRegistry _registry;
  final Object _owner;
  final ZfaProfileScope _profileScope;
  final ZfaSignal<int> _revision;

  /// The isolated stores handed out by [forProfile], one per namespace.
  ///
  /// A profile is a separate store (its own data, revisions and indexes), not
  /// a filtered view of this one: isolation cannot be undone by a key
  /// collision, and [closeProfile] tears a profile down as one unit.
  final Map<ZfaProfileScope, ZfaStore> _profiles =
      <ZfaProfileScope, ZfaStore>{};

  /// Detachable subscriptions to [revision], registered through [onChange].
  ///
  /// A separate list, not the signal graph: a [ZfaEffect] re-runs on change but
  /// has no detach, so a cancelled watch would stay subscribed forever.
  final List<void Function()> _changeListeners = <void Function()>[];

  /// Buckets are keyed by `(typeName, principal-key field name)`, not by
  /// [ZorphyEntityDescriptor.typeName] alone.
  ///
  /// Two descriptors can share a `typeName` (registration is last-write-wins)
  /// while declaring *different* principal-key fields. Bucketing by `typeName`
  /// alone would let their entities collide on the same key — one entity
  /// silently overwriting the other, and `read`/`patch`/`delete` resolving the
  /// wrong record. The principal-key field name is part of the bucket identity
  /// so each descriptor's entities live in their own space (ZFC-008).
  ///
  /// Within a bucket a row is keyed by [zfaPrincipalKeyDigest] — the canonical
  /// text of the key's wire form (#150), never the raw `Object`. A raw key
  /// compares by identity when it is a `List`/`Map`, so two equal composite keys
  /// built separately were two rows and a replica could never find the row the
  /// origin wrote. Keys are therefore *digested through the descriptor*:
  /// `read`/`patch`/`delete` accept the same `Object key` a caller passes to
  /// `upsert`, digest it identically, and a key that merely prints alike (`1`
  /// vs `'1'`) stays a different row.
  final Map<(String, String), Map<String, Object>> _data =
      <(String, String), Map<String, Object>>{};

  /// Per-`typeName` revisions, minted lazily by the first scoped read/watch of
  /// that type.
  ///
  /// A mutation notifies an entry only when one exists: minting a revision for
  /// every mutated type would keep one signal per type for the store's whole
  /// life for readers that never asked for type scoping.
  final Map<String, ZfaSignal<int>> _typeRevisions = <String, ZfaSignal<int>>{};

  /// Per-key revisions, keyed by the bucket identity plus the entity key, so a
  /// narrower bucket (a second descriptor sharing a `typeName` but keying on a
  /// different field) is never notified by the other's writes. Minted lazily by
  /// the first scoped read/watch of that key.
  final Map<(String, String, Object), ZfaSignal<int>> _keyRevisions =
      <(String, String, Object), ZfaSignal<int>>{};

  /// Indexes maintained per bucket, keyed by [_bucketKeyFor] (ZFC-A2, #236).
  ///
  /// A bucket with no declared index keeps no entry, so a descriptor that
  /// declares none costs nothing.
  final Map<(String, String), List<_MaintainedIndex>> _indexes =
      <(String, String), List<_MaintainedIndex>>{};

  /// Per-(bucket, index) revisions, minted lazily by a prefix/range watch: any
  /// tuple change of that index notifies them.
  final Map<(String, String, String), ZfaSignal<int>> _indexRevisions =
      <(String, String, String), ZfaSignal<int>>{};

  /// Per-(bucket, index, tuple) revisions, minted lazily by an equality watch:
  /// only a key entering or leaving THAT tuple notifies them, so a key moving
  /// between two tuples outside a query's candidate set wakes nothing.
  final Map<(String, String, String, String), ZfaSignal<int>> _tupleRevisions =
      <(String, String, String, String), ZfaSignal<int>>{};

  /// Index-map changes made by the mutation in flight, applied inside the
  /// mutation's own [zfaBatch] by [_flushIndexTouches] so no watcher can run
  /// between the write and its notification.
  final List<(String, String, String)> _pendingIndexTouches =
      <(String, String, String)>[];
  final List<(String, String, String, String)> _pendingTupleTouches =
      <(String, String, String, String)>[];

  bool _disposed = false;

  /// The registry this store resolves descriptors through.
  ZfaTypeRegistry get registry => _registry;

  /// The namespace this store is bound to (issue #345).
  ZfaProfileScope get profileScope => _profileScope;

  /// The isolated store for [scope], cached per scope (issue #345).
  ///
  /// The handle shares this store's [registry] and reactive island owner, but
  /// owns its own entities, revisions and indexes: a browser profile's data
  /// never leaks into another profile's. Asking for the current scope answers
  /// this store. [closeProfile] tears one down.
  ZfaStore forProfile(ZfaProfileScope scope) {
    _ensureOpen();
    if (scope == _profileScope) return this;
    final existing = _profiles[scope];
    if (existing != null) return existing;
    final created = ZfaStore._(_registry, _owner, scope);
    _profiles[scope] = created;
    return created;
  }

  /// Releases the store cached for [scope] (issue #345).
  ///
  /// A handle still held afterwards reads empty and refuses mutations, exactly
  /// like any disposed store; the next [forProfile] mints a fresh one. Closing
  /// an unknown scope is a no-op.
  void closeProfile(ZfaProfileScope scope) {
    _profiles.remove(scope)?.dispose();
  }

  /// A monotonically increasing change counter, bumped by every mutation.
  ///
  /// Reactive nodes subscribe to this counter via [read] / [readAll]; it is
  /// exposed so a host can key derived caches off it or assert a mutation
  /// happened without diffing the whole store.
  int get revision => _revision.value;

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
  void Function() onChange(void Function() listener) {
    _changeListeners.add(listener);
    return () {
      _changeListeners.remove(listener);
    };
  }

  /// Inserts or replaces [entity], keyed by its principal key, and notifies
  /// subscribers.
  void upsert<T extends ZorphyEntityBase>(
    ZorphyEntityDescriptor<T> descriptor,
    T entity,
  ) {
    _ensureOpen();
    final key = descriptor.zfaPrincipalKeyOf(entity);
    _putRaw<T>(descriptor, key, entity);
    _notify(_bucketKeyFor(descriptor), _storedKeyFor(descriptor, key));
  }

  /// Reads the entity stored under [key] for [descriptor]'s type.
  ///
  /// Inside a [ZfaComputed] / [ZfaEffect] the read subscribes the node to the
  /// store-wide revision, so the node recomputes on the next mutation — of any
  /// type. Use [readScoped] to subscribe to this key alone.
  T? read<T extends ZorphyEntityBase>(
    ZorphyEntityDescriptor<T> descriptor,
    Object key,
  ) {
    _revision.value;
    return _rawRead<T>(descriptor, key);
  }

  /// Reads the entity stored under [key], subscribing the reading node to that
  /// key's revision only.
  ///
  /// This is the opt-in narrow read: a node that reads through it recomputes
  /// when *this* key changes and never for a sibling key or another type.
  T? readScoped<T extends ZorphyEntityBase>(
    ZorphyEntityDescriptor<T> descriptor,
    Object key,
  ) {
    _keyRevisionFor(
      _bucketKeyFor(descriptor),
      _storedKeyFor(descriptor, key),
    ).value;
    return _rawRead<T>(descriptor, key);
  }

  /// Reads every entity of [descriptor]'s type as a growable list.
  ///
  /// Subscribes the reading node to the store-wide revision, as [read] does.
  /// Use [readAllScoped] to subscribe to this type alone.
  List<T> readAll<T extends ZorphyEntityBase>(
    ZorphyEntityDescriptor<T> descriptor,
  ) {
    _revision.value;
    return _rawReadAll<T>(descriptor);
  }

  /// Reads every entity of [descriptor]'s type, subscribing the reading node to
  /// that type's revision only.
  ///
  /// Every bucket sharing the type's `typeName` is covered, so a mutation
  /// through a second descriptor of the same type still notifies the reader.
  List<T> readAllScoped<T extends ZorphyEntityBase>(
    ZorphyEntityDescriptor<T> descriptor,
  ) {
    _typeRevisionFor(descriptor.typeName).value;
    return _rawReadAll<T>(descriptor);
  }

  /// A cancellable watch over the single entity stored under [key], recomputed
  /// only when that key changes.
  ///
  /// The watch is the push-style view of [readScoped]: reading its `value`
  /// inside a [ZfaComputed] / [ZfaEffect] subscribes that node, and a mutation
  /// of a sibling key or of another type never notifies it. [ZfaWatch.dispose]
  /// releases the effect behind it, so a screen that mints one watch per row can
  /// let each go when its row does instead of accumulating one live subscription
  /// per row for the owner's lifetime.
  ZfaWatch<T?> watchDocument<T extends ZorphyEntityBase>(
    ZorphyEntityDescriptor<T> descriptor,
    Object key,
  ) {
    _ensureOpen();
    final signal = ZfaSignal<T?>(_owner, _rawRead<T>(descriptor, key));
    final effect = ZfaEffect(_owner, () {
      signal.value = readScoped<T>(descriptor, key);
    });
    return ZfaWatch<T?>._(signal, effect);
  }

  /// A cancellable watch over every entity of [descriptor]'s type, recomputed
  /// only when that type changes.
  ZfaWatch<List<T>> watchAll<T extends ZorphyEntityBase>(
    ZorphyEntityDescriptor<T> descriptor,
  ) {
    _ensureOpen();
    final signal = ZfaSignal<List<T>>(_owner, _rawReadAll<T>(descriptor));
    final effect = ZfaEffect(_owner, () {
      signal.value = readAllScoped<T>(descriptor);
    });
    return ZfaWatch<List<T>>._(signal, effect);
  }

  /// A cancellable watch over [query]'s result, recomputed only when a change
  /// can alter that result.
  ///
  /// With a usable index the watch subscribes to the query's index scope (its
  /// exact tuple, or the index for a prefix/range plan) and to every candidate
  /// key: a mutation that touches none of those scopes does not re-evaluate
  /// it. Without one it falls back to the query's **type** scope, because a
  /// scan's result can change on any mutation of that type (ZFC-A2, #236).
  ZfaWatch<List<T>> watchQuery<T extends ZorphyEntityBase>(ZfaQuery<T> query) {
    _ensureOpen();
    final signal = ZfaSignal<List<T>>(_owner, query.allScoped());
    final effect = ZfaEffect(_owner, () {
      signal.value = query.watched();
    });
    return ZfaWatch<List<T>>._(signal, effect);
  }

  /// A cancellable watch over a value derived from this store.
  ///
  /// [read] computes the current value once, untracked. [tracked] recomputes
  /// it inside the watch's effect, so it must read through the scoped store
  /// apis ([readScoped], [watchCandidates], …) and never the store-wide
  /// [revision] unless a store-wide subscription is what it wants. The
  /// aggregate watches of a [ZfaQuery] ([ZfaQuery.watchFirst],
  /// [ZfaQuery.watchCount], [ZfaQuery.watchExists]) are built on it.
  ZfaWatch<R> watchValue<R>(R Function() read, R Function() tracked) {
    _ensureOpen();
    final signal = ZfaSignal<R>(_owner, zfaUntracked(read));
    final effect = ZfaEffect(_owner, () {
      signal.value = tracked();
    });
    return ZfaWatch<R>._(signal, effect);
  }

  /// Subscribes the current reactive node to [descriptor]'s type revision.
  void subscribeType<T extends ZorphyEntityBase>(
    ZorphyEntityDescriptor<T> descriptor,
  ) {
    _typeRevisionFor(descriptor.typeName).value;
  }

  /// The entities [plan] selects, lazily, without subscribing anything.
  ///
  /// The candidate source every read builds on: a scan walks the buckets of
  /// the plan's `typeName`, an index plan walks that index's candidate keys.
  /// [readCandidates] materializes it; a query's aggregates consume it
  /// without materializing a result list.
  Iterable<T> candidatesOf<T extends ZorphyEntityBase>(ZfaQueryPlan<T> plan) {
    if (plan.isScan) {
      final typeName = plan.descriptor.typeName;
      return _data.entries
          .where((entry) => entry.key.$1 == typeName)
          .expand((entry) => entry.value.values)
          .whereType<T>();
    }
    final rows = _data[_bucketKeyFor(plan.descriptor)];
    if (rows == null) return <T>[];
    return _candidateKeys(plan).map((key) => rows[key]).whereType<T>();
  }

  /// The entities [plan] selects, without subscribing anything.
  List<T> readCandidates<T extends ZorphyEntityBase>(ZfaQueryPlan<T> plan) =>
      candidatesOf<T>(plan).toList(growable: true);

  /// The entities [plan] selects, subscribing the current reactive node to the
  /// scopes a mutation of which can change that set: the plan's index scope and
  /// every candidate key.
  Iterable<T> watchCandidates<T extends ZorphyEntityBase>(
    ZfaQueryPlan<T> plan,
  ) {
    final descriptor = plan.descriptor;
    final bucket = _bucketKeyFor(descriptor);
    if (plan.isScan) {
      _typeRevisionFor(descriptor.typeName).value;
      return candidatesOf<T>(plan);
    }
    final index = plan.index!;
    if (plan.kind == ZfaIndexPlanKind.equality) {
      _tupleRevisionFor(
        bucket,
        index.name,
        zfaIndexTupleKey(plan.values),
      ).value;
    } else {
      _indexRevisionFor(bucket, index.name).value;
    }
    for (final key in _candidateKeys(plan)) {
      _keyRevisionFor(bucket, key).value;
    }
    return candidatesOf<T>(plan);
  }

  /// The entities [plan] selects, subscribing as [watchCandidates] does.
  List<T> watchPlan<T extends ZorphyEntityBase>(ZfaQueryPlan<T> plan) =>
      watchCandidates<T>(plan).toList(growable: true);

  /// Applies [patch] to the entity stored under [key] and returns the result,
  /// or `null` when the type bucket or key is absent.
  T? patch<T extends ZorphyEntityBase>(
    ZorphyEntityDescriptor<T> descriptor,
    Object key,
    ZorphyPatch<T> patch,
  ) {
    _ensureOpen();
    // zorphy W4: a no-op patch changes nothing, so it neither applies nor
    // notifies. Reading the row answers the same entity a full apply would.
    if (patch.isEmpty) return _rawRead<T>(descriptor, key);
    final next = _patchRaw<T>(descriptor, key, patch);
    if (next == null) return null;
    _notify(_bucketKeyFor(descriptor), _storedKeyFor(descriptor, key));
    return next;
  }

  /// Removes the entity stored under [key] and reports whether one was
  /// removed.
  bool delete<T extends ZorphyEntityBase>(
    ZorphyEntityDescriptor<T> descriptor,
    Object key,
  ) {
    _ensureOpen();
    final removed = _deleteRaw<T>(descriptor, key);
    if (!removed) return false;
    _notify(_bucketKeyFor(descriptor), _storedKeyFor(descriptor, key));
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
  ZfaStoreMutation batch(void Function(ZfaStoreBatch batch) mutations) {
    _ensureOpen();
    final batch = ZfaStoreBatch._(this);
    try {
      mutations(batch);
    } on Object catch (error, stackTrace) {
      // A commit is final: once the callback committed, discarding is a no-op
      // and the writes it applied cannot be rolled back here.
      batch._discard();
      Error.throwWithStackTrace(error, stackTrace);
    }
    return (batch._committed ?? batch.commit()).fold(
      (mutation) => mutation,
      (failure) => throw failure,
    );
  }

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
  ) {
    _ensureOpen();
    final batch = ZfaStoreBatch._(this);
    try {
      mutations(batch);
    } on Object catch (error, stackTrace) {
      // A commit is final: once the callback committed, discarding is a no-op
      // and the writes it applied cannot be rolled back here.
      batch._discard();
      return Result<ZfaStoreMutation, AppFailure>.err(
        AppFailure.from(error, stackTrace),
      );
    }
    return batch._committed ?? batch.commit();
  }

  /// A typed query over [descriptor]'s type.
  ZfaQuery<T> query<T extends ZorphyEntityBase>(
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
  Result<T, AppFailure> decode<T extends ZorphyEntityBase>(
    ZorphyEntityDescriptor<T> descriptor,
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
  }) {
    final current = descriptor.schemaVersion;
    final rawVersion = raw['schemaVersion'];
    // A non-int `schemaVersion` is treated as v1 here; the generated fromWire
    // still raises a field violation for it, so decode surfaces a typed
    // AppFailure rather than passing garbage silently.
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
  ZfaDocument<T> document<T extends ZorphyEntityBase>(
    ZorphyEntityDescriptor<T> descriptor,
    Object key,
  ) => ZfaDocument<T>(this, descriptor, key, _owner);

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
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    for (final profile in _profiles.values.toList(growable: false)) {
      profile.dispose();
    }
    _profiles.clear();
    _data.clear();
    _indexes.clear();
    final next = zfaUntracked(() => _revision.value) + 1;
    zfaBatch(() {
      for (final signal in _typeRevisions.values) {
        signal.value = next;
      }
      for (final signal in _keyRevisions.values) {
        signal.value = next;
      }
      for (final signal in _indexRevisions.values) {
        signal.value = next;
      }
      for (final signal in _tupleRevisions.values) {
        signal.value = next;
      }
      _revision.value = next;
    });
    // The published revisions have done their job: drop the map entries and
    // the change listeners so a disposed store retains neither a signal per
    // scope nor a listener closure per subscriber.
    _typeRevisions.clear();
    _keyRevisions.clear();
    _indexRevisions.clear();
    _tupleRevisions.clear();
    _changeListeners.clear();
  }

  /// The bucket identity for [descriptor]: its `typeName` paired with the name
  /// of its principal-key field, so two descriptors that share a `typeName` but
  /// key on different fields never collide (see [_data]).
  (String, String) _bucketKeyFor(ZorphyEntityDescriptor descriptor) =>
      (descriptor.typeName, descriptor.zfaPrincipalKeyField.name);

  /// The storage identity for [key] under [descriptor]: the canonical digest of
  /// its principal key (issue #150).
  ///
  /// A composite principal key is identified by its wire form, never by Dart
  /// object identity, so two key values that encode the same principal address
  /// the same row and a bucket never grows a second one for it.
  String _storedKeyFor(ZorphyEntityDescriptor descriptor, Object key) =>
      zfaPrincipalKeyDigest(descriptor, key);

  /// The per-key revision for [key] inside [bucket], minted on first use.
  ///
  /// The mint baseline is the literal `0`, never [revision]: a scoped read mints
  /// its tick from inside a tracked node, and reading the store-wide counter
  /// there would subscribe that node to it — reinstating exactly the fan-out
  /// this scope exists to remove. `0` is safe because every notification stamps
  /// `revision + 1`, which is always greater than `0`.
  ZfaSignal<int> _keyRevisionFor((String, String) bucket, Object key) =>
      _keyRevisions.putIfAbsent((
        bucket.$1,
        bucket.$2,
        key,
      ), () => ZfaSignal<int>(_owner, 0));

  /// The per-type revision for [typeName], minted on first use (the same `0`
  /// baseline, and for the same reason, as [_keyRevisionFor]).
  ZfaSignal<int> _typeRevisionFor(String typeName) =>
      _typeRevisions.putIfAbsent(typeName, () => ZfaSignal<int>(_owner, 0));

  /// Runs every [onChange] listener after a mutation's signal notifications.
  ///
  /// The list is snapshotted per mutation, so a listener may add or remove
  /// listeners (itself included) without disturbing the current dispatch, and a
  /// listener that throws is reported to the current zone rather than escaping:
  /// the mutation it observed has already been applied, so failing the mutating
  /// call would report a failure that did not happen.
  ///
  /// Each listener runs through [zfaUntracked]: it is an observer, not part of
  /// the node that happens to be processing. That also gives its writes the
  /// right provenance — a listener mutating the store while an effect's own
  /// write is being dispatched is a nested writer, so the effect is re-queued
  /// for it instead of being mistaken for the effect's own self-write (#271).
  void _dispatchChangeListeners() {
    if (_changeListeners.isEmpty) return;
    for (final listener in List<void Function()>.of(_changeListeners)) {
      try {
        zfaUntracked(listener);
      } on Object catch (error, stackTrace) {
        Zone.current.handleUncaughtError(error, stackTrace);
      }
    }
  }

  /// Reads [key] without subscribing to anything — the seam every scoped
  /// subscription builds on.
  T? _rawRead<T extends ZorphyEntityBase>(
    ZorphyEntityDescriptor<T> descriptor,
    Object key,
  ) {
    final bucket = _data[_bucketKeyFor(descriptor)];
    if (bucket == null) return null;
    return bucket[_storedKeyFor(descriptor, key)] as T?;
  }

  /// Reads every entity of [descriptor]'s type without subscribing.
  List<T> _rawReadAll<T extends ZorphyEntityBase>(
    ZorphyEntityDescriptor<T> descriptor,
  ) {
    final typeName = descriptor.typeName;
    final out = <T>[];
    for (final entry in _data.entries) {
      if (entry.key.$1 != typeName) continue;
      out.addAll(entry.value.values.whereType<T>());
    }
    return out;
  }

  void _putRaw<T extends ZorphyEntityBase>(
    ZorphyEntityDescriptor<T> descriptor,
    Object key,
    T entity, {
    List<_MaintainedIndex>? indexes,
  }) {
    final bucketKey = _bucketKeyFor(descriptor);
    final handles = indexes ?? _indexesFor<T>(descriptor);
    final bucket = _data.putIfAbsent(bucketKey, () => <String, Object>{});
    final storedKey = _storedKeyFor(descriptor, key);
    final previous = bucket[storedKey] as T?;
    // Canonicalize (and so validate) the tuples index maintenance below will
    // read BEFORE the row lands: a refused value kind must be a no-op, not a
    // write that never notifies (see [_prepareIndexUpdates]). The updates carry
    // the canonical texts, so maintenance does not recompute them.
    final updates = _prepareIndexUpdates(handles, previous, entity);
    bucket[storedKey] = entity;
    _recordIndexChanges(bucketKey, updates, storedKey);
  }

  T? _patchRaw<T extends ZorphyEntityBase>(
    ZorphyEntityDescriptor<T> descriptor,
    Object key,
    ZorphyPatch<T> patch, {
    List<_MaintainedIndex>? indexes,
  }) {
    final bucketKey = _bucketKeyFor(descriptor);
    final bucket = _data[bucketKey];
    if (bucket == null) return null;
    final storedKey = _storedKeyFor(descriptor, key);
    final current = bucket[storedKey] as T?;
    if (current == null) return null;
    // A no-op patch leaves the row, its indexes and the revision untouched.
    if (patch.isEmpty) return current;
    final handles = indexes ?? _indexesFor<T>(descriptor);
    final next = descriptor.applyPatch(current, patch);
    final updates = _prepareIndexUpdates(
      handles,
      current,
      next,
      changedPaths: patch.changedPaths,
    );
    bucket[storedKey] = next;
    _recordPatchedIndexes(bucketKey, updates, storedKey);
    return next;
  }

  bool _deleteRaw<T extends ZorphyEntityBase>(
    ZorphyEntityDescriptor<T> descriptor,
    Object key, {
    List<_MaintainedIndex>? indexes,
  }) {
    final bucketKey = _bucketKeyFor(descriptor);
    final bucket = _data[bucketKey];
    if (bucket == null) return false;
    final storedKey = _storedKeyFor(descriptor, key);
    final removed = bucket[storedKey] as T?;
    if (removed == null) return false;
    final handles = indexes ?? _indexesFor<T>(descriptor);
    bucket.remove(storedKey);
    _forgetIndexChanges(bucketKey, handles, storedKey, removed);
    return true;
  }

  /// The indexes maintained for [descriptor]'s bucket, created from the
  /// descriptor's declarations on first use and reconciled with them on every
  /// use.
  ///
  /// A bucket whose descriptor declares none keeps no entry, so a later
  /// descriptor (a registry hot-swap) that does declare indexes still finds the
  /// stored rows and populates from them. A hot-swap that CHANGES the declared
  /// set rebuilds the handles and repopulates from [_data], because a stale
  /// handle list would leave [_indexHandle] with no matching entry.
  List<_MaintainedIndex> _indexesFor<T extends ZorphyEntityBase>(
    ZorphyEntityDescriptor<T> descriptor,
  ) {
    final bucketKey = _bucketKeyFor(descriptor);
    final declaredIndexes = descriptor.indexes;
    final existing = _indexes[bucketKey];
    // Compare the declared NAMES against the maintained handles before
    // building any: an unchanged set is the common path (every indexed query
    // and every mutation), and a fresh handle list would be pure allocation.
    if (existing != null && _sameIndexes(existing, declaredIndexes)) {
      return existing;
    }
    final declared = <_MaintainedIndex>[
      for (final index in declaredIndexes) _MaintainedIndex.of<T>(index),
    ];
    if (declared.isEmpty) {
      _indexes.remove(bucketKey);
      return declared;
    }
    final rows = _data[bucketKey];
    if (rows != null) {
      for (final row in rows.entries) {
        for (final handle in declared) {
          handle.record(row.value as ZorphyEntityBase, row.key);
        }
      }
    }
    _indexes[bucketKey] = declared;
    return declared;
  }

  /// Whether [existing] maintains exactly the indexes [declared] declares, in
  /// order.
  bool _sameIndexes<T extends ZorphyEntityBase>(
    List<_MaintainedIndex> existing,
    List<ZfaStoreIndex<T>> declared,
  ) {
    if (existing.length != declared.length) return false;
    for (var i = 0; i < existing.length; i++) {
      if (existing[i].name != declared[i].name) return false;
    }
    return true;
  }

  /// Canonicalizes the tuples index maintenance will touch, before a write.
  ///
  /// [zfaCanonicalKeyText] refuses a value kind with no canonical form (an
  /// opaque object, bytes, a non-finite double) with a typed [AppFailure], and
  /// index maintenance runs AFTER the bucket write: without this check a
  /// refused value leaves the row stored, the mutation never reaches
  /// [_notify], and the caller is told the write failed although it landed.
  /// Reading the tuples first makes the refusal a no-op. The returned updates
  /// carry the canonical texts (and [next]'s component values), so
  /// [_recordIndexChanges] and [_recordPatchedIndexes] never recompute them.
  /// [changedPaths] narrows the check to the indexes a patch can move,
  /// mirroring [_recordPatchedIndexes].
  List<_IndexUpdate> _prepareIndexUpdates(
    List<_MaintainedIndex> indexes,
    ZorphyEntityBase? previous,
    ZorphyEntityBase next, {
    Set<String>? changedPaths,
  }) {
    final updates = <_IndexUpdate>[];
    for (final index in indexes) {
      if (changedPaths != null &&
          index.paths.intersection(changedPaths).isEmpty) {
        continue;
      }
      final nextValues = index.valuesOf(next);
      final previousTuple = previous == null
          ? null
          : zfaIndexTupleKey(index.valuesOf(previous));
      updates.add(
        _IndexUpdate(
          index,
          previousTuple,
          zfaIndexTupleKey(nextValues),
          nextValues,
        ),
      );
    }
    return updates;
  }

  /// Updates every index after [next] replaced [previous] under [storedKey].
  void _recordIndexChanges(
    (String, String) bucket,
    List<_IndexUpdate> updates,
    String storedKey,
  ) {
    for (final update in updates) {
      final previousTuple = update.previousTuple;
      if (previousTuple != null) {
        if (previousTuple == update.nextTuple) continue;
        final removed = update.index.forgetTuple(previousTuple, storedKey);
        if (removed != null) _touchIndex(bucket, update.index.name, removed);
      }
      final added = update.index.recordTuple(
        update.nextTuple,
        update.nextValues,
        storedKey,
      );
      if (added != null) _touchIndex(bucket, update.index.name, added);
    }
  }

  /// Updates only the indexes [changedPaths] touches after a patch.
  void _recordPatchedIndexes(
    (String, String) bucket,
    List<_IndexUpdate> updates,
    String storedKey,
  ) {
    for (final update in updates) {
      if (update.previousTuple == update.nextTuple) continue;
      final removed = update.index.forgetTuple(
        update.previousTuple!,
        storedKey,
      );
      if (removed != null) _touchIndex(bucket, update.index.name, removed);
      final added = update.index.recordTuple(
        update.nextTuple,
        update.nextValues,
        storedKey,
      );
      if (added != null) _touchIndex(bucket, update.index.name, added);
    }
  }

  /// Removes [removed] from every index.
  void _forgetIndexChanges(
    (String, String) bucket,
    List<_MaintainedIndex> indexes,
    String storedKey,
    ZorphyEntityBase removed,
  ) {
    for (final index in indexes) {
      final tuple = index.forget(removed, storedKey);
      if (tuple != null) _touchIndex(bucket, index.name, tuple);
    }
  }

  /// Queues a tuple change for the mutation's signal batch.
  void _touchIndex((String, String) bucket, String indexName, String tuple) {
    _pendingIndexTouches.add((bucket.$1, bucket.$2, indexName));
    _pendingTupleTouches.add((bucket.$1, bucket.$2, indexName, tuple));
  }

  /// Stamps every queued index change with [revision].
  void _flushIndexTouches(int revision) {
    for (final scope in _pendingIndexTouches) {
      _indexRevisions[scope]?.value = revision;
    }
    for (final scope in _pendingTupleTouches) {
      _tupleRevisions[scope]?.value = revision;
    }
    _pendingIndexTouches.clear();
    _pendingTupleTouches.clear();
  }

  /// Drops index touches queued by a mutation that never reached [_notify].
  ///
  /// A batch applies its operations before notifying them; when one throws
  /// mid-apply, the writes before it stay applied but the batch never
  /// publishes. Leaving their touches queued would let the NEXT successful
  /// mutation flush them, notifying scopes of a change this batch never
  /// announced.
  void _discardIndexTouches() {
    _pendingIndexTouches.clear();
    _pendingTupleTouches.clear();
  }

  /// The index handle [plan] names, resolved against the maintained indexes.
  _MaintainedIndex _indexHandle<T extends ZorphyEntityBase>(
    ZfaQueryPlan<T> plan,
  ) =>
      _indexesFor<T>(plan.descriptor)
          .firstWhere((index) => index.name == plan.index!.name);

  /// The stored keys [plan]'s index constraint selects.
  Set<String> _candidateKeys<T extends ZorphyEntityBase>(ZfaQueryPlan<T> plan) {
    final handle = _indexHandle(plan);
    return switch (plan.kind!) {
      ZfaIndexPlanKind.equality => handle.exact(plan.values),
      ZfaIndexPlanKind.prefix => handle.prefix(plan.values),
      ZfaIndexPlanKind.range => handle.range(plan.acceptsRangeValue),
    };
  }

  /// The per-index revision for [bucket]'s [indexName], minted on first use
  /// (the same `0` baseline and reason as [_keyRevisionFor]).
  ZfaSignal<int> _indexRevisionFor((String, String) bucket, String indexName) =>
      _indexRevisions.putIfAbsent((
        bucket.$1,
        bucket.$2,
        indexName,
      ), () => ZfaSignal<int>(_owner, 0));

  /// The per-tuple revision for [tuple] of [indexName], minted on first use.
  ZfaSignal<int> _tupleRevisionFor(
    (String, String) bucket,
    String indexName,
    String tuple,
  ) => _tupleRevisions.putIfAbsent((
    bucket.$1,
    bucket.$2,
    indexName,
    tuple,
  ), () => ZfaSignal<int>(_owner, 0));

  /// Notifies [key]'s revision, its type's revision and the store-wide counter,
  /// stamping each with the revision value the mutation produced.
  ///
  /// All three writes ride ONE [zfaBatch], so every scoped tick lands before any
  /// subscriber runs. That ordering is load-bearing twice over: a store-wide
  /// subscriber that throws can no longer abort the drain between the revision
  /// bump and the scoped stamps — which left a watch holding its previous value
  /// although the entity was already stored — and a node that reads both a
  /// store-wide and a scoped read now recomputes once per mutation instead of
  /// once on the stale signal value and again on the fresh one.
  void _notify((String, String) bucket, Object key) {
    // Untracked: a mutation performed inside a reactive node (an effect that
    // writes to the store) must not subscribe that node to the very revision
    // it is about to bump, or its own write re-enters it forever (#271).
    final next = zfaUntracked(() => _revision.value) + 1;
    zfaBatch(() {
      _touchType(bucket.$1, next);
      _touchKey((bucket.$1, bucket.$2, key), next);
      _flushIndexTouches(next);
      _revision.value = next;
    });
    _dispatchChangeListeners();
  }

  void _touchType(String typeName, int revision) {
    final signal = _typeRevisions[typeName];
    if (signal != null) signal.value = revision;
  }

  void _touchKey((String, String, Object) key, int revision) {
    final signal = _keyRevisions[key];
    if (signal != null) signal.value = revision;
  }

  void _ensureOpen() {
    if (_disposed) {
      throw StateError('ZfaStore has been disposed');
    }
  }
}

/// A cancellable push-style view over one scope of a [ZfaStore] (ZFC-008).
///
/// [value] is the scope's current reading, republished whenever that scope
/// changes — a key for [ZfaStore.watchDocument], a `typeName` for
/// [ZfaStore.watchAll] / [ZfaStore.watchQuery]. Unlike a raw [ZfaSignal] the
/// watch can be released: [dispose] detaches the effect behind it, so a caller
/// that mints watches per resource (one per list row) keeps the store's reactive
/// graph from growing one live effect per resource for the owner's lifetime.
///
/// A released watch holds its last value and never changes again; a store
/// [ZfaStore.dispose] publishes the emptied store to every live watch, so a
/// watch that outlives its store sees `null` / an empty list rather than the
/// entities the store dropped.
final class ZfaWatch<T> {
  ZfaWatch._(this._signal, this._effect);

  final ZfaSignal<T> _signal;
  final ZfaEffect _effect;

  /// The scope's current value. Reading it inside a [ZfaComputed] /
  /// [ZfaEffect] subscribes that node to this watch's signal.
  T get value => _signal.value;

  /// Whether [dispose] has released this watch.
  bool get isDisposed => _effect.isDisposed;

  /// Releases the watch: no later mutation of its scope re-runs it, and the last
  /// value it published is held unchanged. Idempotent.
  void dispose() => _effect.dispose();
}

/// One change unit over a [ZfaStore] — the writes [ZfaStore.batch] collects.
///
/// A batch is minted by [ZfaStore.batch] / [ZfaStore.batchResult] and STAGES
/// every write: [upsert], [patch] and [delete] record an operation and touch
/// neither the store's data nor its reactive graph. [commit] validates the
/// whole set and applies it as one change; a callback that throws before it
/// commits leaves the batch uncommitted, so nothing is applied, while a commit
/// is final and a throw after one leaves its writes applied. Writing through a
/// settled batch throws a [StateError].
final class ZfaStoreBatch {
  ZfaStoreBatch._(this._store);

  final ZfaStore _store;
  final List<_ZfaStoreOperation> _operations = <_ZfaStoreOperation>[];
  final Map<(String, String, String), ZorphyEntityBase?> _staged =
      <(String, String, String), ZorphyEntityBase?>{};
  final Set<(String, String)> _buckets = <(String, String)>{};
  final Set<(String, String, Object)> _keys = <(String, String, Object)>{};
  Result<ZfaStoreMutation, AppFailure>? _committed;
  bool _settled = false;

  /// Stages an insert or replace of [entity].
  void upsert<T extends ZorphyEntityBase>(
    ZorphyEntityDescriptor<T> descriptor,
    T entity,
  ) {
    _ensureOpen();
    _store._ensureOpen();
    _stage(
      _ZfaStoreOperation.upsert(
        descriptor,
        descriptor.zfaPrincipalKeyOf(entity),
        entity,
        _store._indexesFor<T>(descriptor),
      ),
    );
  }

  /// Stages [patch] against the entity under [key], answering the patched
  /// entity or `null` when this batch's staged view holds none (nothing is
  /// staged for a miss).
  ///
  /// The staged view is the store's current content with every earlier
  /// operation of this batch replayed on top, so a patch staged after an upsert
  /// targets the upserted entity and a patch staged after a delete misses.
  T? patch<T extends ZorphyEntityBase>(
    ZorphyEntityDescriptor<T> descriptor,
    Object key,
    ZorphyPatch<T> patch,
  ) {
    _ensureOpen();
    _store._ensureOpen();
    final current = _current<T>(descriptor, key);
    if (current == null) return null;
    final next = descriptor.applyPatch(current, patch);
    // A no-op patch is not a write: it stages nothing, so it counts nothing
    // and touches no scope. The batch's staged view is what the caller reads
    // back, so the answer still has to be the patched entity.
    if (patch.isEmpty) return next;
    _stage(
      _ZfaStoreOperation.patch(
        descriptor,
        key,
        patch,
        next,
        _store._indexesFor<T>(descriptor),
      ),
    );
    return next;
  }

  /// Stages a removal of [key], reporting whether this batch's staged view
  /// holds one.
  bool delete<T extends ZorphyEntityBase>(
    ZorphyEntityDescriptor<T> descriptor,
    Object key,
  ) {
    _ensureOpen();
    _store._ensureOpen();
    if (_current<T>(descriptor, key) == null) return false;
    _stage(
      _ZfaStoreOperation.delete(
        descriptor,
        key,
        _store._indexesFor<T>(descriptor),
      ),
    );
    return true;
  }

  /// Validates every staged operation, then applies the whole set as one
  /// change: each touched key is notified once, each touched type once, and the
  /// store-wide revision is bumped once.
  ///
  /// Validation checks that each operation's type is registered, that every
  /// upserted entity passes `descriptor.validateKey`, and that every patch
  /// still targets an entity. A failed validation applies NOTHING and answers
  /// an `Err` carrying a `BoundaryViolationFailure` whose violations name the
  /// operation index (`/operations/<i>`) and the reason; a principal-key
  /// violation is nested under it as `/operations/<i><violation.path>` (for
  /// example `/operations/1/id`).
  ///
  /// Settles the batch: a second call answers the same result, and writing
  /// through the batch afterwards throws a [StateError].
  ///
  /// A batch that throws while applying (after validation) is rolled back:
  /// the store's buckets are restored to their pre-batch contents, the derived
  /// indexes are rebuilt on next use, and no key or type signal is bumped.
  Result<ZfaStoreMutation, AppFailure> commit() {
    final committed = _committed;
    if (committed != null) return committed;
    if (_settled) {
      throw StateError('ZfaStoreBatch has been settled');
    }
    _settled = true;
    final result = _commitOperations();
    _committed = result;
    return result;
  }

  /// The validation-then-apply work [commit] runs once.
  Result<ZfaStoreMutation, AppFailure> _commitOperations() {
    final violations = _validate();
    if (violations.isNotEmpty) {
      return Result<ZfaStoreMutation, AppFailure>.err(
        AppFailure.boundaryViolation(
          message:
              'The batch was not applied: ${violations.length} operation(s) '
              'failed validation',
          violations: violations,
          code: 'store.batch.invalid',
        ),
      );
    }
    final entries = <ZfaStoreMutationEntry>[];
    // A batch is ONE change: record the pre-batch state of every entry the
    // staged operations can touch, so a mid-apply throw restores exactly
    // those writes instead of copying the whole store. An empty batch
    // records nothing and returns below without touching the store.
    final touchedBuckets = <(String, String), bool>{};
    final touchedEntries = <(String, String, String), Object?>{};
    for (final operation in _operations) {
      final bucketKey = _store._bucketKeyFor(operation.descriptor);
      final storedKey = _store._storedKeyFor(
        operation.descriptor,
        operation.key,
      );
      touchedBuckets.putIfAbsent(
        bucketKey,
        () => _store._data.containsKey(bucketKey),
      );
      touchedEntries.putIfAbsent((
        bucketKey.$1,
        bucketKey.$2,
        storedKey,
      ), () => _store._data[bucketKey]?[storedKey]);
    }
    try {
      for (final operation in _operations) {
        entries.add(_apply(operation));
      }
    } on Object {
      // The batch aborted after some writes landed: roll them back. The
      // indexes are derived state and rebuild from the restored data on next
      // use, and the queued touches belong to writes that no longer exist.
      for (final entry in touchedEntries.entries) {
        final bucketKey = (entry.key.$1, entry.key.$2);
        final storedKey = entry.key.$3;
        if (!touchedBuckets[bucketKey]!) {
          _store._data.remove(bucketKey);
          continue;
        }
        final bucket = _store._data.putIfAbsent(
          bucketKey,
          () => <String, Object>{},
        );
        if (entry.value == null) {
          bucket.remove(storedKey);
        } else {
          bucket[storedKey] = entry.value!;
        }
      }
      _store._indexes.clear();
      _store._discardIndexTouches();
      rethrow;
    }
    if (_operations.isEmpty) {
      return Result<ZfaStoreMutation, AppFailure>.ok(
        ZfaStoreMutation(
          revision: _store.revision,
          entries: const <ZfaStoreMutationEntry>[],
          touchedTypes: 0,
          touchedKeys: 0,
        ),
      );
    }
    // Untracked for the same reason as [_notify]: the batch's own bump must
    // not subscribe an effect that committed it to the store revision (#271).
    final next = zfaUntracked(() => _store._revision.value) + 1;
    final typeNames = _buckets.map((bucket) => bucket.$1).toSet();
    zfaBatch(() {
      for (final typeName in typeNames) {
        _store._touchType(typeName, next);
      }
      for (final key in _keys) {
        _store._touchKey(key, next);
      }
      _store._flushIndexTouches(next);
      _store._revision.value = next;
    });
    _store._dispatchChangeListeners();
    return Result<ZfaStoreMutation, AppFailure>.ok(
      ZfaStoreMutation(
        revision: next,
        entries: entries,
        touchedTypes: typeNames.length,
        touchedKeys: _keys.length,
      ),
    );
  }

  /// Applies one validated operation to the store, answering its entry.
  ///
  /// The entry reports what the store APPLIED, not what was staged: a patch
  /// resolves against the store's current entity at apply time, which a direct
  /// write made after staging can have moved.
  ZfaStoreMutationEntry _apply(_ZfaStoreOperation operation) {
    final descriptor = operation.descriptor;
    var entity = operation.entity;
    switch (operation.kind) {
      case ZfaStoreMutationKind.upsert:
        _store._putRaw(
          descriptor,
          operation.key,
          operation.entity!,
          indexes: operation.indexes,
        );
      case ZfaStoreMutationKind.patch:
        entity = _store._patchRaw(
          descriptor,
          operation.key,
          operation.patch!,
          indexes: operation.indexes,
        );
      case ZfaStoreMutationKind.delete:
        _store._deleteRaw(
          descriptor,
          operation.key,
          indexes: operation.indexes,
        );
    }
    return ZfaStoreMutationEntry(
      kind: operation.kind,
      typeName: descriptor.typeName,
      key: operation.key,
      entity: entity,
    );
  }

  /// Validates every staged operation against the store's registry and the
  /// entities it targets, answering one [FieldViolation] per rejected detail.
  List<FieldViolation> _validate() {
    final violations = <FieldViolation>[];
    final overlay = <(String, String, String), ZorphyEntityBase?>{};
    for (var index = 0; index < _operations.length; index++) {
      final operation = _operations[index];
      final descriptor = operation.descriptor;
      if (!_store._registry.contains(descriptor.typeName)) {
        violations.add(
          FieldViolation(
            path: '/operations/$index',
            expected: 'a registered descriptor for ${descriptor.typeName}',
            actual: 'unregistered',
            code: 'type_unregistered',
          ),
        );
        continue;
      }
      final identity = _identityOf(descriptor, operation.key);
      switch (operation.kind) {
        case ZfaStoreMutationKind.upsert:
          _collectKeyViolations(
            index,
            descriptor,
            operation.entity!,
            violations,
          );
          overlay[identity] = operation.entity;
        case ZfaStoreMutationKind.patch:
          final current = overlay.containsKey(identity)
              ? overlay[identity]
              : _store._rawRead(descriptor, operation.key);
          if (current == null) {
            violations.add(
              FieldViolation(
                path: '/operations/$index',
                expected: 'an entity under ${operation.key}',
                actual: 'absent',
                code: 'patch_target_missing',
              ),
            );
            break;
          }
          final next = descriptor.applyPatch(current, operation.patch!);
          _collectKeyViolations(index, descriptor, next, violations);
          overlay[identity] = next;
        case ZfaStoreMutationKind.delete:
          overlay[identity] = null;
      }
    }
    return violations;
  }

  /// Appends [descriptor]'s principal-key violations for [entity], each
  /// prefixed with the operation [index].
  void _collectKeyViolations(
    int index,
    ZorphyEntityDescriptor descriptor,
    ZorphyEntityBase entity,
    List<FieldViolation> violations,
  ) {
    final result = descriptor.validateKey(entity);
    if (result is! BoundaryErr<void>) return;
    for (final violation in result.violations) {
      violations.add(
        FieldViolation(
          path: '/operations/$index${violation.path}',
          expected: violation.expected,
          actual: violation.actual,
          code: violation.code,
        ),
      );
    }
  }

  /// The staged identity of [key] under [descriptor]: the bucket plus the
  /// canonical key digest.
  (String, String, String) _identityOf(
    ZorphyEntityDescriptor descriptor,
    Object key,
  ) {
    final bucket = _store._bucketKeyFor(descriptor);
    return (bucket.$1, bucket.$2, _store._storedKeyFor(descriptor, key));
  }

  /// The entity under [key] in this batch's staged view, or `null`.
  T? _current<T extends ZorphyEntityBase>(
    ZorphyEntityDescriptor<T> descriptor,
    Object key,
  ) {
    final identity = _identityOf(descriptor, key);
    if (_staged.containsKey(identity)) return _staged[identity] as T?;
    return _store._rawRead<T>(descriptor, key);
  }

  /// Records [operation] in the staged view and the touched scopes.
  void _stage(_ZfaStoreOperation operation) {
    _operations.add(operation);
    final identity = _identityOf(operation.descriptor, operation.key);
    _staged[identity] = operation.entity;
    _buckets.add((identity.$1, identity.$2));
    _keys.add(identity);
  }

  void _discard() => _settled = true;

  void _ensureOpen() {
    if (_settled) {
      throw StateError('ZfaStoreBatch has been settled');
    }
  }
}

/// One staged write inside a [ZfaStoreBatch].
final class _ZfaStoreOperation {
  const _ZfaStoreOperation.upsert(
    this.descriptor,
    this.key,
    this.entity,
    this.indexes,
  ) : kind = ZfaStoreMutationKind.upsert,
      patch = null;

  const _ZfaStoreOperation.patch(
    this.descriptor,
    this.key,
    this.patch,
    this.entity,
    this.indexes,
  ) : kind = ZfaStoreMutationKind.patch;

  const _ZfaStoreOperation.delete(this.descriptor, this.key, this.indexes)
    : kind = ZfaStoreMutationKind.delete,
      patch = null,
      entity = null;

  final ZfaStoreMutationKind kind;
  final ZorphyEntityDescriptor descriptor;
  final Object key;
  final ZorphyPatch<ZorphyEntityBase>? patch;
  final ZorphyEntityBase? entity;

  /// The index handles this write maintains, resolved where the entity type is
  /// still CONCRETE.
  ///
  /// [_apply] holds only the base descriptor (a batch stages operations without
  /// its own type parameter), and building handles from it would widen the
  /// index's field accessors to `ZorphyEntityBase` — a covariant read the
  /// runtime rejects.
  final List<_MaintainedIndex> indexes;
}

/// The kind of write a [ZfaStoreMutationEntry] records.
enum ZfaStoreMutationKind {
  /// An insert or replace.
  upsert,

  /// A patch application.
  patch,

  /// A removal.
  delete,
}

/// One write a [ZfaStoreMutation] applied.
///
/// The list is the persistable unit a store adapter flushes: [kind] says what
/// happened, [typeName] resolves the descriptor, [key] is the principal key the
/// caller addressed, and [entity] is the resulting entity (the inserted one,
/// the patched one, or `null` for a delete).
final class ZfaStoreMutationEntry {
  /// Creates one applied-write entry.
  const ZfaStoreMutationEntry({
    required this.kind,
    required this.typeName,
    required this.key,
    this.entity,
  });

  /// What the write did.
  final ZfaStoreMutationKind kind;

  /// The `typeName` of the entity's descriptor.
  final String typeName;

  /// The principal key the write addressed.
  final Object key;

  /// The entity after the write, or `null` for a delete.
  final ZorphyEntityBase? entity;
}

/// What a [ZfaStore.batch] changed — the report a caller can assert on.
final class ZfaStoreMutation {
  /// Creates the report for a settled batch.
  ///
  /// [entries] is copied into an unmodifiable list, so neither the caller's
  /// list nor a reader of [entries] can mutate the report.
  ZfaStoreMutation({
    required this.revision,
    required List<ZfaStoreMutationEntry> entries,
    required this.touchedTypes,
    required this.touchedKeys,
  }) : entries = List<ZfaStoreMutationEntry>.unmodifiable(entries);

  /// The store-wide revision after the batch (unchanged from before it when
  /// nothing was applied).
  final int revision;

  /// Every write the batch applied, in staged order. Unmodifiable.
  final List<ZfaStoreMutationEntry> entries;

  /// How many distinct `typeName`s the batch touched — each notified once,
  /// however many buckets (descriptors) of that type the batch wrote.
  final int touchedTypes;

  /// How many keys the batch touched — each notified once, however many writes
  /// landed on it.
  final int touchedKeys;

  /// How many writes the batch applied: every staged [ZfaStoreBatch.upsert],
  /// plus the [ZfaStoreBatch.patch] and [ZfaStoreBatch.delete] calls that hit.
  int get applied => entries.length;
}

/// One index's canonical tuples across a mutation, computed once so the
/// validation pass and the maintenance pass share the work.
final class _IndexUpdate {
  _IndexUpdate(this.index, this.previousTuple, this.nextTuple, this.nextValues);

  final _MaintainedIndex index;

  /// The canonical tuple of the row before the write, or `null` on an insert.
  final String? previousTuple;

  /// The canonical tuple of the row after the write.
  final String nextTuple;

  /// The component values of the row after the write.
  final List<Object?> nextValues;
}

/// One type's maintained index: the declaration, plus the tuple → keys map.
///
/// The declaration is generic over the entity type, but the store holds every
/// index of a bucket in one list, so the handle captures the typed accessors as
/// closures and stays non-generic. The casts inside them are checked at
/// runtime and always hold: a bucket is keyed by `(typeName, principal-key
/// field)`, so every entity written through the descriptor that declared this
/// index IS its `T`.
final class _MaintainedIndex {
  _MaintainedIndex._(this.name, this.paths, this._tupleOf, this._valuesOf);

  static _MaintainedIndex of<T extends ZorphyEntityBase>(
    ZfaStoreIndex<T> index,
  ) => _MaintainedIndex._(
    index.name,
    index.paths,
    (entity) => index.tupleOf(entity as T),
    (entity) => index.valuesOf(entity as T),
  );

  final String name;
  final Set<String> paths;
  final String Function(ZorphyEntityBase entity) _tupleOf;
  final List<Object?> Function(ZorphyEntityBase entity) _valuesOf;
  final Map<String, _IndexEntry> _byTuple = <String, _IndexEntry>{};

  /// The tuple of [entity] as raw component values.
  List<Object?> valuesOf(ZorphyEntityBase entity) => _valuesOf(entity);

  /// Adds [key] under [entity]'s tuple, answering the tuple whose key set
  /// changed, or `null` when it already held the key.
  String? record(ZorphyEntityBase entity, String key) {
    final values = _valuesOf(entity);
    return recordTuple(zfaIndexTupleKey(values), values, key);
  }

  /// Adds [key] under the canonical [tuple] carrying [values], answering the
  /// tuple whose key set changed, or `null` when it already held the key.
  String? recordTuple(String tuple, List<Object?> values, String key) {
    final entry = _byTuple.putIfAbsent(tuple, () => _IndexEntry(values));
    return entry.keys.add(key) ? tuple : null;
  }

  /// Removes [key] from [entity]'s tuple, answering the tuple whose key set
  /// changed, or `null` when it held none.
  String? forget(ZorphyEntityBase entity, String key) =>
      forgetTuple(_tupleOf(entity), key);

  /// Removes [key] from the canonical [tuple], answering it when its key set
  /// changed, or `null` when it held none.
  String? forgetTuple(String tuple, String key) {
    final entry = _byTuple[tuple];
    if (entry == null) return null;
    if (!entry.keys.remove(key)) return null;
    if (entry.keys.isEmpty) _byTuple.remove(tuple);
    return tuple;
  }

  /// The keys stored under exactly [values].
  Set<String> exact(List<Object?> values) =>
      _byTuple[zfaIndexTupleKey(values)]?.keys ?? const <String>{};

  /// The keys stored under any tuple beginning with [values].
  Set<String> prefix(List<Object?> values) {
    final prefix = zfaIndexPrefixKey(values);
    final out = <String>{};
    for (final entry in _byTuple.entries) {
      if (entry.key.startsWith(prefix)) out.addAll(entry.value.keys);
    }
    return out;
  }

  /// The keys whose tuple's first component satisfies [accepts].
  Set<String> range(bool Function(Object? value) accepts) {
    final out = <String>{};
    for (final entry in _byTuple.values) {
      if (accepts(entry.values.first)) out.addAll(entry.keys);
    }
    return out;
  }
}

/// One tuple's row in a [_MaintainedIndex]: the component values (kept for
/// range comparisons, which the canonical text cannot order) and its keys.
final class _IndexEntry {
  _IndexEntry(this.values);

  final List<Object?> values;
  final Set<String> keys = <String>{};
}
