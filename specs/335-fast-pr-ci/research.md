# Research: Fast, parity-checked PR CI

## Decision: use one coverage-producing suite as the PR unit verdict

`zci coverage` in the target `zuraffa_ci` 1.5.1 runs the Dart suite with coverage, appends its completeness bootstrap, formats with a measured-root package path, a one-package resolver map, and `--report-on=lib`, writes a caller-selected lcov path, and returns the suite's failure when tests are red. `--exclude-tags proof-chain` removes the external proof-chain suite from that instrumented run. A separate `dart test -j 2 test --tags proof-chain` remains the untrimmed proof verdict.

Rationale: the current workflow runs the entire suite once normally and again under coverage. Reusing the coverage run removes the duplicate execution without weakening the 100% executable-line floor or the bootstrap completeness check.

Alternatives considered: grading an lcov from a separate plain test run cannot work because a plain run produces no coverage; retaining two jobs preserves the duplicate cost; deleting proof-chain would remove required behavior.

Evidence: `zuraffa_ci` issues #149/#160/#165 and PRs #163/#167; its `lib/src/coverage/command.dart` and `test/coverage_command_test.dart`. Development-checkout verification is recorded; final pinned-adapter verification remains blocked until 1.5.1 is published.

## Decision: key scope selection on the event, not on an empty base ref

Pull-request jobs derive their base from `github.base_ref` and run the shared gate with `--changed-only`. Push, schedule, and explicit manual-dispatch certification jobs omit `--changed-only` and retain the complete manifest. The decision is expressed with `github.event_name`, which both GitHub Actions and `zuraffa_ci` populate. Release/publish workflows remain separate and are not made cancelable.

Rationale: `local_ci --diff-only` deliberately clears `github.base_ref` to select the workflow's pushed-range branch. Using that flag for a local PR while the YAML branches on `base_ref` would make local and hosted PRs select different scopes. Event-based selection keeps the PR context intact in both paths.

Alternatives considered: retaining base-ref branching would require changing the published engine or simulating a push locally; copying the old inverted PR/push behavior would preserve the multi-hour PR sweep and weaken post-merge certification.

Evidence: `zuraffa_ci` `lib/src/cli.dart`, `lib/src/expression.dart`, and `test/cli_test.dart`.

## Decision: delegate changed-scope sweeping and grading to gate 0.18.0

The PR adapter invocation uses `--changed-only --base <base> --head <head> --run mutation-scope.xml --out <report-dir>` plus repeatable `--engine-arg` values for `--select-tests=imports`, `--fail-fast-tests`, `--coverage=coverage/lcov.info`, and `--cache=.dart_tool/mutation_cache`. The gate narrows the manifest to the merge-base diff, runs the engine, and grades the report at the default 100% kill rate. A no-scope diff returns an explicit skip; an invalid base returns exit 2. Import selection falls back to the full configured suite when no test imports a target, unless a repository explicitly chooses another untested policy.

Rationale: the shared package already owns diff scoping, report completeness, stale evidence, and kill-rate grading. Duplicating that logic in YAML would create another authority.

Alternatives considered: emitting a changed manifest and maintaining a separate PR shard aggregate duplicates shared behavior; `--emit-changed-config` alone does not write an empty manifest for a no-scope diff, so direct `--changed-only --run` gives the clearer verdict.

Evidence: published `zuraffa_mutation_gate` 0.18.0 `parser.dart`, `shard_plan.dart`, `run_command.dart`, and `process.dart`; published `zuraffa_mutation_test` 2.0.0 `test_selection.dart` and `mutant_cache.dart`.

## Decision: make the local adapter thin and preserve report-mode behavior

`local_ci.sh` will source the fleet `zci_engine.sh`, pin `ZURAFFA_CI_VERSION` to `^1.5.1`, preserve an explicit `ZURAFFA_CI_PACKAGE` development override, and forward all caller arguments to `local_ci`/`zci`. `check_coverage.sh` will use the same guard and pass `--min`, `--lcov`, `--exclude-tags proof-chain`, and bounded batching options through one implementation.

`mutation_gate.sh` will accept `--run`, `--changed-only`, `--out`, and repeatable `--engine-arg`. Report-grading calls retain the default report, completeness, zero-mutant evidence, and head-marker flags. Sweep-and-grade calls must not receive a synthetic `--report` or `--require-report`, because the gate rejects `--run` together with `--report` and itself requires the report produced by the sweep.

Rationale: the issue requires the shared activation contract rather than another semver implementation, while existing release tests depend on the current report-mode contract.

Alternatives considered: copying the current 124-line version check retains forked behavior; replacing all report grading with sweep mode would break existing shard and release flows.

## Decision: keep full certification authoritative

The existing 12-way measured-mass shard plan and aggregate remain for non-PR certification. PR changed-scope execution is additional fast feedback, not a replacement for the full inventory. Missing or stale full-shard evidence continues to fail closed. The manifest's command remains `dart test -j 2 test --exclude-tags proof-chain`; proof-chain continues to run separately and is never run once per mutant.

## Decision: rollout is a separate tracked gate

GitHub code search found consumers beyond the four kernel repositories, including apps and plugins with different workflow shapes. The canonical behavior will be applied per repository through its own issue and pool review flow, preserving repository-specific jobs. A consumer without a mutation manifest may receive the single-pass coverage and thin adapter changes but is recorded not applicable for changed-scope mutation. Fleet `8.0.0.dev.53` remains blocked until every consumer has a merged change or reviewed not-applicable record.

## Verification limits

- GitHub Actions checks are queued in this environment; local results must be labeled local.
- Initial research used `zfa` 8.0.0-dev.45, which exposed `tdd verify` but not `tdd plan` or `tdd run`; raw Dart red-green evidence was recorded. Final branch audits use the requested dev.52 CLI.
- Proof-chain uses the workflow-supported dev.51 pin. Post-dev.52 proof finding drift is tracked in `arrrrny/zuraffa_codegen#1261`; `.zfa/proof_allowlist.json` is not rewritten for #469.
- Full mutation sweeps are too expensive to run concurrently with other suites. Small fixture-driven adapter tests, real changed-scope fixtures, and dry scope selection were run; any unrun full certification is reported explicitly.
