# zuraffa_core example

A runnable tour of the kernel's public surface. Every section exercises real
kernel code and **asserts** its outcome, so this is a test as much as a demo: it
exits non-zero the moment the kernel stops behaving the way the README claims.

```bash
dart pub get
dart run build_runner build --delete-conflicting-outputs
dart run
```

It depends on the kernel by path (`../`) — it always runs against the working
copy in this checkout, never a published version.

## What each section proves

| Section             | Surface                                                  | Assertion                                                                                                         |
| ------------------- | -------------------------------------------------------- | ----------------------------------------------------------------------------------------------------------------- |
| Result / AppFailure | `Result`, `Ok`, `Err`, `AppFailure.boundaryViolation`    | the union is exhaustive; a bad input is a typed `Err`; the variant's fixed `isRetryable` holds                    |
| Use case            | `ZfaUseCase`                                             | `call` returns the value and a cancelled context unwinds with `CancelledFailure` **before** `execute` runs        |
| Signals             | `ZfaSignal`, `ZfaComputed`, `ZfaEffect`, `zfaBatch`      | a batch flushes once; a computed reading the store recomputes on mutation                                         |
| Store               | `ZfaStore`, `ZfaQuery`, `ZfaDocument`, `ZfaTypeRegistry` | filter + sort, read by key, patch through a document, wire round-trip, and a mistyped payload as a boundary error |
| Pipeline            | `ZfaPipeline`, `RetryMiddleware`, custom `ZfaMiddleware` | layers intercept in declaration order; a handler failure returns `Err`, never throws                              |
| Proof               | `ZfaVirtualClock`, `ZfaContext.isExpired`                | virtual time advances deterministically; a past deadline reads as expired                                         |

## Zorphy v3 archetypes

`Product` and `LoadPriceIntent` in `lib/` are **real Zorphy v3 declarations**,
not hand-written stand-ins:

- `lib/product.dart` declares `$Product` with `@ZorphyEntity(principalKey: #id)`
- `lib/load_price_intent.dart` declares `$LoadPriceIntent` with `@ZorphyIntent(replaySafe: true)`

`dart run build_runner build` emits `Product`, `ProductPatch`, `ProductDescriptor`,
`ProductFields` and `LoadPriceIntent` as the v3 generator's `*.g.dart` outputs.
The kernel calls in `bin/zuraffa_core_example.dart` are exactly what a generated
application makes.

## Version pin

The example tracks the kernel's `zorphy_annotation: ^3.0.3` prerelease line.
