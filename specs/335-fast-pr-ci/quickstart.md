# Validation guide: Fast, parity-checked PR CI

## Prerequisites

- Dart 3.14 and the repository's normal `dart pub get` resolution.
- Published `zuraffa_ci` 1.5.1 for the final pinned-adapter run. Until its pool merge and manual publication complete, use an explicit `ZURAFFA_CI_PACKAGE` only as labeled development evidence.
- `zuraffa_mutation_test` 2.0.0 and `zuraffa_mutation_gate` 0.18.0 resolved from pub.dev.
- The `zfa` CLI required by the existing proof-chain test.

## Fast contract checks

```bash
dart test -j 2 test/release/fast_pr_ci_test.dart
dart test -j 2 test/release/mutation_gate_test.dart
dart test -j 2 test/release/mutation_scope_delta_test.dart
dart analyze --fatal-infos
dart format --output=none --set-exit-if-changed .
```

Expected: adapter tests prove argument forwarding and fail on missing scope inputs; workflow tests prove one coverage-producing suite, a separate proof-chain step, changed-only PR mutation, and retained full non-PR certification.

## Single-pass coverage

```bash
bash scripts/check_coverage.sh --min 100 --lcov coverage/lcov.info
dart test -j 2 test --tags proof-chain
```

Expected: the first command runs the non-proof suite once with its completeness bootstrap and writes lcov; the second runs proof-chain without coverage instrumentation. A deliberate uncovered executable line in a disposable fixture must fail the floor. Do not introduce an uncovered line into the real kernel to test this.

## Changed-scope selection without a sweep

```bash
bash scripts/mutation_gate.sh \
  --changed-only --base origin/master --head HEAD --list-scope
```

Expected: only scoped files in the merge-base diff are printed. A docs-only range prints the gate's explicit skip. An invalid base exits 2. This checks scope selection without mutating source files.

## Small changed-scope sweep

Use a disposable fixture repository with one scoped source and a fast test. Invoke the real adapter with `--changed-only --run` and the four PR engine arguments. Expected: the engine runs only the affected source, consumes the fixture lcov and cache, and a deliberately surviving mutant fails at 100%. Restore the fixture afterwards; never run concurrent sweeps in one checkout.

## Full local parity

```bash
bash scripts/local_ci.sh --plan
bash scripts/local_ci.sh --job coverage,proof_chain,mutation_scope
bash scripts/local_ci.sh --event push --plan
```

Expected: the PR plan contains one coverage-producing unit suite and no duplicate plain full suite; proof-chain is explicit; PR mutation selects the changed path; the push plan retains full certification. Hosted Actions evidence remains separate and must not be inferred from these local results.

## Fleet rollout

For each inventoried consumer, run its own contract tests and local plan after applying the canonical pattern. Record the issue/PR and merge state. Do not start the `8.0.0.dev.53` fleet publish while any required consumer lacks a merged optimization or reviewed not-applicable record.
