---
slug: pr779-bare-isok-guard
status: active
created: "2026-12-31"
reverted_at: ""
severity: high
owner_repo: arrrrny/zuraffa_core
issue_url: "https://github.com/arrrrny/zuraffa_core/issues/823"
issue_number: 823
files: []
markers: []
---

# Workaround: PR #779 bare isOk guard drift

## Why

- **Misfire symptom**: The follow-up companion patch failed to compile in `test/unit/config/feature_flag_service_test.dart` and `test/unit/config/app_version_gate_service_test.dart`.
- **Command that failed**: `dart test test/unit/cost_ledger_test.dart test/unit/config/feature_flag_service_test.dart test/unit/config/app_version_gate_service_test.dart test/release/bare_isok_guard_test.dart -j 2`
- **Root cause**: `refresh()` returns `Future<Result<void, AppFailure>>`; `valueOrNull` is typed `void` and cannot be passed to `expect`.
- **Why blocked now**: The proper companion for successful void-payload results is an `errorOrNull isNull` assertion plus existing service-state assertions; it cannot be a `valueOrNull isNotNull` assertion.

## What

- Removed the invalid `valueOrNull isNotNull` assertions from successful `Result<void, AppFailure>` refresh checks.
- Added `errorOrNull isNull` companions at the same bare-`isOk` sites in `test/unit/config/feature_flag_service_test.dart` and `test/unit/config/app_version_gate_service_test.dart`.
- Retained valid payload assertions in `test/durable/task/zfa_durable_task_test.dart`, `test/unit/proof/zfa_deep_equals_test.dart`, `test/unit/store/zfa_store_indexes_widened_test.dart`, `test/unit/store/zfa_store_batch_test.dart`, and `test/unit/cost_ledger_test.dart`.
- No runtime workaround remains: this is a test-compilation correction, with no temporary production shim or allowlist weakening.

## Upstream / Tracking Issue

- **Issue**: https://github.com/arrrrny/zuraffa_core/issues/823
- **Owner repo**: `arrrrny/zuraffa_core`
- **Release / condition to unblock**: The issue remains open until the corrected scoped suites pass and the follow-up PR is merged.

## Proper Implementation Plan

1. Replace each invalid void-payload companion with `errorOrNull isNull`.
2. Keep payload assertions for `Result<T, AppFailure>` values where `T` is not `void`.
3. Re-run the guard and both scoped test slices.
4. Keep the guard allowlist unchanged; do not add these tests to an exception list.

## Exit Criteria

- [ ] Upstream/tracking issue is closed after verification.
- [x] Zero `WORKAROUND(pr779-bare-isok-guard)` markers remain; no test workaround marker is required.
- [x] The invalid `valueOrNull` assertions are absent from the two void-result test files.
- [x] The corrected scoped suites pass.
- [ ] TDD verification passes for the follow-up PR.
