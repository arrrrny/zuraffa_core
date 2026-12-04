This page explains the three architectural constraints that make Zuraffa v8 a controlled runtime kernel rather than a conventional Dart package: a **zero-runtime-dependency floor**, **sealed state and failure transitions**, and an **allowlisted public surface** verified by generated artifacts. The emphasis is on how each rule is represented in code and how the repository proves compliance before merge. The intended reader is an intermediate developer who needs to understand the invariants before extending the kernel or generating application code.

## The Enforcement Model at a Glance
The rules are not documentation-only conventions; they are executable constraints distributed across package metadata, source declarations, release tests, and CI gates. The dependency floor is declared in the package manifest and checked by both an import-boundary test and an invariant script. Sealed types constrain possible transitions at compile time, while the public surface is pinned by an allowlist test that fails on any unapproved export. Mutation and coverage gates then verify that these constraints remain behaviorally meaningful rather than merely syntactically present.

```mermaid
flowchart LR
  A["Package metadata and import guards"] --> D["Merge gate"]
  B["Sealed Result, AppFailure and feature state"] --> D
  C["Generated public-surface allowlist"] --> D
  D --> E["Protected kernel contract"]
```

Sources: [pubspec.yaml](pubspec.yaml#L1-L35), [dependency_boundary_test.dart](test/release/dependency_boundary_test.dart#L1-L123), [public_surface_test.dart](test/release/public_surface_test.dart#L1-L67), [ci.yaml](.github/workflows/ci.yaml#L73-L139)

## Rule One: The Dependency Floor
The dependency floor is the kernel’s first architectural boundary: production `lib` code may depend only on the Dart SDK and sibling packages within the repository, never on third-party runtime packages. The manifest makes this explicit by declaring no runtime dependencies and limiting development tooling to `build`, `build_runner`, `coverage`, and `zuraffa_codegen`. The release boundary test mechanically scans production imports and fails if any import is not `dart:*`, `package:zuraffa_core/*`, or an allowed sibling package. This prevents a seemingly small convenience dependency from becoming a permanent kernel-wide coupling.

| Dependency class | Allowed in production `lib` | Verification mechanism |
|---|---|---|
| Dart SDK libraries | Yes | Import allowlist in the boundary test |
| Zuraffa kernel and sibling packages | Yes | Import allowlist plus repository path dependencies |
| Third-party runtime packages | No | Manifest has no runtime dependency section |
| Development/build tooling | Build-time only | Dev dependencies and CI tooling setup |

The invariant checker adds a second, repository-wide check: it rejects third-party imports in production code and separately rejects sibling imports in tests, examples, or benchmarks. This split matters because the production floor must remain minimal while test and example code may use local sibling packages to exercise integration behavior. The dependency rule therefore protects the shipped kernel without freezing the entire repository into a single-package import style.

Sources: [pubspec.yaml](pubspec.yaml#L1-L35), [dependency_boundary_test.dart](test/release/dependency_boundary_test.dart#L12-L123), [check_invariants.dart](tool/check_invariants.dart#L113-L166)

## Rule Two: Sealed Types as Transition Control
Sealed types are the kernel’s compile-time mechanism for making invalid states and unhandled transitions impossible. `Result<T>` is a sealed union whose only direct variants are `Ok<T>` and `Err<T>`; `AppFailure` is itself sealed and exposes a closed family of subclasses such as `NetworkFailure`, `DecodeFailure`, `Cancelled`, and `BudgetExceeded`. Feature state is also sealed, with variants for idle, loading, ready, empty, and failure states. Because the variants are closed, dependent logic can use exhaustive switches and the analyzer can verify that all defined cases are addressed.

```mermaid
classDiagram
  class Result {
    sealed
  }
  class Ok {
    value
  }
  class Err {
    failure
  }
  class AppFailure {
    sealed
  }
  class NetworkFailure
  class DecodeFailure
  class Cancelled
  Result <|-- Ok
  Result <|-- Err
  AppFailure <|-- NetworkFailure
  AppFailure <|-- DecodeFailure
  AppFailure <|-- Cancelled
  Err --> AppFailure
```

The sealed design also supports the proof and mutation system: exhaustive matching creates testable branches, and the release gates require those branches to be covered and meaningful. The wire capability matrix separately verifies that every `AppFailure` variant can be encoded and decoded, preventing a sealed hierarchy from drifting away from its boundary representation. This is why sealedness is treated as an architectural rule, not a stylistic preference.

Sources: [result.dart](lib/src/failure/result.dart#L1-L52), [app_failure.dart](lib/src/failure/app_failure.dart#L1-L112), [feature_state.dart](lib/src/state/feature_state.dart#L3-L24), [wire_capability_matrix_test.dart](test/release/wire_capability_matrix_test.dart#L1-L80)

## Rule Three: The Allowlisted Surface
The public API is not whatever happens to be exported; it is a generated allowlist that the release test compares against the actual exports of `package:zuraffa_core/zuraffa_core.dart`. The test reads the checked-in surface artifact, rejects duplicate entries, verifies sorted order, and fails if the actual export set differs in either direction. This makes both accidental exposure and accidental removal visible as release failures. The artifact is generated from the barrel file, so the barrel remains the source of truth while the checked-in list is the reviewable contract.

| Surface property | Enforcement |
|---|---|
| No unapproved exports | Exact set equality with the generated allowlist |
| Stable ordering | Sorted-list assertion |
| No duplicate symbols | Duplicate detection before comparison |
| Reproducible generation | Artifact generated from the public barrel |
| CI visibility | Dedicated release test plus invariant and coverage gates |

The allowlist is coupled to the dependency and sealed-type rules because the public barrel is also the place where the kernel exposes its failure, state, pipeline, proof, and plugin contracts. A change to the barrel therefore changes the release surface and must be regenerated and reviewed. The repository’s own guidance describes this as an allowlisted public surface, reinforcing that API expansion is a deliberate release action rather than an incidental refactor.

Sources: [public_surface_test.dart](test/release/public_surface_test.dart#L1-L67), [zuraffa_core.dart](lib/zuraffa_core.dart#L1-L124), [AGENTS.md](AGENTS.md#L9-L16)

## How the Rules Are Proven Before Merge
The release suite turns the three rules into merge evidence. `dependency_boundary_test.dart` enforces the import floor, `public_surface_test.dart` enforces the export allowlist, `mutation_scope_inventory_test.dart` verifies the mutation scope inventory, and `proof_suite_certified_test.dart` verifies certified proof artifacts. The package scripts then run invariants, coverage, and mutation checks in sequence. Coverage is required to be exactly 100%, and the mutation gate fails on surviving mutants outside the declared scope. These gates ensure that the rules are not only present but also exercised by tests and protected against silent regression.

```mermaid
flowchart TD
  A["Run invariants"] --> B["Run tests with coverage"]
  B --> C{"Coverage equals 100%?"}
  C -- No --> X["Fail merge"]
  C -- Yes --> D["Run mutation gate"]
  D --> E{"Survivors within scope?"}
  E -- No --> X
  E -- Yes --> F["Release gate passes"]
```

The CI workflow installs Dart, runs the example, executes the coverage script, and then runs the mutation gate. The coverage script itself invokes the invariant checker, runs the full test suite with coverage collection, and enforces the exact threshold before allowing the mutation stage to proceed. This ordering is intentional: cheap structural checks fail first, expensive behavioral checks run only after the basic contract is intact.

Sources: [ci.yaml](.github/workflows/ci.yaml#L73-L139), [check_coverage.sh](scripts/check_coverage.sh#L1-L35), [mutation_gate.sh](scripts/mutation_gate.sh#L1-L59), [mutation_scope_inventory_test.dart](test/release/mutation_scope_inventory_test.dart#L1-L59)

## Generated Code and the Pinned Plugin Boundary
The allowlisted-surface rule extends into generated applications through the plugin contract. The plugin ABI is versioned and hash-pinned: the generator verifies the expected ABI version and SHA-256 digest before loading a plugin, and rejects a mismatch. Capability manifests are also validated against an allowlist of recognized capability keys. This prevents generated code from depending on an unverified plugin or an unapproved capability, preserving the same controlled-boundary philosophy at the code-generation seam.

| Boundary check | Failure mode |
|---|---|
| ABI version mismatch | `PluginContractFailure` |
| ABI digest mismatch | `PluginContractFailure` |
| Unknown capability key | Manifest validation failure |
| Missing plugin manifest | Plugin discovery failure |
| Unapproved public export | Public-surface release test failure |

The plugin contract is a good example of the kernel’s broader design: extension is allowed, but only through declared, versioned, and verified seams. The generated app therefore inherits the same non-negotiable posture as the kernel itself, with the generator acting as the enforcement point before source is emitted.

Sources: [plugin_contract.dart](lib/src/plugin/plugin_contract.dart#L1-L54), [plugin_loader.dart](lib/src/plugin/plugin_loader.dart#L1-L101), [plugin_manifest.dart](lib/src/plugin/plugin_manifest.dart#L1-L57), [release_notes_v8.md](.zread/wiki/versions/v8/release_notes_v8.md#L78-L89)

## Practical Reading Path
After this page, the next logical step is to understand how the sealed failure model is used in application code, then how cancellation and context flow through use cases. The catalog provides a direct progression: [The Sealed Result Union and the AppFailure Variant Hierarchy](8-the-sealed-result-union-and-the-appfailure-variant-hierarchy), followed by [Hierarchical ZfaContext and Cooperative Cancellation Checkpoints](9-hierarchical-zfacontext-and-cooperative-cancellation-checkpoints). For readers who need the release mechanics in more depth, continue to [CI Merge Gates: Invariants, 100% Coverage and Mutation Sweeps](32-ci-merge-gates-invariants-100-coverage-and-mutation-sweeps) and [Mutation Scope, Survivor Triage and Fleet Version Locking](33-mutation-scope-survivor-triage-and-fleet-version-locking).