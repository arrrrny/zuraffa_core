The normalized `ZfaStore` is the kernel's reactive source of truth, but a consumer — a cache layer, a sync outbox, a controller, or a test harness — should never depend on the concrete store. This page documents the **adapter seam (ZFC-012)** that wraps any store behind a typed, failure-carrying contract, the **deterministic seeding** path that turns an empty store into a populated one from generated `<Entity>MockData`, and the **fault-injection decorator** that lets a test make exactly the call it means to break fail. Together these three pieces form the failure-path seam the rest of the kernel is written against: the same code runs unchanged whether an entity lives in memory, on disk, or behind a wire.

## The Adapter Contract: One Typed Face Over Any Backend

The foundation is `ZfaStoreAdapter<T>`, an `abstract interface class` that exposes six single-entity operations — `read`, `readAll`, `decode`, `upsert`, `patch`, `delete` — each answering a `Result<T, AppFailure>` rather than a raw value or a thrown exception. The contract's central promise is that **a raw exception never crosses the adapter boundary**: a missing entity is an `Err` carrying `AppFailure.notFound`, and a malformed seed is an `Err` carrying `AppFailure.storage`. Because every operation resolves keys, patches and codecs through the injected `ZorphyEntityDescriptor<T>`, the adapter is fully reflection-free and valid under AOT where `dart:mirrors` does not exist. Sources: [zfa_store_adapter.dart](lib/src/store/zfa_store_adapter.dart#L40-L79)

Two supporting types complete the seam. `ZfaStoreOp` is an `enum` naming the six operations that can fail, and it exists specifically so a fault can be armed **per operation** — a fault queued for `read` never leaks into `upsert`. `ZfaMockSeedBuilder<T>` is a `typedef` for `T Function({int seed})`, the tear-off shape of the generated `<Entity>MockData.single` static method; passing the tear-off (never the generated class by name) is the same explicit, AOT-safe seam the type registry uses. Sources: [zfa_store_adapter.dart](lib/src/store/zfa_store_adapter.dart#L6-L38)

The following diagram shows how the three concrete players relate: the interface sits at the top, the in-memory adapter is the real backing implementation, and the fault-injecting adapter is a transparent decorator that wraps any `ZfaStoreAdapter` and forwards to its `delegate`.

```mermaid
classDiagram
    class ZfaStoreAdapter~T~ {
        <<interface>>
        +descriptor
        +read(key) Result~T?,AppFailure~
        +readAll() Result~List~T~,AppFailure~
        +decode(raw) Result~T,AppFailure~
        +upsert(entity) Result~T,AppFailure~
        +patch(key, patch) Result~T,AppFailure~
        +delete(key) Result~bool,AppFailure~
    }
    class InMemoryZfaStore~T~ {
        -ZfaStore _store
        +seedMocks(mockSeed, count) Result~List~T~,AppFailure~
    }
    class FaultInjectingStoreAdapter~T~ {
        +ZfaStoreAdapter delegate
        +inject(op, failure)
        +queuedFaults(op) int
    }
    ZfaStoreAdapter <|.. InMemoryZfaStore
    ZfaStoreAdapter <|.. FaultInjectingStoreAdapter
    FaultInjectingStoreAdapter o-- ZfaStoreAdapter : delegates to
```

Sources: [zfa_store_adapter.dart](lib/src/store/zfa_store_adapter.dart#L49-L79), [fault_injecting_store_adapter.dart](lib/src/store/fault_injecting_store_adapter.dart#L19-L31)

## The In-Memory Adapter: Reactivity Preserved Through the Seam

`InMemoryZfaStore<T>` is the concrete adapter over one entity type of a `ZfaStore`. It is a thin, failure-carrying face: every `read`, `write` and `delete` is forwarded to the underlying `ZfaStore`, so the store's reactivity — `ZfaDocument`, `ZfaQuery`, and any `ZfaComputed` reading them — still fires on every mutation the adapter performs. The store's revision counter is bumped by each mutating call, and reactive nodes subscribed through `read`/`readAll` recompute on the next change. Sources: [in_memory_zfa_store.dart](lib/src/store/in_memory_zfa_store.dart#L8-L40), [zfa_store.dart](lib/src/store/zfa_store.dart#L19-L29)

What the adapter adds over the raw store is **typed failure normalization at a kernel boundary**. The store's `upsert` and `patch` can throw when a mis-wired descriptor cannot resolve a principal key or when a decoded patch value has the wrong runtime type; the adapter catches these with a deliberately broad `on Object` clause and converts them into `AppFailure.storage` carrying a stable code. The breadth is intentional — a descriptor mis-wire can throw anything (`StateError`, `TypeError`, or an unexpected error from a generated accessor), and only `on Object` keeps the "never a raw exception" promise for an unknown throw site (AGENTS.md rule 4). The `patch` path additionally maps an absent key to a non-retryable `NotFoundFailure` with code `store.missing`. Sources: [in_memory_zfa_store.dart](lib/src/store/in_memory_zfa_store.dart#L104-L121), [in_memory_zfa_store.dart](lib/src/store/in_memory_zfa_store.dart#L137-L183)

The table below summarizes each adapter operation, its success value, and the typed failure it produces when the backing store cannot satisfy it.

| Operation | Success (`Ok`) | Failure (`Err`) | Failure code |
|-----------|----------------|-----------------|--------------|
| `read(key)` | entity or `null` | — (absent is `Ok(null)`) | — |
| `readAll()` | unmodifiable `List<T>` | — | — |
| `decode(raw)` | migrated `T` | `BoundaryViolationFailure` | — |
| `upsert(entity)` | the stored entity | `StorageFailure` | `store.upsert.unsupported` |
| `patch(key, patch)` | the patched entity | `NotFoundFailure` / `StorageFailure` | `store.missing` / `store.patch.invalid` |
| `delete(key)` | `true` if removed, else `false` | — | — |

Sources: [in_memory_zfa_store.dart](lib/src/store/in_memory_zfa_store.dart#L123-L187)

## Deterministic Seeding from `<Entity>MockData`

`seedMocks` is the mock-first consumer's one call from an empty store to a populated one. It takes a `ZfaMockSeedBuilder<T>` tear-off and writes `count` entities, where entity `index` is `mockSeed(seed: index)`. Because the seed sequence is the deterministic `0, 1, …, count - 1` that both the generated `<Entity>MockData.single` and `.list` walk, a test that seeds and a test that asserts the same seeds agree without any shared fixture. The generated namespace makes this concrete: `ProductMockData.single({int seed = 0})` builds an entity purely from `seed`, and `list({int count = 10})` is `List.generate(count, (index) => single(seed: index))`. Sources: [in_memory_zfa_store.dart](lib/src/store/in_memory_zfa_store.dart#L42-L58), [product.g.dart](example/lib/product.g.dart#L376-L389)

The seeding contract is **fail-closed and atomic**. The entire batch is built and every principal key is resolved **before the first write**, so a refused request never half-populates a store. Three distinct refusals each leave the store exactly as it was: a negative `count` (code `store.seed.invalid`), a `mockSeed` that throws on any index (also `store.seed.invalid`), and an entity whose principal key the descriptor cannot resolve (code `store.seed.unsupported`). The tests pin the atomicity precisely — a builder that throws on seed `k` leaves `store.revision` at `0`, proving nothing was committed. Re-seeding the same seeds replaces rather than duplicates, because `upsert` is keyed by principal key. Sources: [in_memory_zfa_store.dart](lib/src/store/in_memory_zfa_store.dart#L59-L102), [in_memory_zfa_store_test.dart](test/unit/store/in_memory_zfa_store_test.dart#L135-L180)

```mermaid
flowchart TD
    A[seedMocks: mockSeed, count] --> B{count < 0?}
    B -- yes --> E1[Err store.seed.invalid]
    B -- no --> C[Build 0..count-1 via mockSeed]
    C --> D{builder threw?}
    D -- yes --> E2[Err store.seed.invalid]
    D -- no --> F[Resolve every principalKeyOf]
    F --> G{key resolvable?}
    G -- no --> E3[Err store.seed.unsupported]
    G -- yes --> H[Upsert all entities]
    H --> I[Ok unmodifiable list]
    E1 -. store untouched .-> Z[(revision unchanged)]
    E2 -. store untouched .-> Z
    E3 -. store untouched .-> Z
```

Sources: [in_memory_zfa_store.dart](lib/src/store/in_memory_zfa_store.dart#L55-L102)

Determinism is not merely a test convenience; it is a **release invariant**. The wire-capability matrix defines the field-kind × (boundary codec, patch envelope, mock seeder) grid once, and the mock-seeder column asserts a representative sample of the seed value a generated `<Entity>MockData` fixture produces, so a drift in the generator's seeder is caught at the gate rather than in production. Sources: [wire_capability_matrix_test.dart](test/release/wire_capability_matrix_test.dart#L11-L24)

## Fault Injection: Per-Operation FIFO Queues

`FaultInjectingStoreAdapter<T>` is a `final class` decorator that implements `ZfaStoreAdapter<T>` by wrapping any delegate. Its `inject(op, failure)` method queues one `AppFailure` for the next call of a given `ZfaStoreOp`, and that fault is consumed by **exactly that call** — the delegate is never reached, and the following call runs normally. Queues are FIFO per operation, so a test can arm two reads and watch them surface in order. The injected instance is returned verbatim (not a copy), so a test can assert `same(failure)` and a trace id planted on it survives. Sources: [fault_injecting_store_adapter.dart](lib/src/store/fault_injecting_store_adapter.dart#L7-L42)

Internally the decorator holds a `Map<ZfaStoreOp, List<AppFailure>>`. Each overridden operation calls a private `_take(op)` that dequeues the head of that operation's queue (or returns `null` when empty); if a fault is present it short-circuits to `Result.err(fault)`, otherwise it forwards to `delegate`. `queuedFaults(op)` reports the current depth for assertions. Because the queue is keyed by `ZfaStoreOp`, arming a `read` fault leaves `upsert`, `readAll`, `patch` and `delete` untouched — the property the tests call "a fault is queued per operation, not globally." Sources: [fault_injecting_store_adapter.dart](lib/src/store/fault_injecting_store_adapter.dart#L44-L92), [fault_injecting_store_adapter_test.dart](test/unit/store/fault_injecting_store_adapter_test.dart#L107-L148)

This decorator is the reason the rest of the kernel needs no bespoke per-test stub. A cache, a sync outbox or a controller is exercised against the same typed `AppFailure` a real backend would produce, and the `decode` operation is faultable through the same seam — an injected decode fault surfaces instead of the delegate and leaves the queue empty. The `ZfaStoreOp` enum has exactly six values, a fact pinned by the public-surface release test. Sources: [fault_injecting_store_adapter.dart](lib/src/store/fault_injecting_store_adapter.dart#L58-L63), [zfa_store_decode_test.dart](test/unit/store/zfa_store_decode_test.dart#L158-L172), [public_surface_test.dart](test/release/public_surface_test.dart#L183-L203)

The sequence below traces a single injected `read` fault: the test arms the queue, the first `read` consumes the fault without touching the delegate, and the second `read` passes through to the real store.

```mermaid
sequenceDiagram
    participant Test
    participant Inj as FaultInjectingStoreAdapter
    participant Del as InMemoryZfaStore
    Test->>Inj: inject(read, timeoutFailure)
    Note over Inj: _faults[read] = [timeoutFailure]
    Test->>Inj: read("p1")
    Inj->>Inj: _take(read) -> timeoutFailure
    Inj-->>Test: Err(same timeoutFailure)
    Note over Del: delegate never reached
    Test->>Inj: read("p1")
    Inj->>Inj: _take(read) -> null
    Inj->>Del: read("p1")
    Del-->>Inj: Ok(null)
    Inj-->>Test: Ok(null)
```

Sources: [fault_injecting_store_adapter.dart](lib/src/store/fault_injecting_store_adapter.dart#L44-L92), [fault_injecting_store_adapter_test.dart](test/unit/store/fault_injecting_store_adapter_test.dart#L64-L92)

## Failure Taxonomy at the Seam

Every failure surfaced through these adapters is a variant of the sealed `AppFailure` union, so a `switch` over it is exhaustive with zero default arms. The store seam relies on three families in particular: `StorageFailure` (retryable) for seeding and mis-wired descriptors, `NotFoundFailure` (non-retryable) for a `patch` on an absent key, and `BoundaryViolationFailure` for a malformed `decode`. A raw error is normalized deterministically through `AppFailure.from`: an existing `AppFailure` passes through unchanged, a `TimeoutException` becomes a retryable `TimeoutFailure`, and anything else becomes a non-retryable `UnexpectedFailure` — with the original error and stack trace logged so the throw-site link survives even though only the message crosses the wire. Sources: [app_failure.dart](lib/src/failure/app_failure.dart#L17-L45), [app_failure.dart](lib/src/failure/app_failure.dart#L118-L144)

| Failure family | Retryable | Where the seam produces it |
|----------------|-----------|----------------------------|
| `StorageFailure` | yes | `seedMocks` refusals, `upsert`/`patch` mis-wire |
| `NotFoundFailure` | no | `patch` on an absent key (`store.missing`) |
| `BoundaryViolationFailure` | no | `decode` of a malformed payload |
| `TimeoutFailure` | yes | injected via `FaultInjectingStoreAdapter` |

Sources: [in_memory_zfa_store.dart](lib/src/store/in_memory_zfa_store.dart#L157-L183), [zfa_store.dart](lib/src/store/zfa_store.dart#L189-L199), [fault_injecting_store_adapter_test.dart](test/unit/store/fault_injecting_store_adapter_test.dart#L64-L85)

## Where the Seam Sits and What Comes Next

The adapter layer is deliberately narrow: it adds typed failures, deterministic seeding and fault injection on top of the reactive store, without altering the store's normalization or reactivity. The store's internal bucketing (keyed by `(typeName, principalKeyField.name)` so descriptors that share a `typeName` never collide) and its schema-migration `decode` are documented separately, as are the reactive documents and queries the adapter reads through. Sources: [zfa_store.dart](lib/src/store/zfa_store.dart#L43-L53), [zfa_store.dart](lib/src/store/zfa_store.dart#L146-L200)

To build on this foundation, continue with [Normalization, Reactive Revisions, Immutable Queries and Documents](16-normalization-reactive-revisions-immutable-queries-and-documents) for the store internals the adapter wraps, then [Feature State, Patch Drafts and the Async Slice Lifecycle](18-feature-state-patch-drafts-and-the-async-slice-lifecycle) and [Async Slice Wire Codecs and Typed Boundary Decoding](19-async-slice-wire-codecs-and-typed-boundary-decoding) for the consumers that depend on this seam. For the proof-side use of deterministic seeds and seeded mutants, see [Proof Primitives: Virtual Clock, Leak Detector, Fuzz Runner, Differential Gate](28-proof-primitives-virtual-clock-leak-detector-fuzz-runner-differential-gate) and [Seeded Mutant Harnesses, Proof Suites and the Wire Capability Matrix](29-seeded-mutant-harnesses-proof-suites-and-the-wire-capability-matrix). The dependency-floor and typed-failure rules that constrain this layer are stated in [Non-Negotiable Rules: Dependency Floor, Sealed Types, Allowlisted Surface](7-non-negotiable-rules-dependency-floor-sealed-types-allowlisted-surface), and the sealed failure union itself in [The Sealed Result Union and the AppFailure Variant Hierarchy](8-the-sealed-result-union-and-the-appfailure-variant-hierarchy).