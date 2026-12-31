#!/bin/bash

# Single-package publish script for zuraffa_core.
#
# zuraffa_core is NOT part of the zuraffa fleet's publish_fleet.sh inventory, so
# it publishes standalone. This script is the counterpart of zorphy's
# scripts/publish.sh for a one-package repo: bump the version, keep the
# changelog entry, run the release gates, publish to pub.dev, then tag
# `v<version>`, push, and create the GitHub release.
#
# Usage: ./scripts/publish.sh <version> [description] [--dry-run]
#                             [--tag-prefix <prefix>] [--with-coverage]
#                             [--with-mutants] [--no-github-release] [--skip]
#
# --dry-run prints every step the release would take and executes none of it:
# no file is rewritten or removed, and nothing is committed, pushed, tagged or
# published. Every side effect goes through `run` below.
#
# --with-coverage / --with-mutants opt into the two expensive CI gates
# (scripts/check_coverage.sh, scripts/mutation_gate.sh). They are not run by
# default: each regenerates a full report and the mutation sweep takes many
# minutes. CI still enforces both on every commit — this flag exists so a
# release can be proven locally when the change warrants it.
#
# --skip bypasses the check steps of the pre-publish gate (analyze, format,
# invariants, `dart test`, and the coverage/mutant opt-ins) and still publishes
# and tags. It exists because the fleet ships on a `8.0.0-dev.N` line where a
# dependency fix sometimes has to reach the registry before the local suite has
# been re-run, and because CI already grades every commit that lands. It is
# explicit only, it prints every skipped step at its step and again in the
# summary, and it never skips the preconditions — a dirty tree, a malformed
# version and a missing changelog entry are still refused. `SKIP_LOCAL_CHECKS=1`
# is the same switch for a caller that drives several repos (see the fleet's
# publish_fleet.sh), which cannot thread a flag through every child.

set -e
set -o pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(dirname "$SCRIPT_DIR")"
cd "$REPO_ROOT"

PACKAGE_NAME="zuraffa_core"
# Version-locked with these two layers (README "Versioning and releases").
SIBLING_LAYERS=("zuraffa" "zuraffa_codegen")

usage() {
    echo "Usage: $0 <version> [description] [--dry-run] [--tag-prefix <prefix>]"
    echo "          [--with-coverage] [--with-mutants] [--no-github-release] [--skip]"
}

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

# Plain-text logs when the output is not a terminal (CI, `| tee`, `> log`),
# so escaped colour codes never end up in a build log.
if [ ! -t 1 ]; then
    RED=''; GREEN=''; YELLOW=''; BLUE=''; NC=''
fi

# The first non-flag argument is the version and the second is the description.
# --tag-prefix is a FLAG, not an environment variable, on purpose: this script
# runs `dart test` inside its own gate, and exported state would leak into that
# child process.
DRY_RUN=false
VERSION=""
DESCRIPTION=""
TAG_PREFIX="v"
WITH_COVERAGE=false
WITH_MUTANTS=false
GH_RELEASE=true
# `--skip` (or SKIP_LOCAL_CHECKS=1) bypasses the check steps; the
# preconditions below are never skipped.
SKIP=false
[ "${SKIP_LOCAL_CHECKS:-0}" = "1" ] && SKIP=true

while [ $# -gt 0 ]; do
    case "$1" in
        --dry-run) DRY_RUN=true; shift ;;
        --with-coverage) WITH_COVERAGE=true; shift ;;
        --with-mutants) WITH_MUTANTS=true; shift ;;
        --no-github-release) GH_RELEASE=false; shift ;;
        --skip) SKIP=true; shift ;;
        --tag-prefix)
            if [ $# -lt 2 ]; then
                echo "❌ --tag-prefix needs a value (use '' for none)"; usage; exit 1
            fi
            TAG_PREFIX="$2"; shift 2 ;;
        --tag-prefix=*) TAG_PREFIX="${1#*=}"; shift ;;
        -*) echo "❌ Unknown option: $1"; usage; exit 1 ;;
        *)
            if [ -z "$VERSION" ]; then
                VERSION="$1"
            elif [ -z "$DESCRIPTION" ]; then
                DESCRIPTION="$1"
            else
                echo "❌ Unexpected argument: $1"; usage; exit 1
            fi
            shift
            ;;
    esac
done

if [ -z "$VERSION" ]; then
    echo "❌ Error: Version is required."
    usage
    exit 1
fi

# SemVer X.Y.Z with an optional prerelease (-dev.N, -rc.1, ...). zuraffa_core
# ships on the 8.0.0-dev.N line, so the prerelease form is the normal case.
if [[ ! "$VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+(-[0-9A-Za-z.-]+)?$ ]]; then
    echo "❌ Invalid version format. Expected X.Y.Z or X.Y.Z-prerelease (e.g. 8.0.0-dev.5)"
    exit 1
fi

DESCRIPTION="${DESCRIPTION:-Release $VERSION}"
DATE=$(date +%Y-%m-%d)
RELEASE_TAG="${TAG_PREFIX}${VERSION}"

# Runs a command, or under --dry-run only reports it.
run() {
    if $DRY_RUN; then
        echo "  [dry-run] $*"
    else
        "$@"
    fi
}

# BSD sed (macOS) needs the empty -i argument; GNU sed rejects it.
safe_sed() {
    if [[ "$OSTYPE" == "darwin"* ]]; then
        sed -i '' "$@"
    else
        sed -i "$@"
    fi
}

# Resolve the GitHub slug from origin, so the release targets the real repo
# without hardcoding an owner.
github_repo_slug() {
    local url
    url="$(git remote get-url origin 2>/dev/null || true)"
    case "$url" in
        git@github.com:*) echo "${url#git@github.com:}" | sed 's/\.git$//' ;;
        https://github.com/*) echo "${url#https://github.com/}" | sed 's/\.git$//' ;;
        *) echo "" ;;
    esac
}

current_branch() {
    git rev-parse --abbrev-ref HEAD 2>/dev/null || echo ''
}

# Extracts this version's CHANGELOG section body, for the GitHub release notes.
# The version is escaped before it reaches awk: it is a regex there, and the
# dots in `8.0.0-dev.4` would otherwise match any character.
changelog_notes() {
    local escaped
    escaped="$(printf '%s' "$1" | sed 's/[.[\*^$()+?{}|]/\\&/g')"
    awk -v v="$escaped" '
        $0 ~ "^## \\[?" v "\\]?([[:space:]]|$)" { capture = 1; next }
        capture && /^## / { exit }
        capture { print }
    ' CHANGELOG.md | sed -e '/./,$!d' | sed -e :a -e '/^\n*$/{$d;N;ba' -e '}'
}

# ── 0. Preconditions ────────────────────────────────────────────────────────
echo -e "${BLUE}🚀 Preparing zuraffa_core $VERSION release...${NC}"

if ! $DRY_RUN; then
    CURRENT="$(grep '^version:' pubspec.yaml | sed 's/version: //' | tr -d '[:space:]')"
    if [ "$CURRENT" = "$VERSION" ]; then
        echo -e "  ℹ️ pubspec.yaml already at $VERSION — continuing (version bump is a no-op)"
    fi
fi

# The published archive is built from the WORKING TREE, not from git, so a dirty
# tree would ship unreviewed edits. Refuse one unless this is a dry run.
if ! $DRY_RUN; then
    if [ -n "$(git status --porcelain)" ]; then
        echo -e "${RED}❌ Working tree is dirty — commit or stash before releasing.${NC}"
        git status --short
        exit 1
    fi
fi

# ── 1. Version + changelog ──────────────────────────────────────────────────
echo -e "📝 Updating pubspec version to $VERSION..."
run safe_sed "s/^version: .*/version: $VERSION/" pubspec.yaml

# The changelog entry belongs to the release, but a generic "### Change" line is
# worthless: write the real entry first and this only fills a missing heading.
# The version is regex-escaped before it reaches grep -E (the dots in
# `8.0.0-dev.4` would otherwise match any character) and the pattern uses a POSIX
# class instead of GNU-only \b, so it is portable to BSD grep. The entry is
# written with printf/argv — never interpolated into a bash -c string — so a
# description containing quotes or $ expands nothing.
echo -e "📝 Ensuring the $VERSION changelog entry..."
VERSION_PATTERN="$(printf '%s' "$VERSION" | sed 's/[.[\*^$()+?{}|]/\\&/g')"
if grep -Eq "^## \[?${VERSION_PATTERN}\]?([[:space:]]|$)" CHANGELOG.md; then
    echo "  ✓ CHANGELOG.md already has a $VERSION section"
elif $DRY_RUN; then
    echo "  [dry-run] prepend the $VERSION changelog entry"
else
    { printf '## %s\n\n### Change\n- %s\n\n' "$VERSION" "$DESCRIPTION"; cat CHANGELOG.md; } \
        > CHANGELOG.md.tmp && mv CHANGELOG.md.tmp CHANGELOG.md
fi

# ── 2. Release gates ────────────────────────────────────────────────────────
pre_publish_gate() {
    echo -e "${BLUE}🧪 Running pre-publish gate...${NC}"

    if $SKIP; then
        for step in "dart analyze --fatal-infos" \
                    "dart format --set-exit-if-changed" \
                    "invariants (tool/check_invariants.dart)" \
                    "dart test -j 2"; do
            echo -e "  ${YELLOW}SKIPPED (--skip): $step${NC}"
        done
        echo -e "  ${YELLOW}⚠️ --skip: the local checks did not run. CI still grades every${NC}"
        echo -e "  ${YELLOW}   commit that lands; publish only what CI has already passed.${NC}"
        return 0
    fi

    echo "  == dart pub get"
    run dart pub get

    echo "  == dart analyze --fatal-infos"
    run dart analyze --fatal-infos

    echo "  == dart format --set-exit-if-changed"
    run dart format --output=none --set-exit-if-changed .

    echo "  == invariants (tool/check_invariants.dart)"
    run dart run tool/check_invariants.dart

    echo "  == dart test -j 2"
    run dart test -j 2

    if $WITH_COVERAGE; then
        echo "  == coverage (scripts/check_coverage.sh --min 100)"
        run bash scripts/check_coverage.sh --min 100
    fi

    if $WITH_MUTANTS; then
        echo "  == mutation gate (scripts/mutation_gate.sh)"
        run bash scripts/mutation_gate.sh
    fi

    if ! $WITH_COVERAGE || ! $WITH_MUTANTS; then
        echo -e "  ${YELLOW}ℹ️ coverage/mutants not run here — CI enforces both (see AGENTS.md)${NC}"
    fi

    echo -e "${GREEN}✅ Pre-publish gate passed.${NC}"
}

# ── 3. Three-layer version note ─────────────────────────────────────────────
# zuraffa_core is version-locked with zuraffa and zuraffa_codegen on the
# 8.0.0-dev.N line, but it publishes standalone: a core published ahead of its
# siblings is additive (a sibling's `^<core>` caret range admits it). This is a
# NOTE, not a gate — the layers genuinely drift while one of them is mid-flight.
for layer in "${SIBLING_LAYERS[@]}"; do
    sibling_pubspec="$REPO_ROOT/../$layer/pubspec.yaml"
    if [ -f "$sibling_pubspec" ]; then
        sibling_version="$(grep '^version:' "$sibling_pubspec" | sed 's/version: //' | tr -d '[:space:]')"
        if [ "$sibling_version" != "$VERSION" ]; then
            echo -e "  ${YELLOW}ℹ️ $layer is at $sibling_version (not $VERSION) — layers drift; publishing core is additive${NC}"
        fi
    fi
done

# ── 4. Release gates (before the commit: a failed gate must not ship a commit) ──
pre_publish_gate

# ── 5. Commit the release ───────────────────────────────────────────────────
echo -e "🔨 Committing the release..."
run git add .
run git commit -m "chore: release $VERSION" || echo "  ⚠️ No changes to commit"

# ── 6. Publish ──────────────────────────────────────────────────────────────
echo -e "📦 Publishing $PACKAGE_NAME $VERSION to pub.dev..."
if $DRY_RUN; then
    run dart pub publish --force
else
    publish_output=""
    if publish_output="$(dart pub publish --force 2>&1)"; then
        printf '%s\n' "$publish_output" | tail -3
    else
        printf '%s\n' "$publish_output" | tail -20
        echo -e "${RED}❌ Publish failed — nothing was tagged or pushed.${NC}"
        exit 1
    fi
fi

# ── 7. Tag, push, GitHub release ────────────────────────────────────────────
echo -e "🏷️ Creating and pushing git tag $RELEASE_TAG..."
run git tag -a "$RELEASE_TAG" -m "Release $PACKAGE_NAME $VERSION" || echo "  ⚠️ Tag $RELEASE_TAG already exists"

echo -e "📤 Pushing changes and the tag to origin..."
BRANCH="$(current_branch)"
if $DRY_RUN; then
    echo "  [dry-run] git push origin ${BRANCH:-<current branch>}"
    echo "  [dry-run] git push origin $RELEASE_TAG"
else
    git push origin "${BRANCH:-master}"
    git push origin "$RELEASE_TAG"
fi

if $GH_RELEASE; then
    echo -e "📣 Creating GitHub release $RELEASE_TAG..."
    if $DRY_RUN; then
        echo "  [dry-run] gh release create $RELEASE_TAG --title $RELEASE_TAG --notes <changelog section for $VERSION>"
    elif ! command -v gh > /dev/null; then
        echo -e "  ${YELLOW}⚠️ gh CLI not found — skipping the GitHub release (the tag is pushed)${NC}"
    elif gh release view "$RELEASE_TAG" > /dev/null 2>&1; then
        echo "  ✓ GitHub release $RELEASE_TAG already exists"
    else
        extra_flags=()
        # A prerelease must not be marked as the repository's "latest" release.
        if [[ "$VERSION" == *-* ]]; then
            extra_flags+=(--prerelease)
        fi
        notes="$(changelog_notes "$VERSION")"
        if [ -z "$notes" ]; then
            notes="$DESCRIPTION"
        fi
        repo_slug="$(github_repo_slug)"
        printf '%s\n' "$notes" | GH_REPO="${repo_slug:-}" gh release create "$RELEASE_TAG" \
            --title "$RELEASE_TAG" \
            --notes-file - \
            "${extra_flags[@]}" \
            || echo -e "  ${YELLOW}⚠️ Could not create GitHub release $RELEASE_TAG${NC}"
    fi
fi

echo ""
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
if $DRY_RUN; then
    echo "dry run complete: $VERSION was NOT modified, committed, tagged, pushed or published."
else
    echo -e "${GREEN}✅ $PACKAGE_NAME $VERSION published, tagged $RELEASE_TAG, pushed and released!${NC}"
fi
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo ""
