# Feature Specification: phase attempt + park seam (issue #876)

**Feature Branch**: `feat/issue-876`

**Created**: 2027-01-01

**Input**: arrrrny/zuraffa_core issue 876 — expose the current attempt on
`ZfaPhaseRuntime` and add a post-phase park seam so a consumer tracker can
persist "attempt N, due at T" when a retryable `Err` parks a task.

The durable engine drives `ScrapeRun` rows through `ZfaTaskPhase` wrappers, but
a phase could not report its own attempt number and the runner computed a
parked retry's due instant only after the phase returned `Err`. This adds both
seams to `zuraffa_core`.

## Acceptance Criteria

- [AC1]: `ZfaPhaseRuntime` exposes the current attempt number (`int get attempt;`) and a test asserts it increments across retries.
- [AC2]: A post-phase park hook (`ZfaTaskRunner.onTaskParked`) patches a registered row's `nextAttemptAtMillis` when a retryable `Err` parks the task, and a test asserts the written due instant equals the runner-computed deadline (own failure and parked-child paths).
- [AC3]: Existing phase/runtime behavior is unchanged for non-retrying tasks (still compensated, never parked, no hook).

## Notes

- The hook fires after the row already carries the due instant, and fails
  closed: a throwing hook must not change the settle or masquerade as the task
  outcome (covered by AC2's fail-closed test).
- The public golden `api.txt` is regenerated with the two new public members.