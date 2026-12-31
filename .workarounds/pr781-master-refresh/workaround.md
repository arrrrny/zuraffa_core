---
slug: pr781-master-refresh
status: active
created: "2026-12-31"
reverted_at: ""
severity: high
owner_repo: arrrrny/zuraffa_core
issue_url: "https://github.com/arrrrny/zuraffa_core/issues/708"
issue_number: 708
files:
  - "lib/src/runtime/pipeline/zfa_middlewares.dart:371"
  - "lib/src/durable/store/zfa_store_watches.dart:113"
markers: []
---

# Workaround: PR #781 master-refresh compile drift

## Why

- **Misfire symptom**: The PR #781 release-slice verification failed to compile after merging master.
- **Command that failed**: `dart test test/release/import_cycle_test.dart test/release/public_surface_test.dart test/release/mutation_weights_inventory_test.dart test/release/mutation_scope_inventory_test.dart -j 2`
- **Root cause**: The master refresh left `zfa_middlewares.dart` without direct imports for `ZfaPrincipal` and `ZfaMarketContext`, and left the result watch constructor call using stale private-name syntax `ZfaWatch._` instead of the public constructor.
- **Why blocked now**: The source merge must preserve both master behavior and PR #781's cycle-breaking abstractions before the public-surface and weight gates can be verified.

## What

- `lib/src/runtime/pipeline/zfa_middlewares.dart:371` must import `ZfaPrincipal` and `ZfaMarketContext` directly from their context libraries.
- `lib/src/durable/store/zfa_store_watches.dart:113` must construct `ZfaWatch<T?>` through the public constructor.
- No temporary runtime suppression or gate weakening is applied; these are permanent merge-refresh corrections.
- No inline workaround marker is required because this record covers a merge compile correction, not a runtime fallback or skipped assertion.

## Upstream / Tracking Issue

- **Issue**: https://github.com/arrrrny/zuraffa_core/issues/708
- **Owner repo**: `arrrrny/zuraffa_core`
- **Release / condition to unblock**: The PR #781 branch must compile after the master refresh, pass the scoped release gates, and merge.

## Proper Implementation Plan

1. Restore direct imports for `ZfaPrincipal` and `ZfaMarketContext` in `zfa_middlewares.dart`.
2. Restore public `ZfaWatch<T?>` construction in `zfa_store_watches.dart`.
3. Regenerate `api.txt` and `mutation-weights.txt` from the merged tip.
4. Re-run the PR #781 scoped release suite and API-summary check.
5. Commit and push the merge-refresh corrections, then merge PR #781.

## Exit Criteria

- [x] `zfa_middlewares.dart` and `zfa_store_watches.dart` compile without unresolved or private-symbol errors.
- [x] `test/release/import_cycle_test.dart`, `test/release/public_surface_test.dart`, `test/release/mutation_weights_inventory_test.dart`, and `test/release/mutation_scope_inventory_test.dart` pass.
- [x] `api.txt` matches the current public API.
- [x] `mutation-weights.txt` contains measured rows for every scoped file, including `zfa_store_access.dart` and `zfa_watch.dart`.
- [ ] Issue #708 is closed with verification evidence.
