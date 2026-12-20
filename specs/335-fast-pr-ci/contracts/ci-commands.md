# CI command contracts

## Coverage adapter

Input: `--min <percent>`, `--lcov <path>`, and pass-through `zci coverage` options.

Output: one instrumented suite execution, `coverage/lcov.info` by default, and the existing coverage exit-code contract.

Required arguments: `--report-on=lib` behavior supplied by `zci coverage`, completeness bootstrap, `--exclude-tags proof-chain`, and the caller's floor. The adapter must not invoke a second plain full suite.

Errors: usage error 2, below-floor 1, red suite 3, and engine activation/configuration failure nonzero. No successful verdict without readable evidence.

## Mutation adapter

Existing report mode:

```text
scripts/mutation_gate.sh [--base ref] [--head ref] [--report xml]
  [--scope xml] [--require-report] [--shard i/n]
  [--emit-shard-config i/n out] [--emit-changed-config out]
```

PR sweep mode:

```text
scripts/mutation_gate.sh --changed-only --base ref --head ref \
  --run mutation-scope.xml --out mutation-out/pr \
  --coverage coverage/lcov.info \
  --engine-arg=--select-tests=imports \
  --engine-arg=--fail-fast-tests \
  --engine-arg=--coverage=coverage/lcov.info \
  --engine-arg=--cache=.dart_tool/mutation_cache
```

Output: the shared gate's sweep-and-grade verdict at 100%. `--run` and `--report` are mutually exclusive. Report-only default flags are added only when no `--run` was supplied. Repeated engine arguments preserve order and values as single argv tokens. The adapter's private `--coverage` option validates that the lcov and its head marker match the target HEAD and is not forwarded; the engine receives coverage only through `--engine-arg=--coverage=...`.

Errors: no-scope is an explicit skip; unresolved refs and unsupported arguments exit 2; survivors and missing evidence fail nonzero.

## Hosted workflow

- `pull_request`: coverage job supplies the non-proof unit verdict and lcov; proof-chain job runs separately; mutation uses the PR base/head with `--changed-only` and the four engine arguments.
- `push`, `schedule`, `workflow_dispatch` full certification: no `--changed-only`; existing complete scope, balanced shards, freshness, union, and 100% kill requirements remain.
- No-scope and stale-input paths produce named verdicts and never synthesize passing mutation evidence.

## Local/hosted parity

The local engine reads the same YAML and receives `pull_request` by default, `github.base_ref` from `--base`, and `github.event_name` from `--event`. Tests compare required command tokens and execute the local adapter with fake engine/gate tools to verify exact forwarding.
