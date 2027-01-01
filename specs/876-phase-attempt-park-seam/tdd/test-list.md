# TDD test list: phase attempt + park seam (issue #876)

Engine: raw Dart red-green-refactor. The merge gate is
`zfa tdd verify --branch --base origin/master --no-tasks`.

## Runtime attempt

| id | behavior | traces | kind | state | test |
|---|---|---|---|---|---|
| AC1 | `ZfaPhaseRuntime.attempt` is the 1-based current attempt and increments across retries; the row's `attemptCount` equals the parked attempts | AC1 | example | DONE | `test/durable/task/zfa_task_phase_runtime_test.dart` |

## Post-phase park seam

| id | behavior | traces | kind | state | test |
|---|---|---|---|---|---|
| AC2 | `onTaskParked` fires after the row is patched on both park paths, and the written `nextAttemptAtMillis` equals the runner-computed deadline; a throwing hook fails closed and cannot change the settle | AC2 | example | DONE | `test/durable/task/zfa_task_phase_runtime_test.dart` |

## Unchanged behavior

| id | behavior | traces | kind | state | test |
|---|---|---|---|---|---|
| AC3 | A non-retrying failure still compensates and never parks/hooks; a successful task completes without parking; a mutation-red confirms the AC-3 test guards the terminal path | AC3 | example | DONE | `test/durable/task/zfa_task_phase_runtime_test.dart` |

Cycle log: `tdd/cycle-log.md` records each actual RED command, observed
failure, and the GREEN result. No behavior is marked DONE from inspection
alone.