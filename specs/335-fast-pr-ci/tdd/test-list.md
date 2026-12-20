# TDD test list: Fast, parity-checked PR CI

Engine: raw Dart red-green-refactor. The merge gate is `zfa tdd verify --branch`; the feature audit supplements it. Proof-chain uses a genuine global activation of the workflow's `zuraffa_codegen` 8.0.0-dev.51 pin with `ZFA_BIN` unset; a `dart run` compatibility wrapper is not equivalent. Post-dev.52 finding drift is tracked separately in `arrrrny/zuraffa_codegen#1261`.

## Core implementation behaviors

| id | behavior | traces | kind | state | test |
|---|---|---|---|---|---|
| CI-001 | Local adapter sources `zci_engine.sh`, pins `^1.5.1`, preserves explicit package override, and forwards arguments | AC-1 | example | DONE | `test/release/fast_pr_ci_test.dart` |
| CI-002 | Coverage adapter runs one filtered suite with the selected lcov and strict floor, without duplicating the proof exclusion | AC-2 | example | DONE | `test/release/fast_pr_ci_test.dart` |
| CI-003 | Workflow has one non-proof unit/coverage execution and a separate untrimmed proof-chain execution | AC-3 | example | DONE | `test/release/fast_pr_ci_test.dart` |
| CI-004 | PR workflow selects changed-only mutation with all four acceleration arguments and the renamed engine package | AC-4 | example | DONE | `test/release/fast_pr_ci_test.dart` |
| CI-005 | Non-PR workflow retains the complete scope, shards, freshness and aggregate evidence | AC-5 | example | DONE | `test/release/fast_pr_ci_test.dart` |
| CI-006 | Mutation adapter accepts `--run`, `--changed-only`, `--out`, and ordered repeatable `--engine-arg` without report-mode flag collisions | AC-6 | example | DONE | `test/release/mutation_gate_test.dart` |
| CI-007 | Existing report grading and shard emission retain their current contracts | AC-7 | characterization | BASELINE | `test/release/mutation_gate_test.dart` |
| CI-008 | Development dependencies require mutation engine 2.0.0 and gate 0.18.0 without adding runtime dependencies | AC-8 | example | DONE | `test/release/fast_pr_ci_test.dart` |
| CI-009 | Scope selection handles a changed source, no-scope diff, and invalid base through the real shared gate | AC-9 | example | DONE | `test/release/mutation_gate_test.dart` |
| CI-010 | Local and hosted behavior stay in parity through executable adapter and workflow contracts | AC-10 | example | DONE | `test/release/fast_pr_ci_test.dart` |
| CI-011 | Full existing suite (3,562), strict coverage (7,056/7,056), static gates, and workflow-pinned global dev.51 proof compatibility (13/13) remain green | AC-11 | example | DONE | `test/release/proof_check_gate_test.dart` |
| CI-012 | Committed changes pass the available branch TDD auditor or carry an explicit honest limitation/waiver | AC-12 | example | PENDING | `test/release/fast_pr_ci_test.dart` |

Cycle log: `tdd/cycle-log.md` records each actual RED command, observed failure, minimal GREEN change, and GREEN command/result. No behavior is marked DONE from inspection alone. CI-012 remains PENDING until the committed branch audit has run; fleet consumer rollout is outside this core PR and remains a separate release gate.
