# Stack Profile

Detected: 2026-12-20T10:09:35Z
Engine: raw Dart red-green evidence recorded during implementation; final branch audit uses `zfa` 8.0.0-dev.52. Proof-chain retains the workflow-supported dev.51 pin because post-dev.52 finding drift is tracked in `arrrrny/zuraffa_codegen#1261`.

## Commands (proven)

- single_test: `dart test -j 2 <test-file> [--plain-name <behavior>]`
- full_suite: `dart test -j 2` (final exact-tree result is recorded in the feature cycle log)
- build: `dart pub get` (completed successfully); generated parts are rebuilt with `zorphy build` only when a change requires them
- loop: raw red-green-refactor per behavior in `specs/335-fast-pr-ci/tdd/test-list.md`, with each RED command and output recorded before the minimal GREEN change
- verify: `zfa tdd verify --branch --base origin/master --no-tasks` with dev.52, supplemented by the feature acceptance/parity tests and raw RED/GREEN cycle log
- format: `dart format --output=none --set-exit-if-changed .` → 363 files, 0 changed
- analyze: `dart analyze --fatal-infos` → No issues found
- coverage: `bash scripts/check_coverage.sh --min 100 --lcov coverage/lcov.info` through the modernized adapter; real result is recorded in the feature cycle log
- mutation: `bash scripts/mutation_gate.sh` after migration to `zuraffa_mutation_test` 2.0.0 and gate 0.18.0; active package workflows must use `dart run zuraffa_mutation_test`, not the removed package name

## Notes

- The repository `AGENTS.md` already makes analysis, tests, complete coverage, and mutation certification non-negotiable. Its TDD rule requires a failing test before behavior changes and forbids narrowing mutation scope to hide a survivor.
- `.specify/memory/constitution.md` is an unconfigured template, so the repository `AGENTS.md` is the applicable constitution. Do not replace it with the template.
- Test concurrency is capped at `-j 2` on the shared host.
- The feature changes CI/workflow behavior and development dependencies, not the kernel's runtime dependency floor or public API.
- Baseline logs: `/tmp/core-469-baseline-analyze.log`, `/tmp/core-469-baseline-format.log`, `/tmp/core-469-baseline-tests.log`.
