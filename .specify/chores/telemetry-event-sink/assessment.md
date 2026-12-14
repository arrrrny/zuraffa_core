# Chore Assessment: typed telemetry event sink service

- **Slug**: telemetry-event-sink
- **Created**: 2026-12-14
- **Source**: https://github.com/arrrrny/zuraffa_core/issues/333 (pasted issue body)
- **Verdict**: in scope
- **Size**: medium

## Report (verbatim or summarized)

The issue asks for a typed telemetry **event sink** in the Layer 3 service
vocabulary: `TelemetrySinkService` with `record(TelemetryRecord)` and
`flush({required ZfaContext context}) -> Future<Result<void, AppFailure>>`, a
minimal immutable `TelemetryRecord` (name, timestamp, severity, structured
attributes, trace id — no raw header/cookie map), and no-op + recording
providers from `testing.dart`. Measured on master (`4e06df7`, 8.0.0-dev.40):
`grep -rn "TelemetrySink\|TelemetryRecord" lib` returns nothing; the only
telemetry surface is the `TelemetryMiddleware` pipeline tap
(`lib/src/runtime/pipeline/zfa_middlewares.dart:206`).

## Summary

This is a chore: it extends the kernel's existing ZFC-020 service vocabulary
with one more port plus its value type and testing providers. Nothing is
broken; the capability is missing.

## Constitution Check

`.specify/memory/constitution.md` is still the unfilled template, so no
project-specific principle constrains this beyond `AGENTS.md`, which this
approach follows: value types are Zorphy archetypes (rules 7, 10), public
surface changes update `test/release/public_surface_test.dart` in the same PR
(rule 2), typed failures only (rule 4), and every new hand-written source is
listed in `mutation-scope.xml` (rule 9 / ZFC-017).

## Affected Paths

- `lib/src/runtime/service/zfa_services.dart` — the ZFC-020 vocabulary the port joins.
- `lib/src/runtime/service/telemetry_record.dart` (new) — the `TelemetryRecord` value + severity enum.
- `lib/src/testing/telemetry_sink_providers.dart` (new) — no-op and recording providers.
- `lib/runtime.dart`, `lib/testing.dart` — the public barrels.
- `test/unit/service/zfa_services_test.dart`, `test/testing/telemetry_sink_providers_test.dart`,
  `test/contracts/src/runtime/service/telemetry_record_zorphy_contract_test.dart` (generated),
  `test/release/public_surface_test.dart` — the tests that pin the surface.
- `mutation-scope.xml`, `mutation-weights.txt` — the mutation gate's inputs.

## Proposed Approach

**Preferred**: add the abstract `TelemetrySinkService` to `zfa_services.dart`
(importing `ZfaContext` and the record), declare `TelemetrySeverity` and the
`@ZorphyValue $TelemetryRecord` archetype in its own library, generate the part
and contract suite with the Zorphy builder, and implement the two providers in
`lib/src/testing/` where both share one `_flushOutcome` helper reading
`ZfaContext.abortFailure` (the kernel's ordered cancellation/deadline/budget
probe) so flush answers `Err` instead of throwing. Export the record from
`runtime.dart` and the providers (show-claused) from `testing.dart`.

**Alternatives** (optional):
- Put `TelemetryRecord` in `zfa_services.dart` itself: rejected because that
  library documents itself as pure interfaces, and a generated part there
  would blur it.
- Hand-write the record: rejected by `AGENTS.md` rule 10.

**Paths likely to change**: the list above.

**Verification to run**:
- `dart analyze --fatal-infos` + `dart format --set-exit-if-changed`
- the touched test slice, then the full `dart test -j 2` through the coverage gate
- a scoped mutation sweep of the touched files (100% killed)

## Risks & Considerations

- The mutation gate is 100% per file: any survivor in the new providers is a missing assertion.
- `DateTime` in a Zorphy archetype is a first for this repo; the generated codec must round-trip it (covered by the generated contract suite).

## Open Questions

None: the issue specifies the interface, the record's fields and the providers.
