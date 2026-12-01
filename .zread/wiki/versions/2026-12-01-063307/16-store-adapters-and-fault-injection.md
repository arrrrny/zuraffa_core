The normalized [`ZfaStore`](15-zfastore-normalization-reactive-revisions-zfaquery-and-zfadocument.md) is deliberately *synchronous* and *non-throwing*: it mutates in-memory buckets and bumps a reactive revision, but it never speaks in the vocabulary a real backend uses — latency, timeouts, disk-full, decode errors. **Store adapters** close that gap. A `ZfaStoreAdapter<T>` is a typed, *failure-carrying* face over one entity type: every operation answers a `Result<T, AppFailure>` instead of throwing, so a consumer written against the adapter behaves identically whether the entity lives in memory, on disk, or behind a wire. Layered on top is the **`FaultInjectingStoreAdapter<T>`**, a decorator that replays queued `AppFailure`s per operation — the single seam the rest of the kernel (caches, sync outboxes, controllers) is tested against for its failure paths. This page explains the adapter contract (ZFC-012), the in-memory implementation with its atomic mock seeding, and the fault-injection decorator that makes deterministic failure testing possible without a bespoke stub per test.

Sources: [zfa_store_adapter.dart](../../../../lib/src/store/zfa_store_adapter.dart#L37-L68), [fault_injecting_store_adapter.dart](../../../../lib/src/store/fault_injecting_store_adapter.dart#L7-L25)

## The Adapter Contract: Five Operations, One Failure Vocabulary

At first principles, an adapter exists to *normalize a boundary*. The kernel's rule 4 (AGENTS.md) forbids a raw exception from ever crossing a boundary — every throw must become an `AppFailure`. The `ZfaStoreAdapter<T>` interface encodes that rule as a type: it is an `abstract interface class` whose five single-entity operations each return a `Future<Result<_, AppFailure>>`, never a bare value or a thrown error. A missing entity surfaces as an `Err` carrying `AppFailure.notFound`; a malformed seed surfaces as an `Err` carrying `AppFailure.storage`. The contract is bounded by the `ZfaStoreOp` enum, which names exactly the operations that can fail, and by a `ZfaMockSeedBuilder<T>` typedef that provides a reflection-free seeding seam.

The following diagram shows the two concrete implementations that satisfy this one interface — the real in-memory adapter and the fault-injecting decorator — both resolving keys, patches, and codecs through the same `ZorphyEntityDescriptor<T>`.

```mermaid
classDiagram
    class ZfaStoreAdapter~T~ {
        <<abstract interface>>
        +descriptor: ZorphyEntityDescriptor~T~
        +read(key) Result~T?, AppFailure~
        +readAll() Result~List~T~, AppFailure~
        +upsert(entity) Result~T, AppFailure~
        +patch(key, patch) Result~T, AppFailure~
        +delete(key) Result~bool, AppFailure~
    }
    class InMemoryZfaStore~T~ {
        -ZfaStore _store
        -ZorphyEntityDescriptor~T~ _descriptor
        +seedMocks(mockSeed, count) Result~List~T~, AppFailure~
    }
    class FaultInjectingStoreAdapter~T~ {
        -ZfaStoreAdapter~T~ delegate
        -Map~ZfaStoreOp, List~AppFailure~~ _faults
        +inject(op, failure) void
        +queuedFaults(op) int
    }
    ZfaStoreAdapter~T~ <|.. InMemoryZfaStore~T~
    ZfaStoreAdapter~T~ <|.. FaultInjectingStoreAdapter~T~
    FaultInjectingStoreAdapter~T~ o-- ZfaStoreAdapter~T~ : delegates to
```

The table below summarizes each operation's success and failure semantics as pinned by the interface and its in-memory implementation.

| Operation | Success (`Ok`) | Failure (`Err`) | Failure code |
|-----------|----------------|-----------------|--------------|
| `read(key)` | entity, or `null` if absent | (in-memory never fails) | — |
| `readAll()` | unmodifiable list of the type | (in-memory never fails) | — |
| `upsert(entity)` | the stored entity | descriptor cannot key it | `store.upsert.unsupported` |
| `patch(key, patch)` | the patched entity | absent key → `NotFoundFailure` | `store.missing` |
| `patch(key, patch)` | the patched entity | wrong runtime type in patch | `store.patch.invalid` |
| `delete(key)` | `true` if removed, `false` if absent | (in-memory never fails) | — |

Sources: [zfa_store_adapter.dart](../../../../lib/src/store/zfa_store_adapter.dart#L6-L68), [in_memory_zfa_store.dart](../../../../lib/src/store/in_memory_zfa_store.dart#L123-L184)

## The In-Memory Implementation and Atomic Mock Seeding

`InMemoryZfaStore<T>` is the failure-carrying face of the normalized store. It holds a `ZfaStore` and a `ZorphyEntityDescriptor<T>`, and routes every read, write, and delete through the store — so the store's reactivity (`ZfaDocument`, `ZfaQuery`, and any `ZfaComputed` reading them) still fires on every mutation the adapter performs. Because the underlying store does not throw for ordinary lookups, `read`, `readAll`, and `delete` wrap their results directly in `Ok`; the interesting behavior lives in `upsert` and `patch`, which guard the two throw sites a mis-wired descriptor can reach.

The most consequential method is **`seedMocks`**, the mock-first consumer's one call from an empty store to a populated one. It takes a tear-off of the generated `<Entity>MockData.single` (typed as `ZfaMockSeedBuilder<T>`) and writes `count` deterministic entities, where entity `index` is `mockSeed(seed: index)`. Its defining property is **atomicity**: the entire batch is built *and* every principal key is resolved **before the first write**, so a refused request never half-populates the store. A negative count, a builder that throws on any index, or an entity whose key the descriptor cannot resolve all leave the store exactly as it was — a typed refusal, never a partial state a caller must reason about.

```mermaid
flowchart TD
    A[seedMocks mockSeed, count] --> B{count < 0?}
    B -- yes --> E1[Err store.seed.invalid]
    B -- no --> C[Build 0..count-1 via mockSeed]
    C --> D{builder throws?}
    D -- yes --> E2[Err store.seed.invalid]
    D -- no --> F[Resolve every principalKeyOf]
    F --> G{key resolvable?}
    G -- no --> E3[Err store.seed.unsupported]
    G -- yes --> H[Upsert all into ZfaStore]
    H --> I[Ok unmodifiable list]
    E1 -. store untouched .-> Z[revision unchanged]
    E2 -. store untouched .-> Z
    E3 -. store untouched .-> Z
```

The `_storageFailure` helper is where rule 4 is honored at this boundary: it uses a deliberately broad `on Object` catch, because a descriptor mis-wire can throw *anything* — a `StateError` from a key accessor, a `TypeError` from `applyPatch` on decoded wire data, or an unexpected error from a generated field accessor. Narrowing to a type list would let the next unanticipated throw escape as a raw exception; `on Object` is the only bound that keeps the "never a raw exception" promise for an unknown throw site. The original error and stack trace are preserved through `AppFailure.from`'s structured log even though the wire-safe failure carries only the message.

Sources: [in_memory_zfa_store.dart](../../../../lib/src/store/in_memory_zfa_store.dart#L8-L102), [in_memory_zfa_store.dart](../../../../lib/src/store/in_memory_zfa_store.dart#L104-L121), [app_failure.dart](../../../../lib/src/failure/app_failure.dart#L118-L144)

## Fault Injection: Per-Operation FIFO Queues

`FaultInjectingStoreAdapter<T>` is a pure decorator: it `implements ZfaStoreAdapter<T>` and wraps a `delegate` of the same type. Its state is a single `Map<ZfaStoreOp, List<AppFailure>>` — one FIFO queue per operation. `inject(op, failure)` appends a failure to that operation's queue; `queuedFaults(op)` reports the depth; and each overridden operation calls a private `_take(op)` that dequeues the head of *its own* queue. When `_take` returns a fault, the method returns `Err(fault)` **without ever reaching the delegate**; when it returns `null`, the call passes through to the delegate unchanged.

Two design decisions make this seam precise rather than blunt. First, faults are **queued per operation, not globally** — a fault armed for `read` never leaks into `upsert`, so a test can make exactly the call it means to break fail. Second, faults are **FIFO within an operation**, so arming two reads surfaces them in injection order, and each fault is **consumed by exactly one call**: the delegate is reached on the very next call. Critically, the *very `AppFailure` instance* injected is returned to the caller (not a copy), so a test can assert `same(failure)` and a trace id planted on it survives intact.

```mermaid
sequenceDiagram
    participant Test
    participant FIA as FaultInjectingStoreAdapter
    participant Q as Fault queue (per op)
    participant D as InMemoryZfaStore (delegate)

    Test->>FIA: inject(read, TimeoutFailure)
    FIA->>Q: enqueue under ZfaStoreOp.read
    Test->>FIA: read("p1")
    FIA->>Q: _take(read)
    Q-->>FIA: TimeoutFailure (same instance)
    FIA-->>Test: Err(TimeoutFailure) — delegate NOT reached
    Test->>FIA: read("p1")
    FIA->>Q: _take(read) → null (empty)
    FIA->>D: read("p1")
    D-->>FIA: Ok(null)
    FIA-->>Test: Ok(null)
```

The table below contrasts the two adapters so their roles are unambiguous when composing a test or a production pipeline.

| Dimension | `InMemoryZfaStore<T>` | `FaultInjectingStoreAdapter<T>` |
|-----------|-----------------------|----------------------------------|
| Role | Real failure-carrying store face | Test decorator over any adapter |
| Backing | A live `ZfaStore` (reactive) | Its `delegate` adapter |
| Extra API | `seedMocks(...)`, `store` getter | `inject(...)`, `queuedFaults(...)` |
| Failure source | Descriptor mis-wires, absent keys | Explicitly queued `AppFailure`s |
| Reach delegate? | Always | Only when the op's queue is empty |
| Determinism | Data-dependent | Fully test-controlled, FIFO |

Sources: [fault_injecting_store_adapter.dart](../../../../lib/src/store/fault_injecting_store_adapter.dart#L19-L86), [fault_injecting_store_adapter_test.dart](../../../../test/unit/store/fault_injecting_store_adapter_test.dart#L64-L148)

## Why This Seam Exists: One Code Path for Every Backend

The payoff of the adapter contract is that a consumer — a read-through [`ZfaStoreCacheMiddleware`](19-read-through-cache-policies-and-zfastorecachemiddleware.md), a [`ZfaSyncOutbox`](22-offline-first-sync-zfasyncoutbox-and-three-way-patch-merging.md), or a use case — is written *once* against `ZfaStoreAdapter<T>` and its `Result`/`AppFailure` vocabulary. In production the delegate is an `InMemoryZfaStore` (or a future disk/wire adapter); in a failure-path test the delegate is the same in-memory adapter wrapped in a `FaultInjectingStoreAdapter`. Because the decorator returns the identical typed `AppFailure` a real backend would produce, the consumer's retry, cache, and reconciliation logic is exercised against realistic failures with no bespoke stub per test. This is the same explicit, reflection-free seam philosophy the [`ZfaTypeRegistry`](14-reflection-free-entity-descriptors-and-zfatyperegistry.md) uses: valid under AOT where `dart:mirrors` does not exist, and honoring rule 4's typed-failures-only mandate at every boundary.

Sources: [zfa_store_adapter.dart](../../../../lib/src/store/zfa_store_adapter.dart#L28-L45), [fault_injecting_store_adapter.dart](../../../../lib/src/store/fault_injecting_store_adapter.dart#L16-L18), [in_memory_zfa_store_test.dart](../../../../test/unit/store/in_memory_zfa_store_test.dart#L182-L197)

## Where to Go Next

Having seen how the store's failure-carrying face and its fault-injection decorator work, continue into the layers that consume them: [Read-Through Cache Policies and ZfaStoreCacheMiddleware](19-read-through-cache-policies-and-zfastorecachemiddleware.md) shows a middleware that caches only `Ok` results over such a pipeline, and [Offline-First Sync: ZfaSyncOutbox and Three-Way Patch Merging](22-offline-first-sync-zfasyncoutbox-and-three-way-patch-merging.md) exercises reconciliation against injected failures. For the reactive substrate these adapters mutate, revisit [ZfaStore Normalization, Reactive Revisions, ZfaQuery, and ZfaDocument](15-zfastore-normalization-reactive-revisions-zfaquery-and-zfadocument.md); for the failure and result types themselves, see [Sealed Result and AppFailure Type Hierarchy](06-sealed-result-and-appfailure-type-hierarchy.md).