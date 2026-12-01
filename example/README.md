# zuraffa_core example

A runnable tour of the kernel's public surface. Every section exercises real
kernel code and **asserts** its outcome, so this is a test as much as a demo: it
exits non-zero the moment the kernel stops behaving the way the README claims.

```bash
dart pub get
dart run
```

It depends on the kernel by path (`../`), so it always runs against the working
copy in this checkout — never a published version.

## What each section proves

| Section | Surface | Assertion |
| --- | --- | --- |
| Result / AppFailure | `Result`, `Ok`, `Err`, `AppFailure.boundaryViolation` | the union is exhaustive; a bad input is a typed `Err`; the variant's fixed `isRetryable` holds |
| Use case | `ZfaUseCase` | `call` returns the value and a cancelled context unwinds with `CancelledFailure` **before** `execute` runs |
| Signals | `ZfaSignal`, `ZfaComputed`, `ZfaEffect`, `zfaBatch` | a batch flushes once; a computed reading the store recomputes on mutation |
| Store | `ZfaStore`, `ZfaQuery`, `ZfaDocument`, `ZfaTypeRegistry` | filter + sort, read by key, patch through a document, wire round-trip, and a mistyped payload as a boundary error |
| Pipeline | `ZfaPipeline`, `RetryMiddleware`, custom `ZfaMiddleware` | layers intercept in declaration order; a handler failure returns `Err`, never throws |
| Proof | `ZfaVirtualClock`, `ZfaContext.isExpired` | virtual time advances deterministically; a past deadline reads as expired |

## Why the entity is hand-written here

`Product`, `ProductPatch`, `ProductDescriptor` and `ProductFields` in
`lib/product.dart` are the shapes `zuraffa_codegen` emits for a
`@ZorphyEntity`. They are written by hand so this example runs with no codegen
step — the kernel calls in `bin/zuraffa_core_example.dart` are exactly what a
generated application makes, only the entity file is emitted rather than
authored.

## Version pin

The kernel is a prerelease carrier (`8.0.0-dev.N` line, version-locked with
`zuraffa` and `zuraffa_codegen`), so this example pins
`zorphy_annotation: ^3.0.0-dev.10` — the same line the kernel resolves. A
`3.0.0` stable resolve is a different API surface and is not what the kernel is
built against.
