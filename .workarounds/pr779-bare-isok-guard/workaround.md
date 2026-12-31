# PR #779 bare isOk guard workaround

## Why

After merging latest master into PR `#779`, the bare `.isOk` audit guard found several standalone result checks that gained more than the dated allowlist counts. The guard is intentionally fail-closed: bare success checks may mask wrong payloads.

Tracking issue: https://github.com/arrrrny/zuraffa_core/issues/823

## What

- Added companion `valueOrNull` or state assertions to standalone `isOk` checks in the affected test files.
- Kept the allowlist unchanged where existing dated counts were not exceeded.
- Did not weaken or skip the audit guard.

## Proper implementation plan

- Replace any bare success-only result assertion with a payload/state assertion in the same test.
- Where a test intentionally allows a pre-existing standalone site, update the dated allowlist only with an exact count and reason.
- Re-run `test/release/bare_isok_guard_test.dart` and the affected scoped suites.

## Exit criteria

- [x] `test/release/bare_isok_guard_test.dart` passes.
- [x] The scoped worker/middleware/facade-edge suites pass.
- [x] Issue #823 is closed with verification evidence.
