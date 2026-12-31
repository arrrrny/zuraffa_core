part of 'zfa_store.dart';

/// The bucket identity for [descriptor]: its `typeName` paired with the name
/// of its principal-key field, so two descriptors that share a `typeName` but
/// key on different fields never collide (see `_StoreIndexes.data`).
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

/// The normalized rows and secondary-index maintenance of a [ZfaStore].
///
/// The rows are bucketed by `(typeName, principal-key field)` and keyed inside a
/// bucket by the canonical principal-key digest, so an entity is stored exactly
/// once and two descriptors sharing a `typeName` but keying on different fields
/// never collide. The raw reads and writes here are the only code that touches
/// that map; the facade's public reads and writes and the batch build on them.
///
/// One bucket keeps one [_MaintainedIndex] per declared [ZfaStoreIndex],
/// created on first use and reconciled with the descriptor's declarations on
/// every use: a registry hot-swap can change the declared set, and a stale
/// handle list would leave a query with no matching entry.
///
/// Maintenance runs inside the mutation that caused it. The tuples a write
/// moves are canonicalized BEFORE the row lands, so a refused value kind is a
/// no-op rather than a write that never notifies, and every resulting tuple
/// change is queued on [_StoreRevisions] for the mutation's own signal batch.
final class _StoreIndexes {
  _StoreIndexes(this._revisions);

  final _StoreRevisions _revisions;

  /// Buckets keyed by `(typeName, principal-key field name)`, not by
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
  final Map<(String, String), Map<String, Object>> data =
      <(String, String), Map<String, Object>>{};

  /// Indexes maintained per bucket, keyed by `(typeName, key field)`
  /// (ZFC-A2, #236).
  ///
  /// A bucket with no declared index keeps no entry, so a descriptor that
  /// declares none costs nothing.
  final Map<(String, String), List<_MaintainedIndex>> _maintained =
      <(String, String), List<_MaintainedIndex>>{};

  /// The indexes maintained for [descriptor]'s bucket, created from the
  /// descriptor's declarations on first use and reconciled with them on every
  /// use.
  ///
  /// A bucket whose descriptor declares none keeps no entry, so a later
  /// descriptor (a registry hot-swap) that does declare indexes still finds the
  /// stored rows and populates from them. A hot-swap that CHANGES the declared
  /// set rebuilds the handles and repopulates from [data], because a stale
  /// handle list would leave [indexHandle] with no matching entry.
  List<_MaintainedIndex> indexesFor<T extends ZorphyEntityBase<Object?>>(
    ZorphyEntityDescriptor<T> descriptor, {
    bool invalidateIfUnreadable = true,
  }) {
    final bucketKey = _bucketKeyFor(descriptor);
    final declaredIndexes = descriptor.indexes;
    // The readable subset at the call's type: indexes whose component getters
    // can be read at T (issue #566 widened descriptors). A widened descriptor
    // may read only some of its declared indexes, so the bucket maintains that
    // subset rather than collapsing to all-or-nothing (zuraffa_core#687).
    final readable = <ZfaStoreIndex<T>>[
      for (final index in declaredIndexes)
        if (zfaStoreIndexReadable<T>(index)) index,
    ];
    final existing = _maintained[bucketKey];
    if (existing != null && _sameIndexes(existing, readable)) {
      return existing;
    }
    final allReadable = readable.length == declaredIndexes.length;
    if (!invalidateIfUnreadable && existing != null && !allReadable) {
      // A genuinely widened read (issue #566/#634): some declared indexes are
      // unreadable at T. Never evict the maintained concrete handles — answer
      // with a populated readable subset built in memory (empty scan fallback
      // when none is readable), leaving the stored concrete list intact for
      // the next concrete access.
      return _buildPopulated(bucketKey, readable);
    }
    // Mutating, or a read-only mismatch on a fully-readable declaration whose
    // stored handles are stale for it (reconciled by field pointers, #687):
    // rebuild the readable subset, repopulate from the stored rows, and
    // maintain it. Indexes unreadable at this type are dropped from the list
    // and rebuilt by the next concrete-typed access from [data] (#566/#634).
    final built = _buildPopulated(bucketKey, readable);
    _maintained[bucketKey] = built;
    return built;
  }

  /// Builds [indexes] as handles and repopulates them from the rows already in
  /// [bucketKey], so a fresh (or rebuilt) list is never returned empty while
  /// the bucket holds rows.
  List<_MaintainedIndex> _buildPopulated<T extends ZorphyEntityBase<Object?>>(
    (String, String) bucketKey,
    List<ZfaStoreIndex<T>> indexes,
  ) {
    final built = <_MaintainedIndex>[
      for (final index in indexes) _MaintainedIndex.of<T>(index),
    ];
    if (built.isEmpty) return built;
    final rows = data[bucketKey];
    if (rows != null) {
      for (final row in rows.entries) {
        for (final handle in built) {
          handle.record(row.value as ZorphyEntityBase<Object?>, row.key);
        }
      }
    }
    return built;
  }

  /// Whether [existing] maintains exactly the indexes [declared] declares, in
  /// order, compared by each index's ordered field pointers — not by name,
  /// which two distinct indexes can share (issue #687).
  bool _sameIndexes<T extends ZorphyEntityBase<Object?>>(
    List<_MaintainedIndex> existing,
    List<ZfaStoreIndex<T>> declared,
  ) {
    if (existing.length != declared.length) return false;
    for (var i = 0; i < existing.length; i++) {
      final wanted = <String>[
        for (final field in declared[i].fields) field.pointer,
      ];
      final got = existing[i].fieldPointers;
      if (got.length != wanted.length) return false;
      var same = true;
      for (var j = 0; j < wanted.length; j++) {
        if (got[j] != wanted[j]) {
          same = false;
          break;
        }
      }
      if (!same) return false;
    }
    return true;
  }

  /// Canonicalizes the tuples index maintenance will touch, before a write.
  ///
  /// [zfaCanonicalKeyText] refuses a value kind with no canonical form (an
  /// opaque object, bytes, a non-finite double) with a typed [AppFailure], and
  /// index maintenance runs AFTER the bucket write: without this check a
  /// refused value leaves the row stored, the mutation never reaches
  /// [ZfaStore]'s notification, and the caller is told the write failed
  /// although it landed. Reading the tuples first makes the refusal a no-op.
  /// The returned updates carry the canonical texts (and [next]'s component
  /// values), so [recordChanges] and [recordPatched] never recompute them.
  /// [changedPaths] narrows the check to the indexes a patch can move,
  /// mirroring [recordPatched].
  List<_IndexUpdate> prepareUpdates(
    List<_MaintainedIndex> indexes,
    ZorphyEntityBase<Object?>? previous,
    ZorphyEntityBase<Object?> next, {
    Set<String>? changedPaths,
  }) {
    final updates = <_IndexUpdate>[];
    for (final index in indexes) {
      // A patch moves an index when any of its paths overlaps a changed path
      // at a JSON-pointer token boundary: a wholesale parent replacement
      // (`/current`) discards the nested edit beneath it
      // (`/current/observedAtMillis`), and a nested delta (`/tags/0`) lives
      // under the parent (`/tags`). An exact intersection misses both, which
      // leaves stale tuples, so the overlap is decided with the contract's
      // `zorphyConflictPath` rather than set equality.
      if (changedPaths != null &&
          !index.paths.any(
            (indexPath) => changedPaths.any(
              (changedPath) =>
                  zorphyConflictPath(indexPath, changedPath) != null,
            ),
          )) {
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
  ///
  /// Only the tuple that GAINS [storedKey] is queued for notification. The one
  /// that loses it is observed through the key's own revision: every watcher
  /// of a tuple subscribes to each key already in it
  /// ([_StoreWatches.watchCandidates]), and the mutation stamps the mutated
  /// key itself, so a tuple touch on the way out would wake nobody the key
  /// stamp does not already wake.
  void recordChanges(
    (String, String) bucket,
    List<_IndexUpdate> updates,
    String storedKey,
  ) {
    for (final update in updates) {
      final previousTuple = update.previousTuple;
      if (previousTuple != null) {
        if (previousTuple == update.nextTuple) continue;
        update.index.forgetTuple(previousTuple, storedKey);
      }
      final added = update.index.recordTuple(
        update.nextTuple,
        update.nextValues,
        storedKey,
      );
      if (added != null) {
        _revisions.queueIndexTouch(bucket, update.index.name, added);
      }
    }
  }

  /// Updates only the indexes [changedPaths] touches after a patch.
  ///
  /// Queues the tuple [storedKey] moves INTO, never the one it leaves (the
  /// leaving side is carried by the key revision, as in [recordChanges]). The
  /// entering side needs its touch: no watcher of the destination tuple was
  /// subscribed to a key that was not in it.
  void recordPatched(
    (String, String) bucket,
    List<_IndexUpdate> updates,
    String storedKey,
  ) {
    for (final update in updates) {
      if (update.previousTuple == update.nextTuple) continue;
      update.index.forgetTuple(update.previousTuple!, storedKey);
      final added = update.index.recordTuple(
        update.nextTuple,
        update.nextValues,
        storedKey,
      );
      if (added != null) {
        _revisions.queueIndexTouch(bucket, update.index.name, added);
      }
    }
  }

  /// Removes [removed] from every index, queueing nothing.
  ///
  /// The deleted key is a candidate of every watcher whose tuple held it, and
  /// [deleteRaw]'s caller stamps that key's revision
  /// ([_StoreRevisions.notify]), which is exactly the notification a tuple
  /// touch here would duplicate.
  void forgetChanges(
    List<_MaintainedIndex> indexes,
    String storedKey,
    ZorphyEntityBase<Object?> removed,
  ) {
    for (final index in indexes) {
      index.forget(removed, storedKey);
    }
  }

  /// The index handle [plan] names, resolved against the maintained indexes.
  ///
  /// Read-only: a widened descriptor here must not evict the maintained
  /// concrete handles of the bucket, or the next concrete access would pay a
  /// full O(N) rebuild for a read that needed none (issue #634). Mutating
  /// writes keep the default and invalidate instead.
  _MaintainedIndex indexHandle<T extends ZorphyEntityBase<Object?>>(
    ZfaQueryPlan<T> plan,
  ) => indexesFor<T>(
    plan.descriptor,
    invalidateIfUnreadable: false,
  ).firstWhere((index) => index.name == plan.index!.name);

  /// The stored keys [plan]'s index constraint selects.
  Set<String> candidateKeys<T extends ZorphyEntityBase<Object?>>(
    ZfaQueryPlan<T> plan,
  ) {
    final handle = indexHandle(plan);
    return switch (plan.kind!) {
      ZfaIndexPlanKind.equality => handle.exact(plan.values),
      ZfaIndexPlanKind.prefix => handle.prefix(plan.values),
      ZfaIndexPlanKind.range => handle.range(plan.acceptsRangeValue),
    };
  }

  /// Drops every maintained handle (the dispose path).
  void clearMaintained() => _maintained.clear();

  /// Reads [key] without subscribing to anything — the seam every scoped
  /// subscription builds on.
  T? rawRead<T extends ZorphyEntityBase<Object?>>(
    ZorphyEntityDescriptor<T> descriptor,
    Object key,
  ) {
    final bucket = data[_bucketKeyFor(descriptor)];
    if (bucket == null) return null;
    return bucket[_storedKeyFor(descriptor, key)] as T?;
  }

  /// The stored key [key] resolves to under [descriptor], as a [Result].
  ///
  /// The non-throwing form of [rawRead]'s row-address preflight: a key the
  /// descriptor cannot encode to a principal key answers
  /// `Err(AppFailure(code: 'key.unsupported'))` instead of throwing, so a
  /// consumer built on the `Result` convention never sees the raw exception.
  /// Same digest and same failure shape as [_storedKeyFor].
  Result<String, AppFailure> storedKeyFor(
    ZorphyEntityDescriptor descriptor,
    Object key,
  ) {
    try {
      return Ok(_storedKeyFor(descriptor, key));
    } on AppFailure catch (failure) {
      return Err(failure);
    }
  }

  /// The non-throwing form of [rawRead].
  ///
  /// Validates [key] through [storedKeyFor] first, so an unaddressable key
  /// answers `Err(AppFailure(code: 'key.unsupported'))` instead of throwing;
  /// a good key behaves exactly as [rawRead] — the row, or `null` when the
  /// bucket holds none.
  Result<T?, AppFailure> rawReadResult<T extends ZorphyEntityBase<Object?>>(
    ZorphyEntityDescriptor<T> descriptor,
    Object key,
  ) {
    return storedKeyFor(descriptor, key).flatMap<T?>((storedKey) {
      final bucket = data[_bucketKeyFor(descriptor)];
      if (bucket == null) return Ok<T?, AppFailure>(null);
      return Ok(bucket[storedKey] as T?);
    });
  }

  /// Reads every entity of [descriptor]'s type without subscribing.
  List<T> rawReadAll<T extends ZorphyEntityBase<Object?>>(
    ZorphyEntityDescriptor<T> descriptor,
  ) {
    final typeName = descriptor.typeName;
    final out = <T>[];
    for (final entry in data.entries) {
      if (entry.key.$1 != typeName) continue;
      out.addAll(entry.value.values.whereType<T>());
    }
    return out;
  }

  void putRaw<T extends ZorphyEntityBase<Object?>>(
    ZorphyEntityDescriptor<T> descriptor,
    Object key,
    T entity, {
    List<_MaintainedIndex>? indexes,
  }) {
    final bucketKey = _bucketKeyFor(descriptor);
    final handles = indexes ?? indexesFor<T>(descriptor);
    final bucket = data.putIfAbsent(bucketKey, () => <String, Object>{});
    final storedKey = _storedKeyFor(descriptor, key);
    final previous = bucket[storedKey] as T?;
    // Canonicalize (and so validate) the tuples index maintenance below will
    // read BEFORE the row lands: a refused value kind must be a no-op, not a
    // write that never notifies (see [prepareUpdates]). The updates carry the
    // canonical texts, so maintenance does not recompute them.
    final updates = prepareUpdates(handles, previous, entity);
    bucket[storedKey] = entity;
    recordChanges(bucketKey, updates, storedKey);
  }

  T? patchRaw<T extends ZorphyEntityBase<Object?>>(
    ZorphyEntityDescriptor<T> descriptor,
    Object key,
    ZorphyPatch<T> patch, {
    List<_MaintainedIndex>? indexes,
  }) {
    final bucketKey = _bucketKeyFor(descriptor);
    final bucket = data[bucketKey];
    if (bucket == null) return null;
    final storedKey = _storedKeyFor(descriptor, key);
    final current = bucket[storedKey] as T?;
    if (current == null) return null;
    // A no-op patch leaves the row, its indexes and the revision untouched.
    if (patch.isEmpty) return current;
    final handles = indexes ?? indexesFor<T>(descriptor);
    final next = descriptor.applyPatch(current, patch);
    // Principal-key immutability: a patch may not move the entity to another
    // key. Accepting it would leave the row under the old storedKey holding an
    // entity keyed elsewhere — the duplicate the next upsert creates — which
    // InMemoryZfaStore.compareAndSet already rejects with store.cas.key.
    if (_storedKeyFor(descriptor, descriptor.zfaPrincipalKeyOf(next)) !=
        storedKey) {
      throw AppFailure.boundaryViolation(
        message:
            'patching "${descriptor.typeName}" under "$key" produced an '
            'entity keyed "${descriptor.zfaPrincipalKeyOf(next)}"; the '
            'principal key is immutable',
        violations: const <FieldViolation>[],
        code: 'store.patch.key',
      );
    }
    final updates = prepareUpdates(
      handles,
      current,
      next,
      changedPaths: patch.changedPaths,
    );
    bucket[storedKey] = next;
    recordPatched(bucketKey, updates, storedKey);
    return next;
  }

  bool deleteRaw<T extends ZorphyEntityBase<Object?>>(
    ZorphyEntityDescriptor<T> descriptor,
    Object key, {
    List<_MaintainedIndex>? indexes,
  }) {
    final bucketKey = _bucketKeyFor(descriptor);
    final bucket = data[bucketKey];
    if (bucket == null) return false;
    final storedKey = _storedKeyFor(descriptor, key);
    final removed = bucket[storedKey] as T?;
    if (removed == null) return false;
    final handles = indexes ?? indexesFor<T>(descriptor);
    bucket.remove(storedKey);
    forgetChanges(handles, storedKey, removed);
    return true;
  }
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
  _MaintainedIndex._(
    this.name,
    this.paths,
    this.fieldPointers,
    this._tupleOf,
    this._valuesOf,
  );

  static _MaintainedIndex of<T extends ZorphyEntityBase<Object?>>(
    ZfaStoreIndex<T> index,
  ) => _MaintainedIndex._(
    index.name,
    index.paths,
    <String>[for (final field in index.fields) field.pointer],
    (entity) => _indexTuple(index, entity),
    (entity) => _indexValues(index, entity),
  );

  /// The declaration's field pointers in tuple order — the identity a
  /// maintained handle is reconciled by (issue #687: the name alone is not
  /// enough; two indexes can share a name and read different fields).
  final List<String> fieldPointers;

  /// The tuple of [entity] under [index], computed from [index]'s own fields.
  ///
  /// Only built once [zfaStoreIndexReadable] proved the component getters are
  /// readable at [T] — the by-name xray seam's widened base-typed descriptor
  /// defers index maintenance instead (issue #566), and the concrete-typed
  /// access that rebuilds the handles passes its concrete [T], so the typed
  /// getter read and the entity cast both hold.
  static List<Object?> _indexValues<T extends ZorphyEntityBase<Object?>>(
    ZfaStoreIndex<T> index,
    ZorphyEntityBase<Object?> entity,
  ) => <Object?>[for (final field in index.fields) field.get(entity as T)];

  static String _indexTuple<T extends ZorphyEntityBase<Object?>>(
    ZfaStoreIndex<T> index,
    ZorphyEntityBase<Object?> entity,
  ) => zfaIndexTupleKey(_indexValues(index, entity));

  final String name;
  final Set<String> paths;
  final String Function(ZorphyEntityBase<Object?> entity) _tupleOf;
  final List<Object?> Function(ZorphyEntityBase<Object?> entity) _valuesOf;
  final Map<String, _IndexEntry> _byTuple = <String, _IndexEntry>{};

  /// The tuple of [entity] as raw component values.
  List<Object?> valuesOf(ZorphyEntityBase<Object?> entity) => _valuesOf(entity);

  /// Adds [key] under [entity]'s tuple, answering the tuple whose key set
  /// changed, or `null` when it already held the key.
  String? record(ZorphyEntityBase<Object?> entity, String key) {
    final values = _valuesOf(entity);
    return recordTuple(zfaIndexTupleKey(values), values, key);
  }

  /// Adds [key] under the canonical [tuple] carrying [values], answering the
  /// tuple whose key set changed, or `null` when it already held the key.
  String? recordTuple(String tuple, List<Object?> values, String key) {
    final entry = _byTuple.putIfAbsent(tuple, () => _IndexEntry(values));
    return entry.keys.add(key) ? tuple : null;
  }

  /// Removes [key] from [entity]'s tuple, if the tuple held it.
  ///
  /// Answers nothing: a key leaving a tuple is observed through its own key
  /// revision, so no caller needs the tuple back (see
  /// [_StoreIndexes.forgetChanges]).
  void forget(ZorphyEntityBase<Object?> entity, String key) =>
      forgetTuple(_tupleOf(entity), key);

  /// Removes [key] from the canonical [tuple], if it held it.
  void forgetTuple(String tuple, String key) {
    final entry = _byTuple[tuple];
    if (entry == null) return;
    if (!entry.keys.remove(key)) return;
    if (entry.keys.isEmpty) _byTuple.remove(tuple);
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
