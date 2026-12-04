Zuraffa’s reactive layer is a small synchronous graph built from three public primitives: **ZfaSignal** stores mutable state, **ZfaComputed** derives cached state from tracked reads, and **ZfaEffect** runs side effects in response to those reads. Its defining architectural constraint is lifetime ownership: every node is associated with an owner object, and that owner is the single garbage-collection root for the node’s entire reactive island. This page explains dependency capture, change propagation, owner-based reclamation, and the boundary between these primitives and batch scheduling.

Sources: [zfa_signals.dart](lib/src/signals/zfa_signals.dart#L1-L17)

## The Three Roles in One Synchronous Graph
The graph has two kinds of participants. A **dependency** can be read and can hold subscribers; both signals and computeds implement this role. A **node** tracks what it reads and is scheduled when a dependency changes; both computeds and effects implement this role. A computed is therefore both a node and a dependency, which is what allows computeds to form chains without any additional wiring. An effect is only a node, so it can propagate writes but cannot itself be read as a reactive value.

```mermaid
flowchart LR
    O[Owner object]
    S[ZfaSignal]
    C[ZfaComputed]
    E[ZfaEffect]
    O -. weak back-reference .-> S
    O -. weak back-reference .-> C
    O -. weak back-reference .-> E
    S -->|read subscribes| C
    S -->|read subscribes| E
    C -->|read subscribes| E
    C -->|cached dependency| E
```

The public surface is deliberately small: a signal exposes `value`, a computed exposes `value`, an effect exposes only `isOwnerAlive`, and `zfaBatch` groups writes. There is no public dispose operation because reclamation is tied to owner reachability rather than manual teardown.

Sources: [zfa_signals.dart](lib/src/signals/zfa_signals.dart#L49-L83), [zfa_signals.dart](lib/src/signals/zfa_signals.dart#L127-L175), [zfa_signals.dart](lib/src/signals/zfa_signals.dart#L201-L226), [public_surface_test.dart](test/release/public_surface_test.dart#L69-L79)

## Ownership Is a Lifetime Boundary, Not an Authorization Boundary
Every node stores its owner through a `WeakReference` and registers itself in a per-owner `_OwnerState`. That state is held by a global `Expando`, whose key is weak: the registry does not keep an otherwise unreachable owner alive. The owner’s state strongly holds its nodes, while each node holds only the owner weakly. Consequently, dropping the owner makes the state, nodes, and subscription links unreachable together; retaining a node directly does not resurrect the owner.

This distinction matters when interpreting `isOwnerAlive`. It reports whether the weak back-reference still resolves, not whether the node is still usable or whether the caller has authorization to use it. A caller-held node can therefore report a dead owner while remaining reachable itself. The leak tests make both outcomes explicit: an untouched island is reclaimed, whereas a deliberately retained node survives with `isOwnerAlive == false`.

| Ownership relationship | Strength | Consequence |
|---|---|---|
| `Expando` key to owner | Weak | Owner collection removes the registry entry |
| Owner state to nodes | Strong | Nodes live exactly as long as owner state |
| Node to owner | Weak | A retained node cannot keep its owner alive |
| Dependency to subscriber | Strong within graph | Island remains connected until owner is collected |

Sources: [zfa_signals.dart](lib/src/signals/zfa_signals.dart#L21-L46), [signal_leak_detector_test.dart](test/unit/signals/signal_leak_detector_test.dart#L54-L67), [signal_leak_detector_test.dart](test/unit/signals/signal_leak_detector_test.dart#L92-L112)

## Signal Writes Notify Only Actual Changes
Reading a signal inside a computed or effect adds that reader to the signal’s subscriber list. Assigning `value` first applies an `==` equality check and returns immediately for an equal value. For an unequal value, the signal updates its storage and schedules a snapshot of its current subscribers. Reads outside a tracked node do not create subscriptions, and repeated reads by the same node do not create duplicate subscriptions because dependency insertion checks for containment first.

The equality rule has a precise edge case: a `double.nan` write is not equal to the existing value under `==`, so it notifies on every assignment. Likewise, user-defined equality determines whether a write is considered effective. The reactive layer does not introduce a separate deep-equality or NaN-normalization policy.

Sources: [zfa_signals.dart](lib/src/signals/zfa_signals.dart#L61-L73), [zfa_signals.dart](lib/src/signals/zfa_signals.dart#L138-L157), [zfa_effect_test.dart](test/unit/signals/zfa_effect_test.dart#L29-L39), [zfa_effect_test.dart](test/unit/signals/zfa_effect_test.dart#L55-L67)

## Computeds Are Lazy, Cached and Re-Subscribed
A computed starts dirty. Its first read installs itself as the current observer, clears old dependencies, evaluates the compute function, caches the result, and restores the previous observer. Later reads return that cache until a dependency marks the computed dirty. When a dependency changes, the computed does not eagerly recompute: it marks itself dirty and propagates scheduling to its own subscribers. The next read performs the actual recomputation.

Clearing and rebuilding dependencies on every compute is what makes conditional derivations correct. If a toggle changes which signal is read, the unread branch is removed from the dependency set and cannot trigger later recomputation. The same mechanism supports computed-to-computed chains and lets an effect observe a computed as one dependency while the computed independently tracks its sources.

| Phase | Trigger | Result |
|---|---|---|
| Initial read | `_dirty == true` | Compute once and cache |
| Cached read | No dependency invalidation | Return cache without compute |
| Dependency write | Subscriber scheduled | Mark dirty; notify downstream |
| Next read after invalidation | Dirty cache | Recompute and replace dependencies |

Sources: [zfa_signals.dart](lib/src/signals/zfa_signals.dart#L160-L199), [zfa_computed_test.dart](test/unit/signals/zfa_computed_test.dart#L6-L38), [zfa_computed_test.dart](test/unit/signals/zfa_computed_test.dart#L40-L61)

## Effects Capture Reads by Running
An effect schedules itself during construction, so creation produces one immediate run when the scheduler drains. During processing, it becomes the current observer, clears prior dependencies, and invokes its callback. Every signal or computed read during that callback is captured automatically; there is no explicit subscription declaration. A write to a captured dependency schedules the effect again, and the next run replaces the old dependency set with the newly observed one.

Effects execute synchronously through the scheduler. A single write outside a batch is processed immediately, while writes made during a batch are deferred until the outermost batch closes. The callback’s reads—not lexical proximity or owner identity—determine which changes rerun it.

Sources: [zfa_signals.dart](lib/src/signals/zfa_signals.dart#L75-L83), [zfa_signals.dart](lib/src/signals/zfa_signals.dart#L206-L225), [zfa_effect_test.dart](test/unit/signals/zfa_effect_test.dart#L6-L27), [zfa_effect_test.dart](test/unit/signals/zfa_effect_test.dart#L41-L53)

## Propagation, Coalescing and Cascades
A scheduled node is entered into a global queue only once at a time. If batch depth is zero, the outermost scheduler drains that queue immediately. `zfaBatch` increments the depth for its body and drains only when the outermost body exits, including when the body exits through an exception. Nested batches therefore share one transaction boundary. A queued computed is invalidated once even if several of its dependencies change before it is processed.

The drain loop is iterative and guarded against re-entry. An effect that writes another signal can enqueue additional work, but the existing drain consumes it rather than recursively invoking another drain. This preserves a single flush for cascades and avoids one stack frame per cascade link; the tests exercise a 50,000-node chain. Scheduling and re-entrancy internals are temporary queue state, not an owner registry, so they do not extend node lifetimes after the queue drains.

Sources: [zfa_signals.dart](lib/src/signals/zfa_signals.dart#L85-L125), [zfa_batch_test.dart](test/unit/signals/zfa_batch_test.dart#L6-L23), [zfa_batch_test.dart](test/unit/signals/zfa_batch_test.dart#L37-L74), [zfa_batch_test.dart](test/unit/signals/zfa_batch_test.dart#L88-L118)

## A Minimal Reactive Island
The following example keeps all three primitives under one owner. The computed is lazy, the effect runs immediately, and both writes inside the batch produce only one effect rerun. The local variables are owned by the surrounding `main` invocation; in a real application the owner would be a feature, controller, or another deliberately scoped lifetime object.

```dart
final owner = Object();
final first = ZfaSignal<int>(owner, 1);
final second = ZfaSignal<int>(owner, 2);
final sum = ZfaComputed<int>(owner, () => first.value + second.value);

ZfaEffect(owner, () => print(sum.value)); // Prints 3 immediately.

zfaBatch(() {
  first.value = 10;
  second.value = 20;
}); // Prints 30 once.
```

The important sequence is: the effect reads `sum`, `sum` tracks `first` and `second`, and the batch schedules the effect only once. After the batch, the effect reads the computed’s final derived value. For collection, no member of this island should be retained in a long-lived structure after its owner becomes unreachable.

Sources: [zfa_computed_test.dart](test/unit/signals/zfa_computed_test.dart#L69-L84), [zfa_batch_test.dart](test/unit/signals/zfa_batch_test.dart#L6-L23), [zfa_signals.dart](lib/src/signals/zfa_signals.dart#L114-L125)

## Verifying Owner-Keyed Reclamation
`ZfaSignalLeakDetector` verifies the ownership contract without confusing collection timing with a leak. It stores weak references to selected nodes; after the caller drops strong references, a supplied collection-pressure function runs, and `verify` reports the watched indexes still reachable. A report with no watched nodes is only a vacuous pass; `certified` requires at least one watched node and zero survivors. The signal tests use allocation pressure and an inconclusive-GC skip, while the proof primitive provides a deterministic caller-supplied pressure seam.

Sources: [zfa_signal_leak_detector.dart](lib/src/proof/zfa_signal_leak_detector.dart#L15-L40), [zfa_signal_leak_detector.dart](lib/src/proof/zfa_signal_leak_detector.dart#L43-L95), [signal_leak_detector_test.dart](test/unit/signals/signal_leak_detector_test.dart#L6-L24), [signal_leak_detector_test.dart](test/unit/signals/signal_leak_detector_test.dart#L84-L112)

## Reading Next
Continue with **[Scheduling, Batch Transactions and Re-entrancy Guards](14-scheduling-batch-transactions-and-re-entrancy-guards)** for the queue and transaction mechanics in depth. Then see **[Normalization, Reactive Revisions, Immutable Queries and Documents](16-normalization-reactive-revisions-immutable-queries-and-documents)** for how store revisions and document computeds use this graph, and **[The Pure-Dart Controller as the Single Binding Point](20-the-pure-dart-controller-as-the-single-binding-point)** for controller-owned status signals.