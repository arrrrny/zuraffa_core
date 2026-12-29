# Slice F Audit Report — Durable Periphery @ `6c702ba` (`8.0.0-dev.70`)

**Scope**: 14 hand-written files (2,260 LOC) + 4 generated `.zorphy.dart` parts (3,942 LOC) across `lib/src/durable/{background,cache,migration,module,profile,observability}/`, cross-checked against `zorphy_annotation@3.11.7` (read directly from `~/.pub-cache/hosted/pub.dev/zorphy_annotation-3.11.7/lib/**`), Dart `3.14.0`, `lints@6.1.0`, `AGENTS.md`, `tool/check_invariants.dart`, covering tests (`test/conformance/`, `test/durable/`, `test/unit/cache/`, `test/unit/durable/`, `test/testing/`, `test/di/`), and in-repo consumers/drivers (`lib/src/di/zuraffa_bootstrap*.dart`, `lib/src/durable/store/zfa_store_lifecycle.dart`, `lib/src/durable/wal/zfa_wal_journal.dart`, `lib/src/testing/{background_scheduler_conformance_suite,zfa_incident_replay}.dart`).
**Excluded open issues**: `#628`, `#631`, `#632`, `#641`, `#651` (plus `#629`, `#642`, `#643` verified for non-overlap).
**Validation run**: `git status` clean (read-only); `HOME=/tmp /usr/local/share/flutter/bin/cache/dart-sdk/bin/dart --suppress-analytics run tool/check_invariants.dart` → **`check_invariants: OK`** (exit 0); `dart format --output=none --set-exit-if-changed` on all 18 Slice F files → **`Formatted 18 files (0 changed)`** (exit 0). Full `dart analyze`/`dart test` and `gh run list` were blocked by the shell sandbox (`~/.pub-cache` unreadable from shell; `/usr/local/share/flutter/bin/cache` read-only).

---

## 1. Architectural Strengths & Design Weaknesses (SWOT Input)

### Strengths
- **Contiguous, acyclic migration algebra** (`lib/src/durable/migration/zfa_schema_migration.dart:25-31, 73-90`): enforcing `toVersion > fromVersion` plus sorted `current.fromVersion == previous.toVersion` mathematically prevents cycles, overlaps, gaps, and duplicate `fromVersion` entries.
- **Injective profile key qualification** (`lib/src/durable/profile/zfa_profile_scope.dart:80-86`): percent-escaping `%` then `/` guarantees `_escape(key)` contains zero `/`, so the last `/` uniquely separates `scope.id` from `key` across all non-root scopes (`test/durable/profile/zfa_profile_scope_test.dart:152-167`).
- **Two-tier background checkpoint semantics & reusable conformance suite** (`lib/src/durable/background/zfa_background_run_outcome.dart:19-55`, `lib/src/testing/background_scheduler_conformance_suite.dart:30-541`): parking outcomes preserve checkpoints without burning retries, and re-registering an existing schedule `id` preserves parked checkpoints across cold starts.
- **UTF-8 byte accounting & JSON-value enforcement in flight recorder** (`lib/src/durable/observability/zfa_flight_recorder.dart:369, 417-418`, `test/unit/durable/observability/zfa_flight_recorder_test.dart:369-380`): ring byte budget measures canonical-JSON UTF-8 bytes, and `_append` validates JSON safety via `zfaCheckJsonValue` before mutating ring state.

### Design Weaknesses
- **Unenforced `ZfaProfileScoped` caching & lifecycle contract**: `ZfaProfileScoped.forProfile` promises handle caching, yet every in-memory storage and `ZfaWalJournal` mints fresh handles per call (breaking WAL serialization under concurrency — Gap #1), and `ZfaStore` exposes inconsistent `dispose()` vs `closeProfile()` semantics (Gap #2).
- **No conformance suite for `ZfaMediaCacheService` & incomplete contract boundaries**: unlike `ZfaBackgroundSchedulerPort` and storage seams, `ZfaMediaCacheService` (`lib/src/durable/cache/zfa_media_cache_service.dart:65-126`) has no reusable conformance suite (`_FakeMediaCache` in `test/unit/durable/zfa_media_cache_service_test.dart:287-396` declares `maxBytes=8, maxEntries=2` but implements zero eviction), leaves single-entry `> maxBytes` / non-positive bounds unspecified, and lacks single-URI invalidation.
- **Generated bootstrap (`zuraffa_codegen` upstream) owns `ZfaModule` orchestration with multiple failure/teardown holes**: `ZfaModule` topological sorting and startup rollback live solely in generated `lib/src/di/zuraffa_bootstrap*.dart`, where `registerDescriptors`/`configure` throws escape untyped, `module.start()` failure leaks `taskRunner`, and concurrent `dispose()` returns early before teardown completes (Gap #11).

---

## 2. Verified, High-Confidence NEW Gaps

### 1. `ZfaWalJournal.forProfile` mints a fresh `_appendTail` per call, re-introducing `#433` concurrent sequence-collision & compaction data loss — **High**
- **Location**: `lib/src/durable/wal/zfa_wal_journal.dart:250-278` (and siblings `zfa_task_storage.dart:122`, `zfa_outbox_storage.dart:114`, `zfa_idempotency_store.dart:105`, `zfa_wal_journal.dart:93` violating `zfa_profile_scope.dart:117`)
- **Defective code**:
  ```dart
  // zfa_wal_journal.dart:250-263, 278
  ZfaWalJournal forProfile(ZfaProfileScope scope) {
    if (scope == profileScope) return this;
    final current = _profiledStorage(storage);
    ...
    return ZfaWalJournal(current.forProfile(scope), registry);
  }
  Future<void> _appendTail = Future<void>.value();
  ```
- **Concrete failure scenario**: `ZfaProfileScoped.forProfile` (`zfa_profile_scope.dart:116-118`) promises `answers (and caches) the handle for that namespace`. Because `ZfaWalJournal.forProfile` allocates a new `ZfaWalJournal` with an independent `_appendTail` on every call, two concurrent callers calling `journal.forProfile(work).appendWire(...)` (or `appendWire` racing `compactThrough`) bypass serialization, read identical `await storage.maxSequence()`, mint the same sequence number, and overwrite each other's WAL records (100% reproducible on concurrent calls).
- **Test mask**: `test/durable/profile/zfa_profile_scope_test.dart:354-368` calls `journal.forProfile(_work())` once and runs a single sequential `appendWire`; it never asserts `same(j.forProfile(s), j.forProfile(s))` or concurrent mutations.
- **Single-PR fix**: Share a `Map<ZfaProfileScope, ZfaWalJournal>` cache across `ZfaWalJournal` handles (matching `ZfaStore._profiles`) and cache handles in the 4 `InMemory*Storage` implementations; add tests asserting handle identity (`same`) and concurrent `appendWire` sequence uniqueness across separate `forProfile(work)` lookups.

### 2. `ZfaStore.dispose()` on a profile handle leaves the disposed store cached in `_profiles`, poisoning future `forProfile(scope)` calls; `closeProfile(root)` tears down the whole root — **High**
- **Location**: `lib/src/durable/store/zfa_store_lifecycle.dart:16-55` (`_StoreLifecycle.forProfile`, `closeProfile`, `dispose`)
- **Defective code**:
  ```dart
  // zfa_store_lifecycle.dart:19-20, 37-49
  final existing = _store._profiles[scope];
  if (existing != null) return existing;
  ...
  void closeProfile(ZfaProfileScope scope) {
    _store._profiles.remove(scope)?.dispose();
  }
  void dispose() {
    if (_store._disposed) return;
    _store._disposed = true;
    if (_store._isRoot) { ... _store._profiles.clear(); }
  ```
- **Concrete failure scenario**: (a) Calling `work.dispose()` directly on a profile handle sets `work._disposed = true` without removing `work` from `_profiles`; every subsequent `root.forProfile(workScope)` returns the dead `work` handle, which throws `StateError('ZfaStore has been disposed')` on every mutation forever. (b) Calling `closeProfile(ZfaProfileScope.root)` removes and disposes the root store (tearing down every profile), and `closeProfile` omits `_store._ensureOpen()` so a disposed profile handle can still evict live sibling profiles from the shared `_profiles` map.
- **Test mask**: `test/durable/profile/zfa_profile_scope_test.dart:170-228` only calls `store.closeProfile(_work())` and `store.dispose()`, never `work.dispose()` followed by `store.forProfile(_work())` and never `closeProfile(ZfaProfileScope.root)`.
- **Single-PR fix**: Remove `_store._profileScope` from `_store._profiles` in non-root `dispose()`; guard `closeProfile` with `_store._ensureOpen()` and reject `scope == ZfaProfileScope.root` (or refuse closing root via `closeProfile` with `ArgumentError`); add regression tests in `test/durable/profile/zfa_profile_scope_test.dart`.

### 3. `ZfaProfileScope.named` / `.child` allow backslash traversal (`..\`), NUL bytes (`\x00`), and Windows drive prefixes despite documenting filesystem-traversal safety — **High**
- **Location**: `lib/src/durable/profile/zfa_profile_scope.dart:23-51` (`ZfaProfileScope.named`, `_checkSegment`, `child`)
- **Defective code**:
  ```dart
  static void _checkSegment(String segment, String name) {
    if (segment.isEmpty) { throw ArgumentError.value(...); }
    if (segment == '.' || segment == '..') { throw ArgumentError.value(...); }
  }
  ```
- **Concrete failure scenario**: Doc lines 24-26 promise *"a host that maps a scope id onto a filesystem path cannot be walked out of its root"*. Inputs such as `r'..\escape'`, `r'a\..\..\etc'`, `r'C:\Windows'`, `'work\x00../etc'`, or whitespace-only `'   '` contain no `/` and are not literally `.` or `..`, so 100% are accepted and break containment when joined onto a Windows or POSIX filesystem root.
- **Test mask**: `test/durable/profile/zfa_profile_scope_test.dart:73-84` tests only `/`, `.`, `..`, and empty strings — zero cases for `\`, `\x00`, `:`, control characters, or whitespace.
- **Single-PR fix**: Reject `\`, `\x00`, `:`, ASCII control chars (`< 0x20` / `0x7f`), and whitespace-only segments in `_checkSegment`, plus add matrix tests in `test/durable/profile/zfa_profile_scope_test.dart`.

### 4. `ZfaStoreCacheMiddleware._refresh` unconditionally removes `_refreshing[key]` in `finally`, breaking single-flight refresh coalescing after `clear()` — **Medium**
- **Location**: `lib/src/durable/cache/zfa_store_cache_middleware.dart:187-196, 233-237` (`_refresh`, `clear`)
- **Defective code**:
  ```dart
  final generation = _generation.value;
  try {
    final result = await next(input, context);
    if (generation == _generation.value) _remember(key, result, now());
  } on Object catch (error, stack) {
    onRefreshError?.call(error, stack);
  } finally {
    _refreshing.remove(key);
  }
  ```
- **Concrete failure scenario**: Refresh #1 starts (gen 0) → `clear()` clears `_refreshing` and increments `_generation` to 1 → `key` is reloaded and a stale read starts refresh #2 (gen 1, `_refreshing = {key}`) → refresh #1 finishes and its `finally` removes `key` from `_refreshing` despite `generation != _generation.value` → a concurrent stale read launches duplicate refresh #3 while refresh #2 is still running, causing refresh fan-out and out-of-order cache overwrites.
- **Test mask**: `test/unit/cache/zfa_store_cache_middleware_test.dart:753-788` (`clear drops a refresh that was in flight`) resolves `gate` before triggering the post-clear request, never overlapping a pre-clear and post-clear refresh.
- **Single-PR fix**: Change `finally` to `if (generation == _generation.value) { _refreshing.remove(key); }` and add an overlapping pre-clear/post-clear refresh coalescing test.

### 5. `ZfaStoreCacheMiddleware` `StaleWhileRevalidatePolicy` hit never refreshes LRU recency, causing FIFO eviction of hot keys — **Medium**
- **Location**: `lib/src/durable/cache/zfa_store_cache_middleware.dart:154-169` (`intercept`, `StaleWhileRevalidatePolicy` arm; contrast `_fresh` at `200-210`)
- **Defective code**:
  ```dart
  case StaleWhileRevalidatePolicy(:final maxAge):
    final cached = _cache[key];
    if (cached == null || !_within(cached.storedAt, maxAge, now())) { ... }
    if (_refreshing.add(key)) {
      unawaited(_refresh(key, input, context, next, now));
    }
    return Ok<O, AppFailure>(cached.value);
  ```
- **Concrete failure scenario**: With `maxEntries: 2`, storing `a` then `b`, reading `a` under SWR (while refresh is pending or returns `Err`), then storing `c` evicts `a` (the most recently used entry) instead of `b`, violating the LRU eviction behavior implemented in `_fresh` (`lines 204-209`).
- **Test mask**: `test/unit/cache/zfa_store_cache_middleware_test.dart:711-751` tests LRU eviction only under `CacheFirstPolicy`, never `StaleWhileRevalidatePolicy`.
- **Single-PR fix**: Touch `_cache..remove(key)..[key] = cached;` on SWR hit before returning, and add an SWR LRU eviction test.

### 6. `ZfaStoreCacheMiddleware.intercept` ignores `context.abortFailure` and couples shared SWR refreshes to the triggering caller's `CancellationToken` — **Medium**
- **Location**: `lib/src/durable/cache/zfa_store_cache_middleware.dart:127-169` (`intercept`, `_refresh`)
- **Defective code**:
  ```dart
  Future<Result<O, AppFailure>> intercept(I input, ZfaContext context, ZfaNext<I, O> next) async {
    final key = _digest(input);
    ...
    case CacheFirstPolicy(:final ttl):
      final hit = _fresh(key, ttl, now());
      if (hit != null) return hit;
    ...
    case StaleWhileRevalidatePolicy(:final maxAge):
      ...
      if (_refreshing.add(key)) {
        unawaited(_refresh(key, input, context, next, now));
      }
      return Ok<O, AppFailure>(cached.value);
  ```
- **Concrete failure scenario**: (a) A cancelled, past-deadline, or budget-exhausted `ZfaContext` receives `Ok(cached)` instead of `Err(abortFailure)` on `CacheFirstPolicy` / `StaleWhileRevalidatePolicy` hits (inconsistent with `RetryMiddleware`, `ZfaMediaCacheService`, `InMemoryBackgroundScheduler`, and `#640` `RateLimitMiddleware`). (b) On SWR hit, `_refresh` runs with the triggering caller's `context`; if that caller cancels its screen/request right after receiving the stale hit, the shared coalesced refresh is aborted for all concurrent readers of `key`.
- **Test mask**: `test/unit/cache/zfa_store_cache_middleware_test.dart` passes only live `ZfaContext.root()` in all cases; zero cancelled/deadline-expired tests exist.
- **Single-PR fix**: Check `final abort = context.abortFailure; if (abort != null) return Err<O, AppFailure>(abort);` at `intercept` entry; pass `context.withoutCancellation()` into `_refresh` (preserving principal/market/clock); add tests for both.

### 7. `ZfaStoreCacheMiddleware._within` treats backward clock jumps as permanently fresh — **Medium**
- **Location**: `lib/src/durable/cache/zfa_store_cache_middleware.dart:240-243` (`_within`)
- **Defective code**:
  ```dart
  bool _within(DateTime storedAt, Duration window, DateTime now) {
    final age = now.difference(storedAt);
    return age <= window;
  }
  ```
- **Concrete failure scenario**: If the host wall clock steps backward (NTP sync / manual clock change), `now < storedAt` produces a negative `age`; `age <= window` evaluates `true` for the entire duration of the backward jump plus `window` (e.g., serving stale entries for hours past `ttl`/`maxAge`).
- **Test mask**: `test/unit/cache/zfa_store_cache_middleware_test.dart` only calls `clock.advance(...)` with positive durations.
- **Single-PR fix**: Require `!age.isNegative && age <= window` in `_within` and add a backward-clock test (entry treated as expired/reloaded rather than pinned fresh).

### 8. `ZfaFlightRecorder` restart from `archive` loses `_connectivity`, `_marketContext`, and `_storeRevisions`, and `export()` leaks unredacted `marketContext` — **Medium**
- **Location**: `lib/src/durable/observability/zfa_flight_recorder.dart:102-111` (constructor), `259-271` (`recordMarketContext`), `321-323` (`export`)
- **Defective code**:
  ```dart
  // lines 102-111: archive restore never reconstructs _connectivity/_marketContext/_storeRevisions
  for (final record in archive?.read() ?? const <ZfaFlightRecord>[]) {
    _records.addLast(record);
    _byteSize += _sizeOf(record);
    if (record.sequence >= _sequence) { _sequence = record.sequence + 1; }
  }
  // lines 265-270 vs 322: recordMarketContext redacts market.toWire(), but export() emits raw _marketContext:
  marketContext: _marketContext,
  ```
- **Concrete failure scenario**: (a) After recording market/connectivity/store revisions, persisting to `archive`, and restarting a `ZfaFlightRecorder`, `bundle.records` contains those context entries, yet `export()` stamps `connectivity: 'offline'`, `marketContext: null`, and `storeRevisions: {}` — contradicting its own timeline. (b) If a policy declares `redactedFieldsByType['ZfaMarketContext']` (which `recordMarketContext` explicitly queries at line 268), the timeline entry is redacted while `bundle.marketContext` exports the unredacted raw value.
- **Test mask**: `test/unit/durable/observability/zfa_flight_recorder_test.dart:382-406` only records `recordBootMilestone` before restart, and no test configures `redactedFieldsFor('ZfaMarketContext')`.
- **Single-PR fix**: Replay surviving `connectivity`, `market`, and `storeRevision` records from `archive.read()` during construction to restore state; apply `redaction.redact` + `ZfaMarketContext.fromWire` (or drop/fallback on failure) in `export()` for `marketContext`, and scrub `recordStoreRevision` (`lines 283-290`) through `redaction.redact`.

### 9. `ZfaSchemaMigration` accepts negative versions (`fromVersion < 0`), and `migrateAll` on empty `records` skips `fromVersion` validation — **Medium**
- **Location**: `lib/src/durable/migration/zfa_schema_migration.dart:19-31` (`ZfaSchemaMigration`), `187-204` (`migrateAll`)
- **Defective code**:
  ```dart
  ZfaSchemaMigration({required this.fromVersion, required this.toVersion, required this.migrate}) {
    if (toVersion <= fromVersion) { throw ArgumentError.value(...); }
  }
  // migrateAll:
  for (final record in records) {
    final result = migrate(record, fromVersion: fromVersion);
  ```
- **Concrete failure scenario**: (a) `ZfaSchemaMigration(fromVersion: -2, toVersion: -1, ...)` succeeds, stamping negative `schemaVersion: -1` onto records. (b) `plan.migrateAll(const [], fromVersion: 999)` (unsupported future schema) or `fromVersion: 2` on a `1 -> 3` spanning plan silently returns `Ok([])` instead of `Err(schema_version_unsupported)` / `Err(schema_migration_missing)`.
- **Test mask**: `test/durable/migration/zfa_schema_migration_test.dart:16-32` tests only `(2, 2)` and `(3, 2)`; `migrateAll` (`lines 195-223`) never passes an empty list with an invalid `fromVersion`.
- **Single-PR fix**: Reject `fromVersion < 0` in `ZfaSchemaMigration`; validate `fromVersion` up front in `migrateAll` (sharing a `_validateFromVersion(fromVersion)` helper with `migrate`) before looping; add regression tests.

### 10. `InMemoryBackgroundScheduler` accepts negative `initialDelay`, and `saveCheckpoint._snapshot` overflows stack on cyclic payloads — **Medium**
- **Location**: `lib/src/durable/background/in_memory_background_scheduler.dart:32-53, 94-108, 134-154`; `lib/src/testing/background_scheduler_conformance_suite.dart:146-163`
- **Defective code**:
  ```dart
  // in_memory_background_scheduler.dart:97-108 (no cycle/depth guard)
  static Object? _snapshotValue(Object? value) {
    if (value is Map<String, Object?>) return _snapshot(value);
    if (value is List<Object?>) {
      return List<Object?>.unmodifiable(value.map(_snapshotValue));
    }
    return value;
  }
  // _register: validates id.isEmpty and taskName.isEmpty, never schedule.initialDelay.isNegative
  ```
- **Concrete failure scenario**: (a) `schedulePeriodic` and `scheduleOneOff` accept `initialDelay: Duration(seconds: -5)` (rejected by OS adapters like Android `WorkManager`), causing reference-vs-OS adapter drift. (b) Passing a self-referential `Map` or `List` to `saveCheckpoint` crashes the isolate with `StackOverflowError` (matching the recursion class fixed in `#631`/`#642`).
- **Test mask**: `lib/src/testing/background_scheduler_conformance_suite.dart:146-163` checks non-positive `interval` only, never negative `initialDelay`, and `lines 384-404` only snapshots acyclic nested maps/lists.
- **Single-PR fix**: Reject `schedule.initialDelay.isNegative` with `PolicyDeniedFailure` in `_register` (and add a conformance case in `ZfaBackgroundSchedulerConformanceSuite`); add an identity-set cycle guard + depth ceiling (`64`, throwing `ArgumentError`) in `_snapshot`.

### 11. `ZfaIncidentReplay.replay` silently drops `Err` returned by `ZfaReactionBus.run` and does not order records by `sequence` — **Medium**
- **Location**: `lib/src/testing/zfa_incident_replay.dart:141-180` (`replay`)
- **Defective code**:
  ```dart
  for (final record in bundle.records) { ...
    final result = await bus.run(
      intent,
      ZfaContext.root(clock: clock, traceId: record.traceId),
      handler: handler,
    );
    replayedIntents++;
    final failure = result.valueOrNull?.failure;
    if (failure != null) { replayedFailures.add(failure); }
  ```
- **Concrete failure scenario**: If `bus.run(...)` returns `Err<ZfaReactionOutcome, AppFailure>(busFailure)` (rather than `Ok` with `outcome.failure`), `result.valueOrNull` is `null` and `busFailure` is silently dropped instead of being added to `replayedFailures` or `mismatches` (a false-positive `reproduced: true` when no failure was expected). Additionally, `zfa_flight_record.dart:51-53` documents that replay orders by `sequence`, yet `replay()` walks `bundle.records` unsorted.
- **Test mask**: `test/testing/zfa_incident_replay_test.dart` only uses handlers returning `Ok` or `Err` inside `ZfaReactionBus` normal dispatch, never triggering a bus-level `Err` (`ZfaReactionBus` abort/codec failure) or out-of-order `sequence` records.
- **Single-PR fix**: Extract `final failure = result.fold((o) => o.failure, (err) => err);` (or report bus-level `Err`), and sort/verify `sequence` order in `replay()`.

### 12. *[Upstream `zuraffa_codegen` emitter defect surfaced in committed generated DI]* `ZuraffaBootstrap` lets `registerDescriptors`/`configure` throws escape untyped, leaks `taskRunner` on `module.start()` failure, and allows concurrent `dispose()` to return before teardown completes — **High** (file against `arrrrny/zuraffa_codegen`, then regen `zuraffa_core`)
- **Location**: `lib/src/di/zuraffa_bootstrap/lifecycle.dart:49-59, 170-184`; `lib/src/di/zuraffa_bootstrap.dart:263-321, 342-357, 360-427` *(all `// GENERATED BY zuraffa_codegen — DO NOT EDIT`)*
- **Defective code**:
  - `lifecycle.dart:51-59`: `module.registerDescriptors(registry)` and `module.configure(moduleBuilder)` run outside any `try/on Object catch`, so any throw escapes `ZuraffaBootstrap.run()` as a raw exception (violating AGENTS.md rule 4).
  - `lifecycle.dart:176-183`: `module.start()` failure catches and returns early without calling `taskRunnerForTeardown?.dispose()` (unlike outer catch at line 402) and calls `_teardownModules(...)` unguarded (where `await closeStorage()` at `zuraffa_bootstrap.dart:356` has no `try/catch`).
  - `zuraffa_bootstrap.dart:361`: `if (_disposed || _disposing) return;` makes a concurrent second `await bootstrap.dispose()` return immediately while storage/modules are still shutting down.
  - `zuraffa_bootstrap.dart:263, 301`: `_sortModules` accepts empty `module.id == ''` and iterates `module.dependsOn` (`Set<String>`) without sorting (order-dependent if a non-linked `Set` is returned).
- **Test mask**: `test/di/di_bootstrap_coverage_test.dart` & `di_bootstrap_coverage_deep_test.dart` never throw inside `registerDescriptors`/`configure`, never check `taskRunner` disposal on `module.start()` failure, and never invoke concurrent `dispose()`.
- **Single-PR fix (in `zuraffa_codegen` DI bootstrap emitter + regen PR in `zuraffa_core`)**: Move `registerDescriptors`/`configure` inside a `try/on Object catch`; dispose `taskRunnerForTeardown` and isolate `_teardownModules` on `module.start()` failure; store and await a shared `_disposeFuture` on re-entrant `dispose()`; reject empty `module.id` and sort `dependsOn` in `_sortModules`.

---

## 3. Fold-Ins to Existing Open Issues

- **FOLD-IN to `#651` (CRITICAL — prescribed implementation WILL NOT COMPILE + missed sibling)**:
  1. `#651` prescribes `String _stableFailureName(AppFailure failure) => failure.descriptor.typeName; ... do NOT introduce a hand-written switch over variants`. Verified against `lib/src/runtime/failure/app_failure.zorphy.dart`: `AppFailure` has **no** instance `descriptor` getter, and only 1 of 14 concrete variants (`InterruptedFailure`, `app_failure.zorphy.dart:4857, 8052`) even generates a `static const descriptor`! An exhaustive `switch (failure)` (matching `AppFailureClassification.kind` at `lib/src/runtime/failure/app_failure_extensions.dart:15-30`, or reading `AppFailureWireCodecs.codec` / `toWire()['kind']`) is required.
  2. `#651` also prescribes replacing `recordIntent`'s `intent.runtimeType.toString()` fallback with `the intent archetype's descriptor typeName`. Verified against `zorphy_annotation@3.11.7` (`lib/src/archetype_bases.dart:28` & `lib/src/zorphy_intent_descriptor.dart:9`): `ZorphyIntentBase` is a **memberless marker** (`HARD RULE (#1041)`) and `ZorphyIntentDescriptor` exists only as a `static const` on concrete generated intent classes, never as an instance getter on `ZorphyIntentBase`. `recordIntent` must either require `name` / accept `ZorphyIntentDescriptor` or keep `name` as the stable parameter.
  3. **Missed sibling**: `lib/src/testing/zfa_incident_replay.dart:245` (`ZfaIncidentReplay._redactedWire`) ALSO uses `final name = failure.runtimeType.toString();` and must be updated alongside `ZfaFlightRecorder`.
- **FOLD-IN to `#631` (omitted regex in implementation plan)**:
  - `#631`'s Ground Truth explicitly cites `user:pass@host` URL credentials (`open_issues_full.md`), yet its Implementation Plan only adds `_basicAuthPattern` and `_urlQuerySecretPattern` and omits a `://user:pass@` userinfo regex. Also `assertRedacted` (`zfa_pii_redaction.dart:201, 217`) writes `'$path/${entry.key}'` without RFC 6901 `~`/`/` escaping (unlike `json_safety.dart:165`), and an empty/punctuation-only fragment in a custom `sensitiveKeyFragments` set normalizes to `''` and matches every key (`zfa_pii_redaction.dart:146-151`).
- **FOLD-IN to `#632` (missed sibling)**:
  - `lib/src/testing/zfa_incident_replay.dart:183` calls `AppFailure.fromWire(record.data).valueOrNull` instead of `appFailureFromWireChecked(record.data)` (same unchecked decode path as `ZfaFlightRecorder._redactedFailure`).
- **FOLD-IN to `#641` (missing cycle/depth guard in prescribed snippet)**:
  - `#641`'s Scope Boundary states *"add recursive `_deepCopyMap`/`_deepCopyValue` helper (with cycle/depth guard)"*, but its Implementation Plan code snippet omits both the cycle set and `maxDepth` check, leaving `StackOverflowError` unfixed on cyclic maps/lists.

---

## 4. Refutation Ledger

| ID | Hypothesis | Verdict & Evidence |
| --- | --- | --- |
| H1 | `InMemoryBackgroundScheduler` accepts negative `initialDelay` | **VERIFIED** — `in_memory_background_scheduler.dart:32-53, 134-154` never checks `schedule.initialDelay.isNegative`; conformance suite (`background_scheduler_conformance_suite.dart:146-163`) omits it (Gap #10). |
| H2 | `InMemoryBackgroundScheduler._snapshot` overflows stack on cyclic payload / skips typed maps | **PARTIALLY VERIFIED** — Cycle `StackOverflowError` **VERIFIED** (`in_memory_background_scheduler.dart:97-108`, Gap #10). Typed `Map<String, String>` skipped: **DISPROVED** (Dart covariant generics: `Map<String, String> is Map<String, Object?>` is `true`; non-String-key maps documented opaque at `:95`). |
| H3 | Re-registering same `id` in `InMemoryBackgroundScheduler` leaving checkpoint behind is a bug | **DISPROVED** — `ZuraffaBootstrap` re-calls `schedulePeriodic` on every boot (`lifecycle.dart:187`), so preserving parked checkpoints across re-registration is required for cold-start resume. |
| H4 | `InMemoryBackgroundScheduler.recordRunOutcome` allows unknown `taskId` | **DISPROVED** — `background_scheduler_conformance_suite.dart:368-475` explicitly exercises checkpoint ledger without prior schedule registration. |
| H5 | `ZfaStoreCacheMiddleware._refresh` `finally` removes new generation's `_refreshing[key]` after `clear()` | **VERIFIED** — `zfa_store_cache_middleware.dart:187-196, 233-237`; masked by `zfa_store_cache_middleware_test.dart:753-788` (Gap #4). |
| H6a | `ZfaStoreCacheMiddleware` SWR hit skips LRU recency refresh | **VERIFIED** — `zfa_store_cache_middleware.dart:154-169` vs `_fresh` at `:204-209`; masked by `:711-751` (Gap #5). |
| H6b | `ZfaStoreCacheMiddleware.intercept` ignores `context.abortFailure` & couples SWR refresh to caller's cancellation token | **VERIFIED** — `zfa_store_cache_middleware.dart:127-169`; zero cancelled-context tests (Gap #6). |
| H6c | `ZfaStoreCacheMiddleware._within` pins entries fresh on backward wall-clock jump | **VERIFIED** — `zfa_store_cache_middleware.dart:240-243` (`age <= window` true for negative `age`) (Gap #7). |
| H6d | `intentDigest` (`toString()@hashCode`) causes guaranteed collisions for `@ZorphyRedacted()` fields | **DISPROVED** — `hashCode` still hashes underlying field values, so collisions are probabilistic (`hashCode`), not guaranteed. |
| H7 | `ZfaSchemaMigration` accepts negative versions | **VERIFIED** — `zfa_schema_migration.dart:25-31` checks only `toVersion <= fromVersion` (Gap #9). Empty plan `baseVersion == 0` rejecting v1: **DISPROVED** (explicitly pinned by `zfa_schema_migration_test.dart:35-49`). |
| H8 | `ZfaSchemaMigrationPlan` permits cycles, overlaps, or duplicate `fromVersion` | **DISPROVED** — `fromVersion < toVersion` + sorted `current.fromVersion == previous.toVersion` (`zfa_schema_migration.dart:74-90`) mathematically rules all three out. |
| H9 | `ZfaSchemaMigrationPlan.migrateAll` on empty `records` skips `fromVersion` validation | **VERIFIED** — `zfa_schema_migration.dart:187-204` returns `Ok([])` for any `fromVersion` when `records` is empty (Gap #9). |
| H10 | `#641` snippet omits cycle/depth guard | **VERIFIED** — Fold-in to `#641`. |
| H11 | `ZuraffaBootstrap` module lifecycle (`registerDescriptors`/`configure` untyped throws, `start()` fail leaks `taskRunner`, concurrent `dispose()` race, unsorted `dependsOn`/empty `id`) | **VERIFIED** (upstream `zuraffa_codegen`) — `lifecycle.dart:49-59, 170-184`, `zuraffa_bootstrap.dart:263-321, 342-357, 360-427` (Gap #12). Calling `stop()` on the failing module: **DISPROVED** (explicitly documented partial-start teardown at `zfa_module.dart:72`). |
| H12 | `ZfaBootstrapBuilder.registerStoreAdapter<T>` fails covariance | **DISPROVED** — `adapter.load()`/`dispose()` use covariant returns only; proven by `zfa_module_test.dart:145-160`. |
| H13 | `ZfaProfileScope` allows `\`, `\x00`, drive letters, whitespace-only segments | **VERIFIED** — `zfa_profile_scope.dart:39-51` checks only `isEmpty`, `.`, `..` (Gap #3). |
| H14 | `ZfaStore` profile `dispose()` leaves dead store in `_profiles`; `closeProfile(root)` tears down root without `_ensureOpen()` | **VERIFIED** — `zfa_store_lifecycle.dart:16-55` (Gap #2). |
| H15 | `ZfaWalJournal.forProfile` mints unshared `_appendTail` per call (plus `InMemory*Storage` ignore caching contract) | **VERIFIED** — `zfa_wal_journal.dart:250-278`, `zfa_profile_scope.dart:116-118` (Gap #1). |
| H16 | `ZfaProfileScope.qualify` has non-root separator collisions | **DISPROVED** — `_escape` removes all `/` (`zfa_profile_scope.dart:80-86`), making non-root qualification injective; root overlap is explicitly documented (`:76-79`). |
| H17 | `ZfaFlightRecorder` archive restore drops context fields & `export()` emits unredacted `marketContext` | **VERIFIED** — `zfa_flight_recorder.dart:102-111, 259-271, 321-323` (Gap #8). Constructor `_persist()` write & throwing archive retry: **DISPROVED** (explicitly pinned by `zfa_flight_recorder_test.dart:433, 471`). |
| H18 | `ZfaIncidentReplay.replay` silently drops bus-level `Err` & ignores `sequence` ordering; misses `#632`/`#651` fixes | **VERIFIED** — `zfa_incident_replay.dart:141-183, 245` (Gap #11 + Fold-ins to `#632`/`#651`). |
| H19 | `#651` `failure.descriptor.typeName` & intent descriptor fallback will not compile | **VERIFIED** — `app_failure.zorphy.dart:4857, 8052` (only `InterruptedFailure` has a `static const descriptor`; no instance getter) & `zorphy_annotation@3.11.7/lib/src/archetype_bases.dart:28` (memberless `ZorphyIntentBase`) (Fold-in to `#651`). |

---

## 5. Not Verified

- **Live `dart analyze --fatal-infos` and `dart test -j 2`**: could not execute in this shell sandbox because `~/.pub-cache` is unreadable (`Operation not permitted`) and `/usr/local/share/flutter/bin/cache` is read-only.
- **Last completed hosted CI run (`gh run list`)**: unavailable in this shell sandbox.
- **`ZfaChainedFailureClassifier` defensive copy**: `lib/src/runtime/failure/failure_classifier.dart` was not read before the credit-budget stop, so whether `ZfaBootstrapBuilder.buildFailureClassifier()` (`zfa_module.dart:133-136`) passing lazy `_failureClassifiers.map(...)` retains live mutability is **unverified**.
- **External consumer repos (`zuraffa_codegen`, `zuraffa`, `zuraffa_flutter`, `zuraffa_session`, `dart_web_scraper`)**: outside the local read sandbox, so cross-repo caller counts for `ZfaMediaCacheService` and `ZfaSchemaMigrationPlan` are **unverified**.

