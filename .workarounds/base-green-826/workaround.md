---
slug: base-green-826
status: active
created: "2026-12-31"
reverted_at: ""
severity: medium
owner_repo: arrrrny/zuraffa_core
issue_url: "https://github.com/arrrrny/zuraffa_core/issues/826"
issue_number: 826
files: []
markers: []
---

# Workaround: base branch web-compile and analyzer repair (#826)

## Why

- **Misfire symptom**: on `origin/master` (`6a119c9`, after PR #783 landed the bootstrap fixture fix), the documented `dart test -j 2` suite is red with:
  - `test/durable/canonical/canonical_json_web_test.dart` — `the canonical digest compiles for the web target`: dart2js rejects `9223372036854775807` at `lib/src/runtime/service/zfa_services.dart:275`.
  - `dart analyze --fatal-infos` fails on the pre-existing unnecessary `package:meta/meta.dart` import at `lib/src/runtime/pipeline/zfa_middlewares.dart:5`.
- **Command that failed**: `dart test -j 2 test/di/di_bootstrap_coverage_deep_test.dart test/durable/canonical/canonical_json_web_test.dart` (1 failure) and `dart analyze --fatal-infos` (1 info).
- **Root cause**: the int64 integer literal `9223372036854775807` in `_PluralOperands.of` cannot be represented exactly by dart2js; `package:meta` is redundant because `zorphy_annotation` re-exports the used annotations.
- **Why blocked now**: no upstream blocker; both are repaired directly in this base-repair change. The two bootstrap recovery failures originally observed at `2c9eada` were fixed concurrently by PR #783 (`1187a11`).

## What

- `lib/src/runtime/service/zfa_services.dart:275`: replaced the JavaScript-unsafe `BigInt.from(9223372036854775807)` literal with `BigInt.parse('9223372036854775807')`, preserving the exact int64 boundary while compiling for web.
- `lib/src/runtime/pipeline/zfa_middlewares.dart`: removed the unnecessary `package:meta/meta.dart` import (annotations come from `zorphy_annotation`).
- `mutation-weights.txt`: regenerated with `scripts/mutation_gate.sh --measure-weights` so the census matches the current source lines and the `zfa_services.dart` mass change.
- No temporary shim, skipped test, or allowlist weakening is needed; these are proper root-cause repairs.

## Upstream / Tracking Issue

- **Issue**: https://github.com/arrrrny/zuraffa_core/issues/826
- **Owner repo**: `arrrrny/zuraffa_core`
- **Release / condition to unblock**: close after the base-repair PR merges and the full suite + analyzer are green on `master`.

## Proper Implementation Plan

1. Keep web-target compile safety for int64 boundary checks by avoiding unportable integer literals.
2. Keep `zfa_middlewares.dart` imports minimal so `dart analyze --fatal-infos` stays clean.
3. Re-run the targeted web test, the full suite, and the analyzer gate.

## Exit Criteria

- [ ] `test/durable/canonical/canonical_json_web_test.dart` passes.
- [ ] The full documented suite (`dart test -j 2`) is green on the base-repair branch.
- [ ] `dart analyze --fatal-infos` and `dart format --set-exit-if-changed` are clean on touched files.
- [ ] Issue #826 is closed after the base-repair PR merges.
- [x] Zero `WORKAROUND(base-green-826)` markers remain; no runtime workaround marker is required.
