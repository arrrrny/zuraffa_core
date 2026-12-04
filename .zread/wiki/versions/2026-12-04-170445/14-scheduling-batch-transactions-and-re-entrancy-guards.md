The reactive primitives themselves — `ZfaSignal`, `ZfaComputed` and `ZfaEffect` — are described in [The Owner-Keyed Reactive Graph: Signal, Computed and Effect](13-the-owner-keyed-reactive-graph-signal-computed-and-effect). This page documents the **scheduler** that binds them together: the transient, global machinery that decides *when* a subscribed node re-runs, *how many times* a burst of writes notifies it, and *how* a deep cascade is drained without exhausting the call stack. Three cooperating mechanisms implement this contract — a FIFO pending queue with an iterative drain loop, a nesting-depth **batch transaction** counter, and a boolean **re-entrancy guard** — and their interaction is the entire subject of what follows.

Sources: [zfa_signals.dart](lib/src/signals/zfa_signals.dart#L1-L17)

## The Scheduling Model: Enqueue, Then Drain

Every reactive node that can be re-run mixes in `_Node`, which carries a `_queued` flag and a `_schedule` method. Scheduling is deliberately minimal: when a dependency notifies a node, `_schedule` sets the flag, appends the node to a shared `DoubleLinkedQueue`, and — only if no batch is open — immediately drains. The `_queued` flag is the de-duplication key: a node already sitting in the queue is never enqueued twice, so a signal read twice in one effect run (or written twice in one batch) collapses to a single pending entry. The choice of `DoubleLinkedQueue` is a complexity decision, not a stylistic one — it yields O(1) dequeue, so draining a pending set of *n* nodes is O(n) rather than the O(n²) a list-based `removeAt(0)` would incur.

Sources: [zfa_signals.dart](lib/src/signals/zfa_signals.dart#L55-L90)

The drain loop itself is intentionally flat. `_drain` protects its own body with the `_draining` guard, then repeatedly removes the head node, clears its `_queued` flag, and calls `_process`. Because processing happens inside a `while` loop rather than through recursive calls, a cascade of arbitrary depth is walked iteratively. This is the single most important structural property of the scheduler, and the next section explains why it exists.

Sources: [zfa_signals.dart](lib/src/signals/zfa_signals.dart#L100-L112)

## The Re-entrancy Guard: Why the Drain Is Iterative

A node processed by the drain loop can itself write a signal — an effect that mirrors one signal into another is the canonical case. That write calls `_schedule` again, and without a guard the naive implementation would recurse into `_drain` once per node in the cascade, growing the stack linearly with chain depth until it overflows. The `_draining` boolean closes this door: while a drain is in flight, `_schedule` only enqueues, and the single outermost `while` loop picks up the newly queued node on its next iteration. The guard therefore converts what would be unbounded recursion into a bounded, flat loop.

The test suite pins this guarantee with a deliberately hostile input: a chain **50,000 signals deep**, each effect writing the next, triggered by a single write at the head. The recursive formulation would overflow the Dart stack; the guarded iterative drain completes the entire chain in one loop and the tail signal observes the propagated value. This is a regression fence, not a smoke test — it fails loudly if anyone reintroduces per-node recursion into the drain path.

Sources: [zfa_signals.dart](lib/src/signals/zfa_signals.dart#L93-L112), [zfa_batch_test.dart](test/unit/signals/zfa_batch_test.dart#L100-L118)

## Batch Transactions: Coalescing a Burst of Writes

`zfaBatch` groups a body of writes into a single transaction by incrementing a global `_batchDepth` counter, running the body, and decrementing in a `finally`. The scheduling rule hinges on that counter: `_schedule` calls `_drain` **only when `_batchDepth == 0`**. Inside a batch, writes still enqueue their subscribers, but nothing flushes until the outermost batch closes. The result is that a subscriber reading two signals is notified once, after both writes, rather than twice — the effect sees the coherent final state instead of an intermediate one.

Nesting is handled purely by the depth counter, so an inner `zfaBatch` never flushes; only when the outermost call returns and the depth returns to zero does the drain fire. This gives batches a clean, composable semantics: they can be nested freely and always coalesce to a single flush at the boundary. An empty batch enqueues nothing and is a strict no-op.

Sources: [zfa_signals.dart](lib/src/signals/zfa_signals.dart#L114-L125), [zfa_batch_test.dart](test/unit/signals/zfa_batch_test.dart#L5-L86)

The interaction between batching and lazy computeds is subtle but well-defined. A computed is not eagerly recomputed on write; it is only marked dirty when its `_process` runs during a drain. Consequently, a computed read *after* a batch recomputes exactly once and observes the final value, no matter how many times its source signal was written inside the batch. The scheduler's laziness and the batch's coalescing compose to give minimal, correct recomputation.

Sources: [zfa_signals.dart](lib/src/signals/zfa_signals.dart#L191-L199), [zfa_batch_test.dart](test/unit/signals/zfa_batch_test.dart#L56-L74)

## How the Three Mechanisms Interact

The following flow captures the decision path a single write takes through the scheduler. The two guards — `_queued` and `_draining` — and the batch counter together determine whether a write notifies synchronously, defers to a batch boundary, or merely enqueues into an already-running drain.

```mermaid
flowchart TD
    W["Signal.value set<br/>(value != current)"] --> S["_schedule() on each subscriber"]
    S --> Q{"Already _queued?"}
    Q -- yes --> N["No-op: already pending"]
    Q -- no --> E["_queued = true<br/>enqueue node"]
    E --> B{"_batchDepth == 0?"}
    B -- no --> D["Defer: batch open"]
    B -- yes --> R{"_draining?"}
    R -- yes --> D2["Enqueue only:<br/>outer loop will drain"]
    R -- no --> DR["_drain() loop"]
    DR --> P["removeFirst, _queued=false,<br/>node._process()"]
    P --> C{"Queue not empty?"}
    C -- yes --> P
    C -- no --> X["Done"]
```

Sources: [zfa_signals.dart](lib/src/signals/zfa_signals.dart#L75-L112)

## Guarantees and Complexity at a Glance

| Property | Mechanism | Guarantee | Evidence |
| --- | --- | --- | --- |
| Duplicate suppression | `_queued` flag | A node is pending at most once per flush | [zfa_effect_test.dart](test/unit/signals/zfa_effect_test.dart#L55-L67) |
| Write coalescing | `_batchDepth` | *k* writes in a batch → one subscriber run | [zfa_batch_test.dart](test/unit/signals/zfa_batch_test.dart#L6-L23) |
| Nestable transactions | depth counter | Inner batch never flushes early | [zfa_batch_test.dart](test/unit/signals/zfa_batch_test.dart#L37-L54) |
| Stack safety | `_draining` guard + `while` | 50k-deep cascade drains iteratively | [zfa_batch_test.dart](test/unit/signals/zfa_batch_test.dart#L100-L118) |
| Drain cost | `DoubleLinkedQueue` | O(n) drain of *n* pending nodes | [zfa_signals.dart](lib/src/signals/zfa_signals.dart#L85-L90) |
| Lazy recompute | dirty flag | Computed recomputes once, post-batch | [zfa_batch_test.dart](test/unit/signals/zfa_batch_test.dart#L56-L74) |

Sources: [zfa_signals.dart](lib/src/signals/zfa_signals.dart#L55-L125)

## Transient State and the GC-Root Contract

A final architectural property ties the scheduler back to the ownership model. The queue, the batch depth, the re-entrancy guard and the current-observer pointer are **transient scheduler state**, explicitly not a node registry. Once a flush drains the queue, none of them retains a node. This is deliberate: the owner remains the single GC root of its reactive island, and the scheduler must never become an accidental strong reference that keeps a dead owner's nodes alive. The leak-detector suite asserts exactly this — after an owner is collected, every signal, computed and effect it created is reclaimed, with zero retained references — which is only possible because the scheduling machinery holds nothing once the queue empties.

Sources: [zfa_signals.dart](lib/src/signals/zfa_signals.dart#L85-L98), [signal_leak_detector_test.dart](test/unit/signals/signal_leak_detector_test.dart#L27-L112)

## Where to Go Next

With the scheduler understood, the natural next step is to see how the normalized store layers reactive revisions on top of these primitives in [Normalization, Reactive Revisions, Immutable Queries and Documents](16-normalization-reactive-revisions-immutable-queries-and-documents). For the ownership and dependency-tracking semantics that the scheduler relies on, revisit [The Owner-Keyed Reactive Graph: Signal, Computed and Effect](13-the-owner-keyed-reactive-graph-signal-computed-and-effect). And for the event-driven analogue of these depth and cycle guards, see [Event-Driven Reactions with the Bus, Depth and Cycle Guards](24-event-driven-reactions-with-the-bus-depth-and-cycle-guards).