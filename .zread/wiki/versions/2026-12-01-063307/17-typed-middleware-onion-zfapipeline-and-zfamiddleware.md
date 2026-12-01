A `ZfaPipeline` is the kernel's answer to a deceptively simple question: how do you compose cross-cutting behavior — authorization, retries, telemetry, deduplication, caching — around a use case without the use case knowing any of it exists? The answer is a **typed onion**: an ordered list of `ZfaMiddleware<I, O>` layers folded around a single terminal `ZfaHandler<I, O>`, where every layer sees the intent, the ambient `ZfaContext`, and a `next` continuation it may call, skip, or wrap. This page covers the contract itself — the three typedefs and two classes in `zfa_middleware.dart`, the reverse-fold that composes them, the four traversal semantics a layer may exhibit, and the single typed-failure boundary that keeps the kernel's "typed failures only" rule true. The shipped layers (`PolicyMiddleware`, `RetryMiddleware`, `TelemetryMiddleware`, `DedupeMiddleware`) are documented separately in [Built-in Middlewares: Policy, Retry, Telemetry, and Dedupe](18-built-in-middlewares-policy-retry-telemetry-and-dedupe.md), as is the caching layer in [Read-Through Cache Policies and ZfaStoreCacheMiddleware](19-read-through-cache-policies-and-zfastorecachemiddleware.md).

Sources: [zfa_middleware.dart](../../../../lib/src/pipeline/zfa_middleware.dart#L1-L103), [zuraffa_core.dart](../../../../lib/zuraffa_core.dart#L18-L20)

## First Principles: Why an Onion, Not a Chain

The onion metaphor is precise rather than decorative. A middleware does not receive a "next function" and forget where it sits; it receives a continuation that runs **everything inside it**, so work placed before the `next` call happens on the way *in* and work placed after happens on the way *out*. That single property is what distinguishes this design from a flat chain of interceptors: a layer can observe the outcome of everything nested beneath it, rewrite that outcome, or refuse to let it happen at all. The contract is stated in one sentence in the source — *"work placed before `next` runs on the way in, work after it runs on the way out, and a layer that returns without calling `next` short-circuits the rest of the onion."*

The second first-principle decision is the deliberate **absence of mutable pipeline state**. A middleware is handed no registry, no mutable configuration bag, and no way to rewire the layers around it: the onion is composed once, from the list given to the `ZfaPipeline` constructor. The stated consequence is determinism — *"the order of interception is deterministic and a running pipeline cannot be rewired"* — which is what makes the same input list produce the same interception order on every call, and what lets two pipelines built from the same list behave identically.

Sources: [zfa_middleware.dart](../../../../lib/src/pipeline/zfa_middleware.dart#L28-L46), [zfa_middleware.dart](../../../../lib/src/pipeline/zfa_middleware.dart#L48-L64)

## The Type Surface: Three Typedefs, Two Types

Everything in this module is parameterized over the same pair `<I, O>` — the intent type flowing in and the output type flowing out — and the two typedefs `ZfaHandler` and `ZfaNext` are structurally identical. That identity is not an accident: the handler *is* the innermost continuation, and the pipeline simply wraps it in layers until the outermost `next` is indistinguishable from a handler call. The table below is the complete surface exported for this page's scope.

| Type | Kind | Role in the onion |
|------|------|-------------------|
| `ZfaHandler<I, O>` | typedef | The terminal, innermost step. Returns `Future<Result<O, AppFailure>>`. *"A handler never sees the onion around it."* |
| `ZfaNext<I, O>` | typedef | The continuation a middleware calls to run the layers inside it. Same signature as the handler. |
| `ZfaMiddleware<I, O>` | `abstract interface class`, `@immutable` | One layer. Single method `intercept(input, context, next)`. |
| `ZfaPipeline<I, O>` | `@immutable class` | The composer. Holds `middlewares` and exposes `run(input, context, {handler})`. |

There is one sharp edge worth internalizing before you write a layer, and the source documents it explicitly rather than hiding it: the parameter type is **contravariant**, so a handler declared over a supertype of `I` (say `Object?`) is a legal `ZfaHandler` for a pipeline over `I`. This is intentional — it lets one handler serve several intents — but the same legality means a mis-wired call site type-checks and then casts at runtime inside the handler. The guidance is blunt: *"Declare the handler against the pipeline's `I` unless a wider parameter is what you mean."*

Sources: [zfa_middleware.dart](../../../../lib/src/pipeline/zfa_middleware.dart#L7-L46), [zfa_middleware.dart](../../../../lib/src/pipeline/zfa_middleware.dart#L65-L91)

## Composition: The Reverse Fold

The composer is four lines of real logic, and reading them is the fastest way to understand the whole module. `run` starts with `next = handler`, then iterates `middlewares.reversed`, capturing the previous continuation as `inner` and building a new closure that calls `middleware.intercept(intent, ctx, inner)`. Because the list is traversed in reverse, the **first** middleware in declaration order ends up as the **outermost** closure — entered first, exited last.

The diagram below traces that fold for a three-layer pipeline. Read it top-down as construction time and bottom-up as call time: the arrows show which continuation each layer closes over.

```mermaid
flowchart TD
    H["handler: executeUseCase"] --> M3["layer 3 (PolicyGate) wraps handler"]
    M3 --> M2["layer 2 (Timeout) wraps layer 3"]
    M2 --> M1["layer 1 (Telemetry) wraps layer 2"]
    M1 --> RUN["run(input, context) calls the outermost next"]
    RUN --> L1["Telemetry entered first"]
    L1 --> L2["Timeout entered second"]
    L2 --> L3["PolicyGate entered third"]
    L3 --> CORE["handler executes at the core"]
    CORE --> X3["PolicyGate exits"]
    X3 --> X2["Timeout exits"]
    X2 --> X1["Telemetry exits last"]
```

Two guarantees follow from the constructor rather than from `run`. First, the list is copied into an unmodifiable view — `List.unmodifiable(middlewares)` — so *"later mutation of the caller's list cannot rewire the onion."* Second, the fold closure is rebuilt on every `run` call from that frozen list, so no state is shared between invocations of the same pipeline. The test suite pins both properties directly: one test mutates the caller's list after construction and asserts the pipeline still holds one middleware and still logs only `outer>` / `<outer`; another asserts an empty middleware list makes the pipeline *"the handler alone."*

Sources: [zfa_middleware.dart](../../../../lib/src/pipeline/zfa_middleware.dart#L66-L103), [zfa_middleware_test.dart](../../../../test/unit/zfa_middleware_test.dart#L130-L195)

## The Four Traversal Semantics

A layer has exactly four things it can do, and every behavior in the module reduces to one of them. The sequence diagram below shows the canonical three-layer pass, using the same tracer shape the tests use — `>` marks entry, `<` marks exit — so the log at the bottom is the asserted order from the suite.

```mermaid
sequenceDiagram
    participant C as Caller
    participant O as Layer 1 (outer)
    participant M as Layer 2 (middle)
    participant I as Layer 3 (inner)
    participant H as handler
    C->>O: run(intent, ctx)
    Note over O: log "outer>"
    O->>M: next(intent, ctx)
    Note over M: log "middle>"
    M->>I: next(intent, ctx)
    Note over I: log "inner>"
    I->>H: next(intent, ctx)
    Note over H: log "handler"
    H-->>I: Ok(result)
    Note over I: log "<inner"
    I-->>M: Ok(result)
    Note over M: log "<middle"
    M-->>O: Ok(result)
    Note over O: log "<outer"
    O-->>C: Ok(result)
```

| Semantic | How a layer produces it | Observable effect |
|----------|-------------------------|-------------------|
| **Delegate** | `return next(input, context)` | Inner layers and the handler run; the layer may still transform the result on the way out. |
| **Short-circuit** | Return a `Result` without calling `next` | Everything inside the layer is skipped — the handler is never invoked. |
| **Replace** | Await `next`, then return a different `Result` (typically an `Err`) | The inner outcome is discarded and the replacement propagates outward. |
| **Observe** | Await `next`, run a side effect, return the inner result unchanged | Pure tap; the result is bit-for-bit what the inner layer produced. |

The short-circuit row is the one with real architectural weight, and it is asserted precisely: with an outer tracer, a short-circuiting middle tracer, and an inner tracer, the recorded log is `['outer>', 'gate>', '<outer']` and the handler call count is `0`, with the test's stated reason being *"the inner layers never ran."* Note the asymmetry in that log — the short-circuiting layer never logs its own exit marker, because it returns from the `intercept` call directly rather than resuming after `next`. An `Err` returned by a layer propagates outward unchanged, which the suite pins by asserting the exact same `AppFailure` instance arrives at the caller.

Sources: [zfa_middleware.dart](../../../../lib/src/pipeline/zfa_middleware.dart#L28-L46), [zfa_middleware_test.dart](../../../../test/unit/zfa_middleware_test.dart#L143-L172), [zfa_middleware_test.dart](../../../../test/unit/zfa_middleware_test.dart#L214-L259)

## The Typed-Failure Boundary

The kernel's rule 4 permits no raw exception to cross a boundary, and this module is where that rule is enforced for the middleware path. There is a genuine tension in the design: the cooperative checkpoint `ZfaContext.throwIfDone` **throws** the matching typed failure — cancellation, then deadline, then budget, in that order — rather than returning it. `ZfaPipeline.run` therefore wraps its single `await next(...)` in `on AppFailure catch (failure) { return Err(failure); }`, and the source names this the *"checkpoint both this class and `ZfaReactionBus` document."*

| Path | Mechanism | Result at the caller |
|------|-----------|---------------------|
| Layer or handler returns `Err` | Plain return value | Propagates outward unchanged |
| Layer or handler throws `AppFailure` | Caught by `run`'s `on AppFailure` | Converted to `Err(failure)` |
| Layer or handler throws a raw exception | **Not** caught by `on AppFailure` | Escapes as a raw exception |

That third row is the trap, and the shipped code calls it out where it can happen. `PolicyMiddleware.decide` is documented as synchronous and **must not throw**: *"A raw (non-`AppFailure`) throw from `decide` escapes `ZfaPipeline.run`'s `on AppFailure` boundary as a raw exception, breaking the typed-failures-only contract."* The correct pattern for a layer that needs to deny is to *return* an `Err` carrying a typed failure, exactly as `PolicyMiddleware` does. The test suite pins the conversion with a layer that throws `AppFailure.cancelled(...)` and asserts the caller receives `Err` carrying that same failure, with the reason *"the outer boundary keeps the typed-failures-only contract."*

Sources: [zfa_middleware.dart](../../../../lib/src/pipeline/zfa_middleware.dart#L77-L102), [zfa_context.dart](../../../../lib/src/context/zfa_context.dart#L76-L87), [zfa_middlewares.dart](../../../../lib/src/pipeline/zfa_middlewares.dart#L30-L55), [zfa_middleware_test.dart](../../../../test/unit/zfa_middleware_test.dart#L261-L282)

## Writing Your Own Layer

Implementing a middleware means implementing one method on an `abstract interface class`, which the kernel's rule 3 (sealed by default) makes the intended extension shape: you cannot subclass the pipeline, but you can implement the interface freely. The example below is the kernel's own `RecordingMiddleware`, a pure observer, and it is the smallest correct layer — record, then delegate.

```dart
final class RecordingMiddleware
    implements ZfaMiddleware<LoadPriceIntent, double> {
  const RecordingMiddleware(this.trace);

  final List<String> trace;

  @override
  Future<Result<double, AppFailure>> intercept(
    LoadPriceIntent input,
    ZfaContext context,
    ZfaNext<LoadPriceIntent, double> next,
  ) {
    trace.add('recording');
    return next(input, context);
  }
}
```

| Element | What to decide | Why it matters |
|---------|----------------|----------------|
| Class modifiers | `final class` + `@immutable` | Matches the shipped layers and rule 3; an interface implementation cannot be `sealed` outside its library. |
| State | None, or state mutated only on the synchronous path | The onion is composed from a frozen list, so per-pass mutable state is the only state a layer can legitimately hold. |
| Pre-`next` work | Validation, policy, telemetry start | Runs on the way in, outermost first. |
| Post-`next` work | Result rewriting, outcome reporting | Runs on the way out, innermost first. |
| Failure style | Return `Err`, or throw a typed `AppFailure` | Both are safe; a raw throw is not. |
| Checkpoints | Call `context.throwIfDone()` before re-attempting work | The documented pattern for any layer that loops, as `RetryMiddleware` does before every attempt. |

Wiring the layer is a single constructor call plus a handler, and the type parameters on the pipeline must match the middleware list exactly. The example's pipeline pairs a recording layer with the shipped retry layer and passes the use case's outcome function as the handler — a function that itself converts a thrown `AppFailure` into an `Err`, which is the shape every `ZfaHandler` returns.

```dart
final pipeline = ZfaPipeline<LoadPriceIntent, double>(
  middlewares: <ZfaMiddleware<LoadPriceIntent, double>>[
    RecordingMiddleware(trace),
    RetryMiddleware<LoadPriceIntent, double>(),
  ],
);

final result = await pipeline.run(
  const LoadPriceIntent('SKU-1'),
  ZfaContext.root(),
  handler: loadPrice,
);
```

Sources: [zuraffa_core_example.dart](../../../../example/bin/zuraffa_core_example.dart#L36-L67), [zuraffa_core_example.dart](../../../../example/bin/zuraffa_core_example.dart#L246-L280), [zfa_middlewares.dart](../../../../lib/src/pipeline/zfa_middlewares.dart#L90-L110)

## Ordering Is a Design Decision

Because the first middleware is outermost, list position is not cosmetic — it determines what can see or suppress what. The table below states each ordering consequence as it follows from the traversal semantics above, using the shipped layers as the concrete case.

| Order in the list | Layer position | Consequence |
|-------------------|----------------|-------------|
| `[Telemetry, Retry]` | Telemetry outermost | Telemetry reports one `start` and one final outcome for the whole retry sequence; it cannot see individual attempts. |
| `[Retry, Telemetry]` | Retry outermost | Telemetry sits inside the retry loop, so it reports once per attempt. |
| `[Policy, ...]` | Policy outermost | A denial prevents every inner layer from running at all, including telemetry. |
| `[..., Policy]` | Policy innermost | All outer layers run their pre-`next` work before the denial is produced. |
| `[Dedupe, Retry]` | Dedupe outermost | Concurrent duplicates collapse before any retry loop begins. |

The general rule is: **put observers where you want their granularity, and put gates where you want their blast radius.** An outermost gate is a hard stop; an innermost gate still costs the outer layers' inbound work. Note also that reordering does not change the failure boundary — `run`'s `on AppFailure` catch sits outside the entire onion regardless of list order.

Sources: [zfa_middleware.dart](../../../../lib/src/pipeline/zfa_middleware.dart#L48-L64), [zfa_middlewares.dart](../../../../lib/src/pipeline/zfa_middlewares.dart#L112-L138), [zfa_middlewares.dart](../../../../lib/src/pipeline/zfa_middlewares.dart#L58-L110)

## Determinism, Immutability, and the Quality Gates

This module is small enough to read in one sitting, which is exactly why the kernel holds it to the full gate set. Both source files appear in the mutation sweep, so every branch in the fold and the failure boundary must be killed by a test for the gate to pass; the coverage script requires 100% of `lib/`'s executable lines. The `@immutable` annotations on `ZfaPipeline`, `ZfaMiddleware`, and the shipped layers are the analyzer-visible expression of rule 3, and the unmodifiable middleware list is the runtime expression of the same intent.

| Gate | What it enforces on this module |
|------|--------------------------------|
| Invariants (`tool/check_invariants.dart`) | Zero `*Impl` types, zero Flutter/analyzer/code_builder imports |
| Coverage (`scripts/check_coverage.sh`) | 100% of executable lines in both pipeline sources |
| Mutation (`scripts/mutation_gate.sh`) | 100% of mutants killed; both files are registered in the sweep |
| Public surface (`test/release/public_surface_test.dart`) | The exported pipeline types and `intentDigest` are pinned as an allowlist |

The public-surface test asserts each shipped layer is a `ZfaMiddleware` of the expected `<I, O>`, and that the cache middleware is one too — which is the structural reason a caching layer can be dropped into the same list as a policy gate without the pipeline knowing the difference.

Sources: [AGENTS.md](../../../../AGENTS.md#L8-L22), [mutation-scope.xml](../../../../mutation-scope.xml#L29-L30), [public_surface_test.dart](../../../../test/release/public_surface_test.dart#L104-L122)

## Troubleshooting

| Symptom | Most likely cause | Resolution |
|---------|-------------------|------------|
| Handler never runs | An inner layer short-circuits | Check for a layer returning before `next`; the short-circuiting layer logs no exit marker. |
| A raw exception escapes `run` | A layer (or `decide`) threw a non-`AppFailure` | Return `Err(typedFailure)` instead; only `on AppFailure` is caught. |
| Middleware order is not what you expected | List is outermost-first | Reverse your mental model: index `0` is entered first and exited last. |
| Mutating your list after construction has no effect | By design | The constructor takes an unmodifiable copy; build a new pipeline to change layers. |
| Retries run more times than expected | `maxAttempts` counts the first attempt | Total calls equal `maxAttempts`; a non-retryable failure returns immediately. |
| Duplicate intents still execute twice sequentially | Dedupe is in-flight only | The key is dropped when the call settles; this is not a result cache. |
| A `toString`-less intent collapses unexpectedly | Default digest combines `toString` and identity `hashCode` | Supply a custom `digest`, or give the intent value-based `toString`/`hashCode`. |

Sources: [zfa_middleware.dart](../../../../lib/src/pipeline/zfa_middleware.dart#L48-L102), [zfa_middlewares.dart](../../../../lib/src/pipeline/zfa_middlewares.dart#L8-L20), [zfa_middlewares.dart](../../../../lib/src/pipeline/zfa_middlewares.dart#L140-L161)

## Where to Go Next

With the contract in hand, the natural next step is the concrete layer catalog: [Built-in Middlewares: Policy, Retry, Telemetry, and Dedupe](18-built-in-middlewares-policy-retry-telemetry-and-dedupe.md) walks each shipped implementation and its retryability gate. From there, [Read-Through Cache Policies and ZfaStoreCacheMiddleware](19-read-through-cache-policies-and-zfastorecachemiddleware.md) shows a stateful layer that implements the same interface, and [Event-Driven Choreography with ZfaReactionBus and Cycle Guards](20-event-driven-choreography-with-zfareactionbus-and-cycle-guards.md) covers the other consumer of the identical `run(intent, context, handler:)` shape. If the failure boundary raised questions, [Sealed Result and AppFailure Type Hierarchy](06-sealed-result-and-appfailure-type-hierarchy.md) is the foundation, and [Hierarchical ZfaContext and Cooperative Checkpoints](07-hierarchical-zfacontext-and-cooperative-checkpoints.md) explains the checkpoint that throws.