In `zuraffa_core` (specification **ZFC-006**), a **use case** is the kernel's single entry point for one unit of application behaviour. Rather than leaving cancellation, deadline expiration, and resource budget checks to individual developers—where they are easy to forget or implement inconsistently—the kernel provides four `abstract base class` templates in `lib/src/usecase/zfa_usecase.dart`: `ZfaUseCase`, `ZfaSyncUseCase`, `ZfaStreamUseCase`, and `ZfaBackgroundUseCase`. Every template enforces a strict **Template Method pattern**: the public `call(I intent, ZfaContext ctx)` method is defined once on the `abstract base class` and runs a cooperative checkpoint via `ctx.throwIfDone()` before any work begins, then delegates to the abstract `execute(I intent, ZfaContext ctx)` method that subclasses implement. Dart has no final-method modifier, so keeping `call` unoverridden is a strong convention backed by review — not a type-system guarantee: a `base`/`final` subclass could still override it.

Sources: [zfa_usecase.dart](../../../../lib/src/usecase/zfa_usecase.dart#L7-L35) [README.md](../../../../README.md#L156-L163)

## First Principles: Why Four Templates and a Context-Last Signature

Before examining the four classes individually, it helps to understand the two architectural invariants shared across all of them: **context-last parameter ordering** and **inherited cooperative checkpoints**. Every `call` and `execute` method across all four use case templates accepts `(I intent, ZfaContext ctx)` with `ZfaContext` as the **last** parameter. This convention treats `intent` as the grammatical subject of the operation and `ctx` as the ambient execution scope surrounding it, ensuring that every call site across the codebase reads uniformly as `(intent, ctx)`.

Sources: [zfa_usecase.dart](../../../../lib/src/usecase/zfa_usecase.dart#L9-L13) [zfa_usecase_test.dart](../../../../test/unit/usecase/zfa_usecase_test.dart#L66-L84)

The generic type parameter `I` is strictly bounded by `ZorphyIntentBase` from `zorphy_annotation`. Because `ZorphyIntentBase` is a lightweight marker interface for replay-safe commands, any concrete class implementing it can drive a use case without requiring boilerplate inheritance. Meanwhile, subclasses of any use case template are expected to implement **only** `execute` and never override `call`. Held to, that convention means cooperative cancellation and budget enforcement are not bypassed by application code; if the ambient `ZfaContext` is already done when `call` is invoked, `ctx.throwIfDone()` throws a typed `AppFailure` and `execute` is never entered. The kernel backs this with review rather than the type system.

Sources: [zfa_usecase.dart](../../../../lib/src/usecase/zfa_usecase.dart#L15-L24) [zfa_usecase_test.dart](../../../../test/unit/usecase/zfa_usecase_test.dart#L7-L14)

### How `ZfaContext.throwIfDone()` Guards Every Template

When `call` invokes `ctx.throwIfDone()`, `ZfaContext` evaluates three cross-cutting dimensions in a deterministic order. If all three checks pass on a live context, `throwIfDone()` returns normally and execution proceeds into `execute`. If any dimension is violated, it throws the corresponding sealed `AppFailure` variant before a single line of business logic runs.

Sources: [zfa_context.dart](../../../../lib/src/context/zfa_context.dart#L71-L87) [app_failure.dart](../../../../lib/src/failure/app_failure.dart#L17-L46)

The diagram below illustrates the relationship between the four use case templates, the `ZfaContext` checkpoint, and the typed `AppFailure` outcomes they prevent from leaking into application bodies.

```mermaid
graph TD
    Intent["ZorphyIntentBase (I intent)"] --> Call["template.call(intent, ctx)"]
    Ctx["ZfaContext (ctx)"] --> Call
    Call --> Check{"ctx.throwIfDone()"}
    Check -->|Cancelled| F1["CancelledFailure (non-retryable)"]
    Check -->|Deadline Passed| F2["TimeoutFailure (retryable)"]
    Check -->|Budget Exhausted| F3["PolicyDeniedFailure (non-retryable)"]
    Check -->|Live Context| Exec["subclass.execute(intent, ctx)"]

    Exec --> U1["ZfaUseCase< I, O >\nReturns Future<O>"]
    Exec --> U2["ZfaSyncUseCase< I, O >\nReturns O"]
    Exec --> U3["ZfaStreamUseCase< I, O >\nReturns Stream<O> (checks ctx before each emission)"]
    Exec --> U4["ZfaBackgroundUseCase< I, O >\nReturns Future<void> (awaits execute, discards O)"]
```

The table below summarizes the three cooperative checks performed by `ZfaContext.throwIfDone()` and the exact `AppFailure` variant emitted when a context is no longer live.

| Check Order | Condition in `ZfaContext` | Thrown `AppFailure` Variant | `isRetryable` | Cooperative Checkpoint Method |
| :--- | :--- | :--- | :--- | :--- |
| **1st** | `cancellation.isCancelled` is `true` | `AppFailure.cancelled(...)` | `false` | `CancellationToken.throwIfCancelled()` |
| **2nd** | `isExpired()` (`now >= deadline`) | `AppFailure.timeout(...)` | `true` | Inline check in `ZfaContext.isExpired()` |
| **3rd** | `budget.isExhausted` is `true` | `AppFailure.policyDenied(...)` | `false` | `CostBudget.throwIfExhausted()` |

Sources: [zfa_context.dart](../../../../lib/src/context/zfa_context.dart#L65-L87) [cancellation_token.dart](../../../../lib/src/context/cancellation_token.dart#L91-L102) [cost_budget.dart](../../../../lib/src/context/cost_budget.dart#L82-L103)

## Template 1: `ZfaUseCase<I, O>` — The Async Request/Response Standard

`ZfaUseCase<I extends ZorphyIntentBase, O>` is the primary asynchronous request/response template in the kernel. Its `call` method returns a `Future<O>`, making it the natural fit for I/O-bound operations such as fetching a record from `ZfaStore`, decoding a network payload, or awaiting an asynchronous computation. Because `call` executes `ctx.throwIfDone()` synchronously before returning the `Future` from `execute`, a cancelled context causes `call` to throw immediately rather than returning a `Future` that completes with an error later.

Sources: [zfa_usecase.dart](../../../../lib/src/usecase/zfa_usecase.dart#L7-L35) [zfa_usecase_test.dart](../../../../test/unit/usecase/zfa_usecase_test.dart#L86-L109)

In the runnable example (`example/bin/zuraffa_core_example.dart`), `LoadPriceIntent` implements `ZorphyIntentBase` with a single `sku` string field, and `LoadPriceUseCase` extends `ZfaUseCase<LoadPriceIntent, double>`. Notice that `LoadPriceUseCase` only overrides `execute`: if the SKU is unknown, it throws a non-retryable `AppFailure.notFound`, which callers can catch or wrap into a `Result.err`.

```dart
import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zorphy_annotation/zorphy_annotation.dart';

/// A replay-safe command intent carrying the SKU to look up.
final class LoadPriceIntent implements ZorphyIntentBase {
  const LoadPriceIntent(this.sku);

  final String sku;
}

/// One unit of behaviour: the intent in, the price out.
/// `execute` is the only method a use case implements — `call` owns cancellation.
final class LoadPriceUseCase extends ZfaUseCase<LoadPriceIntent, double> {
  const LoadPriceUseCase();

  @override
  Future<double> execute(LoadPriceIntent intent, ZfaContext ctx) async =>
      switch (intent.sku) {
        'SKU-1' => 12.5,
        _ => throw AppFailure.notFound(message: 'unknown sku ${intent.sku}'),
      };
}

Future<void> runAsyncExample() async {
  final ctx = ZfaContext.root();
  final price = await const LoadPriceUseCase().call(
    const LoadPriceIntent('SKU-1'),
    ctx,
  );
  print('loaded SKU-1 -> $price'); // loaded SKU-1 -> 12.5
}
```

Sources: [zuraffa_core_example.dart](../../../../example/bin/zuraffa_core_example.dart#L15-L34) [zuraffa_core_example.dart](../../../../example/bin/zuraffa_core_example.dart#L122-L131)

When integrating a `ZfaUseCase` with a middleware pipeline (`ZfaPipeline`), the terminal `ZfaHandler<I, O>` wraps `useCase.call(intent, ctx)` in a `try ... on AppFailure catch (failure)` block to convert the thrown `AppFailure` (or returned value) into a `Result<O, AppFailure>`. This allows outer middleware layers to inspect, retry, or short-circuit typed failures without ever seeing a raw Dart exception.

Sources: [zuraffa_core_example.dart](../../../../example/bin/zuraffa_core_example.dart#L36-L49) [zfa_middleware.dart](../../../../lib/src/pipeline/zfa_middleware.dart#L7-L26)

## Template 2: `ZfaSyncUseCase<I, O>` — Synchronous CPU-Bound Work

`ZfaSyncUseCase<I extends ZorphyIntentBase, O>` is the synchronous sibling of `ZfaUseCase`. Its `call` method returns `O` directly rather than `Future<O>`. It is designed for fast, non-blocking, purely in-memory CPU transformations—such as computing a hash, formatting a string, or validating a local value object—where wrapping the result in a `Future` would add unnecessary microtask overhead. Even though `ZfaSyncUseCase` is synchronous, it still invokes `ctx.throwIfDone()` at the top of `call`, ensuring that synchronous entry points honor cancellation and budget limits identically to async ones.

Sources: [zfa_usecase.dart](../../../../lib/src/usecase/zfa_usecase.dart#L37-L54) [zfa_usecase_test.dart](../../../../test/unit/usecase/zfa_usecase_test.dart#L143-L161)

```dart
import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zorphy_annotation/zorphy_annotation.dart';

final class SumIntent implements ZorphyIntentBase {
  const SumIntent(this.a, this.b);

  final int a;
  final int b;
}

final class SumSyncUseCase extends ZfaSyncUseCase<SumIntent, int> {
  const SumSyncUseCase();

  @override
  int execute(SumIntent intent, ZfaContext ctx) => intent.a + intent.b;
}

void runSyncExample() {
  final ctx = ZfaContext.root();
  final total = const SumSyncUseCase().call(const SumIntent(4, 5), ctx);
  print('sync sum -> $total'); // sync sum -> 9
}
```

Sources: [zfa_usecase_test.dart](../../../../test/unit/usecase/zfa_usecase_test.dart#L24-L29) [zfa_usecase_test.dart](../../../../test/unit/usecase/zfa_usecase_test.dart#L144-L151)

## Template 3: `ZfaStreamUseCase<I, O>` — Multi-Value Streaming with Per-Emission Checkpoints

`ZfaStreamUseCase<I extends ZorphyIntentBase, O>` is the multi-value sibling that returns a `Stream<O>`. Long-lived streams pose a unique challenge for cooperative cancellation: a stream may take seconds or minutes to emit all of its items, and the context might be cancelled or its deadline might expire *after* `call` has already returned the `Stream` object. To handle this symmetrically with single-value use cases, `ZfaStreamUseCase.call` enforces **two** cooperative checkpoints: first, it runs `ctx.throwIfDone()` immediately when `call` is invoked (before `execute` produces the stream), and second, it attaches a `StreamTransformer.fromHandlers` with a `handleData` callback that runs `ctx.throwIfDone()` **before every single emission** (`sink.add(value)`).

Sources: [zfa_usecase.dart](../../../../lib/src/usecase/zfa_usecase.dart#L56-L84) [zfa_usecase_test.dart](../../../../test/unit/usecase/zfa_usecase_test.dart#L185-L195)

```dart
import 'dart:async';
import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zorphy_annotation/zorphy_annotation.dart';

final class RangeIntent implements ZorphyIntentBase {
  const RangeIntent(this.start, this.end);

  final int start;
  final int end;
}

final class RangeStreamUseCase extends ZfaStreamUseCase<RangeIntent, int> {
  const RangeStreamUseCase();

  @override
  Stream<int> execute(RangeIntent intent, ZfaContext ctx) async* {
    for (var i = intent.start; i <= intent.end; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
      yield i;
    }
  }
}

Future<void> runStreamExample() async {
  final ctx = ZfaContext.root();
  final stream = const RangeStreamUseCase().call(const RangeIntent(1, 3), ctx);
  // If ctx.cancellation.cancel('user stopped') is called mid-stream,
  // the next emission hits ctx.throwIfDone() and throws CancelledFailure.
  await for (final value in stream) {
    print('emitted -> $value');
  }
}
```

Sources: [zfa_usecase.dart](../../../../lib/src/usecase/zfa_usecase.dart#L68-L80) [zfa_usecase_test.dart](../../../../test/unit/usecase/zfa_usecase_test.dart#L52-L63)

## Template 4: `ZfaBackgroundUseCase<I, O>` — Awaited, Value-Discarding Work

`ZfaBackgroundUseCase<I extends ZorphyIntentBase, O>` is used when an operation produces an output `O` internally (for example, persisting a WAL entry or updating a normalized store slice) that the caller does not need to consume directly. Its `call` method is declared `async` and explicitly `await`s `execute(intent, ctx)` to completion before discarding the returned `O` and completing with `Future<void>`. This is a critical distinction for deterministic testing and supervision: background work is **awaited, value-discarded**, never fire-and-forget detached. Because `call` awaits `execute`, any unhandled `AppFailure` thrown inside `execute` propagates through the returned `Future<void>` so callers and supervisors can observe it.

Sources: [zfa_usecase.dart](../../../../lib/src/usecase/zfa_usecase.dart#L86-L106) [zfa_usecase_test.dart](../../../../test/unit/usecase/zfa_usecase_test.dart#L198-L215)

```dart
import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zorphy_annotation/zorphy_annotation.dart';

final class TrackViewIntent implements ZorphyIntentBase {
  const TrackViewIntent(this.productId);

  final String productId;
}

final class TrackViewBackgroundUseCase
    extends ZfaBackgroundUseCase<TrackViewIntent, bool> {
  const TrackViewBackgroundUseCase();

  @override
  Future<bool> execute(TrackViewIntent intent, ZfaContext ctx) async {
    // Perform side-effect / persistence work here...
    return true;
  }
}

Future<void> runBackgroundExample() async {
  final ctx = ZfaContext.root();
  // Awaits completion so callers know when the work is actually finished.
  await const TrackViewBackgroundUseCase().call(
    const TrackViewIntent('p1'),
    ctx,
  );
  print('background tracking completed');
}
```

Sources: [zfa_usecase.dart](../../../../lib/src/usecase/zfa_usecase.dart#L88-L102) [zfa_usecase_test.dart](../../../../test/unit/usecase/zfa_usecase_test.dart#L39-L50)

## Comparing the Four Use Case Templates

The table below contrasts all four templates across return types, checkpoint behavior, constructor constness, and typical architectural role so you can quickly select the right base class for your feature.

| Base Class | Generic Signature | `call` Return Type | `execute` Return Type | Cancellation Checkpoints | Typical Use Case |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **`ZfaUseCase`** | `ZfaUseCase<I, O>` | `Future<O>` | `Future<O>` | Once at start of `call` | Standard async queries & commands (API calls, store loads) |
| **`ZfaSyncUseCase`** | `ZfaSyncUseCase<I, O>` | `O` | `O` | Once at start of `call` | Pure in-memory CPU calculations & local checks |
| **`ZfaStreamUseCase`** | `ZfaStreamUseCase<I, O>` | `Stream<O>` | `Stream<O>` | At start of `call` **and** before every `yield` | Paginated feeds, live reactive streams, token generation |
| **`ZfaBackgroundUseCase`** | `ZfaBackgroundUseCase<I, O>` | `Future<void>` | `Future<O>` | Once at start of `call` | Awaited telemetry, cache warming, WAL/outbox flushes |

Sources: [zfa_usecase.dart](../../../../lib/src/usecase/zfa_usecase.dart#L23-L106) [public_surface_test.dart](../../../../test/release/public_surface_test.dart#L81-L90)

## Step-by-Step Execution Flow Across Templates

The flowchart below walks through the exact runtime sequence for each of the four templates, highlighting where `ZfaStreamUseCase` diverges to enforce per-emission safety.

```mermaid
sequenceDiagram
    participant Caller
    participant Template as UseCase Template (call)
    participant Ctx as ZfaContext (throwIfDone)
    participant Body as Subclass (execute)

    Caller->>Template: call(intent, ctx)
    Template->>Ctx: throwIfDone()
    alt Context is Done (Cancelled / Expired / Exhausted)
        Ctx-->>Caller: throws typed AppFailure
    else Context is Live
        Ctx-->>Template: returns normally
        alt ZfaSyncUseCase
            Template->>Body: execute(intent, ctx)
            Body-->>Caller: returns O synchronously
        else ZfaUseCase
            Template->>Body: execute(intent, ctx)
            Body-->>Caller: completes Future<O> with O
        else ZfaBackgroundUseCase
            Template->>Body: await execute(intent, ctx)
            Body-->>Template: completes with O (discarded)
            Template-->>Caller: completes Future<void>
        else ZfaStreamUseCase
            Template->>Body: execute(intent, ctx) -> Stream<O>
            loop Before Each Emission
                Template->>Ctx: throwIfDone()
                Ctx-->>Template: passes or throws AppFailure
                Template-->>Caller: emits O to stream listener
            end
        end
    end
```

Sources: [zfa_usecase.dart](../../../../lib/src/usecase/zfa_usecase.dart#L28-L105) [zfa_context.dart](../../../../lib/src/context/zfa_context.dart#L76-L87)

## Integration with `ZfaController` and `ZfaPipeline`

In a complete Zuraffa feature, `ZfaUseCase` sits at the center of the call stack. A `ZfaController<D, U>` is generic over `U extends ZfaUseCase<ZorphyIntentBase, D>`, meaning any feature controller drives state transitions by calling `_useCase.call(intent, ctx)` inside its `dispatch` method. If `execute` completes successfully, `ZfaController` wraps the resulting entity `D` in `AsyncSlice.ready(...)`; if `call` throws an `AppFailure` (such as `CancelledFailure`, `TimeoutFailure`, or `PolicyDeniedFailure` from `throwIfDone()`), `ZfaController.dispatch` catches it and transitions its status signal to `AsyncSlice.failed(...)` without rethrowing.

Sources: [zfa_controller.dart](../../../../lib/src/controller/zfa_controller.dart#L30-L89) [zfa_controller_test.dart](../../../../test/unit/controller/zfa_controller_test.dart#L14-L39)

Similarly, when wrapped in a `ZfaPipeline<I, O>`, any `AppFailure` thrown by a use case's `call` method is caught at the pipeline boundary and returned as `Err<O, AppFailure>(failure)`, preserving the kernel's non-negotiable rule that raw exceptions never cross a trust boundary.

Sources: [zfa_middleware.dart](../../../../lib/src/pipeline/zfa_middleware.dart#L77-L103) [README.md](../../../../README.md#L192-L194)

## Suggested Next Steps in the Catalog

Now that you understand how the four use case templates encapsulate cooperative checkpoints and application behaviour, continue building your mental model of the **Use Cases and Feature Controllers** section:

- **Next in this section**: [Pure-Dart ZfaController and Normalized ZfaFeatureState](10-pure-dart-zfacontroller-and-normalized-zfafeaturestate.md) — Learn how `ZfaController` binds `ZfaUseCase` to normalized entity state and reactive `ZfaSignal` lifecycles.
- **Following page**: [PatchDraft Composition and AsyncSlice Wire Codecs](11-patchdraft-composition-and-asyncslice-wire-codecs.md) — Explore how state transitions and async slices are composed and serialized across trust boundaries.
- **Related deep dives**:
  - [Hierarchical ZfaContext and Cooperative Checkpoints](07-hierarchical-zfacontext-and-cooperative-checkpoints.md) — Deep dive into how `ZfaContext.throwIfDone()` derives child contexts and spans.
  - [CancellationToken Trees and Monotonic CostBudget Tracking](08-cancellationtoken-trees-and-monotonic-costbudget-tracking.md) — Deep dive into the token tree and monotonic budget primitives checked by every use case.
  - [Typed Middleware Onion: ZfaPipeline and ZfaMiddleware](17-typed-middleware-onion-zfapipeline-and-zfamiddleware.md) — See how `ZfaPipeline` wraps use case handlers in a deterministic typed middleware onion.