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

# Workaround: base branch recovery/JS-compile repair (#826)

## Why

- **Misfire symptom**: the documented `dart test -j 2` suite is red on `origin/master` (`2c9eada`) with three failing tests:
  - `test/di/di_bootstrap_coverage_deep_test.dart` — `ZuraffaBootstrap.run input seams a succeeding due task is counted recovered by the due sweep`: `Expected: <1> Actual: <0>`.
  - `test/di/di_bootstrap_coverage_deep_test.dart` — `ZuraffaBootstrap resume of seeded incomplete tasks resumes a seeded running task and reports it recovered`: `Expected: <1> Actual: <0>`.
  - `test/durable/canonical/canonical_json_web_test.dart` — `the canonical digest compiles for the web target`: dart2js rejects `9223372036854775807` at `lib/src/runtime/service/zfa_services.dart:275`.
- **Command that failed**: `dart test -j 2` (and the three targeted `--plain-name` reruns).
- **Root cause**: the bootstrap recovery fixture in `_seedTask` seeded a non-canonical task id (`name@v1#i`) while the registered task builder derives the canonical identity id (`name@v1#{"id":"i"}`); the new root identity invariant in #679 now rejects the rebuilt task, so recovery reports it in `failedRecoveries` instead of `recoveredTasks`. The web compile failure is an int64 integer literal used in `_PluralOperands.of` that dart2js cannot represent exactly in JavaScript.
- **Why blocked now**: no upstream blocker remains; both root causes are repaired directly in this base-repair change.

## What

- `test/di/di_bootstrap_coverage_deep_test.dart`: `_seedTask` now builds the task id with `zfaCanonicalJson(<String, Object?>{'id': wire['id']})`, matching the registered task builder's canonical identity.
- `lib/src/runtime/service/zfa_services.dart:275`: replaced the JavaScript-unsafe `BigInt.from(9223372036854775807)` literal with `BigInt.parse('9223372036854775807')`, preserving the exact int64 boundary while compiling for web.
- `lib/src/runtime/pipeline/zfa_middlewares.dart`: removed the pre-existing unnecessary `package:meta/meta.dart` import flagged by the repository's `dart analyze --fatal-infos` CI gate.
- `mutation-weights.txt`: regenerated with `scripts/mutation_gate.sh --measure-weights` — `zfa_services.dart` mass 370→369 and per-line/span rows realigned for the edited files and the DI files already shifted by #620.
- No temporary shim, skipped test, or allowlist weakening is needed; these are proper root-cause repairs.

## Upstream / Tracking Issue

- **Issue**: https://github.com/arrrrny/zuraffa_core/issues/826
- **Owner repo**: `arrrrny/zuraffa_core`
- **Release / condition to unblock**: close after the base-repair PR merges and the full suite is green on `master`.

## Proper Implementation Plan

1. Keep `_seedTask` aligned with `ZfaTask.taskId`'s canonical identity encoding.
2. Keep web-target compile safety for int64 boundary checks by avoiding unportable integer literals.
3. Re-run the three targeted tests, the full suite, and the analyzer gate.

## Exit Criteria

- [ ] `test/di/di_bootstrap_coverage_deep_test.dart` and `test/durable/canonical/canonical_json_web_test.dart` pass.
- [ ] The full documented suite (`dart test -j 2`) is green on the base-repair branch.
- [ ] `dart analyze --fatal-infos` and `dart format --set-exit-if-changed` are clean on touched files.
- [ ] Issue #826 is closed after the base-repair PR merges.
- [x] Zero `WORKAROUND(base-green-826)` markers remain; no runtime workaround marker is required.
