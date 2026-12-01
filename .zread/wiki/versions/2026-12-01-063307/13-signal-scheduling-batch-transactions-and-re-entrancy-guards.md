The reactive primitives introduced in [Owner-Keyed Reactive Graph: ZfaSignal, ZfaComputed, and ZfaEffect](12-owner-keyed-reactive-graph-zfasignal-zfacomputed-and-zfaeffect.md) define *what* a reactive node is, but say nothing about *when* a node actually re-runs. This page dissects that timing machinery: a single module-global scheduler that turns a fan-out of signal writes into a controlled, coalesced, stack-safe flush. The scope here is deliberately narrow — the queue, the batch counter, the re-entrancy flag, and the change-detection gate that together guarantee every subscriber runs exactly once per settled state, no matter how deep or wide the cascade. Ownership and garbage-collection semantics are covered on the previous page; here we assume the reader already understands the owner-as-GC-root model and focus purely on the **scheduling contract**.

Sources: [zfa_signals.dart](../../../../lib/src/signals/zfa_signals.dart#L1-L17)

## The Transient Scheduler State

The scheduler is not an object — it is four module-level variables that hold only *transient* state, deliberately kept separate from any node registry so that a drained queue retains nothing. A `DoubleLinkedQueue<_Node>` holds the pending set, an `int` tracks nesting depth, a `bool` guards re-entry, and a nullable `_Node` records the observer currently tracking reads. Because none of these structures strongly reference the owner-keyed nodes once a flush completes, they never become an accidental GC root that would defeat the leak-free ownership model.

| Variable | Type | Role | Lifetime |
| --- | --- | --- | --- |
| `_queue` | `DoubleLinkedQueue<_Node>` | Pending nodes awaiting processing | Emptied every flush |
| `_batchDepth` | `int` | Open `zfaBatch` nesting count | Returns to 0 after outermost close |
| `_draining` | `bool` | Re-entrancy guard for `_drain` | True only during a flush |
| `_currentObserver` | `_Node?` | Node currently tracking its reads | Non-null only during a compute/run |

The choice of `DoubleLinkedQueue` is a complexity decision, not a stylistic one: it provides O(1) removal from the front, so draining a pending set of *n* nodes costs O(n) rather than the O(n²) a `List`-based `removeAt(0)` would incur. The comment at the declaration makes this rationale explicit — a large cascade is drained in linear time.

Sources: [zfa_signals.dart](../../../../lib/src/signals/zfa_signals.dart#L85-L98)

## The Scheduling Algorithm: Deduplicate, Enqueue, Drain

Every reactive node mixes in `_Node`, which carries the subscription bookkeeping and the single entry point into the scheduler, `_schedule()`. The method is a study in defensive minimalism: if the node is already queued it returns immediately, so a node that is written ten times before the queue is serviced is enqueued exactly once. Only when the node is newly queued *and* no batch is open (`_batchDepth == 0`) does it trigger an immediate `_drain()`. This single conditional is the hinge on which both batching and immediate execution turn.

```mermaid
flowchart TD
    A["signal.value = x"] --> B{"_value == value ?"}
    B -- "equal (no-op)" --> Z["return, no notify"]
    B -- "differs" --> C["for each subscriber (copy)"]
    C --> D["_schedule()"]
    D --> E{"_queued ?"}
    E -- "already queued" --> Z
    E -- "newly queued" --> F["_queued = true; _queue.add(this)"]
    F --> G{"_batchDepth == 0 ?"}
    G -- "inside batch" --> Z
    G -- "no batch" --> H["_drain()"]
```

The `_queued` flag is the first of two re-entrancy defenses and is what makes **write coalescing** possible even without an explicit batch: repeated writes to the same signal between flushes collapse into one queued node. The subscriber iteration itself walks over a *copy* of the subscriber list (`List<_Node>.of(_subscribers)`), which is essential because a node's `_process()` may re-subscribe and mutate the live list mid-iteration.

Sources: [zfa_signals.dart](../../../../lib/src/signals/zfa_signals.dart#L55-L83), [zfa_signals.dart](../../../../lib/src/signals/zfa_signals.dart#L144-L157)

## The Drain Loop and the Re-entrancy Guard

`_drain()` is where the stack-safety guarantee lives. A naive recursive scheduler would call `_drain` again from inside `_schedule` every time a processed node writes another signal, growing one stack frame per node in the cascade. The `_draining` boolean is the **re-entrancy guard** that prevents this: while a drain is in flight, any nested `_schedule` call sees `_draining == true`, enqueues its node, and returns without recursing. The single `while` loop at the outer level then picks up the newly enqueued node on its next iteration.

```mermaid
flowchart LR
    subgraph Flush["One _drain() invocation"]
        W["while _queue not empty"] --> P["node = removeFirst()"]
        P --> Q["node._queued = false"]
        Q --> R["node._process()"]
        R --> W
    end
    R -. "writes signal → _schedule" .-> S{"_draining ?"}
    S -- "true: enqueue only" --> W
```

The loop is wrapped in `try/finally` so `_draining` is always reset to `false` even if a node's `_process()` throws — a stuck guard would freeze the entire reactive graph permanently. The iterative structure is not theoretical: the batch test suite exercises a **50,000-deep cascade** in which each effect writes the next signal in a chain, and asserts the tail signal settles to the head's value. The comment documents that the older recursive drain would have overflowed the Dart stack on exactly this input.

Sources: [zfa_signals.dart](../../../../lib/src/signals/zfa_signals.dart#L93-L112), [zfa_batch_test.dart](../../../../test/unit/signals/zfa_batch_test.dart#L100-L118)

## Batch Transactions with `zfaBatch`

`zfaBatch` groups a body of writes into a single transaction by incrementing `_batchDepth` on entry and decrementing it in a `finally` block on exit. While the depth is greater than zero, `_schedule` only enqueues — it never drains — so subscribers accumulate in the queue without firing. The flush happens exactly once, when the *outermost* batch closes and drives the depth back to zero. This gives **transactional semantics**: observers see the final settled state, never the intermediate values.

The nesting behavior is the critical property. An inner `zfaBatch` decrements the depth but leaves it positive, so it must *not* flush; the test suite asserts this directly by checking that the effect run count is unchanged at the inner close and only increments after the outer close. An empty batch is a well-defined no-op — the depth increments and decrements with nothing queued, so no flush work occurs.

| Scenario | Writes | Effect re-runs | Guarantee |
| --- | --- | --- | --- |
| Single write, no batch | 1 | 1 (immediate) | Synchronous flush |
| Two writes in one batch | 2 | 1 | Coalesced to settled state |
| Nested batches | 2 | 1 | Inner close does not flush |
| Empty batch | 0 | 0 | No-op |
| Computed read after batch | 3 | 1 compute | Lazy recompute sees final value |

Sources: [zfa_signals.dart](../../../../lib/src/signals/zfa_signals.dart#L114-L125), [zfa_batch_test.dart](../../../../test/unit/signals/zfa_batch_test.dart#L5-L86)

## Change Detection and the Equality Gate

Batching and dedup only reduce *how often* nodes run; the **equality gate** in the signal setter reduces *whether* they run at all. The setter compares the incoming value against the current one with `==` and returns early when they are equal, so an assignment that does not change the value is a true no-op that never touches the subscriber list. This is why the effect test suite can assert that assigning `1` over an existing `1` leaves the run count untouched.

There is one sharp edge the source documents explicitly: because the gate is defined by `==`, a `double.nan` value — which never compares equal to itself — notifies subscribers on *every* write. Value types that need NaN to behave as a stable identity must normalize it before assignment. This is a deliberate, documented contract rather than a hidden bug, and advanced callers are expected to account for it.

Sources: [zfa_signals.dart](../../../../lib/src/signals/zfa_signals.dart#L144-L157), [zfa_effect_test.dart](../../../../test/unit/signals/zfa_effect_test.dart#L29-L39)

## Cascade Propagation and Dependency Re-subscription

When a queued node is processed, its `_process()` differs by node type but shares a common rhythm: set itself as `_currentObserver`, clear old dependencies, run, and restore the previous observer in a `finally`. A `ZfaComputed._process` marks itself dirty and schedules *its* subscribers, propagating the invalidation downstream without recomputing eagerly — the actual recompute is deferred to the next `value` read, preserving laziness. A `ZfaEffect._process` simply re-runs its body, re-subscribing to exactly the signals read on that pass.

This re-subscription on every run is what makes **conditional dependencies** correct. Because `_clearDependencies` runs before each compute/run and each read re-adds only the dependencies actually touched, a branch that stops reading a signal correctly drops that subscription. The cascade test demonstrates the emergent behavior: an effect that mirrors one signal into another, feeding a third observing effect, settles the whole chain within a *single* flush — the mirror effect enqueues the observer, and the drain loop services it before returning.

```mermaid
flowchart TD
    S["source.value = 42"] --> M["mirror effect _process"]
    M --> MW["mirror.value = 42"]
    MW --> SCH["_schedule(observer)"]
    SCH --> DR["_drain loop picks up observer"]
    DR --> O["observer _process → observed = 42"]
```

Sources: [zfa_signals.dart](../../../../lib/src/signals/zfa_signals.dart#L174-L224), [zfa_batch_test.dart](../../../../test/unit/signals/zfa_batch_test.dart#L88-L98), [zfa_computed_test.dart](../../../../test/unit/signals/zfa_computed_test.dart#L40-L61)

## Why This Design Holds Under Garbage Collection

The scheduler's transience is not incidental — it is load-bearing for the ownership model. Because `_queue`, `_batchDepth`, `_draining`, and `_currentObserver` hold no strong references to nodes once a flush drains, they cannot keep a dead owner's reactive island alive. The leak-detector suite confirms this by building signal/computed/effect islands, dropping every strong reference, forcing a GC through allocation pressure, and asserting that all nodes are reclaimed. A node whose owner is gone but which the caller still holds survives — and its weak back-reference correctly reports `isOwnerAlive == false`, proving the scheduler never became an unintended retention path.

Sources: [zfa_signals.dart](../../../../lib/src/signals/zfa_signals.dart#L85-L98), [signal_leak_detector_test.dart](../../../../test/unit/signals/signal_leak_detector_test.dart#L27-L114)

## Where to Go Next

Having traced how the graph schedules and coalesces its own updates, the natural next step is the type layer that lets a normalized store feed these signals — see [Reflection-Free Entity Descriptors and ZfaTypeRegistry](14-reflection-free-entity-descriptors-and-zfatyperegistry.md). To see the reactive revisions that a `ZfaStore` publishes into this scheduler, continue to [ZfaStore Normalization, Reactive Revisions, ZfaQuery, and ZfaDocument](15-zfastore-normalization-reactive-revisions-zfaquery-and-zfadocument.md). For the broader, asynchronous counterpart to this synchronous choreography — event-driven reactions with their own cycle guards — read [Event-Driven Choreography with ZfaReactionBus and Cycle Guards](20-event-driven-choreography-with-zfareactionbus-and-cycle-guards.md).