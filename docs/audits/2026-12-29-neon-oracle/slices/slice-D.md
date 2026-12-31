# Slice D Audit Report — Normalized Store Subsystem (`lib/src/durable/store/**`) @ `6c702ba`

**Scope**: 15 files (`lib/src/durable/store/*.dart`), **4,314 LOC** (`wc -l` verified) + cross-checked `lib/src/runtime/descriptor/zfa_descriptor_key.dart` (69 LOC), `lib/src/runtime/signals/zfa_signals.dart` (427 LOC), `lib/src/durable/profile/zfa_profile_scope.dart` (129 LOC), `lib/src/persistence/persistent_store_adapter.dart` (531 LOC, sibling check), and all 21 test files in `test/unit/store/` + `test/durable/profile/zfa_profile_scope_test.dart` + `test/conformance/in_memory_storage_conformance_test.dart` + `test/persistence/persistence_gap_test.dart`.
**Pinned contract sources verified**: `zuraffa_core@8.0.0-dev.70`, `Dart SDK 3.14.0`, `zorphy_annotation@3.11.7` (`lib/src/zorphy_field.dart`, `zorphy_query_predicates.dart`, `zorphy_entity_descriptor.dart`, `boundary.dart`, `patch.dart`, `patch_base.dart`, `patch_values.dart`, `patch_wire.dart`, `archetype_bases.dart`, `query/field.dart`), `lints@6.1.0` (`strict-casts`, `strict-inference`, `strict-raw-types`).
**Validation run**: `dart --suppress-analytics format --output=none --set-exit-if-changed lib/src/durable/store test/unit/store` → **PASS** (36 files, 0 changed). `dart analyze` / `dart test` / `gh run list` blocked by shell sandbox denying `~/.pub-cache` and `~/.config/gh` (no files modified; working tree untouched).
**Excluded open issues (not re-reported)**: `#633`, `#634`, `#635`, `#636`, `#655`, `#656` (plus `#451`–`#654` index).

---

## 1. Architectural Strengths & Design Weaknesses (SWOT Input)

### Strengths
- **Reflection-free, AOT-safe descriptor architecture**: Every key, diff, patch, wire codec, and index operates through `ZorphyEntityDescriptor<T>` (`zfa_store.dart`, `zfa_type_registry.dart`) with zero `dart:mirrors`.
- **Canonical wire-based principal-key identity**: `zfaPrincipalKeyDigest` (`zfa_principal_key.dart`) avoids isolate-randomized `hashCode`, type-tags JSON scalars (`i1` vs `s"1"`), normalizes `-0.0` → `0.0`, and sorts map keys (`zfa_principal_key_test.dart`, `zfa_principal_key_round_trip_test.dart`).
- **Coarse-to-fine numeric index normalization & NUL-delimited composite tuples**: `_zfaIndexComponentText` (`zfa_index.dart:96-111`) unifies `int`/`double` integral equality (`2 == 2.0`), and JSON-escaped components joined by `\u0000` make prefix lookups injective (`zfa_index_test.dart:80-115`).
- **Bounded top-k & streaming windowing**: `ZfaQuery._topK` (`zfa_query.dart:256-277`) uses `SplayTreeSet<(T, int)>` with insertion-sequence tie-break (preventing equal-key drops across buckets), while unordered `limit`/`firstOrNull`/`exists` short-circuit lazily (`zfa_query_window_test.dart`).
- **Coalesced single-drain batching & self-write guard**: `_StoreRevisions.notify` (`zfa_store_revisions.dart:285-298`) and `ZfaStoreBatch._commitOperations` (`zfa_store_batch.dart:199-209`) bundle scoped + global ticks inside one `zfaBatch` and use `zfaUntracked` to prevent self-re-entry (`zfa_store_watch_test.dart:408-499`).

### Design Weaknesses (Systemic Patterns)
- **Exact-equality path/key shortcuts break under `zorphy_annotation@3.11.7` nested/collection features**: Index invalidation uses `Set.intersection` instead of `zorphyConflictPath` (#1); `_sameIndexes` compares names only (#10b); `zfaCanonicalKeyText` omits cycle/depth guards and non-`Uint8List` `TypedData` (#13b).
- **Inconsistent invariant enforcement between direct store writes and batch/adapter paths**: `ZfaStore.upsert`/`patch` skip `validateKey` and principal-key-immutability checks that `ZfaStoreBatch` / `compareAndSet` enforce (#5, #13a); `ZfaStore.batchResult` leaks exceptions outside `try` (#2); `ZfaStore.seedFromWire` lacks batch atomicity (#12).
- **Lifecycle and signal-ownership leaks across watch/profile boundaries**: `ZfaWatch.dispose` orphans `_signal` in `_ownerState._nodes` (#8); `profile.dispose` leaves dead entries in `_profiles` (#6); `InMemoryZfaStore.watchQuery` (and sibling `PersistentStoreDataSource.watchQuery`) drops `controller.close()` on cancel (#3).
- **Index-vs-scan equivalence gaps**: Non-canonical filter values crash indexed queries (#7); indexed queries ignore sibling buckets of the same `typeName` (#10c); `ZorphyIndex.unique` is never enforced (#10d).

---

## 2. Verified, High-Confidence NEW Gaps

### 1. `prepareUpdates` uses exact `Set.intersection` on `changedPaths`, silently skipping index maintenance on `@ZorphyIndex.path` nested indexes and collection/nested patches — **High**
- **Location**: `lib/src/durable/store/zfa_store_indexes.dart:152-156` (`_StoreIndexes.prepareUpdates`); verified against `zorphy_annotation@3.11.7` `lib/src/zorphy_field.dart:351-360` (`ZorphyIndex.path`), `lib/src/patch_base.dart:58-82` (`PatchBase.changedPaths`), `lib/src/patch_values.dart:179-184` (`zorphyConflictPath`).
- **Quoted code**:
  ```dart
  for (final index in indexes) {
    if (changedPaths != null &&
        index.paths.intersection(changedPaths).isEmpty) {
      continue;
    }
  ```
- **Mechanism & failure**: Replacing a nested object wholesale (`patch.changedPaths == {'/current'}`) misses any `@ZorphyIndex.path(['current.observedAtMillis'])` (`index.paths == {'/current/observedAtMillis'}`); conversely, a `ListPatchDelta`/`MapPatchDelta`/`PatchNested` (`{'/tags/0'}` or `{'/address/street'}`) misses an index on `'/tags'` or `'/address'`. The index keeps the stale tuple, indexed equality/range queries silently return `[]` for updated rows, and a later `delete` leaves a permanent phantom key in the old tuple.
- **Mask**: `test/unit/store/zfa_index_test.dart:550-585` only patches flat top-level scalar fields (`/name`, `/price`).
- **Single-PR fix**: Replace `index.paths.intersection(changedPaths).isEmpty` with a token-boundary overlap check reusing `zorphyConflictPath(indexPath, changedPath) != null` from `zorphy_annotation`; add regression tests for both parent-replace over nested index path and nested/delta patch over parent index path.

### 2. `ZfaStoreBatch._runResult` calls `_ensureOpen()` and `batch.commit()` outside `try`, throwing raw exceptions out of `Result`-returning `ZfaStore.batchResult` — **High**
- **Location**: `lib/src/durable/store/zfa_store_batch.dart:410-427` (`ZfaStoreBatch._runResult`).
- **Quoted code**:
  ```dart
  static Result<ZfaStoreMutation, AppFailure> _runResult(
    ZfaStore store,
    void Function(ZfaStoreBatch batch) mutations,
  ) {
    store._ensureOpen();
    final batch = ZfaStoreBatch._(store);
    try {
      mutations(batch);
    } on Object catch (error, stackTrace) {
      batch._discard();
      return Result<ZfaStoreMutation, AppFailure>.err(
        AppFailure.from(error, stackTrace),
      );
    }
    return batch._committed ?? batch.commit();
  }
  ```
- **Mechanism & failure**: Every mid-apply throw (e.g., `AppFailure(key.unsupported)` from `prepareUpdates` on `double.nan` in an indexed field, a throwing `applyPatch`, or a disposed store) escapes `ZfaStore.batchResult` as an uncaught exception instead of `Err(AppFailure)` (AGENTS.md rule 4, L2).
- **Mask**: `test/unit/store/zfa_store_batch_test.dart:257,531,551,572` and `test/unit/store/zfa_index_test.dart:630` only invoke `store.batch(...)`, never `store.batchResult(...)`; `in_memory_zfa_store_test.dart:519` hides it via `InMemoryZfaStore.batch`'s outer `try/catch`.
- **Single-PR fix**: Move `store._ensureOpen()` and `return batch._committed ?? batch.commit();` inside the `try` block (returning `Err(AppFailure.from(error, stackTrace))` on throw, preserving already-returned `AppFailure` when `error is AppFailure`); add `batchResult` rollback/disposed tests in `zfa_store_batch_test.dart`.

### 3. `InMemoryZfaStore.watchQuery` omits `controller.close()` in `onCancel` and force-unwraps `watch!.value`, throwing `TypeError` on mid-dispatch cancel (and re-arming a zombie debounce `Timer`) — **High**
- **Location**: `lib/src/durable/store/in_memory_zfa_store.dart:437-476` (`InMemoryZfaStore.watchQuery`); **sibling**: `lib/src/persistence/persistent_store_adapter.dart:410-452` (`PersistentStoreDataSource.watchQuery` — generated by `zuraffa_codegen`).
- **Quoted code**:
  ```dart
  void emit() {
    timer?.cancel();
    timer = null;
    if (controller.isClosed) return;
    ...
    final next = watch!.value;
  ...
  void detach() {
    timer?.cancel();
    timer = null;
    stop?.call();
    stop = null;
    watch?.dispose();
    watch = null;
  }
  ...
  onCancel: () {
    _watches.remove(controller)?.call();
  },
  ```
- **Mechanism & failure**: Because `_StoreRevisions.dispatchChangeListeners` (`zfa_store_revisions.dart:244`) iterates a snapshot of `_changeListeners`, if an earlier listener cancels the `watchQuery` subscription during dispatch, `onCancel` sets `watch = null` without closing `controller`. When `schedule()` runs next from that snapshot: (a) with `debounce == Duration.zero`, `emit()` passes `controller.isClosed` and crashes on `watch!.value` (`TypeError`); (b) with `debounce > Duration.zero`, `schedule()` creates a new `Timer` on the cancelled subscription that later crashes asynchronously on `watch!.value`.
- **Mask**: `test/unit/store/in_memory_zfa_store_test.dart:791-817` tests mid-dispatch cancel only on `adapter.watch()` (which DOES call `unawaited(controller.close())` at line 364), never on `adapter.watchQuery()`.
- **Single-PR fix**: Track a `cancelled = false` flag (set in `detach()`), bail early in `schedule()` and `emit()` when `cancelled || watch == null || controller.isClosed`, and call `unawaited(controller.close())` in `onCancel`; add mid-dispatch cancel tests for both immediate and debounced `watchQuery`. (File a separate `zuraffa_codegen` follow-up for the generated `PersistentStoreDataSource.watchQuery` sibling.)

### 4. `ZfaStoreBatch` caches `_MaintainedIndex` handle lists at staging time, permanently corrupting live indexes if handles are invalidated/rebuilt before `commit()` — **High**
- **Location**: `lib/src/durable/store/zfa_store_batch.dart:36,68,87,246-274`; `lib/src/durable/store/zfa_store_indexes.dart:95-115,295,322,346`.
- **Quoted code**:
  ```dart
  // zfa_store_batch.dart:36
  _store._indexes.indexesFor<T>(descriptor),
  ```
- **Mechanism & failure**: Each staged `_ZfaStoreOperation` captures the `_MaintainedIndex` list active during staging. If `_maintained[bucketKey]` is cleared/rebuilt before `commit()` (e.g., staging a plain/widened descriptor op on the same bucket, then another indexed op; or a nested aborted batch calling `clearMaintained()` followed by an indexed query), `_apply()` writes rows into `data[bucketKey]` while updating the **orphaned** handle list — leaving the live `_maintained[bucketKey]` permanently missing those rows.
- **Mask**: `test/unit/store/zfa_store_batch_test.dart` never interleaves handle eviction/rebuilds or mixed descriptors on one bucket between staging and `commit()`.
- **Single-PR fix**: Store a typed closure `List<_MaintainedIndex> Function()` (e.g. `() => _store._indexes.indexesFor<T>(descriptor)`) on `_ZfaStoreOperation` so concrete `T` is preserved while handle resolution happens fresh inside `_apply()` at commit time; add regression test in `zfa_store_batch_test.dart`.

### 5. `ZfaStore.patch`, `ZfaStoreBatch.patch`, and `ZfaDocument.update` permit principal-key drift, corrupting bucket slots and violating store normalization — **High**
- **Location**: `lib/src/durable/store/zfa_store_indexes.dart:322-335` (`_StoreIndexes.patchRaw`); `lib/src/durable/store/zfa_store_batch.dart:318-323` (`_validate`); `lib/src/durable/store/zfa_document.dart:64` (`ZfaDocument.update`).
- **Quoted code**:
  ```dart
  // zfa_store_indexes.dart:323-334
  final next = descriptor.applyPatch(current, patch);
  final updates = prepareUpdates(handles, current, next, changedPaths: patch.changedPaths);
  bucket[storedKey] = next;
  ```
- **Mechanism & failure**: Patching the principal-key field (e.g., `ProductPatch({'id': 'p2'})` on key `'p1'`) writes an entity with `id == 'p2'` under bucket slot `'p1'` (while `InMemoryZfaStore.compareAndSet` at `in_memory_zfa_store.dart:283-294` explicitly rejects key drift with `code: 'store.cas.key'`). `read('p2')` returns `null`, `read('p1')` returns `Product(id: 'p2')`, and a subsequent `upsert(Product(id: 'p2'))` creates duplicate `'p2'` entities in `readAll`. Likewise `ZfaDocument.update(next)` (`zfa_document.dart:64`) upserts `next` under `next`'s own key even if it differs from `_key`, leaving the document itself unchanged and silently writing a sibling row.
- **Mask**: `zfa_store_test.dart`, `zfa_store_batch_test.dart`, and `zfa_document_test.dart` only patch/update non-key fields (`name`, `price`).
- **Single-PR fix**: In `patchRaw` and `ZfaStoreBatch._validate`, verify `_storedKeyFor(descriptor, descriptor.zfaPrincipalKeyOf(next)) == storedKey`, rejecting drift with a typed `AppFailure.boundaryViolation(code: 'store.patch.key')` (and a `FieldViolation` in batch validation); verify `_storedKeyFor(_descriptor, _descriptor.zfaPrincipalKeyOf(next)) == _storedKeyFor(_descriptor, _key)` in `ZfaDocument.update`.

### 6. Disposing a profile `ZfaStore` directly never removes it from `_profiles`, poisoning `forProfile(scope)` with a disposed handle forever; `closeProfile` also omits `_ensureOpen()` — **High**
- **Location**: `lib/src/durable/store/zfa_store_lifecycle.dart:14-54` (`_StoreLifecycle.forProfile`, `closeProfile`, `dispose`).
- **Quoted code**:
  ```dart
  void closeProfile(ZfaProfileScope scope) {
    _store._profiles.remove(scope)?.dispose();
  }

  void dispose() {
    if (_store._disposed) return;
    _store._disposed = true;
    if (_store._isRoot) {
      for (final profile in _store._profiles.values.toList(growable: false)) {
        profile.dispose();
      }
      _store._profiles.clear();
    }
    ...
  }
  ```
- **Mechanism & failure**: Calling `work.dispose()` directly (where `work._isRoot == false`) leaves `_profiles[workScope] = work`. Every future `root.forProfile(workScope)` returns the disposed `work` handle (throwing `StateError` on every mutation) and strongly retains `work` until `root.dispose()`. Additionally, `closeProfile` never checks `_store._ensureOpen()` and allows any (even disposed) child handle to call `closeProfile(ZfaProfileScope.root)` and tear down the entire store tree.
- **Mask**: `test/durable/profile/zfa_profile_scope_test.dart:208-235` only tests `store.closeProfile(_work())` and `store.dispose()`, never `work.dispose()` or `disposedHandle.closeProfile(...)`.
- **Single-PR fix**: In `dispose()`, when `!_store._isRoot`, remove `_store._profileScope` from `_store._profiles` (if identical to `_store`); guard `closeProfile` with `_store._ensureOpen()` (and either refuse closing root from a non-root handle or document it explicitly); add regression tests in `zfa_profile_scope_test.dart`.

### 7. Indexed equality/prefix queries throw `AppFailure(key.unsupported)` on non-canonical filter literals (`double.nan`, `double.infinity`, `Uint8List`) while equivalent scans return `[]` — **Medium**
- **Location**: `lib/src/durable/store/zfa_index.dart:245-315` (`zfaPlanQuery`, `_Constraints._planFor`); `lib/src/durable/store/zfa_store_indexes.dart:250-258` (`candidateKeys`); `lib/src/durable/store/zfa_store_watches.dart:179` (`watchCandidates`).
- **Quoted code**:
  ```dart
  // zfa_store_watches.dart:177-180
  if (plan.kind == ZfaIndexPlanKind.equality) {
    _store._revisions
        .tupleRevisionFor(bucket, index.name, zfaIndexTupleKey(plan.values))
        .value;
  }
  ```
- **Mechanism & failure**: `where(ProductFields.price.equals(double.nan))` (or `double.infinity`) on an unindexed store evaluates `ZorphyEquals.matches` and returns `[]`. On a store declaring `@ZorphyIndex(#price)`, `zfaPlanQuery` selects an `equality` plan, and `handle.exact(plan.values)` / `watchCandidates` calls `zfaIndexTupleKey([double.nan])` → `zfaCanonicalKeyText` → **throws `AppFailure(code: 'key.unsupported')`** (breaking index-vs-scan equivalence).
- **Mask**: `test/unit/store/zfa_index_test.dart:102,600` tests `double.nan` only on writes and direct `zfaIndexTupleKey`, never inside `.where(ProductFields.price.equals(double.nan)).all()` or `watchQuery`.
- **Single-PR fix**: In `_Constraints._planFor` (or `zfaPlanQuery`), skip equality/prefix planning when any constrained equality value cannot be canonicalized (falling back to a scan, or returning empty candidates safely when the value cannot exist in any maintained index); add scan-vs-indexed parity tests for `double.nan` / `double.infinity`.

### 8. `ZfaWatch.dispose()` detaches `_effect` but never detaches `_signal` from `_store._revisions.owner`, leaking every disposed watch's signal and snapshot for the store's lifetime — **Medium**
- **Location**: `lib/src/durable/store/zfa_store_watches.dart:61-125,210-227` (`ZfaWatch`, `watchDocument`/`watchAll`/`watchQuery`/`watchValue`); `lib/src/runtime/signals/zfa_signals.dart:41-55` (`ZfaOwned`).
- **Quoted code**:
  ```dart
  // zfa_store_watches.dart:210-227
  final class ZfaWatch<T> {
    ZfaWatch._(this._signal, this._effect);
    final ZfaSignal<T> _signal;
    final ZfaEffect _effect;
    T get value => _signal.value;
    bool get isDisposed => _effect.isDisposed;
    void dispose() => _effect.dispose();
  }
  ```
- **Mechanism & failure**: Creating a `ZfaWatch` registers both `_signal` and `_effect` into `_ownerStates[_store._revisions.owner]._nodes`. Calling `watch.dispose()` only detaches `_effect`, leaving `_signal` (and its cached `List<T>` / `T?`) permanently referenced by the store's owner until `store.dispose()`, contradicting the doc at `zfa_store_watches.dart:50-53,198-203`. (Distinct from `#636`, which only prunes `_StoreRevisions` maps.)
- **Mask**: `test/unit/store/zfa_store_watch_test.dart:244-273` verifies only `isDisposed` and no recomputes, never owner node retention.
- **Single-PR fix**: On `ZfaWatch.dispose()`, cache `_lastValue = zfaUntracked(() => _signal.value)` (so `watch.value` still answers the last value after disposal) and call `_signal.dispose()` alongside `_effect.dispose()` (or mint `_signal` under a watch-private owner); add a leak test asserting disposed watches do not grow the store owner's retained graph.

### 9. `ZfaStore.watchQuery` calls `query.allScoped()` tracked (subscribing the minting reactive node to the whole type) and evaluates the query twice synchronously — **Medium**
- **Location**: `lib/src/durable/store/zfa_store_watches.dart:96-105` (`_StoreWatches.watchQuery`); contrast sibling `watchValue` at `:118-125`.
- **Quoted code**:
  ```dart
  ZfaWatch<List<T>> watchQuery<T extends ZorphyEntityBase<Object?>>(
    ZfaQuery<T> query,
  ) {
    _store._ensureOpen();
    final owner = _store._revisions.owner;
    final signal = ZfaSignal<List<T>>(owner, query.allScoped());
    final effect = ZfaEffect(owner, () {
      signal.value = query.watched();
    });
    return ZfaWatch<List<T>>._(signal, effect);
  }
  ```
- **Mechanism & failure**: `query.allScoped()` subscribes the currently-tracking `ZfaComputed`/`ZfaEffect` to the entire `typeName` revision (defeating scoped isolation when a watch is minted inside a reactive node, unlike `watchValue` which wraps `read` in `zfaUntracked`), and runs the full query filter+sort twice synchronously (once for `allScoped()`, immediately again inside `ZfaEffect`'s eager run via `query.watched()`).
- **Mask**: `test/unit/store/zfa_query_window_test.dart:616-636` pins untracked minting only on `watchValue`, never `watchQuery`.
- **Single-PR fix**: Compute the initial value via `zfaUntracked` (or evaluate once inside `ZfaEffect` when not inside a batch, and use `zfaUntracked(() => query.allScoped())` only as initial seed); add an untracked-minting test matching `zfa_query_window_test.dart:616`.

### 10. Secondary-index resolution & equivalence gaps: partial readability `StateError`, name-only `_sameIndexes`, multi-bucket indexed query drops, and unenforced `unique: true` — **Medium**
- **Location**:
  - (a) `lib/src/durable/store/zfa_store_indexes.dart:95-98,243-248` vs `lib/src/durable/store/zfa_index.dart:255`: `zfaPlanQuery` skips unreadable indexes per-index, while `indexesFor` returns `[]` if `!declaredIndexes.every(zfaStoreIndexReadable)`, causing `indexHandle`'s `.firstWhere` to throw `StateError: No element` when a descriptor mixes base-readable and concrete-only indexes (persists even after `#634`).
  - (b) `lib/src/durable/store/zfa_store_indexes.dart:121-129`: `_sameIndexes` checks only `existing[i].name != declared[i].name`; hot-swapping an index with the same custom `name` over different fields/order reuses stale handles; duplicate custom names cause `indexHandle.firstWhere` to select the wrong handle.
  - (c) `lib/src/durable/store/zfa_store_watches.dart:138-151`: `candidatesOf` scans all buckets with matching `typeName`, while indexed `candidatesOf` reads only `_bucketKeyFor(plan.descriptor)`, silently dropping rows stored via a second descriptor of the same `typeName`.
  - (d) `lib/src/durable/store/zfa_index.dart:49,196` (`zorphy_annotation@3.11.7` `zorphy_field.dart:317` `/// Whether the index enforces tuple uniqueness.`): `unique: true` is never enforced on `upsert`/`patch`/`batch` — duplicate tuples are silently stored.
- **Mask**: `zfa_index_test.dart` tests only same-bucket single descriptors, distinct index names, all-or-nothing readability, and checks `plan.index!.unique` only for planner score tie-breaking (`:263`).
- **Single-PR fix**: Split cleanly into focused PRs: (10a+b) maintain readable subset in `indexesFor` (or align `zfaPlanQuery` with `every(zfaStoreIndexReadable)`) and compare ordered field pointer lists `[f.pointer]` in `_sameIndexes`; (10c) fall back to scan when sibling buckets of `typeName` are non-empty (or document single-bucket scope); (10d) either enforce `unique: true` in `prepareUpdates` / `ZfaStoreBatch._validate` with a typed `AppFailure.conflict` or explicitly document it as planner-advisory.

### 11. Re-entrant writes during signal drain violate S8 drain-once and emit out-of-order `onCommit` revisions; throwing effect in `dispose()` aborts listener/map cleanup — **Medium**
- **Location**: `lib/src/durable/store/zfa_store_revisions.dart:285-357` (`_StoreRevisions.notify`, `publishAndClear`); `lib/src/runtime/signals/zfa_signals.dart:164-184` (`_drain`).
- **Quoted code**:
  ```dart
  // zfa_store_revisions.dart:291-306
  zfaBatch(() {
    touchType(bucket.$1, next);
    touchKey((bucket.$1, bucket.$2, _storedKeyFor(descriptor, key)), next);
    flushIndexTouches(next);
    _revision.value = next;
  });
  dispatchCommitListeners(ZfaStoreCommit(revision: next, keys: ...));
  ```
- **Mechanism & failure**: (a) If a `ZfaEffect` running inside `_drain()` (for rev 1) mutates the store (rev 2), inner `zfaBatch` returns while `_draining == true`, so rev 2's watchers have NOT run yet; inner `notify` still immediately dispatches `onCommit(revision: 2)` (violating S8 drain-once — watchers are stale — and delivering rev 2 **before** rev 1). (b) In `publishAndClear()` (`:331-357`), a throwing effect during `zfaBatch` aborts before lines 351-356 (`clear()`), permanently leaking all revision signals and `_changeListeners`/`_commitListeners` because `_disposed` is already `true`.
- **Mask**: `zfa_store_watch_test.dart:447` tests nested writes from `onChange` (after `_drain()` finishes), never from a `ZfaEffect` during `_drain()`; `zfa_store_watch_test.dart:801` has no throwing effect on `dispose()`.
- **Single-PR fix**: Queue `ZfaStoreCommit` / change notifications when draining and flush in FIFO revision order after the outermost drain finishes; wrap `publishAndClear()`'s `clear()` calls in `try { zfaBatch(...); } finally { ...clear(); }`.

### 12. `ZfaStore.seedFromWire` skips `_ensureOpen()` on empty input, half-populates on mid-loop `upsert` failure, and thrashes maintained indexes via base-typed `upsert` — **Medium**
- **Location**: `lib/src/durable/store/zfa_store.dart:218-240` (`ZfaStore.seedFromWire`).
- **Quoted code**:
  ```dart
  int seedFromWire(String typeName, List<Map<String, Object?>> records) {
    final descriptor = _registry.require(typeName);
    ...
    for (final entity in entities) {
      upsert(descriptor, entity);
    }
    return entities.length;
  }
  ```
- **Mechanism & failure**: (a) `seedFromWire('Product', const [])` on a disposed store returns `0` instead of throwing `StateError`. (b) If `entities[1]` fails `zfaPrincipalKeyOf`, `zfaPrincipalKeyDigest`, or index canonicalization, `entities[0]` remains committed and notified — contradicting the doc comment at `:210-214` ("all-or-nothing"). (c) Commits N separate revisions/notifications instead of one atomic `batch(...)`, and evicts maintained indexes on every iteration because `descriptor` is base-typed.
- **Mask**: `test/unit/store/zfa_store_seed_from_wire_test.dart:54-79` only tests invalid wire rejected by `fromWire`, never a disposed store or post-decode failure.
- **Single-PR fix**: Call `_ensureOpen()` first, validate/commit via `batch((b) { for (final e in entities) b.upsert(descriptor, e); })`, and add disposed/atomic/single-revision tests to `zfa_store_seed_from_wire_test.dart`.

### 13. Principal-key hardening gaps: composite `null` components bypass `zfaPrincipalKeyOf`, cyclic `List`/`Map` causes `StackOverflowError`, non-`Uint8List` `TypedData` aliases `List`, and `Enum`/`DateTime` wire digests collide with `String` — **Medium**
- **Location**: `lib/src/runtime/descriptor/zfa_descriptor_key.dart:45-54`; `lib/src/durable/store/zfa_principal_key.dart:74-163,303-304`.
- **Quoted code**:
  ```dart
  // zfa_descriptor_key.dart:45-53
  Object zfaPrincipalKeyOf(T entity) {
    final Map<String, Object?> encoded = encodeKey(entity);
    if (encoded.length == 1) {
      final Object? value = encoded.values.single;
      if (value != null) return value;
      throw _absentPrincipalKey(typeName, encoded.keys.single);
    }
    return Map<String, Object?>.unmodifiable(encoded);
  }
  ```
- **Mechanism & failure**:
  - (a) A composite entity with a `null` component (`{'sellerId': 'acme', 'sku': null}`) or empty `encoded` passes `zfaPrincipalKeyOf` and `ZfaStore.upsert` (which never calls `validateKey`), storing an invalid-key row that `ZfaStoreBatch` rejects.
  - (b) `zfaCanonicalKeyText` and `zfaPrincipalKeyWireValue` (`zfa_principal_key.dart:107-116,138-148`) have zero cycle/depth guards (`StackOverflowError` on cyclic `List`/`Map`) and check `value is Uint8List` instead of `value is TypedData` (so `Int8List`, `Float64List`, `Uint8ClampedList`, etc. silently alias plain `List` keys).
  - (c) `zfaCanonicalKeyText` tags live `DateTime` (`t...`) and `Enum` (`e"..."`), while `zfaPrincipalKeyWireValue` converts both to bare `String` (`s"..."`), directly contradicting `zfa_principal_key.dart:74-76` ("so a persisted key and a live one digest identically") and causing `Keyed(key: TicketTier.pro)` to collide with `Keyed(key: 'pro')` in `ZfaStore`.
- **Mask**: `zfa_principal_key_test.dart` tests only `Uint8List`, acyclic keys, and `DateTime`/`Enum` separately from identically-named `String` keys.
- **Single-PR fix**: (13a) check `encoded.isEmpty` and any `null` component in `zfaPrincipalKeyOf` (throwing `_absentPrincipalKey`) or validate composite keys in `upsert`; (13b) add `Set<Object>.identity()` cycle guard + `maxDepth` + `value is TypedData` check to `zfa_principal_key.dart`; (13c) fix doc drift on `zfaCanonicalKeyText` (or document wire-erased string namespace for `Enum`/`DateTime` on polymorphic `Object` keys).

### 14. `InMemoryZfaStore.watchQuery` debounce timer is reset by mutations on unrelated entity types, allowing starvation — **Low/Medium**
- **Location**: `lib/src/durable/store/in_memory_zfa_store.dart:449-467` (`InMemoryZfaStore.watchQuery`).
- **Quoted code**:
  ```dart
  stop = _store.onChange(schedule);
  ```
- **Mechanism & failure**: `onChange` fires on every mutation of every entity type in `_store`; when `debounce > Duration.zero`, frequent writes to unrelated types (`Gadget`) repeatedly cancel and reset `Timer(debounce, emit)`, indefinitely starving a pending emission for `Product` even though the underlying `ZfaWatch` is already query-scoped.
- **Mask**: `in_memory_zfa_store_test.dart:827` and `persistence_gap_test.dart:587` only test single-type mutations under debounce.
- **Single-PR fix**: Trigger `schedule` from a `ZfaEffect` observing `watch!.value` (already scoped to the query's index/type/candidate keys) instead of global `_store.onChange`; add a cross-type burst test proving unrelated mutations never reset the debounce timer.

---

## 3. Fold-ins to Existing Open Issues

- **FOLD-IN to `#633`** (`ZfaStoreBatch.commit` disposed check + telemetry):
  - **Masking test discovered**: `test/unit/store/zfa_store_commit_feed_test.dart:269-284` (`test('dispose clears the subscribers', ...)`) explicitly stages an op, calls `store.dispose()` inside the callback, and expects `store.batch(...)` to return normally without throwing! `#633`'s PR must update this test or it will break red.
  - Also `ZfaStoreBatch._runResult` (`zfa_store_batch.dart:414,426`) calls `_ensureOpen()` / `commit()` outside `try` (Finding #2 above).
- **FOLD-IN to `#634`** (`_StoreIndexes.indexesFor` widened eviction):
  - Even with `invalidateIfUnreadable: false` on `indexHandle`, returning `const <_MaintainedIndex>[]` when `!declaredIndexes.every(zfaStoreIndexReadable)` still crashes `indexHandle`'s `.firstWhere` (`zfa_store_indexes.dart:246`) with `StateError` if a descriptor mixes base-readable and concrete-only indexes (Finding #10a).
  - `ZfaStore.seedFromWire` (`zfa_store.dart:237`) is an active in-repo widened-upsert caller that hits `_maintained.remove(bucketKey)` on every record.
- **FOLD-IN to `#635`** (`InMemoryZfaStore.seedMocks` atomic batch):
  - Exact sibling `ZfaStore.seedFromWire` (`zfa_store.dart:218-240`) has the same non-atomic per-entity `upsert` loop defect (Finding #12).
- **FOLD-IN to `#636`** (`_StoreRevisions` unsubscribed scope pruning):
  - Pruning `_keyRevisions`/`_indexRevisions`/`_tupleRevisions` leaves a second parallel leak unfixed: `ZfaWatch.dispose()` (`zfa_store_watches.dart:226`) never detaches `_signal` from `_store._revisions.owner`'s `_nodes` list (Finding #8).

---

## 4. Refutation Ledger

- `H1`: `_Constraints.of` overwrites earlier range/equality bounds → **DISPROVED as correctness bug** (`ZfaQuery._matches` always re-runs `filter.matches` on candidates; overwriting only affects candidate superset; pinned at `zfa_index_test.dart:283`).
- `H2`: `ZfaIndex` `prefix` lookup (`startsWith('${tuple}\u0000')`) could false-match across component boundaries → **DISPROVED** (every component is JSON-encoded/ASCII without raw `\u0000`, and `prefix` only triggers when `equalityValues.length < index.fields.length`).
- `H3`: `ZfaIndex` `prepareUpdates` skips `@ZorphyIndex.path` nested indexes & collection/nested patches → **VERIFIED** (`zfa_store_indexes.dart:152-156` uses `Set.intersection` vs `zorphy_annotation@3.11.7` `PatchBase.changedPaths` / `zorphyConflictPath`; Finding #1).
- `H4`: `ZfaStore.batchResult` throws raw exceptions out of `Result` → **VERIFIED** (`zfa_store_batch.dart:414,426` outside `try`; Finding #2).
- `H5`: `InMemoryZfaStore.watchQuery` crashes with `TypeError` (`watch!.value`) on mid-dispatch cancel → **VERIFIED** (`in_memory_zfa_store.dart:438,444,458,474`, sibling `persistent_store_adapter.dart:410-452`; Finding #3).
- `H6`: `ZfaStoreBatch` caches stale `_MaintainedIndex` handles across staging→commit → **VERIFIED** (`zfa_store_batch.dart:36,68,87`; Finding #4).
- `H7`: `ZfaStore.patch` / `ZfaStoreBatch.patch` / `ZfaDocument.update` allow principal-key drift → **VERIFIED** (`zfa_store_indexes.dart:322-335`, `zfa_document.dart:64`; Finding #5).
- `H8`: `profile.dispose()` poisons `_profiles` and `closeProfile` lacks `_ensureOpen()` → **VERIFIED** (`zfa_store_lifecycle.dart:14-54`; Finding #6).
- `H9`: Indexed equality/prefix queries crash on `double.nan`/`double.infinity` where scans return `[]` → **VERIFIED** (`zfa_index.dart:245-315`, `zfa_store_watches.dart:179`; Finding #7).
- `H10`: `ZfaWatch.dispose()` leaks `_signal` and last snapshot in owner's `_nodes` → **VERIFIED** (`zfa_store_watches.dart:210-227`, `zfa_signals.dart:44`; Finding #8).
- `H11`: `ZfaStore.watchQuery` subscribes minting node to type scope & double-evaluates → **VERIFIED** (`zfa_store_watches.dart:96-105`; Finding #9).
- `H12`: Partial readability `StateError`, name-only `_sameIndexes`, multi-bucket indexed drops, unenforced `unique` → **VERIFIED** (`zfa_store_indexes.dart:95,121-129,246`, `zfa_store_watches.dart:138-151`, `zfa_index.dart:49,196`; Finding #10).
- `H13`: Re-entrant effect write breaks S8 drain-once & `onCommit` ordering; throwing effect in `dispose()` skips `clear()` → **VERIFIED** (`zfa_store_revisions.dart:285-357`; Finding #11).
- `H14`: `ZfaStore.seedFromWire` missing `_ensureOpen()`, non-atomic, base-typed index thrash → **VERIFIED** (`zfa_store.dart:218-240`; Finding #12).
- `H15`: Composite `null` key bypasses `zfaPrincipalKeyOf`; cycle/depth & `TypedData` gaps; `Enum`/`DateTime` wire collision → **VERIFIED** (`zfa_descriptor_key.dart:45-54`, `zfa_principal_key.dart:74-163`; Finding #13).
- `H16`: `zfaEncodePrincipalKey` allows extra/missing composite map keys → **DISPROVED as immediate bug** (`zfa_principal_key_test.dart:224-228` deliberately encodes an undeclared `'attributes'` component on `SellerProductDescriptor`; doc at `zfa_principal_key.dart:173` claiming "in declaration order" is minor doc drift).
- `H17`: `InMemoryZfaStore.watchQuery` debounce starved by unrelated types → **VERIFIED** (`in_memory_zfa_store.dart:449-467`; Finding #14).
- `H18`: `DateTime` local vs UTC normalization in `_zfaIndexComponentText` drops matches → **DISPROVED** (index is coarser than `DateTime.==`, so UTC normalization never drops a match; `filter.matches` still checks exact `==`).
- `H19`: `FaultInjectingStoreAdapter` mutating returned collections / queue leaks → **DISPROVED** (FIFO `removeAt(0)` consumes once, delegates `readAll` unmodifiable list from `InMemoryZfaStore`, and intentionally leaves `batch`/`query`/`watch` unfaulted per doc comments).

---

## 5. Not Verified
- Full `dart analyze --fatal-infos`, `dart test -j 2`, `tool/check_invariants.dart`, and `gh run list` (last completed CI run) could not be executed because the shell sandbox denies access to `~/.pub-cache` and `~/.config/gh`.
- `lib/src/testing/conformance/` store conformance suite internals (directory listed, stopped reading on low credit budget signal).
- Runtime verification of `double.toStringAsFixed(0)` edge cases for `>= 1e21` on dart2js vs Dart VM (`dart -e` unsupported; stopped before running scratch script on budget signal).
- External consumer repos (`zuraffa`, `zuraffa_codegen`, `zuraffa_ui`) beyond in-repo generated `PersistentStoreDataSource`.

