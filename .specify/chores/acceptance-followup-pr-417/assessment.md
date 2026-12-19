# Chore Assessment: Acceptance follow-up for PR #417

- **Slug**: acceptance-followup-pr-417
- **Created**: 2026-12-19
- **Source**: https://github.com/arrrrny/zuraffa_core/issues/420#issuecomment-7869580360
- **Verdict**: in scope
- **Size**: small

## Report (verbatim or summarized)

Issue #420 tracks the one acceptance item of #413 that PR #417 left open: the
100% mutation gate over the store slice. The trigger comment records a local
sweep of the merged code (master 1d52278c, byte-identical to PR #417's head
0a2ea7da under `lib/src/durable/store/`): 6 files, 199 mutants, 195 killed,
**4 survivors** under the gate's own command `dart test -j 2 test` (baseline
3488 tests green). All four are `removeVoidCall1` mutants of
`_revisions.queueIndexTouch(...)` in `lib/src/durable/store/zfa_store_indexes.dart`:

| Line | Method | Tuple | Issue's reading |
|------|--------|-------|-----------------|
| 173 | `recordChanges` | removed | masked by the key stamp |
| 200 | `recordPatched` | removed | masked by the key stamp |
| 208 | `recordPatched` | added | plain test gap |
| 223 | `forgetChanges` | removed | masked by the key stamp |

The comment's stated remaining work: "add that watcher test, reshape or dedupe
the masked removal touches, and re-run `scripts/mutation_gate.sh` to a green
verdict."

URL trust: `github.com` is allowlisted; the issue was read through the
authenticated `gh` CLI (`gh issue view 420 --repo arrrrny/zuraffa_core`).

## Summary

`_revisions.queueIndexTouch(...)` queues a per-tuple and per-index revision
stamp for the mutation's signal batch. On the three *removal* paths the stamp is
unobservable — every watcher of that tuple is already subscribed to the leaving
key's revision, which the mutation always stamps — and on the one *added-tuple*
patch path it is observable but no test watches a tuple that a patched key
enters. This is a chore: nothing in the public surface changes and no user
sees different behavior; the deliverable is an honest 100% mutation verdict
for code that already merged.

## Constitution Check

`.specify/memory/constitution.md` is the unmodified template (placeholder
principles), so it adds no constraints. The repository rules in `AGENTS.md`
apply and bound the work:

- **Mutants — "an unkillable mutant is a source-shape finding, not an
  exclusion … fix the test or reshape the source, never narrow the scope."**
  The rule's own precedent is "a redundant `b.directives.add(...)` that
  `emit()` already produces is deleted, because a call whose removal changes
  nothing cannot be killed." The three removal-path touches are exactly that
  shape (the key stamp already produces the notification), so they are deleted;
  the added-tuple survivor is a missing assertion, so it gets a test. The
  mutation scope is not narrowed and no exemption list appears.
- **Weight table** — "Regenerate it with the PR that changes a source's mutant
  count." Deleting three calls changes `zfa_store_indexes.dart`'s count (85 in
  `mutation-weights.txt`), so the row is re-measured in this PR.
- **TDD gate** — the new watcher test is written first and proven red against
  the exact mutant before it is trusted; the deletions carry no new behavior,
  and the proof that the calls were dead is the existing suite staying green
  plus two new tests that pin the enter (tuple touch) and leave (key stamp)
  paths.
- **Analyze / format / test clean on every commit.**
- Dependency floor, public-surface allowlist, sealed-by-default, typed
  failures and the `StringBuffer` ban are untouched: the change removes three
  statements and edits doc comments and one test file.

No principle is violated by the proposed approach.

## Affected Paths

- `lib/src/durable/store/zfa_store_indexes.dart:172-175` — `recordChanges`:
  the removed-tuple `queueIndexTouch` to delete.
- `lib/src/durable/store/zfa_store_indexes.dart:196-202` — `recordPatched`:
  the removed-tuple `queueIndexTouch` to delete; the added-tuple touch at
  :208-210 stays and becomes the one the new test pins.
- `lib/src/durable/store/zfa_store_indexes.dart:221-226` — `forgetChanges`:
  the delete-path `queueIndexTouch` to delete.
- `lib/src/durable/store/zfa_store_revisions.dart:141-161` — the doc comments
  on `_tupleRevisions` and `queueIndexTouch` say "a key entering or leaving
  THAT tuple notifies them"; they must state the invariant that makes the
  removal touches unnecessary (a leaving key is observed through its own key
  revision).
- `test/unit/store/zfa_index_test.dart` (`narrowed watchQuery` group, lines
  915-1082) — the new watcher tests. The existing "re-evaluates when a key
  enters or leaves the candidate set" already covers upsert-into (:183) and
  the masked leave; nothing covers a patch *into* a tuple the watcher is not
  subscribed to.
- `mutation-weights.txt` — the `zfa_store_indexes.dart` row.

Why the removal touches are unobservable (the invariant the deletions rely on):

- `watchCandidates` (`zfa_store_watches.dart:164-185`) is the only reader of
  `_tupleRevisions` and `_indexRevisions`. For an equality plan it subscribes
  the node to `tupleRevisionFor(T)` **and** to `keyRevisionFor(k)` for every
  candidate key `k` currently in T; for a prefix/range plan it subscribes to
  `indexRevisionFor(I)` and the same candidate keys.
- `notify` (`zfa_store_revisions.dart:233-244`) stamps `touchKey` for the
  mutated key on every facade mutation, and the batch commit
  (`zfa_store_batch.dart:200-209`) stamps `touchKey` for every staged key
  before `flushIndexTouches`. All stamps ride one `zfaBatch`, so no subscriber
  runs between them.
- A key leaving T is, by construction, in every T-watcher's subscribed key set,
  so the key stamp already re-runs it; the tuple stamp adds nothing. A key
  entering T is in no T-watcher's key set, so only the tuple stamp re-runs it —
  which is why :182 (upsert-into) is killed and :208 (patch-into) is observable.

## Proposed Approach

**Preferred**:

1. Add to the `narrowed watchQuery` group a test that watches tuple `B` while
   only `A` is populated, patches `p1` from `A` to `B`, and asserts the watch
   re-evaluates once and now carries `p1`. Run it once with the exact :208
   mutant applied (the `queueIndexTouch` under `recordPatched`'s added-tuple
   branch commented out) to record the red, then restore the line and record
   the green. Add a sibling test that deletes a candidate and asserts the watch
   re-evaluates and empties — the pin that the key stamp alone carries the
   leave notification.
2. Delete the three removal-path `queueIndexTouch` calls (`forgetTuple` /
   `forget` keep their return values for the callers that need them; the
   maintenance still mutates the index maps). Rewrite the doc comments on
   `recordChanges`, `recordPatched`, `forgetChanges`, `_tupleRevisions` and
   `queueIndexTouch` to state the invariant above, so a later change to
   `watchCandidates` that stops subscribing candidate keys knows it must
   restore the removal touches.
3. Re-measure `mutation-weights.txt` so the `zfa_store_indexes.dart` row
   matches the new mutant count.

**Alternatives**:

- Reshape each update into one `queueIndexTouch` over both tuples, so a single
  `removeVoidCall1` also removes the live added-tuple touch and is killed by
  the enter test. Trade-off: it keeps the dead removal touch in the tree by
  hiding it behind a live call; AGENTS.md's precedent is to delete a call whose
  removal changes nothing.
- Keep the touches and add a test that counts a prefix/range watcher's
  re-evaluation when an entity moves between two tuples outside its candidate
  set (the one corner where the index stamp is observable). Trade-off: it pins
  a spurious recompute as a feature, which is the opposite of what the scoped
  revisions exist to prevent.

**Paths likely to change**:

- `lib/src/durable/store/zfa_store_indexes.dart`
- `lib/src/durable/store/zfa_store_revisions.dart` (doc comments only)
- `test/unit/store/zfa_index_test.dart`
- `mutation-weights.txt`
- `.specify/chores/acceptance-followup-pr-417/` (this record, the issue
  record and the implementation report)

**Verification to run**:

- `dart test -j 2 test/unit/store/zfa_index_test.dart` — red with the :208
  mutant applied, green with it restored.
- `dart analyze --fatal-infos`, `dart format --output=none --set-exit-if-changed lib test`.
- `dart test -j 2 test` — the full suite, the gate's own command.
- `dart run tool/check_invariants.dart`.
- Mutation survey of the changed source with the store suite as the command
  (`dart run zuraffa_mutation_gate:zmutation_gate --file lib/src/durable/store/zfa_store_indexes.dart --command 'dart test -j 2 test/unit/store' --survey`); any survivor re-checked under `dart test -j 2 test`. The host was at load 307 on 16 cores when this was assessed, so the 199-mutant × full-suite sweep (~4.7 CPU-hours measured by the issue) is not run locally; CI's diff-scoped gate is the authoritative verdict and the PR body says so.
- `scripts/mutation_gate.sh --measure-weights mutation-weights.txt --out <dir>` → copy the re-measured `zfa_store_indexes.dart` row into `mutation-weights.txt`.

## Risks & Considerations

- **Deleting notification code in a reactive store.** Mitigated by the proof
  above, by the two new tests that pin the enter and leave paths, and by the
  full suite staying green. The doc comments carry the invariant so the coupling
  to `watchCandidates` is explicit.
- **Host capacity.** A load average of 307 on 16 cores makes a full sweep here
  both slow and unfair to the other agents on the machine. The local evidence
  is the changed file's survey; the PR states exactly which sweep ran.
- **Weight drift.** The row is regenerated in the same PR; the shard plan
  otherwise budgets the file's old mass.

## Open Questions

None.
