Every fallible operation in the Zuraffa kernel speaks one language: a `Result<T, F extends AppFailure>` that is either an `Ok` carrying a value or an `Err` carrying a typed failure. There is no third shape, no raw exception, and no default arm. This page dissects that closed union and the ten-variant `AppFailure` hierarchy beneath it — how the two are declared, how the generated half relates to the hand-written `$`-prefixed descriptors, how a raw error is normalized at a boundary, and what the kernel's proof gates demand of both.

Sources: [result.dart](lib/src/failure/result.dart#L6-L42), [app_failure.dart](lib/src/failure/app_failure.dart#L17-L34)

## Two Sealed Unions, One Contract

The failure surface is built from **two sealed unions stacked by a generic bound**. `Result<T, F extends AppFailure>` is the outer union: the bound on `F` is what makes it impossible for a result to carry anything that is not a kernel failure. `AppFailure` is the inner union: ten leaf variants, each a `final` value class. Because both are sealed, a `switch` over either one is exhaustive by construction, and the analyzer rejects a new variant that no caller handles.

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
    class AppFailure {
      <<sealed>>
      +String message
      +String? traceId
      +bool isRetryable
      +String? code
    }
    Result <|-- Ok
    Result <|-- Err
    Err ..> AppFailure : carries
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

The declaration order matters for reading the generated code. The hand-written source declares an `abstract class $AppFailure` under `@ZorphyUnion()`, plus one hand-written `@ZorphyValue()` leaf per variant, all `$`-prefixed; the generator emits a `part` that declares the public `sealed class AppFailure` and the public `final class <Variant>` leaves that `extend AppFailure`. The `$` prefix is the seam marker: it keeps the descriptor types out of the public allowlist while the generated types become the surface consumers actually name.

Sources: [app_failure.dart](lib/src/failure/app_failure.dart#L32-L45), [app_failure.zorphy.dart](lib/src/failure/app_failure.zorphy.dart#L1-L20), [app_failure.zorphy.dart](lib/src/failure/app_failure.zorphy.dart#L414-L420)

## Result: the Shape of a Fallible Computation

`Result` is not a data holder with helper methods bolted on; it is an **algebra with exactly five operations**, each declared abstractly on the union and implemented once per shape. That structure is what lets a caller transform a success without ever unwrapping a failure, and it is why the union has no `isOk` flag or `valueOrNull` escape hatch in the kernel's own source — callers either fold, chain, or pattern-match.

| Operation | Signature | `Ok` behaviour | `Err` behaviour |
|---|---|---|---|
| `map` | `Result<R,F> map(R Function(T))` | applies the transform, re-wraps as `Ok` | returns `Err` with the same failure |
| `flatMap` | `Result<R,F> flatMap(Result<R,F> Function(T))` | returns the transform's result verbatim | short-circuits with the same `Err` |
| `fold` | `R fold(R Function(T), R Function(F))` | calls `onOk(value)` | calls `onErr(failure)` |
| `getOrElse` | `T getOrElse(T Function())` | returns the value, fallback never runs | returns `fallback()` |
| `toAsyncSlice` | `AsyncSlice<T> toAsyncSlice()` | `AsyncSliceReady(data: value, isRefreshing: false)` | `AsyncSliceFailed(failure: failure)` |

Two factories lift values into the union — `Result.ok(value)` and `Result.err(failure)` — and both are `const`, so a failure constant can be a compile-time value. The `flatMap` implementation on `Ok` is literally `transform(value)`, which is the whole short-circuiting story: an `Err` never invokes the transform at all, so a chain of fallible steps stops at the first failure without any control-flow flag.

Sources: [result.dart](lib/src/failure/result.dart#L13-L42), [result.dart](lib/src/failure/result.dart#L51-L68), [result.dart](lib/src/failure/result.dart#L88-L104)

## Ok and Err: Value Semantics, Not Identity

Both shapes are `@immutable final class` with hand-written `==`, `hashCode`, and `toString`. Equality is **structural on the carried payload only**: two `Ok`s are equal when their values are equal, two `Err`s when their failures are equal, and an `Ok` is never equal to an `Err` even if the payload would compare equal — the `is Ok<T, F>` / `is Err<T, F>` type test in the operator enforces the shape distinction. `hashCode` delegates to the payload, and `toString` renders the shape with its type arguments, e.g. `Ok<int, AppFailure>(1)`.

This matters because failures and results are stored, compared, and cached as values throughout the kernel — a retry layer compares results, a cache remembers them, a store returns them — and none of those sites may depend on reference identity.

Sources: [result.dart](lib/src/failure/result.dart#L70-L78), [result.dart](lib/src/failure/result.dart#L106-L115), [result_test.dart](test/unit/result_test.dart#L73-L105)

## Bridging to the Async Slice

`toAsyncSlice` is the single seam between the synchronous failure algebra and the asynchronous state lifecycle. An `Ok` becomes an `AsyncSliceReady` with `isRefreshing: false`; an `Err` becomes an `AsyncSliceFailed` carrying the failure object itself (the same instance, not a copy). The bridge never produces `AsyncSliceIdle` or `AsyncSliceLoading` — those two exist for the loading states that *surround* a result, which is why the controller sets `AsyncSliceLoading` before it awaits and only then stores the ready or failed slice.

One type-level subtlety is worth naming: `AsyncSliceFailed.failure` is typed `AppFailure`, so bridging **widens** the specific `F` to the union root. The runtime object keeps its concrete variant, so a `switch` over the failure still matches every case; only the static type is broader.

Sources: [result.dart](lib/src/failure/result.dart#L34-L41), [result.dart](lib/src/failure/result.dart#L66-L68), [async_slice.dart](lib/src/state/async_slice.dart#L25-L57), [result_test.dart](test/unit/result_test.dart#L131-L144)

## AppFailure: Ten Variants and a Fixed Retryability Bit

Every variant carries the same four fields — `message`, `traceId`, `isRetryable`, `code` — and exactly one variant adds a payload: `BoundaryViolationFailure.violations`, a `List<FieldViolation>` of RFC 6901 paths. `isRetryable` is deliberately **not a factory parameter**; each variant's value is a constant chosen by its factory, so retryability is a property of the failure *kind* and cannot be forged at a call site.

| Variant | Wire tag | `isRetryable` | Typical producer |
|---|---|---|---|
| `NetworkFailure` | `network_failure` | `true` | transport / connectivity faults |
| `TimeoutFailure` | `timeout_failure` | `true` | deadline exceeded, `TimeoutException` |
| `BoundaryViolationFailure` | `boundary_violation_failure` | `false` | untrusted input decoding |
| `CancelledFailure` | `cancelled_failure` | `false` | cooperative cancellation checkpoint |
| `InterruptedFailure` | `interrupted_failure` | `true` | worker teardown, backpressure overflow |
| `ConflictFailure` | `conflict_failure` | `true` | optimistic concurrency, three-way merge |
| `NotFoundFailure` | `not_found_failure` | `false` | missing resource, missing WAL record |
| `PolicyDeniedFailure` | `policy_denied_failure` | `false` | policy gate, exhausted cost budget |
| `StorageFailure` | `storage_failure` | `true` | persistence adapter faults |
| `UnexpectedFailure` | `unexpected_failure` | `false` | any unrecognized raw error |

Five of the ten are retryable, and the split is not decorative: the retry layer's entire decision is one read of `failure.isRetryable`, so the table above *is* the retry policy of the kernel. Note that `ConflictFailure` is retryable while `NotFoundFailure` is not — a conflict may resolve on a second attempt, a missing resource will not.

Sources: [app_failure.dart](lib/src/failure/app_failure.dart#L36-L116), [app_failure.dart](lib/src/failure/app_failure.dart#L147-L207), [app_failure.zorphy.dart](lib/src/failure/app_failure.zorphy.dart#L17-L127)

## Construction: Root Factories and the Trusted Leaf Constructors

Consumers build failures through the generated redirecting factories on the union root — `AppFailure.network(message: …)`, `AppFailure.timeout(message: …)`, and so on. Each one forwards to the corresponding leaf's `fromTrusted` constructor with `isRetryable` already fixed, which is the mechanism that makes the bit unforgeable through the public path. The leaves are `final class <Variant> extends AppFailure` with `const <Variant>.fromTrusted({…})`, value equality over all declared fields, `Object.hashAll` in declaration order, and a `toString` that names the type and every field.

The hand-written `$`-prefixed leaves exist so the descriptors are available to the generator and to tests without occupying the public surface; the wire matrix test constructs them directly to pin field order and defaults.

Sources: [app_failure.zorphy.dart](lib/src/failure/app_failure.zorphy.dart#L21-L26), [app_failure.zorphy.dart](lib/src/failure/app_failure.zorphy.dart#L438-L453), [app_failure.dart](lib/src/failure/app_failure.dart#L147-L165), [app_failure_test.dart](test/unit/app_failure_test.dart#L153-L229)

## Normalization at the Boundary: `AppFailure.from`

`AppFailure.from(error, [stackTrace])` is the kernel's **only** normalization point, and its contract is total and stable: an existing `AppFailure` is returned unchanged (idempotent, and it logs nothing), a `TimeoutException` becomes a retryable `TimeoutFailure`, and everything else — `FormatException`, `StateError`, a stray `Exception` — becomes a non-retryable `UnexpectedFailure` carrying `error.toString()` as the message. The raw exception object never travels onward; the original `error` and its `StackTrace` are emitted as a single structured `WARNING` record on the `zuraffa_core.failure` logger, which is the only place the throw-site link survives.

The ordering of the early return is load-bearing: the `error is AppFailure` check must precede the log call, because an already-typed failure crossing a boundary twice is not a normalization event and must not produce a record. Both properties are pinned by dedicated tests rather than assumed.

Sources: [app_failure.dart](lib/src/failure/app_failure.dart#L10-L15), [app_failure.dart](lib/src/failure/app_failure.dart#L118-L144), [app_failure_test.dart](test/unit/app_failure_test.dart#L105-L151)

## Exhaustiveness as a Compile-Time Guarantee

The payoff of sealing is a `switch` with **zero default arms** that fails to compile when a variant is added and unhandled. The kernel's own test suite uses this as a structural assertion: a single expression maps all ten variants to distinct descriptions, and adding an eleventh variant breaks the build instead of silently falling into a wildcard.

```dart
String describe(AppFailure failure) => switch (failure) {
  NetworkFailure(:final message) => 'network:$message',
  TimeoutFailure(:final message) => 'timeout:$message',
  BoundaryViolationFailure(:final violations) => 'boundary:${violations.length}',
  CancelledFailure(:final message) => 'cancelled:$message',
  InterruptedFailure(:final message) => 'interrupted:$message',
  ConflictFailure(:final message) => 'conflict:$message',
  NotFoundFailure(:final message) => 'notfound:$message',
  PolicyDeniedFailure(:final message) => 'policy:$message',
  StorageFailure(:final message) => 'storage:$message',
  UnexpectedFailure(:final message) => 'unexpected:$message',
};
```

The generated part also ships two convenience dispatchers over the same closed set — `when`, which requires a callback per variant, and `maybeWhen`, which takes nullable callbacks plus a mandatory `orElse`. Both are thin wrappers over the same exhaustive switch; the pattern-match form remains the canonical one because it is what the analyzer checks.

Sources: [app_failure_test.dart](test/unit/app_failure_test.dart#L7-L21), [app_failure_test.dart](test/unit/app_failure_test.dart#L231-L254), [app_failure.zorphy.dart](lib/src/failure/app_failure.zorphy.dart#L4523-L4548)

## Wire Capability: Tags, Lenses, Depth and Seeders

`AppFailure` is a full wire-capable union, and the generated surface is uniform across all ten variants. `AppFailure.fromWire(raw)` dispatches on the `kind` discriminator and returns a `ZorphyBoundaryResult<AppFailure>`; an unknown, missing, or non-string discriminator yields a `BoundaryErr` whose single violation sits at `/kind` and whose `expected` text enumerates all ten tags. Each leaf decodes its own fields with JSON-Pointer paths, rejects undeclared keys in `ZorphyWireMode.strict`, tolerates them otherwise, enforces a `depth <= maxDepth` guard (default `64`), and understands a `schemaVersion` envelope.

| Capability | Surface | Notes |
|---|---|---|
| encode | `toWire({depth, maxDepth})` / `toJson()` | omits absent optionals, keeps required scalars |
| decode | `AppFailure.fromWire` / `fromJson` | typed violations, never a raw `TypeError` |
| discriminator | `kind` | ten tags, enumerated in the `/kind` expectation |
| lenses | `AppFailure.resolvePath('/message')`, `<Variant>.lenses.*` | O(depth) pointer walk, no reflection |
| copy | `<Variant>.copyWith` | sentinel distinguishes omitted from explicit `null` |
| fixtures | `AppFailureMockData.single/list`, `<Variant>MockData` | deterministic, seed-driven rotation |

The `copyWith` polarity is a genuine trap worth internalizing: **nullable** parameters default to a sentinel so an explicit `null` clears the field, while **non-nullable** parameters are compared with `== null`, so passing `null` means "keep the current value". The mock seeders are deterministic — `AppFailureMockData.single(seed: n)` rotates through the ten variants by `seed % 10` and derives each field from the seed — which is what lets the proof harnesses be reproducible.

Sources: [app_failure.zorphy.dart](lib/src/failure/app_failure.zorphy.dart#L147-L299), [app_failure.zorphy.dart](lib/src/failure/app_failure.zorphy.dart#L301-L316), [app_failure.zorphy.dart](lib/src/failure/app_failure.zorphy.dart#L2898-L2940), [app_failure_wire_matrix_test.dart](test/unit/app_failure_wire_matrix_test.dart#L914-L955)

## How the Kernel Consumes the Union

The union is not an isolated utility; it is the **return type of the entire runtime**. The middleware onion is typed end to end as `Future<Result<O, AppFailure>>` — handler, continuation, and every layer — and `ZfaPipeline.run` wraps the fold in an `on AppFailure` catch so a checkpoint that *throws* its typed failure is converted back into an `Err` at the boundary. That single clause is what keeps the "typed failures only" rule true for a middleware that follows the documented contract.

| Consumer | Use of the union |
|---|---|
| `ZfaPipeline.run` | `on AppFailure` → `Err<O, AppFailure>` |
| `RetryMiddleware` | retries only when `failure.isRetryable` |
| `PolicyMiddleware` | short-circuits with `Err(denial)` |
| `ZfaController.dispatch` | `Result<D, AppFailure>`; raw errors normalized via `AppFailure.from` |
| `ZfaWalJournal.commit` | `Err(AppFailure.notFound(code: 'wal.notFound'))` |
| `zfaMergeThreeWay` | `Err(AppFailure.conflict(code: 'sync.conflict'))` |
| `ZfaReactionBus` | halts with `AppFailure.policyDenied` |

The controller is the clearest illustration of the whole contract in one method: it sets `AsyncSliceLoading` synchronously, awaits the use case, stores a ready slice on success, and on *any* escape — typed or raw — routes through `_fail`, which builds an `AsyncSliceFailed` with the last good value as `staleData` and returns an `Err`. It never rethrows.

Sources: [zfa_middleware.dart](lib/src/pipeline/zfa_middleware.dart#L19-L26), [zfa_middleware.dart](lib/src/pipeline/zfa_middleware.dart#L82-L102), [zfa_middlewares.dart](lib/src/pipeline/zfa_middlewares.dart#L90-L109), [zfa_controller.dart](lib/src/controller/zfa_controller.dart#L58-L95), [zfa_wal_journal.dart](lib/src/wal/zfa_wal_journal.dart#L136-L156), [zfa_sync_outbox.dart](lib/src/sync/zfa_sync_outbox.dart#L158-L181)

## Proof Obligations: 100% Coverage and a Killed Mutant Set

Both files are inside the mutation manifest, and their kill sets are named in the coverage ledger. `result.dart` is swept clean at 16/16 mutants against the ordinary unit suite. `app_failure.dart` needed one extra pin — the `removeVoidCall2` survivor on the log call — which is now killed by a `Logger('zuraffa_core.failure').onRecord` assertion. The generated `app_failure.zorphy.dart` is the heaviest row in the kernel at 753 mutants (752 swept), killed by a data-driven wire matrix of 227 tests over the ten variants: per-leaf lens pointers, `copyWith` sentinel polarity, `hashCode` field order, seeder `list()` defaults, and the normalization record.

| File | Mutants | Kill set |
|---|---|---|
| `failure/result.dart` | 16 | `test/unit/result_test.dart` |
| `failure/app_failure.dart` | 2 | `test/unit/app_failure_test.dart` (log record pin) |
| `failure/app_failure.zorphy.dart` | 753 (752 swept) | `test/unit/app_failure_wire_matrix_test.dart` |

The manifest also records three exclusions with proofs rather than leaving survivors: a symmetric two-argument swap in the `violations` equality, a sign-invariant `(seed + 248) % 2` parity form, and `switch (seed % 10)` under Euclidean modulo. Each is a measured equivalence over the seed range, not an assumption — and the surrounding polarity (`==`, the `list()` rotation) stays live and pinned.

Sources: [mutation-scope.xml](mutation-scope.xml#L29-L31), [mutation-scope.xml](mutation-scope.xml#L89-L105), [mutation-scope.xml](mutation-scope.xml#L141-L170), [mutation-coverage.md](docs/mutation-coverage.md#L31-L35), [app_failure_wire_matrix_test.dart](test/unit/app_failure_wire_matrix_test.dart#L1-L27)

## Where to Go Next

The union is the kernel's vocabulary; the surrounding pages show what writes it and what reads it. Continue with [Hierarchical ZfaContext and Cooperative Cancellation Checkpoints](9-hierarchical-zfacontext-and-cooperative-cancellation-checkpoints) for the checkpoints that *throw* the typed failures this page describes, then [Cancellation Token Trees and Monotonic Cost Budgets](10-cancellation-token-trees-and-monotonic-cost-budgets) for the two dimensions that produce `CancelledFailure` and `PolicyDeniedFailure`. For the state lifecycle that `toAsyncSlice` feeds, read [Feature State, Patch Drafts and the Async Slice Lifecycle](18-feature-state-patch-drafts-and-the-async-slice-lifecycle), and for the layer that consumes `isRetryable`, read [Built-In Layers: Policy, Retry, Telemetry and Dedupe](22-built-in-layers-policy-retry-telemetry-and-dedupe). The compile-time guarantee itself is a consequence of the rules in [Non-Negotiable Rules: Dependency Floor, Sealed Types, Allowlisted Surface](7-non-negotiable-rules-dependency-floor-sealed-types-allowlisted-surface).