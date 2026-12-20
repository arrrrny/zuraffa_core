# TDD cycle log

Baseline before implementation:

- `dart pub get` — passed.
- `dart analyze --fatal-infos` — no issues.
- `dart format --output=none --set-exit-if-changed .` — 363 files, 0 changed.
- `dart test -j 2` — 3,545 tests passed; log `/tmp/core-469-baseline-tests.log`.

## RED 1 — parity contracts (2026-12-20)

- Command: `dart test -j 2 test/release/fast_pr_ci_test.dart`
- Log: `/tmp/core-469-fast-pr-ci-red-2.log`
- Result: 6 failed, 0 passed. The local adapter did not exec through the shared guard; coverage omitted tag/batch/head evidence; the proof-chain job and event-based PR scope were absent; scheduled/full certification triggers were absent; pubspec still used `mutation_test` and gate 0.12.2.
- An earlier load failure in `/tmp/core-469-fast-pr-ci-red-1.log` was a test-harness string-escaping error. It was corrected before this behavioral RED run; `dart analyze --fatal-infos test/release/fast_pr_ci_test.dart test/release/mutation_gate_test.dart` then reported no issues.

## RED 2 — mutation sweep adapter (2026-12-20)

- Command: `dart test -j 2 test/release/mutation_gate_test.dart`
- Log: `/tmp/core-469-mutation-gate-red-1.log`
- Result: 20 existing tests passed; all 5 new changed-only tests failed with `mutation_gate: unknown argument: --changed-only` (or the expected stale-evidence message was absent for the same reason).
- This establishes the existing report/shard baseline and the missing sweep-mode behavior independently.

Implementation began after both RED records above.

## GREEN 1 — coverage adapter (CI-002)

- Implementation: `scripts/check_coverage.sh` now uses the shared engine guard, defaults to `--exclude-tags proof-chain --batch-size 16`, preserves caller overrides, writes the selected lcov, and records its HEAD marker only after a successful engine run.
- Command: `dart test -j 2 test/release/fast_pr_ci_test.dart --plain-name 'coverage adapter produces one filtered suite and reuses its lcov'`
- Result: 1 passed.
- `bash -n scripts/local_ci.sh scripts/check_coverage.sh scripts/zci_engine.sh` and `git diff --check` passed.

## GREEN 2 — local CI adapter (CI-001)

- Implementation: `scripts/local_ci.sh` is a thin shared-guard adapter pinned to `^1.5.1`, preserves `ZURAFFA_CI_PACKAGE`, and consistently execs `dart pub global run zuraffa_ci:local_ci` with the repository and caller arguments.
- Command: `dart test -j 2 test/release/fast_pr_ci_test.dart --plain-name 'local adapter uses the shared engine guard and forwards arguments'`
- Result: 1 passed after canonicalizing the fixture's macOS temp path.

## GREEN 3 — mutation sweep adapter and dependency migration (CI-006, CI-008, CI-009)

- Implementation: `scripts/mutation_gate.sh` accepts `--run`, `--changed-only`, `--out`, explicit `--coverage`, and ordered repeatable `--engine-arg`; validates lcov/head evidence against the caller's target root; and keeps report-only defaults out of sweep mode. `pubspec.yaml`/`pubspec.lock` now resolve `zuraffa_mutation_test` 2.0.0 and gate 0.18.0.
- Command: `dart test -j 2 test/release/mutation_gate_test.dart`
- Result: all 25 tests passed, including all 20 pre-existing tests and all 5 new changed-only tests. Log `/tmp/core-469-mutation-gate-green-3.log`.
- `dart pub get --enforce-lockfile` and `dart analyze --fatal-infos` passed after resolution.
- Integrated parity run `/tmp/core-469-fast-pr-ci-mid-3.log`: local adapter, coverage adapter, and dependency version tests passed; only the three workflow behaviors remained red.

## Harness correction — local adapter fixture

The first post-implementation local-adapter run exposed two fixture issues: the fake `dart` did not model the guard probe, and the adapter executed the real global engine instead of the fake PATH executable. The adapter now consistently uses `dart pub global run zuraffa_ci:local_ci`, and the fixture captures that boundary. A final assertion compared macOS `/var` and `/private/var` spellings literally and was changed to compare canonical paths. These are harness corrections, not counted as behavioral GREEN evidence.

## GREEN 4 — workflow and fail-closed evidence paths (CI-003, CI-004, CI-005, CI-010)

- Implementation: `.github/workflows/ci.yaml` now has one non-proof coverage suite, a separate untrimmed proof-chain job, a PR-only changed-scope mutation job, and full-scope certification for the currently implemented push/schedule/manual-dispatch events. The adapter rejects missing/stale lcov and stale mutation reports, keeps proof-chain excluded when extra tag filters are supplied, and does not leak its private coverage option into gate argv. The newer daily exact-HEAD evidence decision is a separate dependent rollout under mutation-gate#68 / zuraffa_ci#168 / forklift#2303, not claimed as implemented here.
- RED evidence for the last two failure paths: `/tmp/core-469-coverage-missing-red.log` and `/tmp/core-469-stale-report-red.log`; both initially exited 0 before the fixes.
- Command: `dart test -j 2 test/release/fast_pr_ci_test.dart test/release/mutation_gate_test.dart`
- Result: 34 tests passed after formatting. Log `/tmp/core-469-focused-green-8.log`.
- Subsequent expanded runs: parity 7/7 (`/tmp/core-469-fast-pr-ci-green-7.log`) and mutation adapter 27/27 (`/tmp/core-469-mutation-gate-green-7.log`).
- Targeted local engine checks: push ran `mutation_scope` with `full certification always judges the complete mutation scope` and skipped `mutation_pr`; pull-request skipped `mutation_scope`. Logs `/tmp/core-469-local-mutation-scope-push.log`, `/tmp/core-469-local-mutation-pr-push.log`, and `/tmp/core-469-local-mutation-scope-pr.log`. These are local results, not hosted Actions results.

## Harness correction — inherited engine override (CI-001, CI-010)

- The first real coverage run inherited `ZURAFFA_CI_PACKAGE=/tmp/zci-release-1.5.0.oJrSxE`; the adapter correctly selected that checkout while the global-path test expected the global engine. Reproduction: `/tmp/core-469-adapter-repro.log`.
- The test child environment now controls that variable. The global-path test clears it, and a new explicit-checkout test proves the override still executes the selected engine and forwards the repository and arguments. Production adapter behavior is unchanged.
- `ZURAFFA_CI_PACKAGE=/tmp/zci-release-1.5.0.oJrSxE dart test -j 2 test/release/fast_pr_ci_test.dart` -> 8 passed. The new explicit-checkout assertion also canonicalizes macOS `/var` and `/private/var` paths.

## Integrated release/static verification

- `ZFA_BIN=/tmp/zfa-dev45-bin/zfa dart test -j 2 test/release` — 202 tests passed; log `/tmp/core-469-release-suite-pinned.log`. This is historical compatibility evidence only, not the workflow toolchain.
- A `ZFA_BIN` wrapper that uses `dart run /tmp/zfa-dev51-compat…/bin/zfa.dart` resolves through the consumer's dependency graph and is not equivalent to the workflow's global activation. It produced 79 findings on both the branch and detached base `eba0b46`; logs `/tmp/core-469-final-full.log` and `/tmp/core-469-base-proof.log`. Do not use that wrapper as proof compatibility evidence.
- The valid workflow-equivalent check is global `dart pub global activate zuraffa_codegen 8.0.0-dev.51` with `ZFA_BIN` unset. `dart test -j 1 test/release/proof_check_gate_test.dart` then passed **13/13**, log `/tmp/core-469-proof-global-dev51-recheck.log`; direct dev.51 proof reported zero diagnostics in `/tmp/core-469-proof-dev51-direct.json`.
- Final full suite with that exact global activation and `ZFA_BIN` unset: `dart test -j 2` → **3,562 tests passed**, exit 0; log `/tmp/core-469-final-full-global-dev51.log`. Global dev.52 was restored immediately afterward.
- Global dev.52 finding drift remains tracked by `arrrrny/zuraffa_codegen#1261`. `.zfa/proof_allowlist.json` is unchanged; global dev.52 was restored after the pinned suite finished.
- Committed branch audit at `97fe5b7`: `zfa tdd verify --branch --base origin/master --no-tasks` → **PASS (0/0 lib file(s) test-first)** because this change has no `lib/` behavior changes; log `/tmp/core-469-tdd-verify.log`. CI/workflow behavior has separate RED/GREEN adapter and workflow contracts recorded above.
- `dart analyze --fatal-infos` — no issues.
- `dart format --output=none --set-exit-if-changed .` — 364 files, 0 changed on the final tree.
- `dart pub get --enforce-lockfile` — passed for root and example.
- Final focused command `env -u ZURAFFA_CI_PACKAGE -u ZCI_OFF_PLATFORM ZFA_BIN=/tmp/zfa-dev51-bin/zfa dart test -j 2 test/release/fast_pr_ci_test.dart test/release/mutation_gate_test.dart test/release/mutation_scope_delta_test.dart` → **49 tests passed**, exit 0; log `/tmp/core-469-final-focused.log`.
- Final `dart analyze --fatal-infos` → no issues; `dart format --output=none --set-exit-if-changed .` → 364 files, 0 changed.
- Real coverage evidence `/tmp/core-469-real-coverage-pr163-clean.log` passed **7,056 / 7,056 executable lines (100%)**. Subsequent edits are CI/documentation-only; the final full suite and committed branch audit results are recorded above.
- Event execution with the release engine: PR `--job mutation_scope` skipped because `github.event_name != 'pull_request'` is false (`/tmp/core-469-scope-pr-only.log`); push skipped `mutation_pr` and passed `mutation_scope` with `full certification always judges the complete mutation scope` (`/tmp/core-469-scope-push-exec.log`). The plan lists jobs before execution-time `if:` evaluation, so plan membership alone is not a parity verdict.
- PR `--job mutation_pr --job mutation_scope` selected `mutation_pr` but failed at `actions/download-artifact`: no local `pr-coverage` artifact exists (`/tmp/core-469-scope-pr-exec.log`). Hosted artifact transfer is not reproduced locally; this is an explicit unverified path, not a green mutation run. No full local mutation sweep is run. Full certification remains hosted or explicitly invoked.
