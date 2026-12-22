# Feature Specification: A changed-scope mutation sweep that fits its step ceiling

**Feature Branch**: `feat/issue-494`

**Created**: 2026-12-22

**Status**: Implemented

**Input**: arrrrny/zuraffa_core issue 494. The `mutation_pr` job was killed at the
zci engine's per-step hard ceiling (45 minutes, the `--step-timeout` default) after
sweeping 84 of 537 planned mutants in 45m01s of a 53m41s gate, and the outer
`gate-run.sh` budget also fell back to 5400s because `scripts/local_ci.sh`
declared no `# gate-timeout:` header. Measured on medellin: 32s per mutant, so the
whole changed scope needs about 4.8 hours. The issue asks to raise the
`mutation_pr` step budget and/or shard the changed-scope sweep like the non-PR
path.

## User Scenarios & Testing

### User Story 1 - A merge task's changed scope finishes instead of being killed (Priority: P1)

A merge task runs this repository's local CI on a PR whose changed scope is
large. The mutation job is no longer one step carrying the whole slice: it is
twelve measured-mass shards, and the declared gate budget covers their total, so
the run reaches a verdict instead of a SIGTERM.

**Independent Test**: run the workflow contract test and the adapter contract
test; separately run `./scripts/local_ci.sh --plan` in this repo and assert the
`mutation_pr` job expands to twelve shard jobs, and read the declared gate
budget from the header with the same expression `gate-run.sh` uses.

**Acceptance Scenarios**:

1. **Given** a PR touching scoped sources, **When** `mutation_pr` runs, **Then**
   each step sweeps and grades one twelfth of the changed slice by measured
   mass, not the whole slice.
2. **Given** the local gate is launched through `gate-run.sh`, **When** it reads
   `scripts/local_ci.sh`'s header, **Then** it uses the declared 28800s budget
   instead of the 5400s fallback.
3. **Given** the zci engine's 45-minute step default, **When** the local adapter
   is invoked as a bare gate, **Then** it passes a 18000s step ceiling.

### User Story 2 - One heavy source cannot monopolize the step (Priority: P1)

`lib/src/runtime/service/zfa_services.dart` alone carries 416 mutants. On the
reported PR the changed slice was 592 mutants (416 + 158 + 18), so without
sharding the heaviest step was the whole 592 and with whole-file shards it is
416, both beyond the 45-minute default and both inside the raised ceiling.

**Independent Test**: inspect the shard plan emitted for a fixture changed
manifest built from the reported PR's files and assert the heaviest shard is the
416-mutant source, never the 592-mutant aggregate.

**Acceptance Scenarios**:

1. **Given** the reported PR's three scoped files, **When** the twelve-shard
   partition is emitted, **Then** the heavy source is its own unit and no shard
   carries the aggregate.

### User Story 3 - Hosted and local paths keep the same slice (Priority: P2)

The hosted `mutation_pr` job and the local gate run the same changed-only
selection with the same manifest and the same four acceleration arguments; only
the partition differs from the old single-step shape.

**Independent Test**: the workflow contract test asserts `--changed-only`,
`--run mutation-scope.xml`, the four `--engine-arg` values, the shard spec and
the weights table are all present in the `mutation_pr` job.

**Acceptance Scenarios**:

1. **Given** the workflow file, **When** the contract test reads `mutation_pr`,
   **Then** it finds the changed slice, the four engine arguments, `--shard`
   and `--weights`.
2. **Given** a caller that passes its own `--step-timeout`, **When** the local
   adapter runs, **Then** exactly the caller's value is forwarded.
3. **Given** a subcommand invocation (`coverage`, `workspace`, ...), **When**
   the local adapter runs, **Then** it injects no `--step-timeout` the
   subcommand's parser would reject.

## Requirements

### Functional Requirements

- **FR-001**: `mutation_pr` MUST partition the PR changed slice into twelve
  shards by `mutation-weights.txt`, each shard sweeping and grading its own
  partition.
- **FR-002**: Every shard MUST keep `--changed-only`, `--run mutation-scope.xml`,
  `--select-tests=imports`, `--fail-fast-tests`, the PR lcov input and the
  mutation cache.
- **FR-003**: A shard owning no scoped files MUST pass loudly through the gate's
  own skip, and a diff touching no scoped file MUST skip without a fabricated
  report.
- **FR-004**: `scripts/local_ci.sh` MUST declare a `# gate-timeout:` header of at
  least 21600 seconds (declared: 28800).
- **FR-005**: `scripts/local_ci.sh` MUST default the engine step ceiling to
  18000 seconds for a gate invocation, MUST NOT override a caller-supplied
  `--step-timeout`/`--timeout`, and MUST NOT inject it into a subcommand.
- **FR-006**: The hosted and local paths MUST keep the same changed slice and
  the same partition source; no path may fall back to the full inventory for a
  PR.

### Key Entities

- **Changed slice**: the scoped files the PR's base..head diff touches.
- **Shard**: one twelfth of the changed slice, partitioned by measured mutant
  mass; one workflow step and one grade.
- **Gate budget**: the outer wall-clock bound `gate-run.sh` reads from the
  `# gate-timeout:` header.
- **Step ceiling**: the zci engine's per-step hard bound, raised by the local
  adapter for gate invocations.

## Success Criteria

### Measurable Outcomes

- **SC-001**: No `mutation_pr` step carries more than one shard; for the
  reported PR the heaviest step drops from 592 to 416 mutants.
- **SC-002**: A local gate run of that changed scope is no longer bounded by the
  45-minute step default or the 5400-second gate fallback.
- **SC-003**: `test/release/fast_pr_ci_test.dart`,
  `test/release/mutation_gate_test.dart` and `test/release/workflow_cron_test.dart`
  stay green.

## Assumptions

- The measured rate (32s per mutant on a 4-core host under load) is
  representative; a slower host is covered by the 8-hour gate budget.
- GitHub's six-hour job ceiling remains the hosted backstop, and no job or
  shard sets its own `timeout-minutes` (the repository's standing rule).
- The pool's watch budget is outside this repository; the gate budget declares
  what the gate itself may take.
- `zuraffa_ci` 1.5.x exposes the step ceiling only as a CLI flag, not a
  per-repository declaration, so the adapter expresses it.
