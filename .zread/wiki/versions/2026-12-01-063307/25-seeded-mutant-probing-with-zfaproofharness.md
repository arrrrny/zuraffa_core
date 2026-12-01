`ZfaProofHarness` is the kernel's **in-suite proof-of-strength**: a deterministic table of hand-authored defects that a probe suite must be able to *tell apart* from the unmodified program. Where a coverage number says a line ran, the harness answers a sharper question — *if that line were wrong, would anything notice?* It runs each seeded mutant twice, once as the original and once with the defect live, and kills the mutant exactly when the two observed payloads differ. A survivor is not a missing test; it is a **proven gap** in the probes, made visible inside `dart test` alone without reaching for an external mutation sweep. This page covers the harness's data model, its two-variant execution contract, the deep-equality kill criterion, and the `passed`-versus-`certified` distinction that separates a vacuous run from a real proof.

Sources: [zfa_proof_harness.dart](../../../../lib/src/proof/zfa_proof_harness.dart#L89-L138), [zfa_proof.dart](../../../../lib/src/proof/zfa_proof.dart#L1-L13)

## The Seeded-Mutant Model

The harness is built on three small, immutable value types and one behavioral interface, all pinned to the same rule identifier (**ZFC-016**). A **seeded mutant** is deliberately *seeded rather than generated*: the table is a reviewed artifact committed to the repository, so the proof's strength is a property of the codebase and its reviewers, not of a random sweep's luck on a given run. Each `ZfaSeededMutant` carries a stable, document-order `id` (e.g. `MT-001`), a one-line `description`, and a single `observe` method that runs the probes under a given variant and returns an observed payload map. The `ZfaMutantVariant` enum has exactly two members — `original` (the unmodified program) and `mutant` (the program with the seeded defect applied) — and the harness invokes `observe` once for each.

| Type | Kind | Responsibility |
|------|------|----------------|
| `ZfaSeededMutant` | interface | A named defect; `observe(variant)` returns its payload |
| `ZfaMutantVariant` | enum | `original` \| `mutant` — which of the two executions is running |
| `ZfaMutantRow` | value | One mutant's verdict: `id`, `description`, `killed` |
| `ZfaProofReport` | value | The run report over all rows, plus derived scores |

Sources: [zfa_proof_harness.dart](../../../../lib/src/proof/zfa_proof_harness.dart#L5-L57), [zfa_proof.dart](../../../../lib/src/proof/zfa_proof.dart#L11-L12)

## Execution Flow: Two Variants, One Comparison

The harness's `run()` method is the entire execution model, and its determinism is the point. For each mutant it calls `observe(original)` and `observe(mutant)`, then compares the two payloads with `zfaDeepEquals`. The mutant is **killed** when the payloads are *not* deeply equal (`!zfaDeepEquals(original, mutated)`); otherwise it **survived**. Rows are emitted in table order and the whole report is wrapped unmodifiable, so a report is a stable, addressable artifact.

```mermaid
flowchart TD
    A["ZfaProofHarness.run()"] --> B{"For each ZfaSeededMutant"}
    B --> C["observe(original)"]
    C --> D["observe(mutant)"]
    D --> E["zfaDeepEquals(original, mutated)"]
    E -->|false| F["killed = true"]
    E -->|true| G["killed = false (survived)"]
    F --> H["ZfaMutantRow"]
    G --> H
    H --> I["ZfaProofReport (unmodifiable rows)"]
```

The constructor enforces one precondition before any run: every mutant id must be **non-blank and unique**. A blank id or a duplicate id throws a diagnosable `ArgumentError` naming the `mutants` argument and the offending value, because a report row nobody can point at — or two rows that alias the same defect — is not evidence. The test suite pins both guards, including the exact `message`, `name`, and `invalidValue` fields.

Sources: [zfa_proof_harness.dart](../../../../lib/src/proof/zfa_proof_harness.dart#L100-L137), [zfa_proof_harness_test.dart](../../../../test/unit/proof/zfa_proof_harness_test.dart#L88-L123)

## The Kill Criterion: Shared Structural Equality

The comparison is not `==`. On a `List` or `Map`, Dart's `==` is identity, so two structurally equal collections would compare unequal and a *correct* behavior would be misclassified as a killed mutant. The harness therefore delegates to `zfaDeepEquals`, the single structural comparison the entire proof layer shares. That helper recurses through maps (length, key membership, then value-by-value) and lists (length, then element-by-element), and falls back to `a == b` for scalars — with an `identical` fast path up front.

This sharing is an architectural invariant, not a convenience: the **same** `zfaDeepEquals` backs both the mutant harness and the `ZfaWorldDifferentialGate`'s world-vs-real payload comparison, so the two proof components cannot drift apart on what "equal" means. The harness test exercises the full decision surface — nested lists, added and removed map keys, reordered elements, differing lengths, and `int`-vs-`String` scalar mismatches — asserting the exact `killed` vector `[false, true, true, true, true, true, true, true]`.

Sources: [zfa_deep_equals.dart](../../../../lib/src/proof/zfa_deep_equals.dart#L1-L28), [zfa_world_differential_gate.dart](../../../../lib/src/proof/zfa_world_differential_gate.dart#L1-L3), [zfa_proof_harness_test.dart](../../../../test/unit/proof/zfa_proof_harness_test.dart#L125-L186)

## Reading a Report: Score, Passed, and Certified

`ZfaProofReport` derives four numbers from its rows, and the distinction between the last two is the subtlety advanced developers must internalize. `killedCount` and `survivedCount` are direct counts; `score` is `killed / total` and is **never rounded up** — a half-killed table scores exactly `0.5`. The critical pair is `passed` versus `certified`:

| Property | Definition | Empty table | Meaning |
|----------|-----------|-------------|---------|
| `score` | `killed / total`, `0.0` if empty | `0.0` | Kill ratio |
| `passed` | `survivedCount == 0` | `true` | Nothing survived |
| `certified` | non-empty **and** `survivedCount == 0` | `false` | A real proof was carried out |

An empty table is a **vacuous pass**: nothing survived because nothing was attempted, so `passed` is `true` but `certified` is `false`. Certification is the stronger claim — at least one mutant was seeded *and* every seeded mutant was killed. This is why the release surface test constructs an empty harness and asserts `certified == false`, and why a partly-killed table (`score == 0.5`) is both `passed == false` and `certified == false`.

Sources: [zfa_proof_harness.dart](../../../../lib/src/proof/zfa_proof_harness.dart#L59-L87), [zfa_proof_harness_test.dart](../../../../test/unit/proof/zfa_proof_harness_test.dart#L60-L86), [public_surface_test.dart](../../../../test/release/public_surface_test.dart#L205-L207)

## Relationship to the Mutation Gate

The harness is intentionally **independent** of the repository-wide mutation gate (`scripts/mutation_gate.sh`, rule **ZFC-017**). The gate sweeps the whole hand-written kernel with `mutation_test` against `mutation-scope.xml` and fails closed below 100% kills; it is a heavyweight, CI-only merge check. The harness is the opposite trade-off: a lightweight, in-suite table a proof carries *with it*, so a regression that weakens the probes surfaces in an ordinary `dart test` run. The two are complementary — the gate proves the current kernel is fully pinned, while the harness makes each proof's strength a first-class, reviewable, always-on assertion. Both ultimately depend on the same structural-equality discipline documented on the [CI Merge Gates](26-ci-merge-gates-invariants-100-coverage-and-mutation-testing.md) page.

Sources: [zfa_proof_harness.dart](../../../../lib/src/proof/zfa_proof_harness.dart#L96-L99), [mutation_gate.sh](../../../../scripts/mutation_gate.sh#L1-L25), [mutation-scope.xml](../../../../mutation-scope.xml#L1-L18)

## Authoring a Mutant: A Minimal Pattern

Implementing a seeded mutant is a small, mechanical exercise: pick a stable id, describe the defect in one line, and make `observe` return a payload that differs between `original` and `mutant` only when the probe suite is genuinely exercised. The canonical fixture wraps a program with a single seedable fault and switches on the variant; a *blind* mutant that ignores the variant is the negative control — it always survives, proving the harness can detect a gap rather than rubber-stamping the table.

```dart
// A program with one seedable defect: faulty doubles instead of identity.
int doublingWhen(int input, {required bool faulty}) =>
    faulty ? input * 2 : input;

final class _DoublingMutant implements ZfaSeededMutant {
  const _DoublingMutant();
  @override
  String get id => 'MT-001';
  @override
  String get description => 'doubles instead of returning the input';
  @override
  Map<String, Object?> observe(ZfaMutantVariant variant) => <String, Object?>{
    'doublingWhen': doublingWhen(7, faulty: variant == ZfaMutantVariant.mutant),
  };
}
```

Sources: [zfa_proof_harness_test.dart](../../../../test/unit/proof/zfa_proof_harness_test.dart#L4-L38)

## Where to Go Next

The harness is one of five proof primitives. To understand the deterministic time, leak detection, malformed-input coverage, and world-vs-real parity that surround it, read [Proof Primitives: Virtual Clock, Leak Detector, Fuzz Runner, and Differential Gate](24-proof-primitives-virtual-clock-leak-detector-fuzz-runner-and-differential-gate.md). To see how the harness's always-on assertions fit beside the repository-wide sweep and the 100% coverage requirement, continue to [CI Merge Gates: Invariants, 100% Coverage, and Mutation Testing](26-ci-merge-gates-invariants-100-coverage-and-mutation-testing.md).