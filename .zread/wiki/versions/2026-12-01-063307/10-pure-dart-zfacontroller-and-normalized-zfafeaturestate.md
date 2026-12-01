The `ZfaController` is the kernel's single binding point between a feature's **normalized state** and the **owner-keyed reactive graph**. It is deliberately thin: it owns a `ZfaFeatureState`, publishes an `AsyncSlice` status signal that mirrors the lifecycle of the last dispatch, and routes every state transition through a use case — holding no behaviour of its own beyond that transition template. This page dissects the controller's dispatch lifecycle, the normalization guarantees of `ZfaFeatureState`, and the failure/stale-data semantics that make the pair safe for offline-first features. Both types are pure Dart: they import no Flutter and emit no code, so they are fully unit- and mutation-testable inside the hand-written kernel.

Sources: [zfa_controller.dart](../../../../lib/src/controller/zfa_controller.dart#L13-L33), [zuraffa_core.dart](../../../../lib/zuraffa_core.dart#L1-L7)

## The Binding Contract: Two Generic Parameters and Three Injected Collaborators

`ZfaController` is a `final class` parameterized over two types — the entity `D` the feature carries, and the use case `U` that produces it — and constructed from three required collaborators. The type bound `U extends ZfaUseCase<ZorphyIntentBase, D>` is the architectural hinge: it lets *any* real intent drive the controller while the controller itself stays agnostic of the concrete intent type, and it fixes the output type to the same entity `D` the state stores. The constructor takes a `ZorphyEntityDescriptor<D>` (the reflection-free authority on identity, per AGENTS.md rule 1), the `useCase`, and an `owner` object that scopes the reactive signal.

The following diagram shows how the controller wires its collaborators together at construction time. Read it as a composition graph: the descriptor flows into the state, the owner scopes the status signal, and the use case is held for dispatch.

```mermaid
graph TD
    D["ZorphyEntityDescriptor&lt;D&gt;"] -->|keys by principal key| S["ZfaFeatureState&lt;D&gt;"]
    UC["U: ZfaUseCase&lt;ZorphyIntentBase, D&gt;"] --> C["ZfaController&lt;D, U&gt;"]
    D --> C
    O["owner: Object"] -->|scopes| SIG["ZfaSignal&lt;AsyncSlice&lt;D&gt;&gt;"]
    C --> S
    C --> SIG
    C --> UC
    SIG -->|initial value| IDLE["AsyncSliceIdle"]
```

The constructor eagerly builds a fresh `ZfaFeatureState<D>` keyed through the descriptor and a `ZfaSignal<AsyncSlice<D>>` seeded with `AsyncSlice.idle()`, so a freshly-built controller already exposes an empty state and an idle status before any dispatch occurs. Two getters — `state` and `status` — expose these collaborators read-only, and the descriptor is reachable through `state.descriptor`, letting callers confirm the identity authority the controller keys through.

Sources: [zfa_controller.dart](../../../../lib/src/controller/zfa_controller.dart#L30-L56), [zfa_controller_test.dart](../../../../test/unit/controller/zfa_controller_test.dart#L69-L80)

## The Dispatch Lifecycle: A Synchronous Loading Transition, Then a Typed Outcome

`dispatch` is the controller's only behavioural surface, and its ordering is precise. It sets the status signal to `AsyncSlice.loading()` **synchronously, before the first `await`**, so a caller observes the in-flight state immediately after invoking dispatch — a property the test suite pins by inspecting `status.value` before the returned future resolves. It then awaits the bound use case, and on success builds an `AsyncSlice.ready` (with `isRefreshing: false`), stores the entity in the state under its principal key, records it as the last good value, and mirrors the ready slice onto the status signal.

The lifecycle below traces a single dispatch from intent to terminal status. The two failure branches converge on the same `_fail` path, which is what guarantees the controller never rethrows.

```mermaid
stateDiagram-v2
    [*] --> Loading: dispatch() sets status (sync)
    Loading --> Ready: use case returns D
    Loading --> Failed: on AppFailure
    Loading --> Failed: on Object (normalized via AppFailure.from)
    Ready --> [*]: Result.ok + state.put + status mirror
    Failed --> [*]: Result.err + status carries staleData?
```

The failure handling is where the "typed failures only" rule (AGENTS.md rule 4) becomes concrete. A caught `AppFailure` is passed straight to `_fail`, while **any other raw error** — a mismatched intent's `TypeError`, a stray `StateError` — is normalized through `AppFailure.from` at the boundary before reaching `_fail`. Either way `dispatch` returns a `Result<D, AppFailure>` and never rethrows a raw exception across the boundary.

| Phase | Status signal value | State mutation | Return value |
|-------|--------------------|----------------|--------------|
| On entry (synchronous) | `AsyncSliceLoading` | none | (future pending) |
| Success | `AsyncSliceReady(data, isRefreshing:false)` | `put(data, slice)` under principal key | `Result.ok(data)` |
| Typed `AppFailure` | `AsyncSliceFailed(failure, staleData:_lastData)` | none | `Result.err(failure)` |
| Raw error | `AsyncSliceFailed(normalized, staleData:_lastData)` | none | `Result.err(normalized)` |

Sources: [zfa_controller.dart](../../../../lib/src/controller/zfa_controller.dart#L58-L95), [app_failure.dart](../../../../lib/src/failure/app_failure.dart#L118-L144), [zfa_controller_test.dart](../../../../test/unit/controller/zfa_controller_test.dart#L82-L168)

## Stale-Data Preservation: The Last Good Value Survives a Failed Refresh

The controller keeps a private `_lastData` field that records the most recent successful entity. When a dispatch fails — whether from a typed failure or a normalized raw error — `_fail` builds the failed slice with `staleData: _lastData`, so a UI observing a failed *refresh* can still render the last known-good value rather than a blank state. On the very first dispatch there is no prior success, so `staleData` is `null`; the `_FlakyUseCase` test double exercises exactly this transition, asserting the last good `Product` is surfaced on the failed status after a subsequent refresh fails.

This is a deliberately narrow form of resilience: the failed slice carries stale data for *display*, but the state map is **not** mutated on failure — no new entity is stored, and the previously stored slice under that key is left untouched. The controller distinguishes "the last value I successfully produced" (surfaced as stale data) from "the slice currently in the normalized map" (only ever written on success).

Sources: [zfa_controller.dart](../../../../lib/src/controller/zfa_controller.dart#L48-L95), [zfa_controller_test.dart](../../../../test/unit/controller/zfa_controller_test.dart#L41-L56), [zfa_controller_test.dart](../../../../test/unit/controller/zfa_controller_test.dart#L170-L201)

## ZfaFeatureState: Normalization by Principal Key

`ZfaFeatureState<T>` is a normalized async state: one `AsyncSlice` per entity, stored in a `Map<Object, AsyncSlice<T>>` keyed by the entity's **principal key** rather than by the whole entity. The `put` method reads the key through `descriptor.principalKeyOf(entity)` and stores the slice under it, so two entities of the same type never collide and a slice is addressed by key. Lookups come in two forms — `get(key)` for a raw key and `sliceFor(entity)` for an entity whose key is derived on the fly — and both return `null` for a missing key.

Normalization is not cosmetic; it is a correctness guarantee against key-type collisions. Because the map key is a raw `Object`, an `int` key `1` and a `String` key `'1'` remain **distinct** — a property the test suite pins with a dedicated `_ObjectKeyed` entity, guarding against the regression a `.toString()`-based key would introduce. This mirrors the same reflection-free descriptor the `ZfaStore` resolves keys through, keeping the controller's state and the store's normalization consistent.

| Member | Purpose | Notes |
|--------|---------|-------|
| `put(entity, slice)` | Store a slice under the entity's principal key | Replaces any existing slice for that key |
| `get(key)` | Read the slice under a raw key | Returns `null` when absent |
| `sliceFor(entity)` | Read the slice under an entity's derived key | Convenience over `get` |
| `remove(key)` | Drop a key | Reports whether a slice was removed |
| `keys` / `length` | Enumerate keys / count slices | Keys in insertion order |
| `descriptor` | The identity authority | Same instance passed at construction |

Sources: [zfa_feature_state.dart](../../../../lib/src/state/zfa_feature_state.dart#L5-L51), [zfa_feature_state_test.dart](../../../../test/unit/state/zfa_feature_state_test.dart#L44-L157)

## Reactive Integration: The Status Signal Joins the Owner-Keyed Graph

The controller's `status` is a genuine `ZfaSignal<AsyncSlice<D>>` scoped to the injected owner, which means it participates in the kernel's reactive graph without any glue code. Reading `status.value` inside a `ZfaComputed` or `ZfaEffect` subscribes that node to the controller; assigning a new slice (loading → ready/failed) notifies subscribers, coalesced inside a `zfaBatch`. A `ZfaSignal` notifies only when the assigned value **actually changes** by `==`, so writing an equal slice is a no-op — the controller relies on the distinct `AsyncSlice` variants to guarantee each lifecycle transition is a real change.

This is the payoff of the "pure-Dart controller" design: because the status is an ordinary signal, a feature's UI layer (a generated `zuraffa_flutter` widget, or a hand-written `ZfaEffect`) reacts to dispatch outcomes declaratively, while the controller remains free of any Flutter or codegen dependency.

```mermaid
graph LR
    C["ZfaController.dispatch"] -->|assign slice| SIG["ZfaSignal&lt;AsyncSlice&gt;"]
    SIG -->|notify on change| COMP["ZfaComputed / ZfaEffect"]
    COMP -->|reads status.value| SIG
```

Sources: [zfa_controller.dart](../../../../lib/src/controller/zfa_controller.dart#L37-L56), [zfa_signals.dart](../../../../lib/src/signals/zfa_signals.dart#L127-L158)

## Why the Controller Holds No Behaviour: The Use Case Owns the Work

The controller delegates all real work to the bound use case, whose `call` template runs the cooperative cancellation checkpoint (`ctx.throwIfDone()`) **before** any operation body executes. This means a cancelled context unwinds with a typed `AppFailure` that `dispatch` catches and routes through `_fail` — the cancellation never runs the use case body and never escapes as a raw exception. The controller therefore stays a pure transition template: mutate status to loading, await the use case, store-or-fail, mirror status. The four use case siblings (async, sync, stream, background) are documented separately; the controller binds specifically to the async `ZfaUseCase` form.

| Concern | Owner | Controller's role |
|---------|-------|-------------------|
| Identity / keying | `ZorphyEntityDescriptor` | Passes it to the state |
| Cancellation checkpoint | `ZfaUseCase.call` | Awaits `call`, catches typed failure |
| Behaviour / IO | `U.execute` | Delegates entirely |
| State transition | `ZfaController` | Owns the loading→ready/failed template |
| Reactivity | `ZfaSignal` | Publishes status onto the graph |

Sources: [zfa_usecase.dart](../../../../lib/src/usecase/zfa_usecase.dart#L7-L35), [zfa_controller.dart](../../../../lib/src/controller/zfa_controller.dart#L72-L89)

## Suggested Next Steps

- To understand the intent/patch value types the controller composes with, continue to [PatchDraft Composition and AsyncSlice Wire Codecs](11-patchdraft-composition-and-asyncslice-wire-codecs.md).
- For the reactive primitives the status signal joins, see [Owner-Keyed Reactive Graph: ZfaSignal, ZfaComputed, and ZfaEffect](12-owner-keyed-reactive-graph-zfasignal-zfacomputed-and-zfaeffect.md) and [Signal Scheduling, Batch Transactions, and Re-entrancy Guards](13-signal-scheduling-batch-transactions-and-re-entrancy-guards.md).
- For the use case templates the controller binds to, read [Use Case Templates: Sync, Async, Stream, and Background](09-use-case-templates-sync-async-stream-and-background.md).
- For the typed failure hierarchy the dispatch boundary normalizes into, see [Sealed Result and AppFailure Type Hierarchy](06-sealed-result-and-appfailure-type-hierarchy.md).
- For the reflection-free descriptor that keys the state, read [Reflection-Free Entity Descriptors and ZfaTypeRegistry](14-reflection-free-entity-descriptors-and-zfatyperegistry.md).