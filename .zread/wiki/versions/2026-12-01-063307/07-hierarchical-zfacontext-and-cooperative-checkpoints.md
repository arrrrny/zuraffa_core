Every asynchronous boundary in the Zuraffa kernel must answer the same three questions before it does any work: *has this operation been cancelled, has its deadline passed, and has it spent its resource budget?* The **ZfaContext** is the single immutable value that carries the answers across those boundaries, and the **cooperative checkpoint** (`throwIfDone`) is the one method every boundary calls to act on them. This page explains how a context is structured, how child contexts are derived from parents, and how the checkpoint turns cancellation, deadline, and budget state into typed failures — never raw exceptions. It is the conceptual foundation for the token trees and budget mechanics detailed in [CancellationToken Trees and Monotonic CostBudget Tracking](08-cancellationtoken-trees-and-monotonic-costbudget-tracking.md).

Sources: [zfa_context.dart](../../../../lib/src/context/zfa_context.dart#L7-L18), [zfa_usecase.dart](../../../../lib/src/usecase/zfa_usecase.dart#L15-L19)

## The Four Dimensions of an Ambient Context

A `ZfaContext` is best understood as a **bundle of four cross-cutting concerns** that every async operation observes, plus free-form correlation metadata. The four concerns are distributed-tracing identity (`traceId` and `spanId`), a `deadline`, a cooperative `CancellationToken` tree, and a `CostBudget`. The class is annotated `@immutable`, which sets the contract for the whole runtime: a context value never changes once constructed, so any variation in behaviour is expressed by *deriving a new context*, not by mutating an existing one. This immutability is what lets the same context be shared freely across concurrent branches without coordination overhead, while the single mutable element it references — the cancellation token — is deliberately carved out as an identity-compared coordination primitive.

Sources: [zfa_context.dart](../../../../lib/src/context/zfa_context.dart#L7-L49)

The following diagram shows the composition of a context and the three "done" signals it aggregates. Each arrow from the `isDone` node represents one dimension that can independently terminate an operation; the checkpoint evaluates all three.

```mermaid
graph TD
    Ctx["ZfaContext (immutable)"]
    Ctx --> Trace["traceId / spanId<br/>distributed-tracing identity"]
    Ctx --> Deadline["deadline (DateTime?)"]
    Ctx --> Cancel["cancellation<br/>CancellationToken tree"]
    Ctx --> Budget["budget<br/>CostBudget"]
    Ctx --> Meta["metadata<br/>correlation key/values"]

    Cancel -->|isCancelled| Done["isDone"]
    Deadline -->|isExpired| Done
    Budget -->|isExhausted| Done
    Done -->|throwIfDone| Checkpoint["typed AppFailure<br/>at async boundary"]
```

Sources: [zfa_context.dart](../../../../lib/src/context/zfa_context.dart#L44-L74)

## Root and Child: Hierarchical Derivation

Contexts form a tree. A **root** is created with `ZfaContext.root`, which mints fresh trace and span identifiers, an empty metadata map, a fresh root cancellation token, and — unless overridden — an unlimited budget and no deadline. A **child** is derived with `child()`, and the derivation rules are the heart of the hierarchy: the child keeps the parent's `traceId` but receives a **fresh `spanId`**, inherits the **same deadline (never extended)**, receives a **child of the parent's cancellation token**, shares the **same budget**, and merges its own metadata *over* the parent's. The "never extended" rule is significant: a child cannot buy itself more time than its parent allowed, so a deadline is an upper bound that flows strictly downward.

Sources: [zfa_context.dart](../../../../lib/src/context/zfa_context.dart#L31-L63)

| Dimension | Root (`ZfaContext.root`) | Child (`parent.child()`) |
|---|---|---|
| `traceId` | Freshly generated | Inherited from parent |
| `spanId` | Freshly generated | Freshly generated (new span) |
| `deadline` | `null` or supplied | Same as parent, never extended |
| `cancellation` | New root token | `parent.cancellation.newChild()` |
| `budget` | Unlimited or supplied | Same instance as parent |
| `metadata` | Empty (or supplied) | Parent's merged with child's overrides |

Sources: [zfa_context.dart](../../../../lib/src/context/zfa_context.dart#L31-L63), [zfa_context_test.dart](../../../../test/unit/zfa_context_test.dart#L16-L36)

The identifier scheme is deterministic and collision-resistant within a process. `_newId` combines the seed's microsecond timestamp, a salt, and a monotonically increasing counter into a 16-character hex string; because the counter advances on every call, rapid root or child construction still yields unique identifiers, a property the tests assert across hundreds of iterations.

Sources: [zfa_context.dart](../../../../lib/src/context/zfa_context.dart#L89-L95), [zfa_context_test.dart](../../../../test/unit/zfa_context_test.dart#L211-L246)

## The Cooperative Checkpoint: `throwIfDone`

Cancellation in this kernel is **cooperative**, not preemptive. Nothing aborts a running operation behind its back; instead, the operation (or the boundary driving it) calls `throwIfDone()` at an async boundary, and the context decides whether to let execution continue or to unwind. The method enforces the three dimensions **in a fixed order — cancellation first, then deadline, then budget** — and each dimension throws its own typed `AppFailure`: a cancelled token throws `AppFailure.cancelled`, an expired deadline throws `AppFailure.timeout`, and an exhausted budget throws `AppFailure.policyDenied`. When the context is live, the call simply returns. This ordering and the typed-failure guarantee are what uphold the kernel-wide "typed failures only" rule (AGENTS.md rule 4): a raw exception never crosses a wire boundary.

Sources: [zfa_context.dart](../../../../lib/src/context/zfa_context.dart#L76-L87), [app_failure.dart](../../../../lib/src/failure/app_failure.dart#L55-L98)

```mermaid
flowchart TD
    Start["throwIfDone() called"] --> C{"cancellation.isCancelled?"}
    C -->|yes| ThrowC["throw AppFailure.cancelled"]
    C -->|no| D{"isExpired()?"}
    D -->|yes| ThrowT["throw AppFailure.timeout"]
    D -->|no| B{"budget.isExhausted?"}
    B -->|yes| ThrowB["throw AppFailure.policyDenied"]
    B -->|no| Live["return normally — context is live"]
```

Sources: [zfa_context.dart](../../../../lib/src/context/zfa_context.dart#L81-L87), [cost_budget.dart](../../../../lib/src/context/cost_budget.dart#L94-L103)

The companion predicate `isDone` composes the same three signals into a single boolean (`cancellation.isCancelled || isExpired() || budget.isExhausted`), so callers that only need a yes/no answer — without throwing — can query it directly. `isExpired` accepts an optional `now` argument, which makes deadline logic deterministically testable without waiting on the wall clock.

Sources: [zfa_context.dart](../../../../lib/src/context/zfa_context.dart#L65-L74), [zfa_context_test.dart](../../../../test/unit/zfa_context_test.dart#L77-L82)

## Where the Checkpoint Runs

The checkpoint's power comes from being placed at **every async boundary by the framework itself**, so application code cannot forget it. The use-case templates run `ctx.throwIfDone()` *before* any work; the streaming template goes further and re-checks *before every emission*, so a context cancelled mid-stream unwinds with a typed failure rather than continuing to emit. The retry middleware runs the checkpoint before *every attempt*, ensuring a done context never fires another try. The reaction bus runs it per *hop* and derives a fresh child context for each hop, so cancellation and budget propagate through a reaction chain. The pipeline's `run` method wraps the whole onion in a `try/catch` that converts a thrown `AppFailure` into an `Err`, which is precisely what keeps the public "typed failures only" contract true for any middleware that follows the checkpoint discipline.

Sources: [zfa_usecase.dart](../../../../lib/src/usecase/zfa_usecase.dart#L28-L80), [zfa_middlewares.dart](../../../../lib/src/pipeline/zfa_middlewares.dart#L67-L109), [zfa_reaction_bus.dart](../../../../lib/src/pipeline/zfa_reaction_bus.dart#L189-L205), [zfa_middleware.dart](../../../../lib/src/pipeline/zfa_middleware.dart#L82-L100)

| Boundary | Checkpoint placement | Effect when done |
|---|---|---|
| `ZfaUseCase` / `ZfaSyncUseCase` / `ZfaBackgroundUseCase` | Once, before `execute` | Body never runs |
| `ZfaStreamUseCase` | Before `call` **and** before each emission | Stream unwinds mid-flight |
| `RetryMiddleware` | Before every attempt | No further attempt fires |
| `ZfaReactionBus` | Per hop, on a per-hop child context | Chain ends with typed failure |
| `ZfaPipeline.run` | `try/catch` around the onion | Thrown failure becomes `Err` |

Sources: [zfa_usecase.dart](../../../../lib/src/usecase/zfa_usecase.dart#L28-L102), [zfa_middlewares.dart](../../../../lib/src/pipeline/zfa_middlewares.dart#L90-L109), [zfa_reaction_bus.dart](../../../../lib/src/pipeline/zfa_reaction_bus.dart#L194-L205), [zfa_middleware.dart](../../../../lib/src/pipeline/zfa_middleware.dart#L87-L100)

## Cooperative Primitives Behind the Context

Two mutable/immutable primitives supply the cancellation and budget dimensions, and each has a deliberately chosen equality semantic. The **CancellationToken** is a *mutable coordination primitive* (like a `Completer`): it is intentionally not immutable and uses **identity-based equality**, because value equality over `(isCancelled, reason)` would be unsound — two tokens equal at one instant diverge the moment either is cancelled. Cancellation propagates strictly **down** the tree; a child of an already-cancelled parent is *born cancelled*. The **CostBudget**, by contrast, is `@immutable` with **value-based equality**: `add(...)` returns a *new* budget with monotonic totals, a non-positive ceiling means "unbounded", and the budget is exhausted the moment any bounded dimension's spend reaches or passes its ceiling.

Sources: [cancellation_token.dart](../../../../lib/src/context/cancellation_token.dart#L5-L56), [cost_budget.dart](../../../../lib/src/context/cost_budget.dart#L5-L88)

Because the context is immutable but the token is not, `ZfaContext` equality is **value-based for every dimension except `cancellation`, which compares by identity**. This asymmetry is intentional and documented: callers needing value semantics for the cancellation dimension must compare `cancellation.isCancelled` and `cancellation.reason` explicitly. The `hashCode` mirrors this by hashing the token's identity while hashing metadata order-independently.

Sources: [zfa_context.dart](../../../../lib/src/context/zfa_context.dart#L97-L123), [zfa_context_test.dart](../../../../test/unit/zfa_context_test.dart#L110-L122)

```mermaid
graph LR
    subgraph "Value equality"
        Trace["traceId"]
        Span["spanId"]
        Deadline["deadline"]
        Budget["budget"]
        Meta["metadata (unordered)"]
    end
    subgraph "Identity equality"
        Token["cancellation"]
    end
    Ctx["ZfaContext.== / hashCode"] --> Trace
    Ctx --> Span
    Ctx --> Deadline
    Ctx --> Budget
    Ctx --> Meta
    Ctx --> Token
```

Sources: [zfa_context.dart](../../../../lib/src/context/zfa_context.dart#L104-L123)

## A Worked Lifecycle

The tests trace the full lifecycle and confirm the invariants hold end to end. A freshly built root is live: `isDone` is `false` and `throwIfDone` returns normally. Deriving a child shares the trace id but yields a distinct span id, and the child inherits the parent's deadline and budget. Cancelling the root token makes the child `isDone` and causes `throwIfDone` to throw a typed failure carrying the cancellation reason. An expired deadline produces a timeout failure, and a budget whose spend meets its ceiling produces a policy-denied failure — each a distinct typed `AppFailure` rather than a raw exception.

Sources: [zfa_context_test.dart](../../../../test/unit/zfa_context_test.dart#L6-L108)

One operational caveat follows directly from the hierarchy: because `child()` registers the child's token on the parent and that registration lives as long as the parent, deriving a child per hop over a long-lived root accumulates one retained child token per hop. The reaction bus documents the mitigation explicitly — keep the root scoped to a single operation, not the whole process, on a hot path.

Sources: [zfa_reaction_bus.dart](../../../../lib/src/pipeline/zfa_reaction_bus.dart#L236-L243)

## Next Steps

The context is the *what*; the two primitives it carries are the *how*. To see how cancellation trees propagate and how the monotonic budget is spent and enforced in isolation, continue to [CancellationToken Trees and Monotonic CostBudget Tracking](08-cancellationtoken-trees-and-monotonic-costbudget-tracking.md). To see the templates that place the checkpoint before work and per emission, read [Use Case Templates: Sync, Async, Stream, and Background](09-use-case-templates-sync-async-stream-and-background.md). For the onion whose boundary converts a thrown failure into an `Err`, see [Typed Middleware Onion: ZfaPipeline and ZfaMiddleware](17-typed-middleware-onion-zfapipeline-and-zfamiddleware.md). And for the typed failure hierarchy that the checkpoint throws, consult [Sealed Result and AppFailure Type Hierarchy](06-sealed-result-and-appfailure-type-hierarchy.md).