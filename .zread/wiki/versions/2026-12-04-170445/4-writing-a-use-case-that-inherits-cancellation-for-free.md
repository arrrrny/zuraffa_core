A use case is the kernel's single entry point for one unit of application behaviour. This page shows you how to write one so that **cooperative cancellation, deadline enforcement, and cost-budget checks all work without you writing a single line of cancellation code**. You implement exactly one method — `execute` — and the base class owns the safety checkpoint that runs before your code ever starts. By the end you will have a working async use case, understand precisely where the cancellation checkpoint sits, and know how to prove it unwinds with a typed failure rather than a raw exception.

Sources: [zfa_usecase.dart](lib/src/usecase/zfa_usecase.dart#L8-L36)

## The One Method You Implement

Every use case template in the kernel follows the same split of responsibility. The public `call` method is **fixed** — you never override it — and it runs the cooperative cancellation checkpoint before delegating to `execute`. Your subclass implements `execute` only, which is the operation's body. Because `call` always calls `ctx.throwIfDone()` first, a context that is already cancelled, past its deadline, or out of budget unwinds with a typed `AppFailure` and **your operation body never runs**.

```dart
abstract base class ZfaUseCase<I extends ZorphyIntentBase, O> {
  const ZfaUseCase();

  Future<O> call(I intent, ZfaContext ctx) {
    ctx.throwIfDone();          // <-- the inherited checkpoint
    return execute(intent, ctx);
  }

  Future<O> execute(I intent, ZfaContext ctx);  // <-- the only method you write
}
```

The type parameter `I` is bounded by `ZorphyIntentBase`, so only a real intent — a command with replay semantics — can drive a use case. The context is always the **last** parameter, giving every call site the uniform shape `(intent, ctx)`.

Sources: [zfa_usecase.dart](lib/src/usecase/zfa_usecase.dart#L8-L36)

## Step 1 — Model the Intent

The intent is the subject of the operation: the input value that says *what* to do. In the self-checking example the intent carries a single `sku` field and is generated from a tiny abstract declaration. The generated class implements `ZorphyIntentBase`, which is all the use case requires.

```dart
@ZorphyIntent(replaySafe: true)
abstract class $LoadPriceIntent {
  String get sku;
}
```

After code generation you get a concrete `LoadPriceIntent` with a `sku` field, wire codecs, and mock-data helpers. For a quick test you do not even need generation — `ZorphyIntentBase` is a bare marker interface, so a hand-written intent that implements it works directly.

Sources: [load_price_intent.dart](example/lib/load_price_intent.dart#L1-L9), [zfa_usecase_test.dart](test/unit/usecase/zfa_usecase_test.dart#L7-L14)

## Step 2 — Write the Use Case Body

Now write your operation as a subclass of `ZfaUseCase`, implementing `execute` and nothing else. The example's `LoadPriceUseCase` maps a SKU to a price and throws a typed `AppFailure.notFound` for an unknown SKU — notice there is no cancellation logic anywhere in the body.

```dart
final class LoadPriceUseCase extends ZfaUseCase<LoadPriceIntent, double> {
  const LoadPriceUseCase();

  @override
  Future<double> execute(LoadPriceIntent intent, ZfaContext ctx) async =>
      switch (intent.sku) {
        'SKU-1' => 12.5,
        'SKU-2' => 99.0,
        _ => throw AppFailure.notFound(message: 'unknown sku ${intent.sku}'),
      };
}
```

You call it through `call`, passing the intent and a live context. The value comes back typed as `Future<double>`.

Sources: [zuraffa_core_example.dart](example/bin/zuraffa_core_example.dart#L24-L36), [zuraffa_core_example.dart](example/bin/zuraffa_core_example.dart#L610-L612)

## How the Inherited Cancellation Flows

The diagram below traces what happens on every `call`. The checkpoint runs first; only if the context is live does control reach your `execute`. This is the entire mechanism — there is no hidden abort, no thread interruption. Cancellation is **cooperative**: the checkpoint is the explicit point where a cancelled subtree unwinds.

```mermaid
flowchart TD
    A["caller: useCase.call(intent, ctx)"] --> B["ctx.throwIfDone()"]
    B --> C{"ctx.isDone?"}
    C -- "cancelled / expired / exhausted" --> D["throw typed AppFailure"]
    C -- "live" --> E["execute(intent, ctx)"]
    E --> F["return O / Stream / void"]
    D -.-> G["your execute body never runs"]
```

The checkpoint enforces three dimensions **in a fixed order** — cancellation, then deadline, then budget — and each produces a distinct typed failure. This ordering is why a cancelled context always reports cancellation even if its budget is also spent.

Sources: [zfa_context.dart](lib/src/context/zfa_context.dart#L71-L87)

## The Three Dimensions of the Checkpoint

`throwIfDone` is the single method that makes cancellation "free." Understanding what it checks tells you exactly what your use case inherits protection against.

| Order | Dimension | Check | Typed failure thrown | Retryable? |
|-------|-----------|-------|----------------------|------------|
| 1 | Cancellation | `cancellation.throwIfCancelled()` | `AppFailure.cancelled` (`CancelledFailure`) | No |
| 2 | Deadline | `isExpired()` | `AppFailure.timeout` (`TimeoutFailure`) | Yes |
| 3 | Budget | `budget.throwIfExhausted()` | `AppFailure.policyDenied` | No |

The context bundles all three concerns — a `CancellationToken` tree, a `deadline`, and a `CostBudget` — plus tracing identity and free-form metadata. Because the use case receives the whole `ZfaContext`, it inherits every dimension at once without any extra wiring.

Sources: [zfa_context.dart](lib/src/context/zfa_context.dart#L7-L49), [zfa_context.dart](lib/src/context/zfa_context.dart#L81-L87), [cancellation_token.dart](lib/src/context/cancellation_token.dart#L91-L102), [cost_budget.dart](lib/src/context/cost_budget.dart#L90-L103)

## Choosing Among the Four Flavors

The kernel ships four use case templates that share the identical checkpoint-then-execute contract. Pick the one whose return shape matches your operation; cancellation inheritance is the same for all of them.

| Template | `call` returns | You implement | Cancellation checkpoint |
|----------|----------------|---------------|-------------------------|
| `ZfaUseCase` | `Future<O>` | `Future<O> execute(...)` | Once, before `execute` |
| `ZfaSyncUseCase` | `O` | `O execute(...)` | Once, before `execute` |
| `ZfaStreamUseCase` | `Stream<O>` | `Stream<O> execute(...)` | Before `execute` **and before every emission** |
| `ZfaBackgroundUseCase` | `Future<void>` | `Future<O> execute(...)` | Once, awaited to completion, value discarded |

The streaming sibling is the one exception worth noting: it re-checks the context before each emission, so a context cancelled *after* `call` returns is still observed mid-stream and unwinds with the typed failure rather than continuing to emit.

Sources: [zfa_usecase.dart](lib/src/usecase/zfa_usecase.dart#L38-L123)

## Seeing Cancellation Work — Before and After

The clearest way to confirm the inheritance is to run the same use case against a live context and a cancelled one. The example does exactly this: it cancels a context's token, then calls the async use case and asserts the result is a `CancelledFailure`.

| Scenario | Setup | Result |
|----------|-------|--------|
| Live context | `ZfaContext.root()` | `execute` runs, returns `12.5` |
| Cancelled context | `ctx.cancellation.cancel()` then `call(...)` | Throws `CancelledFailure`; `execute` never runs |

```dart
final cancelled = ZfaContext.root();
cancelled.cancellation.cancel();
try {
  await async.call(LoadPriceIntent(sku: 'SKU-1'), cancelled);
} on AppFailure catch (f) {
  // f is CancelledFailure — execute never ran
}
```

The unit tests pin this behaviour across all four templates: each has a "respects cooperative cancellation before executing" test that cancels the context and asserts an `AppFailure` is thrown. The background test additionally asserts the operation's side effect stayed at zero, proving the body was skipped.

Sources: [zuraffa_core_example.dart](example/bin/zuraffa_core_example.dart#L625-L634), [zfa_usecase_test.dart](test/unit/usecase/zfa_usecase_test.dart#L96-L109), [zfa_usecase_test.dart](test/unit/usecase/zfa_usecase_test.dart#L206-L215)

## Mid-Stream Cancellation (Streaming Only)

If you write a `ZfaStreamUseCase`, cancellation can arrive partway through. The per-emission checkpoint handles this: a use case that cancels its own context after the first `yield` will deliver the first value and then unwind on the second. You get this for free — no cleanup code required in `execute`.

```dart
Stream<int> execute(_AddIntent intent, ZfaContext ctx) async* {
  yield intent.a;                    // passes the per-emission checkpoint
  ctx.cancellation.cancel('mid-stream');
  yield intent.b;                    // blocked: typed AppFailure thrown here
}
```

Sources: [zfa_usecase_test.dart](test/unit/usecase/zfa_usecase_test.dart#L52-L63), [zfa_usecase_test.dart](test/unit/usecase/zfa_usecase_test.dart#L185-L195)

## Troubleshooting

| Symptom | Likely cause | Fix |
|---------|--------------|-----|
| `execute` runs even though you cancelled | You called `execute` directly instead of `call` | Always invoke `call(intent, ctx)` — it owns the checkpoint |
| Cancellation throws a raw exception, not `AppFailure` | You threw a non-typed error inside `execute` | Throw a typed `AppFailure` variant; boundaries never leak raw exceptions |
| Deadline error appears instead of cancellation | Both are set; deadline is checked second but cancellation is checked first — if you see timeout, the token is *not* cancelled | Verify `ctx.cancellation.isCancelled` |
| Stream keeps emitting after cancel | You bypassed `call` and used `execute`'s stream directly | Use `call(...)` so the per-emission checkpoint is applied |
| Compile error on `call` signature | Context is not the last parameter | Keep the `(intent, ctx)` order — it is a compile-time pin |

Sources: [zfa_usecase.dart](lib/src/usecase/zfa_usecase.dart#L29-L32), [zfa_context.dart](lib/src/context/zfa_context.dart#L81-L87), [app_failure.dart](lib/src/failure/app_failure.dart#L17-L22), [zfa_usecase_test.dart](test/unit/usecase/zfa_usecase_test.dart#L66-L84)

## Where to Go Next

You now have a use case that inherits cancellation, deadlines, and budget enforcement for free. Continue building your first kernel program by learning to distinguish success from failure explicitly in [Modelling Success and Failure with Result, Ok and Err](3-modelling-success-and-failure-with-result-ok-and-err), then run the whole thing end to end in [Running and Verifying the Self-Checking Example](5-running-and-verifying-the-self-checking-example).

When you are ready to go deeper, [Use Case Templates: Sync, Async, Stream and Background](11-use-case-templates-sync-async-stream-and-background) covers all four templates in full, [Hierarchical ZfaContext and Cooperative Cancellation Checkpoints](9-hierarchical-zfacontext-and-cooperative-cancellation-checkpoints) explains how child contexts inherit cancellation, and [Cancellation Token Trees and Monotonic Cost Budgets](10-cancellation-token-trees-and-monotonic-cost-budgets) details the token tree and budget mechanics.