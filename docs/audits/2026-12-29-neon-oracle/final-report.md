The audit is done and the issues are filed. I filed 43 new issues and 15 comments on existing ones. `git status` is clean, so no tracked file was edited.

## Scope and checks
I audited `arrrrny/zuraffa_core` at `6c702ba` (`8.0.0-dev.70`) with 8 parallel slice audits (A–H) covering all of `lib/`, `example/`, and `test/release/`. The audits covered 35 + 30 + 24 + 15 + 26 + 18 + 20 + 26 files, plus `example/` and the release gates.

These checks passed locally on a clean tree:
- `dart analyze --fatal-infos`, `dart format` and `tool/check_invariants.dart`
- `api_summary --check`
- the full unit suite (3908 tests)
- the `proof-chain` test
- `scripts/check_example.sh`
- a zorphy regeneration in a temp copy, which came out byte-identical for `lib/` and `example/` (its tooling raised a few build errors, but the generated parts match)

`dart pub publish --dry-run` had 2 warnings: no `repository` field in `pubspec.yaml`, and the `docs/` directory is plural.

**CI history:** none of the last 50 `CI Gate` runs on master completed without being cancelled, so HEAD has never been certified by hosted CI. Open PR #623 addresses the CI queue.

## SWOT

**Strengths**
- The kernel has strong structural gates: public-surface pinning, an effect-domain split, mutation scope and weights that agree on 172 files, and 100% coverage.
- Money uses `BigInt` throughout. Failures are a sealed union with exhaustive switches.
- Key identity uses a canonical digest. Wire boundaries use zorphy.
- The conformance suites don't depend on `package:test`.
- The scripts are tested by running them for real.

**Weaknesses**
- Many tests mask the defect they should catch. Examples: `journal_suite.dart` asserts the #626 bug, a hand-copied `printf` snippet hides the broken one in `ci.yaml`, and the contract suites accept `expect(1, equals(1))`.
- Cancellation handling is inconsistent across `ZfaPool`, `InlineComputePool`, `TaskRunner`, `PlatformCallGuard`, the cache middleware, and the token refresher.
- Raw exceptions escape `Result` boundaries in the pipeline, supervisor, outbox and batch code.
- The in-memory and on-disk storage backends disagree. The checkpoint key is `phaseName` in memory but `phaseIndex` on disk.
- The proof harnesses can pass falsely.

**Opportunities**
- One shared abort-normalisation helper would close about 10 findings at once.
- Running the conformance suites against the on-disk backends in CI would catch the backend divergence.
- The generated facades are only checked by the kernel's tests, so fixes made in `zuraffa_codegen` need a regeneration in `zuraffa_core`.

**Threats**
- `lib/zuraffa_core.dart` exports `dart:io` and `sqlite3` (`dart:ffi`), so web/WASM consumers can't compile it (#684).
- A crash can leave a torn WAL tail that stops `ZuraffaBootstrap.run()` from starting (codegen #2225).
- Obfuscated Flutter builds break `runtimeType.toString()` classification.
- The generated persistence and bootstrap code is committed inside the hand-written kernel, so defects in it need two repos to fix.

## Filed issues
**`arrrrny/zuraffa_core`: 40 issues, #657–#696.** Each follows the oracle-create-issue body shape (Objective, Ground truth, scope, plan, acceptance criteria) and some carry `Depends on:` lines. The details are in each issue body.
- **Runtime primitives (#657–#668, #685):** money, context, `Result`, pool, signals, controller, link, platform guard, i18n, pipeline telemetry, `intentDigest`, token refresh, and bundled context/clock/json-pointer fixes.
- **Proof harness and store (#669–#675, #686, #687):** proof harness, index patches, batch result, `watchQuery`, key drift, profile and key hardening.
- **Durable engine (#676–#681, #688–#692):** sync merge, outbox, supervisor, task runner, incident replay, cache, observability, durable validation, reaction bus.
- **Gates and architecture (#682–#684, #693, #694):** the `ci.yaml` `printf` bug (#682), release gates (#683), the web barrel split (#684), runtime edge cases, conformance masks.
- **Hygiene (#695, #696):** publishing and example/doc cleanup.

**`arrrrny/zuraffa_codegen`: 3 issues.**
- #2225: torn WAL tail recovery in `FileWalRows._fold`.
- #2226: SQLite host-DB checks before PRAGMAs, null-timestamp `compactExpired`, and durability hooks.
- #2227: `ZuraffaBootstrap` emitter fixes (`failureWire`, teardown, concurrent `dispose`, descriptor fields).

I also commented on `zuraffa_core` #626, #627, #630–#633, #637, #640, #641, #644, #645, #648, #651 and #652, and on `zuraffa_codegen` #2134. The two that matter most:
- **#651:** the prescribed `failure.descriptor.typeName` fix won't compile, and there are two more `runtimeType.toString()` siblings.
- **#626:** two existing tests assert the buggy behaviour, so fixing #626 alone would turn them red.

## Gaps
- Audit slices ran at reduced depth after the credit-saving stop request. Slice E has no test-line masks for gaps #2, #3, #5–#7 and #9–#15, and that slice's hypothesis on `ZfaIdempotencyStore` cancel handling was left unchecked.
- Slice F didn't read `ZfaChainedFailureClassifier`, and Slice H read only 8 of 26 `test/contracts` files.
- Several slices could not run `dart analyze`, `dart test` or `gh run list` in their sandbox; I ran those myself.
- No consumer repos were searched for `src/` imports.
- Manifests are in `scratch/oracle_filing/`, alongside the full open-issues dump the slices read.

<!-- GOAL_COMPLETE -->