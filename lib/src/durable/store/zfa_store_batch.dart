part of 'zfa_store.dart';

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
  final Map<(String, String, String), ZorphyEntityBase<Object?>?> _staged =
      <(String, String, String), ZorphyEntityBase<Object?>?>{};
  final Set<(String, String)> _buckets = <(String, String)>{};
  final Set<(String, String, Object)> _keys = <(String, String, Object)>{};
  Result<ZfaStoreMutation, AppFailure>? _committed;
  bool _settled = false;

  /// Stages an insert or replace of [entity].
  void upsert<T extends ZorphyEntityBase<Object?>>(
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
        () => _store._indexes.indexesFor<T>(descriptor),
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
  T? patch<T extends ZorphyEntityBase<Object?>>(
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
        () => _store._indexes.indexesFor<T>(descriptor),
      ),
    );
    return next;
  }

  /// Stages a removal of [key], reporting whether this batch's staged view
  /// holds one.
  bool delete<T extends ZorphyEntityBase<Object?>>(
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
        () => _store._indexes.indexesFor<T>(descriptor),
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
    // A batch staged before a dispose must not mutate or notify the disposed
    // store. The store guards the commit here — after the settled check, so a
    // re-read of an already-committed batch still answers its cached result —
    // making an uncommitted batch refuse against a disposed store.
    _store._ensureOpen();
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
      final bucketKey = _bucketKeyFor(operation.descriptor);
      final storedKey = _storedKeyFor(operation.descriptor, operation.key);
      touchedBuckets.putIfAbsent(
        bucketKey,
        () => _store._indexes.data.containsKey(bucketKey),
      );
      touchedEntries.putIfAbsent((
        bucketKey.$1,
        bucketKey.$2,
        storedKey,
      ), () => _store._indexes.data[bucketKey]?[storedKey]);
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
          _store._indexes.data.remove(bucketKey);
          continue;
        }
        // The bucket existed when the batch recorded it, so this normally
        // reads it; `??=` keeps the defensive re-create for a bucket the store
        // no longer holds (a mid-apply dispose).
        final bucket = _store._indexes.data[bucketKey] ??= <String, Object>{};
        if (entry.value == null) {
          bucket.remove(storedKey);
        } else {
          bucket[storedKey] = entry.value!;
        }
      }
      _store._indexes.clearMaintained();
      _store._revisions.discardIndexTouches();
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
    // Untracked for the same reason as [_StoreRevisions.notify]: the batch's own bump must
    // not subscribe an effect that committed it to the store revision (#271).
    final next = zfaUntracked(() => _store._revisions.revisionSignal.value) + 1;
    final typeNames = _buckets.map((bucket) => bucket.$1).toSet();
    zfaBatch(() {
      for (final typeName in typeNames) {
        _store._revisions.touchType(typeName, next);
      }
      for (final key in _keys) {
        _store._revisions.touchKey(key, next);
      }
      _store._revisions.flushIndexTouches(next);
      _store._revisions.revisionSignal.value = next;
    });
    // One report for the whole batch, after its single bump drained: a batch
    // is one committed change, so a feed listener never sees it mid-batch.
    _store._revisions.dispatchCommitListeners(
      ZfaStoreCommit(
        revision: next,
        keys: <ZfaStoreKeyRef>[
          for (final entry in entries)
            ZfaStoreKeyRef(
              kind: entry.kind,
              typeName: entry.typeName,
              principalKey: entry.key,
            ),
        ],
      ),
    );
    _store._revisions.dispatchChangeListeners();
    // One mutation report for the whole batch, after its single bump drained:
    // a batch is one committed change, so a feed listener never sees it
    // mid-batch. An empty batch returned above without touching the store and
    // without emitting.
    _store._revisions.telemetry?.record(
      zfaMetricRecord(
        name: 'zfa.store.mutation',
        timestamp: _store._revisions.telemetryClock.now,
        traceId: 'zfa.store',
        value: entries.length.toDouble(),
        attributes: <String, Object?>{
          'batch': true,
          'touchedTypes': typeNames.length,
          'touchedKeys': _keys.length,
        },
      ),
    );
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
    // Resolve the handles now, at commit time: staging may have captured them
    // before an index rebuild (a descriptor hot-swap) replaced the bucket's.
    final indexes = operation.indexesResolver();
    var entity = operation.entity;
    switch (operation.kind) {
      case ZfaStoreMutationKind.upsert:
        _store._indexes.putRaw(
          descriptor,
          operation.key,
          operation.entity!,
          indexes: indexes,
        );
      case ZfaStoreMutationKind.patch:
        entity = _store._indexes.patchRaw(
          descriptor,
          operation.key,
          operation.patch!,
          indexes: indexes,
        );
      case ZfaStoreMutationKind.delete:
        _store._indexes.deleteRaw(descriptor, operation.key, indexes: indexes);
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
    final overlay = <(String, String, String), ZorphyEntityBase<Object?>?>{};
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
              : _store._indexes.rawRead(descriptor, operation.key);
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
          // Principal-key immutability for batch patches: the patched entity
          // must stay keyed under the operation's key, matching the single
          // patch and compareAndSet (store.patch.key). Without this a batch
          // commits the same drift the single path now refuses.
          if (_storedKeyFor(descriptor, descriptor.zfaPrincipalKeyOf(next)) !=
              _storedKeyFor(descriptor, operation.key)) {
            violations.add(
              FieldViolation(
                path:
                    '/operations/$index/${descriptor.zfaPrincipalKeyField.name}',
                expected: 'an entity under ${operation.key}',
                actual: 'an entity keyed ${descriptor.zfaPrincipalKeyOf(next)}',
                code: 'store.patch.key',
              ),
            );
          }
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
    ZorphyEntityBase<Object?> entity,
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
    final bucket = _bucketKeyFor(descriptor);
    return (bucket.$1, bucket.$2, _storedKeyFor(descriptor, key));
  }

  /// The entity under [key] in this batch's staged view, or `null`.
  T? _current<T extends ZorphyEntityBase<Object?>>(
    ZorphyEntityDescriptor<T> descriptor,
    Object key,
  ) {
    final identity = _identityOf(descriptor, key);
    if (_staged.containsKey(identity)) return _staged[identity] as T?;
    return _store._indexes.rawRead<T>(descriptor, key);
  }

  /// Records [operation] in the staged view and the touched scopes.
  void _stage(_ZfaStoreOperation operation) {
    _operations.add(operation);
    final identity = _identityOf(operation.descriptor, operation.key);
    _staged[identity] = operation.entity;
    _buckets.add((identity.$1, identity.$2));
    _keys.add(identity);
  }

  /// Runs [mutations] as one staged change: the body of [ZfaStore.batch].
  ///
  /// An exception thrown by [mutations] before it commits discards the staged
  /// operations and propagates unchanged. A commit is final: when the callback
  /// committed and then threw, the applied writes stay applied.
  static ZfaStoreMutation _run(
    ZfaStore store,
    void Function(ZfaStoreBatch batch) mutations,
  ) {
    store._ensureOpen();
    final batch = ZfaStoreBatch._(store);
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

  /// Runs [mutations] as one staged change, folding the outcome: the body of
  /// [ZfaStore.batchResult].
  static Result<ZfaStoreMutation, AppFailure> _runResult(
    ZfaStore store,
    void Function(ZfaStoreBatch batch) mutations,
  ) {
    final batch = ZfaStoreBatch._(store);
    try {
      store._ensureOpen();
      mutations(batch);
      return batch._committed ?? batch.commit();
    } on Object catch (error, stackTrace) {
      // A commit is final: once the callback committed, discarding is a no-op
      // and the writes it applied cannot be rolled back here.
      batch._discard();
      return Result<ZfaStoreMutation, AppFailure>.err(
        error is AppFailure ? error : _normalizeFailure(error, stackTrace),
      );
    }
  }

  /// Normalizes a raw error into a typed [AppFailure] for the batch boundary,
  /// surviving an error whose string form throws (issue #868): [AppFailure.from]
  /// builds the message from `error.toString()`, so an unprintable error would
  /// otherwise escape the boundary as a raw throw instead of a typed failure.
  /// Answers a generic [UnexpectedFailure] in that case; the adapter still maps
  /// it to its own `store.batch.failed` [StorageFailure].
  static AppFailure _normalizeFailure(Object error, StackTrace stackTrace) {
    try {
      return AppFailure.from(error, stackTrace);
    } on Object catch (_) {
      // The error's `toString()` threw while building the message. The batch
      // boundary answers a typed failure, never a throw, so fall back to a
      // generic typed failure carrying no text from the unprintable error.
      // WORKAROUND(appfailure-unprintable-tostring):
      // https://github.com/arrrrny/zuraffa_core/issues/868 —
      // .workarounds/appfailure-unprintable-tostring/workaround.md
      return UnexpectedFailure.fromTrusted(
        message: 'unprintable error',
        isRetryable: false,
      );
    }
  }

  void _discard() => _settled = true;

  void _ensureOpen() {
    if (_settled) {
      throw StateError('ZfaStoreBatch has been settled');
    }
  }
}
