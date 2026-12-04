The typed onion described in [The Typed Middleware Onion and Deterministic Composition](21-the-typed-middleware-onion-and-deterministic-composition) ships with four ready-made layers, all defined in a single hand-written file and re-exported from the package root under the ZFC-007 contract. Each is an `@immutable` `ZfaMiddleware<I, O>` that wraps a `ZfaNext` continuation and occupies a distinct structural role: **PolicyMiddleware** guards, **RetryMiddleware** re-drives, **TelemetryMiddleware** observes, and **DedupeMiddleware** collapses. This page pins the exact contract of each — what runs before and after `next`, what state is held, and which failure semantics are honored — so you can compose them without guessing at edge behavior. The onion mechanics themselves (the fold order, the unmodifiable middleware list, the typed catch boundary) are covered on the pipeline page and are only referenced here where a layer depends on them.

Sources: [zfa_middlewares.dart](lib/src/pipeline/zfa_middlewares.dart#L1-L20), [zuraffa_core.dart](lib/zuraffa_core.dart#L19-L21)

## The Four Layers at a Glance

Before the per-layer detail, it helps to see the layers positioned around the terminal handler. `ZfaPipeline.run` folds the frozen list in declaration order with the **first middleware outermost** — entered first, exited last — so the diagram below reads as one pass of the onion.

```mermaid
flowchart LR
    P["PolicyMiddleware<br/>guard · may short-circuit"] --> R["RetryMiddleware<br/>re-drives next"]
    R --> T["TelemetryMiddleware<br/>observer · start/ok/error"]
    T --> D["DedupeMiddleware<br/>coalesces in-flight"]
    D --> H["ZfaHandler<br/>terminal step"]
    P -. "denial → Err, inner skipped" .-> X["short-circuit"]
```

The distinguishing axes are state, position relative to `next`, and whether the layer can end the pass early.

| Layer | Holds state | Before `next` | After `next` | Short-circuits? | Construction |
|---|---|---|---|---|---|
| `PolicyMiddleware` | No | Calls `decide(input, context)` | — | Yes, on a non-`null` denial | `const` |
| `RetryMiddleware` | No | `context.throwIfDone()` per attempt | Inspects `Ok`/`Err`, re-runs on retryable | No — bounded loop | Validating (rejects `maxAttempts < 1`) |
| `TelemetryMiddleware` | No | Emits `'start'` | Emits `'ok'` or `'error'` | No — pure observer | `const` (no-op when `onEvent` is `null`) |
| `DedupeMiddleware` | Yes — in-flight map | Keys on digest, reuses an in-flight future | Removes the key on settle | Yes — coalesces a duplicate | Defaulting (`digest` defaults to `intentDigest`) |

Sources: [zfa_middlewares.dart](lib/src/pipeline/zfa_middlewares.dart#L38-L182), [zfa_middleware.dart](lib/src/pipeline/zfa_middleware.dart#L48-L102)

## The Dedupe Key: `intentDigest`

Dedupe needs a stable string per intent, and the top-level `intentDigest` function is the default keyer. Because `ZorphyIntentBase` is a bare marker with no fields of its own, the digest combines the intent's `toString` with its `hashCode` — `'${intent.toString()}@${intent.hashCode}'` — and a `null` intent digests to the literal `'null'`. The asymmetry is deliberate and biased toward the safe direction: a value type that supplies both a value-based `toString` **and** `hashCode` collapses value-equal intents, while a type overriding neither keys each instance by identity and is therefore never *wrongly* coalesced. A missed collapse only runs the handler twice; a wrong one drops a semantically distinct intent.

Sources: [zfa_middlewares.dart](lib/src/pipeline/zfa_middlewares.dart#L8-L20)

Generated intents do not have to rely on that fallback. A `@ZorphyIntent` class emits an `intentDigest()` method that computes a **field-based** canonical digest from the intent name and its wire fields, which is the stronger key: two separately constructed instances with equal fields share a digest regardless of identity. Inject it explicitly when you want field semantics rather than the conservative default.

```dart
// Fallback key: toString + identity hash (safe, never wrongly coalesces).
DedupeMiddleware<LoadPriceIntent, double>()

// Field-based key: the generated canonical digest of the intent's meaning.
DedupeMiddleware<LoadPriceIntent, double>(
  digest: (intent) => intent.intentDigest(),
)
```

The same canonical digest is the one the write-ahead journal stamps on each record, so a dedupe key and a WAL record identity can be made to agree by construction — `ZfaWalJournal` also defaults its `digest` to `intentDigest` and accepts an injected function.

Sources: [load_price_intent.g.dart](example/lib/load_price_intent.g.dart#L112-L113), [zfa_wal_journal.dart](lib/src/wal/zfa_wal_journal.dart#L80-L87)

## PolicyMiddleware: The Guard

`PolicyMiddleware` is a stateless gate whose single field, `decide`, inspects the intent plus the ambient `ZfaContext` and returns the typed `AppFailure` to short-circuit with, or `null` to allow the pass to continue. A non-`null` return becomes `Err(denial)` and `next` is never called, so every inner layer is skipped exactly as the onion's short-circuit rule prescribes. Because the decision is injected at construction and the layer holds nothing else, the gate is deterministic and rewiring it means building a new pipeline.

Sources: [zfa_middlewares.dart](lib/src/pipeline/zfa_middlewares.dart#L22-L56)

The contract on `decide` is strict: it is invoked **synchronously and must not throw**. `ZfaPipeline.run` converts only a thrown `AppFailure` into an `Err`; a raw, non-`AppFailure` throw from `decide` escapes that boundary as a raw exception and breaks the typed-failures-only rule. Return a denial value — do not raise one.

Sources: [zfa_middlewares.dart](lib/src/pipeline/zfa_middlewares.dart#L34-L37), [zfa_middleware.dart](lib/src/pipeline/zfa_middleware.dart#L97-L101)

Both branches are pinned by tests: a denial yields `Err(denial)` with the inner handler never invoked (`calls == 0`), and `decide` returning `null` delegates straight through to the handler's result.

Sources: [zfa_middlewares_test.dart](test/unit/pipeline/zfa_middlewares_test.dart#L69-L107)

## RetryMiddleware: The Re-driver

`RetryMiddleware` re-runs `next` only on retryable failures, bounded by `maxAttempts` — the **total** number of calls, the first included, defaulting to `3`. An `Ok` returns immediately; an `Err` is retried only when `failure.isRetryable` is true; a non-retryable failure returns at once, so the layer never re-runs an operation that cannot succeed on a second attempt. When the budget is spent, the last failure is returned unchanged.

Sources: [zfa_middlewares.dart](lib/src/pipeline/zfa_middlewares.dart#L58-L110)

Retryability is not a runtime guess. `isRetryable` is a fixed per-variant constant chosen by each `AppFailure` factory and deliberately **not** a constructor parameter, so a variant's classification cannot be overridden at a call site. That makes the retry gate a pure function of the failure's variant.

| Retryable (`isRetryable == true`) | Non-retryable (`isRetryable == false`) |
|---|---|
| `network`, `timeout`, `interrupted`, `conflict`, `storage` | `boundaryViolation`, `cancelled`, `notFound`, `policyDenied`, `unexpected` |

Sources: [app_failure.dart](lib/src/failure/app_failure.dart#L28-L31), [app_failure.zorphy.dart](lib/src/failure/app_failure.zorphy.dart#L17-L127)

The loop is also cancellation-aware: `context.throwIfDone()` runs **before every attempt**, so a cancelled, past-deadline, or out-of-budget context unwinds with its typed failure instead of firing another attempt. That thrown `AppFailure` is what `ZfaPipeline.run`'s typed catch converts into the returned `Err`. A `maxAttempts` below `1` is rejected in the constructor with an `ArgumentError`, because a budget that refuses even the first attempt is a wiring mistake rather than a silent no-op.

Sources: [zfa_middlewares.dart](lib/src/pipeline/zfa_middlewares.dart#L77-L85), [zfa_context.dart](lib/src/context/zfa_context.dart#L74-L87)

Four behaviors are exercised end to end: a non-positive budget throws; a non-retryable `notFound` runs the handler exactly once; a retryable `network` failure recovers on the second attempt; and a persistent `storage` failure exhausts a `maxAttempts: 2` budget after exactly two calls.

Sources: [zfa_middlewares_test.dart](test/unit/pipeline/zfa_middlewares_test.dart#L109-L196)

## TelemetryMiddleware: The Observer

`TelemetryMiddleware` is a pure tap. It calls `onEvent` with `'start'` before `next` runs, then with `'ok'` when the inner layer produced an `Ok` or `'error'` when it produced an `Err`, always passing the ambient context alongside the event name. The inner result is returned unchanged — the layer never rewrites it — so moving the tap around the onion changes only *what it observes*, not the outcome. A `null` `onEvent`, the default, makes the layer a no-op that costs only the extra frame.

Sources: [zfa_middlewares.dart](lib/src/pipeline/zfa_middlewares.dart#L112-L138)

The event vocabulary is exactly three strings, which keeps the tap trivially forwardable to any sink (a list, a span, a metric counter) without a coupling to a telemetry framework. Tests pin the `'start'` → `'ok'` sequence for a success, `'start'` → `'error'` for an `Err` with the original failure preserved by identity, and the `null`-observer no-op.

Sources: [zfa_middlewares_test.dart](test/unit/pipeline/zfa_middlewares_test.dart#L198-L255)

## DedupeMiddleware: The Coalescer

`DedupeMiddleware` collapses **concurrent** identical intents. It keys a pass on the digest, and while a call for that key is in flight, a second pass with the same key returns the *same in-flight future* instead of running `next` again. The key is removed when the call settles, so a later, sequential identical intent runs afresh: the guarantee is in-flight deduplication, **not** a permanent result cache.

```mermaid
stateDiagram-v2
    [*] --> Keyed: pass arrives, digest computed
    Keyed --> InFlight: no entry for key → next() called, stored
    Keyed --> Coalesced: entry exists → existing future returned
    InFlight --> [*]: future settles → key removed
    Coalesced --> [*]: shares the in-flight outcome
    note right of InFlight
        key removed on settle,
        so a later identical intent re-runs
    end note
```

Sources: [zfa_middlewares.dart](lib/src/pipeline/zfa_middlewares.dart#L140-L182)

Two implementation details are load-bearing. First, the layer is the only stateful one of the four: it holds the in-flight map, mutated only on the synchronous path before the future settles, which is what lets two pipelines built from the same instance still coalesce by key. Second, the cleanup future returned by `whenComplete` is a *new* future that re-throws the inner error; discarding it would surface an unhandled isolate-level exception for a throwing handler on top of the caller's `Err`, so the derived future's errors are explicitly marked handled with `.ignore()` while the caller keeps the original.

Sources: [zfa_middlewares.dart](lib/src/pipeline/zfa_middlewares.dart#L149-L179)

The suite pins the full matrix: concurrent identical intents collapse into one handler call with both callers receiving the same result; a settled call no longer dedupes; distinct intents are never collapsed; a custom `digest` function keys as instructed; a throwing handler surfaces its `Err` with no unhandled async error; and two distinct `toString`-less instances stay apart.

Sources: [zfa_middlewares_test.dart](test/unit/pipeline/zfa_middlewares_test.dart#L257-L459)

## Composing the Four

Because each layer's contract is orthogonal, ordering is a design decision with predictable consequences. The matrix below assumes the layers appear in the pipeline's middleware list in the order stated (leftmost = outermost).

| Composition | Consequence |
|---|---|
| `Policy` outside `Retry` | A denial is returned before any attempt; the retry loop never runs. |
| `Policy` inside `Retry` | The denial reaches the retry layer as an `Err` — and since `policyDenied` is non-retryable, it is returned at once rather than re-attempted. |
| `Telemetry` outside `Retry` | One `'start'`, then `'ok'`/`'error'` for the *final* outcome of the whole retry sequence. |
| `Telemetry` inside `Retry` | A `'start'` per attempt, so the event count reveals how many attempts were made. |
| `Dedupe` outside `Retry` | Concurrent identical intents collapse onto one in-flight chain, so the retries inside it are shared by every collapsed caller. |
| `Dedupe` inside `Retry` | Each retry attempt re-enters the dedupe layer; the collapsed window is per attempt, not per pass. |

Sources: [zfa_middlewares.dart](lib/src/pipeline/zfa_middlewares.dart#L46-L181), [app_failure.zorphy.dart](lib/src/failure/app_failure.zorphy.dart#L96-L105)

A working composition from the self-checking example wires a recording layer, a telemetry tap, and a two-attempt retry around one handler, then exercises a policy pipeline whose denial comes back as a `PolicyDeniedFailure` with the handler never entered.

```dart
final pipeline = ZfaPipeline<LoadPriceIntent, double>(
  middlewares: <ZfaMiddleware<LoadPriceIntent, double>>[
    RecordingMiddleware(trace),
    TelemetryMiddleware<LoadPriceIntent, double>(
      onEvent: (event, _) => trace.add('telemetry:$event'),
    ),
    RetryMiddleware<LoadPriceIntent, double>(maxAttempts: 2),
  ],
);

final result = await pipeline.run(
  LoadPriceIntent(sku: 'SKU-1'),
  ZfaContext.root(),
  handler: loadPrice,
);
```

Sources: [zuraffa_core_example.dart](example/bin/zuraffa_core_example.dart#L675-L733), [README.md](README.md#L277-L300)

## What Is Guaranteed, and by What

All four layers are part of the pinned public surface: a release test constructs each one, asserts it satisfies `ZfaMiddleware<I, O>`, and checks `intentDigest` returns a `String`. The file lives inside the mutation scope, so the behaviors documented above are not merely asserted — they are the properties the mutation gate tries to break.

Sources: [public_surface_test.dart](test/release/public_surface_test.dart#L103-L113), [mutation-scope.xml](mutation-scope.xml#L34-L36)

A practical boundary reminder when adapting use cases: a use case *throws* on failure while a handler must *return* a `Result`, so the conversion happens in one place at the handler adapter — the pattern the README shows — rather than inside a layer.

Sources: [README.md](README.md#L290-L300)

## Where to Go Next

The layer immediately adjacent in the catalog is the stateful cache layer, which follows the same in-flight discipline as dedupe: [Read-Through Cache Policies and the Store Cache Layer](23-read-through-cache-policies-and-the-store-cache-layer). For choreography that reacts to events rather than wrapping a single call, continue to [Event-Driven Reactions with the Bus, Depth and Cycle Guards](24-event-driven-reactions-with-the-bus-depth-and-cycle-guards). If the retry gate raised questions about failure classification, the authoritative variant list is in [The Sealed Result Union and the AppFailure Variant Hierarchy](8-the-sealed-result-union-and-the-appfailure-variant-hierarchy), and the checkpoint that `RetryMiddleware` calls before each attempt is detailed in [Hierarchical ZfaContext and Cooperative Cancellation Checkpoints](9-hierarchical-zfacontext-and-cooperative-cancellation-checkpoints).