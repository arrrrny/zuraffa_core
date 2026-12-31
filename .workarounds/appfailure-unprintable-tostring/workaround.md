---
slug: appfailure-unprintable-tostring
status: active
created: "2026-12-31"
reverted_at: ""
severity: high
owner_repo: arrrrny/zuraffa_core
issue_url: "https://github.com/arrrrny/zuraffa_core/issues/868"
issue_number: 868
files:
  - lib/src/durable/store/zfa_store_batch.dart
markers:
  - lib/src/durable/store/zfa_store_batch.dart:_normalizeFailure (fallback catch)
---

# Workaround: batch boundary throws instead of answering a typed failure when the callback's error cannot be printed

## Why

- **Misfire symptom**: CI on PR #869 (run 53029785018, jobs `coverage` and
  `dart_gate (reusable-dart) / test`) fails on
  `test/unit/store/in_memory_zfa_store_test.dart` —
  "InMemoryZfaStore — adapter operations batch answers a StorageFailure when
  the callback throws an unprintable error". The batch rejects with an
  unhandled `Bad state: unprintable` instead of a `StorageFailure`.
- **Command that failed**: `dart test test/unit/store/in_memory_zfa_store_test.dart`
  (single test), and `./scripts/local_ci.sh` (full CI Gate run 53029785018).
- **Root cause**: `ZfaStoreBatch._runResult` (lib/src/durable/store/zfa_store_batch.dart)
  folds a callback throw via `AppFailure.from(error, stackTrace)`. The generated
  `AppFailure.from` builds the message from `error.toString()`; the test's
  `_UnprintableError.toString()` throws `StateError('unprintable')`, so the
  normalization itself throws and the raw throw escapes the `on Object catch`
  instead of being folded into an `Err`. The boundary contract ("answers a
  typed failure, never a throw") is violated for unprintable errors.
- **Why blocked now**: The generated `app_failure.zorphy.dart` `AppFailure.from`
  is zorphy boilerplate and must not be hand-edited; the crash is in that
  generated normalizer. The hand-written batch boundary is the correct place to
  guarantee the contract without touching generated code.

## What

- Added `_normalizeFailure(Object error, StackTrace stackTrace)` in
  `lib/src/durable/store/zfa_store_batch.dart` and routed the non-`AppFailure`
  branch of `_runResult`'s catch through it. It calls `AppFailure.from` inside
  a guarded `on Object catch` and, when that normalization throws (unprintable
  error), answers a generic `UnexpectedFailure.fromTrusted` instead of letting
  the throw escape. Printable errors still go through `AppFailure.from` unchanged,
  so no existing behavior moves.
- The in-memory adapter already maps any non-`BoundaryViolationFailure` `Err` to
  a `StorageFailure` with code `store.batch.failed`
  (lib/src/durable/store/in_memory_zfa_store.dart:355-366), so the test's
  expected code/type now holds.
- No test file changed: the failing test reflects maintainer intent (expects a
  typed failure, never a throw); the production boundary was the defect.
- This is a local guard around the generated normalizer, not the proper fix —
  the proper fix is making `AppFailure.from` (or its archetype/generator)
  tolerant of an unprintable error, tracked upstream in #868.

## Upstream / Tracking Issue

- **Issue**: https://github.com/arrrrny/zuraffa_core/issues/868 (open, filed per
  the repo misfire rule; reproduces deterministically on master, 1 failed /
  61 passed in the file, 4483 passed / 1 failed in full local CI).
- **Owner repo**: `arrrrny/zuraffa_core`
- **Release / condition to unblock**: #868 closes when `AppFailure.from` stops
  propagating a throwing `toString()` (fixed in the generated normalizer or
  regenerated from a tolerant archetype), and this guard can be replaced by the
  fix in that location.

## Proper Implementation Plan

1. When #868 lands, move the normalization tolerance into `AppFailure.from`
   (catch the unprintable `toString()` there or pass a safe message), so the
   boundary does not need a call-site guard.
2. Delete `_normalizeFailure`'s fallback and inline the direct
   `AppFailure.from(error, stackTrace)` call in `_runResult`, removing the
   `WORKAROUND(appfailure-unprintable-tostring)` marker.
3. Re-run `dart test test/unit/store/in_memory_zfa_store_test.dart` and
   `./scripts/local_ci.sh` to confirm green with the guard gone.

## Exit Criteria

- [x] Failing test green: `dart test test/unit/store/in_memory_zfa_store_test.dart`
  passes (fix verified locally before commit).
- [ ] Upstream #868 resolved with the proper fix in `AppFailure.from`; then
  remove this guard, its `WORKAROUND` marker, and this folder
  (`/skill:workaround-whole appfailure-unprintable-tostring`).
- [ ] Full `./scripts/local_ci.sh` green on the PR head with the guard in place.