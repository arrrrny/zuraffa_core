# Migration: v7 `UseCase` → v8 `ZfaUseCase` (zuraffa_core#73)

The v7 `UseCase` base is retired. `zuraffa_core` exposes `ZfaUseCase`, and
the one-line cancellation guard a generated use-case body emits has a new
name. This note is the whole migration.

## 1. The base class

| v7 | v8 |
|---|---|
| `abstract class UseCase<I, O>` | `abstract base class ZfaUseCase<I extends ZorphyIntentBase, O>` |

Two differences beyond the name:

- **`I` is bounded by `ZorphyIntentBase`.** Only a real intent — a command
  with replay semantics — can drive a use case. A bare parameter type no
  longer compiles.
- **The class is `base`.** It can be extended but not implemented, so a use
  case is a subtype of the kernel's template rather than a look-alike.

## 2. The cancellation guard: `throwIfCancelled`

```dart
// v7 spelling — no longer the contract
ctx.throwIfDone();

// v8
ctx.throwIfCancelled();
```

`ZfaContext.throwIfCancelled()` is the cooperative abort checkpoint. It
checks, in a **fixed order**, cancellation → deadline → cost budget, and
throws the matching typed `AppFailure` variant:

| Condition | Variant thrown | `isRetryable` |
|---|---|---|
| token cancelled | `CancelledFailure` | `false` |
| deadline passed | `TimeoutFailure` | `true` |
| budget exhausted | `PolicyDeniedFailure` | `false` |

The order is the contract: a context done in more than one dimension always
reports the same, most-specific abort, so a caller can branch on the variant
without depending on which check ran first.

`throwIfDone()` still exists as a `@Deprecated` alias of the identical guard.
It is kept so existing call sites keep compiling; migrate at your own pace.
The kernel itself no longer calls it.

## 3. `call()` returns a `Result` — and never throws the typed abort

```dart
// v7
final product = await addProduct.call(intent, ctx); // throws AppFailure

// v8
final outcome = await addProduct.call(intent, ctx); // Future<Result<O, AppFailure>>
switch (outcome) {
  case Ok(value: final product):
    // ...
  case Err(failure: final failure):
    // failure is CancelledFailure | TimeoutFailure | PolicyDeniedFailure,
    // or any typed AppFailure the body raised
}
```

`call()` converts the typed abort **and** any typed `AppFailure` raised inside
`execute` into an `Err`. Callers no longer hand-roll a `try/catch` to get the
no-uncaught-throw guarantee.

**What `call()` deliberately does not convert:** a *raw* error escaping
`execute` (a `StateError`, a `TypeError`). Normalization of raw errors is the
boundary's job — `ZfaController.dispatch` and the middleware pipeline wrap the
call and run `AppFailure.from`. Keep that boundary in place.

**`execute` is unchanged:** it still returns `Future<O>`. A use-case body does
not construct a `Result`; `call()` owns the wrapping.

## 4. Throwing contracts: the sync sibling keeps its, the others convert

| Class | `call()` returns | On an abort |
|---|---|---|
| `ZfaUseCase` | `Future<Result<O, AppFailure>>` | returns `Err` |
| `ZfaSyncUseCase` | `O` | throws `ZfaContextAbortedException` |
| `ZfaStreamUseCase` | `Stream<O>` | delivers the unwrapped `AppFailure` on `onError` (before the stream and before each emission); a mid-stream abort also closes the stream |
| `ZfaBackgroundUseCase` | `Future<Result<void, AppFailure>>` | returns `Err` |

The async and background siblings convert. A sync call has no `Future` to
carry an `Err`, so it keeps throwing (ADR #73); a stream has no `Result` slot,
so it surfaces the abort as a stream error instead. Wrap at the boundary if
you need a `Result` from those.

The background and stream contracts were normalized in zuraffa_core#293:
`ZfaBackgroundUseCase.call` answers `Ok(null)` / `Err(aborted.failure)` like
`ZfaUseCase`, and `ZfaStreamUseCase.call` never throws the abort out of the
call — a pre-start abort is an error stream, a mid-stream abort is
`sink.addError(failure)` immediately followed by `sink.close()` so an
`await for` loop exits instead of hanging. `StreamBackpressurePolicy`
overflow failures arrive on the same `onError` channel as a bare
`AppFailure`.

### `ZfaPool` converted too (zuraffa_core#155)

`ZfaPool` used to *throw* its two failure types (`ZfaPoolClosedFailure`,
`ZfaPoolConfigurationFailure`, and their `ZfaPoolFailure` base) out of
`Future`-returning methods, which forced a hand-written try/catch around the
one concurrency primitive in the kernel. Both types are retired:

| Member | Before | Now |
|---|---|---|
| `withResource<T>` | `Future<T>`, throws on closed / rethrows the callback error | `Future<Result<T, AppFailure>>`; closed answers `Err(policyDenied(code: 'pool.closed'))`, a throwing callback answers `Err(AppFailure.from(error))` |
| `withResources<T>` | `Future<List<T>>`, completes with the first error | `Future<Result<List<T>, AppFailure>>`; the first failing callback's `Err` is the answer |
| `close()` | `Future<void>` | unchanged (and cannot fail) |
| `ZfaPool(int)` | throws `ZfaPoolConfigurationFailure` below `1` | throws `ArgumentError.value(maxAllocated, 'maxAllocated', 'must be >= 1')` |

**The allowlisted throw.** Construction is the one place the pool still throws,
and deliberately: `maxAllocated < 1` cannot admit a single resource, so no
`Future` exists to carry the `Err` — the same reasoning as
`ZfaReactionBus(maxCascadeDepth: 0)`, which throws an `ArgumentError` from its
own constructor. It is a wiring mistake at the call site, not a runtime
condition. Every other pool failure is a value on the `Result` channel.

## 5. Downstream: what `zuraffa_codegen` emits

A generated use-case body extends `ZfaUseCase` and opens with the guard:

```dart
final class AddProductUseCase extends ZfaUseCase<AddProduct, Product> {
  const AddProductUseCase();

  @override
  Future<Product> execute(AddProduct intent, ZfaContext ctx) async {
    ctx.throwIfCancelled();
    // ...
  }
}
```

The body never writes its own `try/catch` for the abort — `call()` owns it.
