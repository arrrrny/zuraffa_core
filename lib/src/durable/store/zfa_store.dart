import 'dart:async';

// 3.3.4's deprecated scalar shim collides with core's fail-closed
// ZfaDescriptorPrincipalKey; core keeps its own.
import 'package:zorphy_annotation/zorphy_annotation.dart'
    hide ZorphyScalarKeyAccess;

import '../../runtime/failure/app_failure.dart';
import '../../runtime/failure/result.dart';
import '../../runtime/signals/zfa_signals.dart';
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
  ZfaStore({required ZfaTypeRegistry registry, Object? owner})
    : this._(registry, owner ?? Object());

  ZfaStore._(this._registry, this._owner)
    : _revision = ZfaSignal<int>(_owner, 0);

  final ZfaTypeRegistry _registry;
  final Object _owner;
  final ZfaSignal<int> _revision;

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
  /// never opts into [ZfaIndexedDescriptor] costs nothing.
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
  /// An exception thrown by [mutations] propagates, and the writes that had
  /// already landed are still notified once before it does: there is no
  /// rollback, so the store's data and its reactive graph must not disagree.
  ZfaStoreMutation batch(void Function(ZfaStoreBatch batch) mutations) {
    _ensureOpen();
    final batch = ZfaStoreBatch._(this);
    try {
      mutations(batch);
    } on Object catch (error, stackTrace) {
      batch._settle();
      _notifyBatch(batch);
      Error.throwWithStackTrace(error, stackTrace);
    }
    batch._settle();
    return _notifyBatch(batch);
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
    _data.clear();
    _indexes.clear();
    final next = _revision.value + 1;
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
  void _dispatchChangeListeners() {
    if (_changeListeners.isEmpty) return;
    for (final listener in List<void Function()>.of(_changeListeners)) {
      try {
        listener();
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
    T entity,
  ) {
    final bucketKey = _bucketKeyFor(descriptor);
    final indexes = _indexesFor<T>(descriptor);
    final bucket = _data.putIfAbsent(bucketKey, () => <String, Object>{});
    final storedKey = _storedKeyFor(descriptor, key);
    final previous = bucket[storedKey] as T?;
    bucket[storedKey] = entity;
    _recordIndexChanges(bucketKey, indexes, storedKey, previous, entity);
  }

  T? _patchRaw<T extends ZorphyEntityBase>(
    ZorphyEntityDescriptor<T> descriptor,
    Object key,
    ZorphyPatch<T> patch,
  ) {
    final bucketKey = _bucketKeyFor(descriptor);
    final bucket = _data[bucketKey];
    if (bucket == null) return null;
    final storedKey = _storedKeyFor(descriptor, key);
    final current = bucket[storedKey] as T?;
    if (current == null) return null;
    // A no-op patch leaves the row, its indexes and the revision untouched.
    if (patch.isEmpty) return current;
    final indexes = _indexesFor<T>(descriptor);
    final next = descriptor.applyPatch(current, patch);
    bucket[storedKey] = next;
    _recordPatchedIndexes(
      bucketKey,
      indexes,
      storedKey,
      current,
      next,
      patch.changedPaths,
    );
    return next;
  }

  bool _deleteRaw<T extends ZorphyEntityBase>(
    ZorphyEntityDescriptor<T> descriptor,
    Object key,
  ) {
    final bucketKey = _bucketKeyFor(descriptor);
    final bucket = _data[bucketKey];
    if (bucket == null) return false;
    final storedKey = _storedKeyFor(descriptor, key);
    final removed = bucket[storedKey] as T?;
    if (removed == null) return false;
    final indexes = _indexesFor<T>(descriptor);
    bucket.remove(storedKey);
    _forgetIndexChanges(bucketKey, indexes, storedKey, removed);
    return true;
  }

  /// The indexes maintained for [descriptor]'s bucket, created from the
  /// descriptor's declarations on first use.
  ///
  /// A bucket whose descriptor declares none keeps no entry, so a later
  /// descriptor (a registry hot-swap) that does declare indexes still finds the
  /// stored rows and populates from them.
  List<_MaintainedIndex> _indexesFor<T extends ZorphyEntityBase>(
    ZorphyEntityDescriptor<T> descriptor,
  ) {
    final bucketKey = _bucketKeyFor(descriptor);
    final existing = _indexes[bucketKey];
    if (existing != null) return existing;
    final handles = <_MaintainedIndex>[
      if (descriptor is ZfaIndexedDescriptor<T>)
        for (final index in descriptor.indexes) _MaintainedIndex.of<T>(index),
    ];
    if (handles.isEmpty) return handles;
    final rows = _data[bucketKey];
    if (rows != null) {
      for (final row in rows.entries) {
        for (final handle in handles) {
          handle.record(row.value as ZorphyEntityBase, row.key);
        }
      }
    }
    _indexes[bucketKey] = handles;
    return handles;
  }

  /// Updates every index after [next] replaced [previous] under [storedKey].
  void _recordIndexChanges(
    (String, String) bucket,
    List<_MaintainedIndex> indexes,
    String storedKey,
    ZorphyEntityBase? previous,
    ZorphyEntityBase next,
  ) {
    for (final index in indexes) {
      if (previous != null) {
        if (index.tupleOf(previous) == index.tupleOf(next)) continue;
        final removed = index.forget(previous, storedKey);
        if (removed != null) _touchIndex(bucket, index.name, removed);
      }
      final added = index.record(next, storedKey);
      if (added != null) _touchIndex(bucket, index.name, added);
    }
  }

  /// Updates only the indexes [changedPaths] touches after a patch.
  void _recordPatchedIndexes(
    (String, String) bucket,
    List<_MaintainedIndex> indexes,
    String storedKey,
    ZorphyEntityBase current,
    ZorphyEntityBase next,
    Set<String> changedPaths,
  ) {
    for (final index in indexes) {
      if (index.paths.intersection(changedPaths).isEmpty) continue;
      if (index.tupleOf(current) == index.tupleOf(next)) continue;
      final removed = index.forget(current, storedKey);
      if (removed != null) _touchIndex(bucket, index.name, removed);
      final added = index.record(next, storedKey);
      if (added != null) _touchIndex(bucket, index.name, added);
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
    final next = _revision.value + 1;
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

  /// Bumps the store-wide revision once for a settled [batch] and notifies each
  /// touched type and key once, answering what the batch changed.
  ///
  /// The type stamps are deduped by `typeName`, because [ZfaStoreMutation]
  /// reports `typeName`s: two descriptors that share a `typeName` and key on
  /// different fields are two buckets but one type, and counting buckets would
  /// report `touchedTypes: 2` for a single type. Every write rides ONE
  /// [zfaBatch] for the reason [_notify] documents.
  ZfaStoreMutation _notifyBatch(ZfaStoreBatch batch) {
    if (batch._applied == 0) {
      return ZfaStoreMutation(
        revision: _revision.value,
        applied: 0,
        touchedTypes: 0,
        touchedKeys: 0,
      );
    }
    final next = _revision.value + 1;
    final typeNames = batch._buckets.map((bucket) => bucket.$1).toSet();
    zfaBatch(() {
      for (final typeName in typeNames) {
        _touchType(typeName, next);
      }
      for (final key in batch._keys) {
        _touchKey(key, next);
      }
      _flushIndexTouches(next);
      _revision.value = next;
    });
    _dispatchChangeListeners();
    return ZfaStoreMutation(
      revision: next,
      applied: batch._applied,
      touchedTypes: typeNames.length,
      touchedKeys: batch._keys.length,
    );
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
/// A batch is minted by [ZfaStore.batch] and is settled when the callback
/// returns: writing through a settled batch throws a [StateError] rather than
/// mutating the store without notifying it.
final class ZfaStoreBatch {
  ZfaStoreBatch._(this._store);

  final ZfaStore _store;
  final Set<(String, String)> _buckets = <(String, String)>{};
  final Set<(String, String, Object)> _keys = <(String, String, Object)>{};
  int _applied = 0;
  bool _settled = false;

  /// Inserts or replaces [entity] in the batch.
  void upsert<T extends ZorphyEntityBase>(
    ZorphyEntityDescriptor<T> descriptor,
    T entity,
  ) {
    _ensureOpen();
    _store._ensureOpen();
    final key = descriptor.zfaPrincipalKeyOf(entity);
    _store._putRaw<T>(descriptor, key, entity);
    _touch(descriptor, key);
    _applied++;
  }

  /// Applies [patch] inside the batch, answering the patched entity or `null`
  /// when the bucket or key is absent (nothing is counted for a miss).
  T? patch<T extends ZorphyEntityBase>(
    ZorphyEntityDescriptor<T> descriptor,
    Object key,
    ZorphyPatch<T> patch,
  ) {
    _ensureOpen();
    _store._ensureOpen();
    final next = _store._patchRaw<T>(descriptor, key, patch);
    if (next == null) return null;
    // A no-op patch is not a write: it counts nothing and touches no scope.
    if (patch.isEmpty) return next;
    _touch(descriptor, key);
    _applied++;
    return next;
  }

  /// Removes [key] inside the batch, reporting whether one was removed.
  bool delete<T extends ZorphyEntityBase>(
    ZorphyEntityDescriptor<T> descriptor,
    Object key,
  ) {
    _ensureOpen();
    _store._ensureOpen();
    if (!_store._deleteRaw<T>(descriptor, key)) return false;
    _touch(descriptor, key);
    _applied++;
    return true;
  }

  void _touch(ZorphyEntityDescriptor descriptor, Object key) {
    final bucket = _store._bucketKeyFor(descriptor);
    _buckets.add(bucket);
    _keys.add((bucket.$1, bucket.$2, _store._storedKeyFor(descriptor, key)));
  }

  void _settle() => _settled = true;

  void _ensureOpen() {
    if (_settled) {
      throw StateError('ZfaStoreBatch has been settled');
    }
  }
}

/// What a [ZfaStore.batch] changed — the report a caller can assert on.
final class ZfaStoreMutation {
  /// Creates the report for a settled batch.
  const ZfaStoreMutation({
    required this.revision,
    required this.applied,
    required this.touchedTypes,
    required this.touchedKeys,
  });

  /// The store-wide revision after the batch (unchanged from before it when
  /// nothing was applied).
  final int revision;

  /// How many writes the batch applied: every [ZfaStoreBatch.upsert], plus the
  /// [ZfaStoreBatch.patch] and [ZfaStoreBatch.delete] calls that hit.
  final int applied;

  /// How many distinct `typeName`s the batch touched — each notified once,
  /// however many buckets (descriptors) of that type the batch wrote.
  final int touchedTypes;

  /// How many keys the batch touched — each notified once, however many writes
  /// landed on it.
  final int touchedKeys;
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

  String tupleOf(ZorphyEntityBase entity) => _tupleOf(entity);

  /// Adds [key] under [entity]'s tuple, answering the tuple whose key set
  /// changed, or `null` when it already held the key.
  String? record(ZorphyEntityBase entity, String key) {
    final values = _valuesOf(entity);
    final tuple = zfaIndexTupleKey(values);
    final entry = _byTuple.putIfAbsent(tuple, () => _IndexEntry(values));
    return entry.keys.add(key) ? tuple : null;
  }

  /// Removes [key] from [entity]'s tuple, answering the tuple whose key set
  /// changed, or `null` when it held none.
  String? forget(ZorphyEntityBase entity, String key) {
    final tuple = _tupleOf(entity);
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
