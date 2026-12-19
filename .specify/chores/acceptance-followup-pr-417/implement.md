# Chore Implementation: Acceptance follow-up for PR #417

- **Slug**: acceptance-followup-pr-417
- **Implemented**: 2026-12-19
- **Assessment**: ./assessment.md
- **Status**: applied

## Summary

Made the mutation gate's verdict for PR #417's store slice honest at 100%:
deleted the three `_revisions.queueIndexTouch(...)` calls whose removal no
observer could detect, and pinned the fourth survivor (a patched key entering a
watched tuple) with a test proven red against the exact mutant before the line
was trusted. `pubspec.lock` is resolved against pub.dev in a separate commit.

## Changes

| File | Change | Notes |
|------|--------|-------|
| `lib/src/durable/store/zfa_store_indexes.dart` | modified | Deleted the removed-tuple `queueIndexTouch` in `recordChanges` (:173) and `recordPatched` (:200) and the delete-path touch in `forgetChanges` (:223). `forget` / `forgetTuple` now return `void` (no caller reads the tuple back once the touches are gone, and a dead return is a shape the gate cannot kill). `forgetChanges` lost its orphaned `bucket` parameter; `deleteRaw` updated. Doc comments state the key-stamp invariant. |
| `lib/src/durable/store/zfa_store_revisions.dart` | modified | Doc comments only: `_tupleRevisions` / `_indexRevisions` no longer claim a leaving key notifies them; `queueIndexTouch` documents that callers queue the entering side only. |
| `lib/src/durable/store/zfa_store_watches.dart` | modified | Doc comment only on `watchCandidates`: its candidate-key subscriptions carry the leaving side, so a change that stops subscribing candidate keys must restore the leaving touches. |
| `test/unit/store/zfa_index_test.dart` | modified | Three tests in `narrowed watchQuery`: a patch moving a key INTO the watched tuple re-evaluates (kills :208); an upsert moving a candidate out re-evaluates through the key stamp alone; a delete of a candidate re-evaluates through the key stamp alone. |
| `mutation-weights.txt` | modified | `zfa_store_indexes.dart` row re-measured by `--measure-weights`: 85 → 76. Holistic regeneration: also corrects `zfa_services.dart` 50 → 416 and `zfa_money_extensions.dart` 40 → 65 (stale on master), and carries the gate's per-line census rows. |
| `pubspec.lock` | modified | Hosted URLs resolved from pub.dev (public package); separate commit `19ee88d`. |
| `.specify/chores/acceptance-followup-pr-417/` | added | `issue.md`, `assessment.md`, this report, `pr-body.md`. |

## Diff Highlights

Before, every index update queued a touch for the tuple it left:

```dart
final removed = update.index.forgetTuple(previousTuple, storedKey);
if (removed != null) {
  _revisions.queueIndexTouch(bucket, update.index.name, removed); // unobservable
}
```

`watchCandidates` subscribes each watcher of tuple T to `tupleRevisionFor(T)`
AND to `keyRevisionFor(k)` for every key already in T, and `notify()` / the
batch commit always `touchKey` the mutated key. A key leaving T is therefore in
every T-watcher's key set: the key stamp already re-runs it and the tuple stamp
added nothing. After:

```dart
update.index.forgetTuple(previousTuple, storedKey);
final added = update.index.recordTuple(
  update.nextTuple,
  update.nextValues,
  storedKey,
);
if (added != null) {
  // The one side no watcher can see through its candidate keys.
  _revisions.queueIndexTouch(bucket, update.index.name, added);
}
```

## Verification

- `dart test -j 2 test/unit/store/zfa_index_test.dart --name "patch that moves a key INTO"` with the exact `Line208 removeVoidCall1` mutant applied (the added-tuple `queueIndexTouch` in `recordPatched` removed) → **red**: `Expected: <2> Actual: <1>` — "the patch tuple touch must notify".
- Same command with the line restored → **green**.
- `dart test -j 2 test/unit/store/zfa_index_test.dart` (intact baseline, before the deletions) → 62 passed.
- `dart test -j 2 test/unit/store` (after the deletions and the `void` change) → 359 passed.
- `dart format --output=none --set-exit-if-changed lib test` → 0 changed (343 files).
- `dart analyze --fatal-infos` → No issues found.
- `dart run tool/check_invariants.dart` → OK.
- `dart test -j 2 test` (full suite, the manifest's own command) → **3491 passed** (3488 + the 3 new tests), exit 0, 26m37s wall under the host load.
- `mutation-weights.txt` census (`--measure-weights`, gate 0.12.2) → measured 3,502 mutants across 140 files; `zfa_store_indexes.dart` 85 → 76 (the three void calls, their three `removed != null` guards and the dead `forget*` returns). The census is holistic, so the regenerated table also corrects two rows master had stale — `zfa_services.dart` 50 → 416 and `zfa_money_extensions.dart` 40 → 65 (#404 / #415 landed after the last regeneration, which was #417's merge) — and carries the gate's per-line census rows (`# mutant-line` / `# mutant-span`, the `--shard-budget` input) in its canonical row order. Ran through the gate directly (`--allow-dirty --out /var/tmp/zc-census`, see Deviations); 16m45s under the host load.
- Mutation survey of `zfa_store_indexes.dart` → **not run locally**. Host load averaged 430+ on 16 cores (another agent's VM, Flutter testers and dart processes), where a per-mutant sweep of the store suite would take hours and deepen the contention. The structural evidence for the three deleted touches is that the lines no longer exist, so no mutant can be generated from them, and `forget*` no longer returns a value; the :208 survivor is killed by the red/green above. CI's diff-scoped `zuraffa_mutation_gate` on this PR is the authoritative sweep.
- `zfa tdd verify --branch --base master --no-tasks` → **FAIL (0/3 lib files test-first)**: the auditor pairs each `lib/X.dart` with a path-mirrored `test/durable/store/X_test.dart`, which this repo's layout (`test/unit/store/zfa_index_test.dart`) does not use, and it counts the doc-comment-only edits in `zfa_store_revisions.dart` / `zfa_store_watches.dart` as behaviour commits. The PR body carries the rule's explicit `test-after` waiver: the lib change is a deletion with no new behaviour, and the :208 test was driven red→green against the exact mutant before the line was trusted.

Manual check: before deleting, every reader of `_tupleRevisions` / `_indexRevisions` was enumerated (`watchCandidates` is the only one) and every mutation path's `notify` / batch-commit key stamp was read.

## Deviations from Assessment

- `forget` / `forgetTuple` return `void`. The assessment expected callers to keep using their `String?` answers; after the deletion no caller does, and a `return tuple;` nobody reads is a dead return the gate cannot kill. `record` keeps its return: its one caller already ignored it before this change and it is outside the chore's causal chain.
- `forgetChanges` dropped its `bucket` parameter — the deleted touch was the only thing that used it.
- One doc comment was added in `zfa_store_watches.dart` (`watchCandidates`), which the assessment's path list did not name: the invariant has to be visible on both sides of the seam.
- `pubspec.lock` resolved against pub.dev in its own commit on the maintainer's instruction (public package); it is not part of the chore's causal chain.
- The weights census could not run through `scripts/mutation_gate.sh` on a clean tree: the gate's own startup deletes the tracked `mutation-out/*.xml` before its dirty-tree guard runs, then refuses the tree it dirtied (arrrrny/zuraffa_mutation_gate#52, tracked in arrrrrny/zuraffa_core#430). The census ran through the gate directly with `--allow-dirty --out /var/tmp/zc-census`, and the tracked XMLs were restored afterwards.
- The mutation survey of the changed file was not run locally (host load, above); the assessment named it as the local evidence and CI's gate stands in for it.

## Follow-ups

- Bump `zuraffa_mutation_gate` once arrrrny/zuraffa_mutation_gate#52 ships so the census runs through the adapter again (arrrrny/zuraffa_core#430).
- Decide whether `mutation-out/*.xml` belong in git at all (arrrrny/zuraffa_core#430).
- Tick #413's item 4 and close #420 once the post-merge push run (or this PR's CI gate) reports the slice green.
