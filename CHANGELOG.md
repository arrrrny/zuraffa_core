## 8.0.0-dev.82

### Change
- Lockstep release with `zuraffa_codegen 8.0.0-dev.82` (standalone publishable `zuraffa_flutter_testing` companion and clean `zuraffa_flutter` emission).

## 8.0.0-dev.81

### Change
- Split platform-free `ZfaPatchDecoder`, `ZfaLink`, `ZfaLinkBase`, and `InMemoryZfaLink` into `lib/src/runtime/link/zfa_link_core.dart` and re-export from `lib/runtime.dart`, so `InProcessZfaLink` compiles cleanly on web (`dart compile js`) without pulling in `dart:io` / `dart:isolate`.
- Compare composite principal keys by value (`.toString()`) in `store_adapter_suite.dart` batch read-back assertion (#918).

## 8.0.0-dev.80

### Change
- Preserve foreground park on `failedRetryable` in `InMemoryBackgroundScheduler` and `ZfaBackgroundSchedulerConformanceSuite` (#895).
- Return the tick result when the cursor commit fails after push/retire (#909).
- Make the umbrella barrel web-safe by conditionally exporting the VM-only provider through `io.dart` (#2754).
- Upgrade cross-dependencies to `zorphy`/`zorphy_annotation ^5.0.1`, `zuraffa_ci ^1.5.16`, `zuraffa_mutation_gate ^0.20.7`, `zuraffa_mutation_test ^2.0.13`, and regenerate `*.zorphy.dart` parts.

## 8.0.0-dev.76

### Change
- zorphy 5.0.0 coordinated major migration (#1746/#1747): the bare `Field` query class is removed in favor of `ZorphyDescriptorField` — hand-written descriptor key getter, store/descriptor/proof test fixtures and the umbrella barrel probe migrated; `io.dart` drops its `hide Field` and the umbrella barrel stays unhidden (the #2618 `code_builder.Field` collision is gone for good).
- zorphy 5.0.0 emitter output adopted: regenerated `*.zorphy.dart` parts (new `WireFixtures`/`Fields` companions, `EnumName` wire fix) — public surface contract sets re-pinned accordingly (+111 symbols, additive only).
- Tooling pins follow the live chain: `zuraffa_mutation_gate ^0.20.5`, `zuraffa_ci ^1.5.15`, `zuraffa_mutation_test ^2.0.13`; `build.yaml` disables zorphy 5.0.0 grouped-part emission (`grouped_part_threshold: 0`) to keep the single colocated part shape.

## 8.0.0-dev.75

### Change
- three-layer dev release 8.0.0-dev.75

## 8.0.0-dev.74

### Change
- zuraffa_core 8.0.0-dev.74 — include #881/#882 umbrella Field re-export (and other merged fixes)

## 8.0.0-dev.73

### Change
- 103 merges since dev.72: WAL compaction retains pending records (#626), web-safe umbrella barrel decouples dart:io/sqlite3 (#684), regenerated DI and durable facades (#612/#2282/#2351), store/sync/cache/pipeline/runtime hardening sweep (#624-#723), example lockfile committed for --enforce-lockfile (#805), publish-flow hardening (#788)

## 8.0.0-dev.72

### Change
- `file_wal` entity-persistence classes and durable SQLite coverage (#604, #605, #609); the umbrella barrel no longer hides `zorphy_annotation.Field` (zuraffa#2618).
- Example completes `EXAMPLE_PLAN.md` coverage (#594); proof headers refreshed for dev.72 (#603, #611); durable coverage and the api golden restored (#608, #619, #622).
- Dev deps move to zorphy/zorphy_annotation ^3.11.8, zuraffa_ci ^1.5.13, zuraffa_mutation_gate ^0.20.2 and zuraffa_mutation_test ^2.0.11; CI cancels PR runs on close with a daily full mutation sweep (#623).

## 8.0.0-dev.70

### Change
- Release 8.0.0-dev.70 — line-lockstep refresh: zorphy/zorphy_annotation ^3.11.7, zuraffa_mutation_test ^2.0.9.

## 8.0.0-dev.69

### Change
- Release 8.0.0-dev.69 — train deps: zuraffa_ci ^1.5.12 (hosted, replacing the git pin), zuraffa_mutation_gate ^0.20.1, zuraffa_mutation_test ^2.0.8.

## 8.0.0-dev.68

### Change
- Release 8.0.0-dev.68 — framework DI barrel exports (#562) and the zorphy facade bridge re-export (#564) shipped in the umbrella barrel; correct the pre-#564 presentation stand-in to the post-#564 barrel contract (#568)
- publish 8.0.0-dev.68 carrying the #566 fix (index getter collapse on widened base-typed upserts)

## 8.0.0-dev.67

### Change
- Release 8.0.0-dev.67 - @ZfaPhase/@ZfaDurableTask codec seams (#536), app_failure/signals/durable cleanups (#546/#547), zuraffa_mutation_gate bump (#554), analyze-gate fix (#555)

## 8.0.0-dev.66

### Added
- `@ZfaDurableTask` declares the optional `phaseWrapper` argument: the public generic function the DDA emitter wraps each phase `execute` closure in (#531).

## 8.0.0-dev.65

### Change
- dev.65 train: release zuraffa_core 8.0.0-dev.65 (lockstep with the #1709 ZfaFlutterXrayDriver + HydrateFacet emitters in zuraffa_codegen 8.0.0-dev.65).
## 8.0.0-dev.63

### Change
- dev.63 train: zorphy 3.11.2 and the mutation refresh

## 8.0.0-dev.62

### Fixed
- Renew the durable task phase lease while a long-running phase executes (`ZfaPhaseRuntime.withLeaseRenewal`), so a phase that outlives the claim window keeps its lease (#495).

### Changed
- dev.62 train: mutation tooling goldens aligned with the published versions (#511) and the background-scheduler cancel mutation survivor killed (#513).

## 8.0.0-dev.61

### Change
- dev.61 train: zorphy 3.11.1 and the mutation tooling refresh

## 8.0.0-dev.60

### Change
- dev.60 train: align the kernel with the coherent framework line

## 8.0.0-dev.59 - 2026-12-22

### Changed
- Raise the zorphy floor to ^3.11.0 and regenerate every Zorphy part.
- Move the dev mutation tooling to zuraffa_mutation_test 2.0.3 and zuraffa_mutation_gate 0.18.5.
- Align the kernel package with the coherent 8.0.0-dev.59 framework train.

## 8.0.0-dev.58 - 2026-12-21

### Changed
- Raise the zorphy floor to ^3.10.2 and regenerate every Zorphy part (union sealed-type + GraphQL codec fix #1238, covariant lens setter cast #1239, patch carrier cast #1236).
- Align the kernel package with the coherent 8.0.0-dev.58 framework train.

## 8.0.0-dev.57 - 2026-12-21

### Changed
- Align the kernel package with the coherent 8.0.0-dev.57 framework train; runtime source is unchanged from 8.0.0-dev.56.

## 8.0.0-dev.56 - 2026-12-21

### Fixed
- Keep the durable archive window pending after a failed write (#466).

### Changed
- Pin `ZfaNavigationPort.dispose()` as `Future<void>` and refresh the API release artifacts (#470).

## 8.0.0-dev.55

### Fixed
- Bound signal rerun requeueing so the mutation gate can judge it (#465).
- Enforce socket frame limits before decoding, use linear chunk consumption, bound dispose drains, and classify malformed frames as boundary violations (#482).
- Persist JSONL commit metadata, serialize journal reads and mutations, preserve monotonic watermarks, and reject malformed metadata (#483).

### Changed
- Refresh mutation weights and release artifacts for the coherent dev.55 framework train.

## 8.0.0-dev.54

### Changed
- Publish the merged fast changed-scope PR CI path from #469 for the dev.54 fleet train.
- Keep the synchronized Zorphy 3.10.1 and mutation package floors while regenerating all release artifacts.

## 8.0.0-dev.53

### Changed
- Publish the fast changed-scope PR CI path from #469 with `zuraffa_ci` 1.5.1.
- Raise the synchronized floors to `zorphy` / `zorphy_annotation` 3.10.1,
  `zuraffa_mutation_test` 2.0.1, and `zuraffa_mutation_gate` 0.18.1.
- Include the latest master runtime and test fixes before publication.

## 8.0.0-dev.52

### Removed
- **`HiveCePersistenceDescriptor` is gone (#427).** The `hive_ce` persistence
  target (`ZfaPersistenceDescriptor.hiveCe`) was refused by `ZFA013` on every
  emitted consumer and is permanently out of scope on the v8 line (ruling
  Q27), so the sealed union is now exactly `inMemory`, `sqlite` and `fileWal`.
  The generated facade/bootstrap re-emit is tracked in
  arrrrny/zuraffa_codegen#1179 and arrrrny/zuraffa#2507.

### Added
- **`ZfaBackgroundSchedulerPort` is published (#423).** The OS-tier background
  wakeup seam (Android `WorkManager`, iOS `BGAppRefreshTask`/`BGProcessingTask`,
  macOS `NSBackgroundActivityScheduler`, desktop equivalents) landed in #412
  but no release carried it. `package:zuraffa_core/zuraffa_core.dart` now
  exports the port with `ZfaBackgroundSchedule` and `ZfaBackgroundRunOutcome`;
  `InMemoryBackgroundScheduler` and `ZfaBackgroundSchedulerConformanceSuite`
  are exported from `package:zuraffa_core/testing.dart`. Consumers
  (arrrrny/zuraffa_codegen#1175) can bump their `zuraffa_core` constraint and
  compile the emitted `ZuraffaBootstrap.run(backgroundScheduler: …)`.

## 8.0.0-dev.51

### Change
- fleet train 8.0.0-dev.51

## 8.0.0-dev.49

### Change
- fleet train 8.0.0-dev.49

## 8.0.0-dev.48

### Change
- Skip-flag release: publish without re-running the local gate

## 8.0.0-dev.47

### Changed
- **The zorphy floor moves to `^3.9.6`** in lockstep with zorphy 3.9.6 (`ZorphyTypeDescriptor` / `ZorphyValueDescriptor` seams, #1167).

## 8.0.0-dev.46

### Added
- **`ZfaSignal.dispose()` (#390).** An owned signal can release its island explicitly instead of relying on the leak check alone; the chore scoping and its leak proof were hardened in review (#391).

## 8.0.0-dev.45

### Changed
- **The zorphy floor moves to `^3.9.5`.** zorphy 3.9.5 fixes the promoted-field `copyWith` carrier cast (#1160): a parameter promoted by its `== null` check no longer casts to `Object`, so the generated part stays `--fatal-infos` clean. The generated parts are re-emitted with the 3.9.5 CLI.

## 8.0.0-dev.44

### Change
- Sync release 8.0.0-dev.44: the kernel line the four Layer packages share.

## [8.0.0-dev.64] - 2026-12-24

### Changed

- Align the kernel package with the 8.0.0-dev.64 framework line; runtime
  source is unchanged.

## [8.0.0-dev.41] - 2026-12-16

### Added

- **`ZfaMoney` and `ZfaMarketContext` are published (#347).** `ZfaMoney` is an
  exact monetary amount — an integer count of ISO-4217 minor units plus the
  currency code, never a `double` — with the exact-rational `ZfaFxRate` and the
  currency-exponent helpers in `zfa_money_extensions.dart`. `ZfaMarketContext`
  carries the market dimensions (language tag, country, currency, time zone,
  text direction) decoupled from the translation language, so a country costs
  one market row instead of a whole `language × country` catalog. This is the
  release `zuraffa_ui#177` needs to format prices with exact minor units.
- Also carries the master line merged since `8.0.0-dev.40` (store
  `compareAndSet`, feature-flag/version-gate services, the PII-redacted flight
  recorder and incident bundle, and the `zorphy` 3.9.1 alignment).

## [8.0.0-dev.40] - 2026-12-14

### Changed

- **Adopted the `zorphy` 3.9.0 line (#1027).** The floors move to
  `zorphy_annotation: ^3.9.0` and `zorphy: ^3.9.0`. Two 3.9.0 removals reached
  this package, both resolved here rather than papered over:
  - the deprecated `ZorphyScalarKeyAccess` shim is gone, so the six stale
    `hide ZorphyScalarKeyAccess` combinators are deleted. They were guarding a
    name that no longer exists, and `--fatal-infos` reported each as
    `undefined_hidden_name`.
  - `intentDigest()` is no longer a member of the `ZorphyIntentBase` marker — it
    is the opt-in `ZorphyIntentDigestible` capability (zorphy #1041), so the
    `ZorphyIntentDoubles` fixture now declares that capability and its
    `@override` is valid again.

## [8.0.0-dev.39] - 2026-12-13

### Changed (breaking)

- **`PatchDraft<T>.toWire()` is removed (#327).** A draft is a behaviour-only
  value (AGENTS.md rule 7): it wraps a `ZorphyPatch` and the wire form belongs
  to that patch, reachable through `patch`. A draft declaring its own codec was
  the drift the rule stops — two wire surfaces for one type. Read `draft.patch`
  and encode that. Nothing in this package, `zuraffa` or `zuraffa_flutter`
  called it.

## [8.0.0-dev.38] - 2026-12-13

### Changed (breaking)

- **`ZfaPluginContract` is a Zorphy value archetype (#322).** Its hand-written
  wire codec, `==`, `hashCode` and `toString` are now generated from a
  `@ZorphyValue` archetype, and the ZFA010 allowlist exception that tracked the
  hand-rolled codec is gone. A `ZfaPluginContract` consumer must:
  - read the ABI version from the top-level `kZfaPluginApiVersion` — the
    `ZfaPluginContract.pluginApiVersion` static is an instance field now;
  - decode with the generated `ZfaPluginContract.fromWire(...)` (a
    `ZorphyBoundaryResult`) or `tryDecodePluginContract(...)`, never a
    hand-rolled codec;
  - compare contracts by value, because `==` and `hashCode` are generated;
  - declare `ZorphyBoundedWireEncodable` beside its family marker on any class
    of its own that carries a wire codec — the archetype bases are memberless
    (zorphy #1056), so a bare `@override toWire` fails `--fatal-infos`.
  - note the `const ZfaPluginContract()` constructor keeps the pinned defaults,
    so the const context survives the conversion.

### Fixed

- **Every zorphy part is regenerated with the 3.8.1 emitter (#326)**, so the
  generated parts and the annotation line that compiles them agree.

### Docs

- **The Layer 1 doctrines are sealed** (#323): `AppFailure` and the Two-Axis
  execution model are documented as the seams Layers 2 and 3 may rely on.
- **The runnable example demonstrates the full public surface** (#319 / #321),
  and the spec factory's `partialOutput` path is pinned by a test
  (#315 / #320).

## [8.0.0-dev.37] - 2026-12-13

### Added

- **`MockScenarioPolicy` in `package:zuraffa_core/testing.dart`** — the enum a
  test double reads to decide whether a scripted scenario is consumed once,
  cycles, or repeats, so a consumer's generated mocks share one policy instead
  of each re-inventing a counter (#318).

### Fixed

- **`NetworkFailureReason.offline` exists, and `FailureClassifier` is one
  implementation.** The classification of a dropped connection is a single
  composer over the module classifiers rather than three drifting copies, and a
  `ZfaUseCase` background body catches `AppFailure` alongside the platform
  failures, so a classified failure is not rethrown as unhandled (#317).

### Changed

- **Regenerated on `zorphy` / `zorphy_annotation` 3.8.1.** The 3.8.1 annotation
  release keeps the archetype bases memberless (#1056), so parts generated here
  keep compiling against a consumer's older parts; regenerate to pick it up.
- **The janitor and coverage gates are adapters over `zuraffa_ci`** (#316) —
  this repo carries configuration, not a second implementation.

## [8.0.0-dev.36] - 2026-12-13

### Changed

- **Regenerated on `zorphy` / `zorphy_annotation` 3.8.0.** Two generator fixes
  reach this package's emitted parts, so the whole surface is re-emitted:
  - a `@ZorphyValue`'s `fromTrusted` now snapshots its collection fields with
    `<Type>.unmodifiable(...)` instead of a mutable `.of(...)` copy, so
    `value.headers['x'] = 'y'` can no longer rewrite an already-built value
    (zorphy #1040). Every durable/runtime value part in this package moves;
    entities keep their mutable defensive copy.
  - a generic `T` carrying a `List` / `Set` / `Map` now encodes on the wire
    instead of throwing `Unsupported wire value type` (zorphy #1039), which
    changes `toWire`'s no-encoder fallback in every generic part.
- **Internal constraints move with the line**: `zorphy: ^3.8.0`,
  `zorphy_annotation: ^3.8.0`. Both are carets on the same minor line, so a
  consumer already on `^3.7.0` resolves here without changing anything itself.

### Fixed

- **The patch-path batch validates keys before it commits (#311, #312).** The
  store's `_collectKeyViolations` call on the patch path was unasserted, so
  deleting it left a patch into an invalid key state committing silently.
- **`zfa_middlewares.dart` drops a redundant `jitter == 0` branch.** At
  `jitter == 0` the spread is exactly `1`, so the early return was identical to
  the arithmetic it guarded; the branch is deleted rather than excluded from
  the sweep.

## [8.0.0-dev.35] - 2026-12-13

### Changed

- **`AsyncSliceWire.toWire` is renamed `toWireWith` (#309).** zorphy 3.7.0's
  archetype base declares an instance `toWire`, which always shadows an
  extension member of the same name, so the codec-aware extension keeps its own
  name. Update downstream `slice.toWire(codec: …)` call sites to
  `slice.toWireWith(codec: …)`; the generated codec-free `toWire()` remains for
  primitive payloads and non-failed slices only (arrrrny/zorphy#1039).

## [8.0.0-dev.34] - 2026-12-12

### Added

- **`ZfaModule` lifecycle contract, reaction-bus pause mode and a wire-safe
  `ZfaNavigationPort` (#291).** A module declares its lifecycle, the reaction
  bus can pause, and route navigation crosses a port instead of a
  framework-coupled callback.
- **`NetworkFailureReason` and `NetworkFailure.vendorCode`, a host
  `FailureClassifier` and the partial-output JSON guard (#300).** A network
  failure carries a typed reason and the vendor's own code, the classifier maps
  a raw error onto them, and a truncated JSON payload is no longer read as
  complete.

### Changed

- **Test-only harnesses moved to `testing.dart`; `ZfaSignalLeakDetector` stays
  in `runtime` (#302).**

### Fixed

- **`ZfaStreamUseCase` lifecycle races are hardened (#298/#299).**

## [8.0.0-dev.33] - 2026-12-13

### Fixed

- **A background use case normalizes its abort to a `Result`, and a stream use
  case routes an abort onto `onError` before closing the sink (#293/#297).** An
  aborted background unit no longer escapes as a raw error, and an aborted
  stream ends through the same typed failure the rest of the contract uses.

## [8.0.0-dev.32] - 2026-12-13

### Fixed

- **The canonical digest is web-safe (#290).** The FNV-1a 64-bit path no longer
  leans on an integer width the web platform does not have, so a canonical
  payload digests identically on the VM and in a JS/wasm build.

## [8.0.0-dev.31] - 2026-12-13

### Changed

- Version-line release: no kernel behaviour changes. The line moves so the
  facade can be re-emitted against the generator's corrupt-sync-patch fix
  (zuraffa_codegen#524) and republished with it.

## [8.0.0-dev.30] - 2026-12-13

### Changed

- Version-line release: no kernel behaviour changes. `zuraffa` pins this package
  exactly, so the facade, this kernel and `zuraffa_codegen`'s `layerLine` must
  name one line — `8.0.0-dev.30`. `8.0.0-dev.29` shipped ahead of that
  alignment and is superseded by this tag for every consumer in the fleet.

## [8.0.0-dev.29] - 2026-12-13

### Changed

- Version-line release: no kernel behaviour changes. The fleet's Layer 3 line
  moves to `8.0.0-dev.29` together with `zuraffa` and `zuraffa_codegen`, and
  `zuraffa_codegen`'s `layerLine` requires this package to resolve on the same
  line it emits (`test/release/layer_line_test.dart`).

## [8.0.0-dev.28] - 2026-12-12

### Changed

- **A principal key may be nullable (#285).** `zfaEncodePrincipalKey` takes
  `Object?`, and `zfaDecodePrincipalKey` / `zfaDescriptorOutboxCodec` widen their
  key bound to `K extends Object?`, so an erased caller holding
  `ZorphyEntityBase<Object?>` can name the key type the descriptor actually has.
  The descriptor still decides what a valid key is: a missing or null component
  is its own `BoundaryErr`, never a cast.
- **The index seam compares names before rebuilding handles (#280).** An
  unchanged index set allocates nothing on every indexed query and mutation, and
  a touched tuple is canonicalized once instead of twice.

### Fixed

- **The generated parts match zorphy 3.6.0 again (#283).** Three committed parts
  predated the pointer-literal emitter; the real fix was `zorphy build`, which is
  what the gate demands.
- `zuraffa_mutation_gate` moves to `^0.11.1`, which is the engine the local gate
  is exercised against (#277).

## [8.0.0-dev.27] - 2026-12-12

### Changed

- **A principal key decodes to its typed key through the descriptor (#276).**
  `zfaDecodePrincipalKey` answers the descriptor's key type `K` by delegating
  to its `decodeKey`, so a scalar identity decodes to its scalar type and a
  composite one to the entity's generated key type; the composite envelope
  stays the kernel's wire form and is unwrapped before the descriptor sees it.
  `zfaEncodePrincipalKey` shapes the wire by the descriptor's identity arity,
  not the key's runtime type, and `zfaDescriptorOutboxCodec` drops
  `keyFromWire` — the descriptor is the single source of the key codec.

## [8.0.0-dev.26] - 2026-12-11

### Fixed

- **An effect's own write no longer re-enters it (#271).** A write issued from a
  reaction re-ran that same reaction, so one mutation could dispatch itself
  again through the bus.
- **The JSONL WAL journal reports a torn tail and a corrupted record (#274).**
  The seam is byte-level: a half-written record and a mangled one are injected,
  and the journal answers a typed failure naming the offset instead of a
  silently truncated collection.

### Changed

- `zorphy` / `zorphy_annotation` move to `^3.6.0`.

## [8.0.0-dev.25] - 2026-12-11

### Changed

- **The descriptor's index declaration is zorphy's (#996, zorphy 3.5.0).**
  `ZorphyEntityDescriptor.indexes` now answers the declaration, so the kernel
  declares no sibling: `ZfaStoreIndex` is an alias of `ZorphyIndex`, the tuple
  helpers a store reads move to `ZfaStoreIndexTuple`, and `zfaStoreIndex` is the
  one constructor that refuses an empty field list and names the index after its
  joined pointers. `ZfaIndexedDescriptor` is gone with the opt-in it existed for
  — a descriptor that declares nothing answers an empty list, so the planner and
  the store read `indexes` directly instead of skipping a descriptor that never
  opted in.
- **A staged batch keeps the index handles it was staged with.** Operations are
  staged through a descriptor whose entity type is concrete but applied through
  the base one; rebuilding the handles at apply time widened the index's field
  accessors to `ZorphyEntityBase` and the runtime rejected the covariant read.
- `zorphy` and `zorphy_annotation` are pinned to `^3.5.0`, the line whose patch
  API the generated codecs call (`PatchValue.changedPaths`, #1001).

## [8.0.0-dev.24] - 2026-12-11

### Added

- **Staged store batches (#243).** `ZfaStoreAdapter.batch(...)` commits a set of writes as one change and answers the `ZfaStoreMutation` that lists them, so a consumer persists exactly the reported set.
- **Bounded, summarised queries (#237).** `ZfaQuery` can bound its result and answer an aggregate without materialising the set.
- **Reaction reporting (#257).** A failed reaction hop reports, retries and dead-letters through the WAL reaction store.
- **Cursor-based sync (#256).** Pulls cursor instead of re-reading, pushes carry an idempotency key, and both answer typed failures.
- **Two new failure kinds (#242).** `rateLimit` and `unauthenticated` join the boundary set with their own retry advice.

### Changed

- **No-op patches are not writes (#248).** An empty patch stages nothing, counts nothing and touches no scope; feature-state keys are canonical and the cache reads the context clock.
- **A parent suspends behind a parked child (#249).** Requeue jitter is platform-identical, so a replay decides the same way everywhere.
- `lib/src/testing/conformance/*` now runs against the kernel's own in-memory backends (17 tests), which is what turned 40 sweep survivors into assertions: a suite that ships to consumers had never been executed here.

## Unreleased

### Breaking

- **A principal-key wire is shaped by the descriptor's identity arity (#244).**
  A single-key descriptor wraps its key under the key field's name even when
  the value is a `Map`, so it persists `{"key": {...}}` where it used to
  persist `{"@key": {...}}`; the `@key` envelope is the composite shape only.
  Both shapes still DECODE on a single-key descriptor, and
  `zfaPrincipalKeyDigest` / `zfaPrincipalKeyWireDigest` normalize them onto one
  identity text, so a store bucket, an outbox index row or an entry id
  persisted before the upgrade addresses the same key after it.
- **`zfaDescriptorOutboxCodec` drops `keyFromWire` (#244).** The descriptor is
  the single source of the key codec: `decodeKey` delegates to
  `zfaDecodePrincipalKey`, which answers the entity's typed key `K`. A caller
  that passed `keyFromWire` for a richer key type no longer compiles; the
  descriptor's own `decodeKey` supplies that type now.
- **`ZfaClock` gains `sleep(Duration)` (#241).** The kernel clock seam now
  waits out a retry backoff: a real clock delays, and a `ZfaVirtualClock`
  advances simulated time instead. `ZfaClock` is exported from `runtime.dart`,
  so every external implementer must add the member (`Future.delayed` is the
  usual default). This lands on the `8.0.0-dev` line, where a breaking change
  is allowed.
- **`ZfaStoreAdapter` gained `batch(...)`, a breaking change for external
  implementers (#243).** Every implementer must now provide it: the staged
  `ZfaStoreBatch` commits as one change and answers the
  `ZfaStoreMutation` that lists every applied write. `ZfaStoreMutation`'s
  constructor takes that `entries` list (its `applied` is now a getter,
  `entries.length`) and keeps it unmodifiable, so a consumer persists exactly
  the reported set and cannot mutate it.
- **`ZfaClock` gains `sleep` (#242).** `ZfaClock` is an `abstract interface
  class`, so an external implementer must now provide `sleep` too; an
  implementation with nothing to wait on can answer `Future<void>.value()`.
  The retry layer waits through this seam instead of a bare timer, so a
  `ZfaVirtualClock` drives a backoff without waiting in real time. An
  extension method would not have kept the break avoidable: extensions are
  statically dispatched, so a virtual clock could no longer override the wait.
- **`ZfaStoreAdapter` gained `watchQuery(...)`, a breaking change for
  external implementers (#345).** A reactive view of a query with
  backpressure: while the subscription is paused every change collapses into
  one pending re-evaluation, a `debounce` folds a burst, and a re-evaluation
  equal to the last emission is dropped. The interface is an
  `abstract interface class`, so every implementer must provide it; an
  implementation with no reactive backing can answer `watch`'s stream for the
  query it builds.
- **`ZfaJournalSegment` gained `appendBytes`, `fsync` and `close` (#345).**
  The append channel keeps journaling O(n) instead of O(n²) by never reading
  the segment back; `ZfaWalJournal.flush` calls `fsync` before shutdown so an
  accepted record reaches durable media; `close` releases the handle. Every
  external segment must implement all three, and a segment that is already
  durable answers `fsync` with a no-op.
- **`ZfaStoreAdapter` gained `compareAndSet(...)`, a breaking change for
  external implementers (#374).** The kernel's atomic conditional write: the
  predicate sees the current value (`null` when the key is absent), the read,
  the check and the write run in one atomic section, and a `next` keyed
  elsewhere is refused with `store.cas.key` instead of written. The interface
  is an `abstract interface class`, so every implementer must provide it, and
  `ZfaStoreOp` gains a `compareAndSet` member (appended last so existing
  `values` indices stay stable). An unaddressable key answers
  `store.cas.unsupported`; a throwing predicate or `next` answers
  `store.cas.invalid`. A backend with no conditional write must still answer
  the documented `Result`, never throw.
- **`AsyncSliceWire.toWireWith` is retired (#367).** The generated
  `AsyncSlice.toWire(...)` now encodes the nested `failure` field through its
  wire codec (arrrrny/zorphy#1115, released in zorphy 3.9.2), so a failed
  slice's generated encode is decodable by `asyncSliceFromWire` and the
  hand-written codec-aware extension duplicated the generated wire contract.
  A `ZfaCodec` is now decode-side only (`asyncSliceFromWire`); for a `T` whose
  wire form is a map, `toWire(encodeT: ...)` still takes the element encoder.
  The 3.9.3 regeneration that landed this also changes consumer-visible wire
  shapes: `Duration` fields encode as integer microseconds and `Uri` fields as
  strings, and several public signatures move from
  `ZorphyEntityBase<dynamic>` to `ZorphyEntityBase<Object?>`.

### Changed

- **The SDK floor moves to `^3.14.0` (#428).** The committed
  `dependency_overrides` (`petitparser` 7.1.0 and `xml` 7.1.0) are retired:
  `xml` 7.2.0 and `petitparser` 7.3.0 require Dart 3.14, so the kernel now
  declares the floor its resolved graph actually needs. Consumers resolve the
  published `zuraffa*` packages with zero overrides again.

## 8.0.0-dev.23

- **`ZfaQuery` can bound and summarize its result (#237).** `limit` /
  `offset` window a query and `after` is a keyset cursor on its effective
  order, so rows upserted between pages cannot shift the window. A query
  that applies an order gets the principal key appended as the final
  tiebreaker (`sortKeys` names it), and a limited query keeps a bounded
  top-k instead of sorting every candidate. `firstOrNull`, `count` and
  `exists` answer without building an ordered result list, with
  `watchFirst` / `watchCount` / `watchExists` as their reactive forms; with
  an index plan they answer from the index's candidates.

- **A retryable durable task failure retries instead of compensating (#240).**
  `ZfaTaskRunner` re-publishes the task under a new lease when the failure is
  retryable, so a transient engine error no longer runs the compensation path
  and abandons the work. The fenced retry write is proven: `recordAttempt`
  refuses a write whose owner no longer holds the record, so the run fences
  itself from its own publish callback and asserts `task_lease_superseded`
  instead of parking a task under an owner that can never resume it. Coverage is
  3403/3403 (100%).
- **One value per drain, every conflict reported (#239).** `ZfaSyncOutbox.flush`
  answers `ZfaSyncTick{pushed, conflicts}`: the drain reports the conflicts it
  resolved beside the values it pushed, so a consumer reads one tick per flush
  and cannot mistake a conflicted entry for a delivered one. A conflict `Err`
  no longer retires the clean entries — the whole batch stays queued and the
  next flush re-resolves it, and a throwing `onConflict` listener no longer
  aborts the drain before the clean patches are pushed and retired.
- **`zfaMergeThreeWay` returns `Result<ZorphyPatch<T>, ConflictFailure>`
  (#232).** The only way the merge can fail is a divergence, so `resolve` cannot
  misreport a future failure as a conflict with an empty path list.
- **An index seam for `ZfaQuery` (#236).** A store declares the secondary index a
  query needs instead of scanning, so a filtered listing stays O(index) as the
  collection grows.
- Parity release for the `zorphy` 3.3.8 line: the existing
  `zorphy_annotation: ^3.3.7` / `zorphy: ^3.3.6` floors already admit it, so the
  constraint is unchanged.

## 8.0.0-dev.22

- **Sync conflict reporting (#231, #233).** `ZfaSyncWorker` no longer aborts the
  drain when a conflict strategy rejects an entry: it reports the conflict
  beside the drain and keeps the remaining outbox entries moving, so one
  `failOnConflict` listing no longer starves every other synced entity. The
  drain loop is bounded by an explicit flag rather than recursing, so a mutation
  of its exit condition fails a test instead of hanging the sweep.
- Parity release for `zorphy_annotation: ^3.3.7`.

## 8.0.0-dev.21

- Parity release: no kernel change. The `zorphy_annotation` floor moves to
  `^3.3.6`, which carries the intent-descriptor fix in `zorphy` 3.3.6 — a
  generic intent leaf's descriptor now fails closed with an `UnsupportedError`
  naming the call to make, instead of emitting a `fromWire(raw)` call the
  compiler rejects because the static takes one decoder per type parameter.

## 8.0.0-dev.20

- Parity release: no kernel change. `zuraffa_codegen 8.0.0-dev.18` emits the
  facade's `lib/src/version.dart` instead of leaving it hand-written, so the
  emitted file set grows by one and both Layer 3 facades re-emit at this
  version.

## [8.0.0-dev.19] - 2026-12-10

### Added

- **`ZfaStore.decode` can request `ZorphyWireMode.strict` (`#223`).** A
  persistence adapter holding a stored row passes `strict` so contract drift in
  the wire is rejected at the boundary instead of silently tolerated; the
  tolerant transport default is unchanged.

## [8.0.0-dev.18] - 2026-12-10

### Changed

- **`zorphy` / `zorphy_annotation` floor is `^3.3.4`.** 3.3.4 publishes the
  `ZorphyScalarKeyAccess` source-compatibility shim, which puts
  `principalKeyField` / `principalKeyOf` on `ZorphyEntityDescriptor` — the same
  on-type this package extends for its derived key. Two extensions contributing
  the same member to one on-type make every call site ambiguous, and resolving
  core against 3.3.4 produced exactly that: 17
  `ambiguous_extension_member_access` errors.
- **`ZfaDescriptorPrincipalKey` members are now `zfaPrincipalKeyField` /
  `zfaPrincipalKeyOf`.** Core cannot adopt the shim's members instead: the shim
  THROWS `UnsupportedError` on a composite identity, while this package's store
  is composite-safe by design (it answers the ordered components map). The
  distinct names keep both properties. This is a breaking rename for any caller
  that reached the old members through the base interface.

### Added

- **Durable-task kernel seams for declared tasks** (`#216`): the child-task id,
  key and lease guards (`#221`), extracted from the review of `#220`.

### Fixed

- Generated `*.zorphy.dart` parts are gated against the generator, so a part
  that drifts from what the pinned CLI would emit fails CI instead of landing.
- The 19 descriptor doubles in the suite implement the base's defaulted
  `fromWire(..., {ZorphyWireMode mode})`; they declared the one-argument form
  and stopped compiling when the seam gained the mode.

## [8.0.0-dev.17] - 2026-12-10

### Changed

- **`zuraffa_mutation_gate` 0.10.0.** `--command-timeout SECONDS`, with
  `MUTATION_COMMAND_TIMEOUT` as the fallback, bounds each mutant's test command
  in the manifest a run emits. The scope manifest keeps its own value by
  default, so nothing changes unless a caller asks; the gate adapter now
  forwards the flag.
- **`zuraffa_ci` 0.3.0** is the local runner: `--mutation` runs the whole
  mutation chain and grades it, `--parallel N` runs jobs concurrently with a
  `git worktree` per job, `--optimal` derives the parallelism from this machine,
  and `--timeout` bounds a step.

### Fixed

- **The queue janitor's schedule was invalid.** `cron: '13 3,15 * * * *'` has six
  fields and GitHub takes five, so the workflow never scheduled and every push
  created a run named after the file path that failed with no job. The one job
  whose purpose is to free starved concurrency slots had itself been starved.
  `test/release/workflow_cron_test.dart` now fails on any cron that is not five
  fields, naming the file, line and expression.

## 8.0.0-dev.16

### Dependencies

- **The shared mutation gate comes back from pub.dev.** `zuraffa_mutation_gate`
  is `^0.9.0` and the temporary `pubspec_overrides.yaml` git pin (0.7.0 at
  `4c01de0c`) is deleted — that file existed only because a per-day publish limit
  held 0.7.0 back, and its own comment named deletion as the release's last step.
  CI now resolves the same gate code from the registry that consumers do.
- **`zorphy_annotation` floor moves to `^3.3.2`,** matching what the workspace
  resolves and what `zorphy` 3.3.2 publishes.


### Breaking

- **`ZfaLayerSpec.capabilities` is a `List<ZfaCapabilityDescriptor>` (ZFC3-C6,
  #195) — a wire break.** A spec could name exactly one capability, so a host
  exposing several had no way to say so. Old → new:
  `capabilities: ZfaCapabilityDescriptor.clock` →
  `capabilities: <ZfaCapabilityDescriptor>[ZfaCapabilityDescriptor.clock]`.
  The list is canonical (`ZfaCapabilityDescriptor` declaration order, no
  duplicates); compare two specs' capabilities as sets with `.toSet()`. It is a
  list and not a set because zorphy's boundary emitter has no `Set` wire bucket
  (a `Set<T>` field falls through to the scalar is-test and cannot cross JSON),
  so the generated codec writes the capability names and reads them back
  element-wise. A payload persisted by an older host carries a bare enum name
  and fails to decode: map it to a one-element list on the reader's side of the
  boundary. The same change adds `idempotencyOwner`, `scheduler` and
  `keyValueStore` to `ZfaCapabilityDescriptor`, and the matching
  `IdempotencyOwnerService`, `SchedulerService` and `KeyValueStore` ports to
  `lib/src/runtime/service/zfa_services.dart`.

- **The bootstrap path carries policies, not `bool` flags (ZFC-D1, #154).**
  The composition root is a service like any other, and a behavioural `bool` on
  it is what ZFA007 forbids everywhere else. Old → new:

  | member | before | now |
  | --- | --- | --- |
  | `ZfaDiBootstrapDescriptor` | `bool eagerSingletons` | `ZfaSingletonPolicy singletonPolicy`, plus `ZfaRecoveryPolicy recoveryPolicy` |
  | `ZfaSupervisor.registerUseCase` | `bool replaySafe = false` | no flag — the intent's own `replaySafe` decides |
  | `ZfaWalJournal.appendIntent` | `bool replaySafe = false` | no flag — read from the intent |

  `ZfaSingletonPolicy` (`eager()` / `lazy()`) and `ZfaRecoveryPolicy`
  (`recoverOnStartup()` / `deferRecovery()`) are sealed Zorphy unions: an
  exhaustive `switch` over them has no default arm, so a new policy cannot be
  added without every consumer revisiting its decision. `ZfaTaskRecoveryOutcome`
  is the typed per-task row the generated bootstrap reports into, replacing the
  untyped `Map<String, Result<Object?, AppFailure>>` bag.

  Replay safety is now derived from the intent archetype through
  `ZfaReplayDeclaringIntent.replaySafeOf`: an intent whose archetype says
  `replaySafe: false` can no longer be registered as replay-safe, because there
  is no flag left to set. `test/release/no_bool_policy_parameter_test.dart`
  fails closed on a `bool` policy creeping back onto the bootstrap path.

- **The bootstrap descriptor's wire shape changed with it (ZFC-D1, #154) — a
  wire break, not only an API one.** `ZfaDiBootstrapDescriptor.fromWire` now
  requires `singletonPolicy` and `recoveryPolicy` and no longer reads
  `eagerSingletons`, so a payload persisted or exchanged by an older host
  (`{entrypoint, eagerSingletons}`) fails to decode (`BoundaryErr` on the
  missing fields), and a payload written now does not decode on an older host.
  The generated codec's `schemaVersion` stays `1`, so the boundary is not
  guarded by a version. No tolerant legacy decode ships here: the descriptor
  nests inside `ZfaLayerSpec.fromWire`, whose generated codec decodes it, so a
  hand-written wrapper could only reach the top-level decode. A peer that
  persists or exchanges descriptors across a version boundary maps
  `eagerSingletons: true` → `ZfaSingletonPolicy.eager()`, `false` →
  `ZfaSingletonPolicy.lazy()`, and an absent recovery decision →
  `ZfaRecoveryPolicy.recoverOnStartup()`, on its side of the boundary.

- **The task record's wire format gained the lease fields** (`ownerId`,
  `leaseExpiresAtMillis`), so a row persisted by an earlier release no longer
  decodes through the generated `fromWire`: both are required, and a missing
  key is a `BoundaryErr` that makes every in-flight task unrecoverable after an
  upgrade. A `ZfaTaskStorage` backend decodes a stored row through
  `zfaDecodeTaskRecord`, which reads the absent owner as `''` and the absent
  lease as `0` (expired) — what the record meant before the lease existed.

## 8.0.0-dev.14

- Parity release: no kernel change. `zuraffa_codegen 8.0.0-dev.14` makes the
  capability axis load-bearing and carries the `PersistentStoreRows`
  persistence change, and the emitted Layer 3 facades pin the kernel they were
  read from — so the trio moves together and `zuraffa` / `zuraffa_flutter`
  re-emit at this version.

## 8.0.0-dev.13

### Breaking

- **The storage seams are async and record-based.** `8.0.0-dev.7` replaced the
  synchronous, map-shaped seams that `8.0.0-dev.6` published, and that change
  went out without a note — a backend implemented against dev.6 stops compiling
  against dev.7 and later. Old → new:

  | seam | `8.0.0-dev.6` | now |
  | --- | --- | --- |
  | `ZfaJournalStorage` | `ZfaWalRecord? read(int)`, `void append`, `void write`, `List readAll()`, `List readPending()` | `Future<List<ZfaWalRecord>> readUncommitted()`, `Future<void> append`, `Future<void> markCommitted(recordId, {commitMetadata})`, `Future<List<ZfaWalRecord>> readAll()`, `Future<int> maxSequence()`, `compactThrough(int)` |
  | `ZfaOutboxStorage` | `Map<K, ZorphyPatch<T>> readPending()`, `writePending`, `readTombstones`, `writeTombstones` | `Future<List<ZfaOutboxEntry>> readPending()`, `enqueue`, `markDelivered`, `replacePending`, `compactDelivered` |

  A JSONL/SQLite backend cannot be synchronous, so the direction is deliberate;
  only the announcement was missing. No migration shim is provided — no consumer
  outside this fleet ever adopted the dev.6 shape.



- **`ZfaSyncWorker` drives the sync outbox drain** (#110, ZFC-013): a `tick()`
  that drains once, a `scheduledTick()` that waits the cadence on
  `ClockService`, and a `ZfaSyncDrainPolicy` (`manual`, `onEnqueue`,
  `interval`) that decides when. `onEnqueue` really drains on the enqueue
  event — the worker subscribes through `ZfaSyncOutbox.onEnqueued` — and an
  idle queue no longer pays for a backend round trip.
  `ZfaSyncDrainPolicy.interval` gained `maxRetryDelay` to cap the persisted
  linear backoff.
- **The outbox entry's wire format gained three retry-state fields**
  (`attemptCount`, `nextRetryAtMillis`, `lastError`), so a row persisted by an
  earlier release no longer decodes through the generated `fromWire`:
  `attemptCount` is required, and a missing key is a `BoundaryErr` that takes
  the queued local patches with it. A `ZfaOutboxStorage` backend decodes a
  stored row through `zfaDecodeOutboxEntry`, which reads the absent count as
  `0` — a row that records no attempts is due immediately, not invalid.
- **SDK floor raised from `^3.8.0` to `^3.13.0`** (#107): the program decision
  is Dart 3.13, so the declared floor now matches it. This drops the
  `3.8.0`–`3.12.x` range — the published `8.0.0-dev.N` line will no longer
  resolve on those SDKs. The cost is contained: this package publishes only on
  the prerelease `8.0.0-dev.N` line, version-locked with `zuraffa` /
  `zuraffa_codegen`, and the fleet pins Dart 3.14.0. No runtime behavior
  changes.

## 8.0.0-dev.12


- **`ZfaRoute` accepts the call shape every generated route makes.** The kernel
  decorator took one positional argument and had no `name` field, while
  `RoutePlugin` emits `ZfaRoute(path: path, name: name, middleware: [...])` — so
  every generated `<View>Route` definition in the fleet was uncompilable
  (arrrrny/zuraffa_codegen#184). The decorator now takes `path` named, an
  optional `name`, and `middleware` as the guard *types* the generated router
  constructs. `zuraffa_codegen` gained a compiles-clean gate that emits the route
  surface into a real package, analyzes it, and probes the kernel annotation
  with that exact call, so the two cannot drift again.
- **A decorator cannot be a `@ZorphyValue`.** A Dart annotation must be a
  const-constructible invocation, and every zorphy-generated concrete class ships
  a non-const constructor because it normalizes its collection fields. That
  const-ness is why `ZfaRoute` stays hand-written in Layer 1 (a single owner: the
  pre-v8 duplicate in `zuraffa` predates the carve-out).

## 8.0.0-dev.11


- **The mutation sweep is partitioned by measured mutant mass, on both
  triggers.** Splitting the scope by file count gave one shard the whale and its
  siblings the crumbs, so the slowest shard set the wall clock; post-merge, a
  push to master ran ONE full-scope sweep on a single runner. A plan job now
  measures the census (`--measure-weights`, a sweep with a no-op test command),
  the shards partition by that table (`--weights`), and each shard logs its mass
  with `--emit-shard-plan`. `ci.yaml` and `dart.yml` both carry the plan → 12
  shards → gate shape.
- `zuraffa_mutation_gate` moves to `^0.5.0` for the census and plan modes, and
  the `zorphy` / `zorphy_annotation` floor moves to `^3.3.1` for the adapter
  parity that release carries.
- **This changelog is back in release order.** `8.0.0-dev.9` had been prepended
  above the newer entries, so the file read oldest-first from `## 8.0.0-dev.9`
  downward while `Unreleased` sat in the middle. Now: `Unreleased`, then the
  dev line newest-first.

## 8.0.0-dev.10


- **Every hand-written value object became a Zorphy archetype.** A class whose
  entire content is fields plus a hand-written `==`, `hashCode` and `toString`
  is generator work wearing a human's handwriting, so the generator owns it: the
  Layer 3 structural descriptors (`ZfaDiBootstrapDescriptor`,
  `ZfaTestingContract`, `ZfaWidgetBridgeDescriptor`, `ZfaLayerSpec`), the
  proof-layer rows and reports (`ZfaFuzzCase`/`Outcome`/`Rejection`/`Report`,
  `ZfaMutantRow`, `ZfaProofReport`, `ZfaProofSuiteReport`, `ZfaDiffRow`,
  `ZfaDiffReport`, `ZfaLeakReport`) and `ZfaPoolStats` are now `@ZorphyValue()`
  archetypes. Each emits its part, its lenses, `copyWith`, its wire codec, its
  mock seeder and a contract suite under `test/contracts/`. Call sites move to
  `X.fromTrusted(...)`; the generated constructor is not const when the value
  holds a `List`, and the entity emitter does not propagate field defaults, so
  defaults are now named explicitly at every call site.
- **Derived verdicts moved out of the archetypes.** A getter inside an archetype
  is read as a field, so the arithmetic that derives a verdict (`cleanCases`,
  `score`, `certified`, `parity`, …) is unchanged in behavior but lives in a
  same-library `extension` on the generated type.
- **The merge gate is an adapter over `zuraffa_mutation_gate`.** The 325-line
  fork of zorphy's gate — its own scope parsing, shard partition, completeness
  pass and report grading — is now a thin adapter, with this repo's
  configuration (manifest, report pair, generated-part exemptions) in the
  adapter. The report PAIR stays mandatory and a missing manifest stays exit 2.
- **Dependency floor raised to `zorphy` / `zorphy_annotation` `^3.3.0`.**

## 8.0.0-dev.9


- **Zorphy 3.1.0 bump**: `zorphy` and `zorphy_annotation` constraints raised
  from `^3.0.3` to `^3.1.0` (#107, PR #120). Required by `zuraffa_codegen`'s
  upgrade to the same floor.
- **Format fix**: `dart format` applied across all 134 files (36 changed),
  resolving the CI format gate failure on the PR.

## 8.0.0-dev.8


- **Release hygiene since `8.0.0-dev.7`**: the post-bump review fixes from the
  dev.7 release PR (#104) — merge-artifact resolution (layer-spec factory
  conflict, duplicate virtual clock, orphaned surface-test blocks), the example
  rewritten against the #79 async API, and branch-side gate alignment with the
  #81 effect-domain contract — plus the `ZfaIdempotencyRecord` equality matrix
  test (#111, shard-0 mutation gate). No new runtime behavior.
- **Re-affirms the durable-substrate contract deltas** (#76, PR #96 — `Result`
  helpers, the `ZfaWalRecord` codec, `ZfaOutboxEntry`, the sealed-union
  variants, and the row-6 `ZfaPersistenceDescriptor` union). These have shipped
  since `8.0.0-dev.7`; this release exists so consumers awaiting a fresh core
  release can proceed.

## 8.0.0-dev.7


- **The durable task engine ships** (#79, re-landing the content orphaned by
  #92's stale-base merge): `ZfaTask`/`ZfaTaskRunner`/`ZfaTaskRegistry` with
  declarative phase graphs, checkpointing and reverse compensation
  (`ZfaDurableUseCase`), `ZfaMemo`, `ZfaTaskStorage`/`ZfaTaskCheckpoint`
  (Zorphy archetypes), and the `ZfaSupervisor` crash-recovery loop relocated to
  `durable/supervisor/`.
- **The lease-based idempotency store is the canonical #80 implementation**
  (action plans 2–3): `executeOnce` with owner fencing, strict `>` lease
  expiry, permanent crash-fencing for `ZfaReplayPolicy.unsafe`, cached-failure
  replay through the Zorphy `AppFailure` codec, and `compactExpired`/`compactOlderThan`.
- **`ZfaContextAbortedException` + the kernel clock** join the runtime
  contract: a cooperative abort wraps the typed failure it selected, and every
  kernel time read goes through the injectable `ZfaClock`
  (`ZfaSystemClock`/`ZfaVirtualClock`).
- **Shared storage conformance suites** (`lib/testing.dart`, action plan 6,
  PR #103): `runTaskStorageConformanceSuite`,
  `runIdempotencyStorageConformanceSuite`, `runJournalStorageConformanceSuite`,
  `runOutboxStorageConformanceSuite` behind the `package:test`-free
  `ZfaConformanceHarness`.
- **`runtime/spec/zfa_layer_spec.dart` is the canonical layer-spec** (ctor
  defaults + body-factory workaround); the `runtime/layer/` copy is folded in.

## 8.0.0-dev.6


- **100% coverage gate restored on the durable substrate** (#94). The coverage
  gate now exempts generator-input `$`-archetype declaration lines — the zorphy
  3.0.3 emitter's input, never executed at runtime — narrowly and loudly, via
  `tool/exempt_generator_input.dart`: only `$`-prefixed declarations qualify,
  every exempted line is printed, and any other uncovered line still fails. The
  braceless-`$` fail-open and byte-idempotency gaps in the exemptor are closed.
- **Exactly-once idempotency + persistent journal/outbox** (#80, ZFC-023): the
  durable substrate gains a persistent WAL journal + supervisor and a sync
  outbox, with an idempotency entry/decision model covered end to end.
- **Effect-domain split of `lib/src/`** (#81, ZFC-024): `lib/src/` is split into
  `durable/` (persistent substrate) and `runtime/` (ephemeral execution tier),
  re-exported through `lib/durable.dart` / `lib/runtime.dart` and enforced by four
  fail-closed release gates (`durable_runtime_boundary_test`,
  `no_domain_nouns_test`, `dart_io_boundary_test`, `single_layer_spec_test`).
- **`ZfaUseCase.call` returns a `Result` and never throws the typed abort**
  (#73). A cancelled, expired or over-budget context — and any typed
  `AppFailure` raised inside `execute` — surface as an `Err`, so every caller
  gets the no-uncaught-throw guarantee without a hand-rolled `try/catch`.
  `execute` is unchanged (`Future<O>`); a *raw* error still escapes to the
  boundary (`ZfaController.dispatch`, the pipeline), which keeps normalizing it
  through `AppFailure.from`. The sync / stream / background siblings keep their
  throwing contracts.
- **`ZfaContext.throwIfCancelled()`** (#73) is the cooperative abort guard: it
  checks cancellation → deadline → budget in a fixed order and throws the
  matching `CancelledFailure` / `TimeoutFailure` / `PolicyDeniedFailure`.
  `throwIfDone()` remains as a `@Deprecated` alias. Migration guide:
  `docs/migration-v7-usecase-to-v8.md`.

## 8.0.0-dev.5


- Opens the `ZfaLink` contract for cross-library implementation (#105): the
  link factory in `zuraffa_codegen` emits transports that `implements ZfaLink`
  from a different library, which the former `sealed` declaration forbade. It is
  now an `abstract interface class` — external types implement the three members
  rather than inherit the kernel's private transport base, so the contract is
  implementable across a library boundary while the base plumbing stays closed.
- Adds `ZfaMisuseError` (#106): a typed `Exception` carrying a `message` and an
  actionable `fixHint`, the diagnostic a generated DI/bootstrap composition root
  throws on contract misuse instead of a raw exception (AGENTS rule 4).
- Together with the dev.4 descriptor + Capability Service vocabulary, this
  completes the published Layer 1 surface the Layer 2 self-host factories
  (`zuraffa_codegen` #104/#105/#106/#107/#110) consume.

## 8.0.0-dev.4


- Upgrades `zorphy`/`zorphy_annotation` to `^3.0.2` and retires the temporary
  git `dependency_overrides` (issue #44) now that the schemaVersion/migrateWire
  descriptor seam is published. All committed `*.zorphy.dart` parts regenerated
  against 3.0.2 (`schemaVersion` envelope + `migrateWire` upcast seam).
- Carries the ZFC-020 Layer 3 self-host descriptor vocabulary + Capability
  Service interfaces merged via #67.

## 8.0.0-dev.3


- Publishes from `master` on the lockstep `8.0.0-dev.N` line. Carries the
  merged `feat/issue-44` descriptor seam (wire `migrateWire` wrapped in
  try/catch at the decode seam) and the release-gate release tests
  (`dependency_boundary_test`, `wire_capability_matrix_test`).

## 8.0.0-dev.1


- Docs: comprehensive `README.md` — the kernel's surface (Result/AppFailure,
  use cases, signals, the normalized store, middleware, durability, proof
  harness), the CI constraints, and the fleet release process — with every code
  snippet verified against a running program.
- Example: runnable `example/` package that exercises the public surface end to
  end and asserts each outcome, plus `scripts/check_example.sh` as its gate.
- Release: add `LICENSE` (MIT), required before the package can be published.
  The `8.0.0-dev.N` carrier itself is cut by the fleet's mono-version publish
  scripts (`update_fleet.sh` / `publish_fleet.sh`), not by a hand version bump.

## 0.0.1


- Initial scaffold (pre-release line `8.0.0-dev.N` begins with the first published carrier).
