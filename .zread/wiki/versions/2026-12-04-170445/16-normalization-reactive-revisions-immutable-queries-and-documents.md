The `ZfaStore` is the kernel's single in-memory source of truth for entity data. It stores every entity **exactly once**, keyed by its principal key, and exposes three coordinated faces over that one dataset: a monotonically increasing **revision** that drives reactivity, chainable **immutable queries** for multi-entity reads, and single-entity **documents** that stay live as the store mutates. This page explains how those four ideas — normalization, reactive revisions, immutable queries and documents — fit together into one reflection-free reactive container (ZFC-008). It assumes you already understand the owner-keyed reactive graph; if not, read [The Owner-Keyed Reactive Graph: Signal, Computed and Effect](13-the-owner-keyed-reactive-graph-signal-computed-and-effect) first.

## Normalization: One Entity, One Slot

Normalization means an entity is held **once**, addressed by its principal key, and every reference to it resolves through that key rather than through a duplicated copy. The store buckets its data by a composite key — the pair of the descriptor's `typeName` **and** the name of its principal-key field — not by `typeName` alone. This is a deliberate correctness decision: two descriptors can legally share a `typeName` (registration is last-write-wins) while keying on different fields, and a `typeName`-only bucket would let their entities silently overwrite each other. By folding the principal-key field name into the bucket identity, each descriptor's entities occupy their own space and `read`/`patch`/`delete` always resolve the intended record.

```mermaid
graph TD
    Store["ZfaStore._data<br/>Map<(typeName, keyField), Map<key, entity>>"]
    Store --> B1["('Product', 'id')"]
    Store --> B2["('Product', 'name')"]
    Store --> B3["('Gadget', 'id')"]
    B1 --> E1["'p1' -> Product(id:p1)"]
    B1 --> E2["'p2' -> Product(id:p2)"]
    B2 --> E3["'shared' -> Product(name:shared)"]
    B3 --> E4["'g1' -> Gadget(id:g1)"]
```

Every mutation resolves the target bucket through `_bucketKeyFor`, and every write ends by calling `_bump`. The `readAll` operation is the one place normalization is deliberately relaxed on read: it aggregates **every** bucket whose `typeName` matches, so a whole-type read spans both `('Product','id')` and `('Product','name')` while skipping other types entirely.

| Operation | Bucket resolution | Notifies subscribers | Absent target |
| --- | --- | --- | --- |
| `upsert` | `_bucketKeyFor(descriptor)` | Yes (`_bump`) | Creates bucket |
| `read` / `readAll` | `_bucketKeyFor` / `typeName` scan | No (subscribes) | `null` / empty list |
| `patch` | `_bucketKeyFor(descriptor)` | Yes, only if present | `null` |
| `delete` | `_bucketKeyFor(descriptor)` | Yes, only if removed | `false` |

Sources: [zfa_store.dart](lib/src/store/zfa_store.dart#L10-L53), [zfa_store.dart](lib/src/store/zfa_store.dart#L208-L214), [zfa_store_test.dart](test/unit/store/zfa_store_test.dart#L169-L259)

## Reactive Revisions: One Counter Behind Every Read

Reactivity in the store reduces to a single owner-keyed `ZfaSignal<int>` — the **revision**. It starts at `0` and every successful mutation increments it via `_bump`. Crucially, `read` and `readAll` touch `_revision.value` before returning their result. Because reading a signal's `value` inside a `ZfaComputed` or `ZfaEffect` subscribes that node to the signal, any computed or effect that reads through the store becomes a subscriber of the revision. The next mutation bumps the counter, schedules those subscribers, and they recompute — the store is simply one more dependency in the same reactive graph the signals layer defines.

```mermaid
sequenceDiagram
    participant Effect as ZfaEffect
    participant Doc as ZfaDocument/Query
    participant Store as ZfaStore
    participant Rev as ZfaSignal<int> (revision)
    Effect->>Doc: value / all()
    Doc->>Store: read / readAll
    Store->>Rev: read _revision.value (subscribe)
    Rev-->>Effect: dependency recorded
    Note over Store: mutation (upsert/patch/delete)
    Store->>Rev: _bump() -> value + 1
    Rev-->>Effect: schedule -> re-run
```

The revision is also exposed publicly as `store.revision`, so a host can key a derived cache off it or assert that a mutation happened without diffing the whole store. Note the granularity trade-off: the counter is **store-wide**, not per-entity, so any mutation wakes every store subscriber even if the specific entity a document tracks was untouched — the document's `ZfaComputed` simply re-reads and returns the same cached value when its key is unchanged.

Sources: [zfa_store.dart](lib/src/store/zfa_store.dart#L36-L63), [zfa_store.dart](lib/src/store/zfa_store.dart#L84-L108), [zfa_signals.dart](lib/src/signals/zfa_signals.dart#L127-L158), [zfa_store_test.dart](test/unit/store/zfa_store_test.dart#L261-L276)

## Immutable Queries: Composable, Branchable Builders

A `ZfaQuery` is a typed, chainable builder over one descriptor's entities. Its defining property is **immutability**: `where` and `orderBy` each return a *new* query rather than mutating the receiver, so a single base query can branch into several refined queries without interference. Filters and sorts are built from the generated `<Entity>Fields` handles (`ZorphyField`) and `ZorphySort` values — never from reflection — and the sort list is defensively copied into an unmodifiable list at construction.

```dart
final base = store.query(Product.descriptor);
final cheap = base.where(ProductFields.price.lessThan(100));
final cheapByPrice = cheap.orderBy(ProductFields.price.asc());
final cheapByName = cheap.orderBy(ProductFields.name.asc());
// base, cheap are unchanged; each branch is independent.
```

Evaluation happens in `all()`, which reads through `ZfaStore.readAll` (and therefore subscribes to the revision), applies the filter, then applies each sort **in sequence** — meaning the *last* `orderBy` call is the primary ordering key. The result is always wrapped in `List.unmodifiable`, so callers cannot mutate the returned collection in place.

| Builder method | Effect | Returns |
| --- | --- | --- |
| `where(filter)` | Adds a predicate (conjoined with any prior) | New `ZfaQuery` |
| `orderBy(sort)` | Appends a sort key; last call is primary | New `ZfaQuery` |
| `all()` | Reads, filters, sorts, freezes | `List<T>` (unmodifiable) |

Sources: [zfa_query.dart](lib/src/store/zfa_query.dart#L5-L64), [zfa_query_test.dart](test/unit/store/zfa_query_test.dart#L38-L110), [fixtures.dart](test/unit/store/fixtures.dart#L368-L402)

## Documents: A Live Single-Entity View

A `ZfaDocument` is the single-entity counterpart to the query. It wraps one principal key in a `ZfaComputed<T?>` whose compute function is `store.read(descriptor, key)`. Because that read subscribes the computed to the store's revision, the document's `value` recomputes exactly when the store changes — a document opened before an entity exists reads `null`, then reflects the entity the moment it is upserted, and reverts to `null` when it is deleted. Writes never mutate the entity in place: `update`, `patch` and `delete` all route back through the store keyed by the descriptor, so a single mutation path drives both persistence and notification.

```mermaid
graph LR
    Doc["ZfaDocument.value"] --> C["ZfaComputed<T?>"]
    C --> R["store.read(descriptor, key)"]
    R --> Rev["revision signal"]
    Doc --> W["update / patch / delete"]
    W --> Store["ZfaStore mutation -> _bump"]
    Store --> Rev
```

| Member | Reads / writes | Reactive |
| --- | --- | --- |
| `value` | `ZfaComputed` over `store.read` | Yes — recomputes on revision |
| `exists` | `value != null` | Yes |
| `key` | The addressed principal key | No |
| `update` / `patch` / `delete` | Delegate to `ZfaStore` | Triggers `_bump` |

Sources: [zfa_document.dart](lib/src/store/zfa_document.dart#L6-L55), [zfa_store.dart](lib/src/store/zfa_store.dart#L202-L206), [zfa_document_test.dart](test/unit/store/zfa_document_test.dart#L20-L82)

## How the Four Pieces Cohere

The four concepts are layers of one design. **Normalization** fixes where data lives (once, keyed, bucketed by type + key field). **Reactive revisions** make any change to that data observable through one counter. **Documents** and **queries** are the two read surfaces over the normalized data — single-entity and multi-entity — and both subscribe to the revision, so both stay live inside computeds and effects. All of it resolves keys, diffs, patches and codecs through the registered descriptor, keeping the store valid under AOT with zero `dart:mirrors`.

To go deeper, follow the state-and-reactivity thread: the descriptor machinery the store leans on is covered in [Reflection-Free Entity Descriptors and the Type Registry](15-reflection-free-entity-descriptors-and-the-type-registry); the failure-carrying adapter and deterministic seeding that wrap this store are in [Store Adapters, Deterministic Seeding and Fault Injection](17-store-adapters-deterministic-seeding-and-fault-injection); and the async, patch-based feature slices built on top are in [Feature State, Patch Drafts and the Async Slice Lifecycle](18-feature-state-patch-drafts-and-the-async-slice-lifecycle).