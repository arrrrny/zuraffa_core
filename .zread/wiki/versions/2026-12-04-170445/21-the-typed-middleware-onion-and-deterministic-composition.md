Between a caller and a use case sits a layer of cross-cutting behaviour — authorization, retries, telemetry, deduplication, caching — that has nothing to do with the business operation itself but must run around it in a **predictable order**. Zuraffa answers this with a typed onion: `ZfaPipeline` folds an ordered list of `ZfaMiddleware` layers around a single terminal `ZfaHandler`, and the fold is rebuilt from a frozen list on every call, so the interception order is a property of the wiring rather than of runtime state. This page documents the three contracts that make the onion type-safe, the fold that makes it deterministic, the traversal rules a layer may rely on, and the single typed-failure boundary that keeps the kernel's "typed failures only" rule true. The three pipeline sources are exported from the kernel's allowlisted surface and are under the 100% mutation sweep.

Sources: [zuraffa_core.dart](lib/zuraffa_core.dart#L19-L21), [mutation-scope.xml](mutation-scope.xml#L34-L36)

## The Three Contracts That Make an Onion

The whole mechanism rests on two `typedef`s and one interface, and the distinction between the first two is the reason the design works. `ZfaHandler<I, O>` is the **terminal arrow**: it receives the intent and the ambient `ZfaContext` and returns the typed result everything else wraps. `ZfaNext<I, O>` is structurally identical but semantically different — it is the **continuation** a layer calls to run the layers inside it. Because the two share a signature, a layer that receives a `ZfaNext` can hand it straight back to the caller, and a handler can be used as the innermost continuation without an adapter.

| Type | Kind | Role in the onion |
| --- | --- | --- |
| `ZfaHandler<I, O>` | `typedef` | The terminal step; never sees the onion around it. |
| `ZfaNext<I, O>` | `typedef` | The continuation a layer delegates to; calling it runs the inner layers. |
| `ZfaMiddleware<I, O>` | `abstract interface class`, `@immutable` | One layer: `intercept(input, context, next)`. |

`ZfaMiddleware` is an `interface` rather than a `sealed` type, which is what lets a layer be implemented outside the kernel library — the self-checking example app declares its own `RecordingMiddleware implements ZfaMiddleware<LoadPriceIntent, double>` and the pipeline accepts it unchanged. The single member, `intercept`, is deliberately given no reference to the pipeline: the layer cannot inspect, reorder or rewire the onion it sits in, only decide whether to delegate.

Sources: [zfa_middleware.dart](lib/src/pipeline/zfa_middleware.dart#L7-L46), [zuraffa_core_example.dart](example/bin/zuraffa_core_example.dart#L97-L113)

```mermaid
graph TB
    subgraph Caller["Caller"]
        IN["intent I + ZfaContext"]
    end

    subgraph Onion["ZfaPipeline&lt;I, O&gt; — frozen middleware list"]
        M1["ZfaMiddleware[0]<br/>outermost: entered first, exited last"]
        M2["ZfaMiddleware[1]"]
        M3["ZfaMiddleware[n-1]<br/>innermost layer"]
    end

    H["ZfaHandler&lt;I, O&gt;<br/>terminal arrow"]
    OUT["Result&lt;O, AppFailure&gt;"]

    IN -->|"intercept(input, ctx, next)"| M1
    M1 -->|"next"| M2
    M2 -->|"next"| M3
    M3 -->|"next"| H
    H -->|"Result"| M3
    M3 --> M2
    M2 --> M1
    M1 -->|"Result of the outermost layer that returned"| OUT
```

One property of the signatures deserves explicit attention because it is legal Dart and a genuine footgun. Function parameters are **contravariant**, so a handler declared over a *supertype* of `I` — `Object?`, say — is a valid `ZfaHandler<I, O>` for a pipeline over `I`. That is intentional (one handler can serve several intents) and the same applies to `ZfaNext`, but it means a mis-wired call site still type-checks and then casts at runtime inside the handler. Declare the handler against the pipeline's own `I` unless the wider parameter is what you actually mean.

Sources: [zfa_middleware.dart](lib/src/pipeline/zfa_middleware.dart#L12-L26)

## Deterministic Composition Is a Fold Over a Frozen List

`ZfaPipeline` stores exactly one field: the middleware list, copied into an **unmodifiable view** at construction. The constructor takes `List<ZfaMiddleware<I, O>>.unmodifiable(middlewares)`, so a caller that keeps its list and clears it afterwards cannot rewire a running pipeline — the pipeline froze its own copy at the boundary. Both the class and the interface are annotated `@immutable`, and there is no setter, no add method and no mutable pipeline state of any kind.

The composition itself happens inside `run`, once per call, by folding the list in reverse around the handler:

```dart
var next = handler;
for (final middleware in middlewares.reversed) {
  final inner = next;
  next = (intent, ctx) => middleware.intercept(intent, ctx, inner);
}
return await next(input, context);
```

Reversing is what makes the **first middleware outermost**: the last iteration of the loop wraps the handler with the innermost layer, and the first iteration wraps everything with `middlewares[0]`. Because the fold is rebuilt from the frozen list on each `run`, no closure chain is shared between calls and no mutable state participates in composition — two pipelines built from the same list intercept in the same order, and so do two calls to the same pipeline. An empty list folds to the handler itself, so a pipeline with no layers is a direct call with no added indirection.

Sources: [zfa_middleware.dart](lib/src/pipeline/zfa_middleware.dart#L48-L102), [zfa_middleware_test.dart](test/unit/zfa_middleware_test.dart#L130-L195)

```mermaid
flowchart TD
    A["run(input, context, handler)"] --> B["next := handler"]
    B --> C["for middleware in middlewares.reversed"]
    C --> D["inner := next<br/>next := (i, ctx) =&gt; middleware.intercept(i, ctx, inner)"]
    D --> C
    C --> E["await next(input, context)"]
    E --> F["return Result&lt;O, AppFailure&gt;"]
```

The practical consequence is that **order is a wiring decision, made once, visible in the source**. The pipeline is constructed next to the handler it wraps, typically inside the dispatch function, and the declaration order in the literal is the execution order of the layers on the way in.

Sources: [README.md](README.md#L271-L306), [zuraffa_core_example.dart](example/bin/zuraffa_core_example.dart#L675-L694)

## Traversal: Inward, Outward, and the Short-Circuit

A layer's `intercept` body is split by the `await next(...)` call: statements before it run on the way **in**, statements after it run on the way **out**, and the value the layer returns becomes the result the layer outside it observes. Three traversal rules follow, and each is pinned by a test rather than left to convention.

| Rule | Mechanism | Observable effect |
| --- | --- | --- |
| Declaration order is entry order | The reverse fold makes `middlewares[0]` outermost | Trace is `outer>, middle>, inner>, handler, <inner, <middle, <outer`. |
| Not calling `next` ends the onion | The layer simply returns without delegating | Inner layers and the handler never run; the layer's own result propagates outward. |
| A layer may replace the result | The return value of `intercept` is the caller's result | Returning an `Err` from the way out rewrites a successful inner result for every outer layer. |

The short-circuit is the same mechanism a policy gate uses: `PolicyMiddleware.intercept` calls `decide`, and a non-`null` denial is returned as an `Err` without ever touching `next`, so the rest of the onion is skipped exactly as the traversal rule describes. The example app demonstrates the full matrix in one run: a three-layer pipeline (`RecordingMiddleware`, `TelemetryMiddleware`, `RetryMiddleware`) whose trace begins with `recording`, followed by a `PolicyMiddleware` pipeline whose denial comes back as a `PolicyDeniedFailure` with the handler never invoked.

Sources: [zfa_middleware.dart](lib/src/pipeline/zfa_middleware.dart#L28-L37), [zfa_middlewares.dart](lib/src/pipeline/zfa_middlewares.dart#L46-L55), [zfa_middleware_test.dart](test/unit/zfa_middleware_test.dart#L143-L239), [zuraffa_core_example.dart](example/bin/zuraffa_core_example.dart#L701-L727)

```mermaid
sequenceDiagram
    participant C as Caller
    participant O as Middleware[0] outer
    participant M as Middleware[1]
    participant H as ZfaHandler
    C->>O: run(intent, ctx)
    O->>O: work before next
    O->>M: next(intent, ctx)
    M->>M: work before next
    M->>H: next(intent, ctx)
    H-->>M: Result
    M->>M: work after next
    M-->>O: Result (possibly replaced)
    O->>O: work after next
    O-->>C: Result of the outermost layer that returned
```

## The Typed-Failure Boundary at the Rim

The kernel's fourth non-negotiable rule is that failures cross boundaries as values, never as raw exceptions. The onion upholds it at exactly one place: `ZfaPipeline.run` wraps the whole fold in `try { ... } on AppFailure catch (failure) { return Err(failure); }`. This is not redundant defensive coding. The cooperative checkpoint `ZfaContext.throwIfDone` — the mechanism every async boundary in the kernel observes — **throws** the matching typed failure (cancellation, then `AppFailure.timeout` for an expired deadline, then budget exhaustion), so a layer that follows the documented checkpoint pattern surfaces its failure by throwing, and the pipeline's rim converts it back into the `Err` the caller expects.

Two boundaries are worth knowing precisely. First, the catch is typed: only an `AppFailure` is converted. A raw, non-`AppFailure` throw from inside the onion escapes as a raw exception — which is why `PolicyMiddleware.decide` is documented as synchronous and non-throwing, and why a policy denial is returned rather than thrown. Second, layers that create derived futures must take responsibility for them: the dedupe layer discards the future `whenComplete` returns and marks its errors handled with `.ignore()`, because otherwise a throwing handler surfaces an unhandled isolate-level error in addition to the caller's `Err`.

Sources: [zfa_middleware.dart](lib/src/pipeline/zfa_middleware.dart#L77-L102), [zfa_context.dart](lib/src/context/zfa_context.dart#L76-L87), [zfa_middlewares.dart](lib/src/pipeline/zfa_middlewares.dart#L34-L37), [zfa_middlewares.dart](lib/src/pipeline/zfa_middlewares.dart#L174-L181)

## What the Pipeline Deliberately Does Not Do

Precision about the negative space is what makes the contract usable. `ZfaPipeline` holds **no mutable state**, performs **no checkpoint of its own**, and derives **no context**. It does not call `throwIfDone` before dispatching — a cancelled context reaches the handler and is enforced by whatever layer or use case consults it (the retry layer does, before every attempt). It does not create a child `ZfaContext`: the fold threads the `ctx` argument straight through, so the outermost layer receives the very instance the caller passed, and a layer that wants a narrower scope passes `context.child(...)` to `next` itself. And it does not sequence retries, caches or policies — it composes whatever layers it was given, in the order it was given them, and nothing more.

| Concern | Owner | Consequence for the caller |
| --- | --- | --- |
| Interception order | The frozen list at construction | Rewiring requires a new pipeline, never a mutation. |
| Cancellation / deadline / budget | `ZfaContext.throwIfDone`, called by layers and use cases | The pipeline converts the thrown `AppFailure` but does not raise it. |
| Context scoping | The layer, via `next(input, context.child(...))` | The default is the caller's exact context object. |
| Result semantics | Each layer's return value | Any layer may rewrite the result on the way out. |

Sources: [zfa_middleware.dart](lib/src/pipeline/zfa_middleware.dart#L35-L45), [zfa_middleware_test.dart](test/unit/zfa_middleware_test.dart#L197-L211), [zfa_middlewares.dart](lib/src/pipeline/zfa_middlewares.dart#L90-L109)

## Writing a Layer Against the Contract

A custom layer is a `final class` with one method, and the contract checklist below is the whole of what the kernel asks. The example app's `RecordingMiddleware` is the minimal shape: record something, then `return next(input, context)` — the layer is a pure observer that adds one entry to a caller-owned list and delegates unchanged.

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

| Obligation | Rule | Why the kernel requires it |
| --- | --- | --- |
| Delegate or decide | Call `next` to continue; return without calling it to short-circuit | These are the only two traversal outcomes the fold defines. |
| Return typed results | Produce `Result<O, AppFailure>`; never let a raw exception escape | `run` converts only `AppFailure` throws at the rim. |
| Hold no pipeline state | The layer cannot see or change the onion | Composition is a fold over a frozen list, rebuilt per call. |
| Be deterministic | Same input, same context, same order of effects | Two pipelines from one list must intercept identically. |
| Keep state single-keyed if stateful | Mutate maps only on the synchronous path before a future settles | Lets two pipelines built from the same instance share one cache or one in-flight map. |

Sources: [zuraffa_core_example.dart](example/bin/zuraffa_core_example.dart#L97-L113), [zfa_middleware.dart](lib/src/pipeline/zfa_middleware.dart#L28-L46), [zfa_middlewares.dart](lib/src/pipeline/zfa_middlewares.dart#L148-L151)

## Ordering Consequences You Can Rely On

Because composition is a fold and not a scheduler, the relative position of two layers fully determines their interaction — there is no hidden precedence. The table records the consequences that follow directly from the built-in layers' code, and which the example and unit suites exercise.

| Arrangement | Guaranteed behaviour |
| --- | --- |
| `PolicyMiddleware` outside `RetryMiddleware` | A denial is returned before any attempt is made; the retry layer never runs. |
| `PolicyMiddleware` inside `RetryMiddleware` | The denial reaches the retry layer as an `Err`, and since `PolicyDeniedFailure` defaults to `isRetryable: false`, it is returned at once rather than re-attempted. |
| `TelemetryMiddleware` anywhere | It reports `start`, then `ok` or `error`, and returns the inner result unchanged — position changes only what it observes. |
| `DedupeMiddleware` outside `RetryMiddleware` | Concurrent identical intents collapse onto one in-flight chain, so the retries inside it are shared by every collapsed caller. |
| Any layer that returns without `next` | Everything inside it is skipped, including the handler. |

Sources: [zfa_middlewares.dart](lib/src/pipeline/zfa_middlewares.dart#L46-L109), [app_failure.dart](lib/src/failure/app_failure.dart#L289-L307), [zfa_middlewares_test.dart](test/unit/pipeline/zfa_middlewares_test.dart#L123-L169)

The verification story is the same as for the rest of the kernel: `test/unit/zfa_middleware_test.dart` pins the fold's order, the frozen-list guarantee, short-circuiting, outward propagation and the thrown-`AppFailure` conversion, while `test/unit/pipeline/zfa_middlewares_test.dart` pins each built-in layer's semantics, and all three pipeline sources are listed in the mutation scope so a surviving mutant fails the merge gate.

Sources: [zfa_middleware_test.dart](test/unit/zfa_middleware_test.dart#L120-L283), [zfa_middlewares_test.dart](test/unit/pipeline/zfa_middlewares_test.dart#L39-L67), [mutation-scope.xml](mutation-scope.xml#L34-L36)

## Where to Go Next

The layers themselves are documented in [Built-In Layers: Policy, Retry, Telemetry and Dedupe](22-built-in-layers-policy-retry-telemetry-and-dedupe), the stateful cache layer that implements the same interface in [Read-Through Cache Policies and the Store Cache Layer](23-read-through-cache-policies-and-the-store-cache-layer). For choreography *between* use cases rather than around one, follow the same `ZfaContext` and typed-failure discipline into [Event-Driven Reactions with the Bus, Depth and Cycle Guards](24-event-driven-reactions-with-the-bus-depth-and-cycle-guards). The context that flows through every layer — and the checkpoint that throws the failures the pipeline converts — is specified in [Hierarchical ZfaContext and Cooperative Cancellation Checkpoints](9-hierarchical-zfacontext-and-cooperative-cancellation-checkpoints), and the result type the onion returns in [Modelling Success and Failure with Result, Ok and Err](3-modelling-success-and-failure-with-result-ok-and-err).