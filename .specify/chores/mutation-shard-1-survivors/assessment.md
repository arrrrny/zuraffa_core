# Chore Assessment: mutation survivors in CI run 51596661034 (full certification)

- **Slug**: mutation-shard-1-survivors
- **Created**: 2026-12-24
- **Source**: https://github.com/arrrrny/zuraffa_core/actions/runs/51596661034 (GitHub Actions run, in progress at assessment time)
- **Verdict**: in scope
- **Size**: medium

## Report (summarized)

CI run 51596661034 on `master` (`CI Gate` / 51596661034) fails the
`mutation_gate_shards` aggregate job: shard 1/12 of the 12-way mutation sweep
did not reach 100% kills. The run was still in progress when this assessment was
written, so additional shards may also fail and their survivors are part of the
same chore. All other gates in the run (format, invariants, coverage,
proof_chain, generated-parts, example, analyze, api.txt golden) pass.

## Summary

The repo enforces a 100% mutation kill floor: `scripts/mutation_gate.sh` fails
closed on any surviving mutant, and there is no survivor registry or exclusion
list (`mutation-scope.xml` covers every hand-written `lib/**/*.dart` source;
generated `*.zorphy.dart` parts are excluded only because their bodies are
builder output). Shard 1/12 sweeps these files (mass 299 mutants):

- `lib/src/durable/migration/zfa_schema_migration.dart` (17)
- `lib/src/durable/sync/zfa_outbox_storage.dart` (25)
- `lib/src/runtime/link/zfa_link.dart` (36)
- `lib/src/runtime/platform/zfa_platform_failure_mapper.dart` (3)
- `lib/src/runtime/platform/zfa_platform_port.dart` (5)
- `lib/src/runtime/state/zfa_feature_state.dart` (9)
- `lib/src/testing/background_scheduler_conformance_suite.dart` (158)
- `lib/src/testing/conformance/idempotency/committed_records.dart` (32)
- `lib/src/testing/conformance/store_adapter_suite_batch.dart` (14)

The chore is to kill every surviving mutant reported by the full run, by
strengthening the assertion that misses it or reshaping the source so the
mutant is no longer equivalent-but-surviving — never by narrowing scope,
adding an exemption, or weakening the gate. Some fixes may land in
`lib/src/testing/**` conformance suites (previous run left a survivor there,
see `.specify/chores/mutation-survivor-background-scheduler`).

## Constitution Check

No `.specify/constitution.md` is present. The repository's `AGENTS.md` mutation
rules apply directly and bind this chore:

- **No backlog registry** — `mutation-scope.xml` covers every hand-written
  `lib/**/*.dart` source; a new `lib/**/*.dart` source MUST be listed in the
  manifest in the same PR.
- **An unkillable mutant is a source-shape finding, not an exclusion** — fix the
  test or reshape the source; never narrow the scope.
- Generated `*.zorphy.dart` parts must NOT be added to the manifest.
- `dart analyze --fatal-infos` clean, `dart test` green on every commit.

## Affected Paths

- `scripts/mutation_gate.sh`, `mutation-scope.xml`, `mutation-weights.txt` — the
  gate and its partition; expect NO changes unless the fix requires a new
  hand-written source (which would require a manifest + weights update).
- Shard 1 sources listed above — where the surviving mutants live.
- `test/**` — where the assertions that miss the mutants should be strengthened.

## Proposed Approach

**Preferred**: wait for run 51596661034 to complete so the full set of failed
shards and their survivor reports is known, then for each surviving mutant:
1. Reproduce the mutant locally (apply the mutation, run the mapped test, see
   the green run that proves the gap).
2. Strengthen the test assertion or reshape the source so the mutant changes
   observable behavior the tests cover.
3. Re-run the affected shard locally (`bash scripts/mutation_gate.sh
   --weights mutation-weights.txt --emit-shard-config <i>/12 shard-config.xml`
   then sweep+grade) to confirm 100% before pushing.
4. Open a PR; if the run reports more mutations as it completes, fold them into
   the same PR rather than a second one.

**Alternatives**: none acceptable — the repo has no survivor whitelist and
explicitly forbids exclusions.

**Paths likely to change**: `lib/src/**` and/or `test/**` only; never
`mutation-scope.xml`/exemptions for the fix itself.

**Verification to run**:
- `dart analyze --fatal-infos`, `dart test` green.
- The affected shard(s) sweep + grade to 100% kills locally.
- `dart run tool/check_invariants.dart` (no `*Impl`, no new lib sources
  unlisted in `mutation-scope.xml`).

## Risks & Considerations

- The run is incomplete: more shards may fail, so the final fix set may grow.
  Fix everything in one PR.
- Shards take ~1h20m each in CI; local sweeps of a shard are the fast loop.
- A survivor that is a true equivalent mutant (behaviorally identical change)
  must still be resolved by source reshaping per AGENTS.md — the engine does not
  classify equivalents.

## Open Questions

- [NEEDS CLARIFICATION: none — the CI artifact is the source of truth once the run completes]

## Outcome (this PR)

Shards that reported survivor artifacts were fixed and verified locally with
narrowed sweeps (0 undetected, quality A; full suite green; analyze clean):

- Shard 11 — `zfa_signals.dart:398` (a removed `_queue.remove(this)` in
  `ZfaEffect.dispose`) killed via a `@visibleForTesting isQueued` seam plus a
  queued-dispose test. 22 `task_suite_attempts.dart` mutants killed: `arg2`
  operand swaps via `expectTrue(a == b)`, seed pinning of due/lease instants,
  dashless owner strings, number/dash-free reason strings, a successful-attempt
  persistence block, and a `Due:soon` boundary seed with a due pin.
- Shard 10 — the 8 `store_adapter_suite_watch_query.dart` survivors are caught
  by the existing conformance suites (narrowed sweep 0 undetected); the full
  per-mutant "undetected" were the 900s per-mutant timeouts under CI load, not
  real gaps (the fast narrowed command catches all of them).

Shards with NO survivor report cannot be fixed without data and need the run to
complete/re-run: shard 1 failed without uploading an artifact, and shards 0/8/9
were cancelled. The run was still queued at PR time. This PR fixes the reported
10/11 survivors and re-verifies the changed files; the PR `mutation_pr` gate
re-checks the changed slice with import-based selection.
