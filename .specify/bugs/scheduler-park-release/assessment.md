# Bug Assessment: background scheduler conformance suite encodes the superseded park-release contract

- **Slug**: scheduler-park-release
- **Created**: 2027-01-01T00:00:00Z
- **Source**: https://github.com/arrrrny/zuraffa_core/issues/895
- **Verdict**: valid
- **Severity**: low

## Report (verbatim or summarized)

Issue #895 (label `bug`, author arrrrny): running `dart test -j 2` in
`zuraffa_background_platform_interface` on the fixed branch (zuraffa_flutter#180,
fix/issue-180 @6637564) yields 52 tests, 1 red:

```
test/background_scheduler_conformance_test.dart: ZfaBackgroundScheduler
conformance suite a retryable failure after a park releases the park
Expected: <false>  Actual: <true>
trace: zuraffa_core/src/testing/background_scheduler_conformance_suite.dart:413
(ZfaBackgroundSchedulerConformanceSuite.run)
```

The shared suite case asserts the OLD buggy contract: that `failedRetryable`
after a park RELEASES the park. The corrected
`zuraffa_background_platform_adapter.recordRunOutcome` PRESERVES the park
(fix #180), and the new conformance test "issue #180: a failedRetryable after
a park PRESERVES the park and the checkpoint" plus the mirrored unit test
"preserves parked state semantics on failedRetryable" both pass. Every
published zuraffa_core dev.70-75 carries the stale case. Note: #811 is
journal-only and does not cover this suite.

## Symptom

The shared `ZfaBackgroundSchedulerConformanceSuite` case
" a retryable failure after a park releases the park and keeps the checkpoint"
(`lib/src/testing/background_scheduler_conformance_suite.dart:461`) asserts
`isParkedForForeground == false` after a `checkpointedForForeground` run
followed by a `failedRetryable` run. The corrected contract — only
`completed`/non-preserving outcomes release the park, and
`failedRetryable` preserves it (it keeps the checkpoint and burns one
attempt) — is the opposite. A consumer whose adapter follows the corrected
contract (zuraffa_flutter's, fixed in #180) therefore fails this one case:
a red suite caused by the suite's own stale expectation, not by the consumer.

## Reproduction

1. `dart test -j 2 test/conformance/background_scheduler_conformance_test.dart`
   in a checkout of zuagain_core at the stale commit — green, because the
   in-memory reference adapter also releases the park today (the stale case
   and the adapter agree on the old contract).
2. After the consumer adapter is corrected to preserve (zuagain_flutter #180),
   the same suite run against it is red: 1 of 52, the stale case.
3. Demonstrated locally in this repo by flipping the case's expectation while
   the adapter still releases: the control in
   `test/src/testing/background_scheduler_conformance_suite_test.dart` goes red.

## Suspected Code Paths

- `lib/src/testing/background_scheduler_conformance_suite.dart:461-480` — the stale case; asserts `expectFalse(isParkedForForeground)` after `failedRetryable`-after-park.
- `lib/src/durable/background/in_memory_background_scheduler.dart:176-190` — `recordRunOutcome` releases the park whenever `parksForForeground` is false, which includes the preserving outcome `failedRetryable`; this is why zuraffa_core's own reference adapter still reproduces the old contract.
- `lib/src/durable/background/zfa_background_run_outcome.dart` — the outcome flags: `failedRetryable` has `preservesCheckpoint: true`, `consumesRetryBudget: true`, `parksForForeground: false`; the park release in the adapter is driven by the wrong flag.

## Root Cause Hypothesis

The conformance suite was written when the contract was "a retryable failure
after a park releases the park". fix #180 corrected the semantics — only
`completed`/non-preserving outcomes release the park — in the consumer
adapter, but zuraffa_core's shared suite and its in-memory reference adapter
still implement the superseded rule: the adapter's `else` branch drops the
park on any non-parking outcome, including `failedRetryable`, which
preserves the checkpoint. The suite was never updated, so consumers on the
corrected contract fail one conformance case. Confidence: high.

## Proposed Remediation

**Preferred**: align zuraffa_core to the corrected contract in two
minimal, paired edits:

1. `lib/src/testing/background_scheduler_conformance_suite.dart` — retitle the
   case to "a retryable failure after a park PRESERVES the park and keeps
   the checkpoint" and flip the post-`failedRetryable` assertion to
   `expectTrue(isParkedForForeground)` (attempt count 1 and the checkpoint
   stay asserted).
2. `lib/src/durable/background/in_memory_background_scheduler.dart` — release
   the park only for non-preserving outcomes (`completed`); on a preserving
   outcome that does not re-park (`failedRetryable`), keep the park as it
   was (still burning one attempt and keeping the checkpoint). This keeps
   the reference adapter conforming to the corrected contract and keeps
   zuraffa_core's own conformance control green.

**Alternatives** (optional):
- Update the suite only, and leave the adapter — rejected: zuraffa_core's own
  control test goes red (the in-memory adapter is the suite's reference
  subject), so the repo would ship red.
- Broaden the suite into a new case alongside the old — rejected: the old
  case encodes the superseded contract and would stay red against any
  corrected adapter; the issue asks to update it, not add beside it.

**Files likely to change**:
- `lib/src/testing/background_scheduler_conformance_suite.dart`
- `lib/src/durable/background/in_memory_background_scheduler.dart`

**Tests to add or update**:
- The updated conformance case itself (the RED expectation, GREEN after the
  adapter fix), committed before the adapter change.
- No new case needed: the existing "failedRetryable preserves the checkpoint
  and burns one retry per run" (clean-slate) and "completed releases ... the
  park" cases pin the sibling paths and must stay green.

**Publish**: a zuagain_core dev release (dev.76+; the tree is at
8.0.0-dev.76) containing both edits so zuagain_flutter can resolve it and
fix/issue-180 can open a green PR.

## Risks & Considerations

- The adapter change is a behavior alignment for the in-memory reference:
  `failedRetryable` after a park now keeps it instead of releasing it — the
  corrected contract, no data-loss path (the checkpoint and attempts are
  untouched; only an already-parked task stays parked across a retryable
  failure, which is the corrected semantic).
- The suite case rename changes a registered test name; the meta-test pins
  the case COUNT (17), not this name, so the pin is unaffected. The two
  cancel-case names it pins are untouched.
- Publishing must pass the fleet release gate (clean-checkout CI simulation)
  before `dart pub publish`.

## Open Questions

- [NEEDS CLARIFICATION: none — the remediation is fully specified by the
  issue body and the corrected contract.]
