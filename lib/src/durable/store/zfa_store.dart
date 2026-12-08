import 'package:zorphy_annotation/zorphy_annotation.dart';

import '../../runtime/failure/app_failure.dart';
import '../../runtime/failure/result.dart';
import '../../runtime/signals/zfa_signals.dart';
import 'zfa_document.dart';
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

  /// Buckets are keyed by `(typeName, principal-key field name)`, not by
  /// [ZorphyEntityDescriptor.typeName] alone.
  ///
  /// Two descriptors can share a `typeName` (registration is last-write-wins)
  /// while declaring *different* principal-key fields. Bucketing by `typeName`
  /// alone would let their entities collide on the same key — one entity
  /// silently overwriting the other, and `read`/`patch`/`delete` resolving the
  /// wrong record. The principal-key field name is part of the bucket identity
  /// so each descriptor's entities live in their own space (ZFC-008).
  final Map<(String, String), Map<Object, Object>> _data =
      <(String, String), Map<Object, Object>>{};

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

  bool _disposed = false;

  /// The registry this store resolves descriptors through.
  ZfaTypeRegistry get registry => _registry;

  /// A monotonically increasing change counter, bumped by every mutation.
  ///
  /// Reactive nodes subscribe to this counter via [read] / [readAll]; it is
  /// exposed so a host can key derived caches off it or assert a mutation
  /// happened without diffing the whole store.
  int get revision => _revision.value;

  /// Inserts or replaces [entity], keyed by its principal key, and notifies
  /// subscribers.
  void upsert<T extends ZorphyEntityBase>(
    ZorphyEntityDescriptor<T> descriptor,
    T entity,
  ) {
    _ensureOpen();
    final key = descriptor.principalKeyOf(entity);
    _putRaw<T>(descriptor, key, entity);
    _notify(_bucketKeyFor(descriptor), key);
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
    _keyRevisionFor(_bucketKeyFor(descriptor), key).value;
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

  /// A signal over the single entity stored under [key], recomputed only when
  /// that key changes.
  ///
  /// The signal is a plain [ZfaSignal]: reading its `value` inside a
  /// [ZfaComputed] / [ZfaEffect] subscribes that node, and a mutation of a
  /// sibling key or of another type never notifies it.
  ZfaSignal<T?> watchDocument<T extends ZorphyEntityBase>(
    ZorphyEntityDescriptor<T> descriptor,
    Object key,
  ) {
    _ensureOpen();
    final signal = ZfaSignal<T?>(_owner, _rawRead<T>(descriptor, key));
    ZfaEffect(_owner, () {
      signal.value = readScoped<T>(descriptor, key);
    });
    return signal;
  }

  /// A signal over every entity of [descriptor]'s type, recomputed only when
  /// that type changes.
  ZfaSignal<List<T>> watchAll<T extends ZorphyEntityBase>(
    ZorphyEntityDescriptor<T> descriptor,
  ) {
    _ensureOpen();
    final signal = ZfaSignal<List<T>>(_owner, _rawReadAll<T>(descriptor));
    ZfaEffect(_owner, () {
      signal.value = readAllScoped<T>(descriptor);
    });
    return signal;
  }

  /// A signal over [query]'s result, recomputed only when the query's **type**
  /// changes.
  ///
  /// A query is type-scoped, not key-scoped: filtering and ordering are applied
  /// to the whole type, so any mutation of that type can change the result and
  /// a mutation of another type never can.
  ZfaSignal<List<T>> watchQuery<T extends ZorphyEntityBase>(ZfaQuery<T> query) {
    _ensureOpen();
    final signal = ZfaSignal<List<T>>(_owner, query.allScoped());
    ZfaEffect(_owner, () {
      signal.value = query.allScoped();
    });
    return signal;
  }

  /// Applies [patch] to the entity stored under [key] and returns the result,
  /// or `null` when the type bucket or key is absent.
  T? patch<T extends ZorphyEntityBase>(
    ZorphyEntityDescriptor<T> descriptor,
    Object key,
    ZorphyPatch<T> patch,
  ) {
    _ensureOpen();
    final next = _patchRaw<T>(descriptor, key, patch);
    if (next == null) return null;
    _notify(_bucketKeyFor(descriptor), key);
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
    _notify(_bucketKeyFor(descriptor), key);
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
  /// A boundary failure is converted to a typed [AppFailure] carrying the
  /// field violations; a raw [TypeError]/[CastError] never crosses this seam
  /// (AGENTS.md rule 4).
  Result<T, AppFailure> decode<T extends ZorphyEntityBase>(
    ZorphyEntityDescriptor<T> descriptor,
    Map<String, Object?> raw,
  ) {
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
        .fromWire(effective)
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

  /// Releases the store's reactive island: every node this store minted is
  /// dropped from the owner's island and the stored entities are cleared.
  ///
  /// After [dispose] the store refuses every mutation ([upsert], [patch],
  /// [delete], [batch]) with a [StateError] and answers reads as empty. The
  /// callers' own signals stay valid — they simply never change again. Passing
  /// a shared [owner] means the whole island is released, so dispose the store
  /// last if other nodes live on it. Calling [dispose] twice is a no-op.
  void dispose() {
    _disposed = true;
    _data.clear();
    _typeRevisions.clear();
    _keyRevisions.clear();
    zfaReleaseIsland(_owner);
  }

  /// The bucket identity for [descriptor]: its `typeName` paired with the name
  /// of its principal-key field, so two descriptors that share a `typeName` but
  /// key on different fields never collide (see [_data]).
  (String, String) _bucketKeyFor(ZorphyEntityDescriptor descriptor) =>
      (descriptor.typeName, descriptor.principalKeyField.name);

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

  /// Reads [key] without subscribing to anything — the seam every scoped
  /// subscription builds on.
  T? _rawRead<T extends ZorphyEntityBase>(
    ZorphyEntityDescriptor<T> descriptor,
    Object key,
  ) {
    final bucket = _data[_bucketKeyFor(descriptor)];
    if (bucket == null) return null;
    return bucket[key] as T?;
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
    _data.putIfAbsent(
      _bucketKeyFor(descriptor),
      () => <Object, Object>{},
    )[key] = entity;
  }

  T? _patchRaw<T extends ZorphyEntityBase>(
    ZorphyEntityDescriptor<T> descriptor,
    Object key,
    ZorphyPatch<T> patch,
  ) {
    final bucket = _data[_bucketKeyFor(descriptor)];
    if (bucket == null) return null;
    final current = bucket[key] as T?;
    if (current == null) return null;
    final next = descriptor.applyPatch(current, patch);
    bucket[key] = next;
    return next;
  }

  bool _deleteRaw<T extends ZorphyEntityBase>(
    ZorphyEntityDescriptor<T> descriptor,
    Object key,
  ) {
    final bucket = _data[_bucketKeyFor(descriptor)];
    if (bucket == null) return false;
    return bucket.remove(key) != null;
  }

  /// Notifies [key]'s revision, its type's revision and the store-wide counter,
  /// stamping each with the revision value the mutation produced.
  void _notify((String, String) bucket, Object key) {
    final next = _revision.value + 1;
    _revision.value = next;
    _touchType(bucket.$1, next);
    _touchKey((bucket.$1, bucket.$2, key), next);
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
    _revision.value = next;
    for (final bucket in batch._buckets) {
      _touchType(bucket.$1, next);
    }
    for (final key in batch._keys) {
      _touchKey(key, next);
    }
    return ZfaStoreMutation(
      revision: next,
      applied: batch._applied,
      touchedTypes: batch._buckets.length,
      touchedKeys: batch._keys.length,
    );
  }

  void _ensureOpen() {
    if (_disposed) {
      throw StateError('ZfaStore has been disposed');
    }
  }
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
    final key = descriptor.principalKeyOf(entity);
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
    final next = _store._patchRaw<T>(descriptor, key, patch);
    if (next == null) return null;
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
    if (!_store._deleteRaw<T>(descriptor, key)) return false;
    _touch(descriptor, key);
    _applied++;
    return true;
  }

  void _touch(ZorphyEntityDescriptor descriptor, Object key) {
    final bucket = _store._bucketKeyFor(descriptor);
    _buckets.add(bucket);
    _keys.add((bucket.$1, bucket.$2, key));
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

  /// How many `typeName`s the batch touched — each notified once.
  final int touchedTypes;

  /// How many keys the batch touched — each notified once, however many writes
  /// landed on it.
  final int touchedKeys;
}
