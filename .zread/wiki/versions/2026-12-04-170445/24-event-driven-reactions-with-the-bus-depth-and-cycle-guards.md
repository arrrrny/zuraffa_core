The `ZfaReactionBus` is Zuraffa's answer to a deceptively hard question: how do you let a set of independent use cases *chain themselves together* — one's output becoming the next's input — without any of them knowing the others exist, and without a badly wired graph spinning forever? It is the runtime's **event-driven choreography primitive** (ZFC-005): you register typed *reactions* that map an `(input, output)` type pair to the next intent, hand the bus a single intent and a runner, and it walks the chain to its terminal result. This page dissects that machine for advanced developers: the type-erased matching model, the single-hop dispatch loop, and the two independent guards — a **depth guard** and a **cycle guard** — that turn a mis-wired or adversarial graph into a typed `AppFailure.policyDenied` instead of an endless cascade.

Sources: [zfa_reaction_bus.dart](lib/src/pipeline/zfa_reaction_bus.dart#L50-L95)

## The Choreography Model: Reactions as Typed Edges

A choreography is a directed graph whose nodes are intents and whose edges are reactions. The bus makes that graph concrete with two types. A `ZfaReaction<I, O>` is one typed edge: it declares that when a hop consumes an `I` and produces an `O`, the pair should be mapped — via `toIntent` — to the next intent. The bus stores every reaction **type-erased** as `ZfaReaction<Object, Object>` and recovers type safety at match time: `matches` returns true only when the hop's runtime `intent is I && output is O`, and `resolve` casts and applies `toIntent` only after a successful match. This is why a reaction "only ever fires for the pair it was registered for" — the `is` checks are the gate.

```mermaid
flowchart LR
    subgraph Registration["Registration (type-erased storage)"]
        R1["ZfaReaction&lt;Import, Order&gt;"]
        R2["ZfaReaction&lt;CheckPrice, Price&gt;"]
        R3["ZfaReaction&lt;Notify, Sent&gt;"]
    end
    R1 -->|stored as| Store["List&lt;ZfaReaction&lt;Object,Object&gt;&gt;"]
    R2 -->|stored as| Store
    R3 -->|stored as| Store
    Store -->|runtime is-checks| Match{"matches(intent, output)?"}
```

The runner is deliberately abstract. `ZfaReactionRunner` is a function from `(Object? intent, ZfaContext context)` to a `Future<Result<Object?, AppFailure>>`; the bus never imports a concrete use case. The caller supplies the dispatch — "one runner call is one reaction hop" — which keeps the bus a pure choreography engine that any layer of the application can drive.

Sources: [zfa_reaction_bus.dart](lib/src/pipeline/zfa_reaction_bus.dart#L9-L48)

## Registering and Reading the Graph

You build the graph with `onSuccess<I, O>`, which is generic over the `(I, O)` pair so the compiler checks your `toIntent` signature at the registration site. Each reaction carries a `reactionId` — the causal name of the hop. When you omit it, the bus defaults to `reaction-<registration index>`, so the ids of a fixed registration sequence are **deterministic** and reproducible across runs. This determinism matters because the id is what gets stamped on the child context and reported when a cycle is halted.

The `reactions` getter exposes the graph as an `UnmodifiableListView`: a caller can read the choreography but cannot rewire a live bus through it. A registration is therefore a permanent node in the graph — the cycle guard relies on reaction *identity* being stable, which an immutable-after-registration list guarantees.

| API | Signature role | Guarantee |
| --- | --- | --- |
| `onSuccess<I,O>(toIntent, {reactionId})` | Register a typed edge | Returns the stored reaction; default id `reaction-<index>` |
| `reactions` | Read the graph | Unmodifiable view; registration order preserved |
| `ZfaReaction.matches` | Type gate | True iff `intent is I && output is O` |
| `ZfaReaction.resolve` | Fire the edge | Casts and applies `toIntent` post-match |

Sources: [zfa_reaction_bus.dart](lib/src/pipeline/zfa_reaction_bus.dart#L114-L139) · [zfa_middleware_test.dart](test/unit/zfa_middleware_test.dart#L287-L326)

## The Run Loop: One Hop at a Time

`run` is a single `while (true)` loop that is bounded not by the reaction graph but by the depth guard — a structural guarantee that a mis-wired graph cannot spin it forever. Each iteration performs exactly one hop through `_dispatch`, which calls `context.throwIfDone()` and then the handler, mapping any thrown `AppFailure` onto the result channel. If the hop returns an `Err`, the chain ends immediately with that failure — a failing hop is **never** fed to `onSuccess`. Otherwise the loop looks for the first matching reaction; if none matches, the hop's output is the terminal `Ok` and the chain ends.

```mermaid
flowchart TD
    Start([run intent]) --> Dispatch["_dispatch: throwIfDone + handler"]
    Dispatch -->|Err| RetErr([return Err])
    Dispatch -->|Ok output| Match{"_firstMatch(intent, output)"}
    Match -->|none| RetOk([return Ok output])
    Match -->|reaction| Depth{"fired ≥ maxCascadeDepth?"}
    Depth -->|yes| HaltDepth([halt reaction.cycleDepth])
    Depth -->|no| Cycle{"_isCycle(hop)?"}
    Cycle -->|yes| HaltCycle([halt reaction.cycle])
    Cycle -->|no| Record["record hop; resolve next intent; child context"]
    Record --> Dispatch
```

The ordering of the two guard checks inside the loop is intentional and load-bearing. The depth check runs *before* the hop is recorded and *counts fired hops, not dispatches*, so the handler always gets its first run — `maxCascadeDepth: 1` lets exactly one reaction fire, and the hop that would be the second is refused rather than dispatched. The cycle check then runs against the recorded history before the hop is committed.

Sources: [zfa_reaction_bus.dart](lib/src/pipeline/zfa_reaction_bus.dart#L141-L213)

## The Two Cycle Guards

Choreography is a graph, and a graph can loop. The bus defends against this with **two independent guards** that terminate the chain with a typed `$PolicyDeniedFailure` (via `AppFailure.policyDenied`) rather than a raw exception or an infinite loop. They catch different failure modes and are complementary: the cycle guard catches a chain that *re-enters a state*, while the depth guard bounds a chain that keeps producing *new* states forever.

| Guard | Trigger | Failure code | What it protects against |
| --- | --- | --- | --- |
| **Cycle detection** (`_isCycle`) | Same reaction fires again for a value-equal intent it already consumed | `reaction.cycle` | A chain returned to a state it occupied — would repeat forever |
| **Depth guard** (`maxCascadeDepth`) | A further fired hop would exceed the limit | `reaction.cycleDepth` | Acyclic-but-unbounded recursion (always-new intents) |
| **Constructor floor** | `maxCascadeDepth < 1` | `ArgumentError` at construction | A guard so low it would refuse every cascade |

The cycle check compares **reaction identity** (`identical`) and **intent value** (`!=`, i.e. `==`). One registration is one node, so identity is stable; the consumed intent is compared by value, which means the *intent type's* equality decides what "the same intent" means. The depth guard defaults to `8` hops and is validated at construction to be at least `1`, because a guard of `0` or below would silently disable the handler — a wiring mistake the bus rejects loudly rather than mis-bounding.

Sources: [zfa_reaction_bus.dart](lib/src/pipeline/zfa_reaction_bus.dart#L58-L109) · [zfa_reaction_bus.dart](lib/src/pipeline/zfa_reaction_bus.dart#L215-L234) · [zfa_middleware_test.dart](test/unit/zfa_middleware_test.dart#L413-L511)

## Value Equality and the Retry Trap

Because both guards identify intents by **value** (`==`) rather than identity, the intent type is where the semantics live — and this has two consequences every choreography author must internalize. First, a **retry-style reaction** that maps an intent back to a *value-equal* one (poll-until-ready, backoff, re-fetch) is halted as a cycle on its second firing, even though each attempt is legitimate. The remedy is to make each attempt's intent *distinct* — carry the attempt count in the intent — so the chain becomes a **recursion**, not a cycle. Second, a reaction emitting a new-but-equal intent is caught as a cycle, whereas one emitting a new instance of a type *without* a value-based `==` compares as always-different and is bounded by the depth guard alone.

The test suite pins both edges of this contract. A terminating recursion — a paging reaction that fires for the same reaction many times but with a *new* page number each hop — completes normally and is explicitly *not* a cycle. A self-feeding reaction whose handler returns the intent unchanged re-enters its state and is halted on the **second** firing with `reaction.cycle`.

```mermaid
flowchart LR
    A["Intent type has value == "] --> B{"next intent == a prior intent?"}
    B -->|yes| C["reaction.cycle on 2nd firing"]
    B -->|no, but bounded| D["recursion — allowed"]
    E["Intent type has NO value == "] --> F["always-different"]
    F --> G["bounded by depth guard only"]
```

Sources: [zfa_reaction_bus.dart](lib/src/pipeline/zfa_reaction_bus.dart#L78-L91) · [zfa_middleware_test.dart](test/unit/zfa_middleware_test.dart#L419-L448) · [zfa_middleware_test.dart](test/unit/zfa_middleware_test.dart#L534-L553)

## Context Propagation and Cancellation at Every Hop

Every hop runs under a derived `ZfaContext`, and the bus enforces cancellation, deadline and budget at each hop through `throwIfDone` — a hop that would run through a done context is never dispatched, and the matching typed failure (`CancelledFailure`, `TimeoutFailure`, budget exhaustion) is returned instead. This means a long cascade is cooperatively cancellable at hop granularity: cancel the root token mid-chain and the next hop unwinds as a typed failure, not a thrown exception.

The child context is derived with `parent.child(metadata: {'reactionId': ...})`. This preserves the `traceId`, mints a **fresh span** per hop, hangs a **child cancellation token** off the parent (so root cancellation reaches every hop), and merges the `reactionId` into metadata for correlation. There is one memory caveat the source calls out explicitly: `ZfaContext.child` registers the hop's token on the parent, and that registration lives as long as the parent — so over a long-lived root context, each hop retains one child token. Keep the root **per operation, not per process**, on a hot path.

| Dimension | Per-hop behavior | Enforcement point |
| --- | --- | --- |
| Trace identity | `traceId` preserved, fresh `spanId` | `_childContext` → `ZfaContext.child` |
| Cancellation | Child token off parent; cancel reaches all hops | `throwIfDone` → `cancellation.throwIfCancelled` |
| Deadline | Inherited, never extended | `throwIfDone` → `isExpired` → `TimeoutFailure` |
| Budget | Same budget shared across hops | `throwIfDone` → `budget.throwIfExhausted` |
| Correlation | `metadata['reactionId']` = hop name | `_childContext` |

Sources: [zfa_reaction_bus.dart](lib/src/pipeline/zfa_reaction_bus.dart#L92-L94) · [zfa_reaction_bus.dart](lib/src/pipeline/zfa_reaction_bus.dart#L189-L205) · [zfa_reaction_bus.dart](lib/src/pipeline/zfa_reaction_bus.dart#L236-L243) · [zfa_context.dart](lib/src/context/zfa_context.dart#L51-L87) · [zfa_middleware_test.dart](test/unit/zfa_middleware_test.dart#L556-L603)

## Wiring Guidance

The bus rewards a few disciplines. Keep the root context scoped to a single operation so the per-hop child-token retention stays bounded. Give every reaction a stable, meaningful `reactionId` (or rely on the deterministic `reaction-<index>` default) so halt messages are diagnosable. When you need retries or polling, encode the attempt in the intent so the chain is a bounded recursion the depth guard can size — set `maxCascadeDepth` to the true worst-case hop count plus a margin, since the guard counts *fired* hops and always grants the handler its first run. Finally, remember the bus is only the choreography engine: the terminal arrow that actually executes each intent is a `ZfaHandler` you supply, and the typed onion that can wrap those handlers is a separate concern.

Sources: [zfa_reaction_bus.dart](lib/src/pipeline/zfa_reaction_bus.dart#L96-L139) · [zfa_middleware.dart](lib/src/pipeline/zfa_middleware.dart#L7-L20)

## Where to Go Next

The reaction bus is the *event-driven* sibling of the *request-driven* pipeline. To see how individual intents are wrapped with cross-cutting behavior before they ever reach a handler, read [The Typed Middleware Onion and Deterministic Composition](21-the-typed-middleware-onion-and-deterministic-composition) and the concrete layers in [Built-In Layers: Policy, Retry, Telemetry and Dedupe](22-built-in-layers-policy-retry-telemetry-and-dedupe). For the context that flows through every hop — cancellation, deadlines and budgets — see [Hierarchical ZfaContext and Cooperative Cancellation Checkpoints](9-hierarchical-zfacontext-and-cooperative-cancellation-checkpoints) and [Cancellation Token Trees and Monotonic Cost Budgets](10-cancellation-token-trees-and-monotonic-cost-budgets). The typed failure the guards emit is detailed in [The Sealed Result Union and the AppFailure Variant Hierarchy](8-the-sealed-result-union-and-the-appfailure-variant-hierarchy). To understand how a single handler is bound and exposed to the outside world, continue to [The Pure-Dart Controller as the Single Binding Point](20-the-pure-dart-controller-as-the-single-binding-point).