# PR #774 cursor conflict-resolution workaround

## Why

Resolving the PR `#774` master merge in `InMemoryOutboxStorage` surfaced stale negative-control assertions in `test/durable/sync/zfa_sync_worker_test.dart`. The storage now implements `ZfaOutboxPerEntityTypeCursors`, so worker cursor setup and assertions must use `saveCursorFor('Doc', ...)` / `loadCursorFor('Doc')`, not legacy root `saveCursor()` / `loadCursor()`.

Tracking issue: https://github.com/arrrrny/zuraffa_core/issues/819

## What

- Update the four cursor negative-control tests to seed and verify the `Doc` entity-type cursor through the per-entity capability.
- Preserve the worker cursor advancement/clear behavior; no production workaround is introduced.
- No runtime source workaround marker is required because this is a contract-test alignment.

## Proper implementation plan

- Retain profile-handle caching and per-profile/per-entity cursor maps in `InMemoryOutboxStorage` together.
- Keep the legacy root cursor methods for the legacy backend fallback contract.
- Run both scoped sync outbox test files and all issue-677 isolation assertions.

## Exit criteria

- [x] The four previously failing worker cursor tests pass with per-entity cursor assertions.
- [x] `test/durable/sync/zfa_sync_outbox_test.dart` remains green.
- [x] Both scoped sync test files pass 142 tests together.
- [ ] PR #774 merges without force-push or branch integrity loss.
