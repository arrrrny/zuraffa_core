# Data model: CI execution contracts

This feature changes repository automation, not the kernel's public runtime model. The following records describe files and command inputs exchanged by the local and hosted paths.

## PullRequestContext

- `event`: `pull_request`.
- `base_ref`: target branch supplied by GitHub or `--base` locally.
- `head_ref`: source branch or `HEAD`.
- `merge_base`: computed by the shared mutation gate from base and head.
- `changed_files`: repository-relative paths in the merge-base-to-head diff.

Validation: an unresolved base or head is a configuration error. The scope must never silently become empty or full when Git cannot answer.

## CoverageEvidence

- `lcov_path`: `coverage/lcov.info` for the PR run.
- `source_head`: the commit whose suite produced the report.
- `suite_verdict`: the result of the same instrumented test execution.
- `floor`: 100% of required executable lines under `lib/`.
- `bootstrap`: imports every eligible non-generated source so an unimported source cannot disappear from the denominator.
- `excluded_tags`: `proof-chain` only for the optimized run; its explicit untrimmed step remains required.

Validation: missing, malformed, stale, or red-suite evidence fails. Grading an existing report with `--lcov-input` does not re-run tests and therefore cannot supply a new unit verdict by itself.

## MutationSlice

- `manifest`: the full `mutation-scope.xml` input.
- `base` and `head`: the PR range.
- `files`: full-scope entries intersected with the changed paths, plus manifest promotions handled by the gate.
- `engine_args`: import selection, fail-fast tests, lcov input, and content-aware cache directory.
- `kill_floor`: 100%.
- `verdict`: pass, survivor failure, explicit no-scope skip, or configuration error.

Validation: the swept manifest and graded files must be the same slice. A survivor fails; an empty report is not fabricated into success. Zero-mutant files require the gate's completeness evidence policy.

## CertificationContext

- `event`: anything other than the optimized PR path, including push, schedule, and explicit manual-dispatch certification. Release/publish workflows are separate and are not made cancelable.
- `manifest`: the complete `mutation-scope.xml`.
- `shards`: the existing measured-mass partition.
- `evidence`: fresh per-shard xunit/HTML reports, ownership manifests, and head markers.

Validation: missing, stale, incomplete, or non-union shard evidence fails. PR optimization must not alter this path's scope or kill floor.

## CiParityContract

- `local_adapter`: script text and executable argument-forwarding behavior.
- `hosted_workflow`: `.github/workflows/ci.yaml` jobs and run steps.
- `shared_behaviors`: event selection, changed-scope flags, coverage reuse, proof-chain separation, engine package name, and full-certification retention.

Validation: release tests compare both surfaces and execute adapter argument forwarding with fake tools. A mismatch names the behavior and file instead of merely comparing formatting.

## ConsumerRolloutRecord

- `repository`: owner/name.
- `uses_zuraffa_ci`: direct adapter/workflow evidence.
- `mutation_manifest`: present or absent.
- `change`: issue/PR and merge state.
- `applicability`: optimized, partially applicable, or reviewed not applicable with reason.

Validation: every discovered consumer has a record before fleet publication; an unreviewed or unmerged required consumer blocks `8.0.0.dev.53`.
