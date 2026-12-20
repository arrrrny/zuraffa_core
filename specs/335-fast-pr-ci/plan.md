# Implementation Plan: Fast, parity-checked PR CI

**Branch**: `335-fast-pr-ci` | **Date**: 2026-12-20 | **Spec**: [spec.md](spec.md)

**Input**: `arrrrny/zuraffa_core#469` and the fleet-wide requirement to apply diff-only PR CI with local/GitHub Actions parity before `8.0.0.dev.53`.

## Summary

Replace the duplicated plain and coverage suites with one `zci coverage` execution that supplies the non-proof unit verdict and `coverage/lcov.info`; run proof-chain separately without instrumentation. Replace full-inventory PR mutation with the shared gate's `--changed-only --run` path and four forwarded engine arguments. Retain the complete measured-mass sharded sweep for the currently implemented non-PR certification events. Modernize the local adapters and pin the published CI/mutation releases. Add executable workflow and adapter parity contracts, then roll the same behavior out to every `zuraffa_ci` consumer through its own review flow before fleet publication. The daily exact-HEAD successful-grade skip/run decision remains a dependent follow-up under mutation-gate#68, zuraffa_ci#168, and forklift#2303.

## Technical Context

**Language/Version**: Dart SDK `^3.14.0`; POSIX shell adapters with Bash call sites; GitHub Actions YAML.

**Primary Dependencies**: development-only `zuraffa_ci ^1.5.1` through global activation, `zuraffa_mutation_test ^2.0.0`, `zuraffa_mutation_gate ^0.18.0`, `build_runner ^2.17.2`, existing `test`, `coverage`, `analyzer`, and `zorphy` tooling. Runtime dependencies remain `zorphy_annotation`, `meta`, and `logging` only.

**Storage**: lcov at `coverage/lcov.info`; content-aware mutation cache at `.dart_tool/mutation_cache`; existing mutation reports under `mutation-out/`; no runtime persistence changes.

**Testing**: `dart test -j 2`, real shell adapters against temporary fixture repositories and fake tool executables, YAML/workflow contract tests, existing release/meta gates, `dart analyze --fatal-infos`, and `dart format --set-exit-if-changed`.

**Target Platform**: macOS local development and Ubuntu GitHub Actions; local engine may run Ubuntu jobs off-platform with honest verdict labels.

**Project Type**: existing Dart runtime package plus repository CI automation; no new runtime library or public API.

**Performance Goals**: one non-proof suite execution per PR instead of two; only changed scoped files mutated on PRs; bounded coverage memory through the engine's batching support; full certification remains available after merge.

**Constraints**: 100% required executable-line coverage; 100% mutant kill rate; no mutation-scope narrowing to hide survivors; no duplicate scope authority; no hand-edited generated files; pool owns review/merge; publishing is manual on MacbookBro-i9; test concurrency capped at 2.

**Scale/Scope**: core's existing full manifest and 12 certification shards, all release/meta suites, and every discovered `zuraffa_ci` consumer before fleet `8.0.0.dev.53`.

## Constitution Check

The repository `AGENTS.md` is authoritative; `.specify/memory/constitution.md` is an unconfigured template.

- **Dependency floor**: PASS by design. Mutation/CI packages are development tooling only; `test/release/dependency_boundary_test.dart` remains authoritative.
- **Public surface**: PASS. No export or runtime declaration changes are planned.
- **Generated archetypes**: PASS. No entity, value object, wire type, or generated part is added or edited.
- **Typed failures / source invariants**: PASS. Changes are shell/YAML/test automation, not runtime exception paths.
- **Coverage and mutation**: PASS only when the new contracts and existing floors pass. PR scope changes execution strategy, never the required percentages; full non-PR scope remains intact.
- **Test-first**: raw RED evidence is required for every new behavior before its implementation. The installed zfa lacks plan/run commands, so this limitation and the raw cycle log are explicit.
- **Analysis/format/tests**: required after each integrated change and before commit.
- **Review and release**: pool review/fix/merge is mandatory; no manual merge. Publication occurs only from clean merged checkouts on this machine.

Post-design re-evaluation: the selected design introduces no runtime dependency, public type, generated output, or reduced quality floor. No complexity violation needs a waiver.

## Project Structure

### Documentation (this feature)

```text
specs/335-fast-pr-ci/
├── spec.md
├── plan.md
├── research.md
├── data-model.md
├── quickstart.md
├── contracts/ci-commands.md
├── tasks.md
└── tdd/
    ├── test-list.md
    ├── cycle-log.md
    └── verification.md
```

### Source Code (repository root)

```text
scripts/
├── local_ci.sh                 # thin shared-engine adapter
├── zci_engine.sh               # shared activation/version guard
├── check_coverage.sh           # one filtered coverage-producing suite
└── mutation_gate.sh            # report mode plus changed-only sweep mode

.github/workflows/
└── ci.yaml                     # event-based PR/full certification behavior

test/release/
├── fast_pr_ci_test.dart        # new adapter/workflow parity contracts
├── mutation_gate_test.dart     # extended real-adapter sweep-mode contracts
├── mutation_scope_delta_test.dart
└── existing release/meta gates

pubspec.yaml / pubspec.lock     # development mutation-stack migration
mutation-scope.xml              # command/package-name documentation update
mutation-weights.txt            # regenerate only if measured mass changes
```

**Structure Decision**: keep behavior in the existing shared packages and thin repository adapters. Add no runtime source files and no parallel CI implementation.

## Phase 0: Research

Completed in [research.md](research.md):

- Verified the proposed CI 1.5.1 coverage flags and their tests.
- Verified event context handling in the local engine and the `--diff-only` mismatch risk.
- Verified the actual published gate 0.18.0 supports `--changed-only --run`, ordered `--engine-arg`, and `dart run zuraffa_mutation_test`.
- Verified mutation engine 2.0.0 import-selection fallback and content-aware cache fingerprinting.
- Recorded release, hosted-Actions, zfa, and expensive-sweep verification limits.

## Phase 1: Design and Contracts

Completed in [data-model.md](data-model.md), [contracts/ci-commands.md](contracts/ci-commands.md), and [quickstart.md](quickstart.md). No agent-context update is needed because this repository has no runtime architecture change; repository `AGENTS.md` CI documentation will be updated with the final behavior.

## Implementation Sequence

1. Add failing `fast_pr_ci_test.dart` contracts and mutation adapter sweep-mode tests; record RED output.
2. Modernize `local_ci.sh`, add the shared `zci_engine.sh`, and update `check_coverage.sh`; make the smallest adapter changes that turn their contracts green.
3. Extend `mutation_gate.sh` for sweep mode and ordered engine arguments while preserving report/shard behavior; run both old and new adapter tests.
4. Migrate development dependencies and lockfile; update manifest command documentation and invocation names.
5. Update `.github/workflows/ci.yaml` for event-based scope, one coverage suite, separate proof-chain, and retained full certification; make parity contracts green.
6. Run focused tests, analyzer, formatter, full suite, coverage, and feasible scope/sweep fixtures. Record any unrun expensive certification explicitly.
7. Update repository CI documentation and feature evidence; commit, run `zfa tdd verify --branch`, then open the pool PR for #469.
8. After CI 1.5.1 and core merge/publish ordering is satisfied, inventory and roll out the canonical pattern to every consumer before fleet `8.0.0.dev.53`.

## Complexity Tracking

No constitution violation. The additional adapter mode is required because the shared gate deliberately separates sweeping (`--run`) from grading an existing report (`--report`); preserving both avoids breaking current release and shard contracts.
