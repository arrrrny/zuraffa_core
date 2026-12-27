#!/usr/bin/env bash
# Run one bounded, filtered suite with coverage and enforce the lib/ floor.
#
# Unreachable dead code in GENERATED facades (zuraffa_core#579) is exempted through a
# scoped, validated manifest (scripts/coverage_unreachable_dead_code.txt) via a
# two-pass run: produce the lcov, drop only the listed generated dead lines, then
# re-grade the filtered report at the floor. Every exempted line is validated
# (generated facade, genuinely uncovered, anchor-matched) and printed; any other
# uncovered line still fails the floor — no blanket exclusion. Without a manifest
# the original single-pass behavior is preserved exactly (same zci args, and the
# coverage/lcov.head marker written on success only).
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PATH="${PUB_CACHE:-$HOME/.pub-cache}/bin:$PATH"
export PATH
: "${ZURAFFA_CI_VERSION:=^1.5.1}"
export ZURAFFA_CI_VERSION

MIN=100
LCOV="coverage/lcov.info"
EXC_DEFAULT="$ROOT_DIR/scripts/coverage_unreachable_dead_code.txt"
EXC=""
EXTRA=()
EXCLUDE_TAGS=(proof-chain)
HAVE_BATCH=0
FLOOR_FILE=""
while [ $# -gt 0 ]; do
    case "$1" in
        --min) MIN="$2"; shift 2 ;;
        --lcov) LCOV="$2"; shift 2 ;;
        --min=*) MIN="${1#*=}"; shift ;;
        --lcov=*) LCOV="${1#*=}"; shift ;;
        --floor-file) FLOOR_FILE="$2"; shift 2 ;;
        --floor-file=*) FLOOR_FILE="${1#*=}"; shift ;;
        --dead-code-exceptions) EXC="$2"; shift 2 ;;
        --dead-code-exceptions=*) EXC="${1#*=}"; shift ;;
        --no-dead-code-exceptions) EXC=""; shift ;;
        --exclude-tags) [ "$2" = proof-chain ] || EXCLUDE_TAGS+=("$2"); shift 2 ;;
        --exclude-tags=*) [ "${1#*=}" = proof-chain ] || EXCLUDE_TAGS+=("${1#*=}"); shift ;;
        --batch-size|--batch-size=*) HAVE_BATCH=1; EXTRA+=("$1"); if [ "$1" = "--batch-size" ]; then EXTRA+=("$2"); shift 2; else shift; fi ;;
        -h|--help)
            echo "usage: check_coverage.sh [--min percent] [--floor-file path] [--lcov path] [--dead-code-exceptions path | --no-dead-code-exceptions] [zci coverage options]"
            exit 0 ;;
        *) EXTRA+=("$1"); shift ;;
    esac
done

if [ -n "$FLOOR_FILE" ]; then
    if [ ! -f "$FLOOR_FILE" ]; then echo "check_coverage: floor file not found: $FLOOR_FILE" >&2; exit 2; fi
    FLOOR_VALUE="$(awk '{ line = $0; sub(/#.*/, "", line); gsub(/^[[:space:]]+/, "", line); gsub(/[[:space:]]+$/, "", line); if (line != "") { print line; exit } }' "$FLOOR_FILE")"
    if ! printf '%s' "$FLOOR_VALUE" | grep -Eq '^[0-9]+$'; then echo "check_coverage: invalid coverage floor in $FLOOR_FILE: '${FLOOR_VALUE}'" >&2; exit 2; fi
    FLOOR_VALUE="$((10#$FLOOR_VALUE))"
    if [ "$FLOOR_VALUE" -gt "$MIN" ]; then MIN="$FLOOR_VALUE"; fi
fi

if [ -z "$EXC" ] && [ -f "$EXC_DEFAULT" ]; then EXC="$EXC_DEFAULT"; fi
HAS_EXC=0
if [ -n "$EXC" ] && [ -s "$EXC" ]; then HAS_EXC=1; fi

if [ -n "${ZURAFFA_CI_PACKAGE:-}" ]; then
    case "$ZURAFFA_CI_PACKAGE" in /*) PACKAGE_DIR="$ZURAFFA_CI_PACKAGE" ;; *) PACKAGE_DIR="$PWD/$ZURAFFA_CI_PACKAGE" ;; esac
    if [ ! -f "$PACKAGE_DIR/pubspec.yaml" ]; then echo "check_coverage: no zuraffa_ci at $PACKAGE_DIR" >&2; exit 2; fi
    COMMAND=(dart run "$PACKAGE_DIR/bin/zci.dart")
else
    . "$ROOT_DIR/scripts/zci_engine.sh"
    zci_engine_guard || exit 2
    COMMAND=(dart pub global run zuraffa_ci:zci)
fi

cd "$ROOT_DIR"
rm -f "$LCOV"
MARKER_DIR="$(dirname "$LCOV")"
MARKER_BASE="$(basename "$LCOV")"
MARKER="$MARKER_DIR/${MARKER_BASE%.info}.head"
mkdir -p "$MARKER_DIR"
rm -f "$MARKER"

write_marker() { git rev-parse HEAD > "$MARKER"; }

run_two_pass() {
    # pass 1: run the suite, produce the unfiltered lcov (floor enforced in pass 2)
    local p1args=(coverage --min 0 --lcov "$LCOV")
    for tag in "${EXCLUDE_TAGS[@]}"; do p1args+=(--exclude-tags "$tag"); done
    [ "$HAVE_BATCH" -eq 1 ] || p1args+=(--batch-size 16)
    if [ "${#EXTRA[@]}" -gt 0 ]; then p1args+=("${EXTRA[@]}"); fi
    echo "[coverage] dead-code exemptions: $EXC (two-pass: produce lcov -> filter -> re-grade at $MIN%)" >&2
    set +e
    "${COMMAND[@]}" "${p1args[@]}"
    local p1=$?
    set -e
    if [ "$p1" -ne 0 ]; then echo "check_coverage: suite pass failed ($p1); refusing to grade an incomplete run" >&2; exit "$p1"; fi
    if [ ! -s "$LCOV" ]; then echo "check_coverage: the engine did not produce a non-empty report at $LCOV" >&2; exit 3; fi
    # validate + filter (loud; nonzero on any invalid entry)
    bash "$ROOT_DIR/scripts/coverage_exception_filter.sh" "$EXC" "$LCOV" "$LCOV.filtered" || exit $?
    if [ ! -s "$LCOV.filtered" ]; then echo "check_coverage: the filtered report is empty" >&2; exit 3; fi
    # pass 2: grade the filtered report at the real floor (no suite re-run; no batch-size/EXTRA — suite-run options)
    set +e
    "${COMMAND[@]}" coverage --min "$MIN" --lcov-input "$LCOV.filtered"
    local p2=$?
    set -e
    if [ "$p2" -ne 0 ]; then exit "$p2"; fi
    write_marker
}

run_single_pass() {
    local args=(coverage --min "$MIN" --lcov "$LCOV")
    for tag in "${EXCLUDE_TAGS[@]}"; do args+=(--exclude-tags "$tag"); done
    [ "$HAVE_BATCH" -eq 1 ] || args+=(--batch-size 16)
    if [ "${#EXTRA[@]}" -gt 0 ]; then args+=("${EXTRA[@]}"); fi
    set +e
    "${COMMAND[@]}" "${args[@]}"
    local st=$?
    set -e
    if [ "$st" -ne 0 ]; then exit "$st"; fi
    if [ ! -s "$LCOV" ]; then echo "check_coverage: the engine did not produce a non-empty report at $LCOV" >&2; exit 3; fi
    write_marker
}

if [ "$HAS_EXC" -eq 1 ]; then run_two_pass; else run_single_pass; fi
