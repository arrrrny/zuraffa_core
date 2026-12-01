The typed middleware onion described in [Typed Middleware Onion: ZfaPipeline and ZfaMiddleware](17-typed-middleware-onion-zfapipeline-and-zfamiddleware.md) ships with four ready-made layers, all defined in a single file and exported from the package root. Each layer is an immutable `ZfaMiddleware<I, O>` that wraps a `ZfaNext` continuation, and each occupies a distinct structural role: **PolicyMiddleware** guards, **RetryMiddleware** re-drives, **TelemetryMiddleware** observes, and **DedupeMiddleware** collapses. This page documents the exact contract of each — what it does before and after `next`, the state it holds, and the failure semantics it honors — so you can compose them into a pipeline without guessing at edge behavior. All four are value-oriented and deterministic; the only stateful layer (Dedupe) confines its mutation to a single synchronous window, a property the tests pin explicitly.
Sources: [zfa_middlewares.dart](../../../../lib/src/pipeline/zfa_middlewares.dart#L1-L20), [zuraffa_core.dart](../../../../lib/zuraffa_core.dart#L18-L20)

## The Four Layers at a Glance
Before examining each layer in detail, it helps to see how they differ along the axes that matter when wiring a pipeline: whether they short-circuit, whether they hold state, and where they act relative to `next`. The diagram below shows the position of each layer around the terminal handler — the first middleware in the list is outermost, entered first and exited last, exactly as the onion fold in `ZfaPipeline.run` composes it.

```mermaid
flowchart LR
    subgraph Onion["ZfaPipeline onion (outermost → innermost)"]
        P["PolicyMiddleware\n(guard: may short-circuit)"] --> R["RetryMiddleware\n(re-drives next)"]
        R --> T["TelemetryMiddleware\n(observer: start/ok/error)"]
        T --> D["DedupeMiddleware\n(coalesce in-flight)"]
        D --> H["ZfaHandler\n(terminal intent)"]
    end
    P -. "denial → Err, skips inner" .-> X["short-circuit"]
```

The table summarizes the distinguishing contract of each layer; the sections that follow expand on the verified mechanics.

| Layer | Holds state | Acts before `next` | Acts after `next` | Short-circuits? |
|---|---|---|---|---|
| `PolicyMiddleware` | No | Calls `decide`; returns `Err` on denial | — | Yes, on denial |
| `RetryMiddleware` | No | `throwIfDone` checkpoint per attempt | Inspects `Ok`/`Err`, re-runs on retryable | No (bounded loop) |
| `TelemetryMiddleware` | No | Emits `'start'` | Emits `'ok'` or `'error'` | No (pure observer) |
| `DedupeMiddleware` | Yes (in-flight map) | Keys on digest, reuses in-flight future | Removes key on settle | Yes, coalesces duplicate |

Sources: [zfa_middlewares.dart](../../../../lib/src/pipeline/zfa_middlewares.dart#L38-L182), [zfa_middleware.dart](../../../../lib/src/pipeline/zfa_middleware.dart#L48-L102)

## The Dedupe Key: `intentDigest`
Dedupe needs a stable string key per intent, and `intentDigest` is the default keyer the layer uses. Because `ZorphyIntentBase` is a bare marker with no fields of its own, the digest combines the intent's `toString` with its `hashCode`: `'${intent.toString()}@${intent.hashCode}'`, and a `null` intent digests to the literal `'null'`. This design deliberately favors the safe failure direction. A value type that gives its instances a value-based `toString` **and** `hashCode` collapses value-equal intents, while a type that overrides neither keys each instance by identity and is therefore never *wrongly* coalesced — a missed collapse merely runs the handler twice, whereas a wrong one would drop a semantically-distinct intent.
Sources: [zfa_middlewares.dart](../../../../lib/src/pipeline/zfa_middlewares.dart#L8-L20)

The tests pin both branches of this contract: two `const` value intents with equal fields share a digest, while two distinct instances of a `toString`-less intent produce different digests because only the identity hash separates them.
Sources: [zfa_middlewares_test.dart](../../../../test/unit/pipeline/zfa_middlewares_test.dart#L40-L67)

## PolicyMiddleware: The Guard
`PolicyMiddleware` is a stateless gate that denies an intent before the onion runs. Its single field, `decide`, inspects the intent and the ambient `ZfaContext` and returns the typed `AppFailure` to short-circuit with, or `null` to allow the call to proceed. When `decide` returns a denial, the middleware returns an `Err` carrying that failure and never calls `next`, so the inner layers are skipped exactly as any short-circuiting layer would. The contract is strict about `decide`: it is called synchronously and **must not throw** — a raw, non-`AppFailure` throw would escape `ZfaPipeline.run`'s `on AppFailure` boundary as a raw exception and break the typed-failures-only rule.
Sources: [zfa_middlewares.dart](../../../../lib/src/pipeline/zfa_middlewares.dart#L22-L56)

The behavioral guarantee is verified from both sides: a denial yields `Err(denial)` with the inner handler never invoked (`calls == 0`), and an allow (`decide` returns `null`) delegates straight to the inner layer.
Sources: [zfa_middlewares_test.dart](../../../../test/unit/pipeline/zfa_middlewares_test.dart#L69-L107)

## RetryMiddleware: The Re-driver
`RetryMiddleware` re-runs `next` only on retryable failures, bounded by `maxAttempts` (the total number of calls, first included, default `3`). Its loop calls the cooperative checkpoint `context.throwIfDone()` before every attempt, so a cancelled, past-deadline, or out-of-budget context unwinds with its typed failure instead of firing another attempt. An `Ok` returns immediately; an `Err` is retried **only** when `failure.isRetryable` is true, and a non-retryable failure returns at once. When the budget is spent, the last failure is returned. The constructor rejects a `maxAttempts` below `1`, because a budget that refuses even the first attempt is a wiring mistake rather than a silent no-op.
Sources: [zfa_middlewares.dart](../../../../lib/src/pipeline/zfa_middlewares.dart#L58-L110), [zfa_context.dart](../../../../lib/src/context/zfa_context.dart#L76-L87)

Retryability is not a runtime guess — it is a fixed per-variant constant baked into each `AppFailure` factory, deliberately not a constructor parameter, so a variant's retryability cannot be overridden. The table below maps every variant to its built-in classification, which is precisely what `RetryMiddleware` consults.

| Retryable (`isRetryable == true`) | Non-retryable (`isRetryable == false`) |
|---|---|
| `network`, `timeout`, `interrupted`, `conflict`, `storage` | `boundaryViolation`, `cancelled`, `notFound`, `policyDenied`, `unexpected` |

Sources: [app_failure.dart](../../../../lib/src/failure/app_failure.dart#L28-L31), [app_failure.dart](../../../../lib/src/failure/app_failure.dart#L149-L344)

The tests exercise all four paths: a non-positive budget throws `ArgumentError`; a non-retryable `notFound` runs the handler exactly once; a retryable `network` failure recovers on the second attempt; and a persistent `storage` failure exhausts a `maxAttempts: 2` budget after exactly two calls.
Sources: [zfa_middlewares_test.dart](../../../../test/unit/pipeline/zfa_middlewares_test.dart#L109-L196)

## TelemetryMiddleware: The Observer
`TelemetryMiddleware` is a pure tap that reports the outcome of every pass without altering it. It calls `onEvent` with `'start'` before `next` runs, then with `'ok'` when the inner layer produced an `Ok` or `'error'` when it produced an `Err`, always passing the ambient context. The layer returns the inner result unchanged and never rewrites it. A `null` `onEvent` — the default — makes the layer a no-op, so an un-instrumented pipeline pays only the indirection of the extra frame.
Sources: [zfa_middlewares.dart](../../../../lib/src/pipeline/zfa_middlewares.dart#L112-L138)

The tests confirm the exact event ordering — `['start', 'ok']` for success and `['start', 'error']` for failure — and that a `null` observer leaves the result untouched.
Sources: [zfa_middlewares_test.dart](../../../../test/unit/pipeline/zfa_middlewares_test.dart#L198-L255)

## DedupeMiddleware: The Coalescer
`DedupeMiddleware` collapses concurrent identical intents. It keys each pass on `intentDigest` of the intent, or on a supplied `digest` function, and stores the in-flight future in a map. While a call for a key is in flight, a second pass with the same key **coalesces onto that existing future** instead of running `next` again. The key is dropped once the call settles via `whenComplete`, so a later, sequential identical intent runs afresh — the guarantee is *in-flight* deduplication, not a permanent result cache. This is the one stateful built-in, but the map is mutated only on the synchronous path before the future settles, so two pipelines built from the same instance still coalesce by key.
Sources: [zfa_middlewares.dart](../../../../lib/src/pipeline/zfa_middlewares.dart#L140-L182)

One subtlety is handled explicitly: `whenComplete` returns a *new* future that re-throws the inner error, and if that derived future were discarded, a handler that throws (including a typed `AppFailure` from a `throwIfDone` checkpoint) would surface an unhandled exception at the isolate level in addition to the caller's `Err`. The layer therefore marks the derived future's errors handled with `.ignore()`, while the caller still holds the original future.
Sources: [zfa_middlewares.dart](../../../../lib/src/pipeline/zfa_middlewares.dart#L173-L181)

The tests cover the full matrix: two concurrent identical intents collapse to a single handler call and yield equal results; a settled call no longer dedupes and re-runs; distinct intents are not collapsed; a custom `digest` (keying on string length) collapses `'aa'` and `'bb'`; a throwing handler surfaces its `Err` with no unhandled async error; and a `toString`-less intent is not wrongly coalesced with a distinct instance.
Sources: [zfa_middlewares_test.dart](../../../../test/unit/pipeline/zfa_middlewares_test.dart#L257-L459)

## Composing the Layers
Because the onion is folded once per call from a frozen list, the order you pass to `ZfaPipeline` is the order of interception, outermost first. A common arrangement places `Telemetry` outermost for full-span observation, `Policy` next so denials are logged but still short-circuit before any retry work, `Retry` inside that to re-drive only the inner layers, and `Dedupe` innermost so only genuinely in-flight duplicates are collapsed at the handler boundary. Each layer's contract is independent, so reordering is safe as long as you respect the short-circuit semantics documented above.
Sources: [zfa_middleware.dart](../../../../lib/src/pipeline/zfa_middleware.dart#L48-L102), [zfa_middlewares.dart](../../../../lib/src/pipeline/zfa_middlewares.dart#L22-L182)

## Where to Go Next
Having mastered the four built-in layers, continue with [Read-Through Cache Policies and ZfaStoreCacheMiddleware](19-read-through-cache-policies-and-zfastorecachemiddleware.md) to see a stateful caching layer that composes with these, or move to [Event-Driven Choreography with ZfaReactionBus and Cycle Guards](20-event-driven-choreography-with-zfareactionbus-and-cycle-guards.md) for reactive coordination across pipelines. To revisit the onion mechanics these layers plug into, return to [Typed Middleware Onion: ZfaPipeline and ZfaMiddleware](17-typed-middleware-onion-zfapipeline-and-zfamiddleware.md).