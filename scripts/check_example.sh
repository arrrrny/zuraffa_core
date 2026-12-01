#!/usr/bin/env bash
# check_example.sh — the runnable example must build and run green (ZFC-018).
#
# `example/` is a separate package (its own pubspec) that depends on this
# checkout by path. This gate resolves the example's dependencies, analyzes it,
# runs it, and fails closed unless the program reaches its final assertion line.
# A README that documents an example nobody executes rots silently; this is the
# executable half of the docs deliverable.
#
# Usage:
#   bash scripts/check_example.sh
#
# Exit 0 = the example analyzed and ran to completion.
# Exit 1 = analyze failed, the run failed, or the final line was not printed.
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
EXAMPLE_DIR="$ROOT_DIR/example"
EXPECTED='all example checks passed'

if [ ! -f "$EXAMPLE_DIR/pubspec.yaml" ]; then
    echo "check_example: FAIL — no example/pubspec.yaml under $ROOT_DIR." >&2
    exit 1
fi

cd "$EXAMPLE_DIR"

echo "check_example: resolving example dependencies"
if ! dart pub get; then
    echo "check_example: FAIL — dart pub get failed in example/." >&2
    exit 1
fi

echo "check_example: analyzing example"
if ! dart analyze --fatal-infos; then
    echo "check_example: FAIL — the example is not analyze-clean." >&2
    exit 1
fi

echo "check_example: running example"
OUTPUT="$(dart run 2>&1)" || {
    printf '%s\n' "$OUTPUT" >&2
    echo "check_example: FAIL — the example exited non-zero." >&2
    exit 1
}
printf '%s\n' "$OUTPUT"

if ! printf '%s\n' "$OUTPUT" | grep -qx "$EXPECTED"; then
    echo "check_example: FAIL — the example never printed '$EXPECTED'." >&2
    exit 1
fi

echo "check_example: pass — the example built, ran, and asserted green"
exit 0
