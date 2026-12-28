# zuraffa_core example

A runnable, self-verifying tour of **every** primary symbol in the kernel's
public surface (`zuraffa_core.dart`, `durable.dart`, `runtime.dart`, and
`testing.dart`). Each requirement prints `[PASS] REQ-XX: <title>`, ends with
`ALL CHECKS PASSED`, and exits non-zero the moment any assertion drifts.

## Setup, Codegen & Run

```bash
cd example
dart pub get
dart run build_runner build
dart format --output=none --set-exit-if-changed .
dart analyze --fatal-infos
dart run
```

From the repository root, CI runs the same verification via:

```bash
bash scripts/check_example.sh
```

It depends on the kernel by path (`../`) — it always runs against the working
copy in this checkout, never a published version.

## Requirement Matrix (`REQ-01`–`REQ-20`)

| ID | Feature Area | Public Surface | Core Assertions |
| -- | ------------ | -------------- | --------------- |
| REQ-01 | Result, AppFailure & Morphing | `Result`, `Ok`, `Err`, all 14 `AppFailure` variants, `AppFailureWireCodecs`, `AppFailureWhenE`, all 14 `*FailureMorphing`, `AppFailureClassification`, `appFailureFromWireChecked`, `zfaTransportErrorTypeNames`, classifiers | Exhaustive match, fixed `isRetryable` (6 retryable), wire round-trip, nested non-JSON rejected, `when`/`maybeWhen`, all 14 morphing extensions, transport classifier precedence |
| REQ-02 | Context, Cancellation, Drain, Budget & Pool | `ZfaContext`, `CancellationToken`, `CostBudget`, `ZfaCostLedger`, `ZfaClock`, `ZfaSystemClock`, `ZfaTaskRetryPolicy`, `ZfaDrainOutcome`, `zfaAwaitDrain`, `ZfaPool`, `ZfaPoolStats` | Parent/child & concurrent cancel fire once, monotonic ledger, clean/failing/timeout drain, bounded FIFO pool, zero-count `ZfaPoolStats` wire round-trip & active/queued stats |
| REQ-03 | Reactive Signals & Ownership Graph | `ZfaSignal`, `ZfaComputed`, `ZfaEffect`, `zfaBatch`, `ZfaOwned`, `ZfaDependency`, `ZfaNode`, `zfaUntracked`, `ZfaCollectionPressure`, `ZfaLeakReport`, `ZfaLeakReportDerived`, `ZfaSignalLeakDetector` | Single batch flush, `zfaUntracked` skips sub and restores observer on throw, conditional branch drops stale sub, vacuous vs retained vs certified leak reports |
| REQ-04 | Use Cases, Backpressure & Compute Pool | `ZfaUseCase`, `ZfaSyncUseCase`, `ZfaStreamUseCase`, `ZfaBackgroundUseCase`, `StreamBackpressurePolicy`, `ZfaReplayDeclaringIntent`, `ZfaComputePool`, `InlineComputePool` | Pre-start cancel aborts all 4 bases, `dropOldest`/`dropLatest`/`failOnOverflow`, `InlineComputePool` honors cancel and normalizes throws to `AppFailure` |
| REQ-05 | Pipeline, Resilience & Token Refresh | `ZfaPipeline`, `ZfaMiddleware`, `ZfaHandler`, `RetryMiddleware`, `TelemetryMiddleware`, `PolicyMiddleware`, `DedupeMiddleware`, `ZfaCircuitState`, `CircuitBreakerMiddleware`, `BulkheadMiddleware`, `RateLimitMiddleware`, `ZfaTokenMint`, `ZfaTokenRefresher`, `TokenRefreshMiddleware` | Outermost-first order, policy short-circuit, breaker closed -> open -> halfOpen -> closed, bulkhead active/queued & permit release on throw, rate-limit refill, single-flight token refresh with max 1 retry |
| REQ-06 | Controller, AsyncSlice Morphing & Routes | `ZfaController`, `ZfaDefaultController`, `ZfaFeatureState`, `AsyncSlice`, `AsyncSliceWhenE`, all 4 `*Morphing`, `PatchDraft`, `ZfaCodec`, `asyncSliceFromWire`, `ZfaPresenter`, `ZfaRouteState`, `ZfaRouteGuard`, `ZfaRouteParams`, `ZfaRouteIngress`, `ZfaNavigationPort`, `ZfaRoute`, `ZfaDurableTask`, `ZfaPhase` | Controller idle -> ready & disposed `Err`, direct `ZfaController` subclass, slice `when`/`maybeWhen`/morphing/wire round-trip, guard redirect, disposed navigation port `Err` |
| REQ-07 | Money, FX Rates & ISO 4217 | `ZfaMoney`, `ZfaFxRate`, `ZfaMoneyRounding`, `ZfaMoneyArithmetic`, `zfaIso4217MinorUnits`, `zfaIso4217MinorUnitDigits` | Minor-unit digits (`USD`=2, `JPY`=0, `KWD`=3), currency mismatch refused without FX rate, exact conversion, all 5 rounding modes, remainder-preserving allocation (`34,33,33`) |
| REQ-08 | Version Gate, Flags, Connectivity & Principal | `AppVersion*`, `compareAppVersions`, `ZfaAppVersionPolicy`, `FeatureFlag*`, `ZfaFeatureFlagType`, `ZfaFeatureFlag`, `ZfaConnectivity*`, `ZfaMarketContext`, `ZfaPrincipalKind`, `ZfaPrincipal` | Prerelease semver order (`dev.9 < dev.10 < release`), all version statuses, typed flag evaluators with cached offline fallback, connectivity transition dedupe, wire round-trips |
| REQ-09 | Platform Call Guard & Port Registry | `ZfaPlatformCallGuard`, `ZfaPlatformFailureMapper`, `zfaPlatformMissingPluginCode`, `zfaPlatformChannelErrorCode`, `zfaPlatformNativeErrorCode`, `ZfaPlatformPort`, `ZfaPlatformPortRegistry` | Lazy create, replace, `resetForTesting` dispose, closed registry throws `StateError`, missing-plugin/channel/native errors map to typed `AppFailure` codes |
| REQ-10 | Telemetry Records & Service Registry | `TelemetryInstrumentation`, `zfaSpanRecord`, `zfaMetricRecord`, `zfaContextSpanRecord`, `TelemetrySeverity`, `TelemetryStatus`, `TelemetrySignalKind`, `TelemetryRecord`, `ZfaServiceKey`, `ZfaServiceRegistry`, `ZfaServiceScope`, `SecureCredentialService`, `TelemetrySinkService` | Span/metric/context span record emission & wire round-trip, scoped DI override without mutating parent, fake secure credential CRUD, missing key throws `StateError` |
| REQ-11 | Links, Plugin Contract & Policy Descriptors | `ZfaLink`, `ZfaLinkBase`, `InMemoryZfaLink`, `IsolateZfaLink`, `SocketZfaLink`, `ZfaPatchDecoder`, `ZfaPluginContract`, `kZfaPluginApiVersion`, `tryDecodePluginContract`, `ZfaLayerSpec`, `ZfaPersistenceDescriptor*`, `ZfaSingletonPolicy*`, `ZfaRecoveryPolicy*`, `ZfaTaskRecoveryOutcome`, `*WhenE`, `*Morphing`, `*WireCodecs`, `ZfaMisuseError` | Ordered delivery across memory/isolate/loopback socket, idempotent close, plugin decode & version mismatch, all persistence/singleton/recovery wire codecs, `when`, and morphing |
| REQ-12 | DI Container & Bootstrap Lifecycle | `ZfaContainer`, `ZuraffaBootstrap`, `ZfaStartupReport`, `ProcessIdempotencyOwnerProvider` | Stable owner id per instance, unbootstrapped `requireStore()` throws `ZfaMisuseError` with `fixHint`, `ZuraffaBootstrap.run`, child container shadowing, idempotent dispose |
| REQ-13 | Store, Principal Keys, Canonical JSON & Migrations | `ZfaStore`, `ZfaQuery*`, `ZfaDocument`, `ZfaTypeRegistry`, `InMemoryZfaStore`, `FaultInjectingStoreAdapter`, `zfaCanonicalJson`, `zfaCanonicalDigest`, `zfa*PrincipalKey*`, `ZfaStoreKeyRef`, `ZfaStoreCommit`, `ZfaSchemaMigration`, `ZfaSchemaMigrationPlan` | Filter/sort/watch/index/batch, canonical JSON & digest order independence, principal key encode/decode/digest/collision safety, `onCommit` delivers `ZfaStoreKeyRef`, v1->v2 migration & duplicate step rejection |
| REQ-14 | Cache Policy Morphing & Media Cache | `CachePolicy`, `CachePolicyWireCodecs`, `CachePolicyWhenE`, all 4 `*PolicyMorphing`, `CachedAsset`, `ZfaMediaCacheService`, `ZfaCacheDecoder`, `ZfaStoreCacheMiddleware` | All 4 policies, strict ingress rejection, wire codec table/`when`/morphing, media cache miss/hit/TTL expiry eviction |
| REQ-15 | Idempotency, Profiles & Module Lifecycle | `ZfaIdempotency*`, `ZfaIdempotencyRecord`, `ZfaIdempotencyStorageProfiles`, `ZfaProfileScope`, `ZfaProfileScoped`, `ZfaModule`, `ZfaBootstrapBuilder` | Single-run replay, committed lease cannot renew, record wire round-trip, injective profile qualification, traversal rejection, profile isolation, ordered start/idempotent stop |
| REQ-16 | Durable Tasks, Sync Outbox & WAL | `ZfaTask*`, `ZfaTaskRecord`, `ZfaTaskCheckpoint`, `ZfaTaskStorageProfiles`, `ZfaSyncOutbox`, `ZfaOutboxStorageProfiles`, `ZfaSyncWorker`, `ZfaConflictStrategy`, `zfaMergeThreeWay`, `ZfaWalJournal`, `ZfaWalRecord`, `ZfaJournalStorageProfiles`, `ZfaJournalStorageDurability`, `JsonlJournalStorage`, `ZfaSupervisor` | Phase checkpointing, record/checkpoint/outbox/WAL wire round-trips, profile isolation across all 3 storages, JSONL reopen + `fsync`/`close`, corrupt JSONL line fails closed with `StorageFailure` |
| REQ-17 | Background Scheduler & Reaction Bus | `ZfaBackgroundRunOutcome`, `ZfaBackgroundBackoffPolicy`, `ZfaBackgroundSchedule`, `ZfaBackgroundSchedulerPort`, `ZfaBackgroundCheckpointLedger`, `ZfaBackgroundSchedulerSubject`, `ZfaReactionBus`, `ZfaReaction*`, `InMemoryReactionDeadLetter`, `ZfaWalReactionDeadLetter` | Schedule wire round-trip, non-positive interval rejected, checkpoint/retry/park lifecycle, reaction cycle/depth detection, retryable hop retry, in-memory & WAL dead letters |
| REQ-18 | Flight Recorder, Incident Bundles & PII Redaction | `ZfaFlightRecordKind`, `ZfaFlightRecord`, `ZfaFlightRecorderArchive`, `InMemoryFlightRecorderArchive`, `ZfaFlightRecorder`, `ZfaIncidentBundle`, `ZfaIncidentBundleConnectivity`, `ZfaIncidentBundleTraceJson`, `zfaIncidentBundleSchemaVersion`, `zfaIncidentBundleFromTraceJson`, `ZfaPiiRedactionPolicy`, `zfaRedactedMarker`, `zfaDefaultSensitiveKeyFragments` | Nested map/list PII redaction & `assertRedacted`, all 7 record kinds captured, archive flush, trace JSON round-trip, wrong schema version rejected |
| REQ-19 | Proof Harness, Fuzz, Diff Gate & Reports | `ZfaVirtualClock`, `ZfaBoundaryFuzzRunner`, `ZfaFuzz*`, `ZfaMutantRow`, `ZfaProofHarness`, `ZfaProofReport*`, `ZfaProofSuite`, `ZfaProofSuiteReport*`, `ZfaWireBoundaryProof`, `ZfaWorldDifferentialGate`, `ZfaDiff*`, `FaultInjectingStoreAdapter`, `InMemoryBackgroundScheduler`, `MockScenarioPolicy` | Deterministic fuzzing, drift detection, mutant kill & suite certification, wire round-trips for all 9 report/row archetypes |
| REQ-20 | Conformance Suites, Fakes, Sinks & Replay | `ZfaBackgroundSchedulerConformanceSuite`, `ZfaPlatformConformanceSubject`, `ZfaPlatformConformanceSuite`, `ZfaConformanceHarness` + 5 typedefs, all 4 `run*StorageConformanceSuite` + `runStoreAdapterConformanceSuite`, `InMemory*Source`/`Cache`, `NoopTelemetrySink`, `RecordingTelemetrySink`, `ZfaIncidentReplay*` | Standalone deep-equality harness runs `tearDown` on thrown test, all 7 conformance suites pass, telemetry sinks flush/record, incident replay reproduces exported bundle |

## Zorphy v3 archetypes

`Product` and `LoadPriceIntent` in `lib/` are **real Zorphy v3 declarations**,
not hand-written stand-ins:

- `lib/product.dart` declares `$Product` with `@ZorphyEntity(principalKey: #id)`
- `lib/load_price_intent.dart` declares `$LoadPriceIntent` with `@ZorphyIntent(replaySafe: true)`

`dart run build_runner build` emits `Product`, `ProductPatch`, `ProductDescriptor`,
`ProductFields`, `ProductMockData`, `ProductWireFixtures` and `LoadPriceIntent` as
the v3 generator's `*.zorphy.dart` part files.

## Known Gaps & Workarounds

None. All 20 requirements (`REQ-01`–`REQ-20`) passed directly against `zuraffa_core@8.0.0-dev.68` with zero package misfires or workarounds.

## Version pin

The example tracks the kernel's `zorphy_annotation: ^3.11.6` line.
