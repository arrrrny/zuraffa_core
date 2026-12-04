An `AsyncSlice<T>` is a *generic* value, and genericity is precisely what disqualifies it from knowing its own wire form: the slice cannot render a `T` it has never seen. This page documents the seam that resolves that — `ZfaCodec<T>`, the caller-supplied pair of closures that render a `T` and read one back — and the decode contract that surrounds it: `ZorphyBoundaryResult`, the `FieldViolation` record, and the depth accounting that keeps a recursive payload from walking the stack. The scope is the wire boundary of the async slice and the typed decoding discipline the kernel applies at every trust boundary; the slice's *lifecycle* and its reactive role are covered in [Feature State, Patch Drafts and the Async Slice Lifecycle](18-feature-state-patch-drafts-and-the-async-slice-lifecycle).

## Encoding Is Total, Decoding Is Fallible

The wire form is deliberately split into two shapes with opposite failure disciplines. Encoding is an extension, `AsyncSliceWire<T>.toWire`, and it returns a `Map<String, Object?>` unconditionally; its only throw is a `StateError` when the recursion budget is exhausted, which is a *programmer* error rather than a data error. Decoding is a top-level function, `asyncSliceFromWire<T>`, and it never throws on malformed input — it answers a sealed `ZorphyBoundaryResult<AsyncSlice<T>>` whose error variant carries the target type and every field that did not match. This asymmetry is the whole point: a corrupt payload arriving from a socket or a cache is data, and data must not become an exception, while a codec wired past its depth limit is a bug and should fail loudly at the site that built it.

```mermaid
flowchart TD
  A["AsyncSlice of T in memory"] -->|"toWire(codec: c) — total, StateError only past maxDepth"| B["Map keyed by 'kind'"]
  B -->|"jsonEncode / transport hop"| C["untrusted JSON object"]
  C -->|"asyncSliceFromWire(codec: c) — never throws"| D{"ZorphyBoundaryResult of AsyncSlice"}
  D -->|"BoundaryOk"| E["AsyncSlice of T rebuilt"]
  D -->|"BoundaryErr"| F["targetType + List of FieldViolation"]
  F -->|"fold / getOrThrow"| G["AppFailure.boundaryViolation at the kernel seam"]
```

The practical consequence is that the two directions are tested differently: round-trip tests assert value equality through `getOrThrow()`, while corruption tests assert `isOk == false` plus the exact `path` / `expected` / `actual` triple of the produced violation.

Sources: [async_slice.dart](lib/src/state/async_slice.dart#L93-L139), [async_slice_wire_test.dart](test/unit/state/async_slice_wire_test.dart#L19-L92)

## ZfaCodec: The Element Seam

`ZfaCodec<T>` is a `final`, `@immutable` record of exactly two closures. `encode` maps a `T` to its wire JSON; `decode` maps untrusted `Object?` to a `ZorphyBoundaryResult<T>` and is contractually forbidden from leaking a raw `TypeError`. The slice codec holds no element knowledge whatsoever — it delegates `data` on the ready arm and `staleData` on the failed arm, and validates everything else itself. That single decision is what makes one generic codec serve `AsyncSlice<int>`, `AsyncSlice<Product>` and `AsyncSlice<List<AccountTier>>` without a single generated specialisation.

| Arm | Discriminator | Payload the slice writes | Element knowledge used |
| --- | --- | --- | --- |
| `AsyncSliceIdle` | `async_slice_idle` | none | none |
| `AsyncSliceLoading` | `async_slice_loading` | none | none |
| `AsyncSliceReady` | `async_slice_ready` | `data` via `codec.encode`, `isRefreshing` | `data` only |
| `AsyncSliceFailed` | `async_slice_failed` | `failure` via `AppFailure.toWire`, `staleData` via `codec.encode` when non-null | `staleData` only |

Two presence rules follow from that table and are worth internalising, because they are asymmetric on the wire but symmetric in value. A null `staleData` is *omitted* on encode and *treated as null* when the key is absent on decode, so `{kind: async_slice_failed, failure: {...}}` round-trips to `staleData == null` rather than failing. A missing `isRefreshing` defaults to `false` on decode. A missing `data`, by contrast, is not the slice's business: `codec.decode(null)` decides, which is why a scalar `int` codec rejects the ready arm while a nullable-element codec would accept it.

Sources: [async_slice.dart](lib/src/state/async_slice.dart#L7-L23), [async_slice.dart](lib/src/state/async_slice.dart#L112-L127), [async_slice_wire_test.dart](test/unit/state/async_slice_wire_test.dart#L57-L65)

## The Violation Contract

Every rejection names a JSON Pointer, an expected shape, and the actual value rendered as `runtimeType ("clipped text")`. The slice produces four violation shapes locally and forwards a fifth from the element codec untouched, which means the pointer for `data` and `staleData` is owned by whoever wrote the codec — a fact the wire-capability matrix relies on when it hands each field kind a codec with a pre-pathed probe (`/s`, `/i`, `/child/sku`).

| Trigger | `path` | `expected` | `code` |
| --- | --- | --- | --- |
| Unknown discriminator | `/kind` | `String (one of: async_slice_idle, …)` | null |
| Non-bool `isRefreshing` | `/isRefreshing` | `bool` | null |
| Non-map `failure` | `/failure` | `object` | null |
| Malformed `failure` map | inner pointers, `targetType` re-typed to `AsyncSlice` | from `AppFailure.fromWire` | inherited |
| Bad `data` / `staleData` | codec-owned | codec-owned | codec-owned |
| Depth budget exhausted | `''` | `depth <= 64` | `max_depth_exceeded` |

Note the re-typing rule: when the nested `AppFailure.fromWire` fails, the slice keeps the inner `violations` list verbatim but replaces `targetType` with `AsyncSlice`, so the error names the type the caller actually asked for while preserving per-field detail. The element codec's error is forwarded whole, `targetType` included, because the slice has no standing to rename a type it does not own.

Sources: [async_slice.dart](lib/src/state/async_slice.dart#L153-L243), [async_slice_boundary_test.dart](test/unit/state/async_slice_boundary_test.dart#L16-L68), [wire_capability_matrix_test.dart](test/release/wire_capability_matrix_test.dart#L554-L563)

## Depth Accounting on Both Sides

Recursion is bounded by an explicit `depth` / `maxDepth` pair threaded through both directions, and the failed arm increments before delegating: `failure.toWire(depth: depth + 1, …)` and `AppFailure.fromWire(rawFailure, depth: depth + 1, …)`. The increment is load-bearing rather than decorative. At `depth == maxDepth` the outer guard still passes, so a slice encoded at exactly the limit throws only because the nested failure is invoked one level deeper — and the decode side answers a `max_depth_exceeded` violation for the same reason. A `depth - 1` mutant would keep the inner call in range and stay silent, which is exactly why the boundary test pins the boundary value instead of merely asserting "very deep throws".

| Direction | Guard | Observable at `depth == maxDepth` |
| --- | --- | --- |
| `toWire` | `depth > maxDepth` → `StateError` | throws, from the nested `failure.toWire` |
| `asyncSliceFromWire` | `depth > maxDepth` → `BoundaryErr` | `code: 'max_depth_exceeded'`, `expected: 'depth <= 64'` |

Sources: [async_slice.dart](lib/src/state/async_slice.dart#L101-L105), [async_slice.dart](lib/src/state/async_slice.dart#L140-L152), [async_slice_boundary_test.dart](test/unit/state/async_slice_boundary_test.dart#L71-L100)

## Hand-Written Slice Codec vs Generated Entity Codec

The kernel contains two boundary decoders with the same discriminator idiom but different strictness budgets, and knowing which one you are crossing matters. The generated `AppFailure.fromWire` accumulates *all* field violations, reads `schemaVersion`, and accepts a `ZorphyWireMode` that turns unknown keys into `unknown_field` violations; the hand-written slice codec is fail-fast, version-agnostic, and ignores unknown keys entirely.

| Axis | `asyncSliceFromWire` (hand-written) | `AppFailure.fromWire` (generated) |
| --- | --- | --- |
| Unknown keys | ignored | rejected under `ZorphyWireMode.strict` |
| `schemaVersion` | not read | read; `> 1` is a violation |
| Violation accumulation | first failure returns | collects every field |
| Mode parameter | none | `ZorphyWireMode.tolerant` default |
| Nested error `targetType` | re-typed to `AsyncSlice` | re-typed to `AppFailure` |

Strictness at the slice level is therefore a composition decision, not a parameter: if a payload must reject additive keys, the element codec or the inner generated decoder has to enforce it. The cache layer shows the intended pattern, threading `mode` into the decoder it is handed and converting whatever comes back into a typed failure.

Sources: [app_failure.zorphy.dart](lib/src/failure/app_failure.zorphy.dart#L147-L152), [app_failure.zorphy.dart](lib/src/failure/app_failure.zorphy.dart#L461-L546), [zfa_store_cache_middleware.dart](lib/src/cache/zfa_store_cache_middleware.dart#L29-L32)

## Crossing Into the Kernel: BoundaryErr Becomes AppFailure

A `BoundaryErr` is a zorphy type; the kernel's own vocabulary is `Result<T, AppFailure>`. Two seams perform that translation, and both preserve the violation list rather than flattening it into prose: `ZfaStore.decode` wraps a failed descriptor decode in `AppFailure.boundaryViolation`, and `ZfaStoreCacheMiddleware.decodeIngress` does the same for cache ingress, naming the target type in the message. This is how the kernel satisfies its rule that a raw exception never crosses a wire — the failure that leaves a boundary is always a sealed, typed variant, and a `BoundaryViolationFailure` is retryable-by-construction false while carrying the machine-readable field paths a caller needs to correct the payload.

```mermaid
flowchart LR
  subgraph boundary["Trust boundary"]
    W["untrusted Map"] --> CD["generated or hand-written fromWire"]
    CD --> BR["ZorphyBoundaryResult"]
  end
  BR -->|"BoundaryOk"| OK["typed value"]
  BR -->|"BoundaryErr"| CV["AppFailure.boundaryViolation(message, violations)"]
  CV --> RES["Err of AppFailure — never a raw TypeError"]
```

Sources: [zfa_store.dart](lib/src/store/zfa_store.dart#L157-L200), [zfa_store_cache_middleware.dart](lib/src/cache/zfa_store_cache_middleware.dart#L72-L90), [app_failure.dart](lib/src/failure/app_failure.dart#L61-L67)

## What the Gates Actually Prove Here

Four independent gates cover this boundary, and they attack it from different directions. The **wire-capability matrix** is the contract of record: one row per field kind the IR recognises, each with a boundary cell exercised by a real `ZfaCodec` through encode, a `jsonEncode`/`jsonDecode` transport hop, and decode — plus a drift gate that fails when an emitter classifies a kind the table has no row for. The **wire-boundary proof** runs three seeded mutants against the real `AppFailure.fromWire`: a type-corrupted field accepted (`WB-TYPE`), a violation with its RFC 6901 path stripped (`WB-PATH`), and an unknown discriminator swallowed into a default variant (`WB-KIND`). The **boundary fuzz runner** derives malformed cases mechanically from a descriptor's fields — empty document, missing, null, wrong type — and counts any accepted case as a leak. Finally, the **mutation sweep** covers the slice codec itself, with two documented exclusions: the `actual: x.runtimeType.toString()` argument swaps that are whitespace-only rewrites, and the symmetric `identical(a, b)` / `ZorphyCollections.equals` argument swaps in the generated part.

Sources: [wire_capability_matrix_test.dart](test/release/wire_capability_matrix_test.dart#L1-L41), [wire_capability_matrix_test.dart](test/release/wire_capability_matrix_test.dart#L907-L961), [zfa_wire_boundary_proof.dart](lib/src/proof/zfa_wire_boundary_proof.dart#L27-L127), [zfa_boundary_fuzz_runner.dart](lib/src/proof/zfa_boundary_fuzz_runner.dart#L91-L154), [mutation-scope.xml](mutation-scope.xml#L76-L105)

## Writing a Codec for Your Own Element Type

The recipe is mechanical: encode with the generated `toWire`, decode with the generated `fromWire`, and let the generated decoder own the violation paths. Because the generated `fromWire` already returns a `ZorphyBoundaryResult`, the codec is a thin adapter — no hand-rolled `is` checks, no manual `FieldViolation` construction, and no possibility of a leaked cast.

```dart
// The generated entity decoder is already a boundary decoder; adapt it.
final productCodec = ZfaCodec<Product>(
  encode: (product) => product.toWire(),
  decode: (raw) => Product.fromWire(raw),
);

final wire = AsyncSlice<Product>
    .ready(data: product, isRefreshing: true)
    .toWire(codec: productCodec);

final back = asyncSliceFromWire<Product>(wire, codec: productCodec);
back.fold(
  (slice) => print(slice),               // AsyncSliceReady<Product>
  (error) => print(error.violations),    // typed, pathed, never a TypeError
);
```

| Checklist item | Why it matters |
| --- | --- |
| Decode returns `BoundaryOk` / `BoundaryErr`, never throws | the boundary's contract is violation-not-throw |
| Reuse the generated `fromWire` for entities | paths and `schemaVersion` handling come for free |
| Keep `targetType` stable per codec | the matrix and proofs diff on it |
| Do not add fields to the slice envelope casually | the matrix's boundary column is the single contract |
| Pin depth behaviour in a test at `depth == maxDepth` | a `depth - 1` mutant is otherwise invisible |

Sources: [example/bin/zuraffa_core_example.dart](example/bin/zuraffa_core_example.dart#L865-L880), [async_slice.dart](lib/src/state/async_slice.dart#L14-L23)

## Where to Go Next

The slice's in-memory behaviour — keyed storage, patch drafts, and the idle → loading → ready → failed lifecycle that produces the values this page serialises — is in [Feature State, Patch Drafts and the Async Slice Lifecycle](18-feature-state-patch-drafts-and-the-async-slice-lifecycle). For the failure vocabulary that the boundary converts into, see [The Sealed Result Union and the AppFailure Variant Hierarchy](8-the-sealed-result-union-and-the-appfailure-variant-hierarchy), and for `Result.toAsyncSlice`, the bridge that yields only the ready and failed arms, see [Modelling Success and Failure with Result, Ok and Err](3-modelling-success-and-failure-with-result-ok-and-err). The proof machinery that consumes these codecs is documented in [Seeded Mutant Harnesses, Proof Suites and the Wire Capability Matrix](29-seeded-mutant-harnesses-proof-suites-and-the-wire-capability-matrix), the store-side decode seam in [Store Adapters, Deterministic Seeding and Fault Injection](17-store-adapters-deterministic-seeding-and-fault-injection), and the patch-envelope path that shares the matrix in [Full-Duplex Patch Streaming over Link Transports](27-full-duplex-patch-streaming-over-link-transports).