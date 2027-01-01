# Tasks: phase attempt + park seam (issue #876)

- [ ] AC1 — add `int get attempt` to `ZfaPhaseRuntime`, wire it from the owned record in `ZfaTaskRunner`, and prove it increments across retries (`test/durable/task/zfa_task_phase_runtime_test.dart`).
- [ ] AC2 — add the `onTaskParked(attempt, nextAttemptAtMillis)` seam, fire it after the row is patched on both park paths (own failure and parked child), fail closed on a throwing hook, and prove the written due instant equals the runner-computed deadline.
- [ ] AC3 — prove non-retrying tasks still compensate and never park/hook (controls), with a mutation-red confirming the AC-3 test guards the terminal path.
## TDD remediation

- [ ] Remediate finding 1 (HIGH): AC1 is DONE with no red-phase entry — see /var/tmp/issue-876-f066a609-329c-437f-bcd2-4c5069d08baf/specs/876-phase-attempt-park-seam/tdd/cycle-log.md
- [ ] Remediate finding 2 (HIGH): AC2 is DONE with no red-phase entry — see /var/tmp/issue-876-f066a609-329c-437f-bcd2-4c5069d08baf/specs/876-phase-attempt-park-seam/tdd/cycle-log.md
- [ ] Remediate finding 3 (HIGH): AC3 is DONE with no red-phase entry — see /var/tmp/issue-876-f066a609-329c-437f-bcd2-4c5069d08baf/specs/876-phase-attempt-park-seam/tdd/cycle-log.md
- [ ] Remediate finding 4 (MED): AC1 has no cycle-log entry — see /var/tmp/issue-876-f066a609-329c-437f-bcd2-4c5069d08baf/specs/876-phase-attempt-park-seam/tdd/cycle-log.md
- [ ] Remediate finding 5 (MED): AC2 has no cycle-log entry — see /var/tmp/issue-876-f066a609-329c-437f-bcd2-4c5069d08baf/specs/876-phase-attempt-park-seam/tdd/cycle-log.md
- [ ] Remediate finding 6 (MED): AC3 has no cycle-log entry — see /var/tmp/issue-876-f066a609-329c-437f-bcd2-4c5069d08baf/specs/876-phase-attempt-park-seam/tdd/cycle-log.md

## TDD remediation

- [ ] Remediate finding 1 (HIGH): AC1 is DONE with no red-phase entry — see /var/tmp/issue-876-f066a609-329c-437f-bcd2-4c5069d08baf/specs/876-phase-attempt-park-seam/tdd/cycle-log.md
- [ ] Remediate finding 2 (HIGH): AC2 is DONE with no red-phase entry — see /var/tmp/issue-876-f066a609-329c-437f-bcd2-4c5069d08baf/specs/876-phase-attempt-park-seam/tdd/cycle-log.md
- [ ] Remediate finding 3 (HIGH): AC3 is DONE with no red-phase entry — see /var/tmp/issue-876-f066a609-329c-437f-bcd2-4c5069d08baf/specs/876-phase-attempt-park-seam/tdd/cycle-log.md
- [ ] Remediate finding 4 (MED): AC1 has no cycle-log entry — see /var/tmp/issue-876-f066a609-329c-437f-bcd2-4c5069d08baf/specs/876-phase-attempt-park-seam/tdd/cycle-log.md
- [ ] Remediate finding 5 (MED): AC2 has no cycle-log entry — see /var/tmp/issue-876-f066a609-329c-437f-bcd2-4c5069d08baf/specs/876-phase-attempt-park-seam/tdd/cycle-log.md
- [ ] Remediate finding 6 (MED): AC3 has no cycle-log entry — see /var/tmp/issue-876-f066a609-329c-437f-bcd2-4c5069d08baf/specs/876-phase-attempt-park-seam/tdd/cycle-log.md

## TDD remediation

- [ ] Remediate finding 1 (HIGH): AC1 is DONE with no red-phase entry — see /var/tmp/issue-876-f066a609-329c-437f-bcd2-4c5069d08baf/specs/876-phase-attempt-park-seam/tdd/cycle-log.md
- [ ] Remediate finding 2 (HIGH): AC2 is DONE with no red-phase entry — see /var/tmp/issue-876-f066a609-329c-437f-bcd2-4c5069d08baf/specs/876-phase-attempt-park-seam/tdd/cycle-log.md
- [ ] Remediate finding 3 (HIGH): AC3 is DONE with no red-phase entry — see /var/tmp/issue-876-f066a609-329c-437f-bcd2-4c5069d08baf/specs/876-phase-attempt-park-seam/tdd/cycle-log.md
- [ ] Remediate finding 4 (MED): AC1 has no cycle-log entry — see /var/tmp/issue-876-f066a609-329c-437f-bcd2-4c5069d08baf/specs/876-phase-attempt-park-seam/tdd/cycle-log.md
- [ ] Remediate finding 5 (MED): AC2 has no cycle-log entry — see /var/tmp/issue-876-f066a609-329c-437f-bcd2-4c5069d08baf/specs/876-phase-attempt-park-seam/tdd/cycle-log.md
- [ ] Remediate finding 6 (MED): AC3 has no cycle-log entry — see /var/tmp/issue-876-f066a609-329c-437f-bcd2-4c5069d08baf/specs/876-phase-attempt-park-seam/tdd/cycle-log.md
