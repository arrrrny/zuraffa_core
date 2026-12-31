---
slug: pr787-master-refresh
status: active
created: "2026-12-31"
reverted_at: ""
severity: high
owner_repo: arrrrny/zuraffa_core
issue_url: "https://github.com/arrrrny/zuraffa_core/issues/828"
issue_number: 828
files:
  - "lib/src/durable/cache/cache_policy.zorphy.dart"
  - "lib/src/durable/idempotency/zfa_idempotency_store.zorphy.dart"
  - "lib/src/durable/observability/zfa_flight_record.zorphy.dart"
  - "lib/src/durable/observability/zfa_incident_bundle.zorphy.dart"
  - "lib/src/durable/sync/zfa_sync_outbox.zorphy.dart"
  - "lib/src/durable/task/zfa_task_checkpoint.zorphy.dart"
  - "lib/src/runtime/annotation/zfa_route.zorphy.dart"
  - "lib/src/runtime/failure/app_failure.zorphy.dart"
  - "lib/src/runtime/route/zfa_route_state.zorphy.dart"
  - "lib/src/runtime/service/telemetry_record.zorphy.dart"
  - "lib/src/runtime/spec/zfa_layer_spec.zorphy.dart"
markers: []
---

# Workaround: PR #787 Zorphy master-refresh drift

## Why

- **Misfire symptom**: PR #787 (`feat/issue-654`) failed the hosted `generated parts are exactly what zorphy emits` check.
- **Command that failed**: `zorphy build`, followed by `git status --porcelain -- '*.zorphy.dart' '*.g.dart'`.
- **Root cause**: The PR-head merge commit was stale relative to the live Zorphy 3.11.8 output; CI found exactly 11 modified committed generated parts. This is another recurrence of the shared stacked-PR master-refresh drift tracked by issue #828.
- **Why blocked now**: The PR branch must merge the live master tip and prove Zorphy output stability before it can be advanced and merged.

## What

- Merge fresh `origin/master` into `feat/issue-654` with a merge commit.
- Run `zorphy build` and verify whether the merge refresh leaves any tracked `*.zorphy.dart` or `*.g.dart` changes.
- Re-run `test/durable/sync/zfa_sync_worker_test.dart` and the generated-parts check.
- Do not hand-edit a generated part or weaken the generated-parts gate.
- No inline workaround marker is required because this record covers generator regeneration for a merge refresh, not a runtime fallback or skipped assertion.

## Upstream / Tracking Issue

- **Issue**: https://github.com/arrrrny/zuraffa_core/issues/828
- **Owner repo**: `arrrrny/zuraffa_core`
- **Release / condition to unblock**: PR #787 must merge the live master tip, run Zorphy stably, pass the sync-worker suite, and merge.

## Proper Implementation Plan

1. Merge fresh `origin/master` into `feat/issue-654` and preserve the merge commit.
2. Run `zorphy build` from the merged branch tip.
3. Commit only genuine generator-produced diffs, if any; otherwise keep the generated tree unchanged.
4. Verify `git status --porcelain -- '*.zorphy.dart' '*.g.dart'` is empty after a stability build.
5. Run `dart test test/durable/sync/zfa_sync_worker_test.dart -j 2`.
6. Push the branch and merge PR #787 without waiting for hosted CI.

## Exit Criteria

- [ ] Fresh `zorphy build` produces no additional `*.zorphy.dart` or `*.g.dart` changes.
- [ ] `test/durable/sync/zfa_sync_worker_test.dart` passes on the merged branch.
- [ ] PR #787 is merged and its merge commit is an ancestor of master.
- [ ] Issue #828 remains resolved after the recurrence is verified.
