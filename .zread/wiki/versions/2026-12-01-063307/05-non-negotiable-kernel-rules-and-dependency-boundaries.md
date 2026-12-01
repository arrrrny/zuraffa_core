`zuraffa_core` is not an ordinary library that happens to have tests — it is a **constitutional runtime** whose constraints are mechanically enforced before any code merges. This page documents the rules a contributor must obey when touching the kernel, the dependency floor that keeps it a zero-tool-time runtime, and the CI gates that fail closed on any violation. Where the previous page described *what* the three-layer stack is, this page describes *what you may never break* while working inside Layer 1.

Sources: [AGENTS.md](../../../../AGENTS.md#L1-L25), [lib/zuraffa_core.dart](../../../../lib/zuraffa_core.dart#L1-L7)

## The Kernel's Constitutional Authority

The single premise from which every rule derives is that this package is **the only hand-written runtime** in the Zuraffa v8 stack. The higher layers — `zuraffa`, `zuraffa_flutter`, and every plugin — are *generated* by `zuraffa_codegen` from the descriptor types defined here. The corollary is absolute: if a change needs runtime behavior, it lives in this kernel or it does not exist. This is why the rules are non-negotiable rather than stylistic — they protect the one place where behavior is authored by hand, and they keep that surface small enough to be generated *from* reliably.

The authority chain is explicit: epic `arrrrny/zuraffa#2259` defines the three-layer architecture and its hard constraints, and `AGENTS.md` restates only the subset a contributor must apply when touching this package. The kernel's public entry point is a single `library;` directive with an explicit list of `export` statements — nothing is exposed by accident.

Sources: [AGENTS.md](../../../../AGENTS.md#L1-L10), [lib/zuraffa_core.dart](../../../../lib/zuraffa_core.dart#L1-L35)

## The Seven Non-Negotiable Rules

Every rule below is a constraint on *authorship*, and each maps to a concrete enforcement mechanism further down this page. Read the table as the contract; the sections that follow show the evidence that the contract is real.

| # | Rule | What it forbids | Enforced by |
|---|------|-----------------|-------------|
| 1 | **Dependency floor** | Any runtime package beyond `zorphy_annotation`, `meta`, `logging` | `pubspec.yaml` + invariant import scan |
| 2 | **Public surface is an allowlist** | Adding an export without updating its pin test | `test/release/public_surface_test.dart` |
| 3 | **Sealed by default** | Open, mutable public types without written reason | `sealed` / `final` / `base` / `@immutable` conventions |
| 4 | **Typed failures only** | `catch (e)` without `on`; raw exceptions across a wire | `AppFailure.from`, `Result<F extends AppFailure>` |
| 5 | **Zero `StringBuffer`** | Hand-emitting Dart at runtime | The kernel emits nothing at runtime |
| 6 | **Wire-capability matrix defined once** | A fix landing on one path but not all | Single matrix definition (field kind × codec/envelope/seeder) |
| 7 | **Analyze/test clean on every commit** | Any commit that breaks the gate | `dart analyze --fatal-infos`, `dart test` |

Sources: [AGENTS.md](../../../../AGENTS.md#L8-L15)

## Dependency Boundaries: The Floor

The dependency floor is the most mechanically verifiable rule. The declared runtime dependencies are exactly three, and a repository-wide scan of `lib/` confirms that **only** those three packages are ever imported — `zorphy_annotation` (19 imports), `meta` (9), and `logging` (1). The code-generation toolchain (`zorphy`, `build_runner`), test tooling (`test`, `coverage`, `mutation_test`), and `lints` all live under `dev_dependencies`, never in the runtime graph.

```mermaid
graph TD
    subgraph Runtime["Runtime dependency floor (allowed)"]
        ZA["zorphy_annotation<br/>^3.0.0-dev.10"]
        META["meta<br/>^1.19.0"]
        LOG["logging<br/>^1.3.0"]
    end
    subgraph Dev["Dev-only (never in lib/)"]
        Z["zorphy"]
        BR["build_runner"]
        T["test / coverage / mutation_test"]
    end
    subgraph Forbidden["Explicitly forbidden in lib/"]
        FL["package:flutter"]
        AN["package:analyzer"]
        CB["package:code_builder"]
    end
    CORE["zuraffa_core lib/"]
    CORE --> ZA
    CORE --> META
    CORE --> LOG
    CORE -. dev .-> Z
    CORE -. dev .-> BR
    CORE -. dev .-> T
    CORE == forbidden ==> FL
    CORE == forbidden ==> AN
    CORE == forbidden ==> CB
```

The forbidden set is not merely aspirational. `tool/check_invariants.dart` scans every `.dart` file under `lib/` and exits non-zero the moment it finds an `import`/`export` of `package:flutter`, `package:analyzer`, or `package:code_builder`. Note the precision of the check: it is a *static* import scan, so the boundary is enforced at the source level rather than trusting the dependency resolver alone. AGENTS.md names dedicated `dependency_boundary_test.dart` and `wire_capability_matrix_test.dart` files as the intended release gates; in the current tree only `public_surface_test.dart` is present under `test/release/`, so the floor is presently upheld structurally by `pubspec.yaml` plus the invariant scanner rather than by those two named test files.

Sources: [pubspec.yaml](../../../../pubspec.yaml#L9-L20), [tool/check_invariants.dart](../../../../tool/check_invariants.dart#L20-L54), [AGENTS.md](../../../../AGENTS.md#L9-L14)

## Public Surface Is an Allowlist

The kernel exports exactly the types the generated layers are allowed to depend on, enumerated one-per-line in `lib/zuraffa_core.dart`. This list is a **pin**: `test/release/public_surface_test.dart` constructs and asserts the type of every exported symbol, so adding an export is a deliberate act that must update the test in the same PR. The test walks the entire surface — the ten `AppFailure` variants, `Result`/`Ok`/`Err`, `ZfaFeatureState`/`PatchDraft`/`AsyncSlice`, `ZfaContext`, the signals trio, all four use-case templates, `ZfaController`, the four built-in middlewares, cache, store, sync outbox, store adapters, links, the proof primitives, and the WAL journal + supervisor.

| Surface group | Representative exports | Pin test |
|---------------|------------------------|----------|
| Failures | `AppFailure` (10 sealed variants), `Result`, `Ok`, `Err` | ZFC-002 |
| State | `ZfaFeatureState`, `PatchDraft`, `AsyncSlice` | ZFC-010 |
| Context | `ZfaContext`, `CancellationToken`, `CostBudget` | ZFC-003 |
| Reactivity | `ZfaSignal`, `ZfaComputed`, `ZfaEffect`, `zfaBatch` | ZFC-004 |
| Use cases | `ZfaUseCase`, `ZfaSyncUseCase`, `ZfaStreamUseCase`, `ZfaBackgroundUseCase` | ZFC-006 |
| Controllers | `ZfaController` | ZFC-015 |
| Pipeline | `ZfaMiddleware`, `PolicyMiddleware`, `RetryMiddleware`, `TelemetryMiddleware`, `DedupeMiddleware` | ZFC-007 |

Sources: [lib/zuraffa_core.dart](../../../../lib/zuraffa_core.dart#L9-L35), [test/release/public_surface_test.dart](../../../../test/release/public_surface_test.dart#L9-L113)

## Sealed by Default and Typed Failures Only

Two rules govern the *shape* of every public type. **Sealed by default** means public types are `sealed`, `final`, `base`, or `@immutable` unless a PR carries a written reason otherwise; a repository scan shows this convention applied pervasively across `lib/src`. **Typed failures only** means there is no path by which a raw exception crosses a boundary. The `Result` type is `sealed` with its failure parameter bounded `F extends AppFailure`, so a result can *only* carry a typed kernel failure, and a `switch` over it is exhaustive with zero default arms.

```dart
@immutable
sealed class Result<T, F extends AppFailure> {
  const factory Result.ok(T value) = Ok<T, F>;
  const factory Result.err(F failure) = Err<T, F>;
  // ...
}
```

The conversion point is `AppFailure.from`, the single normalizer every boundary uses. Its mapping is total and stable: an existing `AppFailure` returns unchanged (idempotent), a `TimeoutException` becomes a retryable `TimeoutFailure`, and any other error becomes a non-retryable `UnexpectedFailure`. Crucially, the normalized failure carries only the error *message* — never the raw exception object — while the original error and its stack trace are emitted to a structured `Logger` so the throw-site link survives for root-cause analysis without leaking across the wire. The use-case template reinforces this: `call` runs the cooperative cancellation checkpoint *before* any work, so a cancelled context unwinds with a typed `AppFailure` and the operation body never runs.

Sources: [lib/src/failure/result.dart](../../../../lib/src/failure/result.dart#L6-L42), [lib/src/failure/app_failure.dart](../../../../lib/src/failure/app_failure.dart#L118-L144), [lib/src/usecase/zfa_usecase.dart](../../../../lib/src/usecase/zfa_usecase.dart#L15-L34)

## Zero Runtime Emission

Rule 5 forbids `StringBuffer` and, in practice, forbids the kernel from emitting *anything* at runtime. Because any Dart that must be emitted is produced with `code_builder` — a forbidden dependency — the kernel simply does not generate code at runtime. This is the structural reason the whole of `lib/` is pure-unit and therefore fully mutation-testable: there are no build artifacts to hide behind, and every executable line is reachable by the unit suite. The `mutation-scope.xml` manifest makes this concrete by listing the *entire* `lib/` tree as mutation scope, with the standing instruction that every new `lib/**/*.dart` source must be added there in the same PR.

Sources: [AGENTS.md](../../../../AGENTS.md#L13-L21), [mutation-scope.xml](../../../../mutation-scope.xml#L1-L53)

## Enforcement: The CI Merge Gates

The rules are only "non-negotiable" because the pipeline fails closed. Every PR to `master` (`ci.yaml`) and every push to `master` (`dart.yml`) runs the same battery of gates; a violation blocks the merge rather than raising a warning.

```mermaid
flowchart TD
    PR["PR / push to master"] --> INV["Invariants<br/>check_invariants.dart"]
    INV --> COV["Coverage<br/>check_coverage.sh --min 100"]
    COV --> MUT["Mutation gate<br/>mutation_gate.sh (100% killed)"]
    MUT --> EX["Example<br/>check_example.sh"]
    EX --> FMT["Format<br/>dart format --set-exit-if-changed"]
    FMT --> ANA["Analyze<br/>dart analyze --fatal-infos"]
    ANA --> TEST["Test<br/>dart test -j 2"]
    INV -. fail closed .-> BLOCK["Merge blocked"]
    COV -. fail closed .-> BLOCK
    MUT -. fail closed .-> BLOCK
    EX -. fail closed .-> BLOCK
    FMT -. fail closed .-> BLOCK
    ANA -. fail closed .-> BLOCK
    TEST -. fail closed .-> BLOCK
```

| Gate | Command | Fails closed when |
|------|---------|-------------------|
| **Invariants** | `dart run tool/check_invariants.dart` | Any forbidden import or `*Impl` identifier under `lib/` |
| **Coverage** | `bash scripts/check_coverage.sh --min 100` | Any executable `lib/` line is uncovered |
| **Mutants** | `bash scripts/mutation_gate.sh …` | A `lib/` change lacks a 100%-killed report for the scope |
| **Example** | `bash scripts/check_example.sh` | The example fails to build, run, or reach its final assertion |
| **Format** | `dart format --set-exit-if-changed .` | Any file is not formatted |
| **Analyze** | `dart analyze --fatal-infos` | Any analyzer info/warning/error |
| **Test** | `dart test -j 2` | Any test fails |

Two subtleties make these gates trustworthy rather than decorative. The **coverage** gate generates a throwaway bootstrap that imports every non-generated `lib/` source so a brand-new, untested file is *compiled into* the report and cannot pass vacuously — it is removed before exit, so the committed tree is never touched. The **mutation** gate binds the report to the exact commit under review via a `mutation-run.head` marker and verifies the report includes every scoped source file, so a stale or gapped report cannot satisfy the gate.

Sources: [.github/workflows/ci.yaml](../../../../.github/workflows/ci.yaml#L7-L135), [.github/workflows/dart.yml](../../../../.github/workflows/dart.yml#L7-L80), [scripts/check_coverage.sh](../../../../scripts/check_coverage.sh#L10-L18), [scripts/mutation_gate.sh](../../../../scripts/mutation_gate.sh#L108-L174)

## The Invariant Gate in Detail

The static gate is worth reading precisely because its strictness is intentional. It rejects **any** identifier ending in `Impl` — not just type declarations — so a top-level `final fooImpl`, a `void barImpl()` function, or a getter all trip it. The rationale is that in a zero-`Impl` kernel any such identifier is a violation regardless of declaration form, because implementations are generated by `zuraffa_codegen` and never written here. The forbidden-import regex matches both `import` and `export` directives, closing the re-export loophole.

Sources: [tool/check_invariants.dart](../../../../tool/check_invariants.dart#L20-L54)

## Version Locking (Prerelease-First)

The final boundary is temporal: the kernel lives on the prerelease line `zorphy: ^3.0.0-dev.N` — never `^2.x` — and publishes on `8.0.0-dev.N`, version-locked with `zuraffa` and `zuraffa_codegen`. A stable-channel dependency or a version skew across the three-layer stack is treated as a boundary violation, because the generated layers are only valid against the exact kernel descriptor types they were generated from.

Sources: [AGENTS.md](../../../../AGENTS.md#L24-L25), [pubspec.yaml](../../../../pubspec.yaml#L3-L15)

## Where to Go Next

With the constitution and its enforcement understood, follow the catalog into the type system that the rules protect. Begin with [Sealed Result and AppFailure Type Hierarchy](06-sealed-result-and-appfailure-type-hierarchy.md) to see the sealed, typed-failure model in full, then move to [Hierarchical ZfaContext and Cooperative Checkpoints](07-hierarchical-zfacontext-and-cooperative-checkpoints.md) for the ambient scope that carries cancellation and budget. To see how the release gates operate end to end, read [CI Merge Gates: Invariants, 100% Coverage, and Mutation Testing](26-ci-merge-gates-invariants-100-coverage-and-mutation-testing.md) and [Version Locking and Fleet Release Workflow](27-version-locking-and-fleet-release-workflow.md). For the architectural frame these rules sit inside, return to [Kernel Architecture and the Three-Layer Zuraffa v8 Stack](04-kernel-architecture-and-the-three-layer-zuraffa-v8-stack.md).