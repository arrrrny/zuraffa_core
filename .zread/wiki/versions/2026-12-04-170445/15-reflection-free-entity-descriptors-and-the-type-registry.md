Dart's ahead-of-time (AOT) compilation ships no `dart:mirrors`, so a generic container cannot ask an object "which type are you, and how do I read your identity, fields, or wire form?" at runtime. Zuraffa answers that gap the same way it answers every other gap in the kernel: with an **explicit, code-generated seam** rather than reflection. This page explains that seam — the `ZorphyEntityDescriptor` contract, the `ZfaTypeRegistry` that indexes descriptors by name, and the way the normalized `ZfaStore` resolves keys, diffs, patches and wire codecs purely through a registered descriptor. It is the foundation the [Normalization, Reactive Revisions, Immutable Queries and Documents](16-normalization-reactive-revisions-immutable-queries-and-documents) page builds on, and it is tagged **ZFC-008** throughout the source.

Sources: [zfa_type_registry.dart](lib/src/store/zfa_type_registry.dart#L1-L20), [zfa_store.dart](lib/src/store/zfa_store.dart#L10-L17)

## The AOT Constraint That Shapes Everything

The design premise is stated at the top of the registry: because Dart AOT has no `dart:mirrors`, a generic container cannot discover an entity's descriptor from a type at runtime, so the kernel closes the gap by an **explicit, code-generated registration**. Each generated `@ZorphyEntity` carries a `static const <Entity>descriptor`, and the application registers those descriptors once at startup; a `ZfaStore` then resolves any entity's principal key, fields, diff, patch and wire codec purely through the registered descriptor — no `runtimeType` switch, valid under AOT. This is a direct consequence of the kernel's dependency floor and sealed-by-default rules, which forbid both heavyweight reflection packages and loose dynamic dispatch.

Sources: [zfa_type_registry.dart](lib/src/store/zfa_type_registry.dart#L5-L20), [zfa_store.dart](lib/src/store/zfa_store.dart#L10-L17)

The alternative — a `switch (entity.runtimeType)` ladder — is exactly what the framework rejects. It is brittle (a new entity silently falls through), it defeats tree-shaking, and it reintroduces the reflective coupling AOT was meant to remove. The descriptor inverts the dependency: the generic algorithm depends only on the `ZorphyEntityDescriptor<T>` interface, and the generated `_<Entity>Descriptor` supplies the concrete, type-safe closures. The annotation package frames the descriptor as "the first generic seam over two surfaces that are static on generated types" — `fromWire` on the entity and `diff` on the patch — so a caller holding only the descriptor can round-trip an entity it never names concretely.

Sources: [zfa_type_registry.dart](lib/src/store/zfa_type_registry.dart#L5-L15), [product.g.dart](example/lib/product.g.dart#L20-L21)

## Anatomy of an Entity Descriptor

`ZorphyEntityDescriptor<T>` is an `abstract interface class` bounded by `T extends ZorphyEntityBase`. It is **heterogeneous by construction**: one entity carries fields of many types, so the principal key and every field are widened to `Object?` on read, and the generated descriptor supplies the typed extractor closures that cast back to the real field type. The table below enumerates the contract members and the generated `_ProductDescriptor` implementation of each, so you can see precisely what codegen emits for a two-field-plus-id entity.

| Member | Contract role | Generated `_ProductDescriptor` behavior |
| --- | --- | --- |
| `typeName` | Stable name the generator emits; the registry key | Returns `'Product'` |
| `schemaVersion` | Current wire-envelope version | Returns `1` |
| `migrateWire` | Optional upcaster `(raw, fromVersion)` | `null` when no migration exists |
| `principalKeyField` | The `Field` identity is read from (`#id`) | A `Field` over `id` with get/set closures |
| `fields` | Every visible field, declaration order | `[id, name, price]` field list |
| `diff(previous, next)` | Generic name for `<Entity>Patch.diff` | Delegates to `ProductPatch.diff` |
| `applyPatch(entity, patch)` | Generic seam over patch `apply` | `patch.apply(entity)` |
| `toWire(entity)` / `fromWire(raw)` | Wire codec seam | Delegates to entity's static `toWire`/`fromWire` |
| `principalKeyOf(entity)` | Reads identity through `principalKeyField` | `entity.id` |
| `fieldByPath(pointer)` | JSON-pointer → `Field` lookup | Linear scan over `fields` |
| `conflictingPaths(a, b)` | Three-way sync conflict set | Intersection of patch wire keys as pointers |
| `composePatches(base, next)` | Three-way merge composition | `base.compose(next)` |

Sources: [zfa_type_registry.dart](lib/src/store/zfa_type_registry.dart#L5-L20), [product.g.dart](example/lib/product.g.dart#L552-L638)

The `Field<TEntity, TValue>` value object is the atom of that contract: it pairs a `name` with an optional `getValue` extractor and an optional `setValue` write bridge. Because the descriptor widens every field to `Object?`, the `setValue` closure casts the incoming value to the field's real type itself — a correctly typed value writes through and a mistyped one fails as a `TypeError`, the same contract `copyWith` and `ZorphyField.set` honor. This is why the generated `principalKeyField` for `Product` reads `(entity) => entity.id` and writes `(entity, value) => entity.copyWith(id: value as String)`: the cast is the type check.

Sources: [product.g.dart](example/lib/product.g.dart#L568-L594), [fixtures.dart](test/unit/store/fixtures.dart#L74-L110)

The descriptor is emitted as a `final class _ProductDescriptor implements ZorphyEntityDescriptor<Product>` with a `const` constructor, exposed as `static const ZorphyEntityDescriptor<Product> descriptor = _ProductDescriptor._();` on the entity. That `const` static is what makes registration allocation-free and lets the store treat a descriptor as a compile-time constant. The user-facing declaration that drives all of this is a single annotation on a plain abstract class — `@ZorphyEntity(principalKey: #id)` — and the generator does the rest.

Sources: [product.g.dart](example/lib/product.g.dart#L20-L21), [product.dart](example/lib/product.dart#L1-L11)

## The Type Registry: Explicit Registration at Startup

`ZfaTypeRegistry` is a `final class` that maps a descriptor's `typeName` to the descriptor itself. It is deliberately tiny: constructed empty or seeded from an `Iterable<ZorphyEntityDescriptor>`, it exposes `register`, `find`, `contains`, `require`, and an unmodifiable `typeNames` snapshot. **Registration is last-write-wins** — registering a descriptor under a name that already exists replaces it — so a test or a hot-swap can substitute a descriptor without rebuilding the registry. `require` is the strict accessor: when no descriptor carries the requested name it throws a typed `AppFailure.notFound` with code `registry.missing`, treating a missing registration as a wiring error surfaced as a typed failure rather than a raw cast.

| Method | Returns | Failure / edge behavior |
| --- | --- | --- |
| `ZfaTypeRegistry([initial])` | Registry keyed by each descriptor's `typeName` | Empty when `initial` omitted |
| `register(descriptor)` | `void` | Replaces any descriptor under the same `typeName` |
| `find(typeName)` | `ZorphyEntityDescriptor?` | `null` when absent |
| `contains(typeName)` | `bool` | `false` when absent |
| `require(typeName)` | `ZorphyEntityDescriptor` | Throws `AppFailure.notFound` code `registry.missing` |
| `typeNames` | `List<String>` | Unmodifiable snapshot in registration order |

Sources: [zfa_type_registry.dart](lib/src/store/zfa_type_registry.dart#L21-L63), [zfa_type_registry_test.dart](test/unit/store/zfa_type_registry_test.dart#L8-L67)

The registry's contract is pinned by unit tests that assert each behavior directly: it starts empty, seeds from an initial iterable keyed by `typeName`, resolves a registered descriptor by name (`find` returns the same instance), replaces a descriptor under a colliding name, returns the descriptor from `require` when present, throws a typed `registry.missing` `AppFailure` when absent, and hands back an unmodifiable `typeNames` snapshot. That last property matters because the registry is shared mutable state at the composition root — callers can read the type list without being able to mutate the registry's key set through it.

Sources: [zfa_type_registry_test.dart](test/unit/store/zfa_type_registry_test.dart#L16-L66), [zfa_type_registry.dart](lib/src/store/zfa_type_registry.dart#L60-L62)

## How the Store Resolves Through Descriptors

`ZfaStore` is the primary consumer of the registry. It holds entities of many types, each keyed by its principal key and bucketed for **normalization** — an entity is stored exactly once and every reference resolves through its key. The store never inspects a runtime type: `upsert`, `read`, `readAll`, `patch`, `delete`, `query`, `document` and `decode` all take a `ZorphyEntityDescriptor<T>` and resolve identity, diff, patch and codec through it. The relationship below shows the registry as the name index, the descriptor as the behavior seam, and the store as the reactive, normalized container that fans out to documents, queries and adapters.

```mermaid
graph TD
    A["ZfaTypeRegistry<br/>keyed by typeName"] -->|register / require| B["ZorphyEntityDescriptor&lt;T&gt;<br/>identity · fields · diff · codec"]
    B --> C["ZfaStore<br/>normalized buckets + revision"]
    C --> D["ZfaDocument&lt;T&gt;<br/>single-entity reactive view"]
    C --> E["ZfaQuery&lt;T&gt;<br/>immutable filter/sort builder"]
    C --> F["ZfaStoreAdapter&lt;T&gt;<br/>failure-carrying face"]
    F --> G["InMemoryZfaStore"]
    F --> H["FaultInjectingStoreAdapter"]
```

Sources: [zfa_store.dart](lib/src/store/zfa_store.dart#L30-L63), [zfa_document.dart](lib/src/store/zfa_document.dart#L17-L33), [zfa_query.dart](lib/src/store/zfa_query.dart#L22-L38)

A subtle but load-bearing detail is the **bucket identity**. The store does not bucket by `typeName` alone; it buckets by the pair `(typeName, principalKeyField.name)`. The source explains why: two descriptors can share a `typeName` (registration is last-write-wins) while declaring *different* principal-key fields, and bucketing by `typeName` alone would let their entities collide on the same key — one entity silently overwriting the other, with `read`/`patch`/`delete` resolving the wrong record. The `_bucketKeyFor` helper makes the principal-key field name part of the bucket identity so each descriptor's entities live in their own space. `readAll`, by contrast, aggregates every bucket whose `typeName` matches, so a whole-type read still sees all entities of that name across both keying schemes.

Sources: [zfa_store.dart](lib/src/store/zfa_store.dart#L43-L53), [zfa_store.dart](lib/src/store/zfa_store.dart#L97-L108), [zfa_store.dart](lib/src/store/zfa_store.dart#L208-L212)

That invariant is not left to prose — it is pinned by a dedicated test. Two fixtures, `ProductDescriptor` (keys on `id`) and `ProductByNameDescriptor` (keys on `name`), deliberately share the `typeName` `'Product'`, and the test arranges the `id` of one to equal the `name` of the other. It then proves each descriptor resolves its own entity under the shared key, that `readAll` aggregates both buckets, and that `delete` removes only from the addressed descriptor's bucket. A second test adds a `Gadget` type to prove `readAll` aggregates every bucket of the requested `typeName` while skipping other types.

Sources: [fixtures.dart](test/unit/store/fixtures.dart#L169-L235), [zfa_store_test.dart](test/unit/store/zfa_store_test.dart#L169-L259)

## The Decode Seam: Schema Migration Before `fromWire`

The descriptor's `schemaVersion` and `migrateWire` members power a schema-migration seam on `ZfaStore.decode` (issue #44). When a persisted payload's `schemaVersion` is behind the descriptor's current version *and* the descriptor carries an upcaster, the raw map is upgraded first; the upgraded map is then stamped with the current `schemaVersion` before `fromWire` runs, so the boundary decodes it directly instead of migrating a second time — a second pass would read the already-migrated fields as absent and drop them. A boundary failure is converted to a typed `AppFailure.boundaryViolation` carrying the field violations, so a raw `TypeError`/`CastError` never crosses the seam. The sequence below traces that path.

```mermaid
sequenceDiagram
    participant Caller
    participant Store as ZfaStore
    participant Desc as ZorphyEntityDescriptor
    participant Wire as generated fromWire
    Caller->>Store: decode(descriptor, raw)
    Store->>Desc: read schemaVersion + migrateWire
    alt fromVersion < current AND migrateWire != null
        Store->>Desc: migrateWire(raw, fromVersion)
        Store->>Store: stamp schemaVersion = current
    end
    Store->>Desc: fromWire(effective)
    Desc->>Wire: delegate
    Wire-->>Store: ZorphyBoundaryResult
    Store-->>Caller: Result<T, AppFailure>
```

Sources: [zfa_store.dart](lib/src/store/zfa_store.dart#L146-L200), [product.g.dart](example/lib/product.g.dart#L42-L115)

The decode contract is verified at the boundary: a legacy v1 payload with no `schemaVersion` and a renamed field decodes through a v2 descriptor without data loss and without mutating the caller's map; a current v2 payload passes straight through; a behind-version payload with no upcaster is deferred to `fromWire` unchanged; a current-version payload is *not* passed through a (deliberately damaging) upcaster, pinning the strict `fromVersion < current` boundary; and a malformed payload becomes a typed `AppFailure` rather than a throw.

Sources: [zfa_store_decode_test.dart](test/unit/store/zfa_store_decode_test.dart#L15-L90), [zfa_store.dart](lib/src/store/zfa_store.dart#L166-L199)

## Wiring It Together

Registration happens once at the composition root, and every downstream read/write names the same `descriptor` constant. The example program shows the canonical pattern: create a registry, register `Product.descriptor`, build a store over it, then drive `upsert`, `query`, `read`, `document`, `toWire`/`fromWire` and `decode` — all through the descriptor, never through a runtime type.

```dart
final registry = ZfaTypeRegistry()..register(Product.descriptor);
final store = ZfaStore(registry: registry);

store.upsert(Product.descriptor,
    Product.fromTrusted(id: 'p1', name: 'Lamp', price: 40));

final cheap = store
    .query(Product.descriptor)
    .where(ProductFields.price.lessThan(100))
    .orderBy(ProductFields.price.asc())
    .all();
```

Sources: [zuraffa_core_example.dart](example/bin/zuraffa_core_example.dart#L456-L489), [zfa_query.dart](lib/src/store/zfa_query.dart#L5-L21)

The same descriptor threads into the failure-carrying adapter layer without change. `ZfaStoreAdapter<T>` exposes the descriptor as its single resolution seam (`descriptor` getter), and `InMemoryZfaStore` seeds from the generated `<Entity>MockData.single` tear-off — resolving every principal key through `_descriptor.principalKeyOf` *before* the first write so a refused request never half-populates the store. This is the same explicit-seam philosophy as the registry: the adapter never names the generated class, it holds the descriptor and a seed builder.

Sources: [zfa_store_adapter.dart](lib/src/store/zfa_store_adapter.dart#L40-L79), [in_memory_zfa_store.dart](lib/src/store/in_memory_zfa_store.dart#L17-L90)

## Reflection Versus Explicit Descriptors

The table below contrasts the rejected reflective approach with the descriptor seam the kernel adopts, so the trade-off is explicit rather than implicit.

| Dimension | Reflective (`dart:mirrors` / `runtimeType`) | Explicit descriptor + registry (ZFC-008) |
| --- | --- | --- |
| AOT compatibility | Broken — no mirrors under AOT | Valid — pure static dispatch |
| New entity onboarding | Silent fall-through in a type switch | Register a `const` descriptor; `require` fails loudly |
| Identity / fields / codec | Discovered at runtime | Resolved through typed closures |
| Failure mode | Raw `CastError` / `TypeError` | Typed `AppFailure` (`registry.missing`, `boundaryViolation`) |
| Tree-shaking | Hindered by dynamic lookup | Preserved — descriptors are constants |
| Test substitutability | Hard | Last-write-wins `register` swaps a descriptor |

Sources: [zfa_type_registry.dart](lib/src/store/zfa_type_registry.dart#L5-L20), [zfa_store.dart](lib/src/store/zfa_store.dart#L10-L17), [zfa_store_adapter.dart](lib/src/store/zfa_store_adapter.dart#L31-L38)

## Where to Go Next

With the descriptor and registry understood, the natural next step is [Normalization, Reactive Revisions, Immutable Queries and Documents](16-normalization-reactive-revisions-immutable-queries-and-documents), which shows how the store's revision counter drives `ZfaDocument` and `ZfaQuery` recomputation. For the failure-carrying store surface and deterministic seeding, continue to [Store Adapters, Deterministic Seeding and Fault Injection](17-store-adapters-deterministic-seeding-and-fault-injection). To see how the same reflection-free discipline extends to the codegen boundary, read [The Versioned Plugin Contract and Its Pinned ABI](30-the-versioned-plugin-contract-and-its-pinned-abi) and [Layer Spec Descriptors and Capability Services for Self-Host Generation](31-layer-spec-descriptors-and-capability-services-for-self-host-generation). The reactive substrate the store subscribes to is covered in [The Owner-Keyed Reactive Graph: Signal, Computed and Effect](13-the-owner-keyed-reactive-graph-signal-computed-and-effect).