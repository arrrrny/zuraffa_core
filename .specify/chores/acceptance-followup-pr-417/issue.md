# GitHub issue

- **Number**: 420
- **URL**: https://github.com/arrrrny/zuraffa_core/issues/420
- **Repo**: arrrrny/zuraffa_core
- **Title**: Acceptance follow-up for PR #417
- **State**: open
- **Author**: arrrrny
- **Labels**: spec
- **Created**: 2026-12-19
- **Fetched**: 2026-12-19
- **Trigger comment**: https://github.com/arrrrny/zuraffa_core/issues/420#issuecomment-7869580360

## Body

Follow-up from https://github.com/arrrrny/zuraffa_core/pull/417 (merge task 3c558fa6-f97d-4df4-b0a9-42fb02787e39).

This PR does not cover these acceptance items from https://github.com/arrrrny/zuraffa_core/issues/413:
- [ ] Full `dart test -j 2` store & index suites pass with zero regressions and `zuraffa_mutation_gate` stays green. -- the suites pass on the PR head (review: full suite +3452; merge task: store slice +356, `dart analyze --fatal-infos` clean), but the 100% mutation sweep was explicitly deferred to the merge gate and has NOT run for PR #417's head 0a2ea7daaad7de88d1d5fd9577a203142036dced: no mutation-gate evidence exists for it.

The mutation gate runs on the push-to-master workflow after the merge; once it is green on master, tick #413's item 4 and close this issue.

## Comments

**arrrrny** (2026-12-19T12:00:38Z):

⚠️ **Forklift: task `ae11a2ba-d385-40e7-8911-6d6a9454dff7` did not ship** — Blocked on the post-merge mutation verdict for arrrrny/zuraffa_core#420. The CI Gate push run for the #417 merge commit 50c488e (run 50483472306) was CANCELLED by concurrency at 2026-12-19T12:03:52Z when #415 merged; it produced no mutation verdict. Its successor run 50485038664 (master head 1d52278c) sweeps only the 50c488e..1d52278c range (#415), so the #413 store slice has no queued run at all. The org-wide Actions backlog has had zuraffa_core CI Gate runs queued 18h+ (oldest queued 2026-12-18T18:16:50Z; nothing in the repo executed since 2026-12-18T06:37), so no workflow verdict is obtainable now. Local evidence gathered on the exact merged head in a /var/tmp clone: `dart test -j 2 test` -> 3480 tests passed in 86s; `dart test -j 2 test/unit/store` -> 356 tests passed in 31s. The exact mutation gate runs the full suite per mutant over the 199 mutants of the 6 changed store files (~4.7 CPU-hours measured from 86s/mutant), and this shared 4-core host was at load 11 with three other pool agents, so the host-safety rules forbid running it. No honest mutation evidence exists, so #413 item 4 was NOT ticked and #420 was left open.

**arrrrny** (2026-12-19T12:55:25Z):

⚠️ **Forklift: task `ae11a2ba-d385-40e7-8911-6d6a9454dff7` did not ship** — mutation gate RED for PR #417's slice (199 mutants) at master 1d52278c: 4 survive the gate command `dart test -j 2 test` (baseline green, 3488 tests) — zfa_store_indexes.dart:173, :200, :208, :223, all `_revisions.queueIndexTouch(...)` removals. CI has no verdict: run 50483472306 (push master 50c488e) was CANCELLED by concurrency and successor 50485038664 sweeps only #415; Actions backlog queued 18h+. Store & index suites pass (356 tests). #413 item 4 NOT ticked; #420 left open with the evidence comment.

**arrrrny** (2026-12-19T13:48:57Z):

## Implement task ae11a2ba-d385-40e7-8911-6d6a9454dff7 — mutation verdict for #417's slice: RED (4 survivors)

### Why there is no workflow verdict
The post-merge CI Gate run for #417's merge commit 50c488e (run 50483472306) was **CANCELLED by concurrency** at 2026-12-19T12:03:52Z when #415 merged. Its successor 50485038664 (master 1d52278c) sweeps only `50c488e..1d52278c` (#415), so the #413 store slice has no queued run at all. The org Actions backlog has zuraffa_core runs queued 18h+ (nothing in the repo executed since 2026-12-18T06:37), so no CI verdict is obtainable now.

### Local reproduction on master 1d52278c
The store sources are byte-identical to PR #417's head 0a2ea7da (`git diff 0a2ea7da 1d52278c -- lib/src/durable/store/` is empty), so a sweep on master judges exactly the merged code.

- Slice: `scripts/mutation_gate.sh --emit-changed-config --base 50c488e^1 --head 50c488e` → 6 files, **199 mutants** (matches `mutation-weights.txt`: zfa_store 20, batch 48, indexes 85, lifecycle 6, revisions 25, watches 15).
- `dart test -j 2 test/unit/store` → **356 tests passed** (store & index suites), 12 s.
- Sweep of all 199 mutants with that suite as the test command (mutation_test 1.8.1, 2 shards): **193 killed, 6 survivors**.
- Every survivor re-run under the gate's exact command `dart test -j 2 test` (baseline green, 3488 tests):
  - `zfa_store_lifecycle.dart:18` → **killed**
  - `zfa_store_lifecycle.dart:37` → **killed**
  - `zfa_store_indexes.dart:173` → **SURVIVED**
  - `zfa_store_indexes.dart:200` → **SURVIVED**
  - `zfa_store_indexes.dart:208` → **SURVIVED**
  - `zfa_store_indexes.dart:223` → **SURVIVED**

Final: **195/199 killed (98.0%), 4 undetected**. All four are `removeVoidCall1` on `_revisions.queueIndexTouch(...)`:
- :173 `recordChanges` removed-tuple, :200 `recordPatched` removed-tuple,
- :208 `recordPatched` added-tuple, :223 `forgetChanges` tuple.

The `recordChanges` added-tuple sibling (:182) IS killed, so the gap is specifically the patch/delete and removed-tuple index-touch paths.

### Consequence
`zuraffa_mutation_gate` would **not** be green for this slice, so #413's item 4 was **not ticked** and this issue stays open as the tracker for the missing index-plan watch coverage.

No PR was opened: there is nothing to ship that closes this issue honestly.

<!-- zuraffa-issue-impl: pool task ae11a2ba-d385-40e7-8911-6d6a9454dff7 -->

**arrrrny** (2026-12-19T13:59:40Z):

⚠️ **Forklift: task `ae11a2ba-d385-40e7-8911-6d6a9454dff7` did not ship** — mutation gate RED for PR #417's slice (199 mutants) at master 1d52278c: 4 survive the gate command `dart test -j 2 test` (baseline green, 3488 tests) — zfa_store_indexes.dart:173, :200, :208, :223, all `_revisions.queueIndexTouch(...)` removals. CI has no verdict: run 50483472306 (push master 50c488e) was CANCELLED by concurrency and successor 50485038664 sweeps only #415; Actions backlog queued 18h+. Store & index suites pass (356 tests). #413 item 4 NOT ticked; #420 left open with the evidence comment.

**arrrrny** (2026-12-19T14:40:51Z):

⚠️ **Forklift: task `ae11a2ba-d385-40e7-8911-6d6a9454dff7` did not ship** — deleted

**arrrrny** (2026-12-19T15:22:27Z) — **the trigger comment**:

## Implement task 5b87de5a-e868-43f9-98d9-0778e8715a3d — the mutation gate is RED for PR #417's scope; item 4 stays unticked

The post-merge verdict this issue waits on does not exist, and the queued run cannot produce it:

- Push-to-master runs are **diff-scoped** (`--emit-changed-config`). The newest master run, `50485038664` (#415's merge, queued since 12:03Z), touches no `lib/src/durable/store/**` file, so its mutation jobs can never judge #417's store split.
- The run that would have swept #417, `50483472306`, was **cancelled** by the next push (concurrency `cancel-in-progress`) after 17m.
- The #417 PR run `50482204750` has been queued for hours; runners are starved fleet-wide (arrrrny/zuraffa's master run has been pending 9h+).

I ran the sweep that the cancelled run would have run, over the same pushed scope: `scripts/mutation_gate.sh --emit-changed-config` for `024238a..50c488e` gives the same 6 store files and **199 mutants**, swept with the manifest's real command `dart test -j 2 test`:

- **195/199 mutants are killed.** A sliced sweep over the same scope with a narrowed command killed them; the full command runs a superset of those tests, so they stay killed.
- **4 mutants survive under the full command**, each re-checked individually with the exact text replacement applied and the full suite run (`dart test -j 2 test` exits 0 for all four). All four are `removeVoidCall1` mutants of a `_revisions.queueIndexTouch(...)` call in `lib/src/durable/store/zfa_store_indexes.dart`:
  - `Line173_builtin.function.removeVoidCall1_0` (`recordIndexed`, removed tuple)
  - `Line200_builtin.function.removeVoidCall1_0` (`recordPatched`, removed tuple)
  - `Line208_builtin.function.removeVoidCall1_0` (`recordPatched`, added tuple)
  - `Line223_builtin.function.removeVoidCall1_0` (`forgetChanges`, removed tuple)

The suites half of item 4 passes (full `dart test -j 2` locally: 3488 tests, exit 0); the `zuraffa_mutation_gate` half does not. #413's item 4 is not ticked.

Why they survive (analysis, not a fix): equality-plan watchers subscribe to the tuple revision, the index revision and every candidate key revision (`zfa_store_watches.dart:174-182`), while `notify()` always stamps the mutated key (`zfa_store_revisions.dart:240`). On a tuple *removal* the watched key is by construction a candidate, so the key stamp masks the tuple touch (lines 173/200/223) — per AGENTS.md that is a source-shape finding, not an exclusion. Line 208 (added tuple) is a plain test gap: a watcher on an empty tuple that an entity patches into is only notified by the tuple touch.

The remaining work is a dedicated zuraffa_core change: add that watcher test, reshape or dedupe the masked removal touches, and re-run `scripts/mutation_gate.sh` to a green verdict. I did not make it here because this issue is acceptance bookkeeping and this task's brief scopes the work to it.
