Two complementary primitives govern *whether an operation should keep running*: **CancellationToken** answers "has someone asked us to stop?" and **CostBudget** answers "have we spent too much?". Both are **cooperative** — neither aborts work behind the callee's back; each exposes an explicit checkpoint (`throwIfCancelled` / `throwIfExhausted`) that a caller places at an async boundary, and each raises a **typed `AppFailure`** rather than a raw exception. Their design philosophies deliberately diverge: the token is a *mutable, identity-based coordination primitive* shaped like a `Completer`, while the budget is an *immutable, value-based monotonic ledger* that grows by copy-on-write. This page dissects both, then shows how they compose inside `ZfaContext`.

Sources: [cancellation_token.dart](../../../../lib/src/context/cancellation_token.dart#L5-L22), [cost_budget.dart](../../../../lib/src/context/cost_budget.dart#L5-L17)

## The Cooperative Cancellation Model

Cancellation in the kernel is **hierarchical and directional**: it propagates strictly **down** a tree from parent to descendants and never travels up. A token is either a fresh independent root or a child created via `CancellationToken.childOf(parent)` / `parent.newChild()`. The critical subtlety is that a child **born under an already-cancelled parent starts cancelled**, inheriting the parent's reason — so a subtree attached late to a cancelled parent is cancelled from birth rather than waiting for the next propagation wave.

```mermaid
flowchart TD
    R["root token"] -->|newChild| C["child token"]
    C -->|newChild| G["grandchild token"]
    R -. "cancel(reason) propagates DOWN" .-> C
    C -. "propagates DOWN" .-> G
    G -->|"child.cancel() ✗ never reaches root"| X["stays local"]
    classDef root fill:#e0e7ff,stroke:#4f46e5;
    classDef node fill:#f1f5f9,stroke:#64748b;
    class R root;
    class C,G,X node;
```

Cancellation is **idempotent and first-reason-wins**: the first `cancel(reason)` records the reason, completes every registered `onCancel` future exactly once, and recursively cancels children; subsequent calls are no-ops. A child cancelled *directly* keeps its own reason and is unaffected by a later ancestor reason change. This is verified directly by the test suite, including downward propagation to grandchildren, birth-under-cancelled-parent, and the non-propagation-upward guarantee.

Sources: [cancellation_token.dart](../../../../lib/src/context/cancellation_token.dart#L30-L89), [cancellation_token_test.dart](../../../../test/unit/cancellation_token_test.dart#L41-L65)

### Why Identity Equality, Not Value Equality

`CancellationToken` intentionally overrides neither `==` nor `hashCode`, so equality is **identity-based**. The rationale is a soundness argument: value-based equality over `(isCancelled, reason)` would be unsound because two tokens that compare equal at one instant diverge the instant either is cancelled. Treating the token as a mutable coordination primitive — like a `Completer` — sidesteps that hazard. The `onCancel` getter returns a **single-subscription future** that completes immediately if the token is already cancelled, otherwise fires exactly once when cancellation arrives.

Sources: [cancellation_token.dart](../../../../lib/src/context/cancellation_token.dart#L13-L21), [cancellation_token.dart](../../../../lib/src/context/cancellation_token.dart#L58-L67)

## The Monotonic CostBudget Ledger

Where the token is mutable, `CostBudget` is **`@immutable` and value-based**. It tracks three spend dimensions — model `tokens`, monetary `usd`, and `requests` — against fixed ceilings. Consumption is **monotonic**: `add(...)` never mutates the receiver but returns a *new* budget with the incremented totals, leaving the original untouched. This copy-on-write discipline is what makes the budget safe to share across a context tree and to compare by value.

| Property | CancellationToken | CostBudget |
|---|---|---|
| Mutability | Mutable coordination primitive | Immutable (`@immutable`) |
| Equality | Identity-based | Value-based (ceilings + spend) |
| State change | `cancel(reason)` mutates in place | `add(...)` returns a new instance |
| Direction | Propagates down a tree | Per-instance ledger, no tree |
| Checkpoint | `throwIfCancelled()` | `throwIfExhausted()` |
| Failure raised | `AppFailure.cancelled` | `AppFailure.policyDenied` (non-retryable) |
| "Unlimited" | N/A (always cancellable) | Non-positive ceiling ⇒ unbounded |

Sources: [cost_budget.dart](../../../../lib/src/context/cost_budget.dart#L16-L56), [cost_budget.dart](../../../../lib/src/context/cost_budget.dart#L105-L124)

### Ceiling Semantics and Exhaustion

A dimension is enforced only when its ceiling is **strictly positive**; a non-positive ceiling (as produced by `CostBudget.unlimited()`) leaves that dimension unbounded. Exhaustion is evaluated by `_exceeds(spent, max) => max > 0 && spent >= max`, so a budget is `isExhausted` the moment *any* bounded dimension **reaches or passes** its ceiling. The tests confirm each dimension independently trips exhaustion at exactly the ceiling value, and that `add` returns a fresh instance while the original stays at zero spend.

Sources: [cost_budget.dart](../../../../lib/src/context/cost_budget.dart#L28-L35), [cost_budget.dart](../../../../lib/src/context/cost_budget.dart#L82-L88), [cost_budget_test.dart](../../../../test/unit/cost_budget_test.dart#L15-L43)

When `throwIfExhausted()` fires it raises `AppFailure.policyDenied` — deliberately **non-retryable**, so a caller branching on the typed failure never misclassifies budget exhaustion as a transient error. The message enumerates all three `spent/max` pairs, giving operators a precise picture of which dimension was consumed.

Sources: [cost_budget.dart](../../../../lib/src/context/cost_budget.dart#L90-L103), [cost_budget_test.dart](../../../../test/unit/cost_budget_test.dart#L45-L58)

## Composition inside ZfaContext

Neither primitive operates in isolation — both are cross-cutting concerns bundled into `ZfaContext` alongside tracing identity and a deadline. A **child context** derives a fresh span id under the same trace id, inherits the *never-extended* deadline and the *same* budget, and attaches a **child cancellation token** via `cancellation.newChild()`. Because the budget is shared by reference (immutable and safe to share) while the token is a fresh child, cancellation flows down the context tree even as spend accumulates against one common ledger.

The unifying checkpoint is `ZfaContext.throwIfDone()`, which enforces all three dimensions **in a fixed order** — cancellation, then deadline, then budget — throwing the matching typed `AppFailure` and returning normally only when the context is fully live. This ordering guarantees the most actionable failure surfaces first (an explicit cancel before an incidental timeout before a cost stop).

```mermaid
flowchart LR
    subgraph ZfaContext
      T["cancellation: CancellationToken tree"]
      D["deadline: DateTime?"]
      B["budget: CostBudget ledger"]
    end
    T -->|"1st"| K["throwIfDone()"]
    D -->|"2nd"| K
    B -->|"3rd"| K
    K -->|"cancelled"| F1["AppFailure.cancelled"]
    K -->|"expired"| F2["AppFailure.timeout"]
    K -->|"exhausted"| F3["AppFailure.policyDenied"]
```

Sources: [zfa_context.dart](../../../../lib/src/context/zfa_context.dart#L7-L18), [zfa_context.dart](../../../../lib/src/context/zfa_context.dart#L51-L87)

### A Note on Token Retention

Because `ZfaContext.child` registers each hop's token on its parent, that registration lives as long as the parent. The reaction bus documents the operational consequence explicitly: over a **long-lived root context**, every hop retains one child token, so on a hot path the root should be kept **per operation, not per process**. This is the one place where the otherwise-clean immutability of the context meets the mutable reality of the token tree.

Sources: [zfa_reaction_bus.dart](../../../../lib/src/pipeline/zfa_reaction_bus.dart#L236-L243)

## Where to Go Next

Both primitives are the enforcement layer beneath the ambient context. To see the full four-concern bundle — tracing identity, deadline, cancellation, and budget — and its hierarchical derivation rules, read [Hierarchical ZfaContext and Cooperative Checkpoints](07-hierarchical-zfacontext-and-cooperative-checkpoints.md). For the typed failure taxonomy that these checkpoints raise (`AppFailure.cancelled`, `AppFailure.policyDenied`, `AppFailure.timeout`), continue to [Sealed Result and AppFailure Type Hierarchy](06-sealed-result-and-appfailure-type-hierarchy.md).