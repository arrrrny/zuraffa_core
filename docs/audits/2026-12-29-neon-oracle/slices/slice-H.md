# Slice H Audit Report — Testing/Conformance, Example & Release/Contract Gates @ `6c702ba`

**Scope:** `lib/src/testing/**` (26 `.dart` files, 4,870 LOC), `example/**` (9 tracked files, 6,395 LOC + untracked `pubspec.lock`), `test/release/**` (26 `.dart` files incl. 2 fixture files, 9,317 LOC), sampled `test/contracts/**` (8 of 26 files, 17,969 LOC total).
**Pins:** `zuraffa_core@8.0.0-dev.70`, Dart `3.14.0`, `zorphy_annotation@3.11.7`, `zorphy@3.11.7`, `analyzer@14.8.0`, `zuraffa_mutation_test@2.0.9`, `zuraffa_mutation_gate@0.20.1`, `zuraffa_ci@1.5.12`.
**Excluded open issues/PR:** `#451, #574, #575, #607, #612, #620, #621, #624–#656`, open PR `#623`.

---

## 1. SWOT Summary

### Strengths
- **Runner-agnostic conformance architecture:** `ZfaConformanceHarness` (`lib/src/testing/conformance/harness.dart:49-108`) decouples all 7 conformance suites from `package:test`, keeping the runtime dependency floor clean.
- **Mutation-aware conformance precision:** `idempotency/{lease_acquisition,lease_ownership,committed_records}.dart`, `outbox_suite.dart`, and `task_suite_{attempts,leases}.dart` pin absolute timestamps/boundaries independently of fixtures to kill sign-flip mutants.
- **Real-script behavioral meta-gates:** `test/release/ci_failure_triage_test.dart`, `install_pub_global_test.dart`, `mutation_gate_test.dart`, and `mutation_scope_delta_test.dart` execute the actual bash scripts in throwaway git repos with strict flag-rejecting stubs.
- **AST-based barrel & bool-policy resolution:** `public_surface_test.dart` (`_resolveExportedPublicSymbols`) and `no_bool_policy_parameter_test.dart` use `package:analyzer` ASTs rather than naive text matches on their core checks.
- **Wire-capability drift gate:** `wire_capability_matrix_test.dart` derives recognized kinds from zorphy's own `wire_kind.dart` (`recognizedWireKindKeys`) and exercises real `ZfaCodec` / `ZorphyPatchWire` / `zfaPrincipalKey*` runtimes.

### Design Weaknesses
- **Copy-pasted / hardcoded test mirrors instead of reading real artifacts:** `mutation_gate_test.dart` tests a copy-pasted fixed `printf` snippet instead of `.github/workflows/ci.yaml`; `catalog_annotation_resolution_test.dart` checks a 1-entry hardcoded map against itself.
- **Line-regex boundary gates with structural blind spots:** `durable_runtime_boundary_test.dart`, `no_domain_nouns_test.dart`, `dependency_boundary_test.dart`, `dart_io_boundary_test.dart`, `workflow_cron_test.dart`, and `principal_key_identity_test.dart` all have bypassable path/syntax heuristics or hardcoded file lists that drifted after file splits.
- **Conformance suites over-fit in-memory doubles and under-test cross-backend contracts:** `journal_suite.dart` enshrines the `#626` compaction bug; `background_scheduler_conformance_suite.dart` pins `InMemoryBackgroundScheduler`'s exact English strings; `task_suite_checkpoints.dart` misses the `phaseName` vs `phaseIndex` divergence between in-memory and generated durable backends.
- **Degraded/vacuous Zorphy contract suites accepted as 100% mutation-exclusion cover:** `mutation_scope_inventory_test.dart` only checks for `void main(`, accepting `expect(1, equals(1))` in `async_slice_zorphy_contract_test.dart` while `mutation-scope.xml` cites a non-existent supplement file.

---

## 2. Verified NEW Gaps

### 1. `.github/workflows/ci.yaml` zero-mutant HTML synthesis still has the 5-arg `printf` bug, masked by `mutation_gate_test.dart` copy-pasting a fixed snippet — **High**
- **Location:** `.github/workflows/ci.yaml:393-398`; mask: `test/release/mutation_gate_test.dart:312-360`
- **Mechanism:** `ci.yaml:393-398` passes 5 separate single-quoted arguments to `printf` (`printf '<tr><td width="60%%" class="FileLink">' '<a href="%s.html">%s</a></td>' ... "$f" "$f"`). Verified live in bash: `printf` treats only arg 1 (zero `%s`) as the format string, outputting `<tr><td width="60%" class="FileLink">` with no `<a>`, no `0 / 0`, and no newline — so any full-certification shard owning only zero-mutant files fails `mutation_gate.sh` with `does not include every scoped source file`. `mutation_gate_test.dart:332-343` masks it by executing a hardcoded single-string copy instead of extracting the block from `ci.yaml`.
- **Single-PR fix:** Collapse `ci.yaml:393-398` into one concatenated format string (or move to a shared script) and make `mutation_gate_test.dart` execute the actual script/block read from `.github/workflows/ci.yaml`.

### 2. `ZfaIncidentReplay.replay` silently drops `Err` from `ZfaReactionBus.run` and reports `reproduced: true` — **High**
- **Location:** `lib/src/testing/zfa_incident_replay.dart:168-177` (vs `lib/src/runtime/pipeline/zfa_reaction_bus.dart:239-250`)
- **Mechanism:** `bus.run(...)` returns `Err(PolicyDeniedFailure(code: 'reaction.bus.closed'))` on a closed bus (or `reaction.bufferCleared` / `reaction.bufferOverflow`), where `result.valueOrNull` is `null`. `replay()` reads only `result.valueOrNull?.failure`, ignores `result.errorOrNull`, and still increments `replayedIntents++`. For a bundle with `expectedFailures.isEmpty` and `bundle.failure == null`, replaying against a closed bus reports `reproduced: true` with 0 mismatches despite 0 intents executing.
- **Single-PR fix:** Inspect `result.errorOrNull` first (or pattern-match `Ok`/`Err` on `result`): on `Err(:final failure)`, record a mismatch (or add to `replayedFailures` / fail the hop) and do not count it as a cleanly replayed intent. Add a closed-bus regression test in `test/testing/zfa_incident_replay_test.dart`.

### 3. `durable_runtime_boundary_test.dart` only flags `lib/src/durable/`, missing `lib/durable.dart`, `lib/zuraffa_core.dart`, and the `di/` / `infrastructure/durable/` / `persistence/` tiers — **High**
- **Location:** `test/release/durable_runtime_boundary_test.dart:19-30`
- **Mechanism:** `runtimeToDurableViolations` only rejects `target.startsWith('lib/src/durable/')`. A `lib/src/runtime/**` file importing `package:zuraffa_core/durable.dart` (`lib/durable.dart` re-exports all of `lib/src/durable/`), `../../durable.dart`, `package:zuraffa_core/zuraffa_core.dart`, or `lib/src/{di,infrastructure/durable,persistence}/` resolves outside `lib/src/durable/` and passes silently.
- **Single-PR fix:** Flag any resolved target equal to `lib/durable.dart` or `lib/zuraffa_core.dart` or prefixed by `lib/src/durable/`, `lib/src/di/`, `lib/src/infrastructure/`, or `lib/src/persistence/`; add non-vacuity tests for each.

### 4. `public_surface_test.dart` does not pin `lib/zuraffa_core.dart` as an allowlist (violating `AGENTS.md` rule 2), and its `#2618` `Field`-leak check is bypassable — **Medium**
- **Location:** `test/release/public_surface_test.dart:1185-1284, 1327-1369` (vs `lib/zuraffa_core.dart:5-34`)
- **Mechanism:** Unlike `runtime.dart`/`durable.dart`/`testing.dart`, the umbrella test uses `containsAll(...)` (lines `1190-1248`) instead of exact-set equality (doesn't even mention `ZfaContainer`/`ZuraffaBootstrap`), so adding arbitrary exports directly to `lib/zuraffa_core.dart` passes; lines `1264-1282` pass if *any* `zorphy_annotation/zorphy_annotation.dart` export hides `Field` (`hidesField = true` on one export masks a second unhidden export or any `package:zorphy_annotation/src/...` export). Also duplicate test `'ZFC-007 middleware surface is exported'` at lines `1327-1337` and `1359-1369`.
- **Single-PR fix:** Pin `lib/zuraffa_core.dart` to exact set equality (`runtime ∪ durable ∪ explicit DI/persistence allowlist`), require `zorroExports.every(...)` over all `package:zorphy_annotation/` exports to hide `Field` (or only `show` non-`Field`), and delete the duplicate test.

### 5. `ZfaBackgroundSchedulerConformanceSuite` couples all adapters to `InMemoryBackgroundScheduler`'s exact English strings and omits cancel-isolation — **Medium**
- **Location:** `lib/src/testing/background_scheduler_conformance_suite.dart:169-171, 187-190, 205-248` (vs `lib/src/durable/background/zfa_background_scheduler_port.dart:24-31`)
- **Mechanism:** Lines `169-171` and `187-190` require `idFailure.message == 'a ZfaBackgroundSchedule needs a non-empty id'` and `periodicNameFailure.message == 'a ZfaBackgroundSchedule needs a non-empty taskName'` — undocumented prose from `InMemoryBackgroundScheduler` (`lib/src/durable/background/in_memory_background_scheduler.dart:143,150`), rejecting compliant OS adapters. Additionally, `'cancels one task and its bookkeeping'` (lines `205-248`) only registers one task (`'cancel-me'`), so an adapter whose `cancel(id)` wipes every task (like `cancelAll()`) passes every check.
- **Single-PR fix:** Assert `PolicyDeniedFailure` with non-empty message (or define canonical failure codes on `ZfaBackgroundSchedulerPort`) instead of hardcoded English sentences; seed a second `'keep-me'` task with checkpoint/attempts/park in the `cancel` test and assert it survives untouched.

### 6. `ZfaPlatformConformanceSuite` passes vacuously on empty `platformErrors`, tests teardown from 0 live resources, and masks `start()` failures in `finally` — **Medium**
- **Location:** `lib/src/testing/platform_conformance_suite.dart:133-169` (mask amplified in `example/bin/zuraffa_core_example.dart:806-845`)
- **Mechanism:** (a) Lines `135-141` iterate `subject.platformErrors.entries` without asserting `isNotEmpty`, so `const {}` passes vacuously; (b) lines `147-168` place `harness.expectEqual(...)` inside `finally`, which replaces an assertion failure from `started.isOk` if teardown assertions also fail; (c) the suite never invokes `subject.invoke(subject.liveContext())`, so implementations like `_FakePlatformConformanceSubject` enter `stop()` with `liveResourceCount == 0`, making `expectEqual(liveResourceCount, 0)` vacuous.
- **Single-PR fix:** Assert `subject.platformErrors.isNotEmpty`; move `expectEqual` assertions out of `finally` (keeping only idempotent `stop()` cleanup in `finally` or guarding with a `startedOk` flag); document or exercise a live invocation before teardown.

### 7. Task & store-adapter conformance suites miss checkpoint-keying divergence (`phaseName` vs `phaseIndex`) and reopen/disposal invariants — **Medium**
- **Location:** `lib/src/testing/conformance/task_suite_checkpoints.dart:15-103`, `task_suite_records.dart:140-189`, `store_adapter_suite.dart:36-78`, `store_adapter_suite_batch.dart:16-80` (vs `lib/src/durable/task/zfa_task_storage.dart:316` & `lib/src/infrastructure/durable/{sqlite,jsonl}_durable_storage/task_records.dart:377,250`)
- **Mechanism:** `task_suite_checkpoints.dart:15` claims checkpoints are keyed by `(taskId, phaseName)` (as `InMemoryTaskStorage` does), whereas generated `SqliteDurableStorage` and `JsonlDurableStorage` key by `(taskId, phaseIndex)` (`_checkpointKey(taskId, phaseIndex)`). The suite masks this split-brain contract because every test writes distinct `phaseIndex` values per `phaseName`. Additionally: `task_suite_records.dart:140-189` reopen test passes `leaseExpiresAtMillis: 0` and omits `nextAttemptAtMillis` (`null`), never verifying either survives reopen; `store_adapter_suite.dart` has no `batch` commit-success test, no post-`dispose` mutation refusal test, and no persistence/reopen hook.
- **Single-PR fix:** Standardize the `ZfaTaskStorage.saveCheckpoint` key contract (`(taskId, phaseName)` vs `(taskId, phaseIndex)`) across interface doc, `InMemoryTaskStorage`, and `task_suite_checkpoints.dart` (adding a same-`phaseIndex` / distinct-`phaseName` or same-`phaseName` / distinct-`phaseIndex` probe); include non-zero `leaseExpiresAtMillis` and `nextAttemptAtMillis` in `task_suite_records.dart` reopen; add `batch` commit-success and post-`dispose` checks to `store_adapter_suite`.

### 8. `mutation_scope_inventory_test.dart` accepts vacuous `expect(1, equals(1))` contract suites while `mutation-scope.xml` cites a phantom supplement file — **Medium**
- **Location:** `test/release/mutation_scope_inventory_test.dart:238-246`; `test/contracts/src/runtime/state/async_slice_zorphy_contract_test.dart:1-10`; `mutation-scope.xml:18-22`; `test/contracts/src/runtime/annotation/zfa_route_zorphy_contract_test.dart:1-37`; `test/contracts/src/durable/observability/zfa_incident_bundle_zorphy_contract_test.dart:1-67`
- **Mechanism:** `hasNonEmptySuite` checks only `.contains('void main(')`, so `async_slice_zorphy_contract_test.dart` (zero library imports, body `expect(1, equals(1))`) satisfies the exclusion gate for `async_slice.zorphy.dart`. `mutation-scope.xml:21` claims `test/async/async_slice_contract_supplement_test.dart` compensates for this, but that file does not exist (real unit tests live under `test/unit/state/async_slice_*_test.dart`). Similarly `zfa_route_zorphy_contract_test.dart` and `zfa_incident_bundle_zorphy_contract_test.dart` never construct an instance or assert `==`/`hashCode`/`copyWith`/`toWire`.
- **Single-PR fix:** Require every contract suite (or an explicitly verified existing supplement path in `mutation_scope_inventory_test.dart`) to import its paired library and assert real behavior (reject placeholder `expect(1, equals(1))`); fix the phantom path in `mutation-scope.xml:21` to the real `test/unit/state/async_slice_*_test.dart` files and verify `ZfaRoute`/`ZfaIncidentBundle` contract coverage.

### 9. Release gate regex/scope bypasses across 5 boundary tests — **Medium** (bundle or split by gate)
- **`test/release/no_domain_nouns_test.dart:39-43`:** `_declaredTypeName` misses `mixin class Product {}` (captures `class`) and `extension type ProductId(int x) {}` (captures `type`). Fix: parse with `package:analyzer` (already a dev dep) or include `mixin\s+class` and `extension\s+type`.
- **`test/release/dependency_boundary_test.dart:27-39, 179-196, 224-229`:** `allowedRuntimePackages` allows generator package `zorphy` in runtime `dependencies:` (dragging analyzer/build_runner into runtime); `_declaredDependencies` skips 4-space indented deps and `dependencies: # comment`; `_packageNamesIn` (and `dart_io_boundary_test.dart:43`) misses conditional/multi-line `import`/`export`. Fix: separate `zorphy` into dev-only check, use `package:yaml` + `package:analyzer` (both already dev deps).
- **`test/release/workflow_cron_test.dart:38-45`:** `if (expression.isEmpty) continue;` silently allows `cron: ""`, and no `expect(cronCount, greaterThan(0))` prevents vacuous pass. Fix: flag empty cron expressions and assert `cronCount > 0`.
- **`test/release/principal_key_identity_test.dart:23-31`:** `_identitySources` hardcodes 7 files and missed split/new identity files (`lib/src/durable/sync/zfa_sync_outbox/zfa_sync_outbox_class.dart`, `lib/src/durable/wal/jsonl_journal_storage.dart`, `lib/src/persistence/persistent_rows.dart`). Fix: include split parts / scan durable+persistence identity paths.
- **`test/release/catalog_annotation_resolution_test.dart:30-39`:** Tautological 1-entry map (`{'route': ...}` vs `{'ZfaRoute': ZfaRoute}` in the same function; omits `ZfaDurableTask`, `ZfaPhase`, reads no catalog artifact). Fix: verify all exported `@Zfa*` annotations dynamically from `lib/runtime.dart` or drop the tautological check.

### 10. `example/` pin/doc drift and vacuous backpressure/index probes — **Low**
- **Location:** `example/pubspec.yaml:11-15`; `example/README.md:67,71`; `README.md:216-218`; `example/bin/zuraffa_core_example.dart:1849-1865, 2624-2627, 5133-5134`
- **Mechanism:** `example/pubspec.yaml` pins `zorphy_annotation: ^3.11.6`, `zorphy: ^3.11.6`, `build_runner: ^2.16.1` (drifted from root `^3.11.7` / `^2.17.2`, locking `zorphy@3.11.6` vs `zorphy_annotation@3.11.8`); `example/README.md:67` cites `dev.68`; `README.md:216-218` falsely says `example/lib/` uses hand-written stand-ins (they are real generated Zorphy v3 parts). In `zuraffa_core_example.dart`: `dropOldest` (`collected.length <= 5` on a 5-item stream cancelled immediately) and `dropLatest` (`latestCollected.length <= 1` paused and cancelled before emission) assert vacuously on 0 elements; line `2624` falsely claims `LoadPriceIntent` lacks `==` (`example/lib/load_price_intent.zorphy.dart:152` implements `==`); lines `5133-5134` patch `price` while filtering on `id` (contradicting `store_adapter_suite.dart:28-30`).
- **Single-PR fix:** Align `example/pubspec.yaml` + README pins/prose with root `pubspec.yaml`, replace vacuous backpressure checks with deterministic buffered-overflow assertions, align `buildFilter` with `buildPatch`, and fix the stale `LoadPriceIntent` comment.

---

## 3. Fold-ins to Existing Open Issues

- **FOLD-IN to `#626` (CRITICAL MASK + 3 SIBLINGS):** `lib/src/testing/conformance/journal_suite.dart:91-98` **asserts the exact `#626` bug** (`r2` is still `ZfaWalStatus.pending`, yet `compactThrough(2)` is asserted to return only `[r3]`) — fixing `#626` alone will break `runJournalStorageConformanceSuite`! Moreover, the exact same unconditional `sequence <= sequenceNumber` deletion exists in `InMemoryJournalStorage.compactThrough` (`lib/src/durable/wal/zfa_wal_journal.dart:138`), `JsonlDurableStorage.compactThrough` (`lib/src/infrastructure/durable/jsonl_durable_storage/wal_and_idempotency.dart:107`), and `SqliteDurableStorage.compactThrough` (`lib/src/infrastructure/durable/sqlite_durable_storage/wal_and_idempotency.dart:107`).
- **FOLD-IN to `#651` (SIBLING):** `lib/src/testing/zfa_incident_replay.dart:245` (`_redactedWire`) is the consumer twin of `ZfaFlightRecorder._redactedFailure` and ALSO keys `redaction.redactedFieldsFor(name)` on `failure.runtimeType.toString()`. It must be switched to the same stable descriptor `typeName` alongside `#651` or obfuscated replay comparisons will mismatch.
- **FOLD-IN to `#648` (INCOMPLETE SCOPE):** `#648` lists only 3 `dart:io`-allowed dirs, missing the 4th dir `'lib/src/persistence/'` at `test/release/dart_io_boundary_test.dart:33-38`; also `AGENTS.md` (effect-domain layout) still states `no dart:io outside runtime/link/` and `README.md:382` table still omits `sqlite3`.
- **FOLD-IN to `#624` (PROSE MASK):** `example/bin/zuraffa_core_example.dart:1395-1396` documents the pre-fix bug (`childOf does not register`) and should be updated when `#624` lands.
- **FOLD-IN to `#620` (PIN EVIDENCE):** `test/release/fast_pr_ci_test.dart:322` and `.github/workflows/ci.yaml:103` still pin `zuraffa_codegen 8.0.0-dev.69` (within `#620`'s declared scope).

---

## 4. Refutation Ledger

- `H1`: `ci.yaml` zero-mutant HTML synthesis still has split-arg `printf` masked by `mutation_gate_test.dart` → **VERIFIED** (`.github/workflows/ci.yaml:393-398` tested in bash; `test/release/mutation_gate_test.dart:332-343`).
- `H2`: `ZfaIncidentReplay.replay` silently ignores `Err` from `bus.run` → **VERIFIED** (`zfa_incident_replay.dart:168-177`; `zfa_reaction_bus.dart:239-250`).
- `H3`: `ZfaIncidentReplay._redactedWire` uses `runtimeType.toString()` like `#651` → **VERIFIED (FOLD-IN `#651`)** (`zfa_incident_replay.dart:245`).
- `H4`: `journal_suite.dart` asserts the `#626` bug (`compactThrough` dropping pending records) → **VERIFIED (FOLD-IN `#626`)** (`journal_suite.dart:91-98`; plus siblings in `InMemoryJournalStorage`, `JsonlDurableStorage`, `SqliteDurableStorage`).
- `H5`: `durable_runtime_boundary_test.dart` misses `lib/durable.dart` / `zuraffa_core.dart` / `di/` / `infrastructure/` / `persistence/` → **VERIFIED** (`durable_runtime_boundary_test.dart:25`).
- `H6`: `public_surface_test.dart` fails to allowlist `lib/zuraffa_core.dart` and has weak `#2618` `Field` check → **VERIFIED** (`public_surface_test.dart:1185-1284, 1327-1369`).
- `H7`: `ZfaBackgroundSchedulerConformanceSuite` hardcodes `InMemoryBackgroundScheduler` prose & omits cancel-isolation → **VERIFIED** (`background_scheduler_conformance_suite.dart:169-171, 187-190, 205-248`).
- `H8`: `ZfaPlatformConformanceSuite` vacuous on empty `platformErrors`, `finally` masks `start()` failure, `liveResourceCount` starts at 0 → **VERIFIED** (`platform_conformance_suite.dart:133-169`).
- `H9`: `task_suite_checkpoints.dart` claims `(taskId, phaseName)` keying while generated durable backends key by `(taskId, phaseIndex)` → **VERIFIED** (`task_suite_checkpoints.dart:15`; `zfa_task_storage.dart:316`; `{sqlite,jsonl}_durable_storage/task_records.dart:377,250`).
- `H10`: `mutation_scope_inventory_test.dart` accepts vacuous `async_slice_zorphy_contract_test.dart` + `mutation-scope.xml` cites phantom supplement → **VERIFIED** (`mutation_scope_inventory_test.dart:239-243`; `async_slice_zorphy_contract_test.dart:1-10`; `mutation-scope.xml:21`; verified file absent via `find`).
- `H11`: `no_domain_nouns_test`, `dependency_boundary_test`, `workflow_cron_test`, `principal_key_identity_test`, `catalog_annotation_resolution_test` have regex/scope bypasses → **VERIFIED** (anchors in Gap #9).
- `H12`: `dart_io_boundary_test.dart` allows 4 dirs (including `lib/src/persistence/`) not 3 as `#648` states → **VERIFIED (FOLD-IN `#648`)** (`dart_io_boundary_test.dart:33-38`).
- `H13`: `example/` has pin/doc drift + vacuous backpressure assertions → **VERIFIED** (anchors in Gap #10).
- `H14`: `no_bool_policy_parameter_test.dart` `boolFields` misses abstract getter `$ZfaDiBootstrapDescriptor` → **DISPROVED** (`zfa_layer_spec.dart:343-351` declares concrete `final` fields on `class $ZfaDiBootstrapDescriptor`, matching `FieldDeclaration`).
- `H15`: `InMemoryFeatureFlagSource.fail` / `InMemoryAppVersionPolicySource.fail` sticky failure vs doc "next fetch" → **DISPROVED as bug / minor doc nit** (intentional persistent fault until `serve()` clears it; `config_providers.dart:41-52, 107-118`).
- `H16`: `example/lib/*.zorphy.dart` are hand-written stand-ins → **DISPROVED** (both carry real Zorphy v3 generated code; `README.md:216-218` is the stale claim).

---

## 5. Not Verified
- Live execution of `dart analyze`, `dart test`, `bash scripts/check_example.sh`, `zfa proof check`, and hosted `gh run list` (stopped early on low credit budget; `git status` verified clean — zero files modified).
- `test/testing/*_test.dart` unit test bodies, `zorphy@3.11.7` `wire_kind.dart`, `zuraffa_mutation_test@2.0.9` builtin rules vs `mutation_scope_inventory_test.dart:80-115` (`mutation_test 1.8.1` rule table), and remaining 18 of 26 `test/contracts/**` files (stopped on budget notice).
