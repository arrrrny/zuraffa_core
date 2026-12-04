Offline-first synchronization is the discipline of letting a replica mutate local state without a live connection, then reconciling those mutations against the server's version of the same entities on reconnect. Zuraffa's kernel (ZFC-013) solves this with two composable primitives that live in a single hand-written source: a **pure** three-way merge function, `zfaMergeThreeWay`, and a **stateful** queue, `ZfaSyncOutbox`, that accumulates unsynced patches per entity key and drains them atomically. The design deliberately auto-resolves only the provably unambiguous cases and surfaces every genuine divergence as a typed `AppFailure.conflict`, keeping the merge algebra reflection-free and AOT-valid while never leaking a raw exception across a trust boundary. This page is for advanced developers who need to reason about the merge law, the conflict taxonomy, the atomicity guarantees of a flush, and the exact boundaries of what the primitive will and will not reconcile.

Sources: [zfa_sync_outbox.dart](lib/src/sync/zfa_sync_outbox.dart#L116-L200), [zuraffa_core.dart](lib/zuraffa_core.dart#L35-L35)

## The Two Halves: Pure Merge and Stateful Queue

The sync primitive is split along the same pure/stateful seam that runs through the whole kernel. `zfaMergeThreeWay<T>` is a free function that reads only its two patches and returns a `Result<ZorphyPatch<T>, AppFailure>` — no clock, no store, no I/O — so it is trivially testable and safe under AOT. `ZfaSyncOutbox<T, K>` wraps that function with a `Map<K, ZorphyPatch<T>>` of pending edits, keyed by the entity's principal key `K`, and is the only part that holds mutable state. The outbox is the offline-first *queue*; the merge is the offline-first *decision procedure*. Keeping them separate means the reconciliation policy can be exhaustively unit-tested against hand-built patches without ever constructing a queue, and the queue's behavior is defined entirely in terms of the merge it delegates to.

Sources: [zfa_sync_outbox.dart](lib/src/sync/zfa_sync_outbox.dart#L158-L200)

```mermaid
flowchart TD
    subgraph Offline["While offline (per entity key K)"]
        E1["edit → enqueue(K, patch)"]
        E2["edit → enqueue(K, patch)"]
        E1 --> C["compose onto existing patch<br/>one cumulative patch per key"]
        E2 --> C
    end
    C --> Q[("ZfaSyncOutbox._pending<br/>Map&lt;K, ZorphyPatch&lt;T&gt;&gt;")]
    Q --> F["flush(remote)"]
    R[("server patches<br/>Map&lt;K, ZorphyPatch&lt;T&gt;&gt;")] --> F
    F --> M{"zfaMergeThreeWay<br/>per key"}
    M -->|disjoint / convergent| OK["Ok(merged map)<br/>queue cleared"]
    M -->|divergent| ERR["Err(AppFailure.conflict)<br/>queue kept intact"]
```

The diagram above shows the lifecycle: repeated offline edits to one key **compose** into a single cumulative patch, and on reconnect `flush` runs each queued patch through `zfaMergeThreeWay` against the server's patch for the same key. A clean batch clears the queue and returns the merged map; the first divergent key aborts the whole flush and leaves the queue untouched for a later retry.

Sources: [zfa_sync_outbox.dart](lib/src/sync/zfa_sync_outbox.dart#L183-L249)

## The Three-Way Merge Law

`zfaMergeThreeWay` reconciles two deltas that both diverged from a common base by classifying their overlap into exactly three cases. It computes the set of conflicting JSON pointers via `local.conflictingPaths(remote)`, then keeps only those overlaps the two sides set to **different** wire values — an overlap both sides resolved to the same value is convergent, not a conflict. If the divergent set is non-empty the merge fails with a `sync.conflict` whose message lists the offending pointers in a stable, sorted order; otherwise it returns `local.composePatches(remote)`, honoring the left-to-right law `apply(x) == remote.apply(local.apply(x))`.

| Case | Condition | Outcome |
| --- | --- | --- |
| **Disjoint edits** | `conflictingPaths` is empty | `Ok(local.composePatches(remote))` — the two field sets are unioned |
| **Convergent edits** | overlap exists but wire values are equal | `Ok` keeping the shared value — provably convergent regardless of ancestor |
| **Divergent edits** | overlap exists with unequal wire values | `Err(AppFailure.conflict)` listing sorted pointers; nothing composed |

The convergent case is resolved *without* consulting a base because equal outcomes are convergent by construction: an idempotent retry or two replicas that independently reached the same result cannot disagree. This is why the primitive can auto-resolve three cases while remaining conservative about the fourth.

Sources: [zfa_sync_outbox.dart](lib/src/sync/zfa_sync_outbox.dart#L158-L181), [zfa_sync_outbox_test.dart](test/unit/sync/zfa_sync_outbox_test.dart#L69-L139)

The merge leans entirely on the patch algebra supplied by `zorphy`. A generated `<Entity>Patch` implements `toWire()` (the changed top-level keys), `compose(next)` (field-wise overlay where `next` wins on any field it sets), and inherits `conflictingPaths` / `composePatches` from the `ZorphyPatch` extension. `conflictingPaths` intersects the two patches' `toWire()` key sets and prefixes each with `/`, which is precisely the top-level granularity the merge inherits.

Sources: [product.g.dart](example/lib/product.g.dart#L246-L286), [product.g.dart](example/lib/product.g.dart#L626-L637)

## Two Deliberate Limitations

The merge is intentionally conservative, and both limitations are pinned by characterization tests rather than left implicit. First, there is **no `base` / tombstone**: delete-vs-edit cannot be distinguished from edit-vs-edit, so a delete meeting an edit is surfaced as a divergent conflict instead of being silently resolved — a caller needing true ancestor reconciliation must supply already-resolved deltas. Second, conflict granularity is **top-level only**: because `conflictingPaths` intersects the top-level `toWire()` keys, two patches that both touch `address` but different sub-fields collide on `/address`, and a genuine nested conflict reports the parent pointer rather than the exact sub-pointer. The deep fix belongs upstream in zorphy's `changedPaths`/`conflictingPaths`; until then a same-top-level disjoint edit is reported as a conflict.

Sources: [zfa_sync_outbox.dart](lib/src/sync/zfa_sync_outbox.dart#L140-L157), [zfa_sync_outbox_test.dart](test/unit/sync/zfa_sync_outbox_test.dart#L121-L138)

## The Outbox: Enqueue, Flush, Compact

`ZfaSyncOutbox<T extends ZorphyEntityBase<K>, K>` bounds the entity type `T` and its principal-key type `K` so the queue can never mix keys of different types. Its surface is small and value-oriented: `isEmpty`, `pendingCount`, and an unmodifiable `pendingKeys` snapshot for observation; `enqueue` to record an edit; `flush` to reconcile; and `compactPendingPatches` to coalesce.

`enqueue` composes a repeated edit onto whatever patch is already queued for that key, so the queue holds **at most one cumulative patch per key** rather than an unbounded log. `flush` is **atomic**: it iterates the pending entries, treats a key absent from the `remote` map as untouched remotely (flushing the local patch alone), three-way merges every key both sides touched, and returns on the *first* `Err` — leaving `_pending` fully intact so a subsequent flush retries the whole batch. Only a fully successful pass calls `_pending.clear()`. `compactPendingPatches` makes the one-patch-per-key invariant explicit and drops any key whose cumulative patch net-cancelled to the empty patch, returning an unmodifiable snapshot while leaving the queue holding exactly the compacted entries.

Sources: [zfa_sync_outbox.dart](lib/src/sync/zfa_sync_outbox.dart#L200-L270), [zfa_sync_outbox_test.dart](test/unit/sync/zfa_sync_outbox_test.dart#L141-L213)

```mermaid
flowchart LR
    subgraph Enqueue["enqueue(K, patch)"]
        A["existing = _pending[K]"] --> B{"existing == null?"}
        B -->|yes| C["_pending[K] = patch"]
        B -->|no| D["_pending[K] = existing.composePatches(patch)"]
    end
    subgraph Flush["flush(remote) — atomic"]
        F1["for each (K, local) in _pending"] --> F2{"remote[K] == null?"}
        F2 -->|yes| F3["merged[K] = local"]
        F2 -->|no| F4["zfaMergeThreeWay(local, remote[K])"]
        F4 --> F5{"Ok or Err?"}
        F5 -->|Err| F6["return Err(failure)<br/>_pending untouched"]
        F5 -->|Ok| F7["merged[K] = value"]
        F7 --> F8["after loop: _pending.clear()<br/>return Ok(merged)"]
    end
```

## Conflict Strategies: The Resolution half of the Contract

`zfaMergeThreeWay` auto-resolves only the unambiguous cases; once it declares a conflict, a caller-supplied policy decides which side wins. That policy is the sealed `ZfaConflictStrategy<T>`, whose single `resolve` method receives both patches and the wall-clock instant each side last wrote the entity. The hierarchy is `sealed`, so a `switch` over it is exhaustive with no default arm (AGENTS.md rule 3), and resolution is pure and reflection-free — it reads only the patches and the two timestamps.

| Strategy | Wins | Consults timestamps? | Convergence note |
| --- | --- | --- | --- |
| `ZfaServerWins` | remote | no | always the server's patch |
| `ZfaClientWins` | local | no | always the local patch |
| `ZfaLastWriteWins` | most recent write | yes | tie breaks to local; **not globally convergent** |
| `ZfaCustomMerge` | caller's `ZfaConflictResolver` | depends on resolver | fully caller-defined |

`ZfaLastWriteWins` carries an explicit caveat: an equal-timestamp tie resolves to the local patch, a deterministic client-favoured break. That break is deterministic *per call*, not globally convergent — two replicas that see the same conflict have their local/remote roles swapped, so on an exact tie each keeps its own side, and wall-clock skew compounds the divergence. A caller must not assume `ZfaLastWriteWins` alone guarantees convergence. `ZfaCustomMerge` delegates to a `ZfaConflictResolver<T>` typedef, the escape hatch for domain-specific reconciliation.

Sources: [zfa_sync_outbox.dart](lib/src/sync/zfa_sync_outbox.dart#L6-L114), [zfa_sync_outbox_test.dart](test/unit/sync/zfa_sync_outbox_test.dart#L215-L288)

## Typed Failure: The Conflict Variant

A divergent merge never throws — it returns an `Err` carrying an `AppFailure.conflict`, the sealed union's optimistic-concurrency variant, with `code: 'sync.conflict'`. The concrete `$ConflictFailure` defaults `isRetryable` to `true`, which is the correct signal for a flush that kept its queue: the caller can retry the whole batch after resolving the conflict out-of-band. This honors AGENTS.md rule 4 (typed failures only, never a raw exception across the wire) and keeps the sync surface inside the allowlisted public API pinned by the release tests.

Sources: [app_failure.dart](lib/src/failure/app_failure.dart#L83-L88), [app_failure.dart](lib/src/failure/app_failure.dart#L251-L267), [zfa_sync_outbox.dart](lib/src/sync/zfa_sync_outbox.dart#L171-L179)

## How It Fits the Wider Sync Stack

The outbox does not transport anything itself; it produces `ZorphyPatch` deltas that a `ZfaLink` (ZFC-011) carries across a boundary, and it consumes the server's patches that arrive over the same link. Upstream, a `PatchDraft` (ZFC-010) accumulates field edits as an immutable value before they are enqueued, and a `ZfaFeatureState` keys the resulting async slices by the same principal key `K` the outbox uses — so the entity's identity is consistent from draft to queue to store. This page covers the queue and the merge; the transport contract is documented separately.

Sources: [zfa_link.dart](lib/src/link/zfa_link.dart#L19-L54), [zfa_feature_state.dart](lib/src/state/zfa_feature_state.dart#L53-L88), [zuraffa_core.dart](lib/zuraffa_core.dart#L26-L35)

## Verifying the Surface

The sync surface is deliberately small and pinned. The release suite asserts that `ZfaSyncOutbox`, `zfaMergeThreeWay`, the three built-in strategies, `ZfaCustomMerge`, `ZfaConflictResolver`, and `compactPendingPatches` are all exported and behave as documented, and the source is enrolled in the mutation sweep so every branch of the merge and flush is killed by a mutant. When extending the outbox, update the allowlist test and `mutation-scope.xml` in the same change.

Sources: [public_surface_test.dart](test/release/public_surface_test.dart#L146-L181), [mutation-scope.xml](mutation-scope.xml#L59-L59)

## Where to Go Next

Continue with [Full-Duplex Patch Streaming over Link Transports](27-full-duplex-patch-streaming-over-link-transports) to see how the deltas this outbox produces travel across loopback, isolate, and socket transports with backpressure. For the state that feeds the queue, read [Feature State, Patch Drafts and the Async Slice Lifecycle](18-feature-state-patch-drafts-and-the-async-slice-lifecycle) and [Async Slice Wire Codecs and Typed Boundary Decoding](19-async-slice-wire-codecs-and-typed-boundary-decoding). To understand the typed failure the merge returns, see [The Sealed Result Union and the AppFailure Variant Hierarchy](8-the-sealed-result-union-and-the-appfailure-variant-hierarchy). For the durability layer that surrounds sync, read [Write-Ahead Logging, Replay and the Supervisor](25-write-ahead-logging-replay-and-the-supervisor).