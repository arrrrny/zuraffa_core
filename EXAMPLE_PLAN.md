---
schema_version: 1
repo: arrrrny/zuraffa_core
layout: single-dart
primary_package: zuraffa_core@8.0.0-dev.68
generated_from_commit: 16a2844
existing_example_status: comprehensive-audit
packages:
  - name: zuraffa_core
    path: .
    kind: dart
    example_dir: example
    entrypoint: example/bin/zuraffa_core_example.dart
total_requirements: 20
---

# Example Plan — zuraffa_core

## 1. Package Mission, Ecosystem Role & Repo Rules

- **Mission**: `zuraffa_core` is the only hand-written runtime kernel of the Zuraffa v8 framework. It defines the sealed failure/result union, use-case base classes, owner-keyed reactive graph, normalized descriptor-driven store, typed middleware pipeline, durability primitives (WAL, sync outbox, idempotency, task runner, background scheduler, flight recorder), DI container/bootstrap, and deterministic proof harness.
- **Ecosystem role**: Layer 1 runtime kernel (`arrrrny/zuraffa#2259`). Runtime dependencies are strictly limited to `zorphy_annotation: ^3.11.6`, `meta: ^1.19.0`, and `logging: ^1.3.0`. Layer 2 (`zuraffa_codegen`) reads these descriptors to generate Layer 3 (`zuraffa`, `zuraffa_flutter`, and all `zuraffa_*` plugins).
- **Package & barrel inventory**:
  - Package: `zuraffa_core@8.0.0-dev.68` (path `.`, SDK `^3.14.0`, zero CLI executables)
  - Public barrels (4):
    - `lib/zuraffa_core.dart` (526 total symbols: 345 primary, 181 Zorphy companions across 59 parents; re-exports `durable.dart`, `runtime.dart`, `src/di/`, and `package:zorphy_annotation/zorphy_annotation.dart`)
    - `lib/durable.dart` (160 total symbols: 123 primary, 37 Zorphy companions across 13 parents)
    - `lib/runtime.dart` (363 total symbols: 219 primary, 144 Zorphy companions across 46 parents; re-exports 1 symbol from `package:zorphy_annotation/zorphy_annotation.dart`)
    - `lib/testing.dart` (86 total symbols: 50 primary, 36 Zorphy companions across 9 parents)
- **Mandatory repo rules** (from `AGENTS.md`):
  - **Dependency floor**: only `zorphy_annotation`, `meta`, and `logging` at runtime (`test/release/dependency_boundary_test.dart`).
  - **Public surface allowlist**: `lib/zuraffa_core.dart` is pinned by `test/release/public_surface_test.dart`.
  - **Sealed by default & typed failures only**: zero `catch (e)` without an `on` clause; normalize boundaries to `AppFailure`.
  - **Zero `StringBuffer`**, zero `*Impl` suffixes, zero numeric tier/version names.
  - **Effect-domain boundary**: `runtime/` must not import `durable/`; no `dart:io` outside `runtime/link/`; no domain nouns in public Layer 1 types.
  - **Zorphy CLI generation**: never hand-write `$<Name>` archetypes or edit `*.zorphy.dart` parts; scaffold with `zorphy create` and regenerate via `zorphy build` / `dart run build_runner build`.
  - **CI gates**: 100% coverage (`scripts/check_coverage.sh`), 100% mutation score (`mutation-scope.xml` — 152 hand-written sources; 26 `*.zorphy.dart` parts paired with `test/contracts/`), `tool/check_invariants.dart`, and proof-clean `zfa proof check`.
  - **Spelling rule**: GitHub owner is `arrrrny` (exactly four `r`s).

## 2. Current Example Audit & Pub.dev Compliance Gap

| Check | Current State | Required Target | Gap? |
| ----- | ------------- | --------------- | ---- |
| Example directory location | `example/` at repo root (pub.dev-discoverable) | Pub.dev-discoverable `example/` | No |
| `example/pubspec.yaml` | Present; `publish_to: none`; `zuraffa_core: {path: ../}`; `zorphy_annotation: ^3.11.6` | `publish_to: none` + local `path: ../` | No |
| `example/README.md` | Present (67 lines); last line says `zorphy_annotation: ^3.0.3` (stale vs `pubspec.yaml` `^3.11.6`) | Updated table covering all 20 REQs + accurate version pin | Yes |
| Entrypoint (`example/bin/zuraffa_core_example.dart`) | Present; 2,793 lines (+ 11 lines `lib/product.dart`, 14 lines `lib/load_price_intent.dart` = 2,818 total); prints `all example checks passed` | Expand to cover all 190 uncovered primary symbols; emit `[PASS] REQ-XX: <title>` and end with `ALL CHECKS PASSED` | Yes |
| Headless verification test | Not applicable (pure Dart console package) | Runnable `dart run` exiting non-zero on failure | No |
| Primary API coverage | `186 / 345` primary in `zuraffa_core.dart` (`74 / 123` `durable.dart`, `113 / 219` `runtime.dart`, `0 / 4` `di`); `19 / 50` in `testing.dart` | `345 / 345` primary in `zuraffa_core.dart` and `50 / 50` primary in `testing.dart` | Yes |

### Audit of Existing Example vs Missing Surface

- **Already covered (2,793 lines in `example/bin/zuraffa_core_example.dart`)**: 31 `== ... ==` sections exercising core `Result`/`AppFailure`, `ZfaContext`/`CancellationToken`/`CostBudget`, `ZfaSignal`/`ZfaComputed`/`ZfaEffect`/`zfaBatch`, `ZfaStore`/`ZfaQuery`/`ZfaDocument`/`ZfaTypeRegistry`, `InMemoryZfaStore`/`FaultInjectingStoreAdapter`, all 4 use-case bases + backpressure, `ZfaPipeline`/`Retry`/`Telemetry`/`Policy`/`Dedupe`, `ZfaStoreCacheMiddleware`/`CachePolicy`, `ZfaDefaultController`, `ZfaFeatureState`/`AsyncSlice`/`PatchDraft`, `ZfaSyncOutbox`/`ZfaSyncWorker`/`zfaMergeThreeWay`, `ZfaWalJournal`/`ZfaSupervisor`/`JsonlJournalStorage`, `ZfaReactionBus`/dead letters, `ZfaLink` (memory/isolate/socket), `ZfaProofHarness`/`ZfaBoundaryFuzzRunner`/`ZfaWorldDifferentialGate`/`ZfaSignalLeakDetector`, `ZfaPluginContract`, services, `ZfaLayerSpec`, `ZfaIdempotencyStore`, `ZfaModule`/`ZfaBootstrapBuilder`, `ZfaTaskRunner`/`ZfaDurableUseCase`, and `MockScenarioPolicy`. Real Zorphy v3 archetypes `lib/product.dart` (`$Product`) and `lib/load_price_intent.dart` (`$LoadPriceIntent`) are already generated via `build_runner`.
- **Missing (159 primary in `zuraffa_core.dart` + 31 primary in `testing.dart` = 190 uncovered primary symbols)**:
  - `di` group (4): `ZfaContainer`, `ZuraffaBootstrap`, `ZfaStartupReport`, `ProcessIdempotencyOwnerProvider`
  - `durable.dart` (49): background scheduler port/ledger/backoff/outcome/subject, `CachePolicy` wire codecs/`when`/morphing, `CachedAsset`/`ZfaMediaCacheService`, `zfaCanonicalJson`/`zfaCanonicalDigest`, `ZfaIdempotencyRecord`/`*StorageProfiles`, `ZfaSchemaMigration`/`ZfaSchemaMigrationPlan`, flight recorder (`ZfaFlightRecord*`, `ZfaFlightRecorder*`, `InMemoryFlightRecorderArchive`), incident bundles (`ZfaIncidentBundle*`, `zfaIncidentBundleFromTraceJson`), PII redaction (`ZfaPiiRedactionPolicy`, `zfaRedactedMarker`, `zfaDefaultSensitiveKeyFragments`), `ZfaProfileScope`/`ZfaProfileScoped`, principal-key canonical/wire/digest helpers, `ZfaStoreKeyRef`/`ZfaStoreCommit`, `ZfaTaskRecord`/`ZfaTaskCheckpoint`/`ZfaWalRecord`, `ZfaJournalStorageDurability`.
  - `runtime.dart` (106): app version gate, feature flags, connectivity, market context, principal, `ZfaController` base contract, `AppFailure` wire codecs/`when`/14 morphing extensions, `zfaTransportErrorTypeNames`, `ZfaDrainOutcome`/`zfaAwaitDrain`, `ZfaLinkBase`, `ZfaMoney`/`ZfaFxRate`/`ZfaMoneyRounding`/`ZfaMoneyArithmetic`/ISO 4217 helpers, `ZfaHandler`, `ZfaCircuitState`/`CircuitBreakerMiddleware`/`BulkheadMiddleware`/`RateLimitMiddleware`/`ZfaTokenMint`/`ZfaTokenRefresher`/`TokenRefreshMiddleware`, `ZfaPlatformCallGuard`/`ZfaPlatformFailureMapper`/`ZfaPlatformPort*`, `ZfaCollectionPressure`/`ZfaLeakReport*`, telemetry instrumentation/records, `ZfaComputePool`/`InlineComputePool`, `ZfaServiceKey`/`ZfaServiceRegistry`/`ZfaServiceScope`/`SecureCredentialService`/`TelemetrySinkService`, reactive graph internals (`ZfaOwned`, `ZfaDependency`, `ZfaNode`, `zfaUntracked`), `ZfaPoolStats`, persistence/singleton/recovery descriptors + wire codecs/`when`/morphing, `AsyncSlice` `when`/morphing.
  - `testing.dart` (31): `InMemoryBackgroundScheduler`, 9 report/row archetypes (`ZfaFuzzCase`, `ZfaFuzzOutcome`, `ZfaFuzzRejection`, `ZfaFuzzReport`, `ZfaMutantRow`, `ZfaProofReport`, `ZfaProofSuiteReport`, `ZfaDiffRow`, `ZfaDiffReport`), `ZfaBackgroundSchedulerConformanceSuite`, in-memory flag/version test fakes, `ZfaPlatformConformanceSubject`/`Suite`, `ZfaConformanceHarness` + callback typedefs, all 4 storage conformance suites (`runIdempotencyStorageConformanceSuite`, `runJournalStorageConformanceSuite`, `runOutboxStorageConformanceSuite`, `runTaskStorageConformanceSuite`), `NoopTelemetrySink`/`RecordingTelemetrySink`, `ZfaIncidentReplay*`.
- **Note on existing CI script**: `scripts/check_example.sh` currently checks for `all example checks passed`. When updating `example/bin/zuraffa_core_example.dart` to match the standardized harness contract, either retain compatibility or update `scripts/check_example.sh` in the same PR.

## 3. Execution & Verification Harness

```bash
cd example
# 1. Resolve local path dependency to working copy
dart pub get

# 2. Regenerate real Zorphy v3 example archetypes (Product, LoadPriceIntent)
dart run build_runner build --delete-conflicting-outputs

# 3. Format & static analysis
dart format --output=none --set-exit-if-changed .
dart analyze --fatal-infos

# 4. Run self-verifying example
dart run
```

- **Exit-code & output contract**: Prints `[PASS] REQ-XX: <title>` for each requirement, `[WORKAROUND arrrrny/zuraffa_core#N]` or `[BLOCKED arrrrny/zuraffa_core#N]` if an issue was filed, and ends with `ALL CHECKS PASSED` (exit 0). Any unexpected assertion failure exits non-zero.
- **Offline determinism strategy**: All demos run 100% offline using in-memory adapters (`InMemoryZfaStore`, `InMemoryIdempotencyStorage`, `InMemoryJournalStorage`, `InMemoryOutboxStorage`, `InMemoryTaskStorage`, `InMemoryFlightRecorderArchive`, `InMemoryBackgroundScheduler`, `InMemoryFeatureFlagSource`, `InMemoryFeatureFlagCache`, `InMemoryAppVersionPolicySource`, `InMemoryZfaLink`), loopback `SocketZfaLink` on `127.0.0.1:0`, temporary directories for `JsonlJournalStorage`, and `ZfaVirtualClock`. Zero external network calls or credentials.

## 4. Exhaustive Requirements Matrix

| ID | Package / Barrel | Feature Area | Public Surface | Core Assertions | Status |
| -- | ---------------- | ------------ | -------------- | --------------- | ------ |
| REQ-01 | `zuraffa_core` / `runtime.dart` | Result, AppFailure & Morphing | `Result`, `AppFailure`, `AppFailureWireCodecs`, `AppFailureWhenE`, 14 `*FailureMorphing`, classifiers | Exhaustive match, wire round-trip, `when`/morphing, checked decode, transport error names | PENDING |
| REQ-02 | `zuraffa_core` / `runtime.dart` | Context, Cancellation, Drain, Budget & Pool | `ZfaContext`, `CancellationToken`, `CostBudget`, `ZfaCostLedger`, `ZfaDrainOutcome`, `zfaAwaitDrain`, `ZfaPool`, `ZfaPoolStats` | Cancellation/deadline/budget abort, clean vs timeout drain, pool stats reflect active/queued | PENDING |
| REQ-03 | `zuraffa_core` / `runtime.dart` | Reactive Signals & Ownership Graph | `ZfaSignal`, `ZfaComputed`, `ZfaEffect`, `zfaBatch`, `ZfaOwned`, `ZfaDependency`, `ZfaNode`, `zfaUntracked`, `ZfaLeakReport*` | Batch single flush, untracked read skips sub, leak report pressure states | PENDING |
| REQ-04 | `zuraffa_core` / `runtime.dart` | Use Cases, Backpressure & Compute Pool | `ZfaUseCase`, `ZfaSyncUseCase`, `ZfaStreamUseCase`, `ZfaBackgroundUseCase`, `StreamBackpressurePolicy`, `ZfaComputePool`, `InlineComputePool` | Abort before execute, overflow policies, inline compute pool runs synchronously/cleanly | PENDING |
| REQ-05 | `zuraffa_core` / `runtime.dart` | Pipeline, Resilience & Token Refresh | `ZfaPipeline`, `ZfaHandler`, `RetryMiddleware`, `CircuitBreakerMiddleware`, `BulkheadMiddleware`, `RateLimitMiddleware`, `TokenRefreshMiddleware` | Outermost-first order, circuit open/halfOpen/closed, bulkhead/rate cap, single-flight refresh | PENDING |
| REQ-06 | `zuraffa_core` / `runtime.dart` | Controller, AsyncSlice Morphing & Routes | `ZfaController`, `ZfaDefaultController`, `AsyncSlice`, `AsyncSliceWhenE`, `*Morphing`, `ZfaPresenter`, `ZfaRoute*`, `ZfaDurableTask`, `ZfaPhase` | Controller status lifecycle, slice `when`/morphing transitions, guard redirect & annotations | PENDING |
| REQ-07 | `zuraffa_core` / `runtime.dart` | Money, FX Rates & ISO 4217 | `ZfaMoney`, `ZfaFxRate`, `ZfaMoneyRounding`, `ZfaMoneyArithmetic`, `zfaIso4217MinorUnits`, `zfaIso4217MinorUnitDigits` | Minor-unit exact arithmetic, currency mismatch rejected, FX rounding modes | PENDING |
| REQ-08 | `zuraffa_core` / `runtime.dart` | Version Gate, Flags, Connectivity & Principal | `AppVersion*`, `compareAppVersions`, `FeatureFlag*`, `ZfaConnectivity*`, `ZfaMarketContext`, `ZfaPrincipal*` | Semver gating, cached flag fallback, connectivity transition, market/principal wire round-trip | PENDING |
| REQ-09 | `zuraffa_core` / `runtime.dart` | Platform Call Guard & Port Registry | `ZfaPlatformCallGuard`, `ZfaPlatformFailureMapper`, `zfaPlatform*Code`, `ZfaPlatformPort`, `ZfaPlatformPortRegistry` | Missing plugin/channel/native errors map to typed `AppFailure`, port lookup/replace | PENDING |
| REQ-10 | `zuraffa_core` / `runtime.dart` | Telemetry Records & Service Registry | `TelemetryInstrumentation`, `TelemetryRecord`, `zfa*SpanRecord`, `ZfaServiceKey`, `ZfaServiceRegistry`, `ZfaServiceScope`, `SecureCredentialService`, `TelemetrySinkService` | Scoped DI lookup, missing service error, span/metric record emission | PENDING |
| REQ-11 | `zuraffa_core` / `runtime.dart` | Links, Plugin Contract & Policy Descriptors | `ZfaLink*`, `ZfaPluginContract`, `ZfaLayerSpec`, `ZfaPersistenceDescriptor*`, `ZfaSingletonPolicy*`, `ZfaRecoveryPolicy*`, `*WhenE`, `*Morphing` | Link close idempotence, plugin decode, persistence/singleton/recovery wire codecs & morphing | PENDING |
| REQ-12 | `zuraffa_core` / `zuraffa_core.dart` | DI Container & Bootstrap Lifecycle | `ZfaContainer`, `ZuraffaBootstrap`, `ZfaStartupReport`, `ProcessIdempotencyOwnerProvider` | Root/child scoping, resolve-before-bootstrap fails loudly, startup report & clean dispose | PENDING |
| REQ-13 | `zuraffa_core` / `durable.dart` | Store, Principal Keys, Canonical JSON & Migrations | `ZfaStore`, `ZfaQuery*`, `ZfaDocument`, `zfaCanonicalJson`, `zfaCanonicalDigest`, `zfa*PrincipalKey*`, `ZfaStoreKeyRef`, `ZfaStoreCommit`, `ZfaSchemaMigration*` | Filter/sort/watch, canonical digest stability, principal key wire/digest, migration plan step | PENDING |
| REQ-14 | `zuraffa_core` / `durable.dart` | Cache Policy Morphing & Media Cache | `CachePolicy`, `CachePolicyWireCodecs`, `CachePolicyWhenE`, 4 `*PolicyMorphing`, `CachedAsset`, `ZfaMediaCacheService`, `ZfaStoreCacheMiddleware` | All 4 policies, wire codec/`when`/morphing, media cache hit/evict, strict ingress | PENDING |
| REQ-15 | `zuraffa_core` / `durable.dart` | Idempotency, Profiles & Module Lifecycle | `ZfaIdempotency*`, `ZfaIdempotencyRecord`, `ZfaIdempotencyStorageProfiles`, `ZfaProfileScope`, `ZfaProfileScoped`, `ZfaModule`, `ZfaBootstrapBuilder` | Replay without re-run, record wire round-trip, profile isolation, idempotent stop | PENDING |
| REQ-16 | `zuraffa_core` / `durable.dart` | Durable Tasks, Sync Outbox & WAL | `ZfaTask*`, `ZfaTaskRecord`, `ZfaTaskCheckpoint`, `ZfaSyncOutbox`, `ZfaOutbox*Profiles`, `ZfaWalJournal`, `ZfaWalRecord`, `ZfaJournalStorageDurability`, `ZfaSupervisor` | Phase checkpointing, record/WAL wire codecs, outbox profiles, supervisor commit/pending | PENDING |
| REQ-17 | `zuraffa_core` / `durable.dart` | Background Scheduler & Reaction Bus | `ZfaBackground*`, `ZfaReactionBus`, `ZfaReaction*`, `InMemoryReactionDeadLetter`, `ZfaWalReactionDeadLetter` | Backoff curve, schedule wire round-trip, ledger checkpoint, reaction cycle/dead letter | PENDING |
| REQ-18 | `zuraffa_core` / `durable.dart` | Flight Recorder, Incident Bundles & PII Redaction | `ZfaFlightRecord*`, `ZfaFlightRecorder*`, `InMemoryFlightRecorderArchive`, `ZfaIncidentBundle*`, `zfaIncidentBundleFromTraceJson`, `ZfaPiiRedactionPolicy`, `zfaRedactedMarker` | Bounded ring archive, trace JSON round-trip, sensitive key fragments redacted | PENDING |
| REQ-19 | `zuraffa_core` / `testing.dart` | Proof Harness, Fuzz, Diff Gate & Reports | `ZfaVirtualClock`, `ZfaBoundaryFuzzRunner`, `ZfaProofHarness`, `ZfaProofSuite`, `ZfaWorldDifferentialGate`, `ZfaFuzz*`, `ZfaMutantRow`, `ZfaProof*Report`, `ZfaDiff*`, `InMemoryBackgroundScheduler` | Virtual time, fuzz rejections, mutant kill, diff parity, report archetypes | PENDING |
| REQ-20 | `zuraffa_core` / `testing.dart` | Conformance Suites, Fakes, Sinks & Replay | `ZfaBackgroundSchedulerConformanceSuite`, `ZfaPlatformConformanceSuite`, `ZfaConformanceHarness`, 4 `run*StorageConformanceSuite`, `InMemory*Source`/`Cache`, `Noop`/`RecordingTelemetrySink`, `ZfaIncidentReplay*` | All conformance suites pass via harness callbacks, telemetry sinks capture, incident replay | PENDING |

### REQ-01: Result, AppFailure, Classification, Wire Codecs & Morphing

- **Package & Barrel(s)**: `zuraffa_core` — `package:zuraffa_core/runtime.dart`, `package:zuraffa_core/zuraffa_core.dart`
- **Target Example File(s)**: `example/bin/zuraffa_core_example.dart`
- **Public Surface Covered**: `Result`, `Ok`, `Err`, `AppFailure`, `NetworkFailure`, `RateLimitFailure`, `TimeoutFailure`, `BoundaryViolationFailure`, `CancelledFailure`, `CompositeAbortFailure`, `ConflictFailure`, `NotFoundFailure`, `PolicyDeniedFailure`, `UnauthenticatedFailure`, `StorageFailure`, `UnexpectedFailure`, `SyncCursorRejectedFailure`, `InterruptedFailure`, `FieldViolation`, `AppFailureClassification`, `NetworkFailureReason`, `FailureClassifier`, `ZfaFailureClassifier`, `ZfaCallbackFailureClassifier`, `ZfaRuntimeTypeFailureClassifier`, `ZfaTransportFailureClassifier`, `ZfaChainedFailureClassifier`, `appFailureFromWireChecked`, `ZfaContextAbortedException`, `AppFailureWireCodecs`, `AppFailureWhenE`, `NetworkFailureMorphing`, `RateLimitFailureMorphing`, `TimeoutFailureMorphing`, `BoundaryViolationFailureMorphing`, `CancelledFailureMorphing`, `CompositeAbortFailureMorphing`, `ConflictFailureMorphing`, `NotFoundFailureMorphing`, `PolicyDeniedFailureMorphing`, `UnauthenticatedFailureMorphing`, `StorageFailureMorphing`, `UnexpectedFailureMorphing`, `SyncCursorRejectedFailureMorphing`, `InterruptedFailureMorphing`, `zfaTransportErrorTypeNames`
- **Scenario to Implement**: Exercise every `AppFailure` union variant, its fixed `isRetryable` flag, wire encode/decode via `AppFailureWireCodecs` and `appFailureFromWireChecked`, exhaustive dispatch via `AppFailureWhenE`, cross-variant morphing extensions, chained classifier precedence, `zfaTransportErrorTypeNames`, and `ZfaContextAbortedException`.
- **Assertions Required**:
  - Every `AppFailure` variant round-trips through `AppFailureWireCodecs` with identical `kind` and `isRetryable`.
  - `appFailureFromWireChecked` rejects malformed/non-JSON partial payloads as a typed failure.
  - At least one morphing call per `*FailureMorphing` extension produces the target variant preserving message/metadata.
  - `zfaTransportErrorTypeNames` is non-empty and matches `ZfaTransportFailureClassifier` classification.
- **Battle-Test Probes (Likely Real Gaps)**:
  - `CompositeAbortFailure` or `SyncCursorRejectedFailure` losing fields across `AppFailureWireCodecs` round-trip.
  - Raw exception escaping `ZfaChainedFailureClassifier` instead of normalizing via `AppFailure.from`.

### REQ-02: Context, Cancellation, Drain, Cost Budget, Ledger, Clock & Pool

- **Package & Barrel(s)**: `zuraffa_core` — `package:zuraffa_core/runtime.dart`, `package:zuraffa_core/zuraffa_core.dart`
- **Target Example File(s)**: `example/bin/zuraffa_core_example.dart`
- **Public Surface Covered**: `ZfaContext`, `CancellationToken`, `ZfaCancellation`, `CostBudget`, `ZfaCostLedger`, `ZfaClock`, `ZfaSystemClock`, `ZfaTaskRetryPolicy`, `ZfaPool`, `ZfaPoolStats`, `ZfaDrainOutcome`, `zfaAwaitDrain`
- **Scenario to Implement**: Create parent/child contexts with deadlines and `CostBudget` metered by `ZfaCostLedger`, verify `onCancel` fires once, exercise `ZfaTaskRetryPolicy` deterministic backoff/jitter, run bounded work through `ZfaPool` inspecting `ZfaPoolStats`, and verify `zfaAwaitDrain` returns both completed and timed-out `ZfaDrainOutcome` values.
- **Assertions Required**:
  - `ZfaCostLedger` spends monotonically and `ctx.isDone` flips once exhausted.
  - `ZfaPool` bounds concurrency, exposes accurate `ZfaPoolStats` equality/fields, and rejects submission after close as typed `Err`.
  - `zfaAwaitDrain` returns clean drain when work finishes before deadline and timeout outcome when stalled.
- **Battle-Test Probes (Likely Real Gaps)**:
  - `ZfaPoolStats` wire codec or `copyWith` dropping zero counts.
  - `onCancel` firing twice when child and parent cancel concurrently.

### REQ-03: Reactive Signals, Computed, Effect, Batch & Ownership Graph

- **Package & Barrel(s)**: `zuraffa_core` — `package:zuraffa_core/runtime.dart`, `package:zuraffa_core/zuraffa_core.dart`
- **Target Example File(s)**: `example/bin/zuraffa_core_example.dart`
- **Public Surface Covered**: `ZfaSignal`, `ZfaComputed`, `ZfaEffect`, `zfaBatch`, `ZfaOwned`, `ZfaDependency`, `ZfaNode`, `zfaUntracked`, `ZfaCollectionPressure`, `ZfaLeakReport`, `ZfaLeakReportDerived`, `ZfaSignalLeakDetector`
- **Scenario to Implement**: Build an owner-scoped graph with `ZfaSignal`, `ZfaComputed`, and `ZfaEffect`, test `zfaBatch` single-flush coalescing, read a signal inside `zfaUntracked` to prove it does not register a `ZfaDependency`, inspect `ZfaOwned`/`ZfaNode`, and construct/inspect `ZfaLeakReport`, `ZfaLeakReportDerived`, and `ZfaCollectionPressure`.
- **Assertions Required**:
  - Writing the same value does not re-run `ZfaEffect`.
  - Reading a signal inside `zfaUntracked` leaves downstream `ZfaComputed` unsubscribed.
  - `ZfaLeakReport` wire round-trip and `ZfaLeakReportDerived` getters match `ZfaCollectionPressure`.
- **Battle-Test Probes (Likely Real Gaps)**:
  - `zfaUntracked` leaking an active tracking frame when the callback throws.
  - Conditional reads inside `ZfaComputed` keeping stale subscriptions.

### REQ-04: Use Cases, Backpressure, Replay Intent & Compute Pool

- **Package & Barrel(s)**: `zuraffa_core` — `package:zuraffa_core/runtime.dart`, `package:zuraffa_core/zuraffa_core.dart`
- **Target Example File(s)**: `example/bin/zuraffa_core_example.dart`, `example/lib/load_price_intent.dart`
- **Public Surface Covered**: `ZfaUseCase`, `ZfaSyncUseCase`, `ZfaStreamUseCase`, `ZfaBackgroundUseCase`, `StreamBackpressurePolicy`, `ZfaReplayDeclaringIntent`, `ZfaComputePool`, `InlineComputePool`
- **Scenario to Implement**: Execute all four use-case bases with `LoadPriceIntent` (real generated `@ZorphyIntent(replaySafe: true)` implementing `ZfaReplayDeclaringIntent`), test cancelled context abort, test `StreamBackpressurePolicy` (`dropOldest`, `failOnOverflow`), and execute a pure computation through `ZfaComputePool` implemented by `InlineComputePool`.
- **Assertions Required**:
  - Cancelled context unwinds before `execute` on all 4 bases; `ZfaStreamUseCase` emits unwrapped `AppFailure` stream error.
  - `InlineComputePool` returns the expected result and honors cancellation/error conversion.
- **Battle-Test Probes (Likely Real Gaps)**:
  - `InlineComputePool` swallowing or rethrowing a raw exception instead of `AppFailure`.
  - `ZfaBackgroundUseCase` leaving a detached future on failure.

### REQ-05: Middleware Pipeline, Resilience Guards & Token Refresh

- **Package & Barrel(s)**: `zuraffa_core` — `package:zuraffa_core/runtime.dart`, `package:zuraffa_core/zuraffa_core.dart`
- **Target Example File(s)**: `example/bin/zuraffa_core_example.dart`
- **Public Surface Covered**: `ZfaPipeline`, `ZfaMiddleware`, `ZfaHandler`, `ZfaNext`, `RetryMiddleware`, `TelemetryMiddleware`, `PolicyMiddleware`, `DedupeMiddleware`, `intentDigest`, `ZfaCircuitState`, `CircuitBreakerMiddleware`, `BulkheadMiddleware`, `RateLimitMiddleware`, `ZfaTokenMint`, `ZfaTokenRefresher`, `TokenRefreshMiddleware`
- **Scenario to Implement**: Compose a typed `ZfaHandler` inside `ZfaPipeline` with retry, telemetry, policy, dedupe, `CircuitBreakerMiddleware` (tripping across `ZfaCircuitState` closed → open → halfOpen → closed), `BulkheadMiddleware` concurrency cap, `RateLimitMiddleware` burst limit, and `TokenRefreshMiddleware` using `ZfaTokenMint` + `ZfaTokenRefresher` on an `UnauthenticatedFailure`.
- **Assertions Required**:
  - Middleware executes outermost-first and policy denial short-circuits without calling inner layers.
  - Circuit breaker opens after threshold failures and recovers after cooldown using virtual clock.
  - Concurrent unauthenticated calls share a single `ZfaTokenRefresher` mint invocation and retry with the refreshed token.
- **Battle-Test Probes (Likely Real Gaps)**:
  - `TokenRefreshMiddleware` looping infinitely if the retried call still returns `UnauthenticatedFailure`.
  - `BulkheadMiddleware` failing to release a permit when the handler throws or times out.

### REQ-06: Controllers, Feature State, AsyncSlice Morphing & Presentation/Routes

- **Package & Barrel(s)**: `zuraffa_core` — `package:zuraffa_core/runtime.dart`, `package:zuraffa_core/zuraffa_core.dart`
- **Target Example File(s)**: `example/bin/zuraffa_core_example.dart`
- **Public Surface Covered**: `ZfaController`, `ZfaDefaultController`, `ZfaFeatureState`, `AsyncSlice`, `AsyncSliceIdle`, `AsyncSliceLoading`, `AsyncSliceReady`, `AsyncSliceFailed`, `AsyncSliceWhenE`, `AsyncSliceIdleMorphing`, `AsyncSliceLoadingMorphing`, `AsyncSliceReadyMorphing`, `AsyncSliceFailedMorphing`, `PatchDraft`, `ZfaCodec`, `asyncSliceFromWire`, `ZfaPresenter`, `ZfaRouteState`, `ZfaRouteGuard`, `ZfaRouteParams`, `ZfaRouteIngress`, `ZfaNavigationPort`, `ZfaRoute`, `ZfaDurableTask`, `ZfaPhase`
- **Scenario to Implement**: Drive a `ZfaController` (`ZfaDefaultController`) through idle/loading/ready/failed, exercise `AsyncSliceWhenE` and all 4 `*Morphing` extensions, round-trip `AsyncSlice` via `ZfaCodec`/`asyncSliceFromWire`, merge `PatchDraft`, project state through `ZfaPresenter`, guard/navigate with `ZfaRouteGuard`/`ZfaNavigationPort`, and inspect `const ZfaRoute`, `ZfaDurableTask`, and `ZfaPhase` metadata.
- **Assertions Required**:
  - All 4 `AsyncSlice` variants morph to sibling states and round-trip through wire codecs.
  - `ZfaNavigationPort` rejects navigation after disposal.
  - `ZfaController` status signal transitions synchronously on dispatch outcome.
- **Battle-Test Probes (Likely Real Gaps)**:
  - `AsyncSliceFailedMorphing` dropping the original `AppFailure` when morphing to `AsyncSliceLoading` with previous data.

### REQ-07: Money, FX Rates & ISO 4217 Arithmetic

- **Package & Barrel(s)**: `zuraffa_core` — `package:zuraffa_core/runtime.dart`, `package:zuraffa_core/zuraffa_core.dart`
- **Target Example File(s)**: `example/bin/zuraffa_core_example.dart`
- **Public Surface Covered**: `ZfaMoney`, `ZfaFxRate`, `ZfaMoneyRounding`, `ZfaMoneyArithmetic`, `zfaIso4217MinorUnits`, `zfaIso4217MinorUnitDigits`
- **Scenario to Implement**: Construct `ZfaMoney` in `USD` (2 digits), `JPY` (0 digits), and `KWD` (3 digits) using `zfaIso4217MinorUnits` / `zfaIso4217MinorUnitDigits`, perform add/subtract/multiply/allocate via `ZfaMoneyArithmetic`, convert across currencies with `ZfaFxRate` under every `ZfaMoneyRounding` mode, and round-trip both types through wire codecs.
- **Assertions Required**:
  - `zfaIso4217MinorUnitDigits` returns `2` (`USD`), `0` (`JPY`), `3` (`KWD`).
  - Cross-currency addition without conversion fails with a typed failure / `ZfaMisuseError`.
  - Rounding modes (`halfUp`, `halfEven`, etc.) produce exact expected minor units.
- **Battle-Test Probes (Likely Real Gaps)**:
  - Unknown currency code silently defaulting instead of surfacing a typed error.
  - Allocation remainder loss on odd splits (e.g. `$1.00 / 3`).

### REQ-08: App Version Gate, Feature Flags, Connectivity, Market Context & Principal

- **Package & Barrel(s)**: `zuraffa_core` — `package:zuraffa_core/runtime.dart`, `package:zuraffa_core/zuraffa_core.dart`
- **Target Example File(s)**: `example/bin/zuraffa_core_example.dart`
- **Public Surface Covered**: `AppVersionStatus`, `AppVersionPolicySource`, `AppVersionGateService`, `compareAppVersions`, `ZfaAppVersionPolicy`, `FeatureFlagSource`, `FeatureFlagCache`, `FeatureFlagService`, `ZfaFeatureFlagType`, `ZfaFeatureFlag`, `ZfaConnectivityState`, `ZfaConnectivityService`, `ZfaMarketContext`, `ZfaPrincipalKind`, `ZfaPrincipal`
- **Scenario to Implement**: Compare prerelease/stable versions via `compareAppVersions`, evaluate `ZfaAppVersionPolicy` across all `AppVersionStatus` outcomes (upToDate/softUpdate/forceUpdate) via `AppVersionGateService`, evaluate typed `ZfaFeatureFlag` values (every `ZfaFeatureFlagType`) with `FeatureFlagService` falling back to cache on source failure, observe `ZfaConnectivityState` changes, and wire-round-trip `ZfaMarketContext` and `ZfaPrincipal` across `ZfaPrincipalKind`.
- **Assertions Required**:
  - `compareAppVersions` handles `8.0.0-dev.9 < 8.0.0-dev.10 < 8.0.0`.
  - `ZfaAppVersionPolicy`, `ZfaFeatureFlag`, `ZfaMarketContext`, and `ZfaPrincipal` survive `toWire`/`fromWire` round-trip.
  - Offline/failed `FeatureFlagSource` falls back cleanly to `FeatureFlagCache`.
- **Battle-Test Probes (Likely Real Gaps)**:
  - Lexicographic prerelease comparison treating `dev.10 < dev.9`.
  - Nullable `ZfaPrincipal` fields failing to clear via `copyWith`.

### REQ-09: Platform Call Guard, Failure Mapper & Port Registry

- **Package & Barrel(s)**: `zuraffa_core` — `package:zuraffa_core/runtime.dart`, `package:zuraffa_core/zuraffa_core.dart`
- **Target Example File(s)**: `example/bin/zuraffa_core_example.dart`
- **Public Surface Covered**: `ZfaPlatformCallGuard`, `ZfaPlatformFailureMapper`, `zfaPlatformMissingPluginCode`, `zfaPlatformChannelErrorCode`, `zfaPlatformNativeErrorCode`, `ZfaPlatformPort`, `ZfaPlatformPortRegistry`
- **Scenario to Implement**: Register a fake `ZfaPlatformPort` in `ZfaPlatformPortRegistry`, execute calls through `ZfaPlatformCallGuard`, and inject missing-plugin, channel, and native errors tagged with `zfaPlatformMissingPluginCode`, `zfaPlatformChannelErrorCode`, and `zfaPlatformNativeErrorCode` through `ZfaPlatformFailureMapper`.
- **Assertions Required**:
  - Every platform error code maps to the expected typed `AppFailure` variant (never raw exceptions).
  - Unregistered port lookup reports a clear typed error.
- **Battle-Test Probes (Likely Real Gaps)**:
  - `ZfaPlatformCallGuard` losing the error code metadata when wrapping into `AppFailure`.

### REQ-10: Telemetry Instrumentation, Records & Service Registry

- **Package & Barrel(s)**: `zuraffa_core` — `package:zuraffa_core/runtime.dart`, `package:zuraffa_core/zuraffa_core.dart`
- **Target Example File(s)**: `example/bin/zuraffa_core_example.dart`
- **Public Surface Covered**: `TelemetryInstrumentation`, `zfaSpanRecord`, `zfaMetricRecord`, `zfaContextSpanRecord`, `TelemetrySeverity`, `TelemetryStatus`, `TelemetrySignalKind`, `TelemetryRecord`, `ZfaServiceKey`, `ZfaServiceRegistry`, `ZfaServiceScope`, `SecureCredentialService`, `TelemetrySinkService`, `ClockService`, `RandomIdService`, `CryptoHashService`, `I18nService`, `SessionService`, `SchedulerService`, `KeyValueStore`, `IdempotencyOwnerService`
- **Scenario to Implement**: Create typed `ZfaServiceKey` entries, populate a `ZfaServiceRegistry` across `ZfaServiceScope` levels with fake implementations of `SecureCredentialService`, `TelemetrySinkService`, and all 8 core service ports, and emit/round-trip `TelemetryRecord` spans and metrics via `TelemetryInstrumentation`, `zfaSpanRecord`, `zfaMetricRecord`, and `zfaContextSpanRecord`.
- **Assertions Required**:
  - `TelemetryRecord` carries exact `TelemetrySeverity`, `TelemetryStatus`, and `TelemetrySignalKind` through `toWire`/`fromWire`.
  - Child `ZfaServiceScope` overrides parent binding without mutating the parent `ZfaServiceRegistry`.
- **Battle-Test Probes (Likely Real Gaps)**:
  - `zfaContextSpanRecord` dropping trace/span IDs from `ZfaContext`.

### REQ-11: Links, Plugin Contract, Layer Spec & Policy/Persistence Descriptors

- **Package & Barrel(s)**: `zuraffa_core` — `package:zuraffa_core/runtime.dart`, `package:zuraffa_core/zuraffa_core.dart`
- **Target Example File(s)**: `example/bin/zuraffa_core_example.dart`
- **Public Surface Covered**: `ZfaLink`, `ZfaLinkBase`, `InMemoryZfaLink`, `IsolateZfaLink`, `SocketZfaLink`, `ZfaPatchDecoder`, `ZfaPluginContract`, `kZfaPluginApiVersion`, `tryDecodePluginContract`, `ZfaLayerSpec`, `ZfaCapabilityDescriptor`, `ZfaLinkDescriptor`, `ZfaDiBootstrapDescriptor`, `ZfaTestingContract`, `ZfaWidgetBridgeDescriptor`, `ZfaMisuseError`, `ZfaPersistenceDescriptor`, `InMemoryPersistenceDescriptor`, `SqlitePersistenceDescriptor`, `FileWalPersistenceDescriptor`, `ZfaSingletonPolicy`, `EagerSingletonPolicy`, `LazySingletonPolicy`, `ZfaRecoveryPolicy`, `RecoverOnStartupPolicy`, `DeferRecoveryPolicy`, `ZfaTaskRecoveryOutcome`, `ZfaPersistenceDescriptorWireCodecs`, `ZfaSingletonPolicyWireCodecs`, `ZfaRecoveryPolicyWireCodecs`, `ZfaPersistenceDescriptorWhenE`, `ZfaSingletonPolicyWhenE`, `ZfaRecoveryPolicyWhenE`, `InMemoryPersistenceDescriptorMorphing`, `SqlitePersistenceDescriptorMorphing`, `FileWalPersistenceDescriptorMorphing`, `EagerSingletonPolicyMorphing`, `LazySingletonPolicyMorphing`, `RecoverOnStartupPolicyMorphing`, `DeferRecoveryPolicyMorphing`
- **Scenario to Implement**: Deliver ordered frames over `InMemoryZfaLink`, `IsolateZfaLink`, and loopback `SocketZfaLink` (typed against `ZfaLinkBase`), decode plugin contract via `tryDecodePluginContract`, assert `ZfaLayerSpec` and `ZfaMisuseError`, and round-trip/morph every `ZfaPersistenceDescriptor`, `ZfaSingletonPolicy`, `ZfaRecoveryPolicy` union variant plus `ZfaTaskRecoveryOutcome`.
- **Assertions Required**:
  - Send after close and double close are no-ops across link transports.
  - Version-mismatched plugin contracts return `null` from `tryDecodePluginContract`.
  - Every persistence, singleton, and recovery union variant passes wire round-trip, `when`, and morphing checks.
- **Battle-Test Probes (Likely Real Gaps)**:
  - `SocketZfaLink` leaving an open listener or hanging on double close.
  - `ZfaPersistenceDescriptorWireCodecs` dropping SQLite/WAL path options.

### REQ-12: Root DI Container & Bootstrap Lifecycle

- **Package & Barrel(s)**: `zuraffa_core` — `package:zuraffa_core/zuraffa_core.dart` (`src/di/`)
- **Target Example File(s)**: `example/bin/zuraffa_core_example.dart`
- **Public Surface Covered**: `ZfaContainer`, `ZuraffaBootstrap`, `ZfaStartupReport`, `ProcessIdempotencyOwnerProvider`
- **Scenario to Implement**: Call `ZuraffaBootstrap.run` with `Product.descriptor` and in-memory persistence, inspect `ZfaStartupReport`, resolve `store` and services from `ZfaContainer`, fork `ZfaContainer.child(parent)` for scoped overrides, verify `ProcessIdempotencyOwnerProvider` returns a stable owner ID within the process, verify unbootstrapped `ZfaContainer().store` throws `ZfaMisuseError`, and run `dispose()`.
- **Assertions Required**:
  - `ZfaContainer.store` before bootstrap throws `ZfaMisuseError` with actionable `fixHint`.
  - Child container shadows overridden binding without affecting parent; dispose drains cleanly and is idempotent.
  - `ZfaStartupReport` reflects registered descriptors and recovered task outcomes.
- **Battle-Test Probes (Likely Real Gaps)**:
  - `ZfaContainer.dispose` masking drain failures instead of surfacing a typed error.
  - `ProcessIdempotencyOwnerProvider` returning different IDs across calls on the same instance.

### REQ-13: Normalized Store, Query Plans, Principal Keys, Canonical JSON & Migrations

- **Package & Barrel(s)**: `zuraffa_core` — `package:zuraffa_core/durable.dart`, `package:zuraffa_core/zuraffa_core.dart`
- **Target Example File(s)**: `example/bin/zuraffa_core_example.dart`
- **Public Surface Covered**: `ZfaStore`, `ZfaQuery`, `ZfaDocument`, `ZfaTypeRegistry`, `ZfaQueryPlan`, `ZfaIndexPlanKind`, `zfaStoreIndex`, `ZfaStoreIndex`, `ZfaStoreIndexTuple`, `ZfaWatch`, `ZfaStoreBatch`, `ZfaStoreMutation`, `ZfaStoreMutationEntry`, `ZfaStoreMutationKind`, `ZfaStoreAdapter`, `InMemoryZfaStore`, `ZfaStoreOp`, `ZfaMockSeedBuilder`, `ZfaDescriptorPrincipalKey`, `zfaCanonicalJson`, `zfaCanonicalDigest`, `zfaCanonicalKeyText`, `zfaPrincipalKeyWireValue`, `zfaEncodePrincipalKey`, `zfaPrincipalKeyDigest`, `zfaPrincipalKeyWireDigest`, `zfaSamePrincipalKey`, `ZfaStoreKeyRef`, `ZfaStoreCommit`, `ZfaSchemaMigration`, `ZfaSchemaMigrationPlan`
- **Scenario to Implement**: Exercise reactive store queries/indexes/watches/batches/seeds, compute deterministic `zfaCanonicalJson` and `zfaCanonicalDigest` across key orders, exercise all 6 principal-key helpers on single and composite keys, construct `ZfaStoreKeyRef` and `ZfaStoreCommit`, and execute a multi-step `ZfaSchemaMigration` inside `ZfaSchemaMigrationPlan`.
- **Assertions Required**:
  - `zfaCanonicalJson({'b': 1, 'a': 2}) == zfaCanonicalJson({'a': 2, 'b': 1})` and digests match.
  - `zfaSamePrincipalKey` agrees with `zfaPrincipalKeyDigest` and `zfaPrincipalKeyWireDigest`.
  - `ZfaSchemaMigrationPlan` migrates v1 payload to v2 in order and rejects missing step / downgrade.
- **Battle-Test Probes (Likely Real Gaps)**:
  - Principal key wire encoding colliding for `('a:b', 'c')` vs `('a', 'b:c')`.
  - `ZfaSchemaMigrationPlan` accepting duplicate target version numbers silently.

### REQ-14: Cache Policy Union, Morphing, Media Cache & Store Cache Middleware

- **Package & Barrel(s)**: `zuraffa_core` — `package:zuraffa_core/durable.dart`, `package:zuraffa_core/zuraffa_core.dart`
- **Target Example File(s)**: `example/bin/zuraffa_core_example.dart`
- **Public Surface Covered**: `CachePolicy`, `NoCachePolicy`, `CacheFirstPolicy`, `NetworkFirstPolicy`, `StaleWhileRevalidatePolicy`, `CachePolicyWireCodecs`, `CachePolicyWhenE`, `NoCachePolicyMorphing`, `CacheFirstPolicyMorphing`, `NetworkFirstPolicyMorphing`, `StaleWhileRevalidatePolicyMorphing`, `CachedAsset`, `ZfaMediaCacheService`, `ZfaCacheDecoder`, `ZfaStoreCacheMiddleware`
- **Scenario to Implement**: Run `ZfaStoreCacheMiddleware` across all 4 `CachePolicy` variants, round-trip policies via `CachePolicyWireCodecs`, dispatch via `CachePolicyWhenE`, morph across all 4 `*PolicyMorphing` extensions, and exercise a fake `ZfaMediaCacheService` storing/retrieving/evicting `CachedAsset` values.
- **Assertions Required**:
  - Every `CachePolicy` variant round-trips through `CachePolicyWireCodecs` preserving TTL/maxAge.
  - All 4 morphing extensions transition to sibling policies cleanly.
  - Strict ingress decoder rejects unknown keys as a typed boundary failure.
- **Battle-Test Probes (Likely Real Gaps)**:
  - `StaleWhileRevalidatePolicy` dropping `stale` TTL during wire encode/decode.

### REQ-15: Idempotency Store, Storage Profiles, Module Lifecycle & Profile Scoping

- **Package & Barrel(s)**: `zuraffa_core` — `package:zuraffa_core/durable.dart`, `package:zuraffa_core/zuraffa_core.dart`
- **Target Example File(s)**: `example/bin/zuraffa_core_example.dart`
- **Public Surface Covered**: `ZfaIdempotencyStatus`, `ZfaReplayPolicy`, `ZfaIdempotencyStorage`, `InMemoryIdempotencyStorage`, `ZfaIdempotencyStore`, `ZfaIdempotencyRecord`, `ZfaIdempotencyStorageProfiles`, `ZfaProfileScope`, `ZfaProfileScoped`, `ZfaModule`, `ZfaBootstrapBuilder`
- **Scenario to Implement**: Execute idempotent action twice asserting single run + replay, persist/round-trip `ZfaIdempotencyRecord` and inspect `ZfaIdempotencyStorageProfiles`, verify `ZfaProfileScope` / `ZfaProfileScoped` isolate keys per profile, and run `ZfaModule` start/stop order through `ZfaBootstrapBuilder`.
- **Assertions Required**:
  - Committed `ZfaIdempotencyRecord` cannot renew its lease and replays identical payload.
  - `ZfaProfileScope` isolates tenant/user keys so profile A cannot read profile B entries.
- **Battle-Test Probes (Likely Real Gaps)**:
  - Empty or separator-containing profile ID colliding with another `ZfaProfileScope`.

### REQ-16: Durable Tasks, Sync Outbox, WAL Journal & Storage Profiles

- **Package & Barrel(s)**: `zuraffa_core` — `package:zuraffa_core/durable.dart`, `package:zuraffa_core/zuraffa_core.dart`
- **Target Example File(s)**: `example/bin/zuraffa_core_example.dart`
- **Public Surface Covered**: `ZfaTask`, `ZfaTaskPhase`, `ZfaPhaseRuntime`, `ZfaTaskRunner`, `ZfaTaskRegistry`, `ZfaTaskStorage`, `InMemoryTaskStorage`, `ZfaTaskStorageProfiles`, `ZfaTaskStatus`, `ZfaCheckpointStatus`, `ZfaTaskRecord`, `ZfaTaskCheckpoint`, `ZfaTaskResumeOutcome`, `ZfaMemo`, `ZfaDurableUseCase`, `zfaDecodeTaskRecord`, `ZfaSyncOutbox`, `ZfaOutboxStorage`, `InMemoryOutboxStorage`, `ZfaOutboxStorageProfiles`, `ZfaOutboxCodec`, `zfaDescriptorOutboxCodec`, `ZfaOutboxEntry`, `zfaDecodeOutboxEntry`, `ZfaDecodedOutboxMutation`, `ZfaSyncDrainPolicy`, `ZfaSyncWorker`, `ZfaSyncTransport`, `ZfaSyncPull`, `ZfaSyncTick`, `ZfaOutboxDrain`, `ZfaConflictStrategy`, `ZfaSyncConflict`, `zfaSyncIdempotencyKey`, `zfaMergeThreeWay`, `ZfaWalJournal`, `ZfaSupervisor`, `ZfaJournalStorageDurability`, `ZfaJournalStorage`, `InMemoryJournalStorage`, `JsonlJournalStorage`, `ZfaJournalStorageProfiles`, `ZfaJournalSegment`, `InMemoryJournalSegment`, `ZfaIntentRegistry`, `ZfaWalRecord`, `ZfaWalRecordKey`, `ZfaWalStatus`
- **Scenario to Implement**: Run a multi-phase `ZfaDurableUseCase` through `ZfaTaskRunner` inspecting `ZfaTaskRecord`, `ZfaTaskCheckpoint`, and `ZfaTaskStorageProfiles`; drain `ZfaSyncOutbox` via `ZfaSyncWorker` checking `ZfaOutboxStorageProfiles` and all 3 `ZfaConflictStrategy` modes; append/replay/recover `ZfaWalRecord` entries on `JsonlJournalStorage` (temp dir) covering `ZfaJournalStorageDurability` and `ZfaJournalStorageProfiles`.
- **Assertions Required**:
  - `ZfaTaskRecord`, `ZfaTaskCheckpoint`, `ZfaOutboxEntry`, and `ZfaWalRecord` all round-trip via wire codecs.
  - `JsonlJournalStorage` survives re-open and replays uncommitted records accurately.
  - `ZfaOutboxStorageProfiles`, `ZfaTaskStorageProfiles`, and `ZfaJournalStorageProfiles` expose valid profile metadata.
- **Battle-Test Probes (Likely Real Gaps)**:
  - Corrupt trailing line in `JsonlJournalStorage` crashing replay instead of returning typed storage failure.

### REQ-17: Background Scheduler Port, Checkpoint Ledger & Reaction Bus

- **Package & Barrel(s)**: `zuraffa_core` — `package:zuraffa_core/durable.dart`, `package:zuraffa_core/zuraffa_core.dart`
- **Target Example File(s)**: `example/bin/zuraffa_core_example.dart`
- **Public Surface Covered**: `ZfaBackgroundRunOutcome`, `ZfaBackgroundBackoffPolicy`, `ZfaBackgroundSchedule`, `ZfaBackgroundSchedulerPort`, `ZfaBackgroundCheckpointLedger`, `ZfaBackgroundSchedulerSubject`, `ZfaReactionBus`, `ZfaReactionRun`, `ZfaReaction`, `ZfaReactionHop`, `ZfaReactionRunner`, `ZfaReactionRetryPolicy`, `ZfaReactionDeadLetter`, `InMemoryReactionDeadLetter`, `ZfaReactionDeadLetterEntry`, `ZfaReactionIntentCodec`, `ZfaWalReactionDeadLetter`
- **Scenario to Implement**: Exercise `ZfaBackgroundSchedule` (wire round-trip), `ZfaBackgroundBackoffPolicy`, `ZfaBackgroundRunOutcome`, `ZfaBackgroundSchedulerPort`, `ZfaBackgroundCheckpointLedger`, and `ZfaBackgroundSchedulerSubject` backed by `InMemoryBackgroundScheduler` (from `testing.dart`), plus `ZfaReactionBus` cycle/depth detection and in-memory/WAL dead-letter persistence.
- **Assertions Required**:
  - `ZfaBackgroundSchedule` round-trips through `toWire`/`fromWire` and rejects invalid intervals.
  - `ZfaBackgroundCheckpointLedger` persists cursor monotonically across runs.
  - Reaction cycles emit `reaction.cycle` and retryable hops retry before dead-lettering.
- **Battle-Test Probes (Likely Real Gaps)**:
  - `ZfaBackgroundBackoffPolicy` overflowing or returning negative delay at high attempt counts.

### REQ-18: Flight Recorder, Incident Bundles & PII Redaction

- **Package & Barrel(s)**: `zuraffa_core` — `package:zuraffa_core/durable.dart`, `package:zuraffa_core/zuraffa_core.dart`
- **Target Example File(s)**: `example/bin/zuraffa_core_example.dart`
- **Public Surface Covered**: `ZfaFlightRecordKind`, `ZfaFlightRecord`, `ZfaFlightRecorderArchive`, `InMemoryFlightRecorderArchive`, `ZfaFlightRecorder`, `ZfaIncidentBundle`, `ZfaIncidentBundleConnectivity`, `ZfaIncidentBundleTraceJson`, `zfaIncidentBundleSchemaVersion`, `zfaIncidentBundleFromTraceJson`, `ZfaPiiRedactionPolicy`, `zfaRedactedMarker`, `zfaDefaultSensitiveKeyFragments`
- **Scenario to Implement**: Record events across every `ZfaFlightRecordKind` into `ZfaFlightRecorder` backed by `InMemoryFlightRecorderArchive`, apply `ZfaPiiRedactionPolicy` (using `zfaDefaultSensitiveKeyFragments` and verifying `zfaRedactedMarker`), seal a `ZfaIncidentBundle` with `ZfaIncidentBundleConnectivity`, export via `ZfaIncidentBundleTraceJson`, and rehydrate via `zfaIncidentBundleFromTraceJson`.
- **Assertions Required**:
  - Sensitive keys (`password`, `token`, `authorization`, etc.) are replaced with `zfaRedactedMarker` inside recorded payloads and bundles.
  - `zfaIncidentBundleFromTraceJson` preserves `zfaIncidentBundleSchemaVersion` and rejects wrong schema versions as typed failure.
  - Ring buffer eviction preserves the most recent `ZfaFlightRecord` entries.
- **Battle-Test Probes (Likely Real Gaps)**:
  - Nested map/list fields escaping `ZfaPiiRedactionPolicy` redaction.

### REQ-19: Proof Harness, Boundary Fuzz Runner, Differential Gate & Reports

- **Package & Barrel(s)**: `zuraffa_core` — `package:zuraffa_core/testing.dart`
- **Target Example File(s)**: `example/bin/zuraffa_core_example.dart`
- **Public Surface Covered**: `ZfaVirtualClock`, `ZfaBoundaryFuzzRunner`, `ZfaFuzzCase`, `ZfaFuzzOutcome`, `ZfaFuzzRejection`, `ZfaFuzzReport`, `ZfaFuzzReportDerived`, `ZfaMutantVariant`, `ZfaSeededMutant`, `ZfaProofHarness`, `ZfaMutantRow`, `ZfaProofReport`, `ZfaProofReportDerived`, `ZfaProofFlow`, `ZfaProofSuite`, `ZfaProofSuiteReport`, `ZfaProofSuiteReportCertified`, `ZfaWireBoundaryProof`, `ZfaDiffVerdict`, `ZfaDiffClass`, `ZfaDifferentialBehavior`, `ZfaDiffOutcome`, `ZfaWorldDifferentialGate`, `ZfaDiffRow`, `ZfaDiffReport`, `ZfaDiffReportDerived`, `FaultInjectingStoreAdapter`, `InMemoryBackgroundScheduler`, `MockScenarioPolicy`
- **Scenario to Implement**: Run `ZfaBoundaryFuzzRunner` and inspect `ZfaFuzzReport`/`ZfaFuzzCase`/`ZfaFuzzOutcome`/`ZfaFuzzRejection`/`ZfaFuzzReportDerived`; run `ZfaProofHarness` and `ZfaProofSuite` inspecting `ZfaMutantRow`/`ZfaProofReport`/`ZfaProofSuiteReport`; run `ZfaWorldDifferentialGate` inspecting `ZfaDiffRow`/`ZfaDiffReport`; exercise `FaultInjectingStoreAdapter`, `InMemoryBackgroundScheduler`, and exhaustive `MockScenarioPolicy`.
- **Assertions Required**:
  - Every report archetype (`ZfaFuzzReport`, `ZfaProofReport`, `ZfaProofSuiteReport`, `ZfaDiffReport`) and row archetype (`ZfaFuzzCase`, `ZfaFuzzRejection`, `ZfaMutantRow`, `ZfaDiffRow`) passes `toWire`/`fromWire` round-trip.
  - Seeded mutant is killed and `ZfaProofSuiteReportCertified` evaluates true.
  - Differential gate detects an injected divergence with the expected `ZfaDiffClass`.
- **Battle-Test Probes (Likely Real Gaps)**:
  - Non-deterministic ordering in `ZfaBoundaryFuzzRunner` for identical seeds.

### REQ-20: Conformance Suites, In-Memory Test Fakes, Telemetry Sinks & Incident Replay

- **Package & Barrel(s)**: `zuraffa_core` — `package:zuraffa_core/testing.dart`
- **Target Example File(s)**: `example/bin/zuraffa_core_example.dart`
- **Public Surface Covered**: `ZfaBackgroundSchedulerConformanceSuite`, `InMemoryFeatureFlagSource`, `InMemoryFeatureFlagCache`, `InMemoryAppVersionPolicySource`, `ZfaPlatformConformanceSubject`, `ZfaPlatformConformanceSuite`, `ZfaConformanceGroupFn`, `ZfaConformanceTestFn`, `ZfaConformanceTearDownFn`, `ZfaConformanceExpectEqualFn`, `ZfaConformanceFailFn`, `ZfaConformanceHarness`, `runIdempotencyStorageConformanceSuite`, `runJournalStorageConformanceSuite`, `runOutboxStorageConformanceSuite`, `runTaskStorageConformanceSuite`, `NoopTelemetrySink`, `RecordingTelemetrySink`, `ZfaIncidentReplayHandler`, `ZfaIncidentReplayResult`, `ZfaIncidentReplay`
- **Scenario to Implement**: Build a standalone in-memory `ZfaConformanceHarness` (implementing all 5 callback typedefs: group/test/tearDown/expectEqual/fail) and execute every conformance suite (`ZfaBackgroundSchedulerConformanceSuite`, `ZfaPlatformConformanceSuite` with `ZfaPlatformConformanceSubject`, and all 4 `run*StorageConformanceSuite` functions) against the in-memory implementations; exercise `InMemoryFeatureFlagSource`, `InMemoryFeatureFlagCache`, `InMemoryAppVersionPolicySource`, `NoopTelemetrySink`, `RecordingTelemetrySink`, and replay an incident bundle from REQ-18 via `ZfaIncidentReplay` + `ZfaIncidentReplayHandler` inspecting `ZfaIncidentReplayResult`.
- **Assertions Required**:
  - Every test callback registered by all 6 conformance suites passes with zero failures.
  - `RecordingTelemetrySink` records every emitted record; `NoopTelemetrySink` drops without error.
  - `ZfaIncidentReplay` invokes the handler for replayed records and returns a deterministic `ZfaIncidentReplayResult`.
- **Battle-Test Probes (Likely Real Gaps)**:
  - Conformance suite failing to call `tearDown` when a test assertion throws.
  - `ZfaIncidentReplay` crashing on redacted fields inside a sealed bundle.

## 5. Public API Coverage Accounting

| Package | Barrel | Total Symbols | Primary Symbols | Zorphy Companions (Parents) | Covered by REQs | Unaccounted |
| ------- | ------ | ------------- | --------------- | --------------------------- | --------------- | ----------- |
| `zuraffa_core` | `durable.dart` | 160 | 123 | 37 (13) | `REQ-13..REQ-18` | `0` |
| `zuraffa_core` | `runtime.dart` | 363 | 219 | 144 (46) | `REQ-01..REQ-11` | `0` |
| `zuraffa_core` | `testing.dart` | 86 | 50 | 36 (9) | `REQ-19..REQ-20` | `0` |
| `zuraffa_core` | `zuraffa_core.dart` | 526 | 345 | 181 (59) | `REQ-01..REQ-18` | `0` |

Note: `zuraffa_core.dart` is the union barrel re-exporting `durable.dart` (123 primary), `runtime.dart` (219 primary), `src/di/` (4 primary, REQ-12), and `package:zorphy_annotation/zorphy_annotation.dart` (`ZfaStore` and siblings). The 59 Zorphy companion parents in `zuraffa_core.dart` are rolled up under their parent archetypes across REQ-01..REQ-18, and the 9 companion parents in `testing.dart` are rolled up in REQ-19.

## 6. Gap & Workaround Log

| Req ID | Owning Repo | Misfire Summary | Issue (`/oracle-create-issue`) | Workaround / Status |
| ------ | ----------- | --------------- | ------------------------------ | ------------------- |
