`zuraffa_core` is the **only hand-written runtime** in the Zuraffa v8 framework. Everything else in the stack — the `zuraffa` app package, `zuraffa_flutter`, and every plugin — is emitted by a generator from the descriptor types this package defines. That single fact explains the whole design: because a change to runtime behaviour must live here or not exist at all, the kernel is small, sealed, reflection-free, and dependency-starved on purpose. This page is the map: what the package is, what it contains, which rules hold it in shape, and where to go next.

Sources: [pubspec.yaml](pubspec.yaml#L1-L11), [README.md](README.md#L5-L10), [AGENTS.md](AGENTS.md#L1-L6)

## The Three-Layer Stack, and Why Layer 1 Is Tiny

Zuraffa v8 splits *generation* from *execution*. Layer 1 is this repository, written by humans. Layer 2 is `zuraffa_codegen`, also written by humans, which emits 100% `code_builder` output. Layer 3 is everything the generator produces: applications, Flutter UI, and plugins. Layer 1 is deliberately the smallest of the three and owns only the types the generator *targets* — the result union, the use-case base classes, the reactive graph, the normalized store with its reflection-free descriptor seam, the middleware onion, and the durability primitives.

```mermaid
graph TD
    subgraph L1["Layer 1 — hand-written (this repo)"]
        K["zuraffa_core<br/>runtime kernel + descriptor vocabulary"]
    end
    subgraph L2["Layer 2 — hand-written generator"]
        G["zuraffa_codegen<br/>emits code_builder output only"]
    end
    subgraph L3["Layer 3 — generated"]
        A["zuraffa / zuraffa_flutter"]
        P["zuraffa_* plugins"]
    end
    K -->|"descriptor types are the target"| G
    G -->|"emits"| A
    G -->|"emits"| P
    A -->|"depends on"| K
    P -->|"depends on"| K
```

The consequence is a hard rule with no exceptions: **if a change needs runtime behaviour, it lives in this kernel or it does not exist.** There is no second place to put it. That is also why the kernel carries no Flutter dependency and no code generator at runtime — it has to run anywhere the generated layer runs, including AOT-compiled server and CLI targets.

Sources: [README.md](README.md#L56-L74), [AGENTS.md](AGENTS.md#L5-L6), [lib/zuraffa_core.dart](lib/zuraffa_core.dart#L1-L7)

## The Kernel at a Glance

The public surface is a single library file with 30 re-exports, grouped into twelve coherent areas. Each area is a self-contained concern with its own source directory under `lib/src/`, and each is a chapter in the Deep Dive catalog.

| Surface | Representative types | What it gives you | Where it lives |
| --- | --- | --- | --- |
| Failures | `Result`, `Ok`, `Err`, `AppFailure` (+ 10 typed variants) | A sealed success/failure union that cannot carry a raw exception | `lib/src/failure/` |
| Context | `ZfaContext`, `CancellationToken`, `CostBudget` | Trace ids, deadlines, cooperative cancellation, monotonic budget | `lib/src/context/` |
| Use cases | `ZfaUseCase`, `ZfaSyncUseCase`, `ZfaStreamUseCase`, `ZfaBackgroundUseCase` | One unit of behaviour, cancellation checked before the body runs | `lib/src/usecase/` |
| Signals | `ZfaSignal`, `ZfaComputed`, `ZfaEffect`, `zfaBatch` | Owner-keyed reactive graph, no leak on owner collection | `lib/src/signals/` |
| State | `AsyncSlice`, `ZfaFeatureState`, `PatchDraft` | Async state keyed by entity identity | `lib/src/state/` |
| Store | `ZfaStore`, `ZfaQuery`, `ZfaDocument`, `ZfaTypeRegistry` | Reactive normalized store addressed by descriptor, never by reflection | `lib/src/store/` |
| Pipeline | `ZfaPipeline`, `ZfaMiddleware`, `PolicyMiddleware`, `RetryMiddleware`, `TelemetryMiddleware`, `DedupeMiddleware` | Deterministic typed onion around one handler | `lib/src/pipeline/` |
| Reactions | `ZfaReactionBus`, `ZfaReaction` | Cascading intent reactions with depth and cycle guards | `lib/src/pipeline/` |
| Durability | `ZfaWalJournal`, `ZfaSupervisor`, `ZfaSyncOutbox` | Write-ahead log, supervision, at-least-once sync outbox | `lib/src/wal/`, `lib/src/sync/` |
| Boundaries | `ZfaLink`, `ZfaDocument`, async-slice wire codecs | Typed encode/decode at the trust boundary | `lib/src/link/` |
| Proof | `ZfaProofHarness`, `ZfaWorldDifferentialGate`, `ZfaSignalLeakDetector`, `ZfaBoundaryFuzzRunner`, `ZfaVirtualClock` | Deterministic, mutation-killing proofs for generated code | `lib/src/proof/` |
| Codegen seams | `ZfaPluginContract`, `ZfaLayerSpec`, `ClockService` & friends | A pinned ABI and a descriptor vocabulary for self-host generation | `lib/src/plugin/`, `lib/src/layer/`, `lib/src/service/` |

Sources: [lib/zuraffa_core.dart](lib/zuraffa_core.dart#L9-L38), [README.md](README.md#L99-L115), [lib/src](lib/src)

## Project Structure

The repository is four concentric concerns: the kernel sources, the release gates that pin them, the runnable example that exercises them, and the contributor contract that explains them.

```
zuraffa_core/
├── lib/
│   ├── zuraffa_core.dart        # the allowlisted public surface (30 exports)
│   └── src/                     # 14 concern directories, 42 Dart files
│       ├── failure/  context/  usecase/  signals/
│       ├── state/    store/    pipeline/ controller/
│       ├── cache/    wal/      sync/     link/
│       └── proof/    plugin/   layer/    service/
├── test/
│   ├── unit/                    # mirrors lib/src one directory at a time
│   └── release/                 # dependency floor, surface allowlist, wire matrix
├── tool/check_invariants.dart   # zero-*Impl, zero-Flutter/analyzer/code_builder
├── scripts/                     # coverage, mutation, example, publish gates
├── example/                     # self-checking console program (a test, not a demo)
├── mutation-scope.xml          # the sweep manifest: the whole of lib/
├── AGENTS.md                    # the contributor authority
└── .github/workflows/ci.yaml    # the merge gates
```

The `test/unit/` tree mirrors `lib/src/` directory for directory, and `test/release/` holds the gates that are about the package rather than about a feature. The `example/` package is not documentation garnish: it depends on the kernel by path and asserts every outcome, so it fails loudly the moment the kernel regresses.

Sources: [get_dir_structure](lib/src), [test](test), [example/README.md](example/README.md#L1-L15), [mutation-scope.xml](mutation-scope.xml#L1-L17)

## The Four Non-Negotiable Rules

Four rules shape every file in `lib/`. They are not style preferences; each one is enforced by a gate that fails the build.

**The dependency floor.** Runtime dependencies are `zorphy_annotation`, `meta` and `logging`. Nothing else — in particular no `analyzer`, `code_builder`, `build_runner`, `http` or `get_it`. The gate reads both `pubspec.yaml` *and* every `package:` import under `lib/`, so a transitively-available package cannot slip in unnoticed.

**The surface is an allowlist.** `lib/zuraffa_core.dart` is pinned by a release test. Adding an export is a deliberate act that updates the test in the same pull request.

**Sealed by default, typed failures only.** Public types are `sealed`, `final` or `@immutable` unless a written reason exists. Failure is always a typed `AppFailure` subtype; a raw exception never crosses a boundary. This is why `Result<T, F extends AppFailure>` bounds its failure parameter — the type system makes a raw exception unrepresentable.

**Zero tool-time behaviour.** No `StringBuffer`, no `*Impl` identifiers, no Flutter import. Since any Dart emitted at runtime would have to come from `code_builder`, in practice this package emits nothing at runtime.

| Rule | Enforcing gate |
| --- | --- |
| Dependency floor | `test/release/dependency_boundary_test.dart` |
| Surface allowlist | `test/release/public_surface_test.dart` |
| Zero `*Impl`, zero Flutter/analyzer/code_builder | `dart run tool/check_invariants.dart` |
| 100% executable-line coverage of `lib/` | `scripts/check_coverage.sh --min 100` |
| 100% of scoped mutants killed | `scripts/mutation_gate.sh` |
| Analyze and format clean | `dart analyze --fatal-infos`, `dart format --set-exit-if-changed` |

Sources: [AGENTS.md](AGENTS.md#L8-L22), [test/release/dependency_boundary_test.dart](test/release/dependency_boundary_test.dart#L26-L52), [tool/check_invariants.dart](tool/check_invariants.dart#L3-L12), [README.md](README.md#L379-L394)

## How a Request Flows Through the Kernel

The layers are not a menu — they compose. A typical generated feature wires an intent into a use case, wraps that use case in a deterministic middleware onion, drives it from a pure-Dart controller, and publishes the outcome through the owner-keyed reactive graph. Cancellation, deadline and budget ride along in the context and are checked at every async boundary.

```mermaid
sequenceDiagram
    participant Caller
    participant Ctx as ZfaContext
    participant Pipe as ZfaPipeline
    participant MW as Middlewares
    participant UC as UseCase
    participant Store as ZfaStore
    participant Sig as ZfaSignal / Computed

    Caller->>Ctx: build root or child context
    Caller->>Pipe: run(intent, ctx, handler)
    Pipe->>MW: fold in declaration order (first = outermost)
    MW->>Ctx: throwIfDone() checkpoint
    MW->>UC: next(intent, ctx)
    UC->>Ctx: throwIfDone() before execute
    UC->>Store: read / upsert via descriptor
    Store->>Sig: bump revision
    Sig-->>Caller: recompute derived documents and effects
    UC-->>Pipe: value or typed AppFailure
    Pipe-->>Caller: Result&lt;O, AppFailure&gt;
```

Two properties make this composition trustworthy. The middleware list is copied into an unmodifiable view, so **no running pipeline can be rewired** and two pipelines built from the same list always intercept in the same order. And the context is immutable and hierarchical: a child derives a fresh span id under the same trace id, inherits a deadline it can never extend, gets a child cancellation token, and shares the parent's budget.

Sources: [lib/src/pipeline/zfa_middleware.dart](lib/src/pipeline/zfa_middleware.dart#L28-L56), [lib/src/context/zfa_context.dart](lib/src/context/zfa_context.dart#L7-L18), [lib/src/usecase/zfa_usecase.dart](lib/src/usecase/zfa_usecase.dart#L8-L32), [lib/src/store/zfa_store.dart](lib/src/store/zfa_store.dart#L10-L29)

## What Makes This Kernel Different From a Normal Dart Package

Three design commitments separate this package from an ordinary library, and each one is the reason a beginner should read the source rather than guess.

**Reflection-free by construction.** The store never inspects a runtime type. Keys, diffs, patches and wire codecs all flow through a registered `ZorphyEntityDescriptor`. That is what makes the kernel valid under AOT, where `dart:mirrors` does not exist.

**The owner is the garbage-collection root.** Every signal, computed and effect is keyed to an owner object through a global weak-keyed `Expando` plus a `WeakReference` back. When the owner is collected the whole reactive island becomes unreachable — and a proof primitive exists specifically to assert that no reference survives.

**Proofs, not just tests.** The proof layer ships a virtual clock, a signal leak detector, a boundary fuzz runner, a world-versus-real differential gate, and a seeded-mutant harness. The purpose is to show a probe suite can tell a defect from the original, which is a stronger claim than coverage.

Sources: [lib/src/store/zfa_store.dart](lib/src/store/zfa_store.dart#L13-L18), [lib/src/signals/zfa_signals.dart](lib/src/signals/zfa_signals.dart#L10-L16), [lib/src/proof/zfa_proof.dart](lib/src/proof/zfa_proof.dart#L1-L13)

## Your Reading Path

Start with installation and a first program, then move into the architecture chapters before diving into any single subsystem. Each link below is the next logical step from this page.

| Order | Page | Why here |
| --- | --- | --- |
| 1 | [Quick Start: Installing the Kernel and Running Your First Program](2-quick-start-installing-the-kernel-and-running-your-first-program) | Dependency-by-path setup and the smallest program that compiles |
| 2 | [Modelling Success and Failure with Result, Ok and Err](3-modelling-success-and-failure-with-result-ok-and-err) | The sealed union every other layer returns |
| 3 | [Writing a Use Case That Inherits Cancellation for Free](4-writing-a-use-case-that-inherits-cancellation-for-free) | The `call`/`execute` template you will subclass constantly |
| 4 | [Running and Verifying the Self-Checking Example](5-running-and-verifying-the-self-checking-example) | See the whole surface execute and assert itself |
| 5 | [The Three-Layer Stack: Kernel, Generator, Generated Apps](6-the-three-layer-stack-kernel-generator-generated-apps) | The architectural frame the rest of the Deep Dive assumes |
| 6 | [Non-Negotiable Rules: Dependency Floor, Sealed Types, Allowlisted Surface](7-non-negotiable-rules-dependency-floor-sealed-types-allowlisted-surface) | The constraints that explain every unusual choice |

If you already write Dart comfortably, skip to [The Three-Layer Stack: Kernel, Generator, Generated Apps](6-the-three-layer-stack-kernel-generator-generated-apps) and read [Non-Negotiable Rules: Dependency Floor, Sealed Types, Allowlisted Surface](7-non-negotiable-rules-dependency-floor-sealed-types-allowlisted-surface) immediately after — those two pages are the frame for all thirty-one chapters that follow.