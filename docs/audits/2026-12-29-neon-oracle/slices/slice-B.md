# Slice B Audit Report — Reactive Runtime, UseCase, State, Controller, Route, Config, Connectivity, Platform, Link, Service, Query @ `6c702ba`

**Scope:** 30 files (9,614 LOC total: 25 hand-written `lib/src/runtime/{signals,state,controller,usecase,route,config,connectivity,platform,link,service,query}/*.dart` [4,402 LOC] + 5 generated `*.zorphy.dart` [5,212 LOC]), cross-checked against `zorphy_annotation@3.11.7` (`boundary.dart`), `meta@1.19.0`, `logging@1.3.0`, `lints@6.1.0`, Dart `3.14.0`, `AGENTS.md`, `tool/check_invariants.dart`, and corresponding `test/unit/**` + `test/contracts/**`.
**Excluded open issues:** `#451, #574, #575, #607, #612, #620, #621, #624–#656` (specifically checked `#636`, `#644`, `#651`, `#653`).
**Validation run:** Sandbox denied `~/.pub-cache`, `~/.config/gh`, `/var/folders`, and `/usr/local/share/flutter/bin/cache`, so `dart analyze` / `dart test` / `gh run list` could not complete locally; `git status` untouched/clean (read-only audit).

---

## 1. Architectural Strengths & Design Weaknesses (SWOT Input)

### Strengths
- **Weak owner-keyed signal GC model** (`zfa_signals.dart:24-56`): `Expando<_OwnerState>` + `WeakReference<Object>` cleanly scopes reactive islands to their owner; iterative `_drain()` with `DoubleLinkedQueue` avoids stack overflow on 50k-node linear cascades (`zfa_batch_test.dart:96-117`).
- **Wire-safe navigation & route contracts** (`zfa_navigation_port.dart`, `zfa_route_state.dart`): No `Object? extra`; multi-window/tab/profile/deep-link scoping is cleanly modeled as `@ZorphyValue`.
- **Clean lifecycle state in `ZfaPlatformPortRegistry`** (`zfa_platform_port.dart:58-120`): Clears `_port = null` synchronously before `await current.dispose()`, preventing double-dispose on overlapping `resetForTesting()`/`dispose()`.
- **Deterministic cross-platform FNV-1a rollout bucketing** (`feature_flag_service.dart:327-348`): 16-bit split `_multiply32` keeps intermediate products `< 2^53` for VM/web parity.
- **Typed `ZfaServiceKey<T>` equality** (`zfa_service_registry.dart:21-27`): `other.runtimeType == runtimeType` prevents covariant key aliasing (`ZfaServiceKey<String>` vs `ZfaServiceKey<Object>`).

### Design Weaknesses
- **No read-only signal view (`ZfaReadonlySignal<T>`)**: `ZfaController.state`, `ZfaConnectivityService.state`, `AppVersionGateService.watchStatus()`, `FeatureFlagService.watchFlag()`, and `KeyValueStore.watch()` all hand out mutable/disposable `ZfaSignal` instances. Any consumer mutating `.value` desynchronizes internal state / bypasses `onConnectivityChange` drivers (`ZfaTaskRunner`, `ZfaSyncWorker`), and calling `.dispose()` crashes the owning service with `StateError` on the next update.
- **Naive FIFO reactive scheduler**: `zfa_signals.dart` lacks a two-phase push-dirty / topological pull-evaluate scheduler and lacks `==` memoization on `ZfaComputed` recomputations, causing diamond glitches, wasted recomputations, and broken `#271` self-write protection across computed edges.
- **Runtime `runtimeType.toString()` classification**: `ZfaPlatformFailureMapper` (and `AppFailure._isTransportError`) relies on `runtimeType.toString()`, which silently breaks under Flutter `--obfuscate` release builds.
- **Doc/contract split-brain on `ZfaServiceRegistry` vs `ZfaContainer`**: `zfa_service_registry.dart:33-34` states `ZfaContainer` implements `ZfaServiceRegistry`, but generated `lib/src/di/zfa_container.dart:8` does not implement it and has incompatible signatures.
- **Non-Result throw boundary on `ZfaLink.send` & `ZfaRouteGuard`**: `ZfaLink.send` returns `Future<void>` (socket flush / encode errors throw raw exceptions); `ZfaRouteGuard` returns `FutureOr<bool>`/`FutureOr<String?>` and documents calling `context.throwIfCancelled()` directly, leaving normalization to host routers.

---

## 2. Verified, High-Confidence NEW Gaps

### 1. [High] `ZfaSignal` / `ZfaComputed` diamond glitch & double effect execution on every unbatched or batched diamond
- **Location:** `lib/src/runtime/signals/zfa_signals.dart:163-194,246-248,306-325,354-362`
- **Mechanism:** `ZfaSignal.value=` calls `subscriber._schedule(writer)` in insertion order without batching, and `_drain()` processes `_queue` FIFO without topological ordering. When an effect reads `s.value` then `c.value` (where `c` derives from `s`), `s._subscribers` is `[effect, c]`: setting `s.value = 2` drains `effect` **before** `c._process()` sets `c._dirty = true`, so `effect` observes the torn/stale pair `(s=2, c=old)` and then re-runs a second time once `c` marks dirty. Fails even inside `zfaBatch`.
- **Mask:** `test/unit/signals/zfa_computed_test.dart` only tests linear chains (`source -> plusOne -> timesTen`), never a diamond or an effect reading both `s` and `computed(s)`.
- **Fix:** Batch `ZfaSignal.value=` notifications and run a synchronous push-dirty phase across all transitive `ZfaComputed` dependents before draining `ZfaEffect`s (or schedule by topological depth).

### 2. [High] Throwing node in `_drain()` leaves remaining queued nodes permanently stuck with `_queued == true`
- **Location:** `lib/src/runtime/signals/zfa_signals.dart:138-144,163-194`
- **Mechanism:** If `node._process()` throws inside `_drain()`, the `while (_queue.isNotEmpty)` loop aborts and `finally` resets `_draining = false`, stranding every remaining queued node in `_queue` with `_queued == true`. Future writes to those nodes' signals hit `if (_queued) return;` (line 138) and silently drop notifications until some unrelated node triggers `_drain()` (and `node._rerunRequested` is also skipped).
- **Mask:** `test/unit/signals/zfa_signal_test.dart:80-100` tests a throwing drain with only one effect and no sibling/subsequent writes.
- **Fix:** In `_drain()`, either drain all remaining queued nodes capturing the first error to rethrow after the flush completes, or reset `_queued = false` and clear `_queue` on unwind so remaining subscribers stay live.

### 3. [High] `#271` self-write infinite-loop guard breaks across any `ZfaComputed` edge
- **Location:** `lib/src/runtime/signals/zfa_signals.dart:135-146,168-177,246-248,354-362`
- **Mechanism:** When an effect reads `c = ZfaComputed(() => s.value)` and writes `s.value = ...`, `c` is enqueued while `_draining == true`; `effect._process()` finishes (`_processing = false`), then `_drain()` runs `c._process()`, which calls `subscriber._schedule()` with `writer == null` and re-queues `effect` — spinning in an infinite synchronous loop.
- **Mask:** `test/unit/signals/zfa_effect_test.dart:146-158` only tests a direct `ZfaEffect -> ZfaSignal` self-write, never via a `ZfaComputed`.
- **Fix:** Propagate `writer` synchronously through the push-dirty phase of `ZfaComputed` while `effect._processing == true` so `effect._schedule(writer)` hits the `writer == this` suppression guard.

### 4. [High] `ZfaDefaultController._dispatchNow` mutates state, resurrects `_lastData`, and emits signals after mid-flight `dispose()` (plus inconsistent ready-subscriber error handling)
- **Location:** `lib/src/runtime/controller/zfa_controller.dart:148-206`
- **Mechanism:** `_dispatchOrdered` checks `if (_disposed)` only before `_dispatchNow` (line 148). If `dispose()` runs while `await _useCase.call(intent, ctx)` (line 166) is in flight, completion still executes `_state.put(data, slice)`, reassigns `_lastData = data` (defeating `dispose()`'s memory release at line 193), and notifies `_status` and `_stateSignal`. Additionally, `_status.value = slice` (line 175) sits inside `try`, so a throwing `Ready` subscriber causes `_fail` to overwrite `_status` to `Failed` and return `Err` even though `_state` was already mutated with `Ready` (and throws raw if `_fail`'s write throws).
- **Mask:** `test/unit/controller/zfa_controller_test.dart:200-217` only tests `dispatch()` called *after* `dispose()`, never `dispose()` during an in-flight dispatch; lines 243-267 assert the raw throw on the loading write.
- **Fix:** Re-check `if (_disposed)` right after `await _useCase.call(intent, ctx)` (returning `controller.disposed` `Err` without mutating `_state`, `_lastData`, or signals) and decouple signal writes from the use-case normalization `try`.

### 5. [High] `SocketZfaLink` & `IsolateZfaLink` never pause transport subscriptions on `onPause` (unbounded OOM + half-duplex `send()` deadlock), plus post-close `_failFrameTooLarge` crash & concurrent `close()` race
- **Location:** `lib/src/runtime/link/zfa_link.dart:64-81,101-129,208,234-281,317-326`
- **Mechanism:**
  1. `ZfaLinkBase`'s `onPause` only sets `_paused`, which blocks **outgoing** `this.send()` on the same endpoint (deadlocking full-duplex peers) and NEVER pauses `SocketZfaLink._subscription` or `IsolateZfaLink._subscription` — pausing `receiver.patches` buffers incoming wire frames in `_controller` without bound (OOM) while never applying TCP backpressure to the sender.
  2. `SocketZfaLink._failFrameTooLarge` (lines 317-326) lacks `if (_closed) return;` (unlike `onError` at line 272 and `receive` at line 138), throwing unhandled `StateError: Cannot add event after closing` on a late oversized chunk.
  3. `ZfaLinkBase.close()` (lines 114-129) sets `_closed = true` before `await _dispose()`, so a concurrent second `await link.close()` returns immediately before the socket finishes draining/destroying (up to 5s).
- **Mask:** `test/unit/link/zfa_link_test.dart:111-128` tests backpressure ONLY on loopback `InMemoryZfaLink` (sender == receiver), never on two-endpoint `SocketZfaLink`/`IsolateZfaLink`, and never tests concurrent `close()`.
- **Fix:** Add `_onPauseInput()`/`_onResumeInput()` hooks on `ZfaLinkBase` (pausing `_subscription` in `SocketZfaLink`/`IsolateZfaLink`, keeping the send gate only on `InMemoryZfaLink`), guard `_failFrameTooLarge` with `if (_closed) return;`, and cache/return a shared `Future<void>? _closing` in `close()`.

### 6. [High] `ZfaPlatformCallGuard.run()` hangs indefinitely on mid-flight `context.cancellation` and ignores `context.clock` for deadlines
- **Location:** `lib/src/runtime/platform/zfa_platform_call_guard.dart:64-92`
- **Mechanism:** `run()` awaits `pending` directly without racing `context.cancellation.addCancelListener(...)`, so cancelling a stalled native call never returns until the call finishes or times out. When a deadline is set, `pending.timeout(remaining)` uses Dart's wall-clock `Timer` instead of `context.clock.sleep(remaining)`, breaking `ZfaVirtualClock` proofs.
- **Mask:** `test/unit/platform/zfa_platform_call_guard_test.dart:44-54` calls `completer.complete(7)` right after `context.cancellation.cancel()`, hiding the hang.
- **Fix:** Race `pending` against a cancel-listener `Completer` (detaching in `finally`, absorbing late `pending` errors via `.ignore()`) and `context.clock.sleep(remaining)` when `deadline != null`.

### 7. [High] `I18nService.pluralCategoryFor` crashes with `AssertionError` (debug) / misclassifies (release) for finite doubles `>= 1e21`, and misclassifies `1e19..1e20` and `minInt64`
- **Location:** `lib/src/runtime/service/zfa_services.dart:196-200,245-278`
- **Mechanism:** On Dart VM, `(1e21).truncate()` saturates to `9223372036854775807 != 1e21`, entering `_plainDecimal(1e21)` where `point = 22 > 0` trips `assert(point <= 0)` in debug/test and returns `'0.1'` (`v=1, f=1`) in release. Doubles in `[2^63, 1e21)` fail `n == i` and get `v=1` (misclassified as fractions). `-9223372036854775808` (`minInt64`) overflows `.abs()` to negative, giving `i % 10 == 2` instead of `8` (East Slavic `'few'` instead of `'many'`).
- **Mask:** `test/unit/service/zfa_services_test.dart:335-343` tests only `5e-7`, `1.5e-10`, `NaN`, and `±Infinity`, never large finite doubles or `minInt64`.
- **Fix:** Every IEEE-754 double `>= 2^53` is an exact integer (`v=0, f=0`); handle `double >= 2^53` and `minInt64` via `BigInt` (or exact mod-1000000 reduction) before calling `truncate()`/`.abs()`.

### 8. [High] `InlineComputePool.run()` turns `ZfaContextAbortedException` into `UnexpectedFailure` and skips post-flight abort check
- **Location:** `lib/src/runtime/service/zfa_compute_pool.dart:49-62` (verified against `lib/src/runtime/failure/app_failure.dart:231-247`)
- **Mechanism:** `on Object catch` routes all throws to `AppFailure.from`, which does not unwrap `ZfaContextAbortedException`, so a `work` callback invoking `context.throwIfCancelled()` returns `UnexpectedFailure` instead of `CancelledFailure`/`TimeoutFailure`/`PolicyDeniedFailure` (unlike siblings `ZfaUseCase`, `ZfaStreamUseCase`, `ZfaBackgroundUseCase`, `ZfaPlatformFailureMapper`). Also omits a post-`work` `context?.abortFailure` check.
- **Mask:** `test/unit/runtime/zfa_compute_pool_test.dart:74-96` only throws `StateError` and `AppFailure`, never `ZfaContextAbortedException`.
- **Fix:** Catch `on ZfaContextAbortedException catch (aborted) => Err(aborted.failure)` before `on Object`, and re-check `context?.abortFailure` before returning `Ok`.

### 9. [Medium] `ZfaStreamUseCase` & `StreamBackpressurePolicy.pipe` leak unhandled async cancel errors, crash on post-close source events, and use O(N²) buffer eviction
- **Location:** `lib/src/runtime/usecase/zfa_usecase.dart:190,253-260,368-436`
- **Mechanism:**
  1. `unawaited(terminateWithError(...))` awaits `pendingCancel` (line 190) unguarded, and `onCancel` (line 259) + `failOnOverflow` (line 417) call `unawaited(sub.cancel())` — any upstream `onCancel` rejecting throws an unhandled async exception into the zone (AGENTS.md rule 4).
  2. `StreamBackpressurePolicy.pipe` calls `out!.add(value)` (line 431) and `out!.addError(...)` (line 434) without checking `out!.isClosed`, crashing with `StateError` if a source emits after `failOnOverflow` closes `out`.
  3. `ZfaStreamUseCase.onCancel` (lines 253-260) never sets `terminated = true`, and `buffer.removeAt(0)` (lines 371, 413) is O(N²).
- **Mask:** `test/unit/usecase/zfa_usecase_test.dart` only uses `StreamController`s whose `onCancel` never fails and never emits after cancel.
- **Fix:** Swallow/normalize cancel errors with `.catchError((Object _) {})`, check `if (out!.isClosed) return;` in `pipe`'s `onData`/`onError`, set `terminated = true` in `onCancel`, and replace `List` `buffer` with `Queue<T>`.

### 10. [Medium] `ZfaFeatureState._keyText` overflows stack on cyclic keys and diverges from `zfaCanonicalKeyText` on `-0.0`, `DateTime` timezones, and `Set`s
- **Location:** `lib/src/runtime/state/zfa_feature_state.dart:93-112` (sibling: `lib/src/durable/store/zfa_principal_key.dart:79-115`)
- **Mechanism:** No ancestor-set cycle/depth guard on `Map`/`List` (`StackOverflowError`); `-0.0` renders differently from `0.0`; UTC vs local `DateTime` for the same instant render differently; `Set` falls through to unframed `toString()`, colliding `{'a', 'b'}` with `{'a, b'}`.
- **Mask:** `test/unit/state/zfa_feature_state_test.dart` never passes cyclic containers, `-0.0`, non-UTC `DateTime`, or `Set` keys.
- **Fix:** Add cycle/depth guard, normalize `-0.0 -> 0.0` and `DateTime -> toUtc().toIso8601String()`, and canonicalize `Set` (sorted framed elements) or reject unsupported key kinds.

### 11. [Medium] `asyncSliceFromWire` drops `/data`, `/failure`, and `/staleData` JSON pointer prefixes on nested `FieldViolation`s
- **Location:** `lib/src/runtime/state/async_slice.dart:125-130,162-167,172-177` (contrast `async_slice.zorphy.dart:495,722,738`)
- **Mechanism:** Returns inner `decoded.violations`, `failure.violations`, and `decodedStale.violations` unprefixed, so a malformed nested `failure.kind` reports `/kind` (indistinguishable from outer slice `/kind`) and violations in `data` vs `staleData` lose their field prefix, violating `FieldViolation.path` (`zorphy_annotation@3.11.7` `boundary.dart:145`).
- **Mask:** `test/unit/state/async_slice_wire_test.dart:77,140,149` only assert `isOk == false`, never inspecting `violations[].path`.
- **Fix:** Prefix nested violation paths with `/data`, `/failure`, and `/staleData`.

### 12. [Medium] `AppVersionGateService` & `FeatureFlagService` mis-handle whitespace versions, leak raw `source.fetch()` throws, and `FeatureFlagService` updates watchers unbatched & races `refresh()`/`goOffline()`/`_cache.write()`
- **Location:** `lib/src/runtime/config/app_version_gate_service.dart:102-112,161-175`; `lib/src/runtime/config/feature_flag_service.dart:160-195,264-297`
- **Mechanism:**
  1. Whitespace-only `currentVersion: ' '` passes `isEmpty == false` and parses via `compareAppVersions` as `0.0.0`, bricking the app with `forceUpgradeRequired` (and whitespace `maxAppVersion: ' '` disables flags for every device).
  2. Both `refresh()` methods omit `try / on Object catch` around `await source.fetch()`, leaking raw exceptions out of `Future<Result<void, AppFailure>>` (AGENTS.md rule 4).
  3. `FeatureFlagService._refreshWatchers()` writes N signals outside `zfaBatch(...)` (multi-flag effects glitch N times); `applySnapshot` leaves watchers stale if `_cache.write` throws; `goOffline()` / overlapping `refresh()` have no generation guard so stale fetches resurrect `isOnline == true`.
- **Mask:** `app_version_gate_service_test.dart` & `feature_flag_service_test.dart` test only literal `''`, non-throwing synchronous fakes, and single-flag effects.
- **Fix:** Check `.trim().isEmpty`, catch `on Object` in `refresh()` via `AppFailure.from`, wrap `_refreshWatchers()` in `zfaBatch`, add a fetch generation counter, and ensure watchers refresh even if `_cache.write` fails (or fail atomically).

### 13. [Medium] `ZfaComputed` has no cycle guard (`StackOverflowError` on self/mutual recursion)
- **Location:** `lib/src/runtime/signals/zfa_signals.dart:306-325`
- **Mechanism:** `_dirty` stays `true` until `_compute()` returns, so `a -> b -> a` recurses unboundedly to `StackOverflowError` (contrast `ZfaServiceScope`'s `_resolving` cycle guard).
- **Mask:** `test/unit/signals/zfa_computed_test.dart` never tests cyclic computeds.
- **Fix:** Track `bool _computing = false;` (reset in `finally`) and throw `StateError('Cyclic ZfaComputed evaluation')` on re-entry.

### 14. [Medium] `EntityQuery` lacks value `==`, `hashCode`, `toString`, and `@immutable`
- **Location:** `lib/src/runtime/query/entity_query.dart:10-25`
- **Mechanism:** Two non-`const` `EntityQuery` instances with equal `params`/`limit`/`offset` compare unequal (identity `==`), breaking `ZfaSignal<EntityQuery>` deduplication and cache/dedupe keys, and violating AGENTS.md rule 3 (`@immutable`).
- **Mask:** `test/unit/entity_query_test.dart:27-33` tests `identical(a, b)` on two `const` literals only.
- **Fix:** Add `@immutable`, deep map `==` / `hashCode`, and `toString()`.

### 15. [Medium] `I18nService.normalizeLocaleTag` corrupts BCP-47 extension and private-use subtags
- **Location:** `lib/src/runtime/service/zfa_services.dart:159-184`
- **Mechanism:** Applies 2-letter region uppercasing and 4-letter script Titlecasing to every subtag after index 0, even after `-u-`/`-t-`/`-x-` singletons: `'en-u-ca-gregory'` becomes `'en-u-CA-gregory'` and `'en-x-test'` becomes `'en-x-Test'`.
- **Mask:** `test/unit/service/zfa_services_test.dart:156-168` never passes extension/private-use tags to `normalizeLocaleTag`.
- **Fix:** Once a 1-char singleton subtag is seen (`subtag.length == 1`), lowercase all remaining subtags.

### 16. [Medium] `ZfaServiceScope.child()` ignores disposal and lazy factories mutating/disposing the scope during `create(this)` corrupt `_entries`
- **Location:** `lib/src/runtime/service/zfa_service_registry.dart:125-141,159-166`
- **Mechanism:** `child()` omits `_ensureOpen()`, and `maybeResolve` unconditionally writes `_entries[key] = created;` after `entry.create(this)` even if the factory called `dispose()` (resurrecting an entry in a disposed scope) or `register(key, ...)` (silently overwriting the explicit registration).
- **Mask:** `test/unit/service/zfa_service_registry_test.dart` never calls `child()` after `dispose()` or mutates the scope from inside a lazy factory.
- **Fix:** Call `_ensureOpen()` in `child()` and guard `_entries[key] = created` with `if (!_disposed && identical(_entries[key], entry))`.

### 17. [Low — bundled hygiene/drift] Doc drift, unlogged listener errors / re-entrant inversion, dead `Completer`
- **Locations:**
  - `lib/src/runtime/service/zfa_service_registry.dart:33-34` vs `lib/src/di/zfa_container.dart:8` — doc claims `ZfaContainer` implements `ZfaServiceRegistry`; it does not.
  - `lib/src/runtime/connectivity/zfa_connectivity_service.dart:107-120` — `update()` silently drops listener errors without `Zone.current.handleUncaughtError` (unlike `CancellationToken._cancelSelf:134`) and notifies `onConnectivityChange` in inverted order if a `ZfaSignal` subscriber calls `update()` re-entrantly.
  - `lib/src/runtime/usecase/zfa_usecase.dart:364,384-407` — `StreamBackpressurePolicy.pipe` allocates a `Completer<void>` for `resumeGate` whose `.future` is never awaited (use `bool paused`).
  - `lib/src/runtime/platform/zfa_platform_failure_mapper.dart:74-105` — omits `StackTrace?` parameter and structured `_failureLog` emission (contrast `AppFailure.from`).

---

## 3. Fold-ins to Existing Open Issues

- **FOLD-IN to `#644` (`lib/src/runtime/config/zfa_app_version.dart:62-63,99-101`):** Beyond non-numeric core segments (`v2.0.0`, `1.2a.0`), `int.tryParse` accepts signed integers (`'-1'`, `'+1'`) in **both** core segments (`1.-2.0 < 1.0.0`) and **prerelease identifiers** (`1.0.0--1` parses `'-1'` as numeric `-1 < 0` instead of alphanumeric `> 0`, violating SemVer 2.0.0 §9 where numeric identifiers are `[0-9]+` digits only). Mask: `test/unit/config/zfa_app_version_test.dart` tests only unsigned numeric identifiers.
- **FOLD-IN to `#651` (sibling at `lib/src/runtime/platform/zfa_platform_failure_mapper.dart:80`):** Same `--obfuscate` `error.runtimeType.toString()` bypass causes 100% of `MissingPluginException` and `PlatformException` errors in obfuscated Flutter release builds to miss `_missingPluginTypeNames`/`_channelErrorTypeNames` and silently misclassify as `UnexpectedFailure(code: 'platform_native_error')`. Mask: `test/unit/platform/zfa_platform_failure_mapper_test.dart:6-17` tests unobfuscated VM classes.
- **`#636` & `#653`:** No overlap/fold-in needed (`#636` only adds `ZfaDependency.hasSubscribers` for `_StoreRevisions`; `#653` adds `RemovableKeyValueStore`).

---

## 4. Refutation Ledger

- `H1`: Throwing node in `zfa_signals.dart:_drain` strands remaining queued nodes with `_queued == true` → **VERIFIED** (`zfa_signals.dart:138,163-194`, Gap #2).
- `H2`: Diamond `s -> c(s)` + `effect(s, c)` glitches & runs twice → **VERIFIED** (`zfa_signals.dart:246-248,306-362`, Gap #1).
- `H3`: `#271` self-write guard fails across `ZfaComputed` → **VERIFIED** (`zfa_signals.dart:135-146,354-362`, Gap #3).
- `H4`: Cyclic `ZfaComputed` causes `StackOverflowError` → **VERIFIED** (`zfa_signals.dart:306-325`, Gap #13).
- `H5`: `ZfaComputed.dispose()` missing `_rerunRequested = false` causes dead rerun → **DISPROVED** (`ZfaComputed._process` never runs user code while `_draining == true`, so `_rerunRequested` cannot be set on a `ZfaComputed`).
- `H6`: `ZfaComputed` missing `==` memoization is a contract bug → **DISPROVED** (lazy doc at `zfa_signals.dart:295-301` makes no memoization claim; recorded as SWOT weakness).
- `H7`: `asyncSliceFromWire` drops `/data`, `/failure`, `/staleData` prefixes → **VERIFIED** (`async_slice.dart:125-177` vs `async_slice.zorphy.dart:495,722,738`, Gap #11).
- `H8`: `ZfaFeatureState._keyText` cyclic crash + `-0.0`/`DateTime`/`Set` drift → **VERIFIED** (`zfa_feature_state.dart:93-112` vs `zfa_principal_key.dart:79-115`, Gap #10).
- `H9`: `ZfaDefaultController._dispatchNow` mutates state & resurrects `_lastData` after mid-flight `dispose()` → **VERIFIED** (`zfa_controller.dart:148-206`, Gap #4).
- `H10`: `ZfaStreamUseCase` idle stream ignores deadline timer → **DISPROVED** (documented cooperative per-emission deadline contract; tested at `zfa_usecase_test.dart:590-607`).
- `H11`: `ZfaStreamUseCase` / `StreamBackpressurePolicy.pipe` unhandled async cancel errors + post-close `out.add`/`addError` crash + O(N²) `removeAt(0)` → **VERIFIED** (`zfa_usecase.dart:190,259,368-436`, Gap #9).
- `H12`: `IsolateZfaLink._dispose()` leaks `ReceivePort` by calling only `_subscription.cancel()` → **DISPROVED** (in `dart:isolate`, cancelling a `ReceivePort`'s subscription closes the `ReceivePort`).
- `H13`: `SocketZfaLink`/`IsolateZfaLink` ignore `onPause` on incoming subscription + `_failFrameTooLarge` missing `_closed` check + concurrent `close()` race → **VERIFIED** (`zfa_link.dart:64-81,114-129,208,234-281,317-326`, Gap #5).
- `H14`: `AppVersionGateService`/`FeatureFlagService` whitespace version bricking + unguarded `source.fetch()` + unbatched `_refreshWatchers()` → **VERIFIED** (`app_version_gate_service.dart:102-112,161-175`; `feature_flag_service.dart:160-195,264-297`, Gap #12).
- `H15`: `zfa_app_version.dart` signed-int acceptance (`-1`, `+1`) in prerelease/core → **VERIFIED** (`zfa_app_version.dart:62-63,99-101`, Fold-in to `#644`).
- `H16`: `ZfaPlatformCallGuard.run()` hangs on mid-flight cancel + uses wall clock instead of `context.clock` → **VERIFIED** (`zfa_platform_call_guard.dart:64-92`, Gap #6).
- `H17`: `ZfaPlatformCallGuard.run()` leaks unhandled error when `pending` rejects after `Future.timeout` → **DISPROVED** (Dart's `Future.timeout` attaches an error handler to `this` and drops post-timeout rejections).
- `H18`: `ZfaPlatformFailureMapper` breaks under `--obfuscate` → **VERIFIED** (`zfa_platform_failure_mapper.dart:80`, Fold-in to `#651`).
- `H19`: `ZfaPlatformPortRegistry` double-disposes on concurrent `resetForTesting()`/`dispose()` → **DISPROVED** (`_port = null` executes synchronously before `await current.dispose()`, `zfa_platform_port.dart:93-109`).
- `H20`: `ZfaServiceScope.resolve` after `dispose()` erroneously resolves parent → **DISPROVED** (explicitly documented at `zfa_service_registry.dart:71` and pinned by `zfa_service_registry_test.dart:102-104`).
- `H21`: `ZfaServiceScope.child()` ignores disposal & lazy factory re-entrancy corrupts `_entries` → **VERIFIED** (`zfa_service_registry.dart:125-141,159-166`, Gap #16).
- `H22`: `I18nService.pluralCategoryFor` crashes/misclassifies on finite doubles `>= 1e21` (`1e19..1e20`, `minInt64`) → **VERIFIED** (`zfa_services.dart:196-200,245-278`, Gap #7).
- `H23`: `I18nService.pluralCategoryFor` overflows `int.parse` on subnormal tiny doubles (`1e-308`) → **DISPROVED** (IEEE-754 `double.toString()` emits at most 17 significant digits, and Dart VM `int.parse` ignores leading zeros, so `<= 10^17 < 2^63`).
- `H24`: `I18nService.normalizeLocaleTag` mangles BCP-47 extension/private-use subtags → **VERIFIED** (`zfa_services.dart:159-184`, Gap #15).
- `H25`: `InlineComputePool.run()` misclassifies `ZfaContextAbortedException` as `UnexpectedFailure` + skips post-flight abort check → **VERIFIED** (`zfa_compute_pool.dart:49-62`, Gap #8).
- `H26`: `EntityQuery` lacks value `==`/`hashCode`/`toString`/`@immutable` → **VERIFIED** (`entity_query.dart:10-25`, Gap #14).

---

## 5. Not Verified

- **Live gate execution & hosted CI history:** `dart analyze --fatal-infos`, `dart test -j 2`, `scripts/check_coverage.sh`, `tool/check_invariants.dart`, and `gh run list` could not complete because the sandbox blocked read/write access to `~/.pub-cache`, `~/.config/gh`, `/var/folders`, and `/usr/local/share/flutter/bin/cache`.
- **Tails of 4 generated `*.zorphy.dart` files:** Lines 301+ of `telemetry_record.zorphy.dart`, `zfa_route_state.zorphy.dart`, `zfa_app_version_policy.zorphy.dart`, and `zfa_feature_flag.zorphy.dart` (including `TelemetryRecord.toWire()` `attributes`/`metrics` NaN handling) were not read before budget cutoff.
- **External consumer repos** (`zuraffa`, `zuraffa_flutter`, `zuraffa_codegen`, `zuraffa_ui`) were not grepped for `/src/` imports or custom `ZfaLink`/`ZfaNavigationPort` implementations.

