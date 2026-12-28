---
slug: "codegen-emitcore-di-lint-nits"
status: active # active | ready | reverted | obsolete
created: "2026-12-28"
reverted_at: ""
severity: medium # low | medium | high | critical
owner_repo: "arrrrny/zuraffa_codegen" # repo where the root cause lives
issue_url: "https://github.com/arrrrny/zuraffa_codegen/issues/2009"
issue_number: 2009
files:
  - "lib/src/di/zfa_container.dart:9"
  - "lib/src/di/zfa_container.dart:66"
  - "lib/src/di/process_idempotency_owner_provider.dart:9"
markers:
  - "WORKAROUND(codegen-emitcore-di-lint-nits)"
---

# Workaround: dev.69 emitCoreDi emits lint-dirty DI files

## Why

- **Misfire symptom**: regenerating the `zuraffa_core` DI set with the stock
  `zuraffa_codegen 8.0.0-dev.69` emitter (`DiBootstrapFactory().emitCoreDi(coreVersion: '8.0.0-dev.69')`)
  writes `lib/src/di/zfa_container.dart` (constructor with plain named params
  + initializer-list bindings; `void set store(...)`) and
  `lib/src/di/process_idempotency_owner_provider.dart` (`ownerId` without
  `@override`) that `dart analyze --fatal-infos` rejects with 7 infos
  (`prefer_initializing_formals` ×5, `avoid_return_types_on_setters` ×1,
  `annotate_overrides` ×1). The repo's required analyze gate is
  `dart analyze --fatal-infos` (AGENTS.md rule 9); the manifest-check gate
  requires the generated `proof.v2` headers to read
  `source:zuraffa_core@8.0.0-dev.69` after the 8.0.0-dev.69 release bump, so
  the DI files had to be regenerated with dev.69.
- **Command that failed**: `dart analyze --fatal-infos` after a stock
  dev.69 regeneration.
- **Root cause**: `arrrrny/zuraffa_codegen` emitters —
  `lib/src/core/builder/factories/di_bootstrap_container_emitters.dart`
  (`_configureContainer` constructor + `_storeSetterMethod`) and
  `lib/src/core/builder/factories/di_bootstrap_core_target.dart`
  (`_coreOwnerProvider`). The exact same nits were already patched in a local
  probe build for `zuraffa_core` #563/#592, but the upstream fix never landed
  in dev.69.
- **Why blocked now**: fixing the emitter requires a `zuraffa_codegen`
  change + release; the base-green repair must land now with a stock-compatible
  lint-clean tree and no hand-edited generated code.

## What

- `lib/src/di/zfa_container.dart:9` / `:66` (constructor + `store` setter):
  regenerated through a locally patched copy of the `zuraffa_codegen 8.0.0-dev.69`
  emitter (initializing formals for the public fields, `_store = store` in the
  constructor body, setter without the explicit `void` return) so the emitted
  file is identical to the committed dev.68 output except the dev.69
  `proof.v2` header. The local probe package lives outside the repository
  (`/tmp/gencore-32ebfd72/zuraffa_codegen_local`) and is not committed.
- `lib/src/di/process_idempotency_owner_provider.dart:9` (`ownerId`): kept the
  committed `@override` form (the file carries no `proof.v2` header, so the
  manifest repair did not require replacing it; a stock dev.69 emission would
  drop the annotation and go analyzer-red). Inline marker placed at the field.

Inline marker required at every workaround site:

```text
WORKAROUND(codegen-emitcore-di-lint-nits): https://github.com/arrrrny/zuraffa_codegen/issues/2009 — .workarounds/codegen-emitcore-di-lint-nits/workaround.md
```

## Upstream / Tracking Issue

- **Issue**: https://github.com/arrrrny/zuraffa_codegen/issues/2009
- **Owner repo**: `arrrrny/zuraffa_codegen`
- **Release / condition to unblock**: a published `zuraffa_codegen` release
  whose emitters use initializing formals for `ZfaContainer` public fields,
  omit the explicit setter return type, and annotate
  `ProcessIdempotencyOwnerProvider.ownerId` with `@override`.

## Proper Implementation Plan

1. Land the emitter fixes in `arrrrny/zuraffa_codegen` (issue #2009) and
   publish a release carrying them.
2. Bump the codegen pin in `.github/workflows/ci.yaml` and
   `test/release/fast_pr_ci_test.dart` to that release.
3. Regenerate the DI set with the stock release (`emitCoreDi(coreVersion: ...)`),
   replacing the probe-built `zfa_container.dart`; remove the inline
   `WORKAROUND(codegen-emitcore-di-lint-nits)` comments from
   `zfa_container.dart` and `process_idempotency_owner_provider.dart`.
4. Re-pin and re-run `dart analyze --fatal-infos`, `dart test -j 2`,
   `proof_chain` and `coverage` gates.

## Exit Criteria

- [ ] Upstream/tracking issue arrrrny/zuraffa_codegen#2009 is closed and the fix is in a published `zuraffa_codegen` release.
- [ ] Zero `WORKAROUND(codegen-emitcore-di-lint-nits)` markers remain anywhere in the repository.
- [ ] `lib/src/di/zfa_container.dart` and `lib/src/di/process_idempotency_owner_provider.dart` are stock emitter output at the pinned codegen version.
- [ ] `dart analyze --fatal-infos`, `dart test -j 2`, proof chain and coverage gates pass.
- [ ] TDD verification (`speckit.tdd.verify`, plus `zfa tdd verify` on Dart/Flutter repos) passes.
