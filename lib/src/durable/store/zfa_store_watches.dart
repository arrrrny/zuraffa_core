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
    // The seed is computed untracked: building a watch must not subscribe the
    // calling node to the query scopes (a tracked seed did, and the effect's
    // [query.watched] re-evaluated the result — the double evaluation). Only
    // the effect tracks, so the builder stays a plain observer.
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

  /// Whether [plan] must be evaluated as a scan because a sibling bucket —
    /// same `typeName`, different principal-key field — holds rows that an index
    /// plan would drop (issue #687). An index plan reads one bucket; when the
    /// type has other non-empty buckets, scanning sees every row and stays
    /// consistent with the type-wide reads ([readAllScoped] / [watchAll]).
    bool _planScansSiblings<T extends ZorphyEntityBase<Object?>>(
      ZfaQueryPlan<T> plan,
    ) {
      if (plan.isScan) return false;
      final typeName = plan.descriptor.typeName;
      final bucket = _bucketKeyFor(plan.descriptor);
      for (final entry in _store._indexes.data.entries) {
        if (entry.key.$1 != typeName) continue;
        if (entry.key == bucket) continue;
        if (entry.value.isNotEmpty) return true;
      }
      return false;
    }

    /// The entities [plan] selects, lazily, without subscribing anything.
    ///
    /// The candidate source every read builds on: a scan walks the buckets of
    /// the plan's `typeName`, an index plan walks that index's candidate keys.
    /// [readCandidates] materializes it; a query's aggregates consume it
    /// without materializing a result list. When a sibling bucket holds rows,
    /// the index plan falls back to a scan so no row of the type is dropped
    /// (issue #687).
    Iterable<T> candidatesOf<T extends ZorphyEntityBase<Object?>>(
      ZfaQueryPlan<T> plan,
    ) {
      if (plan.isScan || _planScansSiblings(plan)) {
        final typeName = plan.descriptor.typeName;
        return _store._indexes.data.entries
            .where((entry) => entry.key.$1 == typeName)
            .expand((entry) => entry.value.values)
            .whereType<T>();
      }
      final rows = _store._indexes.data[_bucketKeyFor(plan.descriptor)];
      if (rows == null) return <T>[];
      return _store._indexes
          .candidateKeys(plan)
          .map((key) => rows[key])
          .whereType<T>();
    }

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
    // Degrade to a scan subscription exactly when [candidatesOf] does, so a
    // watch that sees the sibling rows is also notified of their changes
    // (issue #687: the subscription and the candidate set must agree).
    if (plan.isScan || _planScansSiblings(plan)) {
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
    for (final key in _store._indexes.candidateKeys(plan)) {
      _store._revisions.keyRevisionFor(bucket, key).value;
    }
    return candidatesOf<T>(plan);
  }

  /// The entities [plan] selects, subscribing as [watchCandidates] does.
  List<T> watchPlan<T extends ZorphyEntityBase<Object?>>(
    ZfaQueryPlan<T> plan,
  ) => watchCandidates<T>(plan).toList(growable: true);
}
