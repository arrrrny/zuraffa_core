---
slug: pr784-shared-projection
status: active
created: "2026-12-31"
reverted_at: ""
severity: high
owner_repo: arrrrny/zuraffa_core
issue_url: "https://github.com/arrrrny/zuraffa_core/issues/680"
issue_number: 680
files:
  - "lib/src/infrastructure/durable/sqlite_durable_storage/task_records.dart:316"
markers: []
---

# Workaround: PR #784 shared-projection tryAcquire merge drift

## Why

- **Misfire symptom**: Two SQLite `tryAcquire` conformance cases returned `true` after merging master into PR #784.
- **Command that failed**: `dart test test/durable/storage/facade_conformance_test.dart -n 'tryAcquire refuses' -j 1 --chain-stack-traces`
- **Root cause**: The shared-projection/durable-facade merge refreshed the SQLite task-record implementation but dropped two master issue #680 guards: non-due waiting records and stale running candidates against aborting/compensationFailed parks.
- **Why blocked now**: Master and the PR branch used different projection shapes, so the merge must preserve issue #680 semantics inside the regenerated shared-core facade.

## What

- Restored the issue #680 guards in `lib/src/infrastructure/durable/sqlite_durable_storage/task_records.dart:316`:
  - waiting records with a future `nextAttemptAtMillis` refuse acquisition;
  - a running candidate refuses against an existing aborting/compensationFailed park.
- No test assertion or storage behavior was skipped.
- This is a generated-facade merge correction; no temporary runtime bypass or gate weakening was added.

## Upstream / Tracking Issue

- **Issue**: https://github.com/arrrrny/zuraffa_core/issues/680
- **Owner repo**: `arrrrny/zuraffa_core`
- **Release / condition to unblock**: The shared durable projection must preserve the issue #680 guards and pass the storage conformance slice plus mutation/coverage inventories.

## Proper Implementation Plan

1. Restore issue #680 guards in the regenerated SQLite task-record implementation.
2. Re-run the isolated `tryAcquire refuses` conformance tests.
3. Re-run the full durable-storage slice and public/wire/scope inventories.
4. Regenerate mutation weights and coverage exemptions from the merged shared-projection tree.
5. Commit and merge PR #784, preserving the issue #680 behavior.

## Exit Criteria

- [x] Both isolated SQLite `tryAcquire refuses` cases pass.
- [x] The full durable-storage slice passes.
- [x] Mutation scope/weights inventory passes for `durable_shared.dart` and the split facades.
- [x] Public/wire gates pass after shared-core re-anchoring.
- [ ] Full coverage floor, blocked by base-red issue #826 (dart2js web compile); the shared-core exception manifest validates against storage LCOV.
- [x] Issue #680 is closed after storage verification.
