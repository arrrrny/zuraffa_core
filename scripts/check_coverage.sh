#!/usr/bin/env bash
# check_coverage.sh — the 100% line-coverage gate, through `zuraffa_ci`.
#
# The gate itself lives in `zuraffa_ci` (`zci coverage`): one published
# implementation, a one-line adapter per repository. This file keeps this
# repository's call site unchanged — `bash scripts/check_coverage.sh --min 100` —
# and passes the flags through.
#
# What the engine does, i.e. what used to be ~120 lines here:
#
#   * it runs the suite with coverage collection and formats the report to lcov;
#   * it measures ONLY this package's own `lib/` — the lcov also carries every
#     transitive dependency (pub-cache) and the test files themselves, and
#     summing those measures nothing;
#   * it closes the completeness hole: `dart test --coverage` records only the
#     files that were COMPILED, so a lib source no test imports is absent from
#     the report and would pass vacuously. A throwaway bootstrap test importing
#     every non-generated, non-`part of` lib source joins the same run. It lives
#     in a temp directory, never in this checkout — and the tree is
#     byte-identical afterwards;
#   * it names every uncovered line, and treats a red suite as no verdict at all.
#
# The one exemption this repository needs is the engine's default: zorphy's
# generator-input `$`-archetypes are build-time vocabulary whose hand-written
# bodies never execute (zuraffa_core#94). Every exempted line is printed, and any
# other uncovered line still fails the gate.
#
# Usage:
#   bash scripts/check_coverage.sh [--min <percent>] [--lcov <path>]
#
# `--min` defaults to 100 (the ZFC-017 contract). `--lcov` defaults to
# `coverage/lcov.info` at the repository root, which is where this repository's
# gate has always written it.
#
# Exit codes: 0 pass (or nothing to cover yet), 1 below --min, 2 usage, 3 the
# suite itself failed red. Exit 3 was 1 here; either way the gate is not green.
#
# Where the engine comes from, in order:
#   1. $ZURAFFA_CI_PACKAGE        — an explicit checkout
#   2. a sibling ../zuraffa_ci    — the usual development layout
#   3. the published package      — `dart pub global activate` once, then run
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CI_VERSION="${ZURAFFA_CI_VERSION:-^0.5.0}"

MIN=100
LCOV="coverage/lcov.info"
while [ $# -gt 0 ]; do
    case "$1" in
        --min) MIN="$2"; shift 2 ;;
        --lcov) LCOV="$2"; shift 2 ;;
        -h|--help) sed -n '2,41p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
        *) echo "check_coverage: unknown argument: $1" >&2; exit 2 ;;
    esac
done

command -v dart >/dev/null 2>&1 || { echo "check_coverage: dart is required" >&2; exit 2; }

args=(coverage --min "$MIN" --lcov "$LCOV")

PACKAGE_DIR=""
if [ -n "${ZURAFFA_CI_PACKAGE:-}" ]; then
    PACKAGE_DIR="$ZURAFFA_CI_PACKAGE"
elif [ -f "$ROOT_DIR/../zuraffa_ci/pubspec.yaml" ]; then
    PACKAGE_DIR="$ROOT_DIR/../zuraffa_ci"
fi

if [ -n "$PACKAGE_DIR" ]; then
    if [ ! -f "$PACKAGE_DIR/pubspec.yaml" ]; then
        echo "check_coverage: no zuraffa_ci at $PACKAGE_DIR" >&2
        echo "check_coverage: unset ZURAFFA_CI_PACKAGE or point it at a checkout" >&2
        exit 2
    fi
    cd "$PACKAGE_DIR"
    # Name the revision being run. The ceiling keeps `git rev-parse` inside the
    # package: without it a package that is not its own checkout reports the
    # consumer's HEAD.
    echo "check_coverage: zuraffa_ci $(GIT_CEILING_DIRECTORIES="$PWD/.." git rev-parse --short HEAD 2>/dev/null || echo unknown)" >&2
    # `zci coverage` measures the package it is STARTED in, so run from the
    # consumer root. The sibling's entrypoint is addressed by path: its own
    # package config resolves there, while `dart run zuraffa_ci:zci` would
    # resolve from this package, which does not depend on zuraffa_ci.
    cd "$ROOT_DIR"
    exec dart run "$PACKAGE_DIR/bin/zci.dart" "${args[@]}"
fi

activated="$(dart pub global list 2>/dev/null | awk '$1=="zuraffa_ci"{print $2; exit}')"
if [ -z "$activated" ]; then
    echo "check_coverage: activating zuraffa_ci $CI_VERSION" >&2
    dart pub global activate zuraffa_ci "$CI_VERSION"
fi

cd "$ROOT_DIR"
exec dart pub global run zuraffa_ci:zci "${args[@]}"
