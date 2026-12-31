---
slug: coverage-anchor-drift
status: active
created: "2026-12-31"
reverted_at: ""
severity: high
owner_repo: arrrrny/zuraffa_core
issue_url: "https://github.com/arrrrny/zuraffa_core/issues/860"
issue_number: 860
files:
  - scripts/coverage_unreachable_dead_code.txt
markers: []
---

# Workaround: coverage-exceptions stale line anchor (persistent_store_adapter.dart:358 → 359; #846 set 370, later drift → 359)

## Why

- **Misfire symptom**: The CI coverage job on PR #849 (run 52976657532, job 164025472939) exits 12: `coverage-exceptions: anchor 'controller.addError(error,' not found at lib/src/persistence/persistent_store_adapter.dart:358 (line drift or wrong entry)`.
- **Command that failed**: `scripts/check_coverage.sh` → `scripts/coverage_exception_filter.sh` (the coverage job of `.github/workflows/ci.yaml`).
- **Root cause**: Commit `767513c` ("fix(store): map folded batch failures to StorageFailure in the persistent adapter (#671)") added a 12-line hunk around line 309 of `lib/src/persistence/persistent_store_adapter.dart`, shifting the `watch()` listener addError line from 358 to 370. The exceptions entry (and its prose reference) still recorded 358, so the gate's anchor check aborted before the floor grade. Pre-existing on the branch (arrives via master), masked at 58ac217 by the separate test-load breakage, revealed by e619e11 once that was fixed. Commits 335e8eb/529cfb8 later removed ~11 lines above the listener, so the real line is 359 on current master; #846's re-anchor to 370 was itself stale by the time #860 landed, and #860 re-anchors to the measured 359.
- **Why blocked now**: The coverage gate must not fail on a stale line number while the exception itself is valid and the suite is green.

## What

- Re-anchored `scripts/coverage_unreachable_dead_code.txt:42` (entry) and :21 (prose) to the measured line `:359` (#846 had set `:370`; the real line moved to 359 after 335e8eb/529cfb8). The exception is unchanged and still valid (same dead line, same reason).
- No runtime workaround remains: this is a metadata re-anchor, with no temporary shim, allowlist weakening, or silenced assertion.

## Upstream / Tracking Issue

- **Issue**: https://github.com/arrrrny/zuraffa_core/issues/860
- **Owner repo**: `arrrrny/zuraffa_core`
- **Release / condition to unblock**: The issue closes once the coverage gate is green on the PR head (anchor validates; filtered lcov grades at 100%).

## Proper Implementation Plan

1. None required for this entry — the re-anchor is the correct fix for a stale line reference; there is no pending upstream change to the dead code.
2. If `persistent_store_adapter.dart` is edited below line 359, re-run the anchor check (`scripts/coverage_exception_filter.sh`) and update the recorded line so the entry never drifts.

## Exit Criteria

- [x] Anchor `'controller.addError(error,'` resolves at the recorded line 359 (all 14 entries re-validated with the real `scripts/coverage_exception_filter.sh` — exit 0, 14 EXEMPT).
- [ ] Coverage job green on the PR head (filtered lcov grades at the 100% floor after the anchor check passes).
- [x] Zero `WORKAROUND(coverage-anchor-drift)` markers remain; no code workaround marker is required (metadata correction, not a code workaround — per the pr779 precedent).