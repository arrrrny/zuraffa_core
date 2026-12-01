The signals layer is the smallest file in the Zuraffa kernel and the one every other reactive subsystem depends on: 226 lines that define three primitives, one scheduler hook, and a lifetime model built on a single `Expando`. Its scope is deliberately narrow — a **synchronous** dependency graph in which the *owner object you pass to the constructor is the only GC root of the island it creates*. This page explains what each primitive is for, how dependency tracking actually happens (as a side effect of reading), and why owner-keying makes the graph leak-free by construction rather than by discipline. Scheduling order, batch semantics, and the re-entrancy guard are covered separately in [Signal Scheduling, Batch Transactions, and Re-entrancy Guards](13-signal-scheduling-batch-transactions-and-re-entrancy-guards.md).

Sources: [zfa_signals.dart](../../../../lib/src/signals/zfa_signals.dart#L1-L17), [zfa_signals.dart](../../../../lib/src/signals/zfa_signals.dart#L201-L225)

## The Owner Is the Only GC Root

Everything unusual about this graph follows from one design decision: nodes never register themselves in a global strong collection. Instead, each node keeps a `WeakReference` back to its owner and adds itself to a per-owner list that lives inside an `Expando` keyed weakly by that owner. An `Expando` never strongly holds its key, so the moment the owner becomes unreachable the entry vanishes, the node list becomes unreachable, and the entire island — signals, computeds, effects, and every subscription link between them — is reclaimed in the same collection cycle. The per-owner list is strong precisely so nodes live *exactly* as long as their owner does, and no longer.

The diagram below shows the ownership topology. Read it as two superimposed graphs: a **weak-keyed ownership graph** (dotted) that decides lifetime, and a **strong dependency graph** (solid arrows) that decides notification flow. The dependency edges are what would normally leak in a naive signals implementation; here they are strictly interior to an island whose exterior boundary is the owner.

```mermaid
flowchart LR
    O["owner (any Object)"] -. "weak key" .-> E["Expando&lt;_OwnerState&gt;"]
    E --> S["_OwnerState._nodes (strong)"]
    S --> N1["ZfaSignal"]
    S --> N2["ZfaComputed"]
    S --> N3["ZfaEffect"]
    N1 -. "WeakReference" .-> O
    N2 -. "WeakReference" .-> O
    N3 -. "WeakReference" .-> O
    N1 -->|"_subscribers"| N2
    N2 -->|"_subscribers"| N3
```

The consequence is a testable invariant, not an aspiration. `SignalLeakDetector` holds only `WeakReference`s to the nodes an owner created, drops every strong reference, provokes a collection, and asserts that nothing survives; a second test keeps the node alive while dropping the owner and asserts that `isOwnerAlive` flips to `false`, proving the weak back-reference reports owner death rather than node death. Because the Dart VM exposes no `System.gc`, collection is provoked by allocation pressure plus an event-loop yield, and an inconclusive run is *skipped* rather than reported as a leak — a GC hiccup must never surface as a red build.

Sources: [zfa_signals.dart](../../../../lib/src/signals/zfa_signals.dart#L21-L47), [signal_leak_detector_test.dart](../../../../test/unit/signals/signal_leak_detector_test.dart#L15-L52), [signal_leak_detector_test.dart](../../../../test/unit/signals/signal_leak_detector_test.dart#L92-L112)

## Three Roles, One Graph

The three primitives are not three variants of the same thing; they occupy distinct positions in a dependency chain. A **ZfaSignal** is a leaf that holds state. A **ZfaComputed** is an interior node that derives state and is itself subscribable. A **ZfaEffect** is a sink that observes but produces no value. Both signals and computeds are *dependencies* (they carry a subscriber list); both computeds and effects are *nodes* (they track what they read and get scheduled when it changes). A signal is a dependency but not a node; an effect is a node but not a dependency.

| Primitive | Role in the graph | Eager or lazy | Cache | Subscribable by others | Created with |
| --- | --- | --- | --- | --- | --- |
| `ZfaSignal<T>` | Source of mutable state (leaf) | Eager, holds a value from construction | Not applicable | Yes | `ZfaSignal(owner, initial)` |
| `ZfaComputed<T>` | Derived value (interior) | Lazy, runs on first read | Yes, until a dependency changes | Yes | `ZfaComputed(owner, compute)` |
| `ZfaEffect` | Side effect (sink) | Eager, runs once at construction | No | No | `ZfaEffect(owner, run)` |

The structural split is expressed in the source as two mixins — `_Dependency` contributes `_subscribers`, `_Node` contributes `_dependencies` plus a `_queued` flag — which the classes then combine: `ZfaSignal` mixes in `_Dependency` only, `ZfaComputed` mixes in both, `ZfaEffect` mixes in `_Node` only. That combination is the type-level statement of the table above, and it is why a computed can feed an effect while a signal cannot be scheduled.

Sources: [zfa_signals.dart](../../../../lib/src/signals/zfa_signals.dart#L49-L83), [zfa_signals.dart](../../../../lib/src/signals/zfa_signals.dart#L132-L134), [zfa_signals.dart](../../../../lib/src/signals/zfa_signals.dart#L166-L168)

## Dependency Tracking Is a Side Effect of Reading

There is no `subscribe` call and no explicit dependency declaration anywhere in the public API. Tracking works through a single module-level variable, `_currentObserver`, which is non-null only while a computed is recomputing or an effect is running. Every `value` getter — on both signals and computeds — begins with `_currentObserver?._addDependency(this)`. So *reading a value inside a tracked node is the subscription*, and the dependency set is discovered by execution rather than declared by the programmer.

Before each recompute or re-run, the node calls `_clearDependencies()`, which removes it from every previous dependency's subscriber list, and then re-derives the set from scratch during that run. This is what makes **conditional reads correct**: a computed that reads `toggle.value ? a.value : b.value` subscribes only to `toggle` and `a` on the first run, so writing `b` does not recompute it; after the toggle flips, the next run subscribes to `toggle` and `b`, and now writing `a` is inert. The test suite asserts exactly this four-step swap in both directions. `_addDependency` guards with `contains`, so reading the same signal twice in one run yields one subscription and therefore one re-run, not two.

Sources: [zfa_signals.dart](../../../../lib/src/signals/zfa_signals.dart#L61-L73), [zfa_signals.dart](../../../../lib/src/signals/zfa_signals.dart#L98-L98), [zfa_computed_test.dart](../../../../test/unit/signals/zfa_computed_test.dart#L40-L61), [zfa_effect_test.dart](../../../../test/unit/signals/zfa_effect_test.dart#L55-L67)

## ZfaSignal: Change Detection by Equality

A signal is the plainest possible primitive: a mutable field, a getter that records the observer, and a setter that notifies. The setter's contract is where the precision lies — it short-circuits on `_value == value`, so **a write that compares equal to the current value is a complete no-op** and produces no notification, no recompute, and no effect run. This gives you referential-change semantics for free on value types and makes redundant assignments harmless.

The documented edge case is worth internalizing: because the gate is `==`, a `double.nan` value never compares equal to itself and therefore notifies on *every* write. Value types that need NaN to behave as a stable value must normalize it before assignment. When notification does happen, the setter iterates over a *copy* of the subscriber list (`List<_Node>.of`), so a subscriber that mutates the graph during notification cannot corrupt the iteration in progress.

Sources: [zfa_signals.dart](../../../../lib/src/signals/zfa_signals.dart#L136-L157), [zfa_signal_test.dart](../../../../test/unit/signals/zfa_signal_test.dart#L19-L43)

## ZfaComputed: Lazy, Cached, Self-Invalidating

A computed is a memoized function with automatic dependency discovery. Its `_cached` field is `late` and `_dirty` starts `true`, so nothing runs at construction: the first `value` read executes `compute` with `_currentObserver` set to itself, caches the result, and clears `_dirty`. Subsequent reads return the cache without invoking `compute` at all — the suite asserts `computes == 1` across two reads. Invalidating is equally lazy: when a dependency notifies, `_process` does not recompute, it only sets `_dirty = true` and propagates the schedule to its own subscribers. The actual recomputation is deferred to the next read, which means a computed nobody reads never runs, and a computed read once after ten writes runs exactly once and observes the final state.

Because a computed is also a dependency, chains compose without any wiring: `timesTen` reading `plusOne` reading `source` forms a three-node path in which a single write to `source` marks the middle node dirty, which schedules the outer one, which recomputes on read. An effect that reads a computed subscribes to the *computed*, not to the signals underneath it, so the effect re-runs exactly when the computed's value is invalidated.

Sources: [zfa_signals.dart](../../../../lib/src/signals/zfa_signals.dart#L160-L198), [zfa_computed_test.dart](../../../../test/unit/signals/zfa_computed_test.dart#L6-L38), [zfa_computed_test.dart](../../../../test/unit/signals/zfa_computed_test.dart#L69-L84)

## ZfaEffect: The Synchronous Observer

An effect is the only primitive that performs work rather than holding or deriving value. Its constructor calls `_schedule()` immediately, so **an effect runs once at creation** and then re-runs whenever a dependency it read changes; each run clears and rebuilds its dependency set, exactly like a computed. There is no handle to dispose of and no manual teardown: the effect's lifetime *is* its owner's lifetime, and the subscription links die with the island.

The following sequence diagram traces a single write end to end. The prerequisite is the observer model from the previous sections: the effect has already read `total`, so it appears in `total`'s subscriber list, and `total` appears in `cart`'s.

```mermaid
sequenceDiagram
    participant Caller
    participant Cart as ZfaSignal cart
    participant Total as ZfaComputed total
    participant Effect as ZfaEffect
    Caller->>Cart: value = 4 (differs)
    Cart->>Total: _schedule()
    Total->>Total: _process(): _dirty = true
    Total->>Effect: _schedule()
    Effect->>Effect: _process(): clear deps, run()
    Effect->>Total: value (read)
    Total->>Cart: value (read)
    Total-->>Effect: 50.0 (recomputed, cached)
```

Two properties of this flow are structural rather than incidental. First, the graph is **pull-based on read and push-based on invalidation**: writes push *dirtiness*, values are pulled only when read. Second, cross-owner writes are inert — a signal owned by `ownerA` notifies only its own subscribers, so an effect owned by `ownerB` never runs for it, which the suite verifies explicitly. Isolation between islands is a consequence of the ownership model, not an extra check.

Sources: [zfa_signals.dart](../../../../lib/src/signals/zfa_signals.dart#L75-L83), [zfa_signals.dart](../../../../lib/src/signals/zfa_signals.dart#L191-L224), [zfa_signal_test.dart](../../../../test/unit/signals/zfa_signal_test.dart#L61-L76), [zfa_effect_test.dart](../../../../test/unit/signals/zfa_effect_test.dart#L5-L27)

## Composition in Practice

The canonical shape is three lines: one signal for input, one computed for derivation, one effect for observation — all sharing an owner. The executable example builds a cart quantity signal, a `total` computed over it, and an effect that records every observed total; wrapping two writes in `zfaBatch` yields exactly one effect run observing the final value, and the same pattern is then reused with a `ZfaStore` read inside a computed so store mutations flow through the identical graph.

```dart
final owner = Object();
final cart = ZfaSignal<int>(owner, 2);
final total = ZfaComputed<double>(owner, () => cart.value * 12.5);

final seen = <double>[];
ZfaEffect(owner, () => seen.add(total.value));

zfaBatch(() {
  cart.value = 3;
  cart.value = 4;
});
// seen.length == 2: the initial run plus one flush for the whole batch
```

The graph is also the kernel's universal reactivity substrate, which is why the owner parameter appears throughout the public API. `ZfaController` publishes its lifecycle as a `ZfaSignal<AsyncSlice<D>>` scoped to the caller's owner, so a widget-layer observer and the controller share one island. `ZfaStore` bumps an owner-keyed revision signal on every mutation, and `ZfaDocument` / `ZfaQuery` wrap reads in a `ZfaComputed`, making the store just another dependency in the same graph. The public surface test pins all four names — `ZfaSignal`, `ZfaComputed`, `ZfaEffect`, `zfaBatch` — as an exported allowlist entry, so the primitives cannot be renamed or dropped without a release-level test failure.

Sources: [zuraffa_core_example.dart](../../../../example/bin/zuraffa_core_example.dart#L148-L181), [zfa_controller.dart](../../../../lib/src/controller/zfa_controller.dart#L12-L19), [zfa_store.dart](../../../../lib/src/store/zfa_store.dart#L17-L39), [public_surface_test.dart](../../../../test/release/public_surface_test.dart#L69-L78)

## Lifetime and Semantics Checklist

The table below condenses the guarantees you can rely on when building on these primitives, together with the observable that proves each one.

| Guarantee | Mechanism | Verified by |
| --- | --- | --- |
| Island dies with its owner | Weak-keyed `Expando` + strong per-owner node list | Zero retained references after owner collection |
| Node can outlive owner without lying | `WeakReference` back-pointer, `isOwnerAlive` | Node alive, owner collected → `isOwnerAlive == false` |
| Equal writes are free | `_value == value` short-circuit in the setter | Effect run count unchanged after equal assignment |
| Conditional dependencies are exact | Clear-and-rebuild on every tracked run | Toggle test: the unread branch stays inert |
| Repeated reads subscribe once | `contains` guard in `_addDependency` | Two reads, one re-run |
| Computeds are lazy and cached | `late _cached` + `_dirty` flag | `computes == 1` across repeated reads |
| Invalidation is not recomputation | `_process` only marks dirty and propagates | Computed read after a batch recomputes once |
| Cross-owner isolation | Per-node subscriber lists, no global registry | `ownerA` write leaves `ownerB` effect at one run |

One caveat belongs with the checklist rather than in a footnote: `isOwnerAlive` describes the *owner*, not the node. A node you keep in a local variable survives its owner's collection because you are holding it — the graph is not force-torn-down, it simply becomes an island with a dead root that will be reclaimed as soon as you release the node yourself.

Sources: [zfa_signals.dart](../../../../lib/src/signals/zfa_signals.dart#L36-L47), [zfa_signals.dart](../../../../lib/src/signals/zfa_signals.dart#L144-L157), [signal_leak_detector_test.dart](../../../../test/unit/signals/signal_leak_detector_test.dart#L57-L106)

## Where to Go Next

The scheduler that turns a marked-dirty node into an ordered flush — the pending `DoubleLinkedQueue`, `_batchDepth`, and the `_draining` re-entrancy guard — is the natural continuation: [Signal Scheduling, Batch Transactions, and Re-entrancy Guards](13-signal-scheduling-batch-transactions-and-re-entrancy-guards.md). To see the graph consumed as a first-class dependency, read [ZfaStore Normalization, Reactive Revisions, ZfaQuery, and ZfaDocument](15-zfastore-normalization-reactive-revisions-zfaquery-and-zfadocument.md) and [Pure-Dart ZfaController and Normalized ZfaFeatureState](10-pure-dart-zfacontroller-and-normalized-zfafeaturestate.md). For the harness that turns the owner-as-GC-root property into a CI verdict — including the distinction between a *passed* and a *certified* leak report — continue to [Proof Primitives: Virtual Clock, Leak Detector, Fuzz Runner, and Differential Gate](24-proof-primitives-virtual-clock-leak-detector-fuzz-runner-and-differential-gate.md). If ownership boundaries are still the open question in your mind, [Non-Negotiable Kernel Rules and Dependency Boundaries](05-non-negotiable-kernel-rules-and-dependency-boundaries.md) states the layering these primitives sit inside.