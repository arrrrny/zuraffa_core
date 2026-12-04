This page teaches the kernel's smallest complete idea: the sealed `Result` union and its two shapes, `Ok` and `Err`. By the end you will be able to return a success or a typed failure from your own function, chain fallible steps without writing a single `try`/`catch`, and hand the outcome to the rest of the kernel — the pipeline, the controller, or an async data slice. Everything here is hand-written kernel code, exported from one library file, and covered by tests you can read and run.

Sources: [lib/zuraffa_core.dart](lib/zuraffa_core.dart#L1-L16), [README.md](README.md#L117-L121)

## Why a Result Type at All

A function that returns `double` and *also* throws is lying about its signature: the failure mode is invisible to the caller, invisible to the type checker, and easy to forget. The kernel takes the opposite position — **failure is part of the return type**. `Result<T, F extends AppFailure>` is either an `Ok` carrying a value of type `T` or an `Err` carrying a failure of type `F`, and because the type is `sealed`, a `switch` over it must handle both shapes with **no default arm**. The compiler becomes your checklist. This is also a hard repository rule: public types are sealed by default, and boundaries convert raw errors into `AppFailure` rather than rethrowing them.

Sources: [lib/src/failure/result.dart](lib/src/failure/result.dart#L6-L14), [AGENTS.md](AGENTS.md#L11-L12)

The second type parameter is bounded: `F extends AppFailure`. That single bound is what makes the type trustworthy — a `Result` can never carry a raw `Exception` or an arbitrary object as its failure, only one of the kernel's ten typed failure variants. The full variant hierarchy is a topic of its own; for now it is enough to know that `AppFailure` is a sealed family you construct through named factories such as `AppFailure.notFound(...)` or `AppFailure.timeout(...)`.

Sources: [lib/src/failure/result.dart](lib/src/failure/result.dart#L9-L13), [lib/src/failure/app_failure.dart](lib/src/failure/app_failure.dart#L17-L46)

Here is where the code lives. `result.dart` is hand-written; `app_failure.zorphy.dart` is generated from the `$`-prefixed declarations in `app_failure.dart` and is a `part` of the same library, which is why one `import` gives you all of it.

```
lib/
├── zuraffa_core.dart              # the allowlisted public surface (one import)
└── src/failure/
    ├── result.dart                # sealed Result + final Ok + final Err
    ├── app_failure.dart           # $AppFailure union, $Variant leaves, AppFailure.from
    └── app_failure.zorphy.dart    # generated: AppFailure, NetworkFailure, ... (part)
```

Sources: [lib/zuraffa_core.dart](lib/zuraffa_core.dart#L9-L16), [lib/src/failure/app_failure.dart](lib/src/failure/app_failure.dart#L6-L8)

## The Two Shapes: Ok and Err

`Result` is abstract and sealed; its only subclasses are the `final class`es `Ok<T, F>` and `Err<T, F>`. You normally never name them: two `const` redirecting factories on `Result` do the lifting, and the return type of your function stays `Result<T, AppFailure>`. Both leaves are `@immutable` with `const` constructors, so a result is a cheap, stack-friendly value you can pass around freely.

Sources: [lib/src/failure/result.dart](lib/src/failure/result.dart#L13-L20), [lib/src/failure/result.dart](lib/src/failure/result.dart#L44-L49), [lib/src/failure/result.dart](lib/src/failure/result.dart#L81-L86)

The shape of the union is worth seeing before the syntax. `Ok` owns a `value`, `Err` owns a `failure`, and the arrows show which one your combinators will actually reach at runtime.

```mermaid
classDiagram
    class Result~T~ {
        <<sealed>>
        +map(transform)
        +flatMap(transform)
        +fold(onOk, onErr)
        +getOrElse(fallback)
        +toAsyncSlice()
    }
    class Ok~T~ {
        <<final>>
        +T value
    }
    class Err~T~ {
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
```

| Shape | Carries | Construct with | Test for it with |
| --- | --- | --- | --- |
| `Ok<T, F>` | `T value` — the success payload | `Result<T, F>.ok(value)` or `const Ok(value)` | `is Ok<T, F>()` |
| `Err<T, F>` | `F failure` — a typed `AppFailure` | `Result<T, F>.err(failure)` or `const Err(failure)` | `is Err<T, F>()` |

Sources: [lib/src/failure/result.dart](lib/src/failure/result.dart#L16-L20), [lib/src/failure/result.dart](lib/src/failure/result.dart#L46-L49), [lib/src/failure/result.dart](lib/src/failure/result.dart#L83-L86)

Both leaves implement value semantics: `==` compares the carried payload, `hashCode` hashes it, and `toString` prints the shape with its type arguments — `Ok<int, AppFailure>(1)`. Two results built from equal payloads are therefore equal and interchangeable in tests and in reactive state, and an `Ok` is never equal to an `Err`.

Sources: [lib/src/failure/result.dart](lib/src/failure/result.dart#L70-L78), [lib/src/failure/result.dart](lib/src/failure/result.dart#L106-L115), [test/unit/result_test.dart](test/unit/result_test.dart#L73-L105)

## Your First Result-Returning Function

The canonical first program is a trust-boundary parser: untrusted input comes in, a `Result` goes out. The `switch` decides which factory to call, and the caller never needs a `catch`.

```dart
import 'package:zuraffa_core/zuraffa_core.dart';

Result<int, AppFailure> parseAge(Object? raw) => switch (raw) {
  final int age when age >= 0 => Result.ok(age),
  final Object? value => Result.err(
    AppFailure.boundaryViolation(
      message: 'age must be a non-negative int, got $value',
      violations: const <FieldViolation>[],
    ),
  ),
};

void main() {
  final message = parseAge(41).fold(
    (age) => 'age=$age',
    (failure) => 'failed: ${failure.message}',
  );
  print(message); // age=41
}
```

Sources: [README.md](README.md#L12-L33), [example/bin/zuraffa_core_example.dart](example/bin/zuraffa_core_example.dart#L310-L321)

Note what the signature promises: `parseAge` cannot fail in a way the caller cannot see. `parseAge(41)` is an `Ok<int, AppFailure>`; `parseAge(-1)` is an `Err<int, AppFailure>`. Both assertions are made by the runnable example, so the behaviour is verified rather than aspirational.

Sources: [example/bin/zuraffa_core_example.dart](example/bin/zuraffa_core_example.dart#L320-L321), [test/unit/result_test.dart](test/unit/result_test.dart#L5-L18)

## The Four Combinators

`Result` exposes exactly four operations, and each one has a fixed behaviour per shape. `map` transforms a success and passes a failure through untouched. `flatMap` chains another fallible step and **short-circuits** on failure. `fold` collapses both shapes into one value of a common type. `getOrElse` unwraps a success or evaluates a fallback closure.

Sources: [lib/src/failure/result.dart](lib/src/failure/result.dart#L22-L32), [lib/src/failure/result.dart](lib/src/failure/result.dart#L51-L64), [lib/src/failure/result.dart](lib/src/failure/result.dart#L88-L101)

Read the diagram as a decision table in picture form: the shape you hold determines which branch runs, and only `fold` and `getOrElse` can produce a plain value out of an `Err`.

```mermaid
flowchart TD
    A["a Result<T, F>"] --> B{which shape?}
    B -->|Ok| C["value: T"]
    B -->|Err| D["failure: F"]
    C --> E["map -> Ok(transform(value))"]
    C --> F["flatMap -> transform(value)"]
    C --> G["fold -> onOk(value)"]
    C --> H["getOrElse -> value"]
    D --> I["map -> same Err"]
    D --> J["flatMap -> same Err, transform skipped"]
    D --> K["fold -> onErr(failure)"]
    D --> L["getOrElse -> fallback()"]
```

| Combinator | On `Ok(value)` | On `Err(failure)` | Reach for it when |
| --- | --- | --- | --- |
| `map(transform)` | `Ok(transform(value))` | the same `Err`, unchanged | you have a pure conversion that cannot fail |
| `flatMap(transform)` | `transform(value)` | the same `Err`, `transform` never runs | the next step is itself fallible |
| `fold(onOk, onErr)` | `onOk(value)` | `onErr(failure)` | you must produce one plain value of type `R` |
| `getOrElse(fallback)` | `value` | `fallback()` | you want a value with a lazy default |

Sources: [lib/src/failure/result.dart](lib/src/failure/result.dart#L51-L64), [lib/src/failure/result.dart](lib/src/failure/result.dart#L88-L101), [test/unit/result_test.dart](test/unit/result_test.dart#L20-L71)

The short-circuit is the reason `flatMap` exists. In the chain below, the second step is skipped entirely once a failure appears, and the failure that comes out is the *first* one — no error overwriting, no nesting of `if`s.

```mermaid
flowchart LR
    A["Result.ok(3)"] --> B["flatMap: v -> Result.ok(v + 1)"]
    B --> C["Ok(4)"]
    D["Result.err(conflict)"] --> E["flatMap: transform never called"]
    E --> F["Err(conflict)"]
    G["Result.ok(1)"] --> H["flatMap: _ -> Result.err(storage)"]
    H --> I["Err(storage)"]
```

Sources: [test/unit/result_test.dart](test/unit/result_test.dart#L34-L57), [lib/src/failure/result.dart](lib/src/failure/result.dart#L55-L58), [lib/src/failure/result.dart](lib/src/failure/result.dart#L92-L94)

A worked example that combines all four, in the style of the self-checking demo:

```dart
final ok = Result<int, AppFailure>.ok(41);

ok.map((v) => v + 1).getOrElse(() => 0);        // 42
ok.flatMap((v) => Result.ok(v * 2)).fold((v) => v, (_) => 0); // 82

final err = Result<int, AppFailure>.err(
  AppFailure.notFound(message: 'x'),
);
err.getOrElse(() => -1);                          // -1
err.map((v) => v + 1);                            // still Err(notFound)
```

Sources: [example/bin/zuraffa_core_example.dart](example/bin/zuraffa_core_example.dart#L298-L308), [test/unit/result_test.dart](test/unit/result_test.dart#L26-L31)

## Exhaustive Switches, Zero Default Arms

Because `Result` is `sealed`, you can also pattern-match on it directly instead of using `fold`. This is the same mechanism that makes a `switch` over `AppFailure` exhaustive: add a shape to the union and every `switch` in the codebase stops compiling until it is updated. The kernel's own test suite relies on that guarantee and documents it in a comment.

Sources: [lib/src/failure/result.dart](lib/src/failure/result.dart#L8-L11), [test/unit/app_failure_test.dart](test/unit/app_failure_test.dart#L7-L21)

```dart
String describe(Result<int, AppFailure> result) => switch (result) {
  Ok(:final value) => 'ok: $value',
  Err(:final failure) => 'err: ${failure.message}',
};
// No default arm — and adding a third shape would break this compile.
```

Sources: [lib/src/failure/result.dart](lib/src/failure/result.dart#L13-L14), [test/unit/app_failure_test.dart](test/unit/app_failure_test.dart#L9-L21)

## Typed Failures Only, and the Normalizing Seam

Real code meets exceptions at its edges — a socket dies, a decoder chokes, a deadline passes. The kernel's rule is that a raw exception never travels further than that edge: it is converted once, at the boundary, by `AppFailure.from(error, stackTrace)`. The conversion is total and stable: an existing `AppFailure` is returned unchanged, a `TimeoutException` becomes a retryable `TimeoutFailure`, and anything else becomes a non-retryable `UnexpectedFailure`. The original error and its stack trace are written to a structured logger, so the throw-site is not lost even though the wire-safe failure carries only a message.

Sources: [AGENTS.md](AGENTS.md#L12), [lib/src/failure/app_failure.dart](lib/src/failure/app_failure.dart#L118-L144)

| Input at the boundary | Normalized to | `isRetryable` |
| --- | --- | --- |
| an existing `AppFailure` | the same instance (idempotent) | unchanged |
| `TimeoutException` | `TimeoutFailure` | `true` |
| `FormatException`, `StateError` | `UnexpectedFailure` | `false` |
| any other error | `UnexpectedFailure` | `false` |

Sources: [lib/src/failure/app_failure.dart](lib/src/failure/app_failure.dart#L132-L144), [test/unit/app_failure_test.dart](test/unit/app_failure_test.dart#L55-L85)

One detail surprises beginners in a useful way: `isRetryable` is **not** a constructor parameter of the public factories. Each variant fixes its own constant — every `StorageFailure` is retryable, every `NotFoundFailure` is not — so retry behaviour cannot be overridden at a call site into something the type does not promise. The ten variants and their retryability are catalogued in [The Sealed Result Union and the AppFailure Variant Hierarchy](8-the-sealed-result-union-and-the-appfailure-variant-hierarchy).

Sources: [lib/src/failure/app_failure.dart](lib/src/failure/app_failure.dart#L27-L31), [lib/src/failure/app_failure.zorphy.dart](lib/src/failure/app_failure.zorphy.dart#L85-L116)

## Bridging to Async State with toAsyncSlice

A `Result` is a completed outcome; a feature's screen usually needs a *lifecycle* around it. `toAsyncSlice()` performs that hand-off in one call: an `Ok` becomes an `AsyncSliceReady` carrying the value (with `isRefreshing: false`), and an `Err` becomes an `AsyncSliceFailed` carrying the very same failure instance.

Sources: [lib/src/failure/result.dart](lib/src/failure/result.dart#L34-L41), [lib/src/failure/result.dart](lib/src/failure/result.dart#L66-L68), [lib/src/failure/result.dart](lib/src/failure/result.dart#L103-L104)

```mermaid
flowchart LR
    A["Ok<T>(value)"] --> B["AsyncSlice.ready(data: value, isRefreshing: false)"]
    C["Err<T, F>(failure)"] --> D["AsyncSlice.failed(failure: failure)"]
    B --> E["AsyncSliceReady<T>"]
    D --> F["AsyncSliceFailed<T>"]
```

| Result | Becomes | Notes |
| --- | --- | --- |
| `Ok(value)` | `AsyncSliceReady<T>` | `isRefreshing` is always `false` |
| `Err(failure)` | `AsyncSliceFailed<T>` | the failure object is reused, not copied |

Sources: [lib/src/failure/result.dart](lib/src/failure/result.dart#L66-L68), [lib/src/failure/result.dart](lib/src/failure/result.dart#L103-L104), [test/unit/result_test.dart](test/unit/result_test.dart#L131-L144)

Two subtleties are worth internalising. First, the bridge never produces `AsyncSliceIdle` or `AsyncSliceLoading`; those two states describe the *request* phase that surrounds a result, which is why they exist separately. Second, the bridge widens the failure type from your specific `F` to `AppFailure` at the type level, while the runtime object keeps its concrete variant — so a `switch` over the failure still matches every case.

Sources: [lib/src/state/async_slice.dart](lib/src/state/async_slice.dart#L25-L40), [lib/src/failure/result.dart](lib/src/failure/result.dart#L36-L40)

## Where You Will Meet Result Next

`Result` is the currency of the pipeline: a handler is literally typed as returning `Future<Result<O, AppFailure>>`, and every middleware wraps and may replace that result. That is why the demo's handler is written as a `try`/`on AppFailure` at the edge and a `Result` everywhere above it.

Sources: [lib/src/pipeline/zfa_middleware.dart](lib/src/pipeline/zfa_middleware.dart#L7-L26), [example/bin/zuraffa_core_example.dart](example/bin/zuraffa_core_example.dart#L82-L95)

```dart
Future<Result<double, AppFailure>> loadPrice(
  LoadPriceIntent intent,
  ZfaContext ctx,
) async {
  try {
    return Result<double, AppFailure>.ok(
      await const LoadPriceUseCase().call(intent, ctx),
    );
  } on AppFailure catch (failure) {
    return Err<double, AppFailure>(failure);
  }
}
```

Sources: [example/bin/zuraffa_core_example.dart](example/bin/zuraffa_core_example.dart#L84-L95)

## Verify It Yourself

The kernel's behaviour here is pinned by a unit test file you can run in isolation, plus the first section of the runnable example. Neither needs code generation.

```bash
dart test test/unit/result_test.dart
```

| Check | Where it is asserted |
| --- | --- |
| `Ok` carries a value, `Err` carries a failure | `test/unit/result_test.dart` |
| `map` transforms `Ok`, leaves `Err` untouched | `test/unit/result_test.dart` |
| `flatMap` chains and short-circuits | `test/unit/result_test.dart` |
| `==` / `hashCode` / `toString` value semantics | `test/unit/result_test.dart` |
| `Ok → AsyncSliceReady`, `Err → AsyncSliceFailed` | `test/unit/result_test.dart` |
| all ten variants reachable, retryability fixed | `test/unit/app_failure_test.dart` |

Sources: [test/unit/result_test.dart](test/unit/result_test.dart#L4-L145), [test/unit/app_failure_test.dart](test/unit/app_failure_test.dart#L23-L53)

## Troubleshooting

| Symptom | Likely cause | Fix |
| --- | --- | --- |
| `The switch expression doesn't end with a default` after an upgrade | you matched on `Result` or `AppFailure` and a shape is unhandled | add the missing case — that error is the sealed union doing its job |
| `A value of type 'AppFailure' can't be assigned to 'Result<...>'` | you returned a bare failure instead of wrapping it | return `Result.err(failure)` / `Err(failure)` |
| `result.getOrElse(...)` returns the fallback unexpectedly | you are holding an `Err` | inspect the failure with `fold`, or fix the upstream step |
| a `switch` over a failure no longer matches a variant | the failure was widened to `AppFailure` (e.g. by `toAsyncSlice`) | switch on the concrete variants; the runtime type is preserved |
| a raw exception escaped to a caller | a boundary skipped `AppFailure.from` | normalize at the edge with `AppFailure.from(error, stackTrace)` |

Sources: [lib/src/failure/result.dart](lib/src/failure/result.dart#L8-L20), [lib/src/failure/app_failure.dart](lib/src/failure/app_failure.dart#L118-L131), [AGENTS.md](AGENTS.md#L12)

## Next Steps

Continue in catalog order to keep building from first principles:

- [Writing a Use Case That Inherits Cancellation for Free](4-writing-a-use-case-that-inherits-cancellation-for-free) — wrap one unit of behaviour and get a cancellation checkpoint before your code runs.
- [Running and Verifying the Self-Checking Example](5-running-and-verifying-the-self-checking-example) — read the example's `Result / AppFailure` section in context.
- [The Sealed Result Union and the AppFailure Variant Hierarchy](8-the-sealed-result-union-and-the-appfailure-variant-hierarchy) — the full failure taxonomy, field violations and wire decoding.
- [Hierarchical ZfaContext and Cooperative Cancellation Checkpoints](9-hierarchical-zfacontext-and-cooperative-cancellation-checkpoints) — the context that travels beside every `Result`.
- [The Typed Middleware Onion and Deterministic Composition](21-the-typed-middleware-onion-and-deterministic-composition) — how layers wrap, replace and short-circuit a `Result`.
- [Quick Start: Installing the Kernel and Running Your First Program](2-quick-start-installing-the-kernel-and-running-your-first-program) — revisit setup if you have not installed the kernel yet.