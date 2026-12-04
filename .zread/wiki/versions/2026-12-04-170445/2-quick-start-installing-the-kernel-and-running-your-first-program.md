This page takes you from an empty directory to a running `zuraffa_core` program in a handful of commands. It covers the prerequisites the kernel demands, the two supported ways to depend on it (it is **not yet on pub.dev**), a minimal first program built on `Result`, and the self-checking example that proves the whole surface works on your machine. By the end you will have installed the kernel, run real kernel code, and confirmed the install with an assertion-backed program. Anything deeper than "make it run" is deferred to the pages linked at the bottom.

Sources: [README.md](README.md#L1-L36), [pubspec.yaml](pubspec.yaml#L1-L20)

## Prerequisites

`zuraffa_core` is deliberately tiny: it is the **only hand-written runtime** in the Zuraffa v8 stack, and everything above it (the `zuraffa`, `zuraffa_flutter` apps and every plugin) is generated *from* its descriptor types. That design forces a hard, minimal dependency floor, so the setup you need is small and explicit. The package requires the Dart SDK `^3.8.0` and, at runtime, nothing beyond `zorphy_annotation`, `meta`, and `logging`. There is **no Flutter dependency** — the kernel is built to run anywhere the generated layer runs, including AOT-compiled server and CLI targets.

Sources: [pubspec.yaml](pubspec.yaml#L1-L20), [README.md](README.md#L56-L97)

| Requirement | Version / Value | Why it matters |
| --- | --- | --- |
| Dart SDK | `^3.8.0` | Language features the kernel relies on (sealed types, exhaustive switches) |
| Runtime dependencies | `zorphy_annotation ^3.0.3`, `meta ^1.19.0`, `logging ^1.3.0` | The entire allowed runtime surface — nothing else may be added |
| Flutter | Not required | The kernel must run on CLI, server, and AOT targets |
| Codegen (for the example) | `zorphy ^3.0.3`, `build_runner ^2.16.1` | Dev-only; needed to generate the example's entities and intents |

Sources: [pubspec.yaml](pubspec.yaml#L8-L19), [AGENTS.md](AGENTS.md#L8-L15)

## Installing the Kernel

Because the `8.0.0-dev.N` line ships as part of the mono-versioned Zuraffa fleet and is **not yet published to pub.dev**, you depend on it by local path or by git — never by a bare `zuraffa_core: ^8.0.0` constraint. Both approaches resolve to the same working source; pick the one that matches how your project is laid out.

Sources: [README.md](README.md#L76-L97)

```mermaid
flowchart TD
    A[Start: empty app] --> B{How is your code laid out?}
    B -->|Kernel checked out next to your app| C[Depend by path]
    B -->|Kernel only via GitHub| D[Depend by git]
    C --> E[dart pub get]
    D --> E
    E --> F[import package:zuraffa_core/zuraffa_core.dart]
    F --> G[Write first program]
```

| Method | When to use | Snippet |
| --- | --- | --- |
| **Path** | The kernel lives in a sibling directory of your app | `zuraffa_core:\n  path: ../zuraffa_core` |
| **Git** | You consume the kernel straight from GitHub | `zuraffa_core:\n  git:\n    url: https://github.com/arrrrny/zuraffa_core\n    ref: master` |

Sources: [README.md](README.md#L82-L94), [example/pubspec.yaml](example/pubspec.yaml#L8-L11)

Add one of the blocks above to your app's `pubspec.yaml` under `dependencies:`, then resolve:

```bash
dart pub get
```

## Your First Program

The kernel's smallest complete idea is the **sealed `Result` union**. `Result<T, F extends AppFailure>` has exactly two shapes — `Ok` and `Err` — so a `switch` over it is exhaustive and needs no `default` arm, and every failure is a typed `AppFailure` subtype rather than a raw `Exception`. The program below parses an age, returning `Result.ok` on success and `Result.err` with a `boundaryViolation` otherwise, then folds both branches into a message.

Sources: [README.md](README.md#L12-L33), [README.md](README.md#L117-L154)

Create `bin/main.dart` in your app:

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
  // Ok and Err are sealed: an exhaustive switch needs no default arm.
  final message = parseAge(41).fold(
    (age) => 'age=$age',
    (failure) => 'failed: ${failure.message}',
  );
  print(message); // age=41
}
```

Run it:

```bash
dart run bin/main.dart
# age=41
```

The single `import` gives you the entire allowlisted public surface — `Result`, `AppFailure`, use cases, signals, the store, the pipeline, and the proof harness are all re-exported from one library file, which is pinned by a release test so the surface cannot drift silently.

Sources: [lib/zuraffa_core.dart](lib/zuraffa_core.dart#L1-L39), [test/smoke_test.dart](test/smoke_test.dart#L1-L11)

## Project Structure of the Runnable Example

The repository ships a self-contained console program under `example/` that exercises **every** feature in the kernel's public surface. It is a separate package that depends on the kernel by path (`../`), so it always runs against your working copy. Understanding its layout is the fastest way to see where your own code will live.

Sources: [example/README.md](example/README.md#L1-L16), [example/pubspec.yaml](example/pubspec.yaml#L1-L17)

```
example/
├── pubspec.yaml                     # depends on zuraffa_core by path: ../
├── build.yaml                       # enables the zorphy builder, disables combining_builder
├── bin/
│   └── zuraffa_core_example.dart    # the runnable tour — main() runs every section
└── lib/
    ├── product.dart                 # @ZorphyEntity(principalKey: #id)  → $Product
    ├── product.g.dart               # generated: Product, ProductPatch, ProductDescriptor, ...
    ├── load_price_intent.dart       # @ZorphyIntent(replaySafe: true)   → $LoadPriceIntent
    └── load_price_intent.g.dart     # generated intent + wire fixtures
```

The `lib/` files are **real Zorphy v3 declarations**, not hand-written stand-ins: `product.dart` declares `$Product` with `@ZorphyEntity(principalKey: #id)` and `load_price_intent.dart` declares `$LoadPriceIntent` with `@ZorphyIntent(replaySafe: true)`. Running `build_runner` emits the concrete `Product`, `ProductPatch`, `ProductDescriptor`, `ProductFields`, and `LoadPriceIntent` types that the kernel calls consume — exactly what a generated application makes.

Sources: [example/lib/product.dart](example/lib/product.dart#L1-L11), [example/lib/load_price_intent.dart](example/lib/load_price_intent.dart#L1-L9), [example/README.md](example/README.md#L40-L51)

## Running and Verifying the Example

The example is a test as much as a demo: each section asserts its outcome, so the program exits non-zero the moment any part of the kernel stops behaving as documented. Three commands build and run it.

Sources: [example/README.md](example/README.md#L3-L16), [example/bin/zuraffa_core_example.dart](example/bin/zuraffa_core_example.dart#L1-L8)

```bash
cd example
dart pub get
dart run build_runner build
dart run
```

```mermaid
flowchart LR
    A[dart pub get] --> B[dart run build_runner build]
    B --> C[dart run]
    C --> D{main runs each section}
    D --> E[assertions pass]
    E --> F[prints: all example checks passed]
    F --> G[exit 0]
    D --> H[any regression]
    H --> I[exit non-zero]
```

The `main()` function runs each section in sequence — Result, context/cancellation, signals, store, adapters, use cases, pipeline, cache, controller, feature state, sync outbox, WAL, reaction bus, links, proof, plugin contract, services, and layer spec — then prints the final assertion line.

Sources: [example/bin/zuraffa_core_example.dart](example/bin/zuraffa_core_example.dart#L207-L228)

Expected output (abridged to the sections a first run touches first):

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
{id: p1, name: Lamp, price: 40.0}
== Pipeline ==
result: 12.5
== Proof ==
clock advanced: 0:05:00.000000
expired: true
all example checks passed
```

Sources: [README.md](README.md#L345-L366)

You can also run the whole thing through the release gate, which resolves the example's dependencies, analyzes it, runs it, and fails closed unless it reaches `all example checks passed`.

Sources: [scripts/check_example.sh](scripts/check_example.sh#L1-L54)

```bash
bash scripts/check_example.sh
```

## Troubleshooting

| Symptom | Likely cause | Fix |
| --- | --- | --- |
| `Could not find zuraffa_core` after adding the dep | Package not on pub.dev; a version constraint was used | Depend by `path:` or `git:` as shown above, then `dart pub get` |
| `The SDK constraint is unsatisfiable` | Dart older than `^3.8.0` | Upgrade Dart to `^3.8.0` or newer |
| Example fails at `dart run` with missing `Product`/`LoadPriceIntent` | Codegen step skipped | Run `dart run build_runner build` before `dart run` |
| `check_example.sh` fails on "never printed" | A section regressed and threw before the final line | Read the printed section output; the failing assertion names the surface |
| A new runtime import is rejected in CI | Dependency floor violated | Only `zorphy_annotation`, `meta`, `logging` are allowed at runtime |

Sources: [README.md](README.md#L76-L97), [AGENTS.md](AGENTS.md#L8-L15), [scripts/check_example.sh](scripts/check_example.sh#L40-L54)

## Next Steps

You now have the kernel installed and a first program running. Follow the catalog in order to build up from first principles:

- [Modelling Success and Failure with Result, Ok and Err](3-modelling-success-and-failure-with-result-ok-and-err) — go deeper on the sealed union you just used.
- [Writing a Use Case That Inherits Cancellation for Free](4-writing-a-use-case-that-inherits-cancellation-for-free) — turn a unit of behaviour into a cancellable use case.
- [Running and Verifying the Self-Checking Example](5-running-and-verifying-the-self-checking-example) — read the example section by section.
- [Overview: The Hand-Written Runtime Kernel of Zuraffa v8](1-overview-the-hand-written-runtime-kernel-of-zuraffa-v8) — the architectural frame if you want the big picture first.
- [The Three-Layer Stack: Kernel, Generator, Generated Apps](6-the-three-layer-stack-kernel-generator-generated-apps) — understand where this kernel sits and why the dependency floor exists.