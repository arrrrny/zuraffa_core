# Chore Implementation: Acceptance follow-up for PR #445

- **Slug**: acceptance-followup-pr-445
- **Implemented**: 2026-12-20
- **Assessment**: ./assessment.md
- **Status**: applied

## Summary

Measured the two gates #436's last acceptance item names, on master and then
on this branch. Coverage was already clean once the known loading flake was
rerun; the mutation sweep was red: 15 of 188 mutants survived across the
reaction-bus sources behind the five edge cases. Every survivor is now killed
by a new test (eight distinct mutant texts) or removed with a provably
unreachable line (the buffer clear), and the re-sweep is 183/183 at 100%.

The bus was split into part files by #437 after PR #445, so the sweep covers
the four scoped sources the edge-case code now lives in, not the two the
issue's line numbers name.

## Changes

| File | Change | Notes |
|------|--------|-------|
| `lib/src/runtime/pipeline/zfa_reaction_bus_buffer.dart` | modified | Deleted `if (_closed && _buffer.isNotEmpty) clearBuffer();` from `_drain`'s `finally`. The loop ignores a pause once closed (`!_paused || _closed`), so it can only stop with items left while the bus is open; `_closed && non-empty` is unreachable, and every mutant of the condition was unkillable. The comment now carries the proof. |
| `test/unit/pipeline/zfa_reaction_bus_test.dart` | modified | Six tests: `ArgumentError.name`/`message` for `maxCascadeDepth` and `maxDepth`; the hop telemetry span (id, attempts, ok/error); a value-equal re-entry halted as `reaction.cycle`; a retry-keyed loop halted by the reaction `maxDepth` at the third hop (kills the `+ 1`/`count + 1`/`!=` mutants); the chain `maxCascadeDepth` boundary at its own bound. |
| `mutation-weights.txt` | modified | Census as the gate wrote it: `zfa_reaction_bus_buffer.dart` 5 → 0, stale `jsonl_journal_storage.dart` 45 → 49, per-line rows refreshed. |
| `.specify/chores/acceptance-followup-pr-445/` | added | `issue.md`, `assessment.md`, this report, `pr-body.md`. |

## Diff Highlights

The three genuinely unobserved behaviours, and what pins them now:

- **Hop telemetry**: `telemetry?.record(zfaContextSpanRecord(...))` had no
  test at all. The new test runs one ok hop and one failing hop through
  `RecordingTelemetrySink` and asserts each `zfa.reaction.hop` record's
  `reactionId`, `attempts` and `TelemetryStatus`.
- **The fired list**: `fired.add(hop)` feeds `_isCycle` and the chain guard.
  A reaction resolving to the same intent used to be halted as
  `reaction.cycle`; with the append gone it runs to a depth halt instead, so
  the test asserts the exact code and message, not just a failure.
- **Depth arithmetic**: `fired.length + 1`, `count + 1` and `(firedBy[…] ?? 0) + 1`
  were only exercised away from their boundaries. The tests sit exactly on
  them: a retry-keyed self-loop with `maxDepth: 2` must halt on the third hop,
  and a `maxCascadeDepth: 2` bus must halt at its own guard with the
  reaction's looser `maxDepth: 5` out of the way.

The buffer condition is deleted rather than tested: at the `finally`, a
non-empty buffer implies the bus is still open (the loop would have flushed
it otherwise), so the branch's only action state cannot occur. `clearBuffer`
is still used by `drainAndClose`'s timeout path and is still public.

## Verification

- `dart analyze --fatal-infos` → `No issues found!`
- `dart format --output=none --set-exit-if-changed .` → `Formatted 363 files (0 changed)`
- `dart run tool/check_invariants.dart` → `check_invariants: OK`
- mirror suites `dart test -j 2 test/unit/pipeline/zfa_reaction_bus_test.dart test/unit/pipeline/zfa_resilience_middlewares_test.dart` → **90 passed** (84 before this branch)
- coverage, master `eba0b46`: first run exit 3 on a LOADING failure of
  `test/contracts/src/runtime/config/zfa_feature_flag_zorphy_contract_test.dart`
  (passes standalone, 6/6), rerun → `zuraffa_core 7056 / 7056 executable lines covered (100.00%)`, pass.
- coverage, branch head `01fc6d9` → `zuraffa_core 7055 / 7055 executable lines covered (100.00%)`, `coverage: pass`, exit 0, 8m46s.
- scoped mutation sweep (`zuraffa_mutation_gate --run`, mutation_test 1.8.1,
  four sources, per-mutant command the two mirror suites with `--fail-fast`):
  - before the fix: 188 mutants, 173 killed, **15 undetected** (all in the bus
    parts; the 84 resilience mutants were all killed).
  - every survivor re-proven: the exact mutant applied one at a time to the
    branch source, its killing test run, restored. **8/8 red**, each failing
    in the named test.
  - after the fix, at `cd8629b`: 183 mutants (the five buffer-condition
    mutants no longer exist), `Undetected Mutations: 0 (0.00%)`, quality A,
    17m23s. The buffer file reports `0 mutations`, so the gate's completeness
    check needs its zero-mutant waiver; re-graded with
    `--allow-zero-mutants --zero-mutant-evidence <out>/mutation-test-report.html`
    → `{"passed": true, "total": 183, "killed": 183, "undetected": 0, "blocked": 0}`.
- `zfa tdd verify --branch --base master --no-tasks` → **FAIL (0/1 lib files
  test-first)**: `NO_TEST lib/src/runtime/pipeline/zfa_reaction_bus_buffer.dart
  no paired test for behaviour commit cd8629b (expected
  test/runtime/pipeline/zfa_reaction_bus_buffer_test.dart)`. The auditor pairs
  a source with a path-mirrored test file; this repo covers the bus under
  `test/unit/pipeline/`. The PR body carries the test-after waiver.

## Deviations from Assessment

- The assessment named two sources; the sweep covers four because #437 split
  the bus into part files after PR #445 (`zfa_reaction_bus_buffer.dart`,
  `zfa_reaction_bus_cascade.dart`).
- The per-mutant command carries `--fail-fast`: a mutant that negates the
  dispatch condition deadlocks every test that awaits a buffered run, and
  without it one such mutant burns the 30 s suite timeout once per hanging
  test. It cannot change a kill into a survivor.
- The census corrected an unrelated stale row (`jsonl_journal_storage.dart`
  45 → 49) because it is holistic; the table is committed as the gate wrote
  it, not hand-edited.

## Follow-ups

- The repository-wide sharded sweep (3,683 mutants over 152 files) remains
  the merge gate's CI job; this chore measured the slice the issue is about.
