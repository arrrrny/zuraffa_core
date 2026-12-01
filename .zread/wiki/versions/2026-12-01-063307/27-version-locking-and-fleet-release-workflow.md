This page explains how `zuraffa_core` is versioned and shipped. Unlike a typical standalone package where you bump a version number by hand and run `dart pub publish`, this kernel is **version-locked** into a larger multi-package system called the *Zuraffa v8 fleet*. Understanding this workflow matters because a release is not a single command you run in this repository — it is a coordinated event driven by scripts that live one level up, gated by a battery of merge checks that must all be green first. By the end of this page you will know what "version-locked" means, which scripts cut a release, and the exact checklist that turns a green `master` branch into a published `8.0.0-dev.N` carrier.

Sources: [README.md](../../../../README.md#L418-L434), [AGENTS.md](../../../../AGENTS.md#L24-L25)

## The Mono-Version Fleet Contract

The foundational idea is that **Zuraffa v8 is not three independent packages — it is one product shipped as three version-locked layers**. The kernel you are reading about (`zuraffa_core`) is Layer 1, the hand-written runtime. Layer 2 is `zuraffa_codegen`, the generator. Layer 3 is the generated surface (`zuraffa`, `zuraffa_flutter`, and every plugin). Because the generator emits code that *targets* the kernel's descriptor types, a mismatch between the kernel version and the generator version would produce code that does not compile. To eliminate that class of failure entirely, all three move together on a single shared version number.

The diagram below shows the dependency direction that the version lock protects: the fleet shares one version, and each layer pins the same prerelease line.

```mermaid
graph TD
    V["Shared version: 8.0.0-dev.N"]
    V --> CORE["Layer 1: zuraffa_core (this repo)"]
    V --> CODEGEN["Layer 2: zuraffa_codegen"]
    V --> APPS["Layer 3: zuraffa / zuraffa_flutter / plugins"]
    CORE -. "targets descriptor types" .-> CODEGEN
    CODEGEN -. "emits" .-> APPS
    Z["zorphy: ^3.0.0-dev.N (dependency floor)"]
    CORE --> Z
```

The current declared version in this repository is `8.0.0-dev.0`, and the changelog records the first real carrier as `8.0.0-dev.1`. The `8.0.0-dev.N` suffix is a Dart *prerelease* identifier — the `-dev.N` part sorts before a stable `8.0.0`, which lets the fleet iterate on the v8 line without ever accidentally being resolved as a stable release.

Sources: [pubspec.yaml](../../../../pubspec.yaml#L1-L12), [CHANGELOG.md](../../../../CHANGELOG.md#L1-L15), [README.md](../../../../README.md#L56-L74)

## What "Version-Locked" Means in Practice

Version locking is enforced by two concrete rules, not by convention. First, the package version itself is never hand-edited — it is written by the fleet's publish scripts. Second, the **dependency floor** is pinned to the same prerelease line: `zorphy` (and `zorphy_annotation`) must be `^3.0.0-dev.N`, and `^2.x` is explicitly forbidden. This guarantees the kernel always compiles against the same generation toolchain the rest of the fleet uses.

| Element | Locked value | Where it is declared | Rule |
| --- | --- | --- | --- |
| Package version | `8.0.0-dev.N` | `pubspec.yaml` `version:` | Written by fleet scripts, never by hand |
| Runtime dependency floor | `zorphy_annotation: ^3.0.0-dev.10` | `pubspec.yaml` `dependencies:` | Prerelease-first, never `^2.x` |
| Dev/generator dependency | `zorphy: ^3.0.0-dev.10` | `pubspec.yaml` `dev_dependencies:` | Same line as the fleet |
| SDK floor | `^3.8.0` | `pubspec.yaml` `environment:` | Shared across the fleet |
| License | MIT | `LICENSE` | Required before the package can be published |

The changelog states the release model plainly: the `8.0.0-dev.N` carrier "is cut by the fleet's mono-version publish scripts (`update_fleet.sh` / `publish_fleet.sh`), not by a hand version bump." The `AGENTS.md` version policy restates the same contract and names the tracking issue that owns it.

Sources: [pubspec.yaml](../../../../pubspec.yaml#L3-L20), [CHANGELOG.md](../../../../CHANGELOG.md#L9-L11), [AGENTS.md](../../../../AGENTS.md#L24-L25)

## The Release Cut: Fleet Scripts, Not Hand Edits

A release is a four-command sequence executed **from the fleet root** — the host directory that carries every fleet checkout as a sibling. The scripts themselves live in the `zuraffa` sibling repository under `scripts/`, which is why the commands are prefixed with `../zuraffa/scripts/`. You do not run these from inside `zuraffa_core`; you run them from the parent that can see all the checkouts at once.

The flow below is the exact order the README prescribes, moving from *update the fleet to a version*, through *verify*, to a *dry run*, and finally the *real publish*.

```mermaid
flowchart LR
    A["update_fleet.sh 8.0.0-dev.N --pull --changelog"] --> B["update_fleet.sh 8.0.0-dev.N --check"]
    B --> C["publish_fleet.sh 8.0.0-dev.N --dry-run-only"]
    C --> D["publish_fleet.sh 8.0.0-dev.N"]
    D --> E["Carrier live on pub.dev"]
```

| Step | Command | Purpose |
| --- | --- | --- |
| 1 | `../zuraffa/scripts/update_fleet.sh 8.0.0-dev.N --pull --changelog "<message>"` | Pull every fleet checkout and stamp them all to the shared version, recording the changelog message |
| 2 | `../zuraffa/scripts/update_fleet.sh 8.0.0-dev.N --check` | Verify the fleet is consistently on the target version before publishing |
| 3 | `../zuraffa/scripts/publish_fleet.sh 8.0.0-dev.N --dry-run-only` | Rehearse the publish without uploading — catches packaging errors safely |
| 4 | `../zuraffa/scripts/publish_fleet.sh 8.0.0-dev.N` | Publish the carrier for real |

Until the first carrier actually lands on pub.dev, this package is **not yet published**, and consumers depend on it by `path` or `git` instead of a version. That is why the install section of the README shows `path: ../zuraffa_core` and a `git:` ref rather than a `^8.0.0-dev.N` constraint.

Sources: [README.md](../../../../README.md#L76-L97), [README.md](../../../../README.md#L418-L434)

## Pre-Release Gates That Must Be Green

A release is only ever cut from a `master` branch whose CI is fully green, because the same gates run on **every pull request and every push to `master`**. There are two workflow files that act as twins: `ci.yaml` fires on pull requests targeting `master`, and `dart.yml` fires on pushes to `master`. Together they enforce the ZFC-017 quality contract and the ZFC-018 docs contract, and each job **fails closed** — a missing or stale artifact is treated as a failure, never as an assumption.

| Gate | Command | What it protects | Reference |
| --- | --- | --- | --- |
| Invariants | `dart run tool/check_invariants.dart` | Zero `*Impl` identifiers, zero Flutter/analyzer/code_builder imports in `lib/` | [ci.yaml](../../../../.github/workflows/ci.yaml#L11-L21) |
| Coverage | `bash scripts/check_coverage.sh --min 100` | 100% of `lib/` executable lines covered | [ci.yaml](../../../../.github/workflows/ci.yaml#L25-L37) |
| Mutation | `bash scripts/mutation_gate.sh …` | 100% of scoped mutants killed | [ci.yaml](../../../../.github/workflows/ci.yaml#L42-L82) |
| Example | `bash scripts/check_example.sh` | The runnable `example/` builds and runs to its final assertion | [ci.yaml](../../../../.github/workflows/ci.yaml#L87-L95) |
| Format | `dart format --set-exit-if-changed .` | Formatting is canonical | [ci.yaml](../../../../.github/workflows/ci.yaml#L97-L111) |
| Analyze | `dart analyze --fatal-infos` | Zero analyzer infos or warnings | [ci.yaml](../../../../.github/workflows/ci.yaml#L113-L123) |
| Test | `dart test -j 2` | The full unit/proof suite passes | [ci.yaml](../../../../.github/workflows/ci.yaml#L125-L135) |

The mutation gate is the subtle one for release integrity: it only runs the (slow) full sweep when a PR actually touches `lib/`, `mutation-scope.xml`, or the gate script itself, and it binds the generated report to the exact commit under review via a `mutation-run.head` marker so a stale report from another commit cannot satisfy the gate. The coverage gate similarly compiles every non-generated `lib/` source through a throwaway bootstrap so a brand-new uncovered file cannot slip through as a vacuous pass. For the full mechanics of these gates, see [CI Merge Gates: Invariants, 100% Coverage, and Mutation Testing](26-ci-merge-gates-invariants-100-coverage-and-mutation-testing.md).

Sources: [AGENTS.md](../../../../AGENTS.md#L17-L22), [.github/workflows/ci.yaml](../../../../.github/workflows/ci.yaml#L1-L135), [.github/workflows/dart.yml](../../../../.github/workflows/dart.yml#L1-L80)

## Release Integrity: The Allowlist and the Mutation Scope

Two files act as the *contract* between a green branch and a publishable carrier, and both must be updated in the **same pull request** as the change they describe. The first is the **public surface allowlist**: `lib/zuraffa_core.dart` is pinned by `test/release/public_surface_test.dart`, so adding an export is a deliberate act that edits that test in the same PR. This prevents an accidental API expansion from riding along in a release. The second is the **mutation scope manifest**: every new `lib/**/*.dart` source must be added to `mutation-scope.xml` in the same PR, or the mutation gate fails closed because the new file has no 100% report.

```mermaid
flowchart TD
    PR["Pull request changes lib/"] --> SURFACE{"Adds an export?"}
    SURFACE -- yes --> SUP["Update public_surface_test.dart (same PR)"]
    SURFACE -- no --> SCOPE
    SUP --> SCOPE{"New lib source file?"}
    SCOPE -- yes --> MS["Add file to mutation-scope.xml (same PR)"]
    SCOPE -- no --> GATES
    MS --> GATES["All CI gates green"]
    GATES --> MERGE["Merge to master"]
    MERGE --> RELEASE["Fleet scripts cut 8.0.0-dev.N"]
```

The public surface test is more than a snapshot — it constructs one instance of every exported type (all ten `AppFailure` variants, `Result`/`Ok`/`Err`, `AsyncSlice`, the signals trio, every use-case template, the controller, all built-in middlewares, the store, the sync outbox, the store adapters, the link transports, the proof primitives, and the WAL journal plus supervisor) and asserts each resolves to its expected type. If a release accidentally dropped or renamed an export, this test would fail before the carrier was ever cut.

Sources: [AGENTS.md](../../../../AGENTS.md#L8-L15), [test/release/public_surface_test.dart](../../../../test/release/public_surface_test.dart#L9-L46), [mutation-scope.xml](../../../../mutation-scope.xml#L1-L18)

## The Beginner's Release Checklist

Putting it together, here is the end-to-end path a beginner follows to ship a new `8.0.0-dev.N` carrier. The key mindset shift is that **your job in this repository ends at a green `master`**; the actual publish happens from the fleet root.

```mermaid
flowchart LR
    S1["1. Make change + tests in a PR"] --> S2["2. Update allowlist / mutation-scope if needed"]
    S2 --> S3["3. All CI gates green on the PR"]
    S3 --> S4["4. Merge to master (dart.yml re-runs gates)"]
    S4 --> S5["5. From fleet root: update_fleet.sh --pull"]
    S5 --> S6["6. update_fleet.sh --check"]
    S6 --> S7["7. publish_fleet.sh --dry-run-only"]
    S7 --> S8["8. publish_fleet.sh (real publish)"]
```

1. **Make your change in a pull request** and keep `dart analyze --fatal-infos`, `dart format`, and `dart test` green locally.
2. **Update the release-integrity files in the same PR** if you added an export (`public_surface_test.dart`) or a new `lib/` source (`mutation-scope.xml`).
3. **Confirm every CI gate is green** on the PR — invariants, coverage, mutation, example, format, analyze, test.
4. **Merge to `master`**, which re-runs the twin gates via `dart.yml`.
5. **From the fleet root**, run `update_fleet.sh 8.0.0-dev.N --pull --changelog "<message>"` to stamp every checkout.
6. **Verify** with `update_fleet.sh 8.0.0-dev.N --check`.
7. **Rehearse** with `publish_fleet.sh 8.0.0-dev.N --dry-run-only`.
8. **Publish** with `publish_fleet.sh 8.0.0-dev.N`.

Never hand-edit `pubspec.yaml` to bump the version, and never edit a generated `*.zorphy.dart` file by hand — regenerate it with `dart run build_runner build`. The MIT `LICENSE` file must be present (it is) before the package can be published at all.

Sources: [README.md](../../../../README.md#L396-L434), [CHANGELOG.md](../../../../CHANGELOG.md#L9-L11), [build.yaml](../../../../build.yaml#L1-L11)

## Troubleshooting the Release

| Symptom | Likely cause | Fix |
| --- | --- | --- |
| Mutation gate fails: "lib/ changed but no mutation report" | A `lib/` source changed without a regenerated report | Run the scoped sweep and commit the report, or add the file to `mutation-scope.xml` |
| Mutation gate fails: "report does not match HEAD" | The report was generated from a different commit | Regenerate the report pair from the exact commit under review |
| Coverage gate fails on a new file | A new `lib/` source has no test importing it | Add tests; the bootstrap compiles it in so it cannot pass uncovered |
| Public surface test fails after adding an export | The allowlist was not updated | Add the export's assertion to `public_surface_test.dart` in the same PR |
| `dart pub publish` refuses the version | Version is a prerelease or already taken | Cut through the fleet scripts, not by hand; bump `N` |
| Example gate fails: never printed the final line | The example did not run to completion | Run `bash scripts/check_example.sh` locally and fix the example |

Sources: [scripts/mutation_gate.sh](../../../../scripts/mutation_gate.sh#L86-L122), [scripts/check_coverage.sh](../../../../scripts/check_coverage.sh#L10-L18), [scripts/check_example.sh](../../../../scripts/check_example.sh#L40-L51)

## Where to Go Next

Now that you understand how the kernel is versioned and shipped, the natural next step is to see the gates that guard each release in full detail — [CI Merge Gates: Invariants, 100% Coverage, and Mutation Testing](26-ci-merge-gates-invariants-100-coverage-and-mutation-testing.md) — or to run the deliverable example that the release gate executes, covered in [Running the Executable Example](03-running-the-executable-example.md). To revisit how the three version-locked layers fit together architecturally, return to [Kernel Architecture and the Three-Layer Zuraffa v8 Stack](04-kernel-architecture-and-the-three-layer-zuraffa-v8-stack.md) and [Non-Negotiable Kernel Rules and Dependency Boundaries](05-non-negotiable-kernel-rules-and-dependency-boundaries.md).