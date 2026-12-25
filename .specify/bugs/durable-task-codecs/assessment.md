# Bug Assessment: durable-task annotations lack custom codec parameters

- **Slug**: durable-task-codecs
- **Created**: 2026-12-25T04:05:00Z
- **Source**: https://github.com/arrrrny/zuraffa_core/issues/533 (bug label)
- **Verdict**: valid
- **Severity**: high

## Report (verbatim or summarized)

`arrrrny/dart_web_scraper` cannot declare its engine durable tasks with custom
wire codecs because `zuraffa_core` 8.0.0-dev.66's `@ZfaPhase`/`@ZfaDurableTask`
declare no codec parameters. A consumer declaration cannot pass custom
decode/encode functions, so `zfa make dda.durable` cannot emit the six engine
tasks (ScrapePage, ScrapeAndProject, RefreshSession, HydrateFacet,
HydrateBatch, ArtifactGc) with their strict/normalizing decoders. The emitter
hardcodes `<Type>.fromWire(...).getOrThrow()` / `value.toWire()`, which does
not compile for shapes needing a custom codec (e.g. `hydrate_batch_task.dart`'s
phase outputs, or an `Object?` final output resolved from a runtime projector
registry) — arrrrny/zuraffa_codegen#1844 failure items 1 and 3.

## Symptom

The kernel annotations accept no codec hooks, so a consumer cannot express a
per-phase or per-task custom decode/encode seam. The codegen emitter
(arrrrny/zuraffa_codegen PR #1851, merged) already READS `decodeInput`/
`encodeInput`/`decodeOutput`/`encodeOutput` on `@ZfaPhase` and
`decodeInitialInput`/`encodeInitialInput`/`decodeFinalOutput` on
`@ZfaDurableTask` — but the kernel annotation classes do not declare those
fields, so a consumer cannot pass them and the emitter has nothing to read.

## Reproduction

1. Against the current kernel (8.0.0-dev.66, master @ d3baedf), declare a phase
   with a codec: `@ZfaPhase(name: 'p', decodeInput: 'decodeP', ...)`.
2. The annotation constructor has no `decodeInput` named parameter → compile
   error: "No named parameter with the name 'decodeInput'".
3. The codegen emitter (PR #1851) already supports the field names once the
   kernel declares them; the kernel-side gap is the only blocker.

## Suspected Code Paths

- `lib/src/runtime/annotation/zfa_phase.dart` — `ZfaPhase` lacks
  `decodeInput`/`encodeInput`/`decodeOutput`/`encodeOutput`.
- `lib/src/runtime/annotation/zfa_durable_task.dart` — `ZfaDurableTask` lacks
  `decodeInitialInput`/`encodeInitialInput`/`decodeFinalOutput`.
- Reader side (already merged, arrrrny/zuraffa_codegen #1851):
  `lib/src/dda/plugins/durable/durable_dda_plugin_readers.dart` (phase codecs)
  and `durable_dda_plugin.dart` (task codecs) via
  `durable_dda_plugin_codec_reader.dart` `_readCodec`.

## Root Cause Hypothesis

The kernel annotation classes were written before the emitter's custom-codec
seam (PR #1851) and never grew the codec fields. The emitter reads annotation
arguments by exact name (`decodeInput`, …), so the kernel must declare fields
with those exact names, typed to accept both a top-level function name (String
literal) and a declaration method (`#symbol`). Confidence: high.

## Proposed Remediation

Add the seven optional named parameters to the two const annotations, typed to
accept a function name or method symbol (the emitter reads the raw constant and
supports both forms), with doc comments matching the file style. No runtime
change: the annotations are compile-time declarations consumed by the codegen
analyzer. No generated files touched.

**Files to change**:
- `lib/src/runtime/annotation/zfa_phase.dart`
- `lib/src/runtime/annotation/zfa_durable_task.dart`
- a regression test in the repo's test layout constructing both annotations
  with codec hooks (string and `#symbol` forms) and reading them back.

**Tests to add**: kernel annotation pass-through test (red before the change —
the named parameters do not exist; green after), plus an end-to-end consumer
emission proof (scratch consumer + the #1851 emitter) asserting the generated
code calls the codecs and keeps no hardcoded `.fromWire(...).getOrThrow()`.

## Risks & Considerations

- Field names must match the emitter's reader exactly or the pass-through
  silently breaks; verified against the merged #1851 reader.
- Fields accept `Object?` (String or Symbol constant) so both emitter forms
  compile; a narrower type would reject the `#symbol` method form.
- Coverage gate is 100% of `lib/` executable lines; the new constructor
  parameters must be exercised by the new test (with and without codecs).
- No API export change (same two classes), so the public-surface allowlist
  test is unaffected.

## Open Questions

- None blocking. Release of the carrying version is a separate ops step
  (consumers need a published zuraffa_core); tracked under acceptance 3.
