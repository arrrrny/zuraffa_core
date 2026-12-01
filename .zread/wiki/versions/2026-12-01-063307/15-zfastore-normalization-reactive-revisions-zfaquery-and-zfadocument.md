The `ZfaStore` is the kernel's single in-memory source of truth: a **normalized, reactive entity container** that stores each entity exactly once, keyed by its principal key, and re-runs every derived read the instant a mutation lands. This page dissects the four interlocking pieces that make that promise hold under Dart AOT — the store's bucket normalization, its monotonic revision counter wired into the owner-keyed signal graph, the immutable `ZfaQuery` builder, and the `ZfaDocument` single-entity reactive handle — all resolved through a reflection-free descriptor with zero `dart:mirrors`.

## The Normalization Model: One Entity, One Slot

Normalization means an entity is stored **exactly once** and every reference to it resolves through its principal key rather than through a duplicated copy. The store realizes this with a two-level map whose *bucket identity* is the pair `(typeName, principal-key field name)`, and whose inner map is keyed by the entity's principal key. This is the architectural crux of the whole page: the bucket key is deliberately **not** `typeName` alone.

The reason is a concrete collision hazard. Two descriptors can legally share a `typeName` (registration is last-write-wins) while declaring *different* principal-key fields. If the store bucketed by `typeName` alone, an entity keyed on `id` and an entity keyed on `name` that happened to share a string value would silently overwrite one another, and `read`/`patch`/`delete` would resolve the wrong record. Pairing the principal-key field name into the bucket identity gives each descriptor its own keyspace, so cross-descriptor collisions are structurally impossible. The test suite pins this exact invariant with a `ProductByNameDescriptor` that shares `'Product'`'s `typeName` but keys on `name`.

```mermaid
graph TD
    Store["ZfaStore._data<br/>Map<(String,String), Map<Object,Object>>"]
    Store --> B1["Bucket ('Product', 'id')"]
    Store --> B2["Bucket ('Product', 'name')"]
    Store --> B3["Bucket ('Gadget', 'id')"]
    B1 --> E1["'p1' -> Product(id:p1)"]
    B1 --> E2["'shared' -> Product(id:shared)"]
    B2 --> E3["'shared' -> Product(name:shared)"]
    B3 --> E4["'g1' -> Gadget(id:g1)"]
```

The diagram above shows how two descriptors sharing the `typeName` `'Product'` occupy **separate buckets** because their principal-key field names differ (`id` vs `name`), so the shared key value `'shared'` addresses two distinct entities without collision. `readAll` deliberately aggregates *across* every bucket of a matching `typeName`, which is why a whole-type read still returns both `'Product'` entities while `delete` only ever touches the single addressed bucket.

| Operation | Bucket resolution | Key resolution | Bumps revision? |
|---|---|---|---|
| `upsert` | `(typeName, keyField)` via `putIfAbsent` | `descriptor.principalKeyOf(entity)` | Yes, always |
| `read` | exact bucket or `null` | `bucket[key]` | No (subscribes only) |
| `readAll` | every bucket where `key.$1 == typeName` | iterates all values | No (subscribes only) |
| `patch` | exact bucket or `null` | `bucket[key]` then `applyPatch` | Yes, only on hit |
| `delete` | exact bucket or `null` | `bucket.remove(key)` | Yes, only on removal |

Sources: [zfa_store.dart](../../../../lib/src/store/zfa_store.dart#L41-L51), [zfa_store.dart](../../../../lib/src/store/zfa_store.dart#L150-L156), [zfa_store_test.dart](../../../../test/unit/store/zfa_store_test.dart#L169-L220), [fixtures.dart](../../../../test/unit/store/fixtures.dart#L162-L182)

## Reactive Revisions: The Store as One More Signal

The store's reactivity is not a bespoke observer list — it is the **same owner-keyed reactive graph** the signals layer defines, with the store contributing a single `ZfaSignal<int>` revision counter as one more dependency. Every mutation calls `_bump`, which increments the signal; every `read`/`readAll` touches `_revision.value`, which — when executed inside a `ZfaComputed` or `ZfaEffect` — subscribes that node to the counter. The consequence is precise recompute: a derived node re-runs exactly when the store mutates, and not otherwise.

Two design decisions deserve emphasis. First, the counter is **monotonic and coarse**: it does not encode *which* entity changed, only *that* something changed, so any node that read the store recomputes on any mutation. This is the deliberate trade that keeps the store's reactive surface a single signal rather than per-entity fan-out. Second, the store is the **single owner of its reactive island**: pass `owner` to keep the store and every document/query derived from it on one GC root, or let the store mint a private owner. Because the signals layer keys nodes through a weak `Expando`, when the owner is collected the entire island — revision signal, derived computeds, and their subscription links — becomes unreachable with zero retained references.

```mermaid
sequenceDiagram
    participant Effect as ZfaEffect
    participant Doc as ZfaDocument._value (ZfaComputed)
    participant Store as ZfaStore
    participant Rev as ZfaSignal<int> _revision
    Effect->>Doc: value read
    Doc->>Store: read(descriptor, key)
    Store->>Rev: _revision.value (subscribe)
    Note over Doc,Rev: computed now depends on revision
    Store->>Rev: _bump() on mutation
    Rev-->>Doc: schedule recompute
    Doc-->>Effect: schedule re-run
```

The sequence above traces the dependency wiring: the computed subscribes to the revision the first time it reads, and a later `_bump` propagates through the signal graph to re-run the effect. The revision is also exposed as a public getter so a host can key derived caches off it or assert a mutation happened without diffing the whole store.

| Concern | Mechanism | Guaranteed behavior |
|---|---|---|
| Change notification | `ZfaSignal<int> _revision` + `_bump` | Monotonic increment per mutation |
| Read subscription | `_revision.value` inside `read`/`readAll` | Node recomputes on next mutation |
| Island lifetime | `owner` param → weak `Expando` | Zero retained refs after owner GC |
| Coalescing | `zfaBatch` (signals layer) | One flush per outermost batch |

Sources: [zfa_store.dart](../../../../lib/src/store/zfa_store.dart#L28-L61), [zfa_store.dart](../../../../lib/src/store/zfa_store.dart#L82-L106), [zfa_signals.dart](../../../../lib/src/signals/zfa_signals.dart#L1-L47), [zfa_store_test.dart](../../../../test/unit/store/zfa_store_test.dart#L261-L276)

## ZfaQuery: An Immutable, Reactive Builder

`ZfaQuery<T>` is a **chainable, immutable builder** over one descriptor's type. Its two refinements — `where` (a typed `ZorphyFilter`) and `orderBy` (a `ZorphySort`) — each return a **new** query rather than mutating in place, so a single base query can branch into several refined queries without interference. Predicates and sorts are built from the generated `<Entity>Fields` descriptors, never from reflection, which keeps the whole path AOT-safe.

The reactive contract is inherited, not reimplemented: `all()` reads through `ZfaStore.readAll`, so inside a `ZfaComputed`/`ZfaEffect` the query result recomputes when the store changes. Evaluation is in-memory and deterministic — filter first via `where`, then apply each sort in sequence, with the **last** `orderBy` acting as the primary key (a stable multi-key sort where earlier sorts break ties). The returned list is unmodifiable, so callers cannot mutate the store's view.

```mermaid
graph LR
    Q0["store.query(descriptor)"] --> W["where(filter)<br/>new query"]
    Q0 --> O["orderBy(sort)<br/>new query"]
    W --> W2["where(filter2)<br/>new query"]
    W2 --> A["all()"]
    O --> A
    A --> R["readAll -> filter -> sort -> unmodifiable"]
```

| Builder method | Signature | Effect | Mutates receiver? |
|---|---|---|---|
| `where` | `ZfaQuery<T> where(ZorphyFilter<T>)` | Adds an AND-ed predicate | No — returns new |
| `orderBy` | `ZfaQuery<T> orderBy(ZorphySort<T>)` | Appends a sort (last = primary) | No — returns new |
| `all` | `List<T> all()` | `readAll` → filter → sort → unmodifiable | No — terminal read |

Sources: [zfa_query.dart](../../../../lib/src/store/zfa_query.dart#L5-L63), [zfa_query_test.dart](../../../../test/unit/store/zfa_query_test.dart#L66-L110), [product.dart](../../../../example/lib/product.dart#L169-L199)

## ZfaDocument: The Single-Entity Reactive Handle

A `ZfaDocument<T>` is the **single-entity view** of the normalized store. Its `value` is backed by a `ZfaComputed<T?>` whose compute closure is `store.read(descriptor, key)`, so the document recomputes exactly when the store changes — the same computed-subscribes-to-revision mechanism described above. Reads (`value`, `exists`) flow through the computed; writes (`update`, `patch`, `delete`) go **back through the store**, keyed by the descriptor. The document never mutates an entity in place, which preserves the one-entity-one-slot invariant: all mutation funnels through the store's `upsert`/`patch`/`delete` and therefore through `_bump`.

The document is scoped to the store's `owner`, so it lives and dies with the store's reactive island. `exists` is derived (`value != null`), meaning a document over an absent key reads `null` and reports `exists == false` until an `upsert` populates it — at which point the effect re-runs and `exists` flips to `true`.

| Member | Kind | Backing | Writes through store? |
|---|---|---|---|
| `value` | read | `ZfaComputed<T?>` | No |
| `exists` | read | `value != null` | No |
| `key` | read | `_key` | No |
| `update` | write | `store.upsert` | Yes |
| `patch` | write | `store.patch` | Yes |
| `delete` | write | `store.delete` | Yes |

Sources: [zfa_document.dart](../../../../lib/src/store/zfa_document.dart#L6-L55), [zfa_document_test.dart](../../../../test/unit/store/zfa_document_test.dart#L20-L82), [zuraffa_core_example.dart](../../../../example/bin/zuraffa_core_example.dart#L212-L222)

## The Reflection-Free Seam: ZfaTypeRegistry

Underpinning all four pieces is `ZfaTypeRegistry`, the explicit descriptor lookup that replaces runtime type discovery. Dart AOT has no `dart:mirrors`, so a generic container cannot discover an entity's descriptor from a type at runtime; the registry closes that gap by explicit, code-generated registration keyed on `ZorphyEntityDescriptor.typeName`, with last-write-wins semantics so a test or hot-swap can replace a descriptor without rebuilding. A missing registration surfaces as a typed `AppFailure.notFound` (code `registry.missing`) rather than a raw cast — a wiring error treated as a first-class failure. The store resolves any entity's principal key, diff, patch, and wire codec purely through the registered descriptor, which is what makes `ZfaStore`, `ZfaQuery`, and `ZfaDocument` valid under AOT.

Sources: [zfa_type_registry.dart](../../../../lib/src/store/zfa_type_registry.dart#L5-L62), [zfa_store.dart](../../../../lib/src/store/zfa_store.dart#L8-L15)

## Where to Go Next

The store's failure-carrying, async face — `InMemoryZfaStore` and `ZfaStoreAdapter` with per-operation fault injection — is covered in [Store Adapters and Fault Injection](16-store-adapters-and-fault-injection.md). The descriptor and registry that make reflection-free resolution possible are detailed in [Reflection-Free Entity Descriptors and ZfaTypeRegistry](14-reflection-free-entity-descriptors-and-zfatyperegistry.md), while the underlying owner-keyed graph the revision signal plugs into is explained in [Owner-Keyed Reactive Graph: ZfaSignal, ZfaComputed, and ZfaEffect](12-owner-keyed-reactive-graph-zfasignal-zfacomputed-and-zfaeffect.md) and its scheduling in [Signal Scheduling, Batch Transactions, and Re-entrancy Guards](13-signal-scheduling-batch-transactions-and-re-entrancy-guards.md). For the read-through cache that layers over these store reads, see [Read-Through Cache Policies and ZfaStoreCacheMiddleware](19-read-through-cache-policies-and-zfastorecachemiddleware.md).