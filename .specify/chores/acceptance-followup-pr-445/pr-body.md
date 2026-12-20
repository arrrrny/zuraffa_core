## Summary

Acceptance follow-up for #445 (the last item of #436): the 100% coverage and
mutation verdicts that PR #445 could not produce.

Coverage was already clean once the known loading flake was rerun, but the
mutation sweep was RED: 15 of 188 mutants survived across the reaction-bus
sources behind the five edge cases. Every survivor now has a kill: eight
distinct mutant texts are pinned by new tests, and one condition whose only
action state is unreachable is deleted instead of excluded. The re-sweep is
**183/183 killed, 0 undetected**.

The bus was split into part files by #437 after PR #445, so the sweep follows
the code into `zfa_reaction_bus_buffer.dart` and `zfa_reaction_bus_cascade.dart`
rather than the issue's old line numbers.

## Changes

| File | Change | Notes |
|------|--------|-------|
| `lib/src/runtime/pipeline/zfa_reaction_bus_buffer.dart` | modified | Deleted the `finally`'s `if (_closed && _buffer.isNotEmpty) clearBuffer();`. The drain loop ignores a pause once closed, so it can only stop with items left while the bus is open; the condition's action state is unreachable and every mutant of it was unkillable. Comment carries the proof; `clearBuffer` is still used by the timeout path and stays public. |
| `test/unit/pipeline/zfa_reaction_bus_test.dart` | modified | Six tests: `ArgumentError` name+message for `maxCascadeDepth`/`maxDepth`; the hop telemetry span (id, attempts, ok/error) through `RecordingTelemetrySink`; a value-equal re-entry halted as `reaction.cycle`; a retry-keyed loop halted by the reaction `maxDepth` exactly on the third hop; the chain `maxCascadeDepth` boundary at its own guard. |
| `mutation-weights.txt` | modified | Census as the gate wrote it: `zfa_reaction_bus_buffer.dart` 5 → 0, stale `jsonl_journal_storage.dart` 45 → 49, per-line census rows refreshed. |
| `.specify/chores/acceptance-followup-pr-445/` | added | `issue.md`, `assessment.md`, `implement.md`, this body. |

## Verification

- `dart analyze --fatal-infos` → `No issues found!`
- `dart format --output=none --set-exit-if-changed .` → `Formatted 363 files (0 changed)`
- `dart run tool/check_invariants.dart` → `check_invariants: OK`
- `dart test -j 2 test/unit/pipeline/zfa_reaction_bus_test.dart test/unit/pipeline/zfa_resilience_middlewares_test.dart` → **90 passed** (84 before this branch)
- `bash scripts/check_coverage.sh --min 100`:
  - master `eba0b46`, first run → exit 3, a LOADING failure of `test/contracts/src/runtime/config/zfa_feature_flag_zorphy_contract_test.dart`; that file passes standalone (6/6). The same class of flake #448 records.
  - master `eba0b46`, rerun → `zuraffa_core 7056 / 7056 executable lines covered (100.00%)`, pass.
  - branch head `01fc6d9` → `zuraffa_core 7055 / 7055 executable lines covered (100.00%)`, `coverage: pass`, exit 0, 8m46s.
- Scoped mutation sweep (`zuraffa_mutation_gate --run`, mutation_test 1.8.1, the four sources, per-mutant command the two mirror suites with `--fail-fast`, one clone dedicated to the sweep):
  - before: 188 mutants → 173 killed, **15 undetected** (all in the bus parts; the 84 resilience mutants were all killed).
  - each survivor re-proven by applying the exact mutant to the branch source, running its test, restoring it: **8/8 RED**.
  - after, at `cd8629b`: 183 mutants (the five buffer-condition mutants no longer exist) → `Undetected Mutations: 0 (0.00%)`, quality A, 17m23s. The buffer file reports `0 mutations`, so completeness needs the gate's zero-mutant waiver; re-graded with `--allow-zero-mutants --zero-mutant-evidence` → `{"passed": true, "total": 183, "killed": 183, "undetected": 0, "blocked": 0}`.
  - the repository-wide sharded sweep (3,683 mutants, 152 files) remains the merge gate's CI job.

acceptance checklist: none on the issue (#448's body quotes #436's last item; #436 is closed and carries no acceptance section here). The quoted item, clause by clause:

- [x] Unit tests cover all five edge cases. — the nine named tests are on master and the mirror suites are 90 green.
- [x] `dart analyze --fatal-infos` / `dart format --output=none --set-exit-if-changed` / `dart test` pass cleanly. — analyze `No issues found!`, format `0 changed`, the full suite green inside the passing coverage run.
- [x] 100% coverage. — `7055 / 7055 executable lines covered (100.00%)` on the branch head.
- [x] Mutation tests pass cleanly. — 183/183 killed on the four sources behind the five edge cases; the full-scope sweep is the merge gate's.

TDD gate: `zfa tdd verify --branch --base master --no-tasks` → **FAIL (0/1 lib files test-first)**: `NO_TEST lib/src/runtime/pipeline/zfa_reaction_bus_buffer.dart no paired test for behaviour commit cd8629b (expected test/runtime/pipeline/zfa_reaction_bus_buffer_test.dart)`. The auditor pairs a source with a path-mirrored test file; this repo covers the bus under `test/unit/pipeline/`.

test-after waiver (2026-12-20): the `zfa_reaction_bus_buffer.dart` change deletes one unreachable statement — no new behaviour. The six new tests were each driven red against the exact mutant they kill (8/8 proofs in `implement.md`) before being trusted, but they land in the same commit as the deletion, and the auditor's git-history check cannot see a red phase that was never a committed red commit.

skill sync: n/a

Assessment: `.specify/chores/acceptance-followup-pr-445/assessment.md`

Closes #448
