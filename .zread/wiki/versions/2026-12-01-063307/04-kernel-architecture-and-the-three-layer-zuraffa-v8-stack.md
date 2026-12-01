This page is the map before the territory. It explains **why `zuraffa_core` exists as a separate package**, how it sits inside a three-layer generation architecture, and how the kernel's own internal layers stack from typed foundations up to a deterministic proof harness. The goal is architectural orientation: after reading this page you should understand the boundaries of the hand-written runtime, the single rule that governs every dependency, and the path a single operation takes through the kernel — enough to navigate the deep-dive pages that follow with a mental model already in place.

## The Three-Layer Stack: Generation Split from Execution

Zuraffa v8 is built on one organizing decision: **generation is separated from execution**. Rather than a framework that mixes hand-written runtime with generated glue, the stack assigns each concern to exactly one layer, and each layer is written by a distinct author — humans for the two lowest layers, a generator for everything above. The runtime kernel you are reading (`zuraffa_core`) is **Layer 1**, the only hand-written runtime in the entire stack; the generator (`zuraffa_codegen`) is Layer 2; and every application, UI binding, and plugin is Layer 3, emitted mechanically from the kernel's descriptor types. The consequence is a hard guarantee: if a change needs runtime behavior, it lives in this package or it does not exist.

```mermaid
graph TD
    subgraph L3["Layer 3 — Generated (written by the generator)"]
        A["zuraffa · zuraffa_flutter · zuraffa_* plugins"]
    end
    subgraph L2["Layer 2 — Generator (written by humans)"]
        B["zuraffa_codegen · 100% code_builder output"]
    end
    subgraph L1["Layer 1 — Runtime Kernel (written by humans, THIS repo)"]
        C["zuraffa_core · Result/UseCase/Signals/Store/Pipeline/WAL"]
    end
    A -->|targets descriptor types| B
    B -->|emits from| C
    C -.->|zero tool-time deps| D["zorphy_annotation · meta · logging"]
```

The dependency arrows all point **downward and inward**: Layer 3 is generated *from* Layer 2, which is generated *from* Layer 1's descriptor types. Nothing in Layer 1 depends on anything above it, and in particular the kernel carries **no Flutter dependency**, because it must run anywhere the generated layer runs — including AOT-compiled server and CLI targets where `dart:mirrors` and the Flutter engine are absent.

| Layer | Package | Written by | Owns |
| --- | --- | --- | --- |
| 1 — runtime kernel | **`zuraffa_core`** (this repo) | humans | the types the generator targets |
| 2 — generator | `zuraffa_codegen` | humans; emits 100% `code_builder` | the emission logic |
| 3 — generated apps, UI, plugins | `zuraffa`, `zuraffa_flutter`, `zuraffa_*` | the generator | concrete applications |

Sources: [README.md](../../../../README.md#L56-L74), [AGENTS.md](../../../../AGENTS.md#L1-L6), [zuraffa_core.dart](../../../../lib/zuraffa_core.dart#L1-L7)

## What Layer 1 Actually Owns

The kernel is deliberately tiny, but it is not thin: it owns every primitive the generator is allowed to target. These fall into a small number of families — a **sealed failure/result union** (`Result`, `Ok`, `Err`, `AppFailure` and its typed variants), the **use-case base classes** that gate one unit of behavior behind a cancellation checkpoint, the **owner-keyed reactive graph** (`ZfaSignal`, `ZfaComputed`, `ZfaEffect`), the **normalized entity store** with its reflection-free `ZorphyEntityDescriptor` seam, the **typed middleware onion**, and the **WAL/outbox durability primitives**. The public surface is not "everything in `lib/`" — it is an explicit allowlist of exports pinned by a release test, so adding a public type is a deliberate, reviewable act rather than an accident of file placement.

| Surface | Representative types | Architectural role |
| --- | --- | --- |
| Failures | `Result`, `Ok`, `Err`, `AppFailure` | sealed success/failure union that cannot carry a raw exception |
| Use cases | `ZfaUseCase`, `ZfaSyncUseCase`, `ZfaStreamUseCase`, `ZfaBackgroundUseCase` | one unit of behavior, cancellation checked before the body |
| Signals | `ZfaSignal`, `ZfaComputed`, `ZfaEffect`, `zfaBatch` | owner-keyed reactive graph, no leak on owner collection |
| State | `AsyncSlice`, `ZfaFeatureState`, `PatchDraft` | normalized async state keyed by entity identity |
| Store | `ZfaStore`, `ZfaQuery`, `ZfaDocument`, `ZfaTypeRegistry` | reactive normalized store addressed by descriptor, never reflection |
| Pipeline | `ZfaPipeline`, `ZfaMiddleware`, built-in middlewares | deterministic typed onion around one handler |
| Durability | `ZfaWalJournal`, `ZfaSupervisor`, `ZfaSyncOutbox` | write-ahead log, supervision, at-least-once sync outbox |
| Context | `ZfaContext`, `CancellationToken`, `CostBudget` | trace identity, deadlines, cooperative cancellation, budget |
| Proof | `ZfaProofHarness`, `ZfaWorldDifferentialGate`, `ZfaSignalLeakDetector`, `ZfaVirtualClock` | deterministic, mutation-killing proofs for generated code |

Sources: [README.md](../../../../README.md#L99-L115), [zuraffa_core.dart](../../../../lib/zuraffa_core.dart#L9-L35)

## Anatomy of the Kernel: Six Internal Layers

Inside Layer 1 the code is itself stratified. Reading the `lib/src/` tree as a stack — from the primitives everything else imports, up to the machinery that proves the whole thing works — reveals six tiers. The lower tiers have almost no internal dependencies; each higher tier composes the ones beneath it. This is the single most useful thing to internalize before diving into any one subsystem, because it tells you which pages are prerequisites for which.

```mermaid
graph BT
    P["Proof · zfa_proof, harness, fuzz, differential gate"]
    D["Durability · wal, sync outbox, link"]
    M["Composition · pipeline, cache, reaction bus"]
    S["State & Reactivity · signals, store, feature state"]
    E["Execution · usecase, controller, context"]
    F["Foundation · result, app_failure"]
    P --> D --> M --> S --> E --> F
```

The **foundation tier** is `Result` and `AppFailure`: a `sealed` union with exactly two shapes (`Ok`/`Err`) where the failure type parameter `F` is bounded by `AppFailure`, so a `Result` can *only* carry a typed kernel failure and a `switch` over it is exhaustive with no default arm. Everything above depends on this tier because "typed failures only" is the contract the whole kernel is built to keep. The **execution tier** adds `ZfaContext` (the ambient scope carrying trace id, deadline, cancellation token, and cost budget) and the use-case templates whose `call` method runs `ctx.throwIfDone()` *before* delegating to `execute`, so a cancelled context unwinds with a typed failure and never runs the operation body.

The **state and reactivity tier** layers the owner-keyed signal graph and the normalized store on top of execution; the store's every mutation bumps an owner-keyed `ZfaSignal` revision, so the store is "one more dependency" in the same reactive graph. The **composition tier** wraps behavior in the deterministic middleware onion and adds caching and the reaction bus. The **durability tier** adds the write-ahead journal, supervisor, and sync outbox. Finally the **proof tier** — virtual clock, leak detector, fuzz runner, differential gate, and the seeded-mutant harness — sits on top and is the machinery that demonstrates the lower tiers actually behave. The dependency arrows in the invariant checker and the `import` graph both confirm this direction: `result.dart` imports only the annotation package and `app_failure`; `zfa_context.dart` imports the failure tier; the controller imports context, failure, signals, state, and usecase together.

Sources: [result.dart](../../../../lib/src/failure/result.dart#L6-L42), [zfa_context.dart](../../../../lib/src/context/zfa_context.dart#L7-L18), [zfa_usecase.dart](../../../../lib/src/usecase/zfa_usecase.dart#L23-L34), [zfa_store.dart](../../../../lib/src/store/zfa_store.dart#L8-L27), [zfa_proof.dart](../../../../lib/src/proof/zfa_proof.dart#L1-L19)

## The Dependency Floor and the Sealed Surface

Two rules constrain the entire kernel more tightly than any other, and both are mechanically enforced rather than left to discipline. The **dependency floor** states that the kernel's runtime dependencies are exactly `zorphy_annotation`, `meta`, and `logging` — nothing else. The published manifest lists precisely those three, and the release gate fails on the introduction of any other runtime package, with `analyzer`, `code_builder`, `dart_style`, `build_runner`, `vm_service`, `hive_ce`, `get_it`, `http`, and `args` called out by name as forbidden. This is what keeps Layer 1 a *runtime* with **zero tool-time dependencies**: the code-generation toolchain lives entirely in Layer 2.

The **sealed surface** rule states that the public API is an allowlist, not a namespace. `lib/zuraffa_core.dart` enumerates every public export, and `test/release/public_surface_test.dart` pins that list, so widening the API requires editing the test in the same change. Complementing this, the default posture for public types is `sealed`/`final`/`@immutable`, and the invariant gate rejects any identifier ending in `Impl` anywhere under `lib/` — because concrete implementations are generated by `zuraffa_codegen`, never hand-written in the kernel.

| Rule | Mechanism | What it prevents |
| --- | --- | --- |
| Dependency floor | manifest + `tool/check_invariants.dart` (the `dependency_boundary_test.dart` gate is planned, not present yet) | pulling tool-time or UI packages into the runtime |
| Public surface allowlist | `zuraffa_core.dart` + `public_surface_test.dart` | accidental API widening |
| Sealed by default | `sealed`/`final`/`@immutable` convention | uncontrolled subtyping of kernel types |
| Zero `*Impl` | `tool/check_invariants.dart` | hand-written implementations leaking into Layer 1 |
| Typed failures only | `AppFailure` bound + `AppFailure.from` seam | raw exceptions crossing a wire boundary |

Sources: [AGENTS.md](../../../../AGENTS.md#L8-L15), [pubspec.yaml](../../../../pubspec.yaml#L9-L12), [check_invariants.dart](../../../../tool/check_invariants.dart#L3-L29), [zuraffa_core.dart](../../../../lib/zuraffa_core.dart#L4-L6)

## The Path of One Operation

The clearest way to see the layers cooperate is to follow a single dispatch from intent to result. A `ZfaController` binds a feature's normalized state to the reactive graph and runs every transition through a use case; its `dispatch` sets the status signal to `AsyncSliceLoading` *synchronously* (before the first `await`, so a caller sees the in-flight state immediately), then calls the use case, which runs the context checkpoint before `execute`. Any typed `AppFailure` — or any raw error a use case lets escape — is normalized through `AppFailure.from` at the controller boundary and returned as an `Err`; the controller never rethrows a raw exception. The status signal then moves to `AsyncSliceReady` or `AsyncSliceFailed`, and because that signal is owner-keyed, any computed or effect that read it recomputes.

```mermaid
sequenceDiagram
    participant Caller
    participant Ctrl as ZfaController
    participant UC as ZfaUseCase
    participant Ctx as ZfaContext
    participant Sig as ZfaSignal(status)
    Caller->>Ctrl: dispatch(intent, ctx)
    Ctrl->>Sig: value = AsyncSliceLoading (sync)
    Ctrl->>UC: call(intent, ctx)
    UC->>Ctx: throwIfDone()
    alt context done
        Ctx-->>UC: throw typed AppFailure
        UC-->>Ctrl: AppFailure
    else context live
        UC->>UC: execute(intent, ctx)
        UC-->>Ctrl: D data
    end
    alt success
        Ctrl->>Sig: value = AsyncSliceReady
        Ctrl-->>Caller: Result.ok(data)
    else typed failure
        Ctrl->>Ctrl: AppFailure.from(error, st)
        Ctrl->>Sig: value = AsyncSliceFailed
        Ctrl-->>Caller: Result.err(failure)
    end
```

Note the two normalization seams working together: the use case's `call` converts a done context into a typed failure *before* work begins, and the controller's `catch` converts anything that still escapes into a typed failure *after* work completes. Between them, no raw exception can reach the caller — the "typed failures only" contract holds by construction, not by convention.

Sources: [zfa_controller.dart](../../../../lib/src/controller/zfa_controller.dart#L13-L89), [zfa_usecase.dart](../../../../lib/src/usecase/zfa_usecase.dart#L26-L34), [zfa_context.dart](../../../../lib/src/context/zfa_context.dart#L76-L87), [app_failure.dart](../../../../lib/src/failure/app_failure.dart#L17-L31)

## How the Kernel Proves Itself

The top tier is unusual for a runtime: the kernel ships its own **deterministic proof harness** as part of its public surface. Rather than trusting tests that depend on wall-clock time or real I/O, the proof layer provides a `ZfaVirtualClock` (deterministic virtual time), a `ZfaSignalLeakDetector` (weak-reference leak detection over an owner's reactive island), a `ZfaBoundaryFuzzRunner` (descriptor-derived malformed-input coverage of an entity's wire boundary), a `ZfaWorldDifferentialGate` (world-vs-real parity over a behavior program), and a `ZfaProofHarness` (the seeded-mutant table that proves the probe suite can tell a defect from the original). This tier exists because Layer 3 is generated: the only way to trust mechanically-emitted code is to give the generator primitives that make correctness *demonstrable* rather than asserted.

This proof philosophy extends into CI, where every pull request runs a fail-closed battery: the invariants gate (zero `*Impl`, zero forbidden imports), a 100%-line-coverage gate, a 100%-mutation-kill gate scoped to the PR diff, the runnable-example gate, and the analyze/format/test trio. The architecture and the quality gates are the same idea expressed at two scales — the kernel is small, sealed, and dependency-free precisely so that it can be *proven* exhaustively, and the proof harness is the in-code half of that same commitment.

Sources: [zfa_proof.dart](../../../../lib/src/proof/zfa_proof.dart#L1-L19), [ci.yaml](../../../../.github/workflows/ci.yaml#L7-L95), [AGENTS.md](../../../../AGENTS.md#L17-L22)

## Where to Go Next

With the layer map in hand, the natural progression is to make the boundaries concrete, then descend into each tier. Start by reading the rules that keep the layers honest in [Non-Negotiable Kernel Rules and Dependency Boundaries](05-non-negotiable-kernel-rules-and-dependency-boundaries.md), then ground yourself in the foundation tier with [Sealed Result and AppFailure Type Hierarchy](06-sealed-result-and-appfailure-type-hierarchy.md). From there, follow the execution tier through [Hierarchical ZfaContext and Cooperative Checkpoints](07-hierarchical-zfacontext-and-cooperative-checkpoints.md) and the use-case/controller pages, then move up into reactivity, composition, durability, and finally the proof harness. If you learn best by running code, read [Running the Executable Example](03-running-the-executable-example.md) alongside this page to see the layers execute end to end.