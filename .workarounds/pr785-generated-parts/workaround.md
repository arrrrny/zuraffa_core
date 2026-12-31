---
slug: pr785-generated-parts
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

# Workaround: PR #785 Zorphy master-refresh drift

## Why

- **Misfire symptom**: The PR #785 merge commit failed the hosted `generated parts are exactly what zorphy emits` check after master was merged into `feat/issue-648`.
- **Command that failed**: `zorphy build`, followed by `git status --porcelain -- '*.zorphy.dart' '*.g.dart'`.
- **Root cause**: The PR-head merge commit had stale generated output before the PR branch was refreshed onto master. Merely checking the stale PR head hid whether master already contained the corresponding Zorphy correction.
- **Why blocked now**: The branch needed a live `origin/master` merge and a fresh Zorphy build before the PR could be advanced.

## What

- Merge fresh `origin/master` into `feat/issue-648` with a merge commit.
- Run `zorphy build` from the merged branch; the post-merge build produced no modified tracked `*.zorphy.dart` or `*.g.dart` files.
- Do not hand-edit a generated part or weaken the generated-parts gate.
- No inline workaround marker is required because this record covers a merge-refresh generator correction, not a runtime fallback or skipped assertion.

## Upstream / Tracking Issue

- **Issue**: https://github.com/arrrrny/zuraffa_core/issues/828
- **Owner repo**: `arrrrny/zuraffa_core`
- **Release / condition to unblock**: The PR #785 branch must regenerate with Zorphy 3.11.8, pass the scoped boundary tests and generated-parts verification, then merge.

## Proper Implementation Plan

1. Merge fresh `origin/master` into the PR branch and preserve the merge commit.
2. Run `zorphy build` from the merged PR #785 branch tip.
3. Verify `git status --porcelain -- '*.zorphy.dart' '*.g.dart'` is empty after a second build.
4. Re-run `test/release/dependency_boundary_test.dart` and `test/release/dart_io_boundary_test.dart` with `-j 2`.
5. Push the branch and merge PR #785 without waiting for hosted CI.

## Exit Criteria

- [ ] A fresh `zorphy build` produces no additional `*.zorphy.dart` or `*.g.dart` changes.
- [ ] The scoped dependency and `dart:io` boundary tests pass.
- [ ] PR #785 is merged and its merge commit is an ancestor of master.
- [ ] Issue #828 is closed after verification evidence is recorded.
