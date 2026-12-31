# PR #773 public-surface golden workaround

## Why

The public-surface exact-set assertion in `test/release/public_surface_test.dart` failed after refreshing PR `#773` onto `master`. The current umbrella barrel exports `tryCompareAppVersions`, while the pinned exact allowlist omitted it. The proof suite itself was green; only the exact umbrella export golden was stale.

Tracking issue: https://github.com/arrrrny/zuraffa_core/issues/815

## What

- Updated `test/release/public_surface_test.dart:1706` to include `r'tryCompareAppVersions'` in the umbrella exact public-symbol set.
- Preserved the exact-set assertion; no public API test or export check was weakened.
- No runtime source workaround site was introduced, so no `WORKAROUND(...)` inline marker is required.

## Proper implementation plan

- Every public export change updates the umbrella exact-set allowlist in the same PR.
- Re-run the focused public-surface test and the runnable example before merge.
- Close issue #815 after the focused verification passes.

## Exit criteria

- [x] `dart test test/release/public_surface_test.dart --plain-name 'lib/zuraffa_core.dart umbrella barrel exports runtime, durable, link, and store surfaces cleanly'` passes.
- [x] `dart run example/bin/zuraffa_core_example.dart` passes with `ALL CHECKS PASSED`.
- [x] The proof/public-surface suite passed 104 tests.
- [x] Issue #815 is closed with the verification evidence.
