Every feature in a Zuraffa v8 app eventually needs to answer three questions that have nothing to do with the network and everything to do with correctness: *what is the current state of this piece of data*, *how do I accumulate a change before I commit it*, and *how do I keep the last good value visible when a refresh fails*. The hand-written kernel answers all three with a small, closed vocabulary defined in `lib/src/state`: the sealed **`AsyncSlice`** union that models the lifecycle of one loaded value, the **`ZfaFeatureState`** container that stores those slices in normalized, key-addressed form, and the **`PatchDraft`** value that lets a producer compose field changes before they are committed. This page documents that vocabulary and the lifecycle it encodes; the wire encoding of slices lives on its own page, and the controller that drives the transitions is documented separately.

Sources: [zfa_feature_state.dart](lib/src/state/zfa_feature_state.dart#L1-L24), [async_slice.dart](lib/src/state/async_slice.dart#L25-L57)

## The AsyncSlice Union: A Closed Lifecycle

An `AsyncSlice<T>` is the lifecycle of **one piece of a feature's state**, expressed as a `sealed` union with exactly four variants. Because the union is sealed, a `switch` over it is exhaustive with no `default` arm — the compiler forces a caller to account for every state the value can be in. The four variants are `AsyncSliceIdle` (nothing requested yet), `AsyncSliceLoading` (a load is in flight), `AsyncSliceReady` (carrying the loaded `data` plus an `isRefreshing` flag that marks a background refresh which still shows current data), and `AsyncSliceFailed` (carrying the typed `AppFailure` plus an optional `staleData` — the last good value, if any). The leaves are constructed through generated redirecting factories such as `AsyncSlice.idle()` and `AsyncSlice.ready(data: …)`, so a caller never names a concrete leaf type to build one.

```mermaid
stateDiagram-v2
    [*] --> Idle
    Idle --> Loading: dispatch begins
    Loading --> Ready: success
    Loading --> Failed: typed failure
    Ready --> Loading: refresh
    Ready --> Failed: refresh fails (keeps staleData)
    Failed --> Loading: retry
    Failed --> Ready: recovery
    note right of Ready
        isRefreshing = true marks a
        background refresh over
        still-visible data
    end note
```

The `isRefreshing` flag is the subtle member of the set: a `Ready` slice with `isRefreshing == true` means "here is the current data, and a refresh is running behind it," which lets a UI keep rendering the last value instead of collapsing to a spinner. The `staleData` field on `Failed` plays the complementary role — when a refresh fails, the failure slice can still carry the previous good value so the interface degrades gracefully rather than going blank.

Sources: [async_slice.dart](lib/src/state/async_slice.dart#L25-L91), [async_slice.zorphy.dart](lib/src/state/async_slice.zorphy.dart#L14-L28)

## Bridging a Result into a Slice

The kernel already has a closed success/failure vocabulary — the sealed `Result` union — and `AsyncSlice` is deliberately built to receive its outcome without a manual translation step. The `Result.toAsyncSlice()` method bridges the two: an `Ok` becomes an `AsyncSliceReady` with `isRefreshing: false`, and an `Err` becomes an `AsyncSliceFailed`. The bridge never produces `Idle` or `Loading`; those two variants exist for the *asynchronous data-loading states that surround* a `Result`, not for the result itself. When an `Err` is bridged, the specific failure subtype `F` is widened to `AppFailure` at the type level while the runtime object keeps its concrete type, so a downstream `switch` over the failure still matches every variant.

Sources: [result.dart](lib/src/failure/result.dart#L34-L41), [result.dart](lib/src/failure/result.dart#L66-L68), [result.dart](lib/src/failure/result.dart#L103-L104)

## Reading and Transforming a Slice

Because `AsyncSlice` is a generated union, it ships with three families of combinators that make the lifecycle ergonomic without leaking the concrete leaf types. The table below summarizes them; each is verified by the state test suite.

| Combinator | Purpose | Key behavior |
| --- | --- | --- |
| `when(...)` | Exhaustive dispatch | Requires a callback for all four variants; no `orElse`. |
| `maybeWhen(...)` | Partial dispatch | Any subset of callbacks plus a mandatory `orElse` fallback. |
| `copyWith(...)` | Field replacement | Preserves unspecified fields; `staleData` uses a three-way sentinel. |
| `changeToAsyncSlice*()` | Explicit transition | Morphs one leaf into another (e.g. `Loading` → `Ready`). |

The `copyWith` family carries one non-obvious guarantee worth internalizing: on `AsyncSliceFailed`, `staleData` is a **three-way sentinel**. Calling `copyWith()` with no argument preserves the existing `staleData`, calling `copyWith(staleData: null)` *clears* it to `null`, and calling `copyWith(staleData: 42)` replaces it — three distinct outcomes that a plain nullable parameter could not express. The field is typed `T?`, so passing a value of the wrong type is a **compile-time** error rather than a runtime surprise, a property the kernel pins with a negative analyzer test that runs `dart analyze` over a deliberately bad snippet and requires it to fail.

Sources: [async_slice.zorphy.dart](lib/src/state/async_slice.zorphy.dart#L206-L247), [async_slice.zorphy.dart](lib/src/state/async_slice.zorphy.dart#L188-L204), [async_slice_morphing_test.dart](test/unit/state/async_slice_morphing_test.dart#L4-L76), [async_slice_negative_analyzer_test.dart](test/unit/state/async_slice_negative_analyzer_test.dart#L5-L17)

## Value Semantics and the Equality Contract

Every slice is a value, not an identity — two slices are equal when their carried fields are equal, and equal values must share a hash code. This matters because slices are stored in maps, compared in tests, and used as reactive signal payloads, so a broken equality contract would silently corrupt all three. The generated `==` for the nullary leaves (`Idle`, `Loading`) deliberately ignores the element type `T`, and the generated `hashCode` is a `T`-independent string literal, so an `AsyncSlice<int>.idle()` and an `AsyncSlice<String>.idle()` are equal *and* hash-equal — upholding the `a == b ⟹ a.hashCode == b.hashCode` invariant across element types. The state suite pins this contract explicitly.

Sources: [async_slice.zorphy.dart](lib/src/state/async_slice.zorphy.dart#L37-L48), [async_slice_test.dart](test/unit/state/async_slice_test.dart#L111-L152)

## ZfaFeatureState: Normalized, Key-Addressed Storage

A `ZfaFeatureState<T>` holds one `AsyncSlice<T>` **per entity, keyed by the entity's principal key** — this is what "normalized" means here. Rather than storing a slice under the whole entity object, the state reads the entity's principal key through a `ZorphyEntityDescriptor<T>` (the same reflection-free descriptor the store resolves keys through) and stores the slice under that key. Two entities of the same type therefore never collide, and a slice is addressed by key rather than by the entire entity. The descriptor is injected at construction and exposed read-only, making the state's identity authority explicit and testable.

The container is intentionally minimal: `put` stores or replaces a slice under an entity's principal key, `get`/`sliceFor` read by key or by entity, `remove` drops a key and reports whether one was removed, and `keys`/`length` expose the current contents in insertion order. A subtle correctness property is that keys are kept as **raw objects**, never stringified — an `int` key `1` and a `String` key `'1'` are distinct keys and must not silently overwrite one another, a regression the test suite pins with a dedicated object-keyed entity.

```mermaid
classDiagram
    class ZfaFeatureState~T~ {
        -ZorphyEntityDescriptor~T~ _descriptor
        -Map~Object,AsyncSlice~T~~ _byKey
        +descriptor() ZorphyEntityDescriptor~T~
        +put(T entity, AsyncSlice~T~ slice) void
        +get(Object key) AsyncSlice~T~?
        +sliceFor(T entity) AsyncSlice~T~?
        +remove(Object key) bool
        +keys() Iterable~Object~
        +length() int
    }
    class ZorphyEntityDescriptor~T~ {
        <<reflection-free>>
        +principalKeyOf(T entity) Object
    }
    class AsyncSlice~T~ {
        <<sealed>>
    }
    ZfaFeatureState ..> ZorphyEntityDescriptor : keys through
    ZfaFeatureState o-- AsyncSlice : stores one per key
```

Sources: [zfa_feature_state.dart](lib/src/state/zfa_feature_state.dart#L5-L51), [zfa_feature_state_test.dart](test/unit/state/zfa_feature_state_test.dart#L44-L51), [zfa_feature_state_test.dart](test/unit/state/zfa_feature_state_test.dart#L142-L164)

## PatchDraft: Composable, Immutable Change Accumulation

A `PatchDraft<T>` is an in-progress, **composable** patch draft over an entity. It wraps an optional `ZorphyPatch<T>` and lets a producer accumulate field changes with `merge` before committing. The defining property is that a draft is a **value**: `merge` returns a *new* draft and leaves the receiver untouched, so a draft can be branched or replayed without side effects. An empty draft carries no patch (`isEmpty == true`, `patch == null`) and renders as an empty wire map. Merging onto an empty draft adopts the incoming patch; merging onto a non-empty draft composes the two left-to-right, applying the current draft first and the next patch second.

There is a testing hazard here that the kernel deliberately guards against. The shared `ProductPatch.compose` used in fixtures returns `next` unconditionally, so a merge test built on it would pass even if `PatchDraft.merge` *dropped* the current patch. To make the test able to fail on that regression, the suite uses a dedicated merging patch double whose `compose` actually unions the two field maps, and asserts that both the current and the next patch survive the merge while the original draft remains untouched.

| Draft state | `isEmpty` | `patch` | `toWire()` |
| --- | --- | --- | --- |
| Freshly constructed, no `initial` | `true` | `null` | `{}` |
| Wrapping a patch | `false` | the patch | the patch's wire map |
| After `merge` on empty | `false` | the adopted patch | the adopted patch's wire map |
| After `merge` on non-empty | `false` | composed patch | the composed wire map |

Sources: [zfa_feature_state.dart](lib/src/state/zfa_feature_state.dart#L53-L88), [zfa_feature_state_test.dart](test/unit/state/zfa_feature_state_test.dart#L7-L42), [zfa_feature_state_test.dart](test/unit/state/zfa_feature_state_test.dart#L226-L246)

## The Controller as Lifecycle Driver

The transitions in the lifecycle diagram are not driven by the slice types themselves — they are driven by a `ZfaController<D, U>`, the kernel's single binding point between a `ZfaFeatureState` and the owner-keyed reactive graph. On `dispatch`, the controller publishes `AsyncSliceLoading` **synchronously, before the first `await`**, so a caller observes the in-flight state immediately; on success it stores an `AsyncSliceReady` under the entity's principal key and mirrors it on the status signal; on a typed `AppFailure` — or any raw error a use case lets escape — it publishes an `AsyncSliceFailed` carrying the normalized failure plus the last good value as `staleData`, and stores no new entity. The controller never rethrows a raw exception; a non-`AppFailure` error is normalized through `AppFailure.from` at the boundary. The full controller contract is documented on its own page.

Sources: [zfa_controller.dart](lib/src/controller/zfa_controller.dart#L13-L48), [zfa_controller.dart](lib/src/controller/zfa_controller.dart#L58-L95), [zfa_controller_test.dart](test/unit/controller/zfa_controller_test.dart#L170-L200)

## Where to Go Next

The async slice has a wire form that this page deliberately left out — how a slice renders to JSON and how a malformed payload is decoded into a typed `BoundaryErr` at a trust boundary is the subject of [Async Slice Wire Codecs and Typed Boundary Decoding](19-async-slice-wire-codecs-and-typed-boundary-decoding). For the full contract of the component that drives these transitions, read [The Pure-Dart Controller as the Single Binding Point](20-the-pure-dart-controller-as-the-single-binding-point). To understand the reactive graph that the controller's `status` signal plugs into, see [The Owner-Keyed Reactive Graph: Signal, Computed and Effect](13-the-owner-keyed-reactive-graph-signal-computed-and-effect), and for the reflection-free descriptors that key the feature state, see [Reflection-Free Entity Descriptors and the Type Registry](15-reflection-free-entity-descriptors-and-the-type-registry).