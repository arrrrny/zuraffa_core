# Chore Implementation: Demonstrate the full public surface in the runnable example

- **Slug**: example-full-capabilities
- **Implemented**: 2026-12-13
- **Assessment**: ./assessment.md
- **Status**: applied

## Summary

Extended `example/bin/zuraffa_core_example.dart` so every public declaration
exported by `lib/zuraffa_core.dart`, `lib/durable.dart`, `lib/runtime.dart` and
`lib/testing.dart` is exercised at least once, and rewrote `example/README.md`
to describe the sections that actually run.

## Changes

| File | Change | Notes |
|------|--------|-------|
| `example/bin/zuraffa_core_example.dart` | modified | Added 12 assertion-driven sections (runtime extras, failure classification, presentation/routes/annotations, services/middleware extras, reaction extras/dead letters, store extras, idempotency, module lifecycle, durable task runner, sync outbox/worker, WAL storage/intent registry, testing policies), extended the links section with the isolate and socket transports, and named the previously implicit proof/index/slice extensions explicitly. Added `dart:io` and `dart:isolate` imports. |
| `example/README.md` | modified | Replaced the stale 18-row table with a 30-row table matching the executable sections; removed references to deleted types (`LoopbackZfaLink`, `ZfaReaction` as an example-only surface) and corrected the generated output description from `*.g.dart` to `*.zorphy.dart` parts. |
| `.specify/chores/example-full-capabilities/assessment.md` | added | Chore assessment. |
| `.specify/chores/example-full-capabilities/issue.md` | added | Tracks arrrrny/zuraffa_core#319. |

## Diff Highlights

New host fakes keep the example self-contained: `_MemoryKeyValueStore`,
`_VirtualScheduler`, `_OwnerService`, `_ProductPresenter`, `_ProductGuard`,
`_ProductRouteParams`, `_MemoryNavigationPort`, `_LoadPriceIntentCodec`,
`_MemorySyncTransport`, `_ExampleModule`, `_DurableLoadPrice`, and
`_doubleTask`.

The socket transport is proven over a real loopback pair:

```dart
final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
final client = await Socket.connect(InternetAddress.loopbackIPv4, server.port);
final serverSide = await server.first;
```

The isolate transport is proven over one `ReceivePort` used as both ends, so no
second isolate is needed to exercise the frame encoding and decoding.

## Verification

- `bash scripts/check_example.sh` → **pass**: dependencies resolved,
  `dart analyze --fatal-infos` clean, the example ran to completion and printed
  `all example checks passed`.
- `dart format --output=none --set-exit-if-changed example/bin/zuraffa_core_example.dart` → **0 changed**.
- A script that extracts every public `class`/`enum`/`mixin`/`extension`/`typedef`
  declaration from the three barrels and searches the example for its name
  reports **0 missing** (it reported 100 before this change).

## Deviations from Assessment

None. The assessment allowed expanding into the README, and the work reused the
existing `Product` / `LoadPriceIntent` archetypes without adding a dependency
or touching `lib/`.

## Follow-ups

- The example is a single ~2,650-line executable; if it keeps growing, splitting
  the durable half into a second entry point may be worth revisiting (the
  assessment lists it as an alternative, not a requirement).
