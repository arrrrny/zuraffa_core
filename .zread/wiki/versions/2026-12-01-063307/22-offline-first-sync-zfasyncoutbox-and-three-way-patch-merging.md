Offline-first synchronization is the discipline of letting a replica mutate data with no network, then reconciling those mutations against a server's version of the same data on reconnect. The kernel solves this with exactly two coupled primitives that live in a single source file: a **pure** three-way merge function, `zfaMergeThreeWay`, that reconciles two patches diverged from a common base, and a **stateful** queue, `ZfaSyncOutbox`, that accumulates unsynced edits per entity key while offline and drains them atomically on reconnect. The design deliberately separates the algebra (which is provably correct and reflection-free) from the state (which is a thin composition buffer), so the hard reasoning lives in one small pure function and the queue only orchestrates it. This page examines both primitives, the three merge outcomes they encode, and the conservative limitations the authors pinned with characterization tests. Sources: [zfa_sync_outbox.dart](../../../../lib/src/sync/zfa_sync_outbox.dart#L1-L140)

## The Two Primitives and How They Relate

The sync layer is intentionally minimal: one pure function and one stateful class, both parameterized over an entity type `T` and its principal-key type `K`. The merge function is the offline-first primitive a sync layer *runs*; the outbox is the *stateful half* that decides when to run it. Understanding the split is the key to the whole subsystem, because it means the correctness burden is concentrated in a function with no memory, no I/O, and no reflection.

```mermaid
flowchart TD
    subgraph Offline["While Offline"]
        E1["Local edit 1"] --> ENQ["ZfaSyncOutbox.enqueue(key, patch)"]
        E2["Local edit 2 (same key)"] --> ENQ
        ENQ -->|"composePatches"| BUF["_pending: Map&lt;K, ZorphyPatch&lt;T&gt;&gt;<br/>one cumulative patch per key"]
    end
    subgraph Reconnect["On Reconnect"]
        BUF --> FLUSH["ZfaSyncOutbox.flush(remote)"]
        REMOTE["Server patches<br/>Map&lt;K, ZorphyPatch&lt;T&gt;&gt;"] --> FLUSH
        FLUSH -->|"per key"| MERGE["zfaMergeThreeWay(local, remote)"]
        MERGE -->|"Ok"| CLEAR["queue cleared,<br/>merged map returned"]
        MERGE -->|"Err conflict"| KEEP["queue kept intact,<br/>typed failure returned"]
    end
```

The outbox never merges on its own; every reconciliation decision is delegated to `zfaMergeThreeWay`. This means the queue's only jobs are **buffering** (compose repeat edits to the same key) and **atomicity** (all-or-nothing flush), while every semantic judgment about whether two edits can coexist belongs to the pure function. Sources: [zfa_sync_outbox.dart](../../../../lib/src/sync/zfa_sync_outbox.dart#L73-L140)

## The Three-Way Merge: Three Outcomes, One Pure Function

`zfaMergeThreeWay<T>` takes a `local` and a `remote` patch — the deltas each replica applied since the base both started from — and returns a `Result<ZorphyPatch<T>, AppFailure>`. It reads only the patches' changed paths, their wire values, and their composition, which is what makes it valid under AOT with no reflection (kernel rule 1). The function classifies the overlap into exactly three cases.

| Outcome | Condition | Resolution | Result |
| --- | --- | --- | --- |
| **Disjoint edits** | `conflictingPaths` is empty — the two deltas touch different fields | Compose `local` then `remote` (`apply(x) == remote.apply(local.apply(x))`) | `Ok` combined patch |
| **Convergent edits** | Overlap exists but both sides set the field to the *same* value | Keep the shared value; provably convergent regardless of ancestor | `Ok` (no `base` needed) |
| **Divergent edits** | Overlap holds a path set to *different* values | Compose nothing; report typed conflict listing sorted pointers | `Err` `AppFailure.conflict` (`sync.conflict`) |

The mechanism is precise: the function computes `local.conflictingPaths(remote)` (the intersection of both patches' top-level changed paths), then filters that set down to only the pointers whose wire values actually **differ**. If that divergent set is non-empty, it sorts the pointers, joins them into a stable message, and returns a typed conflict; otherwise it composes the two patches left-to-right and returns `Ok`. The convergent case needs no `base` because equal outcomes are provably convergent regardless of the ancestor — an idempotent retry or two replicas that independently reached the same result. Sources: [zfa_sync_outbox.dart](../../../../lib/src/sync/zfa_sync_outbox.dart#L48-L71)

The supporting algebra comes from `zorphy_annotation`'s `ZorphyPatch` interface: `changedPaths` maps the wire keys to top-level JSON pointers (`/title`), `conflictingPaths` intersects two patches' changed paths, and `composePatches` is the three-way name for `compose` with identical left-to-right semantics. The merge function is therefore a thin, verifiable layer over a well-defined patch algebra rather than a bespoke diffing engine. Sources: `ZorphyPatch` in `zorphy_annotation` 3.0.0-dev.10 (`lib/src/patch.dart`)

## Deliberate, Conservative Limitations

The authors are explicit that the merge is intentionally conservative, and — crucially — they pin each limitation with a **characterization test** so the behavior cannot silently change. Two limitations matter for anyone building on this primitive.

The first is **no `base` / tombstone**: because the function never sees the common ancestor, delete-vs-edit cannot be distinguished from edit-vs-edit. A delete meeting an edit is therefore surfaced as a divergent conflict rather than silently resolved; a caller needing true ancestor reconciliation must supply already-resolved deltas. The second is **top-level granularity**: `conflictingPaths` intersects `changedPaths`, which are the top-level `toWire()` keys. Two patches that both touch `address` but different sub-fields collide on `/address`, and a genuine nested conflict reports `/address` rather than the exact sub-pointer. The deep fix belongs upstream in zorphy's `changedPaths`/`conflictingPaths`; until then a same-top-level disjoint edit is reported as a conflict, and a characterization test locks that in. Sources: [zfa_sync_outbox.dart](../../../../lib/src/sync/zfa_sync_outbox.dart#L30-L43)

```mermaid
flowchart LR
    A["local: {title: L}"] --> C{"conflictingPaths<br/>& divergent?"}
    B["remote: {body: R}"] --> C
    C -->|"paths disjoint"| OK1["Ok: {title:L, body:R}"]
    D["local: {title: X}"] --> E{"same value?"}
    F["remote: {title: X}"] --> E
    E -->|"yes, convergent"| OK2["Ok: {title:X}"]
    G["local: {title: L}"] --> H{"different value?"}
    I["remote: {title: R}"] --> H
    H -->|"yes, divergent"| ERR["Err conflict:<br/>/title"]
    J["local: {address:{city:A}}"] --> K["remote: {address:{zip:Z}}"]
    K -->|"top-level collide"| ERR2["Err conflict:<br/>/address (limitation)"]
```

## ZfaSyncOutbox: The Stateful Buffer

`ZfaSyncOutbox<T extends ZorphyEntityBase<K>, K>` is a `final class` holding a single `Map<K, ZorphyPatch<T>> _pending`. The generic bounds are load-bearing: `T` is the entity type the queued patches apply to, and `K` is that entity's principal-key type (the `ZorphyEntityBase` id), so the queue **cannot mix keys of different types**. The public surface is a small, read-only-friendly set of members.

| Member | Kind | Behavior |
| --- | --- | --- |
| `ZfaSyncOutbox()` | constructor | Creates an empty outbox |
| `isEmpty` | getter | Whether the queue holds no unsynced patch |
| `pendingCount` | getter | Number of keys with an unsynced patch |
| `pendingKeys` | getter | Unmodifiable snapshot of the keys with a pending patch |
| `enqueue(key, patch)` | method | Queues `patch`, composing onto any patch already queued for that key |
| `flush(remote)` | method | Three-way merges every queued patch against `remote`; clears queue on success |

`enqueue` is where offline editing accumulates: a second edit to the same key composes onto the first via `composePatches`, so the queue holds **one cumulative patch per key** rather than an ever-growing log. This keeps the flush cost proportional to the number of touched entities, not the number of keystrokes. Sources: [zfa_sync_outbox.dart](../../../../lib/src/sync/zfa_sync_outbox.dart#L90-L109)

## Flush Semantics: Atomic, Typed, Retry-Safe

`flush` is the reconnect path and its contract is **atomic**. It iterates the pending entries; for each key it looks up the server's patch in `remote`. A key absent from `remote` is treated as untouched remotely and flushes as the local patch alone. A key present in both goes through `zfaMergeThreeWay`. The critical guarantee is in the error path: the **first** overlapping conflict aborts the entire flush, returns the typed `AppFailure.conflict`, and leaves the whole queue intact — so a later flush retries the whole batch. Only when every key resolves does it `_pending.clear()` and return the merged map as `Ok`.

```mermaid
flowchart TD
    START["flush(remote)"] --> LOOP{"more pending keys?"}
    LOOP -->|"no"| CLEAR["_pending.clear()"]
    CLEAR --> OK["Ok(merged map)"]
    LOOP -->|"yes"| LOOKUP["theirPatch = remote[key]"]
    LOOKUP -->|"null (untouched remotely)"| LOCAL["merged[key] = local patch"]
    LOOKUP -->|"present"| MERGE["zfaMergeThreeWay(local, theirPatch)"]
    MERGE -->|"Ok(value)"| STORE["merged[key] = value"]
    MERGE -->|"Err(failure)"| ABORT["return Err(failure)<br/>queue left intact"]
    LOCAL --> LOOP
    STORE --> LOOP
```

This atomicity is what makes the outbox safe to drive from a retry loop: a transient conflict never partially drains the queue, so no edit is lost and no partial state escapes. The failure is typed (`AppFailure`, kernel rule 4) rather than a raw exception crossing the wire, which lets a transport layer translate it into a wire-safe envelope. The behavior is confirmed end-to-end by tests that assert both the merged output and that `pendingCount`/`pendingKeys` remain unchanged after an aborted flush. Sources: [zfa_sync_outbox.dart](../../../../lib/src/sync/zfa_sync_outbox.dart#L119-L139)

The conflict itself is a first-class `AppFailure.conflict` (the `$ConflictFailure` subtype) carrying the `sync.conflict` code and a message of the form `Three-way merge conflict on: /body, /title` with pointers in stable sorted order. Because the message is deterministic, it is safe to log, compare, and surface to a user without leaking nondeterministic ordering. Sources: [app_failure.dart](../../../../lib/src/failure/app_failure.dart#L83-L88)

## Test Coverage as Executable Specification

The unit suite doubles as the specification: it constructs a test-only `Doc` entity and a `DocPatch` whose `compose` merges change maps (the real algebra a generated `<Entity>Patch` provides), then exercises every branch. The `zfaMergeThreeWay` group pins disjoint composition, typed divergent conflict with the exact `/title` message, sorted multi-pointer ordering (`/body, /title`), the convergent same-value `Ok`, and the top-level-granularity limitation on nested edits. The `ZfaSyncOutbox` group pins the empty start, per-key composition on repeat `enqueue`, local-only flush, three-way merge of a shared key, and the abort-and-retain guarantee on conflict. These characterization tests are the enforcement mechanism for the documented limitations — they are why the conservative behavior is a contract, not an accident. Sources: [zfa_sync_outbox_test.dart](../../../../test/unit/sync/zfa_sync_outbox_test.dart#L68-L212)

## Where This Fits and What Comes Next

The outbox is exported as part of the pinned public surface alongside the store, usecase, and WAL supervisor, confirming its status as a first-class kernel primitive rather than an internal helper. It composes naturally with the durability layer — the [Write-Ahead Logging with ZfaWalJournal and ZfaSupervisor](21-write-ahead-logging-with-zfawaljournal-and-zfasupervisor.md) page covers how local mutations are journaled before they ever reach the outbox — and it feeds the transport layer that actually carries merged patches across the wire, covered in [Full-Duplex Patch Streaming with ZfaLink Transports](23-full-duplex-patch-streaming-with-zfalink-transports.md). For the patch and wire-codec foundations the merge relies on, see [PatchDraft Composition and AsyncSlice Wire Codecs](11-patchdraft-composition-and-asyncslice-wire-codecs.md); for the typed `Result`/`AppFailure` vocabulary the conflict path returns, see [Sealed Result and AppFailure Type Hierarchy](06-sealed-result-and-appfailure-type-hierarchy.md). Sources: [zuraffa_core.dart](../../../../lib/zuraffa_core.dart#L30-L34)