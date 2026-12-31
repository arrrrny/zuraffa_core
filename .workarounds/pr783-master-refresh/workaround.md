---
slug: pr783-master-refresh
status: active
created: "2026-12-31"
reverted_at: ""
severity: high
owner_repo: arrrrny/zuraffa_core
issue_url: "https://github.com/arrrrny/zuraffa_core/issues/575"
issue_number: 575
files:
  - "test/di/di_bootstrap_coverage_deep_test.dart:533"
markers: []
---

# Workaround: PR #783 master-refresh DI recovery fixture

## Why

- **Misfire symptom**: Two DI startup-recovery assertions reported `recoveredTasks` 0 after merging fresh master and merging the bootstrap facade split.
- **Command that failed**: `dart test test/di test/release/mutation_weights_inventory_test.dart test/release/mutation_scope_inventory_test.dart -j 2`
- **Root cause**: `_seedTask` persisted `$name@v1#${wire['id']}` (`duesucc@v1#i`) while `ZfaTask.taskId` rebuilds the root from `zfaCanonicalJson(extractIdentity(input))`, producing `duesucc@v1#{"id":"i"}`. The registry correctly rejected the mismatched identity.
- **Why blocked now**: The bootstrap split must remain byte-identical while the master-refresh fixture and canonical task identity are verified together.

## What

- `test/di/di_bootstrap_coverage_deep_test.dart:533` now seeds the canonical identity with `zfaCanonicalJson(<String, Object?>{'id': wire['id']})`.
- No production bootstrap, task runner, or recovery behavior is suppressed or weakened.
- Temporary diagnostics printed in the two failing tests were removed.

## Upstream / Tracking Issue

- **Issue**: https://github.com/arrrrny/zuraffa_core/issues/575
- **Owner repo**: `arrrrny/zuraffa_core`
- **Release / condition to unblock**: The PR #783 branch must pass the isolated recovery tests, the DI suite, and the mutation-weight/scope inventories before merge.

## Proper Implementation Plan

1. Seed task records with the same canonical identity encoding used by `ZfaTask.taskId`.
2. Re-run both failing recovery tests on the merged branch.
3. Re-run the complete `test/di` suite and weight/scope inventories.
4. Regenerate and commit mutation weights if the census changed.
5. Push and merge PR #783.

## Exit Criteria

- [x] Both isolated startup-recovery tests pass.
- [x] `test/di test/release/mutation_weights_inventory_test.dart test/release/mutation_scope_inventory_test.dart -j 2` passes.
- [x] The mutation-weight table contains the `zuraffa_bootstrap/facade.dart` row and no stale split rows.
- [x] No temporary diagnostic prints remain.
- [ ] Issue #575 is closed after verification.
