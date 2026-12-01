Choreography inverts the usual control flow: instead of one use case calling the next by hand, a set of **typed reactions** is registered on a bus and the bus itself decides which intent to dispatch next based purely on the runtime `(input, output)` type pair of the hop that just completed. `ZfaReactionBus` is that engine — a bounded, failure-aware state machine that walks a reaction graph, deriving a fresh tracing context at every hop and refusing to spin forever through two independent, value-aware cycle guards. This page documents the bus's execution model, its two guard disciplines, the value-equality subtleties that decide what counts as a "cycle," and how the whole mechanism preserves the kernel's *typed-failures-only* contract at every asynchronous boundary.

Sources: [zfa_reaction_bus.dart](../../../../lib/src/pipeline/zfa_reaction_bus.dart#L50-L95)

## The Choreography Model: Reactions, Hops, and the Runner
The bus is deliberately decoupled from concrete use cases. It never imports a use case; instead the caller supplies a **`ZfaReactionRunner`** — a function that dispatches any intent to whatever use case handles it — and one invocation of that runner is defined as **one reaction hop**. A `ZfaReaction<I, O>` is a typed edge in the choreography graph: it declares that when a hop consumes an `I` and produces an `O`, the pair maps to the next intent via `toIntent`. Reactions are stored type-erased as `ZfaReaction<Object, Object>` and matched at runtime through `matches`, which uses `is` checks so a reaction only ever fires for the exact `(I, O)` pair it was registered for. The following diagram shows how a single `run` call threads intent, output, and derived context through the graph until a terminal hop is reached.

```mermaid
flowchart TD
    A["run(intent, context, handler)"] --> B["_dispatch: context.throwIfDone() then handler"]
    B -->|Err failure| Z["return Err (terminal)"]
    B -->|Ok output| C["_firstMatch(intent, output)"]
    C -->|no reaction| D["return Ok(output) (terminal)"]
    C -->|reaction found| E{"fired.length >= maxCascadeDepth?"}
    E -->|yes| F["_halt: reaction.cycleDepth"]
    E -->|no| G{"_isCycle(fired, hop)?"}
    G -->|yes| H["_halt: reaction.cycle"]
    G -->|no| I["record hop; resolve next intent"]
    I --> J["_childContext: fresh span, reactionId metadata"]
    J --> B
```

The terminal conditions are exhaustive: a handler failure returns its `Err` unchanged and is **never** fed to a reaction; a hop whose output matches no reaction returns `Ok(output)`; and either guard produces a typed `AppFailure.policyDenied`. The loop is bounded structurally by the depth guard rather than by the graph, so a mis-wired or adversarial reaction set cannot spin it indefinitely — every iteration either returns or records exactly one fired hop.

Sources: [zfa_reaction_bus.dart](../../../../lib/src/pipeline/zfa_reaction_bus.dart#L9-L48), [zfa_reaction_bus.dart](../../../../lib/src/pipeline/zfa_reaction_bus.dart#L141-L187)

## Registering the Graph: onSuccess and Deterministic Ids
Reactions are added with `onSuccess<I, O>`, which returns the created reaction and appends it to an internal list exposed read-only through `reactions` (an `UnmodifiableListView`). The registration order **is** the graph, and `_firstMatch` scans it in order, so the first registered reaction whose type pair matches wins — ordering is semantically meaningful when two reactions could match the same pair. Each reaction carries a `reactionId` that names the hop; when omitted it defaults to `reaction-<registration index>`, making the ids of a fixed registration sequence fully deterministic and suitable for golden tests and trace correlation.

| Aspect | Behavior |
| --- | --- |
| Registration API | `onSuccess<I, O>(toIntent, {reactionId})` |
| Default id | `reaction-<registration index>` |
| Graph exposure | `reactions` — unmodifiable, registration order |
| Matching rule | First reaction where `intent is I && output is O` |
| On handler `Err` | Reaction is skipped; `Err` returned |

Sources: [zfa_reaction_bus.dart](../../../../lib/src/pipeline/zfa_reaction_bus.dart#L114-L139), [zfa_reaction_bus.dart](../../../../lib/src/pipeline/zfa_reaction_bus.dart#L207-L213)

## The Two Cycle Guards
Because choreography is a graph, a badly wired set of reactions can loop. The bus converts that class of wiring mistake into a **typed** `AppFailure.policyDenied` rather than an endless cascade, using two independent guards that are checked in a fixed order — depth first, then cycle identity.

```mermaid
flowchart LR
    subgraph Guard["Per-hop guard evaluation"]
      D["Depth guard\nfired.length >= maxCascadeDepth"] -->|exceed| DE["reaction.cycleDepth"]
      D -->|within| C["Cycle guard\nidentical reaction + value-equal intent"]
      C -->|repeat| CE["reaction.cycle"]
      C -->|novel| OK["dispatch next hop"]
    end
```

The **depth guard** caps the number of *fired hops* at `maxCascadeDepth` (default `8`, minimum `1` enforced in the constructor). It counts fired hops, not dispatches, which means the handler always gets its first run: `maxCascadeDepth: 1` lets exactly one reaction fire and refuses the hop that would be the second. The **cycle detection** guard fires when a reaction triggers again for an intent it has *already consumed* — the chain has returned to a state it occupied and would repeat forever. The two are complementary: depth bounds any chain (including legitimate unbounded-looking recursions), while cycle detection catches true loops immediately, and the depth guard is checked first so a chain that both loops and overflows reports `reaction.cycleDepth`.

| Guard | Trigger | Failure code | Counts |
| --- | --- | --- | --- |
| Depth | `fired.length >= maxCascadeDepth` | `reaction.cycleDepth` | Fired hops |
| Cycle | Same reaction (by identity) + value-equal intent | `reaction.cycle` | Prior fired hops |

Sources: [zfa_reaction_bus.dart](../../../../lib/src/pipeline/zfa_reaction_bus.dart#L58-L76), [zfa_reaction_bus.dart](../../../../lib/src/pipeline/zfa_reaction_bus.dart#L168-L228)

## Value Equality: What Counts as "The Same Intent"
The subtlest part of the design is that **both guards identify intents by value (`==`), not identity**, so the intent type's own equality decides what "the same intent" means. The reaction is compared by *identity* (one registration is one node), but the consumed intent is compared by `==`. This has two consequences that directly shape how you must design intent types. First, a retry-style reaction that maps an intent back to a *value-equal* one — poll-until-ready, backoff, re-fetch — is halted as a cycle on its second firing even though each attempt is legitimate; a reaction that needs retries must make each attempt's intent **distinct** (for example, carry the attempt count in the intent) so the chain becomes a *recursion*, not a cycle. Second, a reaction emitting a new-but-equal intent is caught, whereas one emitting a fresh instance of a type **without** a custom `==` compares as always-different and is therefore bounded by the depth guard alone. The terminating-recursion test confirms the intended escape hatch: a paging reaction that increments the page each hop fires repeatedly for the same reaction yet completes, because every intent is a new value.

Sources: [zfa_reaction_bus.dart](../../../../lib/src/pipeline/zfa_reaction_bus.dart#L78-L90), [zfa_reaction_bus.dart](../../../../lib/src/pipeline/zfa_reaction_bus.dart#L215-L228)

## Context Propagation and Cooperative Cancellation
Every hop after the first runs under a **derived child context**, not the caller's root. `_childContext` calls `ZfaContext.child`, which mints a fresh `spanId` under the same `traceId` and stamps `metadata['reactionId']` with the firing reaction's id — giving each hop a distinct span while preserving end-to-end trace correlation. Cancellation, deadline, and budget are enforced at every hop through `ZfaContext.throwIfDone`, which checks cancellation, then deadline, then budget in order and throws the matching typed failure. A hop that would run through a done context is therefore **never dispatched**; `_dispatch` catches the thrown `AppFailure` and maps it onto the result channel, so a cancelled chain unwinds as a typed `CancelledFailure` rather than a raw throw. One operational caveat is documented on `_childContext`: `ZfaContext.child` registers each hop's `CancellationToken` on its parent, and that registration lives as long as the parent — so over a long-lived root, each hop retains one child token. Keep the root per operation, not per process, on a hot path.

Sources: [zfa_reaction_bus.dart](../../../../lib/src/pipeline/zfa_reaction_bus.dart#L92-L94), [zfa_reaction_bus.dart](../../../../lib/src/pipeline/zfa_reaction_bus.dart#L189-L205), [zfa_reaction_bus.dart](../../../../lib/src/pipeline/zfa_reaction_bus.dart#L236-L243), [zfa_context.dart](../../../../lib/src/context/zfa_context.dart#L76-L87)

## Preserving the Typed-Failures-Only Contract
The bus upholds the kernel's rule that public APIs surface typed failures only, never raw exceptions (AGENTS.md rule 4). Because `ZfaContext.throwIfDone` *throws* the matching typed failure, `_dispatch` wraps each hop in a `try / on AppFailure` boundary that converts the throw into an `Err` on the result channel; the sibling `ZfaPipeline.run` documents the identical checkpoint and applies the same catch. The net effect is that a middleware or reaction runner which follows the `throwIfDone` discipline keeps the "typed failures only" contract intact without any caller-side try/catch. This shared shape — a decoupled runner typedef plus a `throwIfDone` checkpoint — is the same contract the write-ahead `ZfaSupervisor` adopts for journaled commands, making the reaction bus one instance of a broader kernel pattern rather than an isolated mechanism.

Sources: [zfa_reaction_bus.dart](../../../../lib/src/pipeline/zfa_reaction_bus.dart#L189-L205), [zfa_middleware.dart](../../../../lib/src/pipeline/zfa_middleware.dart#L77-L100), [zfa_supervisor.dart](../../../../lib/src/wal/zfa_supervisor.dart#L6-L16)

## Where to Go Next
Having mastered event-driven choreography, continue along the durability and transport arc: pair the bus with the write-ahead discipline in [Write-Ahead Logging with ZfaWalJournal and ZfaSupervisor](21-write-ahead-logging-with-zfawaljournal-and-zfasupervisor.md), then follow the offline-first path in [Offline-First Sync: ZfaSyncOutbox and Three-Way Patch Merging](22-offline-first-sync-zfasyncoutbox-and-three-way-patch-merging.md) and [Full-Duplex Patch Streaming with ZfaLink Transports](23-full-duplex-patch-streaming-with-zfalink-transports.md). To revisit the middleware onion that shares the bus's typed-failure checkpoint, see [Typed Middleware Onion: ZfaPipeline and ZfaMiddleware](17-typed-middleware-onion-zfapipeline-and-zfamiddleware.md); for the context and cancellation primitives each hop relies on, see [Hierarchical ZfaContext and Cooperative Checkpoints](07-hierarchical-zfacontext-and-cooperative-checkpoints.md) and [CancellationToken Trees and Monotonic CostBudget Tracking](08-cancellationtoken-trees-and-monotonic-costbudget-tracking.md).