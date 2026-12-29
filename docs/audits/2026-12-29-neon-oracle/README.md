# Neon Oracle audit — `zuraffa_core` (`2026-12-29`, `8.0.0-dev.70` @ `6c702ba`)

Artifacts of the `gemini-4-neon-xhigh` deep audit: eight parallel read-only slices (A–H) covering
the runtime kernel — core runtime primitives, reactive runtime, pipeline/middleware/resilience,
the normalized store, the durable engine, the durable periphery, the new architecture layer
(DI/facades/persistence/barrels), and testing/conformance/example/release gates.

- **Slice reports**: [`slices/slice-A.md`](slices/slice-A.md) … [`slices/slice-H.md`](slices/slice-H.md)
  — each with scope, SWOT input, verified gaps (`path:line` anchors, quoted code, masks) and a
  Not-verified section.
- **Synthesis**: [`final-report.md`](final-report.md) — the parent run's closing report (scope,
  checks, SWOT, the 43 filed issues, 15 fold-ins, and its stated gaps). The run did not write a
  separate toward-artifact; this message is its deliverable.

## What was filed (2026-12-29, by the parent run)

| Repo | Issues |
| --- | --- |
| `arrrrny/zuraffa_core` | #657–#696 (40) |
| `arrrrny/zuraffa_codegen` | #2225–#2227 (3) |
| Fold-in comments | 15 (14 on `zuraffa_core`, 1 on `zuraffa_codegen#2134`) |

## Headline findings (from the slice reports)

- **Reactive runtime** (`slice-B`): `ZfaSignal`/`ZfaComputed` diamond glitches and double effect
  execution, a throwing node leaves queued nodes stuck, computed-edge self-write infinite-loop
  guard breaks.
- **Core primitives** (`slice-A`): `ZfaMoneyArithmetic.multiply(rounding: ceiling)` adds +1 on
  exact divisions; `ZfaContext.hashCode` unstable; `Ok.==`/`Err.==` symmetry broken under
  covariant generics.
- **Pipeline** (`slice-C`): `ZfaPipeline.run` lets raw exceptions escape `Future<Result>`;
  `TelemetryMiddleware` drops the error callback and OTel span on abort; `intentDigest` ignores
  the generated digest.
- **Store** (`slice-D`): `prepareUpdates` skips index maintenance on divergent changed paths;
  `ZfaStoreBatch._runResult` throws raw outside `try`; `InMemoryZfaStore.watchQuery` leaks the
  controller in `onCancel`.
- **Durable engine** (`slice-E`): `zfaMergeThreeWay` marks 100% of divergent Map/List patches
  conflicted; `ZfaSyncOutbox._entryIdFor` overwrites across entity types; global outbox cursor.
- **Durable periphery** (`slice-F`): `ZfaWalJournal.forProfile` re-introduces the #433
  concurrent-append race; disposed store stays cached; profile scope traversal on `..\`/NUL.
- **New architecture layer** (`slice-G`): umbrella barrel unconditionally exports `dart:io` and
  `sqlite3`; `FileWalRows` keys by raw `jsonEncode`; crash-torn tail throws instead of truncating.
- **Gates** (`slice-H`): CI zero-mutant HTML `printf` bug masked by mutation; `ZfaIncidentReplay.replay`
  drops `Err`; `durable_runtime_boundary_test` under-scans.

## Provenance

`gemini-4-neon-xhigh` (parent on `gemini-4-neon-medium`/`xhigh`), read-only. Raw transcripts:
`~/.gemini/antigravity-cli/brain/7b4eab16-9c71-4507-b345-9f7f0617ee0a/`; re-extracted copy in
`~/.brain-analysis/reference/neon-core/`.
