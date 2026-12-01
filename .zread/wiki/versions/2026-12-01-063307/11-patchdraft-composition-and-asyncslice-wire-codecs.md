This page dissects the two value-oriented primitives that close the gap between an in-memory feature and its serialized form: **PatchDraft**, an immutable accumulator that composes partial entity updates, and the **AsyncSlice wire codec**, a pair of functions that render a sealed async-data lifecycle to JSON and read it back at a trust boundary without ever leaking a raw cast error. Together they answer two questions every offline-first feature must resolve — *how do I coalesce field edits before I commit them?* and *how do I move a loading/ready/failed state across the network safely?* The treatment here is deliberately narrow: the reactive `ZfaController` and normalized `ZfaFeatureState` that *host* these values belong to [Pure-Dart ZfaController and Normalized ZfaFeatureState](10-pure-dart-zfacontroller-and-normalized-zfafeaturestate.md), and the `Result`/`AppFailure` hierarchy they lean on is covered in [Sealed Result and AppFailure Type Hierarchy](06-sealed-result-and-appfailure-type-hierarchy.md).

## First Principles: Two Values, Two Trust Directions

The design rests on a single distinction that governs everything below. A **PatchDraft** flows *outward* — it accumulates changes inside a trusted process and is rendered to wire only at the moment of commit, so its `toWire` is total and cannot fail. An **AsyncSlice** flows *inward* — it arrives as untrusted JSON at a trust boundary and must be validated field-by-field, so its decoder returns a closed result rather than throwing. The library encodes this asymmetry in the types themselves: `PatchDraft.toWire()` returns a plain `Map<String, Object?>`, while `asyncSliceFromWire` returns a `ZorphyBoundaryResult<AsyncSlice<T>>`. The following diagram shows how a producer builds a draft, how a slice is rendered and re-parsed, and where the element codec sits between the generic container and the concrete element type.

```mermaid
flowchart LR
    subgraph Outbound["Outbound (trusted → wire)"]
        P1[ZorphyPatch T] -->|merge / compose| PD[PatchDraft T]
        PD -->|toWire| W1[Map String Object]
        S[AsyncSlice T] -->|toWire codec| W2[Map String Object]
    end
    subgraph Inbound["Inbound (wire → trusted)"]
        W3[Map String Object] -->|asyncSliceFromWire codec| BR[ZorphyBoundaryResult AsyncSlice T]
        BR --> OK[BoundaryOk]
        BR --> ERR[BoundaryErr + FieldViolation]
    end
    C[ZfaCodec T<br/>encode / decode] -.delegated by.-> S
    C -.delegated by.-> BR
```

Sources: [zfa_feature_state.dart](../../../../lib/src/state/zfa_feature_state.dart#L53-L88), [async_slice.dart](../../../../lib/src/state/async_slice.dart#L93-L139)

## PatchDraft: Immutable Composition over a ZorphyPatch

A `PatchDraft<T>` wraps an optional `ZorphyPatch<T>` and is itself a **value**: `merge` returns a *new* draft and leaves the receiver untouched, so a draft can be branched, replayed, or held as a checkpoint while further edits accumulate elsewhere. An empty draft carries no patch (`isEmpty == true`) and renders as an empty wire map, which makes it the identity element of the whole accumulation. The single mutating-looking operation, `merge(next)`, delegates the actual algebra to the wrapped patch: on an empty draft `next` simply *becomes* the draft's patch; otherwise the two are combined with `current.compose(next)`, threading left-to-right so the result applies the current draft first and `next` second.

Sources: [zfa_feature_state.dart](../../../../lib/src/state/zfa_feature_state.dart#L53-L88)

The correctness of `merge` therefore rests entirely on the `ZorphyPatch.compose` contract, which is stated extensionally as a set of algebraic laws rather than as a field-by-field spec. **Identity** guarantees an empty patch is the neutral element; **associativity** guarantees `(a.compose(b)).compose(c)` behaves like `a.compose(b.compose(c))`, so a producer can accumulate edits in any grouping; **composition order** pins `(a.compose(b)).apply(x) == b.apply(a.apply(x))`; and the **invert round-trip** `p.invert(x).apply(p.apply(x)) == x` is what later lets a draft's committed change be undone. Because these laws are what draft coalescing, undo, and transport all rely on, `compose` takes its argument covariantly so a generated `ProductPatch` composes `ProductPatch`s and keeps its static type through the chain.

Sources: `ZorphyPatch` in `zorphy_annotation` 3.0.0-dev.10 (`lib/src/patch.dart`)

| Operation | Empty draft (`patch == null`) | Non-empty draft | Result is a value? |
|---|---|---|---|
| `merge(next)` | adopts `next` as the patch | `current.compose(next)` (current first) | yes — receiver untouched |
| `toWire()` | `const {}` | `_patch.toWire()` | n/a (renders) |
| `patch` getter | `null` | the wrapped `ZorphyPatch<T>` | n/a |
| `isEmpty` | `true` | `false` | n/a |

The test suite pins the subtle regression risk here: because a naive generated `compose` might return `next` unconditionally, the merge test uses a purpose-built `_MergingProductPatch` double whose `compose` genuinely unions the two field maps, so the test *fails* if `merge` ever drops the current patch. It also asserts value semantics directly — after `merge`, the original draft still renders only its own field.

Sources: [zfa_feature_state_test.dart](../../../../test/unit/state/zfa_feature_state_test.dart#L203-L240)

## The AsyncSlice Union and Its Generated Surface

`AsyncSlice<T>` is a **sealed** generic union with exactly four leaves, modeling the lifecycle of one piece of a feature's async state (ZFC-010): `AsyncSliceIdle` (nothing requested), `AsyncSliceLoading` (a load in flight), `AsyncSliceReady` (carrying `data` plus an `isRefreshing` flag for a background refresh that still shows current data), and `AsyncSliceFailed` (carrying a typed `AppFailure` plus optional `staleData` — the last good value). Because the union is sealed, a `switch` over it is exhaustive with no default arm. The annotated `$AsyncSlice` template declares redirecting factories (`AsyncSlice.idle()`, `AsyncSlice.ready(data:, isRefreshing:)`, …), and the code generator emits the concrete `sealed class AsyncSlice<T>` with `const` factories that redirect to each leaf's `.fromTrusted` constructor — the trusted entry point that bypasses any re-validation of an already-typed value.

Sources: [async_slice.dart](../../../../lib/src/state/async_slice.dart#L25-L91), [async_slice.zorphy.dart](../../../../lib/src/state/async_slice.zorphy.dart#L14-L28)

```mermaid
classDiagram
    class AsyncSlice~T~ {
        <<sealed>>
        +factory idle()
        +factory loading()
        +factory ready(data, isRefreshing)
        +factory failed(failure, staleData)
    }
    class AsyncSliceIdle~T~
    class AsyncSliceLoading~T~
    class AsyncSliceReady~T~ {
        +T data
        +bool isRefreshing
    }
    class AsyncSliceFailed~T~ {
        +AppFailure failure
        +T? staleData
    }
    AsyncSlice~T~ <|-- AsyncSliceIdle~T~
    AsyncSlice~T~ <|-- AsyncSliceLoading~T~
    AsyncSlice~T~ <|-- AsyncSliceReady~T~
    AsyncSlice~T~ <|-- AsyncSliceFailed~T~
```

Sources: [async_slice.zorphy.dart](../../../../lib/src/state/async_slice.zorphy.dart#L30-L182)

The generic element type is the reason the wire codec cannot be self-contained. `AsyncSlice`'s wire form is generic over `T`, so it cannot know how to encode a `T` on its own. The library resolves this with **`ZfaCodec<T>`** — a small immutable pair of an `encode` function (`T → Object?`) and a `decode` function (`Object? → ZorphyBoundaryResult<T>`). The slice codec delegates the carried `data` and `staleData` to the caller-supplied codec, which is what lets one codec implementation serve `AsyncSlice<int>`, `AsyncSlice<Product>`, or any other element type. The `decode` half is contractually forbidden from leaking a raw `TypeError`/`CastError`: a malformed element answers a `BoundaryErr` naming the offending field.

Sources: [async_slice.dart](../../../../lib/src/state/async_slice.dart#L7-L23)

## Encoding: AsyncSliceWire.toWire

The `AsyncSliceWire<T>` extension renders a slice to a `Map<String, Object?>` discriminated by a `kind` tag. `idle` and `loading` carry only their tag; `ready` adds `data` (via `codec.encode`) and the `isRefreshing` flag; `failed` adds a `failure` map and, only when present, a `staleData` entry. Two mechanics deserve emphasis. First, the encoder is **depth-guarded**: it throws a `StateError` (`max_depth_exceeded`) once `depth` exceeds `maxDepth` (default 64), which bounds recursion for deeply nested payloads. Second, the nested `failure` is rendered with `failure.toWire(depth: depth + 1, maxDepth: maxDepth)`, so the depth budget is threaded *into* the failure codec and decremented as the structure deepens — the boundary test confirms that a slice encoded at `depth == maxDepth` throws precisely because the inner failure call lands at `maxDepth + 1`.

Sources: [async_slice.dart](../../../../lib/src/state/async_slice.dart#L93-L129), [async_slice_boundary_test.dart](../../../../test/unit/state/async_slice_boundary_test.dart#L71-L100)

| `kind` tag | Extra wire keys | Source fields |
|---|---|---|
| `async_slice_idle` | — | — |
| `async_slice_loading` | — | — |
| `async_slice_ready` | `data`, `isRefreshing` | `codec.encode(data)`, `isRefreshing` |
| `async_slice_failed` | `failure`, optional `staleData` | `failure.toWire(depth+1)`, `codec.encode(staleData)` |

## Decoding: asyncSliceFromWire and the Boundary Contract

`asyncSliceFromWire<T>` is the inward-facing mirror. It reads the `kind` tag and rebuilds the matching leaf, but every field is validated before it is trusted. A malformed payload never throws; it returns a `BoundaryErr<AsyncSlice<T>>` whose `violations` list names each offending JSON pointer. The decoder enforces the same `maxDepth` guard as the encoder, but reports the breach as a structured `FieldViolation` with `code: 'max_depth_exceeded'` rather than throwing. Unknown `kind` values are rejected with a `/kind` violation whose `expected` string enumerates the four legal tags. For the `ready` arm it delegates `data` to `codec.decode` and separately type-checks `isRefreshing` (a non-`bool` yields a `/isRefreshing` violation carrying the actual runtime type); for the `failed` arm it requires `failure` to be a map, recursively decodes it via `AppFailure.fromWire` at `depth + 1`, and only then attempts `staleData`.

Sources: [async_slice.dart](../../../../lib/src/state/async_slice.dart#L131-L243), [app_failure.zorphy.dart](../../../../lib/src/failure/app_failure.zorphy.dart#L301-L325)

The result type that carries these outcomes is itself a sealed union, `ZorphyBoundaryResult<T>`, with exactly two shapes. `BoundaryOk<T>` wraps the decoded `value`; `BoundaryErr<T>` carries a `targetType` string and a `List<FieldViolation>`. Each `FieldViolation` is a triple of `path` (a JSON pointer such as `/isRefreshing`), `expected` (the wanted shape), and `actual` (what was found), plus an optional machine-readable `code` (`'unknown_field'` or `'max_depth_exceeded'`) so a caller can branch on the cause without parsing prose. The convenience `getOrThrow()` collapses an error into a diagnostic `StateError` that names the target type and every offending pointer — which is exactly what the round-trip tests call to assert a decoded slice.

Sources: the boundary codecs in `zorphy_annotation` 3.0.0-dev.10 (`lib/src/boundary.dart`), [async_slice_wire_test.dart](../../../../test/unit/state/async_slice_wire_test.dart#L19-L92)

```mermaid
flowchart TD
    RAW[wire Map] --> KIND{kind tag}
    KIND -->|idle| IDLE[BoundaryOk idle]
    KIND -->|loading| LOAD[BoundaryOk loading]
    KIND -->|ready| RDY[codec.decode data]
    RDY -->|BoundaryErr| E1[BoundaryErr violations]
    RDY -->|BoundaryOk| RF{ isRefreshing bool? }
    RF -->|no| E2[BoundaryErr /isRefreshing]
    RF -->|yes| ROK[BoundaryOk ready]
    KIND -->|failed| FAIL{failure is Map?}
    FAIL -->|no| E3[BoundaryErr /failure]
    FAIL -->|yes| AF[AppFailure.fromWire depth+1]
    AF -->|BoundaryErr| E4[BoundaryErr violations]
    AF -->|BoundaryOk| SD{ staleData decodes? }
    SD -->|no| E5[BoundaryErr violations]
    SD -->|yes| FOK[BoundaryOk failed]
    KIND -->|other| E6[BoundaryErr /kind]
```

Sources: [async_slice.dart](../../../../lib/src/state/async_slice.dart#L153-L242)

## Bridging from Result

The two worlds meet at `Result<T, F>.toAsyncSlice()`, the single sanctioned bridge from a typed computation into the async lifecycle. An `Ok` becomes `AsyncSlice.ready(data: value, isRefreshing: false)`; an `Err` becomes `AsyncSlice.failed(failure: failure)`. The bridge widens the specific failure subtype `F` to `AppFailure` at the type level while the runtime object keeps its concrete type, so a downstream `switch` over the failure still matches every variant. Notably, `toAsyncSlice` never produces `idle` or `loading` — those two states exist only for the async data-loading that *surrounds* a `Result`, which is why a producer drives a slice to `loading` before the computation and then folds the `Result` in.

Sources: [result.dart](../../../../lib/src/failure/result.dart#L34-L41), [result.dart](../../../../lib/src/failure/result.dart#L66-L104)

## Where These Primitives Sit

The draft and the slice codec are the serialization seam of the whole feature layer. A `PatchDraft` accumulates edits that a [Offline-First Sync: ZfaSyncOutbox and Three-Way Patch Merging](22-offline-first-sync-zfasyncoutbox-and-three-way-patch-merging.md) later ships and merges; the `AsyncSlice` wire form is exactly the payload a [Full-Duplex Patch Streaming with ZfaLink Transports](23-full-duplex-patch-streaming-with-zfalink-transports.md) carries between peers; and the boundary guarantees here are what the [Proof Primitives: Virtual Clock, Leak Detector, Fuzz Runner, and Differential Gate](24-proof-primitives-virtual-clock-leak-detector-fuzz-runner-and-differential-gate.md) exercise when they fuzz malformed wire into `asyncSliceFromWire`. To see the reactive host that stores one `AsyncSlice` per entity key and exposes it as a signal, continue to [Pure-Dart ZfaController and Normalized ZfaFeatureState](10-pure-dart-zfacontroller-and-normalized-zfafeaturestate.md); for the failure variants that the `failed` arm decodes, return to [Sealed Result and AppFailure Type Hierarchy](06-sealed-result-and-appfailure-type-hierarchy.md).