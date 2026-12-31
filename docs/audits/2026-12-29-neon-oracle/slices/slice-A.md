# Slice A Audit Report — Core Runtime Primitives (`arrrrny/zuraffa_core` @ `6c702ba`)

**Scope**: 35 files total (23,267 LOC) — 27 hand-written files (3,863 LOC) + 8 generated `*.zorphy.dart` parts (19,404 LOC) across `failure/`, `context/`, `lifecycle/zfa_drain.dart`, `money/`, `annotation/`, `descriptor/zfa_descriptor_key.dart`, `spec/`, `plugin/`, `zfa_pool.dart`, `zfa_task_retry_policy.dart`.
**Verified against**: Dart SDK `3.14.0`, `zorphy_annotation@3.11.7` (`lib/src/boundary.dart`, `equality.dart`, `zorphy_entity_descriptor.dart`, `patch_wire.dart`), `meta@1.19.0`, `logging@1.3.0`, `lints@6.1.0`, `AGENTS.md`.
**Excluded open issues**: `#624`, `#625`, `#632`, `#645`, `#650`, `#655`, `#656` (plus all other open issues in `open_issues_index.txt`).
**Validation gates**: `git status --short` clean; `dart format --output=none --set-exit-if-changed lib test tool` exited `0`; `dart analyze`, `dart run tool/check_invariants.dart`, `dart test`, and `gh run list` blocked by read-only sandbox denying writes to `~/.dart-tool`, `~/.dartServer`, `/usr/local/share/flutter/bin/cache/`, and `~/.config/gh/config.yml`.

---

## 1. SWOT Summary (Strengths & Systemic Weaknesses)

### Strengths
- **Exact BigInt money core & safe-int ceiling**: `ZfaMoneyArithmetic` (`zfa_money_extensions.dart:152-320`) uses `BigInt` throughout `add`/`subtract`/`multiply`/`allocate` and checks `2^53 - 1` (`_maxSafeMinorUnits`) for VM/web parity; `allocate`'s largest-remainder distribution mathematically prevents zero-ratio entries from receiving remainders (`zfa_money_test.dart:568-669`).
- **Sealed failure vocabulary & boundary codecs**: `AppFailure` (`app_failure.dart`, `app_failure.zorphy.dart`), `Result` (`result.dart`), and `ZfaLayerSpec` unions compile exhaustive switches with zero default arms; `AppFailure.interrupted` retains `zfaCheckJsonValue` in the generated union factory (`app_failure.zorphy.dart:184-200`) and `appFailureFromWireChecked` guards nested `CompositeAbortFailure` trees (`app_failure_extensions.dart:49-103`).
- **Deterministic virtual time & cooperative-abort separation**: `ZfaContextAbortedException` prevents `on AppFailure` handlers from swallowing cooperative aborts (`zfa_context_test.dart:339-353`); `ZfaTaskRetryPolicy._fnv1aStep` uses shift-sum 31-bit arithmetic pinned across VM/dart2js (`zfa_task_retry_policy_test.dart:110-130`).

### Systemic Design Weaknesses
- **Hand-written `==`/`hashCode` drift vs Zorphy**: Every `@ZorphyValue` gets deep equality/hashing via `ZorphyCollections`, whereas hand-written runtime primitives (`ZfaContext.hashCode` using `metadata.entries`; `Ok`/`Err` omitting `runtimeType == other.runtimeType`) violate `Object.==`/`hashCode` laws.
- **VM-only testing masks JS/web precision traps**: `_ClockSequenceIds` (`micros * 8`) exceeds `2^53 - 1` and silently loses uniqueness on dart2js despite cross-platform claims elsewhere in the slice.
- **Incomplete boundary enforcement across sibling paths**: `ZfaCostLedger.recordCost` (#625) is guarded while `CostBudget.add`/constructor stays unguarded; `zfaPrincipalKeyOf` guards scalar nulls but skips composite nulls; `ZfaPool.withResource` normalizes `ZfaContextAbortedException` into `UnexpectedFailure`.

---

## 2. Verified NEW Gaps

### 1. [HIGH] `ZfaMoneyArithmetic.multiply(..., rounding: ZfaMoneyRounding.ceiling)` adds `+1` on every exact division (zero remainder)
- **Location**: `lib/src/runtime/money/zfa_money_extensions.dart:332-345` (`_divideWithRounding`)
- **Defective code**:
  ```dart
  final BigInt remainder = numerator - quotient * denominator;
  final bool negative = remainder.isNegative;
  ...
  case ZfaMoneyRounding.ceiling:
    return negative ? quotient : quotient + BigInt.one;
  ```
- **Concrete failure**: Guaranteed wrong answer on **100% of exact divisions** with `ZfaMoneyRounding.ceiling`: `BigInt.zero.isNegative` is `false`, so `100 * 1/1` → `101`, `0 * 1/1` → `1`, `-4 * 1/2` → `-1`, and `maxSafe * 1/1` overflows to `Err`.
- **Masking test**: `test/unit/zfa_money_test.dart:519-550` only tests `5/2` and `-5/2` (both non-zero remainders) under `ceiling`.
- **Single-PR fix**: Change line 343 to `return remainder > BigInt.zero ? quotient + BigInt.one : quotient;`; add exact-division tests (`0`, positive, negative, `maxSafe`) for all 5 rounding modes.

### 2. [HIGH] `ZfaContext.hashCode` hashes fresh `MapEntry` instances, breaking `hashCode` stability and `==`/`hashCode` contract for every context with non-empty `metadata`
- **Location**: `lib/src/runtime/context/zfa_context.dart:349-361` (`ZfaContext.hashCode`)
- **Defective code**:
  ```dart
  Object.hashAllUnordered(metadata.entries),
  ```
- **Concrete failure**: In `dart:core`, `Map.entries` allocates fresh `MapEntry` objects on each read and `MapEntry` inherits identity `Object.hashCode` (contrast `zorphy_annotation@3.11.7/lib/src/equality.dart:68-73`, which hashes `Object.hash(key, value)`). On **100% of `ZfaContext` instances with non-empty `metadata`**, `ctx.hashCode != ctx.hashCode` across consecutive reads and `left == right` has `left.hashCode != right.hashCode`, breaking `Map`/`Set` lookups.
- **Masking test**: `test/unit/zfa_context_test.dart:145-163` asserts `expect(left, right)` on non-empty `metadata` but omits `expect(left.hashCode, right.hashCode)`; all `hashCode` tests use empty `metadata`.
- **Single-PR fix**: Replace line 360 with `Object.hashAllUnordered(metadata.entries.map((e) => Object.hash(e.key, e.value)))`; add non-const non-empty `metadata` `hashCode` + `HashSet` membership tests.

### 3. [HIGH] `Ok.==` and `Err.==` violate symmetry under Dart covariant generics
- **Location**: `lib/src/runtime/failure/result.dart:93-98,145-150` (`Ok.==`, `Err.==`)
- **Defective code**:
  ```dart
  bool operator ==(Object other) =>
      identical(this, other) || (other is Ok<T, F> && other.value == value);
  ```
- **Concrete failure**: `const Ok<num, AppFailure>(1) == const Ok<int, AppFailure>(1)` is `true` while the reverse is `false` (same for `Err<int, AppFailure>` vs `Err<int, NetworkFailure>`), violating `Object.==` symmetry. Compare `zorphy_annotation@3.11.7/lib/src/boundary.dart:102-106,137-141`, which checks `runtimeType == other.runtimeType` specifically for this reason.
- **Masking test**: `test/unit/result_test.dart:67-86` only compares `Result<int, AppFailure>` against `Result<int, AppFailure>`.
- **Single-PR fix**: Guard `runtimeType == other.runtimeType` in `Ok.==` and `Err.==`, hash with `Object.hash(runtimeType, value)` / `Object.hash(runtimeType, failure)`, and add cross-type symmetry tests.

### 4. [HIGH] `ZfaPool.withResource` misclassifies thrown `ZfaContextAbortedException` as non-retryable `UnexpectedFailure` (cross-file chain)
- **Location**: `lib/src/runtime/zfa_pool.dart:89-93`; `lib/src/runtime/failure/app_failure.dart:231-249`; `lib/src/runtime/context/zfa_context.dart:288-293`
- **Defective code**:
  ```dart
  // zfa_pool.dart:89-93
  try {
    return Ok<T, AppFailure>(await Future<T>.sync(callback));
  } on Object catch (error, stackTrace) {
    return Err<T, AppFailure>(AppFailure.from(error, stackTrace));
  }
  ```
- **Concrete failure**: Any pooled callback that hits `ctx.throwIfCancelled()` throws `ZfaContextAbortedException(CancelledFailure/TimeoutFailure/PolicyDeniedFailure)`. Because `ZfaContextAbortedException` is not an `AppFailure`, `AppFailure.from` logs a spurious `WARNING` and wraps it as `UnexpectedFailure` — erasing cancellation/timeout identity and flipping retryable `TimeoutFailure` to non-retryable `UnexpectedFailure`.
- **Masking test**: `test/unit/runtime/zfa_pool_test.dart:226-232` only tests throwing a bare `AppFailure` (`throw AppFailure.notFound(...)`), never `ctx.throwIfCancelled()`.
- **Single-PR fix**: Add `on ZfaContextAbortedException catch (aborted) { return Err<T, AppFailure>(aborted.failure); }` before `on Object` in `ZfaPool.withResource` (independent of `#650`, or pair cleanly after it) and add a `ctx.throwIfCancelled()` callback test.

### 5. [MEDIUM] `CancellationToken.addCancelListener` detach function is non-idempotent under duplicate registrations and silently detaches another subscriber's listener
- **Location**: `lib/src/runtime/context/cancellation_token.dart:89-96` (`addCancelListener`)
- **Defective code**:
  ```dart
  _cancelListeners.add(listener);
  return () => _cancelListeners.remove(listener);
  ```
- **Concrete failure**: When two callers register the same function/tear-off `fn` (`d1 = addCancelListener(fn); d2 = addCancelListener(fn);`), calling `d1()` twice — explicitly documented as idempotent at lines 80-83 — removes `d2`'s live listener on the second call so `d2` never fires on `cancel()`.
- **Masking test**: `test/unit/cancellation_token_test.dart:100-110` registers only a single listener before calling `detach()` twice.
- **Single-PR fix**: Wrap each registration with a per-call `var detached = false;` flag (and ideally remove by unique entry object) so `d1()` is strictly once-only; add duplicate-function detach test.

### 6. [MEDIUM] `zfaJsonValueViolation` / `zfaCheckJsonValue` produces malformed double-slash RFC 6901 pointers (`//0`, `//key`) on default `path`
- **Location**: `lib/src/runtime/failure/json_safety.dart:49-52,93,118`
- **Defective code**:
  ```dart
  }) => _jsonViolation(value, path.isEmpty ? '/' : path);
  // lines 93, 118: '$path/$index' and '$path/${_jsonPointerSegment(key)}'
  ```
- **Concrete failure**: Calling `zfaJsonValueViolation([DateTime(2026)])` or `zfaJsonValueViolation({'a': double.nan})` sets root `path = '/'`, producing `'//0'` / `'//a'` (which in RFC 6901 refers to child of empty key `""`, not `/0` or `/a`).
- **Masking test**: `test/unit/json_safety_test.dart:6-39` always passes explicit `path: '/partialOutput'` for nested cases and only tests `zfaIsJsonValue` (bool) for nested default-path values.
- **Single-PR fix**: Use `final prefix = path == '/' ? '' : path;` when forming child pointers (`'$prefix/$index'`, `'$prefix/${_jsonPointerSegment(key)}'`), preserving `'/'` for root scalar violations; add default-path nested pointer assertions.

### 7. [MEDIUM] `ZfaVirtualClock.advance` jumps `_now` to final target before firing earlier timers, and drops remaining due timers if one callback throws
- **Location**: `lib/src/runtime/context/zfa_virtual_clock.dart:102-127` (`advance`, `_fireDueTimers`)
- **Defective code**:
  ```dart
  if (by > Duration.zero) {
    _now = _now.add(by);
    _fireDueTimers();
  }
  ```
- **Concrete failure**: (a) On `advance(10s)`, a timer due at `T0 + 3s` sees `clock.now == T0 + 10s`; if it schedules a `+2s` follow-up timer (due `T0 + 5s`), it is scheduled at `T0 + 12s` and skipped during the advance. (b) If an earlier timer callback throws, `_fireDueTimers` exits early and every remaining due timer at `<= target` stays queued unfired.
- **Masking test**: `test/unit/zfa_virtual_clock_test.dart:84-93` only checks fire order `['early', 'late']` without reading `clock.now` inside callbacks, chaining timers, or throwing.
- **Single-PR fix**: Step `_now = next._due` for each timer due `<= target`, finalize `_now = target` after the loop, and isolate throwing callbacks via `Zone.current.handleUncaughtError` (matching `CancellationToken._cancelSelf`).

### 8. [MEDIUM] `ZfaDescriptorPrincipalKey.zfaPrincipalKeyOf` omits null-component validation for composite descriptors (and `zfaPrincipalKeyField` throws raw `StateError` on empty key fields)
- **Location**: `lib/src/runtime/descriptor/zfa_descriptor_key.dart:36,45-54`
- **Defective code**:
  ```dart
  if (encoded.length == 1) {
    final Object? value = encoded.values.single;
    if (value != null) return value;
    throw _absentPrincipalKey(typeName, encoded.keys.single);
  }
  return Map<String, Object?>.unmodifiable(encoded);
  ```
- **Concrete failure**: `ZorphyEntityDescriptor.validateKey` (`zorphy_annotation@3.11.7/lib/src/zorphy_entity_descriptor.dart:131-140`) explicitly notes composite identities may have nullable components that must fail before bucketing. `zfaPrincipalKeyOf` only rejects `null` when `encoded.length == 1`; for `{'sellerId': 's1', 'sku': null}` it silently returns the partial map, allowing `ZfaStore.upsert` (`zfa_store.dart:192`) to bucket a null-keyed row under `m{"@key":m{"sellerId":s"s1","sku":n}}`. Empty `encoded` also silently returns `{}`.
- **Masking test**: `test/runtime/descriptor/zfa_descriptor_key_test.dart:99-125,216-237` only tests `_NullKeyDescriptor` with a single-component key (`{'id': null}`).
- **Single-PR fix**: Reject empty `encoded` and any `entry.value == null` in composite `encoded` with `AppFailure.boundaryViolation(code: 'key.absent', ...)` naming every null field; add composite-null unit test.

### 9. [MEDIUM] `_ClockSequenceIds.nextId()` multiplies `microsecondsSinceEpoch * 8` (`~1.4e16 > 2^53`), causing ID collisions on dart2js/web
- **Location**: `lib/src/runtime/context/zfa_context.dart:381-383` (`_ClockSequenceIds.nextId`)
- **Defective code**:
  ```dart
  String nextId() => (_clock.now.microsecondsSinceEpoch * 8 + _issued++)
      .toRadixString(16)
      .padLeft(16, '0');
  ```
- **Concrete failure**: For 2026 timestamps (`~1.767e15` µs), `micros * 8 ≈ 1.414e16 > 2^53 - 1 (9.007e15)`. On JS/web (`int` = float64), incrementing `_issued++` by 1 is rounded away, so `root.spanId` collides with `traceId` and consecutive `root.child().spanId` calls emit duplicate IDs.
- **Masking test**: `test/unit/zfa_context_test.dart:209-225,771-781` runs only on 64-bit VM ints.
- **Single-PR fix**: Compute `(BigInt.from(_clock.now.microsecondsSinceEpoch) * BigInt.from(8) + BigInt.from(_issued++)).toRadixString(16).padLeft(16, '0')` (identical output on VM, exact on web/Wasm, matching `canonical_json.dart:145`).

### 10. [MEDIUM] `CostBudget` accepts negative spend and `NaN`/`Infinity` in constructor and `add()`, disabling `isExhausted` (even when passed as `ZfaCostLedger.limits` after `#625`)
- **Location**: `lib/src/runtime/context/cost_budget.dart:18-24,45-55,91`
- **Defective code**:
  ```dart
  spentTokens: _spentTokens + tokens, spentUsd: _spentUsd + usd, ...
  static bool exceeds(num spent, num max) => max > 0 && spent >= max;
  ```
- **Concrete failure**: `#625` guards `ZfaCostLedger.recordCost` and marks `cost_budget.dart` out of scope. Direct `CostBudget.add(tokens: -5)` rewinds spend; `CostBudget.add(usd: double.nan)` permanently forces `exceeds(NaN, maxUsd) == false` (and if passed as `ZfaCostLedger(limits: ...)`, disables exhaustion forever); `CostBudget(maxUsd: double.nan)` silently behaves as unlimited (`NaN > 0` is `false`).
- **Masking test**: `test/unit/cost_budget_test.dart` only supplies finite non-negative ceilings and spend deltas.
- **Single-PR fix**: Reject negative/non-finite spend in `CostBudget.add` (or fail-closed in `exceeds`: `max > 0 && (!spent.isFinite || spent >= max)` and validate `maxUsd.isFinite`); add NaN/Infinity/negative tests.

### 11. [LOW — bundleable hygiene/contract nits]
- **`ZfaContext.metadata` not defensively copied** (`zfa_context.dart:59,109`): `@immutable` context retains caller's mutable `Map`, allowing mutation after construction; snapshot with `Map<String, Object>.unmodifiable` in `ZfaContext.root`/`child`.
- **`appFailureFromWireChecked` ignores caller `depth`/`maxDepth` in `_partialOutputViolation`** (`app_failure_extensions.dart:49-71`): passes custom `maxDepth` to `AppFailure.fromWire` but hardcodes `_maxJsonDepth = 64` in `zfaJsonValueViolation`.
- **`ZfaContext.throwIfCancelled` drops `StackTrace.current`** (`zfa_context.dart:288-293`): `ZfaContextAbortedException` carries `final StackTrace? stackTrace` documented as `"captured at the checkpoint that raised this abort"`, yet `throwIfCancelled` passes `null`.
- **Stale docs**: `zfa_durable_task.dart:19-22` & `zfa_phase.dart:16-19` say `"Like [ZfaRoute] this is hand-written rather than a @ZorphyValue"` (false — `ZfaRoute` is `@ZorphyValue`); `failure_classifier.dart:144-146` says `[AppFailure.from]` takes a list of `FailureClassifier` (false — it takes one `ZfaFailureClassifier<AppFailure>?`).

---

## 3. Fold-ins to Existing Open Issues

- **Fold-in to `#624` (`CancellationToken`)**: When `_isCancelled` is already `true`, `addCancelListener` (`cancellation_token.dart:90-93`) invokes `listener()` without the `try/on Object -> Zone.current.handleUncaughtError` isolation used in `_cancelSelf:131-133`; also consider whether duplicate-listener detach idempotency (Finding #5) should land alongside `#624` to avoid merge conflict on `cancellation_token.dart`.
- **Fold-in to `#625` (`ZfaCostLedger`)**: Passing a pre-spent `CostBudget.add(usd: double.nan)` or `CostBudget(maxUsd: double.nan)` into `ZfaCostLedger(limits: ...)` still disables `isExhausted` unless `ZfaCostLedger` constructor or `CostBudget.exceeds` (Finding #10) also fails closed on non-finite `limits`.
- **Fold-in to `#645` (`ZfaTaskRetryPolicy`)**: `delayFor` (`zfa_task_retry_policy.dart:84-96`) has no `Duration.zero` floor for negative durations returned by custom `backoff` or negative `retryAfter`, and `ZfaTaskRetryPolicy.linear(retryBackoff: Duration(seconds: -1))` is not validated.
- **Fold-in to `#650` (`ZfaPool`)**: `ZfaPool.withResource` (`zfa_pool.dart:91-93`) catches `ZfaContextAbortedException` under `on Object` and turns it into `UnexpectedFailure` (Finding #4) — if `#650` edits `withResource`, either unwrap `ZfaContextAbortedException` there or sequence Finding #4 right after `#650`.

---

## 4. Refutation Ledger

- `H1`: `_divideWithRounding` `ceiling` off by +1 on exact division → **VERIFIED** (`zfa_money_extensions.dart:334,343`; masked at `zfa_money_test.dart:519-550`).
- `H2`: `ZfaContext.hashCode` unstable/broken on non-empty `metadata` via `MapEntry` → **VERIFIED** (`zfa_context.dart:360`; masked at `zfa_context_test.dart:145-163`).
- `H3`: `Ok.==`/`Err.==` asymmetric across covariant generics → **VERIFIED** (`result.dart:93-95,145-147` vs `zorphy_annotation@3.11.7/lib/src/boundary.dart:102-106`; masked at `result_test.dart:67-86`).
- `H4`: `ZfaPool.withResource` turns `ZfaContextAbortedException` into `UnexpectedFailure` → **VERIFIED** (`zfa_pool.dart:91-93` + `app_failure.dart:236-248` + `zfa_context.dart:291`; masked at `zfa_pool_test.dart:226-232`).
- `H5`: `CancellationToken.addCancelListener` detach steals duplicate registration → **VERIFIED** (`cancellation_token.dart:89-96`; masked at `cancellation_token_test.dart:100-110`).
- `H6`: `zfaJsonValueViolation` emits `//0`, `//key` when `path` omitted → **VERIFIED** (`json_safety.dart:49-52,93,118`; masked at `json_safety_test.dart:29-39`).
- `H7`: `ZfaVirtualClock.advance` sets `_now` before firing earlier timers & strands remaining timers on throw → **VERIFIED** (`zfa_virtual_clock.dart:102-127`; masked at `zfa_virtual_clock_test.dart:84-93`).
- `H8`: `zfaPrincipalKeyOf` allows `null` components on composite descriptors → **VERIFIED** (`zfa_descriptor_key.dart:45-54` vs `zorphy_entity_descriptor.dart:131-140`; masked at `zfa_descriptor_key_test.dart:99-125`).
- `H9`: `_ClockSequenceIds.nextId()` exceeds `2^53 - 1` on web → **VERIFIED** (`zfa_context.dart:381-383`; VM-only tests at `zfa_context_test.dart:771-781`).
- `H10`: `CostBudget` accepts negative/`NaN`/`Infinity` bypassing `#625` → **VERIFIED** (`cost_budget.dart:18-55,91`; masked at `cost_budget_test.dart`).
- `H11`: `ZfaMoneyArithmetic.allocate` can award `+1` remainder to zero-ratio entry → **DISPROVED** (zero ratio yields remainder `0`; pigeonhole guarantees strictly more than `remainder` positive-ratio entries have positive remainders, `zfa_money_extensions.dart:187-205`).
- `H12`: `tryDecodePluginContract` silently coerces mismatched `protocol` → **DISPROVED** (explicitly documented ABI-pinning behavior pinned by `zfa_plugin_contract_test.dart:77-87`).
- `H13`: Generated `AppFailure.interrupted` drops `zfaCheckJsonValue` guard → **DISPROVED** (present verbatim at `app_failure.zorphy.dart:184-200`).
- `H14`: `ZfaRoute.toWire()` fails JSON encoding on non-empty `middleware` → **DISPROVED** (documented & pinned limitation in `zfa_route_test.dart:54-79`).
- `H15`: `FailureClassifier` typedef unwired from `AppFailure.from` → **DISPROVED** as wiring bug (bridged by `ZfaBootstrapBuilder.buildFailureClassifier()` in `zfa_module.dart:136-139`; doc nit only).
- `H16`: `zfaAwaitDrain` late-error / negative-timeout edge behavior → **UNVERIFIABLE** (no live `dart test` execution in sandbox).

---

## 5. Not Verified
- Live execution of `dart analyze --fatal-infos`, `dart run tool/check_invariants.dart`, `dart test -j 2`, and `gh run list` (blocked by sandbox permission denials on `~/.dart-tool`, `~/.dartServer`, `/usr/local/share/flutter/bin/cache/`, and `~/.config/gh/config.yml`).
- Full body inspection of the largest generated parts (`app_failure.zorphy.dart` lines 5151–10677 and `zfa_layer_spec.zorphy.dart` lines 1–5285) beyond union factories, `fromWire`/`toWire`, and `NetworkFailure`/`CompositeAbortFailure`/`InterruptedFailure`.
- Downstream consumer repos (`zuraffa`, `zuraffa_codegen`, `zuraffa_flutter`) for `src/` imports.
