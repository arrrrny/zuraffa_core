# zuraffa_core example

A runnable tour of **every** feature in the kernel's public surface. Each section
exercises real kernel code and asserts its outcome, so this program is a test as
much as a demo: it exits non-zero the moment any part of the kernel stops
behaving the way this README claims.

```bash
dart pub get
dart run build_runner build
dart run
```

It depends on the kernel by path (`../`) — it always runs against the working
copy in this checkout, never a published version.

## What each section proves

| Section                         | Surface                                                                                                                                                     | Assertion                                                                                                                                                                              |
| ------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Result / AppFailure             | `Result`, `Ok`, `Err`, all 10 `AppFailure` variants, `AppFailure.from`                                                                                      | the union is exhaustive; each variant's fixed `isRetryable` holds; raw throws normalize to typed failures                                                                              |
| Context / Cancellation / Budget | `ZfaContext`, `CancellationToken`, `CostBudget`                                                                                                             | cancellation propagates down; `onCancel` fires once; budgets exhaust monotonically; `isDone` covers cancellation, deadline and budget                                                  |
| Signals                         | `ZfaSignal`, `ZfaComputed`, `ZfaEffect`, `zfaBatch`                                                                                                         | a batch flushes once; same-value writes don't notify; store reads are reactive                                                                                                         |
| Store                           | `ZfaStore`, `ZfaQuery`, `ZfaDocument`, `ZfaTypeRegistry`                                                                                                    | filter + sort, immutable query branching, document update/patch/delete, wire round-trip, mistyped payload as a boundary error, schema-migration decode                                 |
| Store adapters                  | `InMemoryZfaStore`, `FaultInjectingStoreAdapter`, `ZfaStoreOp`                                                                                              | deterministic seeding, atomic refusal on bad seed, FIFO fault injection consumed by exactly one call                                                                                   |
| Use cases                       | `ZfaUseCase`, `ZfaSyncUseCase`, `ZfaStreamUseCase`, `ZfaBackgroundUseCase`, `StreamBackpressurePolicy`                                                      | each variant runs; cancelled context unwinds before `execute`; `dropOldest` bounds the buffer; `failOnOverflow` surfaces a typed failure                                               |
| Pipeline                        | `ZfaPipeline`, `RetryMiddleware`, `TelemetryMiddleware`, `PolicyMiddleware`, `RecordingMiddleware`, `intentDigest`                                          | layers intercept outermost-first; telemetry emits start/ok; policy denial short-circuits; handler failure returns `Err`                                                                |
| Cache middleware                | `ZfaStoreCacheMiddleware`, `CachePolicy` (all 4 variants), `ZfaCacheDecoder`                                                                                | noCache always calls; cacheFirst serves from cache; networkFirst always calls; SWR revalidates; strict ingress rejects unknown keys                                                    |
| Controller                      | `ZfaController`                                                                                                                                             | status signal is idle before dispatch, then mirrors the use case outcome                                                                                                               |
| Feature state / AsyncSlice      | `ZfaFeatureState`, `AsyncSlice` (all 4 variants), `PatchDraft`, `ZfaCodec`, `asyncSliceFromWire`                                                            | state keyed by principal key; exhaustive slice switch; wire round-trip; draft merge is a value                                                                                         |
| Sync outbox                     | `ZfaSyncOutbox`, `ZfaConflictStrategy` (server/client/lastWriteWins), `zfaMergeThreeWay`                                                                    | disjoint edits compose; divergent edits conflict; enqueue composes per key; flush is atomic                                                                                            |
| WAL                             | `ZfaWalJournal`, `ZfaSupervisor`, `ZfaWalRecord`, `ZfaWalStatus`                                                                                            | append/commit/replay/recover; commit unknown → `wal.notFound`; supervisor commits on success, leaves pending on failure                                                                |
| Reaction bus                    | `ZfaReactionBus`, `ZfaReaction`                                                                                                                             | chain ends when no reaction matches; cycle → `reaction.cycle`; depth → `reaction.cycleDepth`                                                                                           |
| Links                           | `LoopbackZfaLink`, `ZfaPatchDecoder`                                                                                                                        | patches delivered in order; send after close is a no-op; double close is a no-op                                                                                                       |
| Proof                           | `ZfaVirtualClock`, `ZfaBoundaryFuzzRunner`, `ZfaWorldDifferentialGate`, `ZfaProofHarness`, `ZfaProofSuite`, `ZfaWireBoundaryProof`, `ZfaSignalLeakDetector` | virtual time advances deterministically; fuzz run refuses every malformed field; differential gate passes parity + storm-proof; proof harness kills the seeded mutant; suite certifies |
| Plugin contract                 | `ZfaPluginContract`                                                                                                                                         | version pinned; `toWire`/`fromWire` round-trip; version mismatch → `null`                                                                                                              |
| Services                        | `ClockService`, `RandomIdService`, `CryptoHashService`, `I18nService`, `SessionService`                                                                     | each provider exercised through its contract                                                                                                                                           |
| Layer spec                      | `ZfaLayerSpec`, `ZfaMisuseError`, all descriptor enums                                                                                                      | spec carries every descriptor; misuse error has value equality                                                                                                                         |

## Zorphy v3 archetypes

`Product` and `LoadPriceIntent` in `lib/` are **real Zorphy v3 declarations**,
not hand-written stand-ins:

- `lib/product.dart` declares `$Product` with `@ZorphyEntity(principalKey: #id)`
- `lib/load_price_intent.dart` declares `$LoadPriceIntent` with `@ZorphyIntent(replaySafe: true)`

`dart run build_runner build` emits `Product`, `ProductPatch`, `ProductDescriptor`,
`ProductFields`, `ProductMockData`, `ProductWireFixtures` and `LoadPriceIntent` as
the v3 generator's `*.g.dart` outputs. The kernel calls in
`bin/zuraffa_core_example.dart` are exactly what a generated application makes.

## Version pin

The example tracks the kernel's `zorphy_annotation: ^3.0.3` line.
