# Chore Assessment: Acceptance follow-up for PR #445

- **Slug**: acceptance-followup-pr-445
- **Created**: 2026-12-20
- **Source**: https://github.com/arrrrny/zuraffa_core/issues/448
- **Verdict**: in scope
- **Size**: small

## Report (verbatim or summarized)

Issue #448 tracks the one acceptance item of #436 that PR #445 left open:

> Unit tests cover all five edge cases; `dart analyze --fatal-infos`,
> `dart format --output=none --set-exit-if-changed`, `dart test`, 100%
> coverage, and mutation tests pass cleanly.

The issue records what was already proven: the unit tests for all five edge
cases exist and were verified in the diff. What had no clean verdict was the
last two gates:

- the coverage run hit an unrelated loading flake
  (`test/unit/state/async_slice_wire_test.dart`) and exited 3, so it produced
  no coverage verdict;
- the sharded mutation sweep was delegated to CI, whose checks were still
  queued (never ran) when PR #445 merged.

URL trust: `github.com` is allowlisted; the issue and its parents were read
through the authenticated `gh` CLI.

## Summary

No new behaviour is requested. The five edge-case fixes merged in PR #445
(merge commit `ddd4ef6`) and their tests are on master; the deliverable is an
honest, locally measured verdict for the two gates #436's last checkbox
names, and a fix for anything those gates find red.

Measured on master `eba0b46` (2026-12-20):

- `dart analyze --fatal-infos` -> `No issues found!`
- `dart format --output=none --set-exit-if-changed .` -> `0 changed`
- `dart run tool/check_invariants.dart` -> `check_invariants: OK`
- the two mirror suites -> 84 tests passed
- `bash scripts/check_coverage.sh --min 100` -> **100.00%
  (7056 / 7056 executable lines)** after one rerun. The first run ended exit 3
  on a LOADING failure of
  `test/contracts/src/runtime/config/zfa_feature_flag_zorphy_contract_test.dart`
  which passes standalone (6/6): the same host-contention flake class the
  issue records, not a coverage regression.
- the mutation sweep of the sources behind the five edge cases runs in a
  separate clone (see `implement.md` for the verdict).

## Constitution Check

`.specify/memory/constitution.md` is the unmodified template (placeholder
principles), so it adds no constraints. The repository rules in `AGENTS.md`
apply and bound the work:

- **Mutants — "an unkillable mutant is a source-shape finding, not an
  exclusion … fix the test or reshape the source, never narrow the scope."**
  A survivor found by the sweep is fixed by a test or a source reshape; the
  scope manifest is not narrowed and no exemption appears.
- **Mutants_gate** is 100% of the scope. The repository-wide sweep over all
  152 scoped files is the merge gate's sharded CI job; this chore measures
  the slice the issue is about and says so.
- **Weight table** — if a source's mutant count changes, its
  `mutation-weights.txt` row is re-measured in the same PR.
- **TDD gate** — a new killing test is written first and proven red against
  the exact mutant before it is trusted.
- **Analyze / format / test clean on every commit.**
- Dependency floor, public-surface allowlist, sealed-by-default, typed
  failures and the `StringBuffer` ban are untouched unless a survivor forces
  a source reshape, which the PR would state.

## Affected Paths

The five edge cases live in the reaction bus and the resilience middlewares.
The bus was split into part files after PR #445, so the code PR #445 changed is
now spread over three scoped sources:

- `lib/src/runtime/pipeline/zfa_resilience_middlewares.dart` (84 mutants) —
  `BulkheadMiddleware` queued-cancellation, `CircuitBreakerMiddleware` probe
  throw, `RateLimitMiddleware` backward clock.
- `lib/src/runtime/pipeline/zfa_reaction_bus.dart` (59 mutants) — the bus's
  public surface, `_nextReactionId`.
- `lib/src/runtime/pipeline/zfa_reaction_bus_cascade.dart` (40 mutants) —
  `_runNow`, retry backoff, dead-letter containment.
- `lib/src/runtime/pipeline/zfa_reaction_bus_buffer.dart` (5 mutants) — the
  buffer entries the cascade drains.
- `test/unit/pipeline/zfa_resilience_middlewares_test.dart` and
  `test/unit/pipeline/zfa_reaction_bus_test.dart` — the mirror suites; a
  survivor's kill test lands here.
- `mutation-weights.txt` — only if a source reshape changes a mutant count.
- `.specify/chores/acceptance-followup-pr-445/` — `issue.md`, this
  assessment, `implement.md`, `pr-body.md`.

## Proposed Approach

1. Run the repository's own gates on master, exactly as their scripts define
   them, and keep each verdict as command + output.
2. Coverage: the gate is the full suite with coverage; a loading flake is
   re-run, and the flaked file is proven to pass standalone before the rerun
   is accepted.
3. Mutation: sweep the four sources above (188 mutants) with their mirror
   suites as the per-mutant command, through `zuraffa_mutation_gate --run`
   with `--require-cover`, in its own clone so the sweep's working-tree
   mutations cannot touch the gate evidence or a concurrent run.
4. Every survivor is judged by the AGENTS.md rule: a real test gap gets a
   test proven red against the exact mutant; a call whose removal changes
   nothing is deleted. Re-sweep to a clean verdict.
5. Record the verdicts in `implement.md` and the PR body, and tick #436's
   last checkbox through the issue's own parity checklist if every clause is
   proven.

Alternatives considered: running the whole-scope sweep locally (152 files,
3,684 mutants, a full suite per mutant) is a multi-hour-to-multi-day job on a
shared 4-core host and is the merge gate's sharded CI job by design; sweeping
only the two files named in the issue would miss the code that the bus split
moved into the part files.

## Risks & Considerations

- **Flaky loading failures.** Recorded as flake only with the standalone pass
  as evidence; a second failure of the same file would be investigated, not
  rerun away.
- **Mutation sweep wall time.** 188 mutants at ~20-60 s each under host
  contention is roughly half an hour to two hours. The clone is disposable
  and the branch on the remote is the only backup.
- **Survivor ambiguity.** An equivalent mutant is not excluded; per AGENTS.md
  the answer is a source reshape or a direct assertion.

## Open Questions

None. The issue's ask is one composite acceptance item and the gates define
what "cleanly" means.
