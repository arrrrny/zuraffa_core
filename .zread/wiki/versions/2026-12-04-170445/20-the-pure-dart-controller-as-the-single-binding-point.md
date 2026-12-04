A Zuraffa feature has three things that must agree: the **normalized state** it owns, the **reactive graph** that observes it, and the **use case** that produces new values. If those three are wired together in a widget, a provider, or a generated app, the wiring drifts — one feature invents a local loading flag, another forgets to keep the last good value, a third lets a raw exception escape into the UI. `ZfaController<D, U>` (ZFC-015) exists to make that wiring happen in exactly one place, inside the hand-written kernel, where it is unit-tested, mutation-tested and pinned by the public-surface allowlist. This page dissects the controller's constructor contract, its dispatch lifecycle, its failure and stale-data semantics, and the boundaries it deliberately refuses to cross.

Sources: [zfa_controller.dart](lib/src/controller/zfa_controller.dart#L13-L33), [zuraffa_core.dart](lib/zuraffa_core.dart#L9-L38)

## Why One Binding Point, and What It Binds

The architectural claim is narrow and checkable: inside `lib/`, `zfa_controller.dart` is the **only** source file that composes a `ZfaFeatureState`, a `ZfaSignal` and a `ZfaUseCase` into a single object. Its import list is the whole dependency surface — `dart:async`, the annotation package, then context, failure, signals, state and use case — and nothing else. There is no store, no pipeline, no link, no Flutter and no codegen in that list, which is what "pure Dart" means here in practice: the type can be constructed, driven and asserted in a plain `dart test` process with no binding layer at all.

```mermaid
graph TB
    subgraph Generated["Generated layers (zuraffa / zuraffa_flutter)"]
        UI["Feature widgets &amp; providers"]
    end

    subgraph Kernel["zuraffa_core — hand-written kernel"]
        C["ZfaController&lt;D, U&gt;<br/>the single binding point"]
        S["ZfaFeatureState&lt;D&gt;<br/>normalized, key-addressed"]
        SIG["ZfaSignal&lt;AsyncSlice&lt;D&gt;&gt;<br/>owner-keyed status"]
        UC["U: ZfaUseCase&lt;ZorphyIntentBase, D&gt;"]
        DESC["ZorphyEntityDescriptor&lt;D&gt;<br/>authority on identity"]
    end

    UI -->|binds to| C
    C *-- S
    C *-- SIG
    C -->|dispatches intents through| UC
    S -.->|keys through| DESC
    SIG -.->|scoped to owner| UI
```

The two type parameters are the hinge. `D extends ZorphyEntityBase` is the entity the feature carries; `U extends ZfaUseCase<ZorphyIntentBase, D>` forces the use case's **output** to be that same entity, while leaving its **input** as the maximally general `ZorphyIntentBase`. That asymmetry is deliberate — any real, replay-safe intent can drive any controller, but the controller never has to know the concrete intent type, so no feature-specific intent leaks into the kernel's binding contract.

| Constructor argument | Type | Role |
| --- | --- | --- |
| `descriptor` | `ZorphyEntityDescriptor<D>` | The reflection-free authority on identity; the state reads every principal key through it. |
| `useCase` | `U extends ZfaUseCase<ZorphyIntentBase, D>` | The only producer of new `D` values; the controller holds no behaviour of its own. |
| `owner` | `Object` | GC root of the reactive island the status signal belongs to. |

Two private fields complete the object: the `ZfaFeatureState<D>` created fresh in the constructor, and the `ZfaSignal<AsyncSlice<D>>` seeded with `AsyncSlice<D>.idle()`. The signal is constructed with the caller's `owner`, so the controller does not own its own observers — when the owner is collected, the `Expando`-keyed owner state and the whole island of nodes become unreachable together.

Sources: [zfa_controller.dart](lib/src/controller/zfa_controller.dart#L1-L56), [zfa_feature_state.dart](lib/src/state/zfa_feature_state.dart#L17-L27), [zfa_signals.dart](lib/src/signals/zfa_signals.dart#L29-L47), [zfa_signals.dart](lib/src/signals/zfa_signals.dart#L127-L158)

## The Dispatch Lifecycle

`dispatch(intent, ctx)` is a fixed template with three observable phases, and the ordering of the first phase is the part callers notice. The status signal is assigned `AsyncSlice<D>.loading()` **synchronously, before the first `await`**, so a caller that has not yet awaited the returned future already observes the in-flight state. Only then does the controller `await` the bound use case, which in turn runs the cooperative cancellation checkpoint (`ctx.throwIfDone()`) before its own `execute` body — meaning a context that is already cancelled, expired or over budget unwinds as a typed `AppFailure` and never reaches the feature's operation body.

```mermaid
flowchart TD
    A["dispatch(intent, ctx)"] --> B["_status.value = AsyncSlice.loading()<br/>(synchronous, before first await)"]
    B --> C["await _useCase.call(intent, ctx)"]
    C --> D{"outcome"}
    D -->|value D| E["slice = AsyncSlice.ready(data, isRefreshing: false)"]
    E --> F["_state.put(data, slice)<br/>keyed by principal key"]
    F --> G["_lastData = data; _status.value = slice"]
    G --> H["Result.ok(data)"]
    D -->|AppFailure| I["_fail(failure)"]
    D -->|raw Object error| J["AppFailure.from(error, st)"]
    J --> I
    I --> K["slice = AsyncSlice.failed(failure, staleData: _lastData)"]
    K --> L["_status.value = slice; Result.err(failure)"]
```

On success the produced entity is stored under its principal key as a `Ready` slice with `isRefreshing: false`, mirrored onto the status signal, and returned as `Result.ok`. On failure **no entity is stored** — the state is left exactly as it was — and the status becomes a `Failed` slice carrying the normalized failure plus the last good value as `staleData` when one exists. Both arms return a `Result`; neither rethrows.

| Phase | Observable effect | Ordering guarantee |
| --- | --- | --- |
| Enter | `status.value == AsyncSliceLoading` | Visible before the returned future is awaited. |
| Success | `state.get(key) == AsyncSliceReady`, `status` mirrors it, `Ok(data)` returned | State write precedes the signal write. |
| Typed failure | `status.value == AsyncSliceFailed`, state untouched, `Err(failure)` returned | No partial state mutation. |
| Raw error | Normalized via `AppFailure.from`, then the typed-failure path | Nothing raw crosses the boundary. |

Sources: [zfa_controller.dart](lib/src/controller/zfa_controller.dart#L58-L95), [zfa_usecase.dart](lib/src/usecase/zfa_usecase.dart#L24-L36), [zfa_context.dart](lib/src/context/zfa_context.dart#L81-L89), [zfa_controller_test.dart](test/unit/controller/zfa_controller_test.dart#L82-L115)

## Failure Normalization and the Stale-Data Contract

The controller's `catch` clauses are the reason AGENTS.md rule 4 ("typed failures only") holds at the feature layer. A typed `AppFailure` is passed through unchanged; **anything else** — a `TypeError` from a mismatched intent, a stray `StateError`, a `TimeoutException` — is converted by `AppFailure.from`, which is idempotent for existing failures, maps `TimeoutException` to a retryable `TimeoutFailure`, and maps everything else to a non-retryable `UnexpectedFailure` while logging the original error and stack trace through a structured logger rather than across a wire.

| Escaping error | Normalized variant | Retryable | Stored in state? |
| --- | --- | --- | --- |
| `AppFailure` (any variant) | unchanged | per variant | no |
| `TimeoutException` | `TimeoutFailure` | yes | no |
| `FormatException` / `StateError` / other | `UnexpectedFailure` | no | no |

The stale-data rule is what makes a failed refresh survivable rather than destructive: a feature that has already loaded a value keeps rendering it, because `_fail` reads the controller's `_lastData` into `AsyncSliceFailed.staleData` instead of blanking the view. One precision note worth internalizing — `_lastData` is a **single controller-level slot**, not a per-key map, even though `_state` holds one slice per principal key. A controller that dispatches intents for *different* entities therefore reports the most recent successful value across all keys as `staleData`, not necessarily the previous value of the key that just failed. Single-entity-per-controller features (the intended shape) never see the difference; multi-entity controllers should treat `staleData` as "last good value this controller produced."

Sources: [zfa_controller.dart](lib/src/controller/zfa_controller.dart#L48-L95), [app_failure.dart](lib/src/failure/app_failure.dart#L120-L144), [cancellation_token.dart](lib/src/context/cancellation_token.dart#L91-L100), [zfa_controller_test.dart](test/unit/controller/zfa_controller_test.dart#L145-L200)

## What the Reactive Consumer Actually Sees

Because the status payload is an `AsyncSlice` — a `sealed` value type with value equality — the signal's assignment semantics matter. `ZfaSignal.value` is a no-op when the new value compares `==` to the current one, so a dispatch that produces a bit-identical `Ready` slice after an identical `Loading` slice still notifies twice (the loading state differs), while two consecutive failures with the same failure and the same `staleData` collapse into a single notification. Consumers written against the graph get this for free: a `ZfaComputed` that reads `controller.status.value` re-subscribes on every recompute and recomputes lazily on the next read after a change, and a `ZfaEffect` re-runs once per flush, with several writes inside a `zfaBatch` collapsing into one run.

```mermaid
sequenceDiagram
    participant Caller
    participant Ctrl as ZfaController
    participant UC as Use case
    participant SIG as ZfaSignal (owner-scoped)
    participant FX as ZfaEffect / ZfaComputed

    Caller->>Ctrl: dispatch(intent, ctx)
    Ctrl->>SIG: value = Loading (sync)
    SIG-->>FX: schedule (owner island)
    Ctrl->>UC: await call(intent, ctx)
    UC-->>Ctrl: D or AppFailure
    alt success
        Ctrl->>Ctrl: state.put(data, Ready)
        Ctrl->>SIG: value = Ready
    else failure
        Ctrl->>SIG: value = Failed(failure, staleData)
    end
    SIG-->>FX: schedule
    Ctrl-->>Caller: Result (never a raw throw)
```

Sources: [zfa_signals.dart](lib/src/signals/zfa_signals.dart#L139-L199), [zfa_signals.dart](lib/src/signals/zfa_signals.dart#L201-L226), [async_slice.dart](lib/src/state/async_slice.dart#L25-L57), [zfa_controller.dart](lib/src/controller/zfa_controller.dart#L76-L89)

## The Boundaries It Refuses to Cross

The controller's thinness is a design constraint, not an omission, and the table below is the practical guide to where a concern belongs instead. Anything that wraps *behaviour* belongs in the [typed middleware onion](21-the-typed-middleware-onion-and-deterministic-composition); anything that persists belongs in the [normalized store](16-normalization-reactive-revisions-immutable-queries-and-documents); anything that ships a change belongs in the [sync outbox](26-offline-first-sync-outbox-and-three-way-patch-merging) or a [link transport](27-full-duplex-patch-streaming-over-link-transports).

| Concern | In the controller? | Where it lives instead |
| --- | --- | --- |
| Cancellation / deadline / budget checkpoint | No — inherited from `ZfaUseCase.call` | [Hierarchical ZfaContext and Cooperative Cancellation Checkpoints](9-hierarchical-zfacontext-and-cooperative-cancellation-checkpoints) |
| Cross-cutting behaviour (policy, retry, telemetry, dedupe) | No | [Built-In Layers: Policy, Retry, Telemetry and Dedupe](22-built-in-layers-policy-retry-telemetry-and-dedupe) |
| Persistence, seeding, cache reads | No — the controller never imports the store | [Store Adapters, Deterministic Seeding and Fault Injection](17-store-adapters-deterministic-seeding-and-fault-injection) |
| Patch accumulation and wire encoding | No — `PatchDraft` and `asyncSliceFromWire` are standalone values | [Async Slice Wire Codecs and Typed Boundary Decoding](19-async-slice-wire-codecs-and-typed-boundary-decoding) |
| Widget binding, rendering, codegen | No — zero Flutter, zero runtime emission | [The Versioned Plugin Contract and Its Pinned ABI](30-the-versioned-plugin-contract-and-its-pinned-abi) |

Sources: [zfa_controller.dart](lib/src/controller/zfa_controller.dart#L1-L11), [AGENTS.md](AGENTS.md#L8-L15), [zfa_plugin_contract.dart](lib/src/plugin/zfa_plugin_contract.dart#L1-L20)

## How the Kernel Proves It

Three independent gates cover this file, which is why a change to the dispatch template cannot land quietly. The unit suite drives five scenarios through real use-case doubles — a succeeding case, a typed `AppFailure`, a raw `StateError`, and a flaky case that succeeds once then fails to prove stale-data preservation — plus the synchronous-loading assertion that reads `status.value` before awaiting the future. The release surface test constructs a controller and asserts both `state` and `status` types, so removing or renaming the export fails a release-level test rather than a compile error in a generated app. And `mutation-scope.xml` lists `lib/src/controller/zfa_controller.dart` explicitly, so the mutation sweep regenerates and requires every mutant in the dispatch template to be killed.

| Gate | What it pins | Location |
| --- | --- | --- |
| Unit suite | Idle → Loading (sync) → Ready/Failed, raw-error normalization, stale data | `test/unit/controller/zfa_controller_test.dart` |
| Public surface allowlist | `ZfaController`, `state`, `status` remain exported and typed | `test/release/public_surface_test.dart` |
| Mutation sweep | Every mutant in the controller source is killed | `mutation-scope.xml` |
| Self-checking example | Section 9 asserts idle-before-dispatch and `Ok` after dispatch | `example/bin/zuraffa_core_example.dart` |

Sources: [zfa_controller_test.dart](test/unit/controller/zfa_controller_test.dart#L7-L202), [public_surface_test.dart](test/release/public_surface_test.dart#L92-L101), [mutation-scope.xml](mutation-scope.xml#L28-L28), [zuraffa_core_example.dart](example/bin/zuraffa_core_example.dart#L38-L46), [zuraffa_core_example.dart](example/bin/zuraffa_core_example.dart#L807-L829)

## Where to Go Next

The controller is the consumer end of two pages you have already met: the slice lifecycle it drives is specified in [Feature State, Patch Drafts and the Async Slice Lifecycle](18-feature-state-patch-drafts-and-the-async-slice-lifecycle), and the use case it delegates to — including the cancellation checkpoint it inherits for free — is specified in [Use Case Templates: Sync, Async, Stream and Background](11-use-case-templates-sync-async-stream-and-background). From here the natural continuation is outward along the call stack: [The Typed Middleware Onion and Deterministic Composition](21-the-typed-middleware-onion-and-deterministic-composition) wraps the same use-case outcome with cross-cutting behaviour, while [The Owner-Keyed Reactive Graph: Signal, Computed and Effect](13-the-owner-keyed-reactive-graph-signal-computed-and-effect) explains the island the status signal lives in and why the owner, not the controller, is its GC root.