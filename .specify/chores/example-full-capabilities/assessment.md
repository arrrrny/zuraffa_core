# Chore Assessment: Demonstrate the full public surface in the runnable example

- **Slug**: example-full-capabilities
- **Created**: 2026-12-13
- **Source**: pasted text (user request)
- **Verdict**: in scope
- **Size**: large

## Report (verbatim or summarized)

User request:

> enhance the example/bin/zuraffa_core_example.dart to demonstrate all capabilities of the package with all the new features merged after via /skill:chore-whole on a tmp clone and open a PR

The phrase "all the new features merged after" has no explicit reference
point. This assessment reads it together with "all capabilities of the
package" and scopes the chore as: **every public symbol exported by
`lib/zuraffa_core.dart`, `lib/durable.dart`, `lib/runtime.dart` and
`lib/testing.dart` is demonstrated at least once**, with emphasis on the
features merged since the example was last comprehensively updated. That is a
superset of any narrower reading, so it cannot under-deliver.

## Summary

The runnable example is the executable half of the kernel's documentation, and
it currently covers roughly two thirds of the public surface. About **100
exported declarations** never appear in it, and `example/README.md` still
documents types that no longer exist (`LoopbackZfaLink`, `ZfaReaction`). This is
a chore: it adds no user-facing capability and fixes no defect; it realigns an
example and its documentation with the surface the package already ships.

## Constitution Check

`.specify/memory/constitution.md` is still the unmodified template (placeholder
principles), so it adds no constraints. The repository rules in `AGENTS.md` do
apply and bound the work:

- **Public surface is an allowlist** — the chore only *consumes* the exported
  surface; it must not add exports or touch `lib/`.
- **Typed failures only** — new example fakes and handlers return
  `Result`/`AppFailure`, never raw throws across a boundary.
- **No new dependency** — `example/pubspec.yaml` keeps its current
  dependencies; everything is exercised with in-file fakes.
- **Zero `StringBuffer` / no runtime code emission** — not relevant: the
  example emits no Dart.
- **No `Impl` suffix, no numeration in type names** — new example-only helper
  classes are named for their role.
- **`dart analyze --fatal-infos` clean, format clean, example runs green** —
  enforced by `scripts/check_example.sh`, which is the CI gate for this path.

No principle is violated by the proposed approach.

## Affected Paths

- `example/bin/zuraffa_core_example.dart` — the tour itself; new sections for
  every undemonstrated capability group, plus the `main()` call list.
- `example/README.md` — the section table is stale and incomplete; it must
  describe the new sections and stop naming removed types.
- `example/lib/*.dart` — only if an existing `Product` / `LoadPriceIntent`
  archetype cannot stand in for a capability. Preferred: reuse them, so no
  Zorphy regeneration is needed.
- `.specify/chores/example-full-capabilities/` — this assessment and the
  implementation record.

Undemonstrated public groups (inventory from the three barrels):

- **Runtime**: `ZfaPool`, `ZfaTaskRetryPolicy`, `ZfaCostLedger`, `ZfaClock` /
  `ZfaSystemClock`, `ZfaContextAbortedException`, `ZfaPresenter`,
  `ZfaDescriptorPrincipalKey`, `AppFailureClassification`, `NetworkFailureReason`,
  `ZfaFailureClassifier` family, `ZfaLink` / `IsolateZfaLink` / `SocketZfaLink`,
  `DedupeMiddleware`, reaction retry/hop/dead-letter types, route
  (`ZfaNavigationPort`, `ZfaRouteGuard`, `ZfaRouteParams`, `ZfaRouteState`),
  services (`SchedulerService`, `KeyValueStore`, `IdempotencyOwnerService`,
  `ZfaCancellation`), `AsyncSliceWire`, `ZfaReplayDeclaringIntent`, and the
  `ZfaDurableTask` / `ZfaPhase` / `ZfaRoute` annotations.
- **Durable**: idempotency store, `ZfaModule` + `ZfaBootstrapBuilder`, WAL
  reaction dead letter, store index/query-plan/watch/batch/mutation types,
  sync drain policy / transport / worker / outbox internals, task runner /
  phases / checkpoint / memo / task storage, `JsonlJournalStorage` and journal
  storage types.
- **Testing**: `MockScenarioPolicy`.

## Proposed Approach

**Preferred**: extend `example/bin/zuraffa_core_example.dart` in place, keeping
its existing style (one numbered section per capability group, each ending in
`_check(...)` assertions, printed under `== Group ==`). Add a new numbered
section per group listed above, wire each into `main()`, and grow the shared
fixtures at the top of the file only where a group needs one (for example an
in-memory `ZfaSyncTransport`, a task phase set, or a route guard). Reuse
`Product` and `LoadPriceIntent` everywhere; do not add Zorphy archetypes unless
a capability demands one. Then rewrite the README table so every section it
claims is both present and asserted.

Rationale for doing it in one PR: the example is a single executable; splitting
it into one PR per group would create a long merge queue for one file and leave
the README half-true between merges.

**Alternatives**:
- Split into several PRs by domain (runtime / durable / testing). Trade-off:
  smaller reviews, but the README cannot be truthful until the last one lands,
  and every PR touches the same file.
- Add a second example binary for durable-only capabilities. Trade-off: less
  merge pressure, but two entry points where the package promises one
  runnable tour.

**Paths likely to change**:
- `example/bin/zuraffa_core_example.dart`
- `example/README.md`

**Verification to run**:
- `bash scripts/check_example.sh` (resolves deps, `dart analyze --fatal-infos`,
  runs the example, and requires the final `all example checks passed` line).
- `dart format --output=none --set-exit-if-changed example/bin/zuraffa_core_example.dart`
  from the repository root.

## Risks & Considerations

- **Runtime-bound links**: `SocketZfaLink` and `IsolateZfaLink` need a socket
  server / isolate. If either cannot run single-process in the example, it is
  constructed and exercised as far as is safe and the README records the
  platform reason; the rest of `ZfaLink` is proven through the in-memory link.
- **Task runner and sync worker** are the most stateful surfaces; a careless
  fake can make the example flaky. Prefer deterministic in-memory storage and
  `ZfaVirtualClock`.
- **Example length**: the file roughly doubles. Keep sections small and
  assertion-driven so it stays a readable tour.
- **No kernel change**: if a capability turns out to be unusable from outside
  the package, that is a finding to report, not a reason to edit `lib/`.

## Open Questions

- [NEEDS CLARIFICATION: "merged after" reference point] — no explicit baseline
  was given; the scope above (every exported symbol) covers any baseline.
