# Chore Assessment: mutation survivor in the background-scheduler conformance suite

- **Slug**: mutation-survivor-background-scheduler
- **Created**: 2026-12-23
- **Source**: https://github.com/arrrrny/zuraffa_core/issues/513 (pasted issue body)
- **Verdict**: in scope
- **Size**: small

## Report (summarized)

The scheduled CI triage reported `CI Gate` / `mutation_pr` failing with a
survivor in `lib/src/testing/background_scheduler_conformance_suite.dart`.
The issue is a record of a mutation-ratchet failure, not a product defect: the
suite is the test body every `ZfaBackgroundSchedulerPort` adapter runs, so a
surviving mutant there means the suite itself does not assert one of its own
contracts.

## Summary

One mutant of the suite survives the suite's own tests, which fails the 100%
mutation gate. The chore is to strengthen the conformance case so every mutant
of the touched source is killed. No runtime behavior changes and no production
source is touched.

## Constitution Check

No `.specify/constitution.md` is present in this checkout. The repository's
`AGENTS.md` mutation rules apply instead: "an unkillable mutant is a
source-shape finding, not an exclusion" and "fix the test or reshape the
source, never narrow the scope". The approach keeps `mutation-scope.xml`
untouched and reshapes the test body, so it honors that rule.

## Affected Paths

- `lib/src/testing/background_scheduler_conformance_suite.dart:225` — the
  `cancels one task and its bookkeeping` case; its `_expectOk(schedulePeriodic(...))`
  call was removable because the ledger assertions keyed off the literal
  `cancelId`, not off the listed registration.
- `test/conformance/background_scheduler_conformance_test.dart` — the
  `package:test` adapter that executes the suite (verification only).

## Proposed Approach

**Preferred**: make the listed registration load-bearing. Read the single
scheduled entry's id after scheduling and drive the checkpoint, retry/park
ledger assertions and the `cancel` call with it. If the `schedulePeriodic`
call is removed, `.single` throws on the empty list; if an assertion is
removed, the id is still consumed by the following operations, so no
standalone void statement is left to survive.

**Paths likely to change**:
- `lib/src/testing/background_scheduler_conformance_suite.dart`

**Verification to run**:
- `dart test -j 2 test/conformance/background_scheduler_conformance_test.dart`
- a single-file mutation sweep of the suite (121 mutants) with the
  conformance test as its command: 0 undetected.

## Risks & Considerations

- The suite is shared by every OS-tier adapter; a stricter case must still
  pass on the in-memory reference implementation.
- Adding assertions can add mutants of its own, so the sweep is rerun after
  every edit until it reports zero survivors.

## Open Questions

- None.
