This page is the hands-on capstone of the *Your First Kernel Programs* track. Having modelled success and failure with `Result`, `Ok` and `Err`, and written a use case that inherits cancellation, you will now **run the repository's own executable proof** — the `example/` package — and learn to read its output as a verification report. The example is deliberately built as a *test that happens to be a demo*: every section exercises real kernel code and asserts the outcome, so the program exits non-zero the instant the kernel stops behaving as documented. This page covers only how to build, run, and verify that example; the deeper mechanics of each surface live on their own catalog pages.

Sources: [README.md](example/README.md#L1-L16), [zuraffa_core_example.dart](example/bin/zuraffa_core_example.dart#L1-L8)

## What "Self-Checking" Actually Means

The entire example is driven by one tiny helper, `_check`, which throws a `StateError` the moment a condition is false. There is no test framework and no assertion library — just a boolean and a description. Because `main()` calls the eighteen section functions in sequence and only prints its success banner after the last one returns, a single failed `_check` aborts the whole run with a non-zero exit code and a message naming exactly what broke. This is what makes the program a *verification artifact* rather than a passive sample: the README's claims are enforced by executable code, not by prose that can silently rot.

Sources: [zuraffa_core_example.dart](example/bin/zuraffa_core_example.dart#L1314-L1322), [zuraffa_core_example.dart](example/bin/zuraffa_core_example.dart#L207-L228)

The diagram below shows the top-level control flow you are about to trigger. Each rectangle is a real function in the entry point; the diamond is the `_check` gate that every section funnels through.

```mermaid
flowchart TD
    A([dart run]) --> B[main]
    B --> C[_resultAndFailure]
    C --> D[_contextCancellationBudget]
    D --> E[_signals .. _layerSpec]
    E --> F{_check condition}
    F -- false --> X[throw StateError → exit non-zero]
    F -- true --> G{all 18 sections done?}
    G -- no --> E
    G -- yes --> H[print all example checks passed]
    H --> I([exit 0])
```

Sources: [zuraffa_core_example.dart](example/bin/zuraffa_core_example.dart#L207-L228), [zuraffa_core_example.dart](example/bin/zuraffa_core_example.dart#L1318-L1322)

## Prerequisites and How the Example Is Wired

The `example/` directory is a **separate Dart package** with its own `pubspec.yaml`, and it depends on the kernel by relative path (`zuraffa_core: path: ../`). That single line guarantees you always run against the working copy in this checkout, never a published version — so the example verifies *your* kernel, not someone else's. It also pins `zorphy_annotation: ^3.0.3` and pulls `zorphy`, `build_runner`, and `lints` as dev dependencies, because the example is genuinely generated code, not hand-written stand-ins.

Sources: [pubspec.yaml](example/pubspec.yaml#L1-L17), [README.md](example/README.md#L14-L15)

The example's layout is small and predictable. The `bin/` file is the runnable entry point, `lib/` holds the two Zorphy v3 declarations plus their generated `.g.dart` partners, and `build.yaml` switches on the `zorphy` builder while disabling the generic `source_gen` combining builder so only the v3 generator runs.

```
example/
├── README.md                     # the human-readable contract the code enforces
├── pubspec.yaml                  # path dep on ../ + zorphy_annotation ^3.0.3
├── build.yaml                    # enables zorphy:zorphy, disables source_gen
├── analysis_options.yaml         # unused_import / dead_code promoted to errors
├── bin/
│   └── zuraffa_core_example.dart # main() → 18 self-checking sections
└── lib/
    ├── product.dart              # @ZorphyEntity(principalKey: #id)  → $Product
    ├── product.g.dart            # generated Product / Descriptor / Patch / Fixtures
    ├── load_price_intent.dart    # @ZorphyIntent(replaySafe: true)  → $LoadPriceIntent
    └── load_price_intent.g.dart  # generated LoadPriceIntent
```

Sources: [build.yaml](example/build.yaml#L1-L8), [analysis_options.yaml](example/analysis_options.yaml#L1-L10), [product.dart](example/lib/product.dart#L1-L12)

## Step 1 — Build and Run in Three Commands

From inside the `example/` directory, the whole verification is three commands. First `dart pub get` resolves the path dependency and the pinned annotation package. Then `dart run build_runner build` invokes the Zorphy v3 generator to emit the `.g.dart` files. Finally `dart run` executes `bin/zuraffa_core_example.dart`, which runs all eighteen sections and prints the success banner. The example's own README and the entry-point doc comment both record this exact sequence, so there is a single canonical way to run it.

Sources: [README.md](example/README.md#L8-L12), [zuraffa_core_example.dart](example/bin/zuraffa_core_example.dart#L7-L8)

```mermaid
flowchart LR
    S([cd example]) --> P[dart pub get]
    P --> G[dart run build_runner build]
    G --> R[dart run]
    R --> V{prints all example checks passed?}
    V -- yes --> OK([verified])
    V -- no --> FAIL([a _check threw])
```

Sources: [README.md](example/README.md#L8-L12), [check_example.sh](scripts/check_example.sh#L40-L51)

## Step 2 — Understand What `build_runner` Generated

The build step is not optional decoration; the example's kernel calls only compile because the generator produced concrete types from the two abstract declarations. Before the build, `lib/product.dart` contains only `$Product`, an abstract class annotated `@ZorphyEntity(principalKey: #id)`. After the build, `lib/product.g.dart` contains the concrete `Product` class with `Product.descriptor`, `copyWith`, `lenses`, value equality, a `fromTrusted` constructor, and (further down the file) `ProductPatch` and `ProductWireFixtures` — exactly the surface the example then drives.

Sources: [product.dart](example/lib/product.dart#L1-L12), [product.g.dart](example/lib/product.g.dart#L1-L40), [README.md](example/README.md#L48-L51)

| Stage | What exists in `lib/` | What the example can call |
| --- | --- | --- |
| Before `build_runner` | `$Product` abstract declaration + `@ZorphyEntity` | nothing runnable — declaration only |
| After `build_runner` | `Product`, `ProductDescriptor`, `ProductFields`, `ProductPatch`, `ProductMockData`, `ProductWireFixtures` | `Product.descriptor`, `Product.fromTrusted(...)`, `ProductPatch.fromWire(...)`, `ProductWireFixtures.validMap(...)` |

Sources: [README.md](example/README.md#L42-L51), [zuraffa_core_example.dart](example/bin/zuraffa_core_example.dart#L1170-L1177)

## Step 3 — Read the Output as a Verification Report

When the run succeeds, the program prints one banner line per section followed by the terminal `all example checks passed`. Each banner (`== ... ==`) is a checkpoint you can scan to confirm a surface was exercised; the eighteen sections collectively tour the entire public surface. The table below is the map of what each printed section proves — use it to correlate a failure message back to the responsible area of the kernel.

Sources: [zuraffa_core_example.dart](example/bin/zuraffa_core_example.dart#L227-L247), [README.md](example/README.md#L17-L38)

| # | Printed section | Surface exercised |
| --- | --- | --- |
| 1 | `== Result / AppFailure ==` | `Result`, `Ok`, `Err`, all 10 `AppFailure` variants, `AppFailure.from` |
| 2 | `== Context / Cancellation / Budget ==` | `ZfaContext`, `CancellationToken`, `CostBudget` |
| 3 | `== Signals ==` | `ZfaSignal`, `ZfaComputed`, `ZfaEffect`, `zfaBatch` |
| 4 | `== Store ==` | `ZfaStore`, `ZfaQuery`, `ZfaDocument`, `ZfaTypeRegistry` |
| 5 | `== Store adapters ==` | `InMemoryZfaStore`, `FaultInjectingStoreAdapter`, `ZfaStoreOp` |
| 6 | `== Use cases ==` | `ZfaUseCase`, `ZfaSyncUseCase`, `ZfaStreamUseCase`, `ZfaBackgroundUseCase` |
| 7 | `== Pipeline ==` | `ZfaPipeline`, retry/telemetry/policy middleware, `intentDigest` |
| 8 | `== Cache middleware ==` | `ZfaStoreCacheMiddleware`, `CachePolicy` (4 variants) |
| 9 | `== Controller ==` | `ZfaController` status signal lifecycle |
| 10 | `== Feature state / AsyncSlice ==` | `ZfaFeatureState`, `AsyncSlice`, `PatchDraft`, `ZfaCodec` |
| 11 | `== Sync outbox ==` | `ZfaSyncOutbox`, `ZfaConflictStrategy`, `zfaMergeThreeWay` |
| 12 | `== WAL ==` | `ZfaWalJournal`, `ZfaSupervisor`, `ZfaWalRecord` |
| 13 | `== Reaction bus ==` | `ZfaReactionBus`, `ZfaReaction` cycle/depth guards |
| 14 | `== Links ==` | `LoopbackZfaLink`, `ZfaPatchDecoder` |
| 15 | `== Proof ==` | virtual clock, fuzz runner, differential gate, proof harness |
| 16 | `== Plugin contract ==` | `ZfaPluginContract` version pinning |
| 17 | `== Services ==` | `ClockService`, `RandomIdService`, `CryptoHashService`, `I18nService`, `SessionService` |
| 18 | `== Layer spec ==` | `ZfaLayerSpec`, `ZfaMisuseError`, descriptor enums |

Sources: [zuraffa_core_example.dart](example/bin/zuraffa_core_example.dart#L247-L1285), [README.md](example/README.md#L19-L38)

## How the Repository Verifies the Example Automatically

You do not have to remember the three commands — the repository wraps them in `scripts/check_example.sh`, which is the executable half of the docs deliverable. The script resolves dependencies, runs `dart analyze --fatal-infos` (so the promoted `unused_import`/`dead_code` errors in `analysis_options.yaml` fail the gate), runs the program capturing its output, and then requires the exact final line via `grep -qx 'all example checks passed'`. If the run exits non-zero, or the banner never appears, the script fails closed with exit 1. This same script is invoked by the dedicated `example` job in CI, so a green merge means the example genuinely built, analyzed, ran, and asserted.

Sources: [check_example.sh](scripts/check_example.sh#L15-L54), [ci.yaml](.github/workflows/ci.yaml#L196-L207)

| Gate step | Command | Failure mode it catches |
| --- | --- | --- |
| Resolve | `dart pub get` | broken path dependency or version pin |
| Analyze | `dart analyze --fatal-infos` | unused imports, dead code, any info-level lint |
| Run | `dart run` | a `_check` threw → non-zero exit |
| Confirm | `grep -qx 'all example checks passed'` | program ran but never reached its final assertion |

Sources: [check_example.sh](scripts/check_example.sh#L28-L51), [analysis_options.yaml](example/analysis_options.yaml#L3-L8)

## Troubleshooting the Run

Because the example fails fast and names the failing assertion, most problems are quick to localize. The banner printed immediately before the error tells you which of the eighteen sections aborted, and the `StateError` message tells you the exact condition. The table below maps the common symptoms to their cause and fix.

Sources: [zuraffa_core_example.dart](example/bin/zuraffa_core_example.dart#L1318-L1322), [check_example.sh](scripts/check_example.sh#L21-L24)

| Symptom | Likely cause | Fix |
| --- | --- | --- |
| `check_example: FAIL — no example/pubspec.yaml` | script run from wrong root | run `bash scripts/check_example.sh` from the repo root |
| `dart run` throws `StateError: example check failed: ...` | a `_check` condition was false | read the preceding `== section ==` banner + message to find the broken surface |
| `check_example: FAIL — the example never printed 'all example checks passed'` | a section aborted before the final line | treat as a real kernel regression, not a doc typo |
| analyzer errors on unused import / dead code | `analysis_options.yaml` promotes them to errors | remove the dead code; the gate runs with `--fatal-infos` |
| version solving fails on `zorphy_annotation` | the example pin drifted | keep `zorphy_annotation: ^3.0.3` aligned with the kernel |
| `dart pub get` cannot resolve `../` | run from outside `example/` | `cd example` first, or let the script `cd` for you |

Sources: [check_example.sh](scripts/check_example.sh#L21-L51), [pubspec.yaml](example/pubspec.yaml#L8-L16)

## Where to Go Next

You have now run and verified the kernel's own executable proof. The natural next step is to understand *why* the example is shaped as a separate, path-dependent, generated package — that is the subject of the three-layer stack. From there, the surfaces you just watched scroll by are each unpacked in depth.

- Continue with [The Three-Layer Stack: Kernel, Generator, Generated Apps](6-the-three-layer-stack-kernel-generator-generated-apps) to see how `example/` sits on top of the generator and the hand-written kernel.
- Revisit the foundations you exercised first in [Modelling Success and Failure with Result, Ok and Err](3-modelling-success-and-failure-with-result-ok-and-err) and [Writing a Use Case That Inherits Cancellation for Free](4-writing-a-use-case-that-inherits-cancellation-for-free).
- Then go deep on the union behind section 1 in [The Sealed Result Union and the AppFailure Variant Hierarchy](8-the-sealed-result-union-and-the-appfailure-variant-hierarchy), and on the proof harness behind section 15 in [Proof Primitives: Virtual Clock, Leak Detector, Fuzz Runner, Differential Gate](28-proof-primitives-virtual-clock-leak-detector-fuzz-runner-differential-gate).
- To see how this example gate fits the wider release process, read [CI Merge Gates: Invariants, 100% Coverage and Mutation Sweeps](32-ci-merge-gates-invariants-100-coverage-and-mutation-sweeps).