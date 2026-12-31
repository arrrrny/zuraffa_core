# Architecture — `zuraffa_core` (Zuraffa v8 Layer 1 Kernel)

This document seals the architectural boundaries and permanent design doctrines
of `zuraffa_core`, the hand-written runtime kernel of the Zuraffa v8 stack
(`arrrrny/zuraffa#2259`).

## 1. The Four-Tier Stack

| Layer | Packages | Authoring Model | Responsibility |
| --- | --- | --- | --- |
| **Layer 0** — Model & Wire Engine | `zorphy`, `zorphy_annotation`, `zorphy_migrator` | Hand-written generator + annotation runtime | `@ZorphyEntity`, `@ZorphyValue`, `@ZorphyUnion`, `@ZorphyState`, `@ZorphyIntent`, wire codecs (`toWire`/`fromWire`), patches, lenses, descriptors |
| **Layer 1** — Runtime Kernel | `zuraffa_core` | Hand-written (this repository) | Execution primitives (`Result`, `AppFailure`, `ZfaContext`, `ZfaUseCase`, `ZfaPipeline`, signals, `ZfaStore`, WAL/outbox/supervisor, `ZfaModule`, proof harness) |
| **Layer 2** — Architecture Generator | `zuraffa_codegen` | Hand-written `code_builder` emitters | Generates `zuraffa`, `zuraffa_flutter`, modules, capability ports, store-bound CRUD, and proof suites from Layer 1 descriptors |
| **Layer 3** — Generated Facades & Ecosystem | `zuraffa`, `zuraffa_flutter`, ecosystem plugins (`zuraffa_*`), apps | Generated facades + plugin adapters / app composition | Consumer barrels, Flutter bridges, federated platform drivers, and application composition roots |

Layer 1 runtime dependencies are strictly bounded to `zorphy_annotation`, `meta`,
and `logging`, with one recorded exception: the core DI/durable tier carries
`sqlite3` for the real Sqlite arm (zuraffa_core#591, zuraffa_codegen#1958/#1970)
— a platform-bound decision, not a silent widening (enforced by
`test/release/dependency_boundary_test.dart`).

## 2. Effect-Domain Layout

`lib/src/` is partitioned by effect domain with fail-closed release gates in
`test/release/`:

- `lib/src/runtime/` (exported via `lib/runtime.dart`): ephemeral execution
  primitives (`Result`, `AppFailure`, `ZfaContext`, `CancellationToken`,
  `ZfaUseCase` siblings, `ZfaPipeline`, `ZfaMiddleware`, signals,
  `ZfaSignalLeakDetector`, `ZfaReactionBus`, links, controllers, `ZfaRoute`).
- `lib/src/durable/` (exported via `lib/durable.dart`): persistent substrate
  (`ZfaStore`, `ZfaQuery`, `ZfaDocument`, `ZfaTypeRegistry`, `ZfaWalJournal`,
  `ZfaSupervisor`, `ZfaSyncOutbox`, `ZfaModule`, store cache, storage seams).
- `lib/src/testing/` (exported via `lib/testing.dart`): deterministic test and
  proof harness (`ZfaVirtualClock`, `ZfaBoundaryFuzzRunner`,
  `ZfaWorldDifferentialGate`, `MockScenarioPolicy`, storage conformance
  suites).
- `lib/zuraffa_core.dart`: allowlisted barrel re-exporting `runtime.dart` and
  `durable.dart` (pinned by `test/release/public_surface_test.dart`).

Dependency direction is strictly one-way: `durable/` may import `runtime/`,
while `runtime/` never imports `durable/` (`durable_runtime_boundary_test.dart`).
`dart:io` is restricted to the platform-bound core tiers
`lib/src/runtime/link/`, `lib/src/di/`, `lib/src/infrastructure/durable/` and
`lib/src/persistence/` (`dart_io_boundary_test.dart`; zuraffa_core#591/#604).

## 3. Permanent Doctrine: Closed `AppFailure` & Diagnostics Contract

`AppFailure` (`lib/src/runtime/failure/app_failure.dart`) is a sealed
`@ZorphyUnion` hierarchy whose variants are wire-safe, serializable values with
fixed per-variant `isRetryable` semantics.

### Binding Rules

1. **Closed transport vocabulary on `NetworkFailure`:**
   - `NetworkFailure` carries `message`, `traceId`, `isRetryable` (defaults to
     `true`; `AppFailure.network(...)` pins it, `NetworkFailure.fromTrusted`
     accepts `false` for non-retryable transports),
     `code`, `statusCode`, `retryAfter`, `requestUri`,
     `NetworkFailureReason? reason`, and `String? vendorCode`.
   - `NetworkFailureReason` (`dns`, `tls`, `connect`, `protocol`, `redirect`,
     `reset`, `offline`, `unknown`) provides the finite, exhaustive switch
     discriminator for retry policies, metrics, and UI branching.
   - `String? vendorCode` carries the transport or driver's native error code
     uniformly — both numeric codes (`'28'`, `'503'`, `'14'`) and symbolic codes
     (`'ECONNRESET'`, `'SQLITE_BUSY_SNAPSHOT'`, `'curl_28'`).
2. **No `Object? cause` on `AppFailure`:**
   - Raw exceptions are never attached to `AppFailure` and never cross isolate,
     persistence, or wire boundaries.
   - `AppFailure.from(error, stackTrace, classifier)` is the single
     boundary normalization seam (pass an ordered
     `ZfaChainedFailureClassifier` as `classifier`). It logs the original
     exception and `StackTrace` to `Logger('zuraffa_core.failure')` (consumed
     by structured logging / `ObservabilityModule`) and emits a wire-safe
     typed `AppFailure`.
   - Transport and platform adapters plug into normalization via composable
     `ZfaFailureClassifier` / `FailureClassifier` chains
     (`ZfaCallbackFailureClassifier`, `ZfaRuntimeTypeFailureClassifier`,
     `ZfaChainedFailureClassifier`) configured at the host/composition root —
     never carried on `ZfaContext`.
3. **No `Map<String, String> details` and no dual `int? driverCode`:**
   - An untyped `details` bag invites stringly-typed coupling
     (`details['curl_code']`) that erodes exhaustive switching on typed
     `AppFailure` variants (`TimeoutFailure`,
     `NetworkFailure(reason: NetworkFailureReason.tls)`).
   - A second nullable `int? driverCode` field duplicates `String? vendorCode`
     and forces consumers to inspect two slots for one vendor identity.
   - Rich diagnostic payloads belong in structured boundary logs and telemetry
     (`AppFailure.from` / `ObservabilityModule`), never in wire-carried failure
     values.

## 4. Permanent Doctrine: Two-Axis Execution Model (`ZfaUseCase` vs. Capability Ports)

Zuraffa v8 deliberately separates **replayable domain commands/queries** from
**reusable library/transport/platform capabilities** across two execution axes.
Both axes share `ZfaContext` (cancellation, deadlines, trace IDs, cost budgets)
and `Result<T, AppFailure>` (closed typed failures), without forcing libraries
into domain intent machinery they do not need.

### Axis 1 — Domain & Application Use Cases (`ZfaUseCase<I extends ZorphyIntentBase, O>`)

Reserved for domain and application commands and queries whose input is a
wire-safe, replayable, content-addressable `@ZorphyIntent` (`toWire()` and
`intentDigest()`):

- `ZfaUseCase<I extends ZorphyIntentBase, O>` -> `Future<Result<O, AppFailure>>`
- `ZfaSyncUseCase<I extends ZorphyIntentBase, O>` -> `O`
- `ZfaStreamUseCase<I extends ZorphyIntentBase, O>` -> `Stream<O>` (delivers
  unwrapped `AppFailure` on `onError` and closes on mid-stream abort)
- `ZfaBackgroundUseCase<I extends ZorphyIntentBase, O>` -> `Future<Result<void, AppFailure>>`

Because `I` is a `@ZorphyIntent`, these operations participate directly in
`ZfaSupervisor`, `ZfaWalJournal`, `ZfaController`, `ZfaPipeline`
(`DedupeMiddleware`, `RetryMiddleware`, `PolicyMiddleware`,
`TelemetryMiddleware`), `ZfaReactionBus`, and `ZfaStoreCacheMiddleware`.

### Axis 2 — Library Capability Ports (`*Service` / `*Port`)

Reusable libraries, transport drivers, and federated platform plugins
(`HttpTransport`, `SessionPort`, `WebViewPort`, `FilePickerPort`,
`PermissionsPort`, `IntentsPort`) expose plain Dart port interfaces:

- Accept typed value inputs plus a trailing `ZfaContext context` parameter.
- Return `Future<Result<T, AppFailure>>` (or `Stream<T>` delivering unwrapped
  `AppFailure` on `onError`).
- Carry zero `@ZorphyIntent` wrapper overhead.
- Wire dependencies via constructor injection and register with an application's
  bootstrap through `ZfaModule` (`registerDescriptors`, `configure`, `start`,
  `stop`), with zero `get_it` or `provider`.

See [`docs/migration-v7-usecase-to-v8.md`](docs/migration-v7-usecase-to-v8.md)
for concrete v7-to-v8 migration examples of both axes and `AppFailure` boundary
classification. Tooling reinforces this split in `zfa doctor` / `zfa migrate`
(`arrrrny/zuraffa_codegen#555`) by flagging library packages (packages without an
`app:` manifest) that subclass `ZfaUseCase` for transport or callback operations
and pointing them to `zfa make service` / Capability Ports.

## 5. Verification & Contributor Gates

Contributor invariants (zero `*Impl` identifiers, zero `StringBuffer`, ZFA010
zorphy archetypes, 100% line coverage, 100% mutation kill rate, and generated
`.zorphy.dart` byte-identity) are enforced automatically by CI and documented in
[`AGENTS.md`](AGENTS.md).
