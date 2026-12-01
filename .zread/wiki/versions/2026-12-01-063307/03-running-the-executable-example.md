The `example/` directory is a **runnable tour** of the `zuraffa_core` public surface. It is not a passive snippet — every section exercises real kernel code and *asserts* its outcome, so the program behaves as both a demo and a test. The moment the kernel stops behaving as documented, the program exits non-zero. This page walks a beginner through running it, understanding what each section proves, and diagnosing the most common failures.

Sources: [README.md](../../../../example/README.md#L1-L13), [zuraffa_core_example.dart](../../../../example/bin/zuraffa_core_example.dart#L1-L8)

## What You Need Before You Start

The example is a **standalone Dart package** with its own `pubspec.yaml`, separate from the kernel package at the repository root. It depends on the kernel by **path** (`../`), which means it always runs against the working copy in your checkout — never a published version. This is deliberate: your local edits to the kernel are immediately exercised by the example.

| Requirement | Value | Why it matters |
| --- | --- | --- |
| Dart SDK | `^3.8.0` | The kernel and example both declare this floor |
| `zorphy_annotation` | `^3.0.0-dev.10` | The prerelease line the kernel resolves against — a `3.0.0` stable resolve is a *different* API surface |
| Kernel dependency | `path: ../` | Runs against your working copy, not pub.dev |
| Codegen step | **None required** | The entity is hand-written so the example runs without `build_runner` |

Sources: [pubspec.yaml](../../../../example/pubspec.yaml#L1-L14), [README.md](../../../../example/README.md#L26-L41)

## Running It in Two Commands

From the repository root, `cd` into the example package, resolve dependencies, and run:

```bash
cd example
dart pub get
dart run
```

On success the program prints the outcome of each section and finishes with a single sentinel line:

```
== Result / AppFailure ==
age=41
failed: age must be a non-negative int, got forty-one
== Use case ==
loaded SKU-1 -> 12.5
cancelled -> CancelledFailure
== Signals ==
total: 50.0
== Store ==
[Lamp]
Desk
{p1: Lamp, p2: Desk, price: 40.0}
...
all example checks passed
```

That final line — `all example checks passed` — is the contract. The CI gate greps for it explicitly, and if it is missing the build fails.

Sources: [zuraffa_core_example.dart](../../../../example/bin/zuraffa_core_example.dart#L7-L8), [zuraffa_core_example.dart](../../../../example/bin/zuraffa_core_example.dart#L81-L90), [check_example.sh](../../../../scripts/check_example.sh#L19-L19)

## The Flow of a Run

`main()` calls six sections in a fixed order. Each is a self-contained function that prints a header, exercises one slice of the kernel, and asserts the result via `_check`. If any `_check` fails it throws a `StateError` and the program aborts before reaching the sentinel line.

```mermaid
flowchart TD
    A([main]) --> B[_resultAndFailure]
    B --> C[_useCase]
    C --> D[_signals]
    D --> E[_store]
    E --> F[_pipeline]
    F --> G[_proof]
    G --> H[print 'all example checks passed']
    H --> I([exit 0])

    B -. _check fails .-> X[throw StateError]
    C -. _check fails .-> X
    D -. _check fails .-> X
    E -. _check fails .-> X
    F -. _check fails .-> X
    G -. _check fails .-> X
    X --> Y([exit non-zero])
```

Sources: [zuraffa_core_example.dart](../../../../example/bin/zuraffa_core_example.dart#L81-L90), [zuraffa_core_example.dart](../../../../example/bin/zuraffa_core_example.dart#L297-L301)

## What Each Section Proves

Each section maps to a specific slice of the kernel's public API and asserts a concrete behavioral guarantee. The table below is your reading guide — run the example once, then map the printed output back to the surface it exercised.

| Section | Surface exercised | Assertion it makes |
| --- | --- | --- |
| **Result / AppFailure** | `Result`, `Ok`, `Err`, `AppFailure.boundaryViolation` | The union is exhaustive (no default switch arm); a bad input becomes a typed `Err`; a boundary violation's fixed `isRetryable` is `false` |
| **Use case** | `ZfaUseCase` | `call` returns the value; a *cancelled* context unwinds with `CancelledFailure` **before** `execute` runs |
| **Signals** | `ZfaSignal`, `ZfaComputed`, `ZfaEffect`, `zfaBatch` | A batch flushes once (not once per write); a computed reading the store recomputes on mutation |
| **Store** | `ZfaStore`, `ZfaQuery`, `ZfaDocument`, `ZfaTypeRegistry` | Filter + sort, read by key, patch through a document, wire round-trip, and a mistyped payload as a boundary error |
| **Pipeline** | `ZfaPipeline`, `RetryMiddleware`, custom `ZfaMiddleware` | Layers intercept in declaration order; a handler failure returns `Err`, never throws |
| **Proof** | `ZfaVirtualClock`, `ZfaContext.isExpired` | Virtual time advances deterministically; a past deadline reads as expired |

Sources: [README.md](../../../../example/README.md#L15-L24), [zuraffa_core_example.dart](../../../../example/bin/zuraffa_core_example.dart#L92-L295)

## Reading the Assertions Closely

The example's teaching power comes from the fact that the assertions are the lesson. Consider the **use case** section: it first proves the happy path returns `12.5`, then constructs a *second* context, cancels it, and proves the cancellation unwinds with a typed `CancelledFailure` — and the comment states the crucial ordering guarantee: cancellation happens **before** `execute` ever runs. This is the cooperative-cancellation contract made executable.

Likewise the **signals** section proves a subtle batching property: two writes inside `zfaBatch` produce a single effect flush (`seen.length == 2` counts the initial run plus one batched run, not three), and the computed settles at `50.0`. The **store** section proves the descriptor is a reflection-free seam: a well-formed wire map decodes to `BoundaryOk`, while a mistyped `price: 'free'` becomes a typed `BoundaryErr` instead of a raw `TypeError`.

Sources: [zuraffa_core_example.dart](../../../../example/bin/zuraffa_core_example.dart#L122-L146), [zuraffa_core_example.dart](../../../../example/bin/zuraffa_core_example.dart#L148-L181), [zuraffa_core_example.dart](../../../../example/bin/zuraffa_core_example.dart#L224-L239)

## Why the Entity Is Hand-Written

In a generated application, `Product`, `ProductPatch`, `ProductDescriptor`, and `ProductFields` are emitted by `zuraffa_codegen` from a `@ZorphyEntity` annotation. Here they are written by hand in `lib/product.dart` so the example runs with **no codegen step**. The kernel calls in `bin/zuraffa_core_example.dart` are exactly what a generated application makes — only the entity file is authored rather than emitted. The `LoadPriceIntent` is likewise declared by hand as a stand-in for a generated `@ZorphyIntent`.

```mermaid
flowchart LR
    subgraph Generated["In a real app (codegen)"]
        E1["@ZorphyEntity"] --> E2["zuraffa_codegen"]
        E2 --> E3["Product + ProductPatch<br/>ProductDescriptor + ProductFields"]
    end
    subgraph Example["In this example (no codegen)"]
        H1["lib/product.dart<br/>(hand-written)"] --> H2["same shapes"]
    end
    E3 -. "identical kernel calls" .- H2
```

Sources: [product.dart](../../../../example/lib/product.dart#L1-L8), [product.dart](../../../../example/lib/product.dart#L12-L22), [zuraffa_core_example.dart](../../../../example/bin/zuraffa_core_example.dart#L15-L21), [README.md](../../../../example/README.md#L26-L33)

## Running It the Way CI Does

The repository ships a gate script that wraps the whole run in fail-closed checks: it resolves dependencies, analyzes with `--fatal-infos`, runs the program, and then greps the output for the exact sentinel line. You can run the identical gate locally:

```bash
bash scripts/check_example.sh
```

| Gate step | Command | Failure mode |
| --- | --- | --- |
| Resolve | `dart pub get` | Exits 1 if resolution fails |
| Analyze | `dart analyze --fatal-infos` | Exits 1 if the example is not analyze-clean |
| Run | `dart run` | Exits 1 if the program exits non-zero |
| Verify sentinel | `grep -qx 'all example checks passed'` | Exits 1 if the final line never printed |

This same script is the `example` job in the CI gate, so a green local run mirrors exactly what the merge gate enforces.

Sources: [check_example.sh](../../../../scripts/check_example.sh#L26-L54), [ci.yaml](../../../../.github/workflows/ci.yaml#L84-L95)

## Troubleshooting

| Symptom | Likely cause | Fix |
| --- | --- | --- |
| `dart pub get` fails resolving `zorphy_annotation` | A stable `3.0.0` was requested instead of the prerelease line | Keep `^3.0.0-dev.10` — the kernel is built against the dev line |
| `example check failed: ...` `StateError` | A kernel behavior regressed and an assertion tripped | Read the printed `what` string; it names the exact guarantee that broke |
| Program runs but sentinel line is missing | A section threw before `main` reached its final `print` | Scroll up for the last `==` header to locate the failing section |
| `dart analyze` reports `unused_import` / `dead_code` | The example's analysis options promote these to errors | Remove the dead code; the gate treats them as fatal |
| Example runs against a stale kernel | You edited the root `lib/` but did not re-resolve | `cd example && dart pub get` (path dep picks up the working copy) |

Sources: [README.md](../../../../example/README.md#L35-L41), [zuraffa_core_example.dart](../../../../example/bin/zuraffa_core_example.dart#L297-L301), [analysis_options.yaml](../../../../example/analysis_options.yaml#L1-L9), [pubspec.yaml](../../../../example/pubspec.yaml#L8-L11)

## Where to Go Next

Now that you have seen the kernel's public surface execute end-to-end, follow the catalog to understand the architecture behind each section:

- For the big picture of how the pieces fit, read [Kernel Architecture and the Three-Layer Zuraffa v8 Stack](04-kernel-architecture-and-the-three-layer-zuraffa-v8-stack.md).
- For the rules the kernel never bends, read [Non-Negotiable Kernel Rules and Dependency Boundaries](05-non-negotiable-kernel-rules-and-dependency-boundaries.md).
- To go deeper on the types the first section exercised, read [Sealed Result and AppFailure Type Hierarchy](06-sealed-result-and-appfailure-type-hierarchy.md).
- To understand the reactive graph behind the Signals and Store sections, read [Owner-Keyed Reactive Graph: ZfaSignal, ZfaComputed, and ZfaEffect](12-owner-keyed-reactive-graph-zfasignal-zfacomputed-and-zfaeffect.md) and [ZfaStore Normalization, Reactive Revisions, ZfaQuery, and ZfaDocument](15-zfastore-normalization-reactive-revisions-zfaquery-and-zfadocument.md).