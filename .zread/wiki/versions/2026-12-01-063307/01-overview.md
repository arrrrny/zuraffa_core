This page is the entry point to the `zuraffa_core` wiki. It answers three questions a newcomer needs settled before reading anything else: **what this package is**, **what it contains**, and **what it refuses to contain**. Everything here is verified against the repository at `8.0.0-dev` — the code snippets in the README are asserted by a runnable program, not illustrative fiction. Deeper treatment of each subsystem lives in the Deep Dive pages linked at the end.

Sources: [README.md](../../../../README.md#L1-L36), [example/README.md](../../../../example/README.md#L1-L13)

## What This Package Is

`zuraffa_core` is **the only hand-written runtime in the Zuraffa v8 stack**. The higher-level packages — `zuraffa`, `zuraffa_flutter`, and every plugin — are emitted by `zuraffa_codegen` *from this kernel's descriptor types*, which produces a hard rule with practical consequences for you: if a behaviour needs runtime semantics, it must exist here or it does not exist at all. That single constraint explains nearly every design decision in the codebase, from the sealed type hierarchies to the absence of any Flutter import.

Sources: [README.md](../../../../README.md#L5-L10), [AGENTS.md](../../../../AGENTS.md#L5-L6)

The package is deliberately tiny and dependency-free at runtime. Its entire declared dependency set is three packages — `zorphy_annotation`, `meta`, and `logging` — against a Dart SDK floor of `^3.8.0`. There is no Flutter, no `analyzer`, no `code_builder`, and no service locator; the kernel has to run anywhere the generated layer runs, including AOT-compiled server and CLI targets.

Sources: [pubspec.yaml](../../../../pubspec.yaml#L6-L12), [README.md](../../../../README.md#L66-L74)

## The Three-Layer Stack

Before the module list makes sense, you need the layering. Zuraffa v8 separates *generation* from *execution*, and the arrow of dependency points strictly upward: the generated layer depends on the kernel, and the kernel depends on nothing but its annotation floor. The diagram below shows the whole stack; read it bottom-up, since each layer only knows about the one beneath it.

```mermaid
flowchart TB
    subgraph L3["Layer 3 — generated, never hand-written"]
        A["zuraffa"]
        B["zuraffa_flutter"]
        C["zuraffa_* plugins"]
    end
    subgraph L2["Layer 2 — generator"]
        D["zuraffa_codegen<br/>100% code_builder output"]
    end
    subgraph L1["Layer 1 — zuraffa_core, hand-written"]
        E["Result / AppFailure"]
        F["Use cases + ZfaController"]
        G["Signals + ZfaStore"]
        H["Pipeline + Cache + ReactionBus"]
        I["WAL + Outbox + Link"]
        J["Proof harness"]
    end
    subgraph L0["Dependency floor"]
        K["zorphy_annotation"]
        L["meta"]
        M["logging"]
    end
    D -->|"emits"| A
    D -->|"emits"| B
    D -->|"emits"| C
    A --> E
    B --> G
    C --> H
    E --> K
    G --> K
    H --> L
    I --> M
    J --> K
```

| Layer | Package | Authored by | What it owns |
| --- | --- | --- | --- |
| 1 — runtime kernel | **`zuraffa_core`** | humans, in this repo | every type the generator targets |
| 2 — generator | `zuraffa_codegen` | humans; emits only `code_builder` output | the emission itself |
| 3 — apps, UI, plugins | `zuraffa`, `zuraffa_flutter`, `zuraffa_*` | the generator | your application |

Sources: [README.md](../../../../README.md#L56-L74), [AGENTS.md](../../../../AGENTS.md#L1-L6)

## The Public Surface at a Glance

The kernel exports exactly **27 files** from a single barrel, and that list is an allowlist pinned by a release test rather than a convenience re-export. Adding an export is therefore a deliberate act that updates the test in the same change. The table below is the whole surface, grouped by the concern it serves — each row maps to a Deep Dive page.

Sources: [lib/zuraffa_core.dart](../../../../lib/zuraffa_core.dart#L1-L35), [AGENTS.md](../../../../AGENTS.md#L10-L10)

| Surface | Key types | What it gives a beginner |
| --- | --- | --- |
| Failures | `Result`, `Ok`, `Err`, `AppFailure` + 10 typed variants | success/failure as a sealed union that cannot carry a raw exception |
| Use cases | `ZfaUseCase`, `ZfaSyncUseCase`, `ZfaStreamUseCase`, `ZfaBackgroundUseCase` | one unit of behaviour, with cancellation checked before the body runs |
| Controller + state | `ZfaController`, `ZfaFeatureState`, `AsyncSlice`, `PatchDraft` | normalized async state for one feature |
| Signals | `ZfaSignal`, `ZfaComputed`, `ZfaEffect`, `zfaBatch` | a synchronous reactive graph that leaks nothing when the owner dies |
| Store | `ZfaStore`, `ZfaQuery`, `ZfaDocument`, `ZfaTypeRegistry` | reactive, normalized entities addressed by descriptor, never by reflection |
| Pipeline | `ZfaPipeline`, `ZfaMiddleware`, policy/retry/telemetry/dedupe layers | a deterministic typed onion around one handler |
| Durability | `ZfaWalJournal`, `ZfaSupervisor`, `ZfaSyncOutbox` | write-ahead log, supervision, at-least-once sync |
| Boundaries | `ZfaLink`, wire codecs | typed encode/decode at the trust boundary |
| Proof | `ZfaProofHarness`, `ZfaVirtualClock`, `ZfaSignalLeakDetector`, `ZfaBoundaryFuzzRunner`, `ZfaWorldDifferentialGate` | deterministic proofs that kill mutants |

Sources: [README.md](../../../../README.md#L99-L115), [lib/src/proof/zfa_proof.dart](../../../../lib/src/proof/zfa_proof.dart#L1-L19)

## Repository Map

The source tree is organized one directory per concern, and the directory name is the same name you will see in the wiki catalog. Generated `.zorphy.dart` parts sit beside their hand-written parents and must never be edited by hand — regenerate them with `build_runner`.

```
lib/
├── zuraffa_core.dart        # the 27-export allowlist barrel
└── src/
    ├── failure/             # Result, Ok, Err, AppFailure (+ generated union leaves)
    ├── context/             # ZfaContext, CancellationToken, CostBudget
    ├── usecase/             # the four use-case templates
    ├── controller/          # ZfaController
    ├── state/               # AsyncSlice, ZfaFeatureState
    ├── signals/             # ZfaSignal, ZfaComputed, ZfaEffect, zfaBatch
    ├── store/               # ZfaStore, ZfaQuery, ZfaDocument, ZfaTypeRegistry, adapters
    ├── pipeline/            # ZfaPipeline, ZfaMiddleware, built-ins, ZfaReactionBus
    ├── cache/               # CachePolicy, ZfaStoreCacheMiddleware
    ├── wal/                 # ZfaWalJournal, ZfaSupervisor
    ├── sync/                # ZfaSyncOutbox
    ├── link/                # ZfaLink transports
    └── proof/               # virtual clock, leak detector, fuzz runner, differential gate
example/                     # runnable console tour of the whole surface
test/                        # 39 test files: unit/, release/, smoke
tool/check_invariants.dart   # ZFC-001 static gate
scripts/                     # coverage, mutation and example gates
```

Sources: [lib/zuraffa_core.dart](../../../../lib/zuraffa_core.dart#L9-L35), [mutation-scope.xml](../../../../mutation-scope.xml#L21-L48)

## How a Request Moves Through the Kernel

One more prerequisite makes the module list click: the kernel is not a framework you configure, it is a **pipeline of small typed seams** that a generated application composes. A single user intent typically traverses five of them in a fixed order — the context checkpoint first, then the middleware onion, then the use case body, then the store, with failures normalized at every hop. The diagram is the mental model to carry into the Deep Dive pages.

```mermaid
flowchart LR
    I["Intent"] --> C["ZfaContext<br/>throwIfDone"]
    C --> P["ZfaPipeline<br/>middleware onion"]
    P --> U["UseCase.execute"]
    U --> S["ZfaStore<br/>revision bump"]
    S --> R["Signals / Documents<br/>recompute"]
    U -->|"throws AppFailure"| N["AppFailure.from<br/>normalize"]
    P -->|"returns"| R2["Result"]
    N --> R2
```

Sources: [lib/src/usecase/zfa_usecase.dart](../../../../lib/src/usecase/zfa_usecase.dart#L23-L34), [lib/src/pipeline/zfa_middleware.dart](../../../../lib/src/pipeline/zfa_middleware.dart#L28-L64)

## Rules the Kernel Enforces For You

These are not conventions to remember; they are **CI gates that fail closed** on every pull request and every push to `master`. The practical benefit for a beginner is that a mistake surfaces in minutes with a named gate, not in code review six months later.

| Rule | Enforced by |
| --- | --- |
| Runtime deps are `zorphy_annotation`, `meta`, `logging` only | dependency boundary test |
| Public surface is an allowlist | `test/release/public_surface_test.dart` |
| Zero `*Impl` identifiers, zero Flutter/analyzer/`code_builder` imports in `lib/` | `dart run tool/check_invariants.dart` |
| 100% of `lib/` executable lines covered | `scripts/check_coverage.sh --min 100` |
| 100% of scoped mutants killed; every new lib file added to `mutation-scope.xml` | `scripts/mutation_gate.sh` |
| `dart analyze --fatal-infos`, `dart format --set-exit-if-changed`, `dart test` | `.github/workflows/ci.yaml` |
| The example builds, runs, and prints its success line | `scripts/check_example.sh` |

Sources: [README.md](../../../../README.md#L379-L394), [tool/check_invariants.dart](../../../../tool/check_invariants.dart#L1-L12)

## Before You Start

You need the Dart SDK `^3.8.0` and nothing else. The package is not yet on pub.dev, so you depend on it by path or git while the `8.0.0-dev.N` fleet line is in prerelease; note also that the version number is cut by the fleet's own publish scripts rather than by hand-editing `pubspec.yaml`, so do not bump it yourself.

Sources: [README.md](../../../../README.md#L76-L97), [README.md](../../../../README.md#L418-L434)

## Where to Go Next

The catalog is ordered so each page depends only on the ones before it. Follow it in sequence for a first pass:

1. [Quick Start](02-quick-start.md) — install the kernel and write your first `Result`-returning function.
2. [Running the Executable Example](03-running-the-executable-example.md) — run `example/` and read what each section asserts.
3. [Kernel Architecture and the Three-Layer Zuraffa v8 Stack](04-kernel-architecture-and-the-three-layer-zuraffa-v8-stack.md) — the layering in full detail.
4. [Non-Negotiable Kernel Rules and Dependency Boundaries](05-non-negotiable-kernel-rules-and-dependency-boundaries.md) — the constraints and the gates that enforce them.

From there, the Deep Dive section splits by subsystem: failures and context first ([Sealed Result and AppFailure Type Hierarchy](06-sealed-result-and-appfailure-type-hierarchy.md)), then use cases and controllers, signals and the store, pipelines and caching, durability and links, and finally the proof harness and release workflow.