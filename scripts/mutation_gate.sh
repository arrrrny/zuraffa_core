#!/usr/bin/env bash
# Thin adapter over the shared gate (`zuraffa_mutation_gate`).
#
# The model — scope parsing, shard partition and manifest emission, report
# grading, diff scoping — lives in the published package so `zorphy`,
# `zuraffa_core` and `zuraffa_codegen` cannot drift into three forked gates
# again. What remains here is this repository's *configuration*: which tree the
# gate protects, which generated parts it exempts, where the manifest and the
# report pair live.
#
# Two namespaces, and they are not interchangeable:
#   * the manifest (`mutation-scope.xml`) speaks the REPORT's namespace —
#     `mutation_test` writes each file's classname exactly as the manifest
#     spells it, so entries are `lib/...` and are never re-rooted;
#   * `--lib-path` / `--exclude` speak the DIFF's namespace — repo-relative, the
#     way git reports a changed path.
#
# Usage (unchanged for CI and the release tests):
#   scripts/mutation_gate.sh [--base <ref>] [--head <ref>] [--report <xml>]
#                            [--scope <xml>] [--require-report]
#                            [--shard <i>/<n>]
#                            (`--shard` sweeps a slice for `--run` and
#                            planning; it cannot grade a report — grade the
#                            config the sweep wrote, via `--scope`. Gate 0.6.0.)
#                            [--emit-shard-config <i>/<n> <out>]
#                            [--emit-changed-config <out>]  (needs --base/--head:
#                            the slice the pushed range touches, not the scope)
#   scripts/mutation_gate.sh --measure-weights <table> --out <dir>
#     Census: sweep with a no-op test command and write each file's mutant
#     count. The table is the CI artifact the shards partition by.
#   scripts/mutation_gate.sh --weights <table> --emit-shard-plan <i>/<n>
#     Print shard `i` of `n` by measured mass (files + total).
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$HERE/.." && pwd)"

# Generated `*.zorphy.dart` parts and `*.g.dart` codegen outputs are exempt from
# the DIFF: their bodies are emitted, so a change to one is not a kernel change.
# They are out of mutation scope too (see `mutation-scope.xml`), and each part is
# covered instead by the contract suite emitted beside it
# (`test/contracts/<path>_zorphy_contract_test.dart`) plus two focused
# supplements for the shapes that degrade by construction
# (`test/failure/app_failure_contract_supplement_test.dart`,
# `test/async/async_slice_contract_supplement_test.dart`).
EXCLUDES=(
    'lib/**/*.zorphy.dart'
    'lib/**/*.g.dart'
)

args=()
have_scope=0
have_lib=0
report=""

while [ $# -gt 0 ]; do
    case "$1" in
        --base|--head|--weights|--measure-weights|--emit-shard-plan|--out)
            args+=("$1" "$2"); shift 2 ;;
        --report)
            report="$2"; args+=(--report "$2"); shift 2 ;;
        --scope)
            args+=(--config "$2"); have_scope=1; shift 2 ;;
        --lib-path)
            args+=(--lib-path "$2"); have_lib=1; shift 2 ;;
        --require-report)
            args+=(--require-report); shift ;;
        --list-scope)
            args+=(--list-scope); shift ;;
        --shard)
            args+=(--shard "$2"); shift 2 ;;
        --emit-shard-config)
            args+=(--emit-shard-config "$2" --emit-out "$3"); shift 3 ;;
        # The push half of the gate: write a manifest of just the scoped files
        # `--base`/`--head` touch, so a post-merge run costs the diff instead of
        # the whole scope. The path is the caller's (CI writes it beside the
        # manifest the sweep will then be handed).
        --emit-changed-config)
            args+=(--emit-changed-config "$2"); shift 2 ;;
        --command-timeout)
            # Bound each mutant's test command in the manifest this run emits, so a
            # machine sweeping several shards at once does not turn verdicts into
            # timeouts. Falls back to $MUTATION_COMMAND_TIMEOUT in the package.
            args+=(--command-timeout "$2"); shift 2 ;;
        *)
            echo "mutation_gate: unknown argument: $1" >&2; exit 2 ;;
    esac
done

[ "$have_scope" -eq 0 ] && args+=(--config mutation-scope.xml)
[ "$have_lib" -eq 0 ] && args+=(--lib-path lib)
for glob in "${EXCLUDES[@]}"; do args+=(--exclude "$glob"); done

# The report pair and its run marker are the evidence this repo commits. Only
# ask for them when a sweep was actually recorded: `--emit-shard-config` and a
# pristine no-op diff never read a report.
emit=0
for a in "${args[@]}"; do
    case "$a" in
        --emit-shard-config|--emit-shard-plan|--emit-changed-config|\
            --measure-weights|--list-scope) emit=1 ;;
    esac
done
if [ "$emit" -eq 0 ]; then
    [ -z "$report" ] && report="mutation-out/mutation-test.xunit.xml" && args+=(--report "$report")
    # Completeness is enforced on every sweep: a scoped file the report never
    # mentions is a gap, not an assumption.
    args+=(--require-cover)
    # A shard can own only pure barrels, whose sweep records zero mutants. The
    # waiver is evidence-backed: every scoped file needs a `0 / 0` row in the
    # HTML completeness report, which an empty or truncated report cannot fake.
    args+=(--allow-zero-mutants)
    args+=(--zero-mutant-evidence "$(dirname "$report")/mutation-test-report.html")
    args+=(--head-marker "$(dirname "$report")/mutation-run.head")
    # This repo requires the PAIR, not just the xunit: a sweep always writes both
    # files in the same run, so an xunit without its HTML is a report nobody can
    # trace to a sweep. The package treats the HTML as zero-mutant evidence; the
    # stricter "pair or nothing" rule is this repo's, so it lives here.
    if [ -f "$report" ] && [ ! -f "$(dirname "$report")/mutation-test-report.html" ]; then
        echo "mutation_gate: FAIL — HTML completeness report is missing at $(dirname "$report")/mutation-test-report.html" >&2
        exit 1
    fi
fi

# The gate measures the tree the caller is standing in; the package that
# supplies it lives beside this script.
TARGET="$(pwd)"
cd "$REPO_ROOT"
exec dart run zuraffa_mutation_gate:zmutation_gate --root "$TARGET" "${args[@]}"
