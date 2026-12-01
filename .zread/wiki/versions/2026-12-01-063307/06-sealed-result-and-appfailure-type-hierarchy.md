Every operation in the Zuraffa kernel returns one of two closed, typed shapes: a **`Result`** that carries either a success value or a structured **`AppFailure`**. This page explains what those two types are, why they are `sealed`, how the ten failure variants differ, and how a raw exception is converted into a typed failure at a trust boundary. By the end you will be able to read a `Result<int, AppFailure>` signature, pattern-match its variants without a `default` arm, and predict whether a failure will be retried. This is foundational knowledge — nearly every other page in the catalog returns or consumes these types.

Sources: [result.dart](../../../../lib/src/failure/result.dart#L1-L42), [app_failure.dart](../../../../lib/src/failure/app_failure.dart#L17-L45)

## Why a Closed Result Type
The kernel follows one non-negotiable rule above all others: **typed failures only**. A raw Dart exception must never cross a wire boundary or escape a use case; instead, every boundary converts the exception into an `AppFailure`, and callers branch on that value rather than catching thrown objects. `Result<T, F>` is the container that makes this the *default* path: instead of throwing and catching, a function returns `Result.ok(value)` or `Result.err(failure)`, and the caller uses `fold`, `map`, or a `switch` to decide what happens next. Because the type is `sealed`, the compiler knows every possible shape, so a `switch` over it is **exhaustive with zero default arms** — adding a new variant later becomes a compile error everywhere, not a silent runtime gap.

Sources: [AGENTS.md](../../../../AGENTS.md#L12-L12), [result.dart](../../../../lib/src/failure/result.dart#L6-L14)

## The Result Type: Ok and Err
`Result<T, F extends AppFailure>` is a `sealed` class with exactly two variants. **`Ok<T, F>`** wraps a success value of type `T`; **`Err<T, F>`** wraps a failure of type `F`. The crucial design choice is the bound `F extends AppFailure`: a `Result` can *only* ever carry a typed kernel failure, never a raw `Exception`. You construct one through the named factories `Result.ok(value)` and `Result.err(failure)`, both of which are `const`, so a result can be a compile-time constant. The diagram below shows the sealed hierarchy — two leaves, no others.

```mermaid
classDiagram
    class Result~T,F~ {
        <<sealed>>
        +map()
        +flatMap()
        +fold()
        +getOrElse()
        +toAsyncSlice()
    }
    class Ok~T,F~ {
        <<final>>
        +T value
    }
    class Err~T,F~ {
        <<final>>
        +F failure
    }
    Result <|-- Ok
    Result <|-- Err
```

Sources: [result.dart](../../../../lib/src/failure/result.dart#L12-L20), [result.dart](../../../../lib/src/failure/result.dart#L44-L49), [result.dart](../../../../lib/src/failure/result.dart#L81-L86)

### The Five Operations
`Result` exposes a small, fixed vocabulary of operations. **`map`** transforms the success value and leaves an `Err` untouched. **`flatMap`** chains a second fallible computation and **short-circuits** on `Err` — if the first result is a failure, the chained function is never called. **`fold`** collapses both shapes into a single value by supplying one callback for each side. **`getOrElse`** returns the success value or computes a fallback. **`toAsyncSlice`** bridges the result into the async data-loading lifecycle (covered later on this page). The table summarizes how each operation behaves on each variant.

| Operation | On `Ok(value)` | On `Err(failure)` |
|---|---|---|
| `map(transform)` | `Ok(transform(value))` | `Err(failure)` unchanged |
| `flatMap(transform)` | `transform(value)` | `Err(failure)` unchanged (short-circuit) |
| `fold(onOk, onErr)` | `onOk(value)` | `onErr(failure)` |
| `getOrElse(fallback)` | `value` | `fallback()` |
| `toAsyncSlice()` | `AsyncSliceReady(data: value)` | `AsyncSliceFailed(failure: failure)` |

Sources: [result.dart](../../../../lib/src/failure/result.dart#L22-L41), [result.dart](../../../../lib/src/failure/result.dart#L51-L68), [result.dart](../../../../lib/src/failure/result.dart#L88-L104)

Both variants also implement **value semantics**: two `Ok` instances are equal when their values are equal, two `Err` instances are equal when their failures are equal, and an `Ok` is never equal to an `Err`. Their `toString` renders the shape and payload (for example `Ok<int, AppFailure>(1)`), which makes logs and test failures readable. This means you can compare results directly with `==` in tests and deduplication logic without writing your own equality.

Sources: [result.dart](../../../../lib/src/failure/result.dart#L70-L78), [result.dart](../../../../lib/src/failure/result.dart#L106-L115), [result_test.dart](../../../../test/unit/result_test.dart#L73-L105)

## The AppFailure Type Hierarchy
`AppFailure` is a `sealed` union of **ten** variants, generated from a hand-written descriptor. Every variant shares four common fields — **`message`** (a human-readable description), **`traceId`** (an optional correlation id for tracing across services), **`isRetryable`** (whether the operation may be retried), and **`code`** (an optional machine-readable code). One variant, `BoundaryViolationFailure`, adds a **`violations`** list of `FieldViolation` objects describing exactly which fields failed decoding. You build a variant through a redirecting factory named after it — `AppFailure.network(...)`, `AppFailure.timeout(...)`, and so on — each of which targets the corresponding generated leaf class.

```mermaid
classDiagram
    class AppFailure {
        <<sealed>>
        +String message
        +String? traceId
        +bool isRetryable
        +String? code
    }
    class NetworkFailure
    class TimeoutFailure
    class BoundaryViolationFailure
    class CancelledFailure
    class InterruptedFailure
    class ConflictFailure
    class NotFoundFailure
    class PolicyDeniedFailure
    class StorageFailure
    class UnexpectedFailure
    AppFailure <|-- NetworkFailure
    AppFailure <|-- TimeoutFailure
    AppFailure <|-- BoundaryViolationFailure
    AppFailure <|-- CancelledFailure
    AppFailure <|-- InterruptedFailure
    AppFailure <|-- ConflictFailure
    AppFailure <|-- NotFoundFailure
    AppFailure <|-- PolicyDeniedFailure
    AppFailure <|-- StorageFailure
    AppFailure <|-- UnexpectedFailure
```

Sources: [app_failure.dart](../../../../lib/src/failure/app_failure.dart#L32-L116), [app_failure.zorphy.dart](../../../../lib/src/failure/app_failure.zorphy.dart#L14-L16), [app_failure.zorphy.dart](../../../../lib/src/failure/app_failure.zorphy.dart#L438-L457)

### The Ten Variants and Their Retryability
The single most important per-variant property is **`isRetryable`**. It is a *fixed constant* chosen by each factory — it is deliberately **not** a constructor parameter, so you cannot accidentally build a "non-retryable network failure" or an "retryable not-found." The table lists every variant, its meaning, and whether the operation may be retried.

| Variant | Meaning | Retryable |
|---|---|---|
| `NetworkFailure` | Transport / connectivity failure (offline, DNS, reset) | ✅ yes |
| `TimeoutFailure` | Operation exceeded its deadline | ✅ yes |
| `InterruptedFailure` | Operation was interrupted (worker torn down) | ✅ yes |
| `ConflictFailure` | State conflict (optimistic concurrency / duplicate) | ✅ yes |
| `StorageFailure` | Storage / persistence failure | ✅ yes |
| `BoundaryViolationFailure` | Decoding untrusted input produced field violations | ❌ no |
| `CancelledFailure` | Operation was cancelled by its caller | ❌ no |
| `NotFoundFailure` | Requested resource does not exist | ❌ no |
| `PolicyDeniedFailure` | A policy / permission denied the operation | ❌ no |
| `UnexpectedFailure` | Unexpected / unknown failure | ❌ no |

Sources: [app_failure.dart](../../../../lib/src/failure/app_failure.dart#L28-L31), [app_failure.zorphy.dart](../../../../lib/src/failure/app_failure.zorphy.dart#L17-L127)

### How Retryability Is Consumed
The retryability flag is not decorative — it is the exact gate the built-in **`RetryMiddleware`** reads. When a pipeline layer produces an `Err`, the middleware inspects `failure.isRetryable`: a retryable failure is re-attempted (up to `maxAttempts`, the first call included), while a non-retryable failure is returned immediately without wasting another attempt. This is why the flag is a fixed constant per variant: retry policy becomes a property of the *type* of failure, not a decision left to each call site. A cancelled or policy-denied operation therefore never triggers a pointless second attempt.

Sources: [zfa_middlewares.dart](../../../../lib/src/pipeline/zfa_middlewares.dart#L58-L69), [zfa_middlewares.dart](../../../../lib/src/pipeline/zfa_middlewares.dart#L96-L108)

## Normalizing Raw Errors with AppFailure.from
At every trust boundary, an arbitrary caught error is converted into a typed failure through the **`AppFailure.from(error, [stackTrace])`** factory. The mapping is **total and stable**, which means the same input always produces the same variant. An existing `AppFailure` is returned **unchanged** (the conversion is idempotent, so wrapping twice is safe). A `TimeoutException` becomes a retryable `TimeoutFailure`. Everything else — `FormatException`, `StateError`, or any unknown object — becomes a non-retryable `UnexpectedFailure` carrying the error text. The original error and its `StackTrace` are emitted to a structured logger so the throw-site trace is preserved for root-cause analysis, even though the normalized failure that travels across the wire carries only the message string.

| Input to `AppFailure.from` | Resulting variant | Retryable |
|---|---|---|
| An existing `AppFailure` | The same instance (idempotent) | unchanged |
| `TimeoutException` | `TimeoutFailure` | ✅ yes |
| `FormatException` | `UnexpectedFailure` | ❌ no |
| `StateError` | `UnexpectedFailure` | ❌ no |
| Any other error / exception | `UnexpectedFailure` | ❌ no |

Sources: [app_failure.dart](../../../../lib/src/failure/app_failure.dart#L118-L145), [app_failure.zorphy.dart](../../../../lib/src/failure/app_failure.zorphy.dart#L129-L141), [app_failure_test.dart](../../../../test/unit/app_failure_test.dart#L54-L103)

## The Descriptor and Generated Split
Beginners will notice two parallel sets of names in the source: the hand-written, `$`-prefixed descriptors (`$AppFailure`, `$NetworkFailure`, …) and the clean public classes (`AppFailure`, `NetworkFailure`, …). The `$`-prefixed classes are the **descriptor layer** the kernel author writes by hand; the code generator (`zorphy`) consumes them and emits the public `sealed class AppFailure` together with the ten `final class …Failure extends AppFailure` leaves in the `.zorphy.dart` part file. You should almost always use the *public* names in application code — the `$`-prefixed forms exist so the kernel can be regenerated deterministically and are mainly relevant when you extend the kernel itself.

Sources: [app_failure.dart](../../../../lib/src/failure/app_failure.dart#L8-L8), [app_failure.dart](../../../../lib/src/failure/app_failure.dart#L147-L165), [app_failure.zorphy.dart](../../../../lib/src/failure/app_failure.zorphy.dart#L14-L14), [app_failure.zorphy.dart](../../../../lib/src/failure/app_failure.zorphy.dart#L438-L444)

## Crossing the Wire Safely
Because failures travel between services, each variant knows how to serialize itself with **`toWire()`** and read itself back with **`fromWire()`** (with `toJson`/`fromJson` as thin wrappers). Encoding tags the payload with a `kind` discriminator such as `'network_failure'`, and the union-level `fromWire` dispatches on that tag to the correct leaf decoder. Decoding is **defensive**: a malformed payload never leaks a raw `TypeError` or `CastError`. Instead it returns a `BoundaryErr` carrying a list of `FieldViolation` objects that name the offending field, its expected type, and the actual value found. In `strict` mode, unknown keys are also reported as violations, so unexpected fields are caught rather than silently ignored.

Sources: [app_failure.zorphy.dart](../../../../lib/src/failure/app_failure.zorphy.dart#L147-L216), [app_failure.zorphy.dart](../../../../lib/src/failure/app_failure.zorphy.dart#L479-L575), [app_failure.zorphy.dart](../../../../lib/src/failure/app_failure.zorphy.dart#L301-L332)

## Bridging a Result into AsyncSlice
A `Result` is often the final step of an async load, and the kernel connects the two with **`toAsyncSlice()`**. An `Ok` becomes an `AsyncSliceReady` carrying the value (not refreshing); an `Err` becomes an `AsyncSliceFailed` carrying the failure. One subtlety worth understanding: the bridge **widens** the specific failure subtype `F` to the base `AppFailure` at the type level, because `AsyncSliceFailed.failure` is typed `AppFailure`. The runtime object keeps its concrete type, so a `switch` over the failure still matches every specific variant. `toAsyncSlice` never produces `AsyncSliceIdle` or `AsyncSliceLoading` — those two states exist for the surrounding data-loading lifecycle, not for a completed result.

```mermaid
flowchart LR
    A["Result.ok(value)"] -->|toAsyncSlice| B["AsyncSliceReady(data)"]
    C["Result.err(failure)"] -->|toAsyncSlice| D["AsyncSliceFailed(failure)"]
```

Sources: [result.dart](../../../../lib/src/failure/result.dart#L34-L41), [result.dart](../../../../lib/src/failure/result.dart#L66-L68), [result.dart](../../../../lib/src/failure/result.dart#L103-L104), [async_slice.dart](../../../../lib/src/state/async_slice.dart#L25-L57)

## Where These Types Show Up
`Result` and `AppFailure` are part of the kernel's pinned **public surface** — the allowlist in `lib/zuraffa_core.dart` that a release test guards, so exporting them (and every failure variant) is a deliberate, tested act. They are also the return type that flows through the middleware pipeline (`Future<Result<O, AppFailure>>`), the value a use case's cooperative checkpoint unwinds with when a context is cancelled, and the payload a fault-injecting store adapter injects. In short, these two sealed types are the connective tissue of the whole runtime: master them here and the rest of the catalog reads naturally.

Sources: [zuraffa_core.dart](../../../../lib/zuraffa_core.dart#L15-L16), [public_surface_test.dart](../../../../test/release/public_surface_test.dart#L13-L43), [zfa_usecase.dart](../../../../lib/src/usecase/zfa_usecase.dart#L15-L19)

## Next Steps
Now that you understand the closed result and failure types, follow the execution-context path to see how the ambient scope decides *when* a failure is produced: continue with [Hierarchical ZfaContext and Cooperative Checkpoints](07-hierarchical-zfacontext-and-cooperative-checkpoints.md) and [CancellationToken Trees and Monotonic CostBudget Tracking](08-cancellationtoken-trees-and-monotonic-costbudget-tracking.md). To see `Result` and `AppFailure` in action as return types, jump ahead to [Use Case Templates: Sync, Async, Stream, and Background](09-use-case-templates-sync-async-stream-and-background.md) and [Typed Middleware Onion: ZfaPipeline and ZfaMiddleware](17-typed-middleware-onion-zfapipeline-and-zfamiddleware.md). For the async lifecycle that `toAsyncSlice` feeds into, read [PatchDraft Composition and AsyncSlice Wire Codecs](11-patchdraft-composition-and-asyncslice-wire-codecs.md).