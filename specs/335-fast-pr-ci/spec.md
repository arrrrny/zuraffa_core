# Feature Specification: Fast, parity-checked PR CI

**Feature Branch**: `335-fast-pr-ci`

**Created**: 2026-12-20

**Status**: Implemented and verified locally; pool review pending. Daily exact-HEAD hosted certification rollout remains tracked separately by `zuraffa_mutation_gate#68`, `zuraffa_ci#168`, and `forklift#2303`.

**Input**: arrrrny/zuraffa_core issue 469 — cut PR local CI gate time from more than one hour to minutes through single-pass coverage, current CI adapters, accelerated changed-scope mutation, and matching local/GitHub Actions behavior. The user additionally requires the same diff-only PR optimization and GitHub Actions YAML updates across every repository that uses `zuraffa_ci` before the fleet publishes 8.0.0.dev.53.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - A pull request runs the unit suite once with strict coverage (Priority: P1)

A contributor opens a pull request. The local runner and GitHub Actions both execute the unit suite once, collect coverage in that same execution, and enforce the repository's complete executable-line coverage floor. A separate plain-suite job does not execute the same tests a second time.

**Why this priority**: duplicated multi-thousand-test executions are the largest avoidable PR delay and can exhaust memory when coverage and the plain suite run together.

**Independent Test**: instrument the test invocations for one PR and assert one suite execution produces both the unit verdict and an lcov report; grade that report at the existing floor and prove an uncovered executable line still fails.

**Acceptance Scenarios**:

1. **Given** a PR with no relevant source change, **When** local and hosted CI run, **Then** the unit suite executes once and its result and coverage verdict come from that execution.
2. **Given** the coverage report omits an executable source line, **When** the floor is evaluated, **Then** CI fails rather than passing vacuously.
3. **Given** tests tagged `proof-chain`, **When** the optimized coverage path runs, **Then** those tests are excluded only from that path and still run in their explicit untrimmed verification step.

---

### User Story 2 - A pull request checks only the change it contains (Priority: P1)

A contributor changes one scoped source file. Local and hosted PR CI determine the affected scope from the PR base and head, run the relevant checks and mutation slice with test selection, fail-fast behavior, coverage, and caching, and do not launch the repository's entire mutation inventory.

**Why this priority**: full-inventory mutation on every PR turns a small change into hours of work and prevents timely feedback.

**Independent Test**: create a PR touching one scoped file and one touching no scoped file. Assert the first receives only the affected mutation slice with the required acceleration options and the second receives an explicit no-scope verdict without a vacuous green sweep.

**Acceptance Scenarios**:

1. **Given** a PR touching one scoped source, **When** PR mutation runs locally and in GitHub Actions, **Then** both select the same changed slice and use import-based test selection, fail-fast tests, the PR lcov report, and the mutation cache.
2. **Given** a PR touching no scoped source, **When** the scope decision runs, **Then** mutation is skipped with a named reason and no report is fabricated.
3. **Given** a changed-slice mutant survives, **When** the gate grades it, **Then** the PR fails and names the survivor rather than hiding it behind the smaller scope.

---

### User Story 3 - Full certification remains available after merge (Priority: P1)

A maintainer merges a change or starts a scheduled or manually dispatched certification. The complete mutation inventory still runs in balanced shards and requires every mutant to be killed; the faster PR path does not weaken that quality bar. Release/publish workflows remain separate and are not made cancelable by this feature.

**Why this priority**: diff-scoped PR feedback is useful only if complete post-merge certification remains authoritative.

**Independent Test**: inspect and exercise the post-merge/scheduled/manual-dispatch entrypoints and assert they select the full scope rather than the PR diff and aggregate every required shard report.

**Acceptance Scenarios**:

1. **Given** a push to the default branch, **When** certification runs, **Then** the full configured mutation scope is selected and all required reports are aggregated.
2. **Given** a scheduled or explicit full-certification request, **When** it runs, **Then** it uses the same full-scope path and 100% kill requirement.
3. **Given** a missing or stale shard report, **When** aggregation runs, **Then** certification fails closed.

---

### User Story 4 - Local and hosted CI cannot drift (Priority: P1)

A repository using `zuraffa_ci` updates its local adapter and workflow together. The same scope decision, coverage reuse, test filtering, and mutation options apply in both paths, and a parity test fails when one path is changed without the other.

**Why this priority**: the user explicitly requires GitHub Actions YAML to receive the same optimization as `local_ci`; optimizing only the local runner would leave hosted PRs slow and inconsistent.

**Independent Test**: run the repository's workflow contract tests and compare the commands and scope selectors used by the local adapter and GitHub Actions for equivalent PR and post-merge events.

**Acceptance Scenarios**:

1. **Given** equivalent PR inputs, **When** local and hosted paths are compared, **Then** they select the same changed scope and acceleration options.
2. **Given** equivalent post-merge inputs, **When** local and hosted paths are compared, **Then** both retain full certification.
3. **Given** one path changes without the other, **When** parity tests run, **Then** the mismatch fails with the differing file and behavior named.

---

### User Story 5 - Every CI consumer receives the same optimization before fleet release (Priority: P2)

A fleet maintainer inventories repositories using `zuraffa_ci` and applies the canonical core adapter/workflow pattern to each one before publishing the fleet at 8.0.0.dev.53.

**Why this priority**: a core-only fix would leave the rest of the fleet with slow and inconsistent PR gates.

**Independent Test**: inventory every consumer, apply the canonical change through each repository's review flow, and compare the resulting adapter/workflow behavior against the core reference before starting the fleet publish.

**Acceptance Scenarios**:

1. **Given** the consumer inventory, **When** rollout starts, **Then** every repository using `zuraffa_ci` has an owner and a tracked change or a documented reason it is not applicable.
2. **Given** a consumer with a different workflow shape, **When** the canonical pattern is applied, **Then** repository-specific jobs are preserved while scope and coverage behavior matches the reference.
3. **Given** any consumer still lacking the optimization, **When** the fleet publish is requested, **Then** the publish remains blocked.

### Edge Cases

- A PR base or head cannot be resolved: fail with a configuration error rather than selecting the full scope or empty scope silently.
- A changed file has no direct import-path test: use the declared fallback test command and report that fallback; never claim import selection covered it.
- Coverage input is missing, stale, or from another head: mutation acceleration fails closed or rebuilds the report in the same PR run.
- A cache entry matches different source, test, coverage, or engine inputs: it must not be reused.
- A scoped file has zero mutants: report that fact explicitly and apply the repository's zero-mutant evidence policy.
- `proof-chain` or another excluded tag contains the only test for a changed line: the explicit untrimmed verification step still runs and can fail the PR.
- Hosted Actions is queued or unavailable: local evidence is labeled as local and is not represented as a hosted check result.
- A consumer has no mutation manifest or no `zuraffa_ci` usage: record it as not applicable instead of inventing configuration.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: PR unit testing and coverage collection MUST occur in one test-suite execution, and the existing executable-line coverage floor MUST remain strict and complete.
- **FR-002**: Coverage formatting MUST be limited to the package's own `lib/` tree while preserving the bootstrap completeness check for sources no test imports.
- **FR-003**: Tests excluded from optimized coverage by tag MUST still run in an explicit untrimmed verification step whenever that tag owns required behavior.
- **FR-004**: Local CI adapters MUST use the shared `zci_engine.sh` version guard and resolve the newly published `zuraffa_ci` release rather than maintaining a forked version-check implementation.
- **FR-005**: PR mutation scope MUST be derived from the PR base and head and MUST NOT default to the full inventory.
- **FR-006**: Changed-slice mutation MUST support import-based test selection, fail-fast tests, PR coverage input, and content-aware caching; any unsupported input MUST fail closed or use a declared safe fallback.
- **FR-007**: The mutation engine dependency MUST be `zuraffa_mutation_test` 2.0.0 with `zuraffa_mutation_gate` 0.18.0, and adapter argument forwarding MUST preserve the options required by the changed-slice path.
- **FR-008**: Post-merge, scheduled, and explicit manual-dispatch full-certification paths MUST retain the complete mutation inventory, balanced shards, fresh-report checks, and 100% kill requirement. Release/publish workflows MUST remain separate and MUST NOT inherit this workflow's cancelable concurrency group.
- **FR-009**: Local and GitHub Actions paths MUST implement equivalent PR and post-merge scope decisions and options, with automated parity contracts covering both.
- **FR-010**: Every repository using `zuraffa_ci` MUST receive the canonical optimization or a reviewed not-applicable decision before the 8.0.0.dev.53 fleet publish; the publish MUST remain blocked while a required consumer is unfinished.
- **FR-011**: Existing repository-specific invariants, public API allowlists, generated-code checks, proof gates, and failure exit-code contracts MUST remain intact.
- **FR-012**: No-scope, missing-input, stale-input, and unreadable-report cases MUST produce explicit verdicts and MUST NOT fabricate successful evidence.

### Key Entities

- **PR scope**: the base/head pair and the changed files used to select checks and mutation targets.
- **Coverage report**: the lcov evidence produced by the single PR suite execution and reused by coverage grading and mutation acceleration.
- **Mutation slice**: the scoped files and test command selected for a PR, distinct from the full certification inventory.
- **CI parity contract**: the executable comparison that keeps local and hosted behavior aligned.
- **Consumer rollout record**: the inventory and per-repository status proving every `zuraffa_ci` consumer was handled before fleet release.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: A PR executes the unit suite exactly once across the optimized local and hosted paths, down from two executions, while 100% of required executable lines remain enforced.
- **SC-002**: A one-file scoped PR selects only the affected mutation slice in both paths; a no-scope PR launches zero mutation workers and reports why.
- **SC-003**: Changed-slice mutation uses all required acceleration inputs, and 100% of surviving mutants in that slice fail the PR.
- **SC-004**: Full post-merge certification still covers 100% of the configured mutation inventory and rejects missing or stale evidence.
- **SC-005**: Parity contracts cover equivalent PR and post-merge inputs and fail on any local/hosted mismatch.
- **SC-006**: 100% of inventored `zuraffa_ci` consumers have a merged optimization or reviewed not-applicable record before fleet publication begins.
- **SC-007**: The optimized PR path reduces wall time from the issue's multi-hour baseline to minutes for a representative small diff, measured and recorded without weakening any gate.

## Assumptions

- The target `zuraffa_ci` 1.5.1 release provides `--lcov`, tag filtering, batching, and event-based local/hosted scope selection. The implementation uses `github.event_name`, not `local_ci --diff-only`, and verifies development checkouts explicitly until 1.5.1 is published.
- The existing coverage floor and mutation inventory are the quality baseline; this feature changes execution strategy, not the required kill or coverage percentages.
- `proof-chain` remains required behavior and receives an explicit untrimmed step rather than being deleted.
- Full certification may remain expensive because it runs after merge or on demand; the wall-time target applies to PR feedback.
- Repository-specific workflow shapes are preserved. The canonical pattern defines behavior and parity, not a requirement that every YAML file become byte-identical.
- Publishing remains manual on MacbookBro-i9 and follows each repository's pool review and merge flow.
