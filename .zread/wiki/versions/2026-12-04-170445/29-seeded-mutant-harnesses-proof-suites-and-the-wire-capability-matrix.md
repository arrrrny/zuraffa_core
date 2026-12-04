A passing test suite proves that the code you wrote behaves as you intended; it says nothing about whether your tests would *notice* if the code were wrong. This page documents the two mechanisms Zuraffa v8 uses to close that gap at the release boundary: an **in-suite seeded-mutant harness** that proves a flow's probes can distinguish a defect from the original, and a **table-driven wire capability matrix** that pins the wire behavior of every field kind across every consumption path a generated app flows through. Both are load-bearing CI gates — they fail the build the day a proof stops proving, rather than passing vacuously. The scope here is the proof machinery (ZFC-016) and the wire matrix (ZFC-017); the whole-kernel `mutation_test` sweep and survivor triage belong to the [CI Merge Gates](32-ci-merge-gates-invariants-100-coverage-and-mutation-sweeps) and [Mutation Scope, Survivor Triage and Fleet Version Locking](33-mutation-scope-survivor-triage-and-fleet-version-locking) pages.

## Two Layers of Mutant Proof, Deliberately Independent

The kernel carries two distinct anti-vacuity mechanisms, and the code is explicit that they must not be conflated. The **seeded-mutant harness** is an in-suite table a proof carries with it: each mutant is a reviewed, reproducible defect, executed twice (original and mutant), and "killed" when the two observed payloads differ. Because it runs inside `dart test`, a regression that weakens a flow's probes is visible without any external tool. The **mutation gate** (`scripts/mutation_gate.sh`, ZFC-017) is the opposite: an external `mutation_test` sweep over the whole scoped kernel, run in CI. The harness proves *a specific flow's* strength locally; the gate proves *the whole kernel's* coverage in CI. The harness source states this independence as a design contract so the two can never silently substitute for one another.

```mermaid
flowchart TB
    subgraph InSuite["In-suite (dart test) — ZFC-016"]
        H[ZfaProofHarness<br/>seeded-mutant table]
        S[ZfaProofSuite<br/>named flows]
        H --> S
    end
    subgraph CI["CI release gate — ZFC-017"]
        G[mutation_gate.sh<br/>whole-kernel sweep]
        M[Wire Capability Matrix<br/>per-kind, per-path]
    end
    S -->|certifyAll fails build| REL{merge<br/>authority}
    G --> REL
    M --> REL
```

Sources: [zfa_proof_harness.dart](lib/src/proof/zfa_proof_harness.dart#L89-L138) [zfa_proof.dart](lib/src/proof/zfa_proof.dart#L1-L13)

## Anatomy of a Seeded Mutant Harness

The harness is built from four small immutable types. A **`ZfaSeededMutant`** exposes a stable `id`, a one-line `description`, and an `observe(variant)` method that runs the probes under either `ZfaMutantVariant.original` or `ZfaMutantVariant.mutant` and returns an observable payload map. The **`ZfaProofHarness`** constructs over a list of mutants (rejecting blank or duplicate ids with a diagnosable `ArgumentError`), and its `run()` method executes each mutant's two variants, comparing them with `zfaDeepEquals`. A mutant is **killed** exactly when the two payloads are *not* structurally equal; equal payloads mean the probe suite cannot tell the defect from the original — the mutant **survived**, and the proof has a gap there. The comparison uses a shared structural deep-equality helper because `==` on a `List` or `Map` is identity, which would misclassify two structurally-equal nested payloads as different; keeping this helper shared means the parity gate and the mutant harness can never drift apart on what "equal" means.

| Type | Role | Fail-closed behavior |
|---|---|---|
| `ZfaSeededMutant` | One reviewed defect + its `observe` probe | — (interface) |
| `ZfaMutantVariant` | `original` vs `mutant` execution selector | — (enum) |
| `ZfaMutantRow` | One mutant's verdict (`killed` bool) | — (record) |
| `ZfaProofReport` | Table result: `killedCount`, `survivedCount`, `score`, `passed`, `certified` | `passed` is a *vacuous pass* on an empty table; `certified` requires non-empty **and** zero survivors |
| `ZfaProofHarness` | Runs the table, kills on payload difference | Rejects blank/duplicate ids at construction |

The distinction between `passed` and `certified` is the philosophical core: an empty table trivially has zero survivors, so `passed` alone is a vacuous pass — "nothing survived because nothing was attempted." Only `certified` (at least one mutant seeded, all killed) is the strong claim.

Sources: [zfa_proof_harness.dart](lib/src/proof/zfa_proof_harness.dart#L5-L87) [zfa_deep_equals.dart](lib/src/proof/zfa_deep_equals.dart#L1-L28)

## Proof Suites: Aggregating Named Flows and Failing Closed

A single harness proves one flow; a **`ZfaProofSuite`** runs a set of named **`ZfaProofFlow`**s and folds their per-flow reports into one **`ZfaProofSuiteReport`**. The suite constructor enforces that every flow name is non-blank and unique, because a report row nobody can point at is not evidence. The suite-wide `certified` getter is the fail-closed heart of the system: a suite is certified only when it carries **at least one mutant in total**, **no** flow is empty, and **no** mutant survived. This means two failure modes that a naive "all tests passed" check would miss are caught explicitly — a non-empty flow with a survivor is a *proven gap*, and an empty flow is *a proof that silently stopped proving*. Both redden the build rather than passing vacuously, and the offending flow and mutant are named in `survivingIds` (`flow:mutant`) and `emptyFlows` so a regression is diagnosable without bisecting the other flows.

Sources: [zfa_proof_suite.dart](lib/src/proof/zfa_proof_suite.dart#L5-L108)

## The Wire-Boundary Flow: A Concrete Seeded Table

The shipped proof is `ZfaWireBoundaryProof`, a flow named `'wire-boundary'` whose three seeded mutants each model a way a decode boundary can silently mishandle a payload — observed through the *real* `AppFailure.fromWire`, never a mock. **`WB-TYPE`** accepts an `int` where a `String` message is required; **`WB-PATH`** returns a violation with its RFC 6901 field path stripped; **`WB-KIND`** swallows an unknown discriminator into a default variant instead of reporting `/kind`. Each mutant's `observe` folds the boundary result into a payload of `{ok, isRetryable, paths, actuals}`, so a probe that cannot distinguish the corrupted payload from the clean one leaves the mutant alive. The flow also exposes `debugMutants` under `@visibleForTesting` so a unit test can pin each mutant's *original-vs-mutant direction* — not merely that the two differ, which would let a defect that merely "differs" masquerade as a kill.

Sources: [zfa_wire_boundary_proof.dart](lib/src/proof/zfa_wire_boundary_proof.dart#L7-L127)

## The Load-Bearing Certification Gate

`test/release/proof_suite_certified_test.dart` is the CI seam (ZFC-016) that makes `ZfaProofSuite` mean something: it fails the build the day a real kernel flow stops certifying. It asserts the wire-boundary flow certifies with exactly three mutants and no survivors; that `totalMutants` sums across multiple non-empty flows; and — critically — that each `WB-*` mutant is killed *in the pinned direction*, checking the exact original and mutant payloads. It then proves the suite is **not vacuous**: a blinded mutant (one whose `observe` ignores the variant) is reported as a survivor `blind:MT-BLIND`, an empty flow is named in `emptyFlows` and fails closed, an empty suite is a vacuous non-certification, and blank or duplicate flow names throw diagnosable `ArgumentError`s. This mirrors the matrix's own "not vacuous" discipline — every fail-closed branch is itself exercised by a deliberately broken fixture.

| Scenario | Expected verdict | Evidence |
|---|---|---|
| Wire-boundary flow | `certified: true`, 3 mutants, no survivors | `report.certified, isTrue` |
| Two non-empty flows | `totalMutants: 4`, flows in order | `totalMutants, 4` |
| Blinded mutant | `certified: false`, survivor `blind:MT-BLIND` | `survivingIds` |
| Empty flow | named in `emptyFlows`, fails closed | `emptyFlows, ['empty']` |
| Empty suite | vacuous non-certification | `certified, isFalse` |
| Blank / duplicate name | `ArgumentError` with `name: 'flows'` | `throwsA` |

Sources: [proof_suite_certified_test.dart](test/release/proof_suite_certified_test.dart#L4-L156)

## The Wire Capability Matrix: One Contract, Three Paths

The wire capability matrix (ZFC-017) is a single table-driven contract that pins, for **every field kind the IR recognizes**, the required behavior across **all three consumption paths** a generated field kind flows through. Its reason for existing is precise: a single-path fix — the header cites zorphy#215, where enum encode/decode landed on the patch path only — must now mechanically fail a row until every affected path is updated, so cross-emitter drift becomes *unmergeable* instead of invisible. Each row (`WireRow`) names the field `kind` (exactly a `WireKind.matrixKey`), the `responsible` emitter(s), and three cells. Each cell is either **`Enforced(...)`** — the test runs zuraffa_core's *real* runtime for that path and asserts the encode wire form, the `jsonEncode`/`jsonDecode` transport outcome, and the decode resolution / violation-not-throw behavior — or **`Omitted(issue, reason)`**, a *known* divergence that must name a reason and a tracking issue when one exists, so a gap can never be silent.

```mermaid
flowchart LR
    K[Field Kind<br/>WireKind.matrixKey] --> B[boundary codec<br/>ZfaCodec + asyncSliceFromWire]
    K --> P[patch envelope<br/>ZorphyPatchWire readers]
    K --> S[mock seeder<br/>MockData representative sample]
    B --> E{Enforced / Omitted}
    P --> E
    S --> E
```

| Path | What it runs | Cell semantics |
|---|---|---|
| **boundary codec** | Real `ZfaCodec<T>` encode → transport hop → decode at the trust boundary | `Enforced` runs end-to-end; corrupt payload is a violation, never a throw |
| **patch envelope** | `ZorphyPatchWire` field readers a generated `<Entity>Patch.fromWire` calls | `Enforced` reads well-formed cleanly and mismatch as a violation; enum-collection recursion is `Omitted('#313')` |
| **mock seeder** | A *representative sample* of a generated `<Name>MockData` seed value | Representative-sample contract (the emitter is unexported source with no runtime entry point); type pinned by `_seedTypeMatches`, coverage pinned by the drift gate |

The boundary and patch probes assert they exercised *exactly* the `Enforced` kinds via an emitted `COVERAGE:` trace compared against `_enforcedKinds(...)`, so a kind silently skipped by a probe fails the coverage equality rather than passing by omission. The seed column carries an extra guard — `_seedTypeMatches` asserts each sample is an instance of the runtime type its kind claims, so a `String` row seeded with `7` fails closed instead of pinning the test's own literals.

Sources: [wire_capability_matrix_test.dart](test/release/wire_capability_matrix_test.dart#L1-L96) [wire_capability_matrix_test.dart](test/release/wire_capability_matrix_test.dart#L907-L1088)

## The Drift Gate: Completeness Derived, Never Hand-Written

The matrix's teeth are the `matrix is complete` drift gate. The recognized set of kinds is **derived** from the emitters' own `classifiedKinds` surfaces (`recognizedWireKindKeys`, `boundaryClassifiedKinds`, `patchClassifiedKinds`, `seedClassifiedKinds`) — never a second hand-written literal — and `_assertMatrixComplete` asserts the matrix covers *exactly* that set: no duplicate rows, no unrowed kind, no orphaned row. A new field kind added to an emitter therefore fails CI until it gains its full row, and the matrix is asserted to have exactly one row per `WireKind` (19 rows). The gate is itself proven non-vacuous: dropping `Set<T>` from the matrix makes the same check throw naming the missing kind. Two further executed guards keep the table honest — every `Enforced` decode label must pass `_checkDecodeContract` (an unrecognized label throws), and every `Enforced` cell must claim `jsonSurvives: true` because it runs the real transport hop. Even the `scalar catch-all` structural bucket, which no path can enforce an exact wire form against, *must* carry a row of documented `Omitted` cells so the drift gate can see a new catch-all sibling.

Sources: [wire_capability_matrix_test.dart](test/release/wire_capability_matrix_test.dart#L441-L468) [wire_capability_matrix_test.dart](test/release/wire_capability_matrix_test.dart#L795-L905)

## Where This Sits in the Release Story

The proof suite and the wire matrix are two of several release gates, each closing a different vacuity hole: the proof suite proves flows can catch defects, the wire matrix proves per-kind cross-path consistency, the [mutation scope inventory](test/release/mutation_scope_inventory_test.dart) proves every `lib/**/*.dart` source is actually swept, and the mutation gate proves the sweep found no survivors. The inventory guard is deliberately broader than coverage measurement because in this package the generated wire codecs *are* the shipped runtime, so a mutator working on text can and must reach them — the doc explicitly warns not to "align" the two lists. For the full sweep mechanics, survivor triage, and fleet version locking, continue to [CI Merge Gates: Invariants, 100% Coverage and Mutation Sweeps](32-ci-merge-gates-invariants-100-coverage-and-mutation-sweeps) and [Mutation Scope, Survivor Triage and Fleet Version Locking](33-mutation-scope-survivor-triage-and-fleet-version-locking). To understand the primitives these gates schedule — virtual clock, leak detector, fuzz runner, differential gate — see [Proof Primitives: Virtual Clock, Leak Detector, Fuzz Runner, Differential Gate](28-proof-primitives-virtual-clock-leak-detector-fuzz-runner-differential-gate).