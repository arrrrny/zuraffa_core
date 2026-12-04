Every long-running operation in the Zuraffa kernel needs two independent ways to be told "stop": an external signal that the caller has withdrawn interest (cancellation), and an internal ceiling that says the work has consumed too much (budget). Zuraffa models these as two small, orthogonal primitives — a **hierarchical `CancellationToken`** that propagates a stop signal *down* a tree, and a **monotonic, immutable `CostBudget`** that only ever counts *up* toward fixed ceilings. Both are **cooperative**: they never abort work behind your back; instead they expose an explicit checkpoint you place at each async boundary, and that checkpoint throws a **typed `AppFailure`** rather than a raw exception. This page dissects both primitives, shows how they compose inside `ZfaContext`, and traces where the runtime calls the checkpoints for you.

Sources: [cancellation_token.dart](lib/src/context/cancellation_token.dart#L1-L22), [cost_budget.dart](lib/src/context/cost_budget.dart#L1-L17)

## Two Primitives, One Mental Model
The design rests on a deliberate asymmetry. Cancellation is a **mutable coordination object** — like a `Completer`, it holds changing state observed through `isCancelled`, so it is intentionally *not* immutable and uses **identity equality**. A budget is the opposite: an **`@immutable` value** whose `add` returns a brand-new instance, so it uses **value equality** over ceilings and spend. This split is not accidental; each equality strategy is the only sound one for its mutation model.

The diagram below shows how the two primitives relate to each other and to the `ZfaContext` that carries them. Read it top-down: a context owns one token (the root of a cancellation tree) and one budget, and every derived child context gets a child token but the *same* budget value.

```mermaid
graph TD
    subgraph Tree["CancellationToken tree (mutable, identity equality)"]
        Root["root token"] --> Child["child token"]
        Child --> Grand["grandchild token"]
    end
    subgraph Value["CostBudget (immutable, value equality)"]
        B0["budget spent=0"] -->|add| B1["budget spent=10"]
        B1 -->|add| B2["budget spent=25"]
    end
    Ctx["ZfaContext"] --> Root
    Ctx --> B0
    ChildCtx["child ZfaContext"] --> Child
    ChildCtx -. same value .-> B0
    Root -. "cancel() propagates down" .-> Grand
    Ctx --> CP["throwIfDone(): cancellation → deadline → budget"]
    CP -->|throws| F["typed AppFailure"]
```

Sources: [zfa_context.dart](lib/src/context/zfa_context.dart#L7-L63), [cost_budget.dart](lib/src/context/cost_budget.dart#L41-L56)

## The Cancellation Token Tree
A `CancellationToken` is created either as a fresh independent root via the default constructor, or as a child of an existing token via `CancellationToken.childOf(parent)`. The child records its `parent` and — critically — is **born already cancelled** if the parent is cancelled at construction time, inheriting the parent's `reason`. This means a subtree attached to a cancelled parent starts cancelled, with no window in which it appears live.

Sources: [cancellation_token.dart](lib/src/context/cancellation_token.dart#L30-L48)

Cancellation flows in exactly one direction: **downward, never upward**. When you call `cancel(reason)` on a token, `_cancelSelf` marks the token, completes any pending `onCancel` completers, then recurses into every registered child with the same reason. A child cancelled *directly* is unaffected by a later change to its ancestor — the propagation is a one-time downward wave, not a shared mutable flag. `cancel` is **idempotent**: the first `reason` wins and subsequent calls are no-ops.

Sources: [cancellation_token.dart](lib/src/context/cancellation_token.dart#L69-L89), [cancellation_token.dart](lib/src/context/cancellation_token.dart#L104-L112)

The cooperative checkpoint is `throwIfCancelled()`. Placed at an async boundary, it throws `AppFailure.cancelled` (carrying the reason string) when the token is cancelled and returns normally otherwise. Nothing is aborted behind the callee's back — the callee observes cancellation only when execution reaches a checkpoint. A companion `onCancel` future completes exactly once, immediately if the token is already cancelled, for callers that prefer to `await` the signal rather than poll.

Sources: [cancellation_token.dart](lib/src/context/cancellation_token.dart#L58-L67), [cancellation_token.dart](lib/src/context/cancellation_token.dart#L91-L102)

| Operation | Direction / Effect | Key guarantee |
|---|---|---|
| `cancel(reason)` | Marks self + all descendants | Idempotent; first reason wins |
| `childOf(parent)` / `newChild()` | Registers a downward edge | Child born cancelled if parent already is |
| `throwIfCancelled()` | Cooperative checkpoint | Throws typed `AppFailure.cancelled`, never raw |
| `onCancel` | Awaitable signal | Completes once; immediate if already cancelled |
| `==` / `hashCode` | Identity (no override) | Sound for a mutable coordination primitive |

Sources: [cancellation_token.dart](lib/src/context/cancellation_token.dart#L18-L21), [cancellation_token.dart](lib/src/context/cancellation_token.dart#L51-L112)

## The Monotonic Cost Budget
A `CostBudget` tracks three dimensions simultaneously — model `tokens`, monetary `usd`, and `requests` — each measured against a fixed ceiling. Consumption is **monotonic**: `add(...)` returns a *new* budget whose spend is the old spend plus the increment, and the original is left untouched. There is no subtract, no reset — spend only ever climbs. A **non-positive ceiling** (`0` or negative) marks that dimension **unbounded**, which is exactly what `CostBudget.unlimited()` uses to make a budget that can never be exhausted.

Sources: [cost_budget.dart](lib/src/context/cost_budget.dart#L18-L56)

Exhaustion is defined by `_exceeds(spent, max) => max > 0 && spent >= max`: a bounded dimension is spent the moment it **reaches or passes** its ceiling. `isExhausted` is the logical OR across the three dimensions. The checkpoint `throwIfExhausted()` throws a **non-retryable** `AppFailure.policyDenied` whose message reports every dimension as `spent/max`, so a caller can branch on the typed failure and never misclassify exhaustion as a transient error. Because the class is `@immutable` with full value equality over ceilings and spend, two independently-built budgets with identical numbers compare equal and hash equal.

Sources: [cost_budget.dart](lib/src/context/cost_budget.dart#L69-L103), [cost_budget.dart](lib/src/context/cost_budget.dart#L105-L124)

```mermaid
flowchart LR
    A["budget(maxTokens=5)"] -->|add tokens:5| B["spent 5/5"]
    B --> C{"isExhausted?"}
    C -->|"5 >= 5"| D["true → throwIfExhausted()"]
    D --> E["AppFailure.policyDenied (isRetryable=false)"]
    A -->|add tokens:6| F["spent 6/5"]
    F -->|"6 >= 5"| D
```

Sources: [cost_budget.dart](lib/src/context/cost_budget.dart#L82-L103), [cost_budget_test.dart](test/unit/cost_budget_test.dart#L30-L58)

## How They Compose Inside ZfaContext
Neither primitive is used in isolation. `ZfaContext` bundles the cancellation token, the budget, a deadline, and tracing identity into one immutable value that flows through the runtime. Its `child()` method derives a new context with a fresh span id and a **child cancellation token**, but reuses the **same budget value** — so cancellation scopes down a subtree while the spend ceiling is shared across the whole operation. `isDone` reports the disjunction of the three stop conditions: cancelled, expired, or exhausted.

Sources: [zfa_context.dart](lib/src/context/zfa_context.dart#L44-L74)

The unifying checkpoint is `throwIfDone()`, which enforces all three dimensions **in a fixed order — cancellation, then deadline, then budget** — throwing the matching typed `AppFailure` and returning normally only when the context is fully live. This ordering is the single contract every async boundary in the kernel relies on, so a cancelled context fails as `cancelled`, a past-deadline one as `timeout`, and a spent one as `policyDenied`, deterministically.

Sources: [zfa_context.dart](lib/src/context/zfa_context.dart#L76-L87)

| Dimension | Primitive | Checkpoint | Failure thrown | Retryable |
|---|---|---|---|---|
| Cancellation | `CancellationToken` | `throwIfCancelled()` | `AppFailure.cancelled` | No |
| Deadline | `DateTime?` on context | `isExpired()` in `throwIfDone` | `AppFailure.timeout` | Yes |
| Budget | `CostBudget` | `throwIfExhausted()` | `AppFailure.policyDenied` | No |

Sources: [zfa_context.dart](lib/src/context/zfa_context.dart#L81-L87), [app_failure.dart](lib/src/failure/app_failure.dart#L211-L224), [app_failure.dart](lib/src/failure/app_failure.dart#L291-L307)

## Where the Runtime Calls the Checkpoint for You
You rarely call `throwIfDone()` yourself, because the use case templates own it. Every `ZfaUseCase`, `ZfaSyncUseCase`, and `ZfaBackgroundUseCase` runs `ctx.throwIfDone()` **before** `execute`, so a done context unwinds with a typed failure and the operation body never runs. The streaming sibling `ZfaStreamUseCase` runs the checkpoint **again before every emission**, so a context cancelled mid-stream is observed and the stream unwinds rather than continuing to emit. Subclasses implement only `execute` and inherit cancellation for free.

Sources: [zfa_usecase.dart](lib/src/usecase/zfa_usecase.dart#L24-L55), [zfa_usecase.dart](lib/src/usecase/zfa_usecase.dart#L81-L101)

The pipeline layers apply the same discipline. `RetryMiddleware` calls `context.throwIfDone()` before **every attempt**, so a cancelled, past-deadline, or out-of-budget context stops retrying immediately instead of firing another attempt; its `maxAttempts` budget is validated to be at least `1` at construction. The reaction bus enforces `throwIfDone()` at **every hop**, so a chain never dispatches through a done context.

Sources: [zfa_middlewares.dart](lib/src/pipeline/zfa_middlewares.dart#L67-L108), [zfa_reaction_bus.dart](lib/src/pipeline/zfa_reaction_bus.dart#L191-L200)

## Practical Rules of Thumb
Treat a token as the root of a tree you build with `newChild()` (or `childOf` at construction) and cancel once at the top; every descendant unwinds with the same reason. Treat a budget as a value you thread forward with `add`, checking `throwIfExhausted()` (or the context's `throwIfDone()`) at each boundary. Because both fail with **typed, mostly non-retryable** `AppFailure`s, a `RetryMiddleware` will not waste attempts re-running cancelled or over-budget work — the gate at `isRetryable` returns those immediately.

Sources: [cancellation_token.dart](lib/src/context/cancellation_token.dart#L104-L112), [cost_budget.dart](lib/src/context/cost_budget.dart#L90-L103), [zfa_middlewares.dart](lib/src/pipeline/zfa_middlewares.dart#L60-L69)

## Where to Go Next
Now that you understand the two stop primitives and the `throwIfDone` contract, continue with **[Hierarchical ZfaContext and Cooperative Cancellation Checkpoints](9-hierarchical-zfacontext-and-cooperative-cancellation-checkpoints)** for the full context/deadline story, then **[Use Case Templates: Sync, Async, Stream and Background](11-use-case-templates-sync-async-stream-and-background)** to see how each template wires the checkpoint around your `execute`. For how the typed failures produced here flow through the system, read **[The Sealed Result Union and the AppFailure Variant Hierarchy](8-the-sealed-result-union-and-the-appfailure-variant-hierarchy)**, and for the retry layer that consumes `isRetryable`, see **[Built-In Layers: Policy, Retry, Telemetry and Dedupe](22-built-in-layers-policy-retry-telemetry-and-dedupe)**.