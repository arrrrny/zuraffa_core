part of 'zfa_store.dart';

/// The reactive watch builders and scoped readers of a [ZfaStore].
///
/// Every member here reads the store's data without mutating it: the scoped
/// reads subscribe the calling node to exactly the revision scope a change of
/// which can alter the answer, and the watches turn that into a cancellable
/// push-style handle. Candidate readers are the lazy source every query read
/// builds on.
final class _StoreWatches {
  _StoreWatches(this._store);

  final ZfaStore _store;

  /// Reads the entity stored under [key], subscribing the reading node to that
  /// key's revision only.
  ///
  /// This is the opt-in narrow read: a node that reads through it recomputes
  /// when *this* key changes and never for a sibling key or another type.
  T? readScoped<T extends ZorphyEntityBase<Object?>>(
    ZorphyEntityDescriptor<T> descriptor,
    Object key,
  ) {
    _store._revisions
        .keyRevisionFor(
          _bucketKeyFor(descriptor),
          _storedKeyFor(descriptor, key),
        )
        .value;
    return _store._indexes.rawRead<T>(descriptor, key);
  }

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
  ) {
    return _store._indexes.storedKeyFor(descriptor, key).flatMap<T?>((
      storedKey,
    ) {
      _store._revisions
          .keyRevisionFor(_bucketKeyFor(descriptor), storedKey)
          .value;
      return _store._indexes.rawReadResult<T>(descriptor, key);
    });
  }

  /// Reads every entity of [descriptor]'s type, subscribing the reading node to
  /// that type's revision only.
  ///
  /// Every bucket sharing the type's `typeName` is covered, so a mutation
  /// through a second descriptor of the same type still notifies the reader.
  List<T> readAllScoped<T extends ZorphyEntityBase<Object?>>(
    ZorphyEntityDescriptor<T> descriptor,
  ) {
    _store._revisions.typeRevisionFor(descriptor.typeName).value;
    return _store._indexes.rawReadAll<T>(descriptor);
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
  ZfaWatch<T?> watchDocument<T extends ZorphyEntityBase<Object?>>(
    ZorphyEntityDescriptor<T> descriptor,
    Object key,
  ) {
    _store._ensureOpen();
    final owner = _store._revisions.owner;
    final signal = ZfaSignal<T?>(
      owner,
      _store._indexes.rawRead<T>(descriptor, key),
    );
    final effect = ZfaEffect(owner, () {
      signal.value = readScoped<T>(descriptor, key);
    });
    return ZfaWatch<T?>(signal, effect);
  }

  /// A cancellable watch over the single entity stored under [key], answered as
  /// a [Result] before any subscription is made.
  ///
  /// The non-throwing twin of [watchDocument]: an unaddressable key answers
  /// `Err(AppFailure(code: 'key.unsupported'))` and mints no watch and no
  /// effect, so nothing can emit from a refused scope. A good key behaves
  /// exactly as [watchDocument].
  Result<ZfaWatch<T?>, AppFailure> watchDocumentResult<
    T extends ZorphyEntityBase<Object?>
  >(ZorphyEntityDescriptor<T> descriptor, Object key) {
    return _store._indexes.storedKeyFor(descriptor, key).flatMap<ZfaWatch<T?>>((
      _,
    ) {
      _store._ensureOpen();
      final owner = _store._revisions.owner;
      final signal = ZfaSignal<T?>(
        owner,
        _store._indexes.rawRead<T>(descriptor, key),
      );
      final effect = ZfaEffect(owner, () {
        signal.value = readScoped<T>(descriptor, key);
      });
      return Ok(ZfaWatch<T?>(signal, effect));
    });
  }

  /// A cancellable watch over every entity of [descriptor]'s type, recomputed
  /// only when that type changes.
  ZfaWatch<List<T>> watchAll<T extends ZorphyEntityBase<Object?>>(
    ZorphyEntityDescriptor<T> descriptor,
  ) {
    _store._ensureOpen();
    final owner = _store._revisions.owner;
    final signal = ZfaSignal<List<T>>(
      owner,
      _store._indexes.rawReadAll<T>(descriptor),
    );
    final effect = ZfaEffect(owner, () {
      signal.value = readAllScoped<T>(descriptor);
    });
    return ZfaWatch<List<T>>(signal, effect);
  }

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
  ) {
    _store._ensureOpen();
    final owner = _store._revisions.owner;
    // Seed the signal untracked: a tracked seed would subscribe the calling
    // node to the query's scopes (the watch's own effect already covers the
    // watch), double-evaluating and over-subscribing the caller.
    final signal = ZfaSignal<List<T>>(
      owner,
      zfaUntracked(() => query.allScoped()),
    );
    final effect = ZfaEffect(owner, () {
      signal.value = query.watched();
    });
    return ZfaWatch<List<T>>(signal, effect);
  }

  /// A cancellable watch over a value derived from this store.
  ///
  /// [read] computes the current value once, untracked. [tracked] recomputes
  /// it inside the watch's effect, so it must read through the scoped store
  /// apis ([readScoped], [watchCandidates], …) and never the store-wide
  /// revision unless a store-wide subscription is what it wants. The
  /// aggregate watches of a [ZfaQuery] ([ZfaQuery.watchFirst],
  /// [ZfaQuery.watchCount], [ZfaQuery.watchExists]) are built on it.
  ZfaWatch<R> watchValue<R>(R Function() read, R Function() tracked) {
    _store._ensureOpen();
    final owner = _store._revisions.owner;
    final signal = ZfaSignal<R>(owner, zfaUntracked(read));
    final effect = ZfaEffect(owner, () {
      signal.value = tracked();
    });
    return ZfaWatch<R>(signal, effect);
  }

  /// Subscribes the current reactive node to [descriptor]'s type revision.
  void subscribeType<T extends ZorphyEntityBase<Object?>>(
    ZorphyEntityDescriptor<T> descriptor,
  ) {
    _store._revisions.typeRevisionFor(descriptor.typeName).value;
  }

  /// The entities [plan] selects, lazily, without subscribing anything.
  ///
  /// The candidate source every read builds on: a scan walks the buckets of
  /// the plan's `typeName`, an index plan walks that index's candidate keys.
  /// [readCandidates] materializes it; a query's aggregates consume it
  /// without materializing a result list.
  ///
  /// An index plan whose own bucket holds no rows while a sibling bucket of
  /// the same typeName does falls back to the scan, so the plan does not drop
  /// those rows (zuraffa_core#687); the full filter still applies downstream
  /// in [ZfaQuery._collect].
  Iterable<T> candidatesOf<T extends ZorphyEntityBase<Object?>>(
    ZfaQueryPlan<T> plan,
  ) {
    if (_fallsBackToScan(plan)) return _scanCandidates<T>(plan.descriptor);
    if (plan.isScan) return _scanCandidates<T>(plan.descriptor);
    final rows = _store._indexes.data[_bucketKeyFor(plan.descriptor)];
    if (rows == null) return <T>[];
    return _store._indexes
        .candidateKeys(plan)
        .map((key) => rows[key])
        .whereType<T>();
  }

  /// Whether [plan] must answer through the full scan rather than its own
  /// bucket: an index plan whose bucket holds no rows while a sibling bucket
  /// of the same typeName holds some. Without this the index plan returns an
  /// empty candidate set and drops the sibling rows the scan path returns
  /// (zuraffa_core#687).
  bool _fallsBackToScan<T extends ZorphyEntityBase<Object?>>(
    ZfaQueryPlan<T> plan,
  ) {
    if (plan.isScan) return false;
    final ownBucket = _bucketKeyFor(plan.descriptor);
    final ownRows = _store._indexes.data[ownBucket];
    if (ownRows != null && ownRows.isNotEmpty) return false;
    return _hasSiblingBucketRows(plan.descriptor.typeName, ownBucket);
  }

  /// Whether any bucket other than [ownBucket] with this [typeName] holds rows.
  bool _hasSiblingBucketRows(String typeName, (String, String) ownBucket) =>
      _store._indexes.data.entries.any(
        (entry) =>
            entry.key.$1 == typeName &&
            (entry.key.$1 != ownBucket.$1 || entry.key.$2 != ownBucket.$2) &&
            entry.value.isNotEmpty,
      );

  /// Every entity of [descriptor]'s type across all its buckets, lazily.
  Iterable<T> _scanCandidates<T extends ZorphyEntityBase<Object?>>(
    ZorphyEntityDescriptor descriptor,
  ) => _store._indexes.data.entries
      .where((entry) => entry.key.$1 == descriptor.typeName)
      .expand((entry) => entry.value.values)
      .whereType<T>();

  /// The entities [plan] selects, without subscribing anything.
  List<T> readCandidates<T extends ZorphyEntityBase<Object?>>(
    ZfaQueryPlan<T> plan,
  ) => candidatesOf<T>(plan).toList(growable: true);

  /// The entities [plan] selects, subscribing the current reactive node to the
  /// scopes a mutation of which can change that set: the plan's index scope and
  /// every candidate key.
  ///
  /// The candidate-key subscriptions carry the LEAVING side of a tuple change:
  /// index maintenance queues a tuple touch only when a key enters a tuple
  /// ([_StoreIndexes.recordChanges]), so a key leaving it is observed through
  /// its own key revision here. A change that stops subscribing candidate keys
  /// must restore the leaving-side touches.
  Iterable<T> watchCandidates<T extends ZorphyEntityBase<Object?>>(
    ZfaQueryPlan<T> plan,
  ) {
    final descriptor = plan.descriptor;
    final bucket = _bucketKeyFor(descriptor);
    if (_fallsBackToScan(plan)) {
      // The scan fallback subscribes the type revision so the watch re-runs
      // when any bucket of the type changes (zuraffa_core#687).
      _store._revisions.typeRevisionFor(descriptor.typeName).value;
      return _scanCandidates<T>(descriptor);
    }
    if (plan.isScan) {
      _store._revisions.typeRevisionFor(descriptor.typeName).value;
      return candidatesOf<T>(plan);
    }
    final index = plan.index!;
    if (plan.kind == ZfaIndexPlanKind.equality) {
      _store._revisions
          .tupleRevisionFor(bucket, index.name, zfaIndexTupleKey(plan.values))
          .value;
    } else {
      _store._revisions.indexRevisionFor(bucket, index.name).value;
    }
    final keys = _store._indexes.candidateKeys(plan);
    for (final key in keys) {
      _store._revisions.keyRevisionFor(bucket, key).value;
    }
    final rows = _store._indexes.data[bucket];
    if (rows == null) return <T>[];
    return keys.map((key) => rows[key]).whereType<T>();
  }

  /// The entities [plan] selects, subscribing as [watchCandidates] does.
  List<T> watchPlan<T extends ZorphyEntityBase<Object?>>(
    ZfaQueryPlan<T> plan,
  ) => watchCandidates<T>(plan).toList(growable: true);
}
