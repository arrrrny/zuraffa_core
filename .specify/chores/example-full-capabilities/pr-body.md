## Summary

The runnable example now exercises **every** public declaration exported by
`lib/zuraffa_core.dart`, `lib/durable.dart`, `lib/runtime.dart` and
`lib/testing.dart` at least once, and the example README describes the sections
that actually run.

Before this change an inventory of the three barrels against
`example/bin/zuraffa_core_example.dart` found **100 exported declarations never
demonstrated**; after it, **0**.

## Changes

| File | Change | Notes |
|------|--------|-------|
| `example/bin/zuraffa_core_example.dart` | modified | 12 new assertion-driven sections plus extended links/proof coverage |
| `example/README.md` | modified | 30-row section table matching the executable tour; stale type names removed |
| `.specify/chores/example-full-capabilities/` | added | Assessment, issue record, implementation report |

New sections cover: runtime extras (`ZfaPool`, `ZfaCostLedger`,
`ZfaTaskRetryPolicy`, clocks), failure classification, presentation/routes/
annotations (`ZfaPresenter`, `ZfaNavigationPort`, `ZfaRouteGuard`,
`ZfaRoute`, `ZfaDurableTask`, `ZfaPhase`), services and `DedupeMiddleware`,
reaction retry/hops and dead letters (in-memory + WAL), store plans/indexes/
watches/batches, idempotency, `ZfaModule` lifecycle, the durable task runner
(phases, checkpoints, memo, `ZfaDurableUseCase`), sync outbox/worker/transport,
JSONL WAL storage and `ZfaIntentRegistry`, and `MockScenarioPolicy`.

## Verification

- `bash scripts/check_example.sh` → **pass** (deps resolve, `dart analyze --fatal-infos` clean, example runs to `all example checks passed`)
- `dart format --output=none --set-exit-if-changed example/bin/zuraffa_core_example.dart` → **0 changed**
- Public-declaration inventory script → **0 missing** (was 100)

Assessment: `.specify/chores/example-full-capabilities/assessment.md`

Closes #319.
