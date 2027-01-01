# TDD cycle log — 876 phase attempt + park seam

All commands: `dart test -j 2 test/durable/task/zfa_task_phase_runtime_test.dart`
(from the package root). The stub tree is commit eb37cce + bc83add (the
compile-only stub); the wired tree is 7d163db; the guarded tree is 28ef54c.

## Cycle 1: AC1
- red: `dart test -j 2 test/durable/task/zfa_task_phase_runtime_test.dart` → `00:00 +0 -1 ... AC-1: attempt increments across retries and the row records them [E] Expected: [1] Actual: [0]`
-> the stub `ZfaPhaseRuntime.attempt` returns 0, so the phase records 0 instead of the 1-based attempt.
- green: after 7d163db wires the attempt from the owned record, the same command → `00:00 +6: All tests passed!`

## Cycle 2: AC2
- red: same command → `00:00 +0 -2 ... AC-2: the hook patches the row with the runner-computed due instant [E] Expected: [(1, 3000)] Actual: []`
-> the stub stores `onTaskParked` but invokes nothing, so no park is reported (the row still parked via the pre-existing `recordAttempt` path).
- red (fail-closed, after wiring but before the guard, 7d163db): same command → `00:00 +3 -1 ... AC-2: a throwing park hook cannot change the settle (fail-closed) [E] Expected: 'transient 1' Actual: 'Bad state: hook boom'`
-> with the hook wired and no guard, the hook throw became the task outcome instead of the phase's own failure.
- green: after 28ef54c adds the fail-closed guard, the same command → `00:00 +6: All tests passed!`

## Cycle 3: AC3
- red (mutation): temporarily add a hook call to the terminal path, then run the AC-3 control → `Expected: empty Actual: [(1, 2000)]`
-> the AC-3 test guards "a terminal failure never parks or hooks"; the temporary mutation is reverted and the tree returns to green (28ef54c → `All tests passed!`).

## Final state

- `dart test -j 2` on the new file: `00:00 +6: All tests passed!`
- `dart analyze --fatal-infos`: No issues found.
- `dart format --set-exit-if-changed` on touched paths: clean.
- Full task slice (new file + retry/settle_failure/phase_typed/lease/lifecycle/recovery/child_task): `00:03 +144: All tests passed!`
- `dart run api_summary --check --allow-non-public-types`: green after regenerating `api.txt` with the two new public members.