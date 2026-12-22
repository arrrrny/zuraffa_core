#!/usr/bin/env bash
# install_pub_global.sh - activate a pub-global package, surviving the shared
# pub-cache snapshot race (zuraffa_core#499).
#
# Usage: scripts/install_pub_global.sh <package> [version]
#
# Why: on a host where several agents share one pub cache, two activations of
# the same package compile the same JIT snapshot. The loser's temp file is
# consumed by the winner's rename, so `dart pub global activate` exits 66 with
# `PathNotFoundException ... snapshot.incremental.temp` and `Cannot rename file
# to ...snapshot` even though the step's own last line is `Built <pkg>:<exe>.`.
# The next attempt finds the work done and succeeds, so a bounded retry turns
# a red gate into a green one; a real failure still exits with its own code
# once the budget is spent.
#
# Environment:
#   PUB_GLOBAL_ATTEMPTS            total attempts (default 3)
#   PUB_GLOBAL_RETRY_DELAY_SECONDS  wait between attempts (default 5)
#
# Exit codes: 0 activated, 2 usage, otherwise the last activation's exit code.
set -uo pipefail

package="${1:-}"
version="${2:-}"
if [ -z "$package" ]; then
    echo "usage: install_pub_global.sh <package> [version]" >&2
    exit 2
fi

attempts="${PUB_GLOBAL_ATTEMPTS:-3}"
case "$attempts" in
    '' | *[!0-9]* | 0)
        echo "install_pub_global: PUB_GLOBAL_ATTEMPTS must be a positive integer, got '$attempts'" >&2
        exit 2
        ;;
esac
delay="${PUB_GLOBAL_RETRY_DELAY_SECONDS:-5}"
case "$delay" in
    *[!0-9]*)
        echo "install_pub_global: PUB_GLOBAL_RETRY_DELAY_SECONDS must be a non-negative integer, got '$delay'" >&2
        exit 2
        ;;
esac

args=(pub global activate "$package")
if [ -n "$version" ]; then
    args+=("$version")
fi

attempt=1
while :; do
    dart "${args[@]}"
    code=$?
    if [ "$code" -eq 0 ]; then
        if [ "$attempt" -gt 1 ]; then
            echo "install_pub_global: $package activated on attempt $attempt" >&2
        fi
        exit 0
    fi
    if [ "$attempt" -ge "$attempts" ]; then
        echo "install_pub_global: $package activation failed after $attempts attempts (last exit $code)" >&2
        exit "$code"
    fi
    echo "install_pub_global: attempt $attempt failed (exit $code); retrying in ${delay}s" >&2
    sleep "$delay"
    attempt=$((attempt + 1))
done
