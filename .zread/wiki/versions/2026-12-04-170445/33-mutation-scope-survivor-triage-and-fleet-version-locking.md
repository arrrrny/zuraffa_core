This page closes the *Quality Gates and Release* arc by explaining the three mechanisms that make the kernel's "100% mutant-free" claim **enforceable rather than aspirational**: the **mutation scope** that bounds what is swept, the **survivor triage** loop that turns a red gate into an actionable kill-list, and the **fleet version locking** that keeps the three v8 layers on one version line. Where [CI Merge Gates: Invariants, 100% Coverage and Mutation Sweeps](32-ci-merge-gates-invariants-100-coverage-and-mutation-sweeps) described *that* the gates run, this page describes *how the mutation gate decides what to sweep, how it fails closed, and how survivors are worked down to zero* — plus the release-side version lock that governs when a green master becomes a published carrier.

## The Three Mechanisms at a Glance
The mutation quality system is not a single script; it is a triangle of mutually-checking artifacts. The **scope manifest** declares the target set, the **gate script** fails closed against a HEAD-bound report, and the **inventory guard** mechanically prevents the manifest from rotting. Survivor triage and fleet locking sit on the two edges of that triangle — one drives the *test-writing loop*, the other governs the *publish event*.

```mermaid
graph TD
    A["mutation-scope.xml<br/>the sweep's single source of truth"] -->|lists every lib/**/*.dart| B["mutation_gate.sh<br/>fails closed below 100%"]
    C["mutation_scope_inventory_test.dart<br/>walks lib/, flags gaps & ghosts"] -.->|guards completeness of| A
    B -->|reads xunit + HTML report| D["mutation-out/<br/>HEAD-bound report pair"]
    B -->|red gate| E["summarize_mutation_survivors.sh<br/>echoes non-killed rows"]
    E -->|drives| F["docs/mutation-coverage.md<br/>the gap ledger & kill order"]
    D -->|sharded 6 ways in CI| G["ci.yaml mutation_gate_shards<br/>+ aggregate union check"]
    A -.->|version-locked release| H["pubspec.yaml 8.0.0-dev.N<br/>fleet mono-version"]
```

The scope manifest is the **root authority**: both the sweep and the gate read the same file, so they cannot disagree about what "the scope" is. The inventory test is a *guard on the guard* — it exists precisely because a manifest that silently omits a file is how coverage disappears without any check going red.

Sources: [mutation-scope.xml](mutation-scope.xml#L1-L19), [mutation_gate.sh](scripts/mutation_gate.sh#L1-L14), [mutation_scope_inventory_test.dart](test/release/mutation_scope_inventory_test.dart#L36-L56)

## Mutation Scope: The Whole of `lib/` as the Target Set
The scope is defined by a single principle: **this package is the hand-written runtime kernel and emits nothing at runtime**, so every `lib/**/*.dart` source is pure-unit and therefore mutation-testable. There is no "generated code is out of bounds" carve-out — the generated `.zorphy.dart` wire codecs *are* the shipped runtime, so a text mutator can and must reach them. The manifest lists 42 `<file>` targets spanning the cache, context, controller, failure, layer, link, pipeline, plugin, proof, service, signals, state, store, sync, usecase and wal subtrees, and it runs the unit suite as its kill command via `<command>dart test -j 2 test</command>`.

| Scope property | Value | Evidence |
|---|---|---|
| Target rule | every `lib/**/*.dart` source | `AGENTS.md` rule + manifest header |
| Listed targets | 42 `<file>` entries | the `<files>` block |
| Kill command | `dart test -j 2 test` (exit 0 expected) | the `<commands>` block |
| New-file obligation | add to manifest in the same PR | gate fails closed otherwise |
| Enforcement of completeness | `mutation_scope_inventory_test.dart` | inventory guard |

Sources: [mutation-scope.xml](mutation-scope.xml#L2-L18), [mutation-scope.xml](mutation-scope.xml#L19-L63), [mutation-scope.xml](mutation-scope.xml#L172-L175), [AGENTS.md](AGENTS.md#L17-L21)

### Exclusions Are Proofs, Not Silences
The manifest carries a single `<exclude>` block whose entries are each backed by a written **equivalence or reachability proof** — never a bare suppression. This is the discipline that separates a legitimate exclusion from a coverage hole. The `>=` → `==` depth-guard mutant in `ZfaReactionBus.run` is excluded because `fired.length` provably reaches `maxCascadeDepth` on the identical iteration for every input; the symmetric-argument swaps (`identical(a, b)`, `zfaDeepEquals(world.payload, real.payload)`) are excluded because the operations are mathematically symmetric; and the union-root `toWire` `maxDepth = 64` default is excluded because the sealed union makes the root body unreachable — proven empirically by inserting a `throw` and watching the cache suite stay green.

| Excluded pattern | Class of equivalence | Why no test can kill it |
|---|---|---|
| `fired.length >= maxCascadeDepth` | boundary-equivalent | `fired` grows by one per hop; `>=` and `==` fire on the same iteration |
| `actual: X.runtimeType.toString(),` | whitespace-only rewrite | mutated source is token-identical after whitespace stripping |
| `return identical(a, b);` / `ZorphyCollections.equals(this.x, other.x)` | symmetric operands | argument swap is unobservable for symmetric operations |
| `zfaDeepEquals(world.payload, real.payload)` | symmetric operands | deep-equals is symmetric in both operands |
| union-root `toWire` `maxDepth = 64` anchor | unreachable code | sealed union dispatches to a leaf; root body never runs |
| `(seed + 248) % 2` / `switch (seed % 10)` | parity / Euclidean-modulo equivalent | `248` even and Dart `%` is Euclidean, so the mutation is unobservable |

The manifest is explicit that these are *measured, not assumed* — the parity claims were verified by exhaustive sweeps over `s in [-500, 500]`, and the reachability claim by a live `throw` experiment. Each proof also names the test that still pins the *real* behavior (e.g. the `>` mutant is killed by the "outruns maxCascadeDepth" test), so an exclusion narrows the mutant set without weakening the behavioral contract.

Sources: [mutation-scope.xml](mutation-scope.xml#L64-L75), [mutation-scope.xml](mutation-scope.xml#L76-L118), [mutation-scope.xml](mutation-scope.xml#L119-L170), [docs/mutation-coverage.md](docs/mutation-coverage.md#L160-L170)

## The Gate: Failing Closed Against a HEAD-Bound Report
`scripts/mutation_gate.sh` is the merge authority, and its entire design is one idea: **a missing, stale or gapped report is a gap, never an assumption**. It diffs the PR's changed `lib/` paths against the merge base, and if any lib source changed it demands a mutation report that kills 100% of the scoped mutants. The gate is deterministic and LLM-free — it parses the committed xunit report, sums `tests`/`failures`/`errors` across every `<testsuite>`, and treats `failures + errors` (undetected survivors + blocked/timeout mutants) as the **not-killed** count that must be exactly zero.

```mermaid
flowchart TD
    S["git diff base..head -- lib/"] --> Q{"lib changed?"}
    Q -->|no, no --require-report| P0["PASS: no lib change"]
    Q -->|yes| R{"xunit report exists?"}
    R -->|no| F1["FAIL: no report"]
    R -->|yes| H{"HTML report exists?"}
    H -->|no| F2["FAIL: no HTML"]
    H -->|yes| M{"mutation-run.head == HEAD?"}
    M -->|no| F3["FAIL: stale report"]
    M -->|yes| C{"every scoped file present or 0/0?"}
    C -->|no| F4["FAIL: gapped report"]
    C -->|yes| T{"tests == 0?"}
    T -->|yes| V["VACUOUS PASS: scaffold"]
    T -->|no| K{"failures + errors == 0?"}
    K -->|no| F5["FAIL: N not killed"]
    K -->|yes| P1["PASS: 100% of N killed"]
```

The **HEAD-binding** step is the subtle one: CI writes a `mutation-run.head` marker after the sweep, and the gate refuses any report whose marker does not equal the commit under review. This closes the "stale report from another commit" hole — a green report generated for a different SHA proves nothing about the current tree. The gate also validates completeness by requiring every scoped `<file>` to appear as a `classname="…"` in the xunit report *or* as a `0 / 0` row in the HTML report, so a file that was silently dropped from the sweep cannot pass by absence.

Sources: [mutation_gate.sh](scripts/mutation_gate.sh#L141-L216), [mutation_gate.sh](scripts/mutation_gate.sh#L255-L271), [mutation_gate.sh](scripts/mutation_gate.sh#L273-L326)

### Sharding: Sweep and Gate Agree by Construction
Because the fully-scoped kernel produces over a thousand mutants and a single sweep can take hours, CI splits the work into six parallel shards. The critical property is that **the sweep and the gate use the same partition function** — `--emit-shard-config i/n` writes the per-shard manifest and `--shard i/n` gates only that shard's slice, both derived from `sorted(files)` with entry `k → shard k % n`. This means a shard's sweep mutates exactly the files its gate validates, with no possibility of drift between the two.

| Shard concern | Mechanism | Guarantee |
|---|---|---|
| Partition | `sorted targets`, entry `k → k % n` | deterministic, identical for sweep & gate |
| Sweep config | `--emit-shard-config i/n <out.xml>` | shard mutates only its owned files |
| Gate scope | `--shard i/n` | validates only its own slice |
| Aggregate | `mutation_gate` job diffs union vs manifest | union == scope exactly |
| Freshness | per-shard `mutation-run.head` vs HEAD | no stale shard artifact |

Sources: [mutation_gate.sh](scripts/mutation_gate.sh#L80-L86), [mutation_gate.sh](scripts/mutation_gate.sh#L106-L139), [ci.yaml](.github/workflows/ci.yaml#L61-L147), [ci.yaml](.github/workflows/ci.yaml#L176-L194)

## Survivor Triage: Turning a Red Gate into a Kill-List
A failing gate is only useful if the next kill-test is obvious. The triage loop has three parts: the **survivor summarizer** that echoes non-killed rows to the job log, the **coverage ledger** that tracks which files are unswept and in what order they close, and the **inventory guard** that makes the "every lib source is in scope" rule mechanical. Together they make a red gate *self-serve* — no local reproduction required.

```mermaid
graph LR
    A["mutation_gate.sh red"] --> B["summarize_mutation_survivors.sh<br/>prints classname :: name rows"]
    B --> C["engineer reads the<br/>non-killed list"]
    C --> D["writes the kill-test"]
    D --> E["gate green"]
    F["docs/mutation-coverage.md"] -->|tracks unswept files & order| C
    G["mutation_scope_inventory_test.dart"] -->|fails on gap or ghost| H["manifest stays complete"]
```

### The Survivor Summarizer
`summarize_mutation_survivors.sh` reads the committed xunit report(s) and prints every non-passing row as `classname :: name`. It is deliberately careful about vocabulary: per `mutation_test` 1.8.1, an **Undetected** mutant emits `<failure>`, while **Timeout/NotCovered** emit `<error>`, so the union of failure/error rows is reported as **"non-killed"** rather than "survivors" — keeping true survivors (undetected) distinct from blocked mutants. It only reads and prints; it never alters the gate's exit status, and it distinguishes an empty glob (no report) from a genuine zero so a red job never prints a misleading "0 non-killed".

Sources: [summarize_mutation_survivors.sh](scripts/summarize_mutation_survivors.sh#L1-L22), [summarize_mutation_survivors.sh](scripts/summarize_mutation_survivors.sh#L26-L54), [ci.yaml](.github/workflows/ci.yaml#L137-L147)

### The Coverage Ledger
`docs/mutation-coverage.md` is the human-facing tracker that records where the "every lib source is in scope" rule is *not yet* satisfied and the order in which gaps close. Its method is one file = one commit = one stacked draft PR, and it maintains an **expected mutant census** so that a gate log reporting a different number is itself a signal that a file silently left the sweep. The ledger records the climb `448 → 464 → 466 → 495 → 630 → 1382` and the independent verification that a pristine tree yields `Found 1382 mutations in 38 source files!` — 1400 raw minus the 18 swallowed by `<exclude>`.

| After | Expected `100% of N mutants killed` |
|---|---|
| master `8f7315c` | 448 |
| row 1 (`result.dart`, 16) | 464 |
| row 2 (`app_failure.dart`, 2) | 466 |
| row 3 (`async_slice.zorphy.dart`, 31 − 2 excluded) | 495 |
| row 4 (`cache_policy.zorphy.dart`, 136 − 1 excluded) | 630 |
| row 5 (`app_failure.zorphy.dart`, 753 − 1 root-`toWire`) | 1382 |

Sources: [mutation-coverage.md](docs/mutation-coverage.md#L1-L16), [mutation-coverage.md](docs/mutation-coverage.md#L106-L130), [mutation-coverage.md](docs/mutation-coverage.md#L149-L158)

### The Inventory Guard
`test/release/mutation_scope_inventory_test.dart` is the capstone that makes the AGENTS.md rule mechanical. It walks `lib/**/*.dart` and fails when any source is missing from the manifest (`missingFromScope`) or when a manifest entry names a file that no longer exists (`ghostTargets`). Crucially it carries **"the guard is not vacuous"** probes for the exact shapes that matter — an unlisted source, a generated part whose library *is* listed (the precise hole `mutation_test` leaves open, since a `part` file does not ride along with its library), and a manifest entry pointing at a deleted file. The test explicitly warns *not* to align its list with `check_coverage.sh`, which excludes generated parts for a different, technical reason.

Sources: [mutation_scope_inventory_test.dart](test/release/mutation_scope_inventory_test.dart#L5-L33), [mutation_scope_inventory_test.dart](test/release/mutation_scope_inventory_test.dart#L71-L115), [AGENTS.md](AGENTS.md#L21-L21)

## The Meta-Gate: Proving the Gate Refuses What It Must
The entire "100% mutant-free" claim rests on `mutation_gate.sh` refusing to pass — so `test/release/mutation_gate_test.dart` drives the **real script** (bash, in a throwaway git repo) against minimal fixtures and checks both the exit code *and* the message. A silent `exit 0` is treated as a failure of the gate, not a pass. The fixtures cover every refusal path: a lib change with no report, a missing HTML report, a missing run marker, a report bound to another commit, a survivor, a blocked mutant, a scoped file missing from the report, and an invalid base ref — plus the pass paths (document-only exemption, `--require-report`, all-killed, loud vacuous pass, and a `0 / 0` scoped source).

| Fixture mode | Expected gate verdict | Message asserted |
|---|---|---|
| no report | exit 1 | `no mutation report at` |
| no HTML | exit 1 | `HTML completeness report is missing` |
| no head marker | exit 1 | `mutation run marker is missing` |
| wrong head | exit 1 | `does not match HEAD` |
| survivor | exit 1 | `1 mutant(s) of 4 NOT killed` |
| blocked | exit 1 | `0 undetected + 1 blocked/timeout` |
| missing file | exit 1 | `does not include every scoped source file` |
| invalid base | exit 2 | `git diff … failed` |
| test-only | exit 0 | `no lib/ change … — pass` |
| zero | exit 0 | `VACUOUS PASS — 0 mutants` |

Sources: [mutation_gate_test.dart](test/release/mutation_gate_test.dart#L5-L19), [mutation_gate_test.dart](test/release/mutation_gate_test.dart#L120-L231), [mutation_gate_test.dart](test/release/mutation_gate_test.dart#L233-L353)

## Fleet Version Locking: One Version Line Across Three Layers
The release side of the mission is governed by a **mono-version lock**: `zuraffa_core` (Layer 1), `zuraffa_codegen` (Layer 2) and `zuraffa` (Layer 3) all move together on the `8.0.0-dev.N` prerelease line, and the v8 fleet shares one version number across every package. The dependency floor follows the same line — `zorphy` / `zorphy_annotation` `^3.0.x`, **never** `^2.x`. A release is cut by the fleet's own mono-version scripts (`update_fleet.sh` / `publish_fleet.sh`), not by a hand-edited `pubspec.yaml` version bump.

```mermaid
graph TD
    subgraph "v8 fleet — one version number"
        L1["Layer 1: zuraffa_core<br/>8.0.0-dev.N (this repo)"]
        L2["Layer 2: zuraffa_codegen<br/>8.0.0-dev.N"]
        L3["Layer 3: zuraffa<br/>8.0.0-dev.N"]
    end
    L1 -->|version-locked| L2
    L2 -->|version-locked| L3
    F["zorphy / zorphy_annotation ^3.0.x<br/>dependency floor"] --> L1
    S["update_fleet.sh / publish_fleet.sh<br/>mono-version carrier"] -.->|cuts the release| L1
```

### Why Standalone Publish Is Safe Under the Lock
`zuraffa_core` is *not* in `publish_fleet.sh`'s hardcoded `INVENTORY`, so it publishes **standalone** via `scripts/publish.sh` (or `dart pub publish --force`), and `--only zuraffa_core` against the fleet script is a hard error. This is safe with respect to the version lock because `zuraffa_codegen` declares `zuraffa_core: ^8.0.0-dev.3`, and a caret range on a prerelease admits `>=8.0.0-dev.3 <9.0.0` — so a newly published core at `8.0.0-dev.4` already satisfies an already-published codegen. Publishing core ahead of its siblings is **additive; it never forces them**. The three-layer parity gate that `publish_fleet.sh` normally runs does not execute on the standalone path, so the layer-compatibility reasoning above is the manual substitute.

| Release concern | Rule | Evidence |
|---|---|---|
| Version line | `8.0.0-dev.N` prerelease only | `pubspec.yaml`, `AGENTS.md` |
| Dependency floor | `zorphy` `^3.0.x`, never `^2.x` | `pubspec.yaml`, `AGENTS.md` |
| Publish path | standalone (`scripts/publish.sh`) | `PUBLISH.md`, `publish.sh` |
| Fleet inventory | excludes `zuraffa_core` | `PUBLISH.md` |
| Tag convention | `v<version>` | `PUBLISH.md`, `publish.sh` |
| Carrier | cut by `update_fleet.sh`/`publish_fleet.sh` | `CHANGELOG.md`, `README.md` |

Sources: [pubspec.yaml](pubspec.yaml#L1-L19), [PUBLISH.md](PUBLISH.md#L5-L25), [PUBLISH.md](PUBLISH.md#L70-L78), [AGENTS.md](AGENTS.md#L24-L25), [README.md](README.md#L418-L434), [CHANGELOG.md](CHANGELOG.md#L40-L42), [publish.sh](scripts/publish.sh#L1-L23)

## Where to Go Next
You have now traced the full quality-and-release arc. To connect the mutation scope back to the primitives it protects, read [Proof Primitives: Virtual Clock, Leak Detector, Fuzz Runner, Differential Gate](28-proof-primitives-virtual-clock-leak-detector-fuzz-runner-differential-gate) and [Seeded Mutant Harnesses, Proof Suites and the Wire Capability Matrix](29-seeded-mutant-harnesses-proof-suites-and-the-wire-capability-matrix) — the mutant harnesses and wire matrices are exactly the kill-tests the triage loop writes. For the invariants and coverage gates that run alongside the mutation gate on every commit, return to [CI Merge Gates: Invariants, 100% Coverage and Mutation Sweeps](32-ci-merge-gates-invariants-100-coverage-and-mutation-sweeps). And for the codegen seam whose generated parts the scope must reach, see [The Versioned Plugin Contract and Its Pinned ABI](30-the-versioned-plugin-contract-and-its-pinned-abi).