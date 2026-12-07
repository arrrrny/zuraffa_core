#!/usr/bin/env bash
# mutation_gate.sh — 100% mutation merge gate (ZFC-017, mutants_gate).
#
# The TDD gate is only real if the mutation score is enforced, not baselined:
# a PR that touches the hand-written kernel's lib sources MUST carry evidence
# that the scoped mutation sweep still kills 100% of the kernel mutants.
# Deterministic, no LLM — it diffs the PR's changed paths against the mutation
# scope and reads the committed mutation-test xunit report; it fails closed —
# a missing, stale or gapped report is a gap, never an assumption.
#
# Scope: the whole of `lib/` is the kernel's pure-unit runtime (this package
# emits nothing at runtime — AGENTS.md rule 5), so every lib source is in
# mutation scope. The single source of truth for what is mutated is
# `mutation-scope.xml`; a PR touching only files outside it is exempt.
#
# Usage:
#   bash scripts/mutation_gate.sh --base <ref> --head <ref> [--report <path>]
#       [--require-report] [--scope <manifest>] [--shard <i>/<n>]
#       [--weights <table>]
#   bash scripts/mutation_gate.sh --emit-shard-config <i>/<n> <out.xml>
#       [--weights <table>]
#   bash scripts/mutation_gate.sh --emit-shard-plan <i>/<n> [--weights <table>]
#
# `--base`/`--head` default to the current branch's merge base with the default
# branch and HEAD, so CI can call it with no arguments on a PR checkout.
# `--report` defaults to `mutation-out/mutation-test.xunit.xml` at the repo root.
# `--scope` overrides the scope manifest (default `mutation-scope.xml`).
# `--shard i/n` restricts the completeness pass to shard i of n (sorted files,
# entry k -> shard k % n); `--emit-shard-config i/n <out>` writes the matching
# per-shard sweep manifest so the sweep and the gate agree by construction.
# `--weights <table>` replaces that blind partition with a mutant-mass one (see
# shard_targets below) and applies to both --shard and --emit-shard-config.
# `--emit-shard-plan <i>/<n>` prints assigned files and their mutant mass, for
# CI logs and for balancing the shard count itself.
#
# Exit 0 = pass (no lib change, or a 100% report for the scope).
# Exit 1 = fail (lib change below 100%, or a missing/stale report).
set -euo pipefail

# The repository under test is the current working directory (CI runs this from
# the PR checkout; the test runs it with the temp repo as cwd).
ROOT_DIR="$(pwd)"

BASE=""
HEAD="HEAD"
REPORT="mutation-out/mutation-test.xunit.xml"
SCOPE_FILE="mutation-scope.xml"
REQUIRE_REPORT=0
SHARD_I=-1
SHARD_N=0
EMIT_SHARD=""
EMIT_OUT=""
EMIT_PLAN=0
WEIGHTS_FILE=""

# Parses "<i>/<n>" into the global pair; anything else is a hard error.
parse_shard() {
    local spec="$1"
    if ! [[ "$spec" =~ ^([0-9]+)/([0-9]+)$ ]]; then
        echo "mutation_gate: malformed shard spec '$spec' (expected <i>/<n>)" >&2
        exit 2
    fi
    SHARD_I="${BASH_REMATCH[1]}"
    SHARD_N="${BASH_REMATCH[2]}"
    if [ "$SHARD_N" -lt 1 ]; then
        echo "mutation_gate: shard count must be >= 1 (got $SHARD_N)" >&2
        exit 2
    fi
    if [ "$SHARD_I" -ge "$SHARD_N" ]; then
        echo "mutation_gate: shard index $SHARD_I out of range for $SHARD_N shards" >&2
        exit 2
    fi
}

# Every <file> target in the scope manifest, one per line. A <file> entry the
# extraction cannot match (nested elements) is a hard error, never a silent skip.
scope_file_targets() {
    local total matched
    total="$(grep -o '<file>' "$SCOPE_FILE" | wc -l | tr -d ' ' || true)"
    matched="$(grep -o '<file>[^<]*</file>' "$SCOPE_FILE" | wc -l | tr -d ' ' || true)"
    if [ "$total" != "$matched" ]; then
        echo "mutation_gate: FAIL — $SCOPE_FILE has <file> entries this gate cannot parse (nested elements inside <file> are unsupported)." >&2
        exit 1
    fi
    grep -o '<file>[^<]*</file>' "$SCOPE_FILE" \
        | sed 's:^<file>\(.*\)</file>$:\1:' || true
}

# The shard's slice of the scope.
#
# Without --weights: sorted targets, entry k -> shard k % n. That is the
# original partition — deterministic, but blind to how many mutants a file
# carries, so one generated archetype (app_failure.zorphy.dart, 956 of 3001
# mutants) pinned a whole shard to its own runtime while eleven others finished
# in minutes.
#
# With --weights <table>: longest-processing-time scheduling over the EXACT
# mutant mass. The table is `<count> <path>` per line, one line per scoped file,
# produced by `dart run tool/mutation_weights.dart` (a counting sweep —
# `mutation_test -d`, so it costs ~1 s per 100 mutants instead of minutes).
# Heaviest file first onto the least-loaded shard, ties broken by path then
# shard index: deterministic, and no shard can receive more mass than the
# largest single file plus one file's worth of rounding.
#
# Either way, the CI sweep (`--emit-shard-config`) and the gate (`--shard`)
# resolve the partition through THIS function, so they agree by construction.
shard_targets() {
    if [ -z "$WEIGHTS_FILE" ]; then
        scope_file_targets | LC_ALL=C sort \
            | awk -v i="$SHARD_I" -v n="$SHARD_N" '{ if ((NR - 1) % n == i) print }'
        return 0
    fi
    # The table the tool writes opens with `#` comment lines, and a row whose
    # count is not a number is not a row. Neither may reach the scheduler:
    # `$1 + 0` would silently weigh a phantom header line or a garbage cell as
    # zero, which schedules files as if they carried no mutants and paints a
    # confidently wrong plan. Fail closed on both — the union check downstream
    # would otherwise report a gap that looks like a harness bug instead of a
    # weight bug.
    local malformed
    malformed="$(
        awk '/^#/ || NF < 2 { next }
             $1 !~ /^[0-9]+$/ { printf "%d: %s\n", NR, $0 }' "$WEIGHTS_FILE"
    )"
    if [ -n "$malformed" ]; then
        echo "mutation_gate: FAIL — $WEIGHTS_FILE has a malformed mutant count:" >&2
        printf '%s\n' "$malformed" | sed 's/^/    /' >&2
        echo "  Each row must be '<count> <path>'. Regenerate it with:" >&2
        echo "    dart run tool/mutation_weights.dart --out $WEIGHTS_FILE" >&2
        exit 1
    fi
    local missing
    missing="$(
        awk '
            NR == FNR { want[$0] = 1; next }
            /^#/ || NF < 2 { next }
            { got[$2] = 1 }
            END { for (p in want) if (!(p in got)) print p }
        ' <(scope_file_targets) "$WEIGHTS_FILE" | LC_ALL=C sort
    )"
    if [ -n "$missing" ]; then
        echo "mutation_gate: FAIL — $WEIGHTS_FILE has no weight for:" >&2
        printf '%s\n' "$missing" | sed 's/^/    /' >&2
        echo "  Regenerate it with: dart run tool/mutation_weights.dart --out $WEIGHTS_FILE" >&2
        exit 1
    fi
    awk '
        /^#/ || NF < 2 { next }
        { rows++; count[rows] = $1 + 0; path[rows] = $2; order[rows] = rows }
        END {
            # Insertion sort: count DESC, path ASC. N is ~60 files (the scope),
            # so an O(N^2) sort keeps this dependency-free and obvious.
            for (a = 1; a <= rows; a++) {
                for (b = a + 1; b <= rows; b++) {
                    if (count[order[b]] > count[order[a]] ||
                        (count[order[b]] == count[order[a]] &&
                         path[order[b]] < path[order[a]])) {
                        t = order[a]; order[a] = order[b]; order[b] = t
                    }
                }
            }
            for (k = 0; k < n; k++) load[k] = 0
            for (a = 1; a <= rows; a++) {
                best = 0
                for (k = 1; k < n; k++) if (load[k] < load[best]) best = k
                if (best == i) print path[order[a]]
                load[best] += count[order[a]]
            }
        }
    ' n="$SHARD_N" i="$SHARD_I" "$WEIGHTS_FILE"
}

while [ $# -gt 0 ]; do
    case "$1" in
        --base) BASE="$2"; shift 2 ;;
        --head) HEAD="$2"; shift 2 ;;
        --report) REPORT="$2"; shift 2 ;;
        --scope) SCOPE_FILE="$2"; shift 2 ;;
        --require-report) REQUIRE_REPORT=1; shift ;;
        --shard) parse_shard "$2"; shift 2 ;;
        --weights) WEIGHTS_FILE="$2"; shift 2 ;;
        --emit-shard-plan)
            parse_shard "$2"
            EMIT_PLAN=1
            shift 2
            ;;
        --emit-shard-config)
            parse_shard "$2"
            EMIT_SHARD=1
            EMIT_OUT="$3"
            shift 3
            ;;
        *) echo "mutation_gate: unknown argument: $1" >&2; exit 2 ;;
    esac
done

# Print the shard's files and their mutant mass. Used by the CI plan step to
# log how balanced the partition actually is (a shard whose mass dwarfs the
# others is the signal to raise the shard count or to split a whale file).
if [ "$EMIT_PLAN" -eq 1 ]; then
    owned="$(shard_targets)"
    if [ -z "$owned" ]; then
        echo "mutation_gate: FAIL — shard $SHARD_I/$SHARD_N owns zero scope files." >&2
        exit 1
    fi
    files="$(printf '%s\n' "$owned" | grep -c . || true)"
    if [ -n "$WEIGHTS_FILE" ]; then
        rows="$(awk 'NR == FNR { keep[$0] = 1; next }
                     /^#/ || NF < 2 { next }
                     ($2 in keep) { printf "    %5d %s\n", $1, $2 }
                     END { }' <(printf '%s\n' "$owned") "$WEIGHTS_FILE")"
        mass="$(awk 'NR == FNR { keep[$0] = 1; next }
                     /^#/ || NF < 2 { next }
                     ($2 in keep) { total += $1 }
                     END { print total + 0 }' <(printf '%s\n' "$owned") "$WEIGHTS_FILE")"
        printf '%s\n' "$rows"
        echo "mutation_gate: shard $SHARD_I/$SHARD_N owns $files files, $mass mutants"
    else
        printf '%s\n' "$owned" | sed 's/^/    /'
        echo "mutation_gate: shard $SHARD_I/$SHARD_N owns $files files (unweighted partition)"
    fi
    exit 0
fi

# Emit a per-shard scope manifest (the full manifest minus the files this shard
# does not own) so the CI sweep mutates exactly this shard's files. One <file>
# entry per line is required so the filter is unambiguous.
if [ -n "$EMIT_SHARD" ]; then
    if [ ! -f "$SCOPE_FILE" ]; then
        echo "mutation_gate: FAIL — mutation scope manifest is missing at $SCOPE_FILE." >&2
        exit 1
    fi
    owned="$(shard_targets)"
    if [ -z "$owned" ]; then
        echo "mutation_gate: FAIL — shard $SHARD_I/$SHARD_N owns zero scope files." >&2
        exit 1
    fi
    if grep -Eq '</file>.*<file>' "$SCOPE_FILE"; then
        echo "mutation_gate: FAIL — $SCOPE_FILE packs multiple <file> entries on one line; emit needs one entry per line." >&2
        exit 1
    fi
    GATE_OWNED="$owned" awk '
        BEGIN {
            n = split(ENVIRON["GATE_OWNED"], arr, "\n")
            for (k = 1; k <= n; k++) if (arr[k] != "") keep[arr[k]] = 1
        }
        /<file>/ {
            path = $0
            sub(/^.*<file>/, "", path)
            sub(/<\/file>.*$/, "", path)
            if (path in keep) print
            next
        }
        { print }
    ' "$SCOPE_FILE" > "$EMIT_OUT"
    if [ -n "$WEIGHTS_FILE" ]; then
        mass="$(awk 'NR == FNR { keep[$0] = 1; next } /^#/ || NF < 2 { next } ($2 in keep) { total += $1 } END { print total + 0 }' \
            <(printf '%s\n' "$owned") "$WEIGHTS_FILE")"
        echo "mutation_gate: shard $SHARD_I/$SHARD_N config written to $EMIT_OUT ($(printf '%s\n' "$owned" | grep -c . || true) files, $mass mutants)"
    else
        echo "mutation_gate: shard $SHARD_I/$SHARD_N config written to $EMIT_OUT ($(printf '%s\n' "$owned" | grep -c . || true) files)"
    fi
    exit 0
fi

# Resolve the base ref when the caller did not name one: the merge base with the
# default branch (origin/master, else master). A missing base is a hard error —
# the gate cannot fail closed against an unknown diff.
if [ -z "$BASE" ]; then
    if git -C "$ROOT_DIR" rev-parse --verify -q origin/master >/dev/null; then
        DEFAULT_REF="origin/master"
    elif git -C "$ROOT_DIR" rev-parse --verify -q master >/dev/null; then
        DEFAULT_REF="master"
    else
        echo "mutation_gate: no base ref and no origin/master|master to diff against" >&2
        exit 2
    fi
    BASE="$(git -C "$ROOT_DIR" merge-base "$DEFAULT_REF" "$HEAD" 2>/dev/null || true)"
    if [ -z "$BASE" ]; then
        echo "mutation_gate: could not compute merge base with $DEFAULT_REF" >&2
        exit 2
    fi
fi

# The lib tree whose behavior the gate protects. A change under it without a
# 100% report for the mutation scope fails the gate.
LIB_PATHS=("lib")

# Changed paths in the PR (base..head), scoped to the lib tree. A failed
# comparison (an invalid base ref, a git error) is propagated as a hard error —
# never suppressed into an empty result that would silently pass the gate.
if ! CHANGED_LIB="$(
    git -C "$ROOT_DIR" diff --name-only "$BASE..$HEAD" -- "${LIB_PATHS[@]}"
)"; then
    echo "mutation_gate: FAIL — git diff $BASE..$HEAD failed (invalid base ref?)." >&2
    exit 2
fi

# No lib change → nothing to gate (unless a report is explicitly required).
if [ -z "$CHANGED_LIB" ] && [ "$REQUIRE_REPORT" -eq 0 ]; then
    echo "mutation_gate: no lib/ change in $BASE..$HEAD — pass"
    exit 0
fi

# The report must exist. Fail closed: a lib change with no report is a gap, not
# an assumption. The path is relative to the repo (cwd), matching the committed
# `mutation-out/mutation-test.xunit.xml` the CI job generates.
if [ ! -f "$REPORT" ]; then
    echo "mutation_gate: FAIL — lib/ changed but no mutation report at $REPORT." >&2
    echo "  Changed lib paths:" >&2
    printf '%s\n' "$CHANGED_LIB" | sed 's/^/    /' >&2
    echo "  Generate one with the scoped sweep (mutation-scope.xml) and commit it." >&2
    exit 1
fi

if [ ! -f "$SCOPE_FILE" ]; then
    echo "mutation_gate: FAIL — mutation scope manifest is missing at $SCOPE_FILE." >&2
    exit 1
fi

HTML_REPORT="$(dirname "$REPORT")/mutation-test-report.html"
if [ ! -f "$HTML_REPORT" ]; then
    echo "mutation_gate: FAIL — HTML completeness report is missing at $HTML_REPORT." >&2
    exit 1
fi

# Bind the report pair to the exact commit under review. CI generates both
# reports in a fresh output directory and writes this marker after the sweep, so
# stale reports from another commit cannot satisfy the completeness fallback.
RUN_HEAD_FILE="$(dirname "$REPORT")/mutation-run.head"
if [ ! -f "$RUN_HEAD_FILE" ]; then
    echo "mutation_gate: FAIL — mutation run marker is missing at $RUN_HEAD_FILE." >&2
    exit 1
fi
REPORT_HEAD="$(tr -d '[:space:]' < "$RUN_HEAD_FILE")"
EXPECTED_HEAD="$(git -C "$ROOT_DIR" rev-parse "$HEAD")"
if [ "$REPORT_HEAD" != "$EXPECTED_HEAD" ]; then
    echo "mutation_gate: FAIL — mutation report $REPORT_HEAD does not match HEAD $EXPECTED_HEAD." >&2
    echo "  Regenerate the report pair from the exact commit under review." >&2
    exit 1
fi

# The shard's owned targets when --shard is set, else the whole scope. The
# completeness check below then validates exactly the files this shard swept.
if [ "$SHARD_N" -gt 0 ]; then
    SCOPE_TARGETS="$(shard_targets)"
else
    SCOPE_TARGETS="$(scope_file_targets)"
fi
if [ -z "$SCOPE_TARGETS" ]; then
    echo "mutation_gate: FAIL — mutation scope manifest $SCOPE_FILE lists no files." >&2
    exit 1
fi

ZERO_MUTANT_FILES="$(
    # mutation_test 1.8.1 emits each file row across multiple lines and nests a
    # detection-rate table inside it. Track row depth so the nested </tr> does
    # not end the file row before its killed / total counts are reached.
    awk '
        /<td[^>]*class="FileLink"/ {
            path = $0
            sub(/^.*<a [^>]*>/, "", path)
            sub(/<\/a>.*$/, "", path)
            current = path
            depth = 1
            if ($0 ~ /0 \/ 0/) zero[current] = 1
            next
        }
        depth > 0 {
            if ($0 ~ /0 \/ 0/) zero[current] = 1
            opens = gsub(/<tr[ >]/, "")
            closes = gsub(/<\/tr>/, "")
            depth += opens - closes
            if (depth <= 0) { depth = 0; current = "" }
        }
        END { for (path in zero) print path }
    ' "$HTML_REPORT"
)"

MISSING_SCOPE_FILES=""
while IFS= read -r target; do
    [ -z "$target" ] && continue
    if grep -Fq "classname=\"$target\"" "$REPORT"; then
        continue
    fi
    if grep -Fxq "$target" <<< "$ZERO_MUTANT_FILES"; then
        continue
    fi
    MISSING_SCOPE_FILES="${MISSING_SCOPE_FILES}${target}"$'\n'
done <<< "$SCOPE_TARGETS"

if [ -n "$MISSING_SCOPE_FILES" ]; then
    echo "mutation_gate: FAIL — report $REPORT does not include every scoped source file:" >&2
    printf '%s' "$MISSING_SCOPE_FILES" | sed 's/^/    /' >&2
    exit 1
fi

# Parse the xunit totals mutation_test emits (`-f xunit`): one <testsuite>
# per mutation rule, each carrying tests="N" failures="F" errors="E".
# `tests` counts every mutant. In mutation_test's xunit the per-suite
# attributes are:
#   failures = undetectedCount            (survivors — tests passed anyway)
#   errors   = blockedCount = timeout + notCovered
# so `failures + errors` is the NOT-killed count; a killed mutant contributes
# to neither. Killed = tests - failures - errors. Sum across ALL suites.
TESTS="$(
    grep -o 'tests="[0-9]*"' "$REPORT" | grep -o '[0-9]*' \
        | awk '{s+=$1} END {print s+0}' || true
)"
FAILURES="$(
    grep -o 'failures="[0-9]*"' "$REPORT" | grep -o '[0-9]*' \
        | awk '{s+=$1} END {print s+0}' || true
)"
ERRORS="$(
    grep -o 'errors="[0-9]*"' "$REPORT" | grep -o '[0-9]*' \
        | awk '{s+=$1} END {print s+0}' || true
)"

if [ -z "$TESTS" ] || [ -z "$FAILURES" ] || [ -z "$ERRORS" ]; then
    echo "mutation_gate: FAIL — could not parse xunit totals from $REPORT." >&2
    echo "  Expected a mutation_test -f xunit report with tests/failures/errors." >&2
    exit 1
fi

# 0 mutants is a VACUOUS PASS, but only here — after every integrity check above
# (report exists, HTML exists, run marker matches HEAD, scope manifest lists
# files, every scoped file is present in the report or recorded 0/0). A sweep
# that genuinely ran and found no mutable construct (a scaffold whose lib is a
# lone `library;` directive) lands here; a broken/empty sweep fails closed
# earlier. The message says so explicitly — never a silent green.
if [ "$TESTS" -eq 0 ]; then
    echo "mutation_gate: VACUOUS PASS — 0 mutants in the mutation scope (scaffold)."
    echo "  Nothing mutable yet; the 100% gate enforces from the first mutant."
    exit 0
fi

# `failures + errors` is the NOT-killed count (survivors + blocked); a mutant
# is killed only when it appears in neither. Fail closed unless every mutant
# was killed — i.e. failures + errors must be 0.
NOT_KILLED=$(( FAILURES + ERRORS ))
if [ "$NOT_KILLED" -ne 0 ]; then
    echo "mutation_gate: FAIL — $NOT_KILLED mutant(s) of $TESTS NOT killed in the mutation scope" >&2
    echo "  ($FAILURES undetected survivor(s) + $ERRORS blocked/timeout(s))." >&2
    echo "  Changed lib paths:" >&2
    printf '%s\n' "$CHANGED_LIB" | sed 's/^/    /' >&2
    echo "  Every lib mutant must be killed; see $REPORT for the survivors." >&2
    exit 1
fi

echo "mutation_gate: pass — 100% of $TESTS mutants killed in the mutation scope"
exit 0