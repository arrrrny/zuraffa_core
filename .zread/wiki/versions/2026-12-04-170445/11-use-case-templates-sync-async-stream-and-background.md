A use case is the kernel's single entry point for one unit of application behaviour. Zuraffa v8 ships **four use case templates** that share one contract but differ in the shape of their result: a single async value, a single sync value, a stream of values, and an awaited-but-discarded background task. This page dissects the shared template method, the per-variant differences, and the cooperative cancellation guarantees that every template inherits for free. All four live in one file and are re-exported from the package barrel under the ZFC-006 contract.

Sources: [zfa_usecase.dart](lib/src/usecase/zfa_usecase.dart#L8-L36), [zuraffa_core.dart](lib/zuraffa_core.dart#L36)

## The Shared Contract: Context-Last and the Fixed `call` Template

Every template is an `abstract base class` with a `const` constructor, parameterized over an intent type `I` bounded by `ZorphyIntentBase` and an output type `O`. The bound is deliberate: only a real intent — a command carrying replay semantics — may drive a use case. The public method is always `call(I intent, ZfaContext ctx)`, with the **context as the last parameter** so every call site reads `(intent, ctx)`: the intent is the subject, the context is the ambient scope.

The critical design decision is that `call` is a **fixed template method** and `execute` is the only thing a subclass implements. `call` runs the cooperative cancellation checkpoint `ctx.throwIfDone()` *before* any work, then delegates to `execute`. This means a cancelled, deadline-exceeded, or budget-exhausted context unwinds with a typed `AppFailure` and the operation body never runs — subclasses inherit cancellation handling and cannot accidentally bypass it. The compile-time signature is even pinned by a test that assigns each `call` to a typed function variable, so reordering or dropping the context fails to build.

Sources: [zfa_usecase.dart](lib/src/usecase/zfa_usecase.dart#L24-L55), [zfa_context.dart](lib/src/context/zfa_context.dart#L76-L87), [zfa_usecase_test.dart](test/unit/usecase/zfa_usecase_test.dart#L66-L84)

The diagram below shows the four templates branching from the shared contract, and where each one's cancellation checkpoint fires.

```mermaid
flowchart TD
    Intent["Intent (I extends ZorphyIntentBase)"] --> Call["call(intent, ctx) — fixed template"]
    Ctx["ZfaContext ctx (ambient, last param)"] --> Call
    Call --> Checkpoint["ctx.throwIfDone()"]
    Checkpoint -->|live| Exec["execute(intent, ctx) — subclass body"]
    Checkpoint -->|done| Fail["throws typed AppFailure"]

    Exec --> Async["ZfaUseCase → Future&lt;O&gt;"]
    Exec --> Sync["ZfaSyncUseCase → O"]
    Exec --> Stream["ZfaStreamUseCase → Stream&lt;O&gt;"]
    Exec --> Bg["ZfaBackgroundUseCase → Future&lt;void&gt;"]

    Stream --> Recheck["throwIfDone() before EACH emission"]
    Bg --> AwaitDiscard["awaits to completion, discards O"]
```

## The Four Templates at a Glance

The table summarizes the return shape, whether the checkpoint runs once or repeatedly, and the intended use of each template.

| Template | `call` returns | Checkpoint timing | Value handling | Typical use |
|---|---|---|---|---|
| `ZfaUseCase` | `Future<O>` | Once, before `execute` | Value returned to caller | Async request/response |
| `ZfaSyncUseCase` | `O` | Once, before `execute` | Value returned inline | CPU-bound, no I/O |
| `ZfaStreamUseCase` | `Stream<O>` | Before `execute` **and** before each emission | Multi-value stream | Paginated / live feeds |
| `ZfaBackgroundUseCase` | `Future<void>` | Once, before `execute` | Value discarded after await | Fire-and-forget-but-awaited side effects |

Sources: [zfa_usecase.dart](lib/src/usecase/zfa_usecase.dart#L24-L123)

## Async and Sync: The Request/Response Pair

`ZfaUseCase` is the canonical async request/response template: `call` returns a `Future<O>`, and `execute` is `async`. `ZfaSyncUseCase` is its synchronous sibling — `call` returns `O` directly with the identical context-last signature and the same single pre-execution checkpoint. The pair lets you model the same behaviour with or without a `Future` without changing the cancellation contract. The self-checking example demonstrates both: an async `LoadPriceUseCase` returning a `double`, and a sync `LookupSkuUseCase` returning a `String` from the same intent type.

Sources: [zfa_usecase.dart](lib/src/usecase/zfa_usecase.dart#L8-L55), [zuraffa_core_example.dart](example/bin/zuraffa_core_example.dart#L24-L54)

## Stream: Per-Emission Cancellation and Bounded Buffers

`ZfaStreamUseCase` is the multi-value sibling. Its `call` returns a `Stream<O>` and layers two guarantees on top of the raw `execute` output. First, the cancellation checkpoint runs when `call` is invoked and **again before every emission** via a `StreamTransformer.fromHandlers` — so a context cancelled after `call` returns (or a deadline that passes, or a budget that empties) is observed mid-stream and unwinds with the typed `AppFailure` rather than letting the stream keep emitting. Second, an optional `backpressure` policy bounds what may be buffered while the consumer is paused. The per-emission re-check is verified by a test whose `execute` cancels its own context after the first `yield`, causing the second emission to throw.

Sources: [zfa_usecase.dart](lib/src/usecase/zfa_usecase.dart#L57-L101), [zfa_usecase_test.dart](test/unit/usecase/zfa_usecase_test.dart#L52-L63), [zfa_usecase_test.dart](test/unit/usecase/zfa_usecase_test.dart#L185-L195)

## Background: Awaited to Completion, Value Discarded

`ZfaBackgroundUseCase` is the background sibling, and its name is precise: `call` is `async`, **awaits** `execute` to completion, then discards the returned value. The `Future<void>` it returns does not complete until the work finishes, so the caller cannot actually forget it — this is *awaited, value discarded*, not detached. The single pre-execution checkpoint still applies, so a cancelled context never starts the background work. The test suite confirms both halves: a live context runs `execute` to completion (recording its side effect), while a cancelled context throws before `execute` runs and the recorded side effect stays at zero.

Sources: [zfa_usecase.dart](lib/src/usecase/zfa_usecase.dart#L103-L123), [zfa_usecase_test.dart](test/unit/usecase/zfa_usecase_test.dart#L198-L216)

## Backpressure Policies: Closing the Unbounded-Buffer Hole

Dart's paused subscriptions buffer without bound, so a slow consumer behind a fast producer grows memory without limit. `StreamBackpressurePolicy` closes that hole with an explicit bounded queue plus a declared overflow decision. It is a `sealed class` with three factories, each validating `capacity >= 1` (a zero-capacity policy could never deliver an accepted value):

| Policy | Overflow decision | Consumer keeps | Consumer loses |
|---|---|---|---|
| `dropOldest` | Evict oldest buffered emission | Newest `capacity` values | Stale head values |
| `dropLatest` | Drop the arriving emission | Oldest `capacity` values | The tail |
| `failOnOverflow` | Fail with `AppFailure.interrupted` (code `stream.backpressure.overflow`) | Values accepted before overflow, in order | Nothing silently — failure is explicit |

All three share one mechanism, `pipe`, which bridges the consumer's pause into the bounded buffer. Failures are never buffered or dropped — they forward as they arrive. The `failOnOverflow` path also cancels the source subscription, so events pushed after the failure are never consumed, and values accepted before the overflow still deliver in acceptance order ahead of the failure. (The full mechanics of `pipe` are covered in [Stream Backpressure Policies and Bounded Buffers](12-stream-backpressure-policies-and-bounded-buffers).)

Sources: [zfa_usecase.dart](lib/src/usecase/zfa_usecase.dart#L125-L251), [zfa_usecase_test.dart](test/unit/usecase/zfa_usecase_test.dart#L218-L335)

## Choosing a Template

Use this decision path to pick the right template for a unit of behaviour.

```mermaid
flowchart TD
    Start["One unit of behaviour"] --> Multi{"Emits many values?"}
    Multi -->|Yes| Stream["ZfaStreamUseCase (+ backpressure policy)"]
    Multi -->|No| Ret{"Caller needs the value?"}
    Ret -->|No, side effect only| Bg["ZfaBackgroundUseCase"]
    Ret -->|Yes| Sync{"Naturally synchronous / no I/O?"}
    Sync -->|Yes| SyncCase["ZfaSyncUseCase"]
    Sync -->|No| AsyncCase["ZfaUseCase"]
```

## Where the Templates Fit

The four templates are the innermost layer of the runtime: a [ZfaController](20-the-pure-dart-controller-as-the-single-binding-point) binds to `ZfaUseCase<ZorphyIntentBase, D>` as its single binding point, and pipeline [middleware](21-the-typed-middleware-onion-and-deterministic-composition) wraps the use case outcome as a typed `Result`. Because `call` always runs the checkpoint first, cancellation, deadlines, and budgets compose cleanly with everything above.

To continue building your mental model, read next: [Stream Backpressure Policies and Bounded Buffers](12-stream-backpressure-policies-and-bounded-buffers) for the full `pipe` mechanics, then [Hierarchical ZfaContext and Cooperative Cancellation Checkpoints](9-hierarchical-zfacontext-and-cooperative-cancellation-checkpoints) for the checkpoint internals, and [Cancellation Token Trees and Monotonic Cost Budgets](10-cancellation-token-trees-and-monotonic-cost-budgets) for the two coordination primitives the checkpoint enforces.