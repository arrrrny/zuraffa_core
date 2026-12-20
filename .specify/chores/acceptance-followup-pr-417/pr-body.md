## Summary

The mutation gate was RED for PR #417's store slice: four `removeVoidCall1`
mutants of `_revisions.queueIndexTouch(...)` in
`lib/src/durable/store/zfa_store_indexes.dart` (:173, :200, :208, :223)
survived `dart test -j 2 test` (issue #420's trigger comment).

- **:173 / :200 / :223 were dead code.** `watchCandidates` subscribes every
  watcher of a tuple to each candidate key, and `notify()` / the batch commit
  always stamp the mutated key, so a key LEAVING a tuple is observed through
  its own key revision — the tuple touch on the way out woke nobody the key
  stamp did not already wake. Deleted, per the AGENTS.md precedent for "a call
  whose removal changes nothing cannot be killed". `forget` / `forgetTuple`
  return `void` now that no caller reads the tuple back, and `forgetChanges`
  lost its orphaned `bucket` parameter.
- **:208 was a test gap.** A patched key ENTERING the watched tuple is seen
  only by the tuple touch (no watcher was subscribed to a key that was not in
  the tuple). Pinned by a new test, proven red against the exact mutant
  (`Expected: <2>, Actual: <1>`) before the line was trusted. Two sibling
  tests pin the upsert-out and delete leave paths through the key stamp alone.
- The invariant is documented on both sides of the seam (`queueIndexTouch`,
  `_tupleRevisions`, `_indexRevisions`, `watchCandidates`).

Also: `pubspec.lock` resolved against pub.dev (public package), and
`mutation-weights.txt` re-measured for `zfa_store_indexes.dart` (85 → 76).

## Changes

| File | Change | Notes |
|------|--------|-------|
| `lib/src/durable/store/zfa_store_indexes.dart` | modified | 3 dead `queueIndexTouch` calls deleted; `forget`/`forgetTuple` → `void`; `forgetChanges` drops `bucket`; invariant documented |
| `lib/src/durable/store/zfa_store_revisions.dart` | modified | doc comments only |
| `lib/src/durable/store/zfa_store_watches.dart` | modified | doc comment only |
| `test/unit/store/zfa_index_test.dart` | modified | 3 new `narrowed watchQuery` tests |
| `mutation-weights.txt` | modified | `zfa_store_indexes.dart` 85 → 76 |
| `pubspec.lock` | modified | pub.dev hosted URLs |
| `.specify/chores/acceptance-followup-pr-417/` | added | assessment, issue record, implementation report |

The weights regeneration is holistic, so besides `zfa_store_indexes.dart` it
also corrects two rows master had stale — `zfa_services.dart` 50 → 416 and
`zfa_money_extensions.dart` 40 → 65 (#404 / #415 landed after the last
regeneration, which was #417's merge) — and carries the gate's per-line census
rows (`# mutant-line` / `# mutant-span`, the `--shard-budget` input) in its
canonical row order. Hand-editing one row would have been a hand-edit of
generated output, so the table is committed as `--measure-weights` wrote it.

## Verification

- TDD red/green (:208): with the exact `removeVoidCall1` mutant applied,
  `a patch that moves a key INTO the candidate set re-evaluates` fails
  `Expected: <2>, Actual: <1>` ("the patch tuple touch must notify"); with the
  line restored it passes.
- `dart test -j 2 test/unit/store` → **359 passed** (356 + 3 new).
- `dart test -j 2 test` → **3491 passed** (3488 + 3 new).
- `dart analyze --fatal-infos` → No issues found; `dart format --set-exit-if-changed lib test` → 0 changed; `dart run tool/check_invariants.dart` → OK.
- `zfa tdd verify --branch --base master --no-tasks` → **FAIL (0/3 lib files test-first)**, waived below.
- Mutation survey of the changed file: not run locally — host load averaged
  430+ on 16 cores, where a per-mutant sweep would take hours and deepen the
  contention. Structural evidence: the three deleted lines no longer exist and
  `forget*` returns nothing to mutate. This PR's diff-scoped
  `zuraffa_mutation_gate` run is the authoritative verdict.
- The weights census ran through the gate directly
  (`--allow-dirty --out /var/tmp/zc-census`) because
  `scripts/mutation_gate.sh --measure-weights` refuses a clean tree here: the
  gate's startup deletes the tracked `mutation-out/*.xml` before its
  dirty-tree guard (arrrrny/zuraffa_mutation_gate#52, tracked in
  arrrrny/zuraffa_core#430).

TDD gate: `zfa tdd verify --branch --base master` → **FAIL (0/3 lib files test-first)**. The auditor pairs each `lib/X.dart` with a path-mirrored `test/durable/store/X_test.dart`; this repo covers the store under `test/unit/store/zfa_index_test.dart`, so the pairing cannot resolve, and it counts the doc-comment-only edits in `zfa_store_revisions.dart` / `zfa_store_watches.dart` as behaviour commits.

test-after waiver (2026-12-19): the `zfa_store_indexes.dart` change deletes three unobservable calls and two dead return values — no new behaviour. The one test gap (:208, a patched key entering a watched tuple) was driven test-first — written and proven red against the exact `removeVoidCall1` mutant (`Expected: <2>, Actual: <1>`) before the line was trusted — but it lands in the same commit as the deletion because both pin the same invariant, and the auditor's git-history check cannot see a red phase that was never a committed red commit.

skill sync: n/a

Assessment: `.specify/chores/acceptance-followup-pr-417/assessment.md`

Closes #420
