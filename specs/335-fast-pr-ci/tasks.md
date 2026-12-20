# Tasks: Fast, parity-checked PR CI

**Input**: `spec.md`, `plan.md`, `research.md`, `data-model.md`, `contracts/ci-commands.md`, `quickstart.md`, and `tdd/test-list.md` under `specs/335-fast-pr-ci/`.

**Tests**: Required. Every behavior test must be observed RED before its implementation and recorded in `tdd/cycle-log.md`.

## Phase 1: Setup

**Purpose**: Establish the verified design and evidence conventions.

- [x] T001 Record the feature specification and requirements checklist in `specs/335-fast-pr-ci/spec.md` and `specs/335-fast-pr-ci/checklists/requirements.md`.
- [x] T002 Record research, implementation plan, command contracts, data model, and validation guide in `specs/335-fast-pr-ci/`.
- [x] T003 Record the raw-Dart behavior list and baseline in `specs/335-fast-pr-ci/tdd/test-list.md` and `specs/335-fast-pr-ci/tdd/cycle-log.md`; document the installed zfa capability gap in `.specify/memory/tdd-profile.md`.

**Checkpoint**: Design and test-first evidence conventions are ready.

## Phase 2: Foundational (Blocking Prerequisites)

**Purpose**: Add the shared adapter and workflow contracts before changing behavior.

- [x] T004 Add RED adapter/workflow parity contracts for shared engine guarding, argument forwarding, coverage, event scope, and dependency versions in `test/release/fast_pr_ci_test.dart`; record the failures in `specs/335-fast-pr-ci/tdd/cycle-log.md`.
- [x] T005 Add RED real-adapter sweep-mode contracts for `--run`, `--changed-only`, `--out`, and ordered repeatable `--engine-arg` in `test/release/mutation_gate_test.dart`; record the failures.
- [x] T006 Run the existing `test/release/mutation_gate_test.dart` and `test/release/mutation_scope_delta_test.dart` baselines and preserve their report/shard contracts.

**Checkpoint**: New behaviors have recorded RED evidence; existing gate behavior has a green baseline.

## Phase 3: User Story 1 - Single-pass unit suite and coverage (Priority: P1) 🎯 MVP

**Goal**: One instrumented non-proof suite supplies both the unit verdict and strict lcov evidence; proof-chain runs separately.

**Independent Test**: `dart test -j 2 test/release/fast_pr_ci_test.dart --plain-name 'workflow runs the unit suite once with coverage and proof chain separately'` plus the real coverage command on the repository or a disposable fixture.

### Tests

- [x] T007 [P] [US1] Complete the RED coverage adapter and single-suite workflow cases in `test/release/fast_pr_ci_test.dart` (CI-002, CI-003).

### Implementation

- [x] T008 [US1] Replace the forked version check in `scripts/local_ci.sh` with the shared `scripts/zci_engine.sh` guard, pin `^1.5.1`, preserve `ZURAFFA_CI_PACKAGE`, and forward all arguments.
- [x] T009 [US1] Update `scripts/check_coverage.sh` to use the shared guard, write `coverage/lcov.info`, exclude `proof-chain`, and support bounded engine options without a second suite.
- [x] T010 [US1] Merge the duplicate plain test and coverage behavior in `.github/workflows/ci.yaml`; add an explicit untrimmed proof-chain step/job and retain the 100% floor.
- [x] T011 [US1] Run the US1 contracts GREEN and record commands/results in `specs/335-fast-pr-ci/tdd/cycle-log.md`.

**Checkpoint**: US1 passes independently; no plain duplicate full suite remains in the optimized PR path.

## Phase 4: User Story 2 - Changed-only PR mutation (Priority: P1)

**Goal**: PRs sweep and grade only the base/head changed slice with import selection, fail-fast tests, lcov input, and content-aware caching.

**Independent Test**: fixture-backed adapter tests prove exact argv and real gate scope selection for changed, empty, and invalid ranges; workflow contracts prove hosted/local parity.

### Tests

- [x] T012 [P] [US2] Complete RED changed-scope, no-scope, invalid-base, engine-argument, and workflow parity cases in `test/release/mutation_gate_test.dart` and `test/release/fast_pr_ci_test.dart` (CI-004, CI-006, CI-009, CI-010).

### Implementation

- [x] T013 [US2] Extend `scripts/mutation_gate.sh` with `--run`, `--changed-only`, `--out`, and repeatable `--engine-arg`; keep report-only defaults out of sweep mode and preserve existing report/shard modes.
- [x] T014 [US2] Migrate `pubspec.yaml` and `pubspec.lock` to `zuraffa_mutation_test ^2.0.0` and `zuraffa_mutation_gate ^0.18.0`; retain `build_runner ^2.17.2` and the runtime dependency floor.
- [x] T015 [US2] Update `.github/workflows/ci.yaml` so `pull_request` uses base/head `--changed-only` and all four engine arguments; update `mutation-scope.xml` command documentation to `dart run zuraffa_mutation_test` where applicable.
- [x] T016 [US2] Regenerate `mutation-weights.txt` only if the real engine census changes measured mass; otherwise record why it remains valid.
- [x] T017 [US2] Run old and new mutation adapter/scope tests GREEN and record results in `specs/335-fast-pr-ci/tdd/cycle-log.md`.

**Checkpoint**: US2 passes independently; a survivor still fails and no-scope/invalid-input paths never fabricate green evidence.

## Phase 5: User Story 3 - Full post-merge certification (Priority: P1)

**Goal**: Push, schedule, and explicit manual-dispatch certification retain the complete inventory and fail-closed shard evidence.

**Independent Test**: workflow contracts and local push plan prove non-PR paths omit `--changed-only` and retain full scope, measured shards, freshness, union, and aggregate checks.

### Tests

- [x] T018 [P] [US3] Add RED non-PR full-certification parity cases in `test/release/fast_pr_ci_test.dart` (CI-005).

### Implementation

- [x] T019 [US3] Adjust `.github/workflows/ci.yaml` event conditions and scope selection so every non-PR certification path retains the full manifest and existing shard aggregate.
- [x] T020 [US3] Preserve existing full-shard report, head-marker, zero-mutant, ownership-union, and 100% kill behavior in `scripts/mutation_gate.sh` and `test/release/mutation_gate_test.dart`.
- [x] T021 [US3] Run US3 contracts and existing release evidence tests GREEN; record any full sweep not run due to cost/concurrency.

**Checkpoint**: Fast PR feedback has not weakened full certification.

## Phase 6: User Story 4 - Local and hosted parity (Priority: P1)

**Goal**: The local engine and GitHub Actions make the same event/scope/coverage decisions and automated contracts detect drift.

**Independent Test**: `dart test -j 2 test/release/fast_pr_ci_test.dart` plus `scripts/local_ci.sh --plan` for PR and push contexts.

### Tests

- [x] T022 [P] [US4] Complete RED executable local-adapter and hosted-workflow parity cases in `test/release/fast_pr_ci_test.dart` (CI-001, CI-010).

### Implementation

- [x] T023 [US4] Align adapter defaults/forwarding and `.github/workflows/ci.yaml` on `github.event_name`, PR base/head, shared lcov path, engine package name, and proof-chain filtering.
- [x] T024 [US4] Update `AGENTS.md` CI documentation and `specs/335-fast-pr-ci/quickstart.md` to describe the final behavior and verification limits.
- [x] T025 [US4] Run parity contracts and local PR/push plans GREEN; label all results as local while Actions is queued.

**Checkpoint**: A local-only or YAML-only behavior change fails the parity suite.

## Phase 7: User Story 5 - Fleet consumer rollout (Priority: P2)

**Goal**: Every `zuraffa_ci` consumer receives the canonical optimization or a reviewed not-applicable record before fleet publication.

**Independent Test**: consumer inventory maps every repository to an issue/PR/merge state and applicability decision; each changed consumer passes its own parity tests and local plan.

### Tests

- [ ] T026 [P] [US5] Build the complete consumer inventory from adapters, workflow calls, and pubspec references; record it in the rollout tracking issue/artifact.

### Implementation

- [ ] T027 [US5] File/track per-consumer issues and apply the canonical adapter/workflow behavior in isolated `/tmp` clones, preserving repository-specific jobs.
- [ ] T028 [US5] Let each consumer's pool review/fix/merge chain complete; record merged commit or reviewed not-applicable reason.
- [ ] T029 [US5] Audit the inventory immediately before fleet `8.0.0.dev.53`; keep publication blocked for every unfinished required consumer.

**Checkpoint**: 100% of inventored consumers have merged optimizations or reviewed not-applicable records.

## Phase 8: Polish & Cross-Cutting Concerns

**Purpose**: Verify the integrated deliverable and release evidence.

- [x] T030 Run `dart analyze --fatal-infos` and `dart format --output=none --set-exit-if-changed .`.
- [x] T031 Run focused release tests and the full `dart test -j 2` suite; investigate every new failure before claiming completion.
- [x] T032 Run the real single-pass coverage gate and feasible changed-scope fixture; record full-sweep coverage/certification not run.
- [x] T033 Update `specs/335-fast-pr-ci/tdd/test-list.md`, `tdd/cycle-log.md`, and `tdd/verification.md` with actual evidence only.
- [x] T034 Commit the integrated change, run `zfa tdd verify --branch`, and record its verdict or an explicit test-after waiver/capability limitation.
- [ ] T035 Open the core #469 PR and let the pool complete review, fixes, and merge; do not merge manually.
- [ ] T036 Publish only from clean merged checkouts on MacbookBro-i9 in dependency order; verify registry versions and tags.

## Dependencies & Execution Order

- Phase 1 → Phase 2 → US1/US2/US3/US4 implementation in red-green increments → integrated verification → core pool merge.
- US2 depends on the US1 lcov producer for its final end-to-end run, but its adapter contracts can be developed independently with fixtures.
- US3 and US4 share `.github/workflows/ci.yaml`; edit them in one integrated red-green cycle rather than concurrently.
- US5 starts inventory in parallel but each consumer merge follows its own dependencies; fleet publication depends on all US5 records and the core/CI/zorphy release chain.
- T030–T036 depend on all desired core stories being integrated.

## Parallel Opportunities

- T004 and T005 touch different test files and may be written in parallel, but RED evidence must be recorded before either implementation.
- T008/T009 (adapter scripts) and T013/T014 (mutation adapter/dependencies) touch different files and can be prepared independently before workflow integration.
- T026 inventory research can run while core tests execute; no shared checkout may be modified.
- Do not run full Dart suites, coverage, or mutation sweeps concurrently on the shared host; cap test concurrency at 2.

## Implementation Strategy

### MVP First

Complete T004–T011: shared engine adapter plus one coverage-producing suite and separate proof-chain. Validate independently before changing mutation behavior.

### Incremental Delivery

1. US1 single-pass coverage.
2. US2 changed-only PR mutation using US1's lcov.
3. US3 full-certification retention and US4 parity in the same workflow integration.
4. Full verification, core pool merge, and ordered releases.
5. US5 consumer rollout, then fleet `8.0.0.dev.53` only when every release blocker is cleared.
