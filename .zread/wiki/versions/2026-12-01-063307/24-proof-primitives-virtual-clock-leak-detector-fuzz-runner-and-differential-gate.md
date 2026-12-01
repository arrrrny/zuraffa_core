A proof is only as strong as the machinery it is built on. If a test reads the wall clock, sleeps to wait for time to pass, hopes the garbage collector runs, hand-lists its malformed inputs, or compares payloads with `==`, then its green is an accident waiting to happen. The Zuraffa kernel answers this with a small, deliberately unglamorous **proof layer**: four deterministic primitives plus one shared comparison rule, each of which removes a single source of nondeterminism from the suite. This page documents those primitives — what they guarantee, what they refuse to claim, and how to wire them together. The seeded-mutant table that sits on top of them is covered separately in [Seeded Mutant Probing with ZfaProofHarness](25-seeded-mutant-probing-with-zfaproofharness.md), and the CI gates that consume their reports in [CI Merge Gates: Invariants, 100% Coverage, and Mutation Testing](26-ci-merge-gates-invariants-100-coverage-and-mutation-testing.md).

Sources: [zfa_proof.dart](../../../../lib/src/proof/zfa_proof.dart#L1-L19)

## The Determinism Contract

Every primitive in this layer is an instance of the same argument, applied to a different hazard. A proof must **replay**: the same inputs, in the same order, must produce the same verdict on any machine, in any process, at any time. Anything that leaks real time, real memory pressure, or real iteration order into a verdict breaks that contract, and a broken contract makes every downstream claim — coverage, mutation kill rate, parity — unfalsifiable.

The layer therefore has a second, subtler rule that is just as important as determinism: **a vacuous pass is not a pass**. Each primitive distinguishes between "I checked and found nothing wrong" and "I had nothing to check." An empty watchlist, an empty corpus, and an empty behavior program all return a green-ish verdict while explicitly refusing to certify anything. This is the design decision that keeps a coverage number honest, and it recurs in all four components.

```mermaid
graph TD
    subgraph Hazard["Nondeterminism source"]
        H1["Wall clock / timers"]
        H2["GC timing"]
        H3["Hand-written malformed inputs"]
        H4["Simulation vs. reality drift"]
        H5["== on collections"]
    end
    subgraph Primitive["Proof primitive"]
        P1["ZfaVirtualClock"]
        P2["ZfaSignalLeakDetector"]
        P3["ZfaBoundaryFuzzRunner"]
        P4["ZfaWorldDifferentialGate"]
        P5["zfaDeepEquals"]
    end
    H1 --> P1
    H2 --> P2
    H3 --> P3
    H4 --> P4
    H5 --> P5
    P4 --> P5
    P1 --> P4
    P2 --> P4
    P3 --> P4
```

The arrows matter: the primitives are not four independent utilities. The differential gate is the composition point — its world lane is where a virtual clock and injected storms live, and its payload comparison is only correct because `zfaDeepEquals` exists.

Sources: [zfa_proof.dart](../../../../lib/src/proof/zfa_proof.dart#L1-L12), [zfa_deep_equals.dart](../../../../lib/src/proof/zfa_deep_equals.dart#L1-L9)

## ZfaVirtualClock: Time Without the Wall Clock

`ZfaVirtualClock` is the single time source a proof binds instead of `DateTime.now`. It is a `final class` that is deliberately **not** `@immutable` — like a `Stopwatch`, it is a mutable coordination primitive whose coordinated value is the current instant, observed through `now`. Two constructors cover the two cases a proof needs: `ZfaVirtualClock(seed)` derives the epoch from an integer, and `ZfaVirtualClock.atEpoch(epoch)` pins it explicitly.

The seed derivation is pure integer arithmetic: a fixed base of `2026-01-01T00:00:00Z` (`1767225600000` ms) plus one second per seed unit, masked with `0x7fffffff` so a negative seed folds into the same band. That mask is why `ZfaVirtualClock(-1)` and `ZfaVirtualClock(0x7fffffff)` share an epoch — the derivation is stable across platforms, processes, and runs, which is precisely what a replayable proof requires.

| Member | Contract |
| --- | --- |
| `ZfaVirtualClock(int seed)` | Epoch = base + `(seed & 0x7fffffff)` seconds; pure, platform-stable |
| `ZfaVirtualClock.atEpoch(DateTime epoch)` | Simulated time starts exactly at `epoch` (normalized to UTC) |
| `now` | Current simulated instant; **never** reads the wall clock |
| `elapsed` | `_now.difference(epoch)` — measured from the epoch, not the last advance |
| `advance(Duration by)` | Moves forward only; a non-positive `by` is clamped to zero movement |

The clamp is a small piece of defensive design with an outsized consequence: virtual time can never run backward, so a mis-signed `advance` cannot rewind a proof into an already-passed state. The test suite pins each of these properties individually — stable epoch per seed, the exact base-plus-seconds derivation, negative-seed folding, `atEpoch` pinning, forward-only advance, and `elapsed` accumulating across multiple advances rather than resetting.

Sources: [zfa_virtual_clock.dart](../../../../lib/src/proof/zfa_virtual_clock.dart#L1-L58), [zfa_virtual_clock_test.dart](../../../../test/unit/proof/zfa_virtual_clock_test.dart#L5-L63)

## ZfaSignalLeakDetector: Proving an Island Was Reclaimed

The reactive graph is owner-keyed: the owner is the single GC root of its island, so when the owner dies, its signals, computeds, effects, and subscription links must all be reclaimed with it (see [Owner-Keyed Reactive Graph: ZfaSignal, ZfaComputed, and ZfaEffect](12-owner-keyed-reactive-graph-zfasignal-zfacomputed-and-zfaeffect.md)). `ZfaSignalLeakDetector` proves that claim without confounding it with GC timing.

It holds only `WeakReference`s to the watched nodes. The caller drops every strong reference, supplies a `ZfaCollectionPressure` callback that provokes a collection, and `verify` reports which watched nodes are still reachable — by **index in watch order**, not by identity, so a report is a stable, comparable artifact. `unwatch` takes the node rather than an index, which removes positional state as a failure mode: the only way to stop watching something is to name it.

The critical design choice is that **the detector never decides whether a collection happened**. The Dart VM exposes no `System.gc`, so the pressure callback is the caller's responsibility, and the standard probe pattern allocates until a sentinel weak reference clears, yielding to the event loop between rounds. A GC hiccup is therefore reported as inconclusive by the caller (a skipped test), never as a leak. This is what keeps the detector from flaking on a busy CI runner.

`ZfaLeakReport` encodes the vacuous-pass rule directly in its two verdict getters:

| Getter | Meaning |
| --- | --- |
| `passed` | `retained.isEmpty` — nothing survived, **including** the case where nothing was watched |
| `certified` | `watchedCount > 0 && retained.isEmpty` — a real island was watched and fully reclaimed |
| `retainedCount` | Number of watched nodes still reachable |

The tests exercise exactly this distinction: an empty watchlist yields `passed == true` but `certified == false`, and a pinned node yields `retained == [0]`, `passed == false`.

Sources: [zfa_signal_leak_detector.dart](../../../../lib/src/proof/zfa_signal_leak_detector.dart#L1-L96), [zfa_signal_leak_detector_test.dart](../../../../test/unit/proof/zfa_signal_leak_detector_test.dart#L26-L107)

## ZfaBoundaryFuzzRunner: Coverage Derived From the Descriptor

Trust boundaries are where a malformed payload must never become a raw `TypeError` or, worse, an accepted entity. `ZfaBoundaryFuzzRunner<T extends ZorphyEntityBase>` attacks an entity's generated wire boundary with cases that are **derived mechanically from the descriptor**, never from a hand-written list — so a newly added field cannot ship without its boundary cases.

For each corpus entry the runner emits one whole-document `empty-document` case at pointer `/`, then for every field in `ZorphyEntityDescriptor.fields` three malformed variants: `missing` (field removed), `null` (field set to null), and `wrong-type` (field set to a value of the wrong runtime kind). A case is *clean* when the boundary refuses it with a typed `ZorphyBoundaryResult` error; it is a *leak* when the boundary accepts it.

| Report member | Meaning |
| --- | --- |
| `rows` | Every case outcome, in stable document order |
| `rejected` | Corpus entries that could not seed cases (with reason) |
| `cleanCases` / `leakedCases` | Cases refused / wrongly accepted |
| `passed` | `rows.isNotEmpty && leakedCases == 0 && rejected.isEmpty` |

Two details deserve attention. First, the wrong-type sentinel is **derived from the seed value's own runtime type** — `String → 0`, `num → 'not-a-number'`, `bool → 'not-a-boolean'`, `List → {}`, `Map → []` — because a fixed sentinel like `{}` is a *valid* wire value for an object- or map-typed field and would produce a spurious leak. A null seed value falls through to the map catch-all. Second, case ids are `BF-<corpusIndex>-<route with / replaced by :>`, which makes them stable, unique, and collision-free across corpus entries; repeated `run()` calls produce identical ids in identical order.

The constructor refuses an empty corpus with an `ArgumentError` rather than reporting a vacuous green, and a malformed seed is recorded as a `ZfaFuzzRejection` that fails the run. The negative fixture in the test suite — a `_LeakyDescriptor` whose `fromWire` accepts everything — confirms the runner reports `leakedCases == rows.length` instead of passing.

Sources: [zfa_boundary_fuzz_runner.dart](../../../../lib/src/proof/zfa_boundary_fuzz_runner.dart#L91-L213), [zfa_boundary_fuzz_runner_test.dart](../../../../test/unit/proof/zfa_boundary_fuzz_runner_test.dart#L20-L146)

## ZfaWorldDifferentialGate: Parity Between Simulation and Reality

The gate is the composition point of the layer. It executes every `ZfaDifferentialBehavior` **twice** — once through its `world` binding (virtual clock, latency bands, failure storms) and once through its `real` binding (the direct harness, no world semantics) — then classifies the pair. Each binding's outcome is captured by `ZfaDiffOutcome.of`, which turns a throw into a red lane whose payload is the thrown object; the gate compares outcomes, never raw exceptions, so no behavior can crash the gate itself.

| Class | Condition | Reading |
| --- | --- | --- |
| `parity` | Green in both lanes, payloads deeply equal | The simulation did not corrupt the functional outcome |
| `stormProof` | World red, real green, `expectWorldRed == true` | The declared failure storm fired as scheduled |
| `drift` | Everything else | Undeclared world red, red in both, real-only red, or green-with-different-payloads |

The `expectWorldRed` flag is what makes failure injection honest rather than convenient. A behavior declared to land an honest red is `stormProof` only when the world red *actually fires* and the real lane is green; a declared storm that never fires is collected into `unrehearsedStorms` and **fails the gate**. Unrehearsed failure semantics are a finding, not a pass.

Payload comparison is delegated to `zfaDeepEquals`, the single structural comparison the whole proof layer shares. `==` on a `List` or `Map` is identity, so two structurally-equal collections would compare unequal and a correct behavior would be misclassified as drift. Because both the parity gate and the mutant harness call this one function, they cannot drift apart on what "equal" means.

Finally, `ZfaDiffReport` separates the verdict from the strength of the evidence: `verdict` is `pass` when nothing drifted, but `provesBehaviors` additionally requires `rows.isNotEmpty`. An empty program is a **vacuous pass** — green, and explicitly claiming nothing.

Sources: [zfa_world_differential_gate.dart](../../../../lib/src/proof/zfa_world_differential_gate.dart#L128-L218), [zfa_deep_equals.dart](../../../../lib/src/proof/zfa_deep_equals.dart#L1-L28), [zfa_world_differential_gate_test.dart](../../../../test/unit/proof/zfa_world_differential_gate_test.dart#L40-L157)

## Composing the Primitives

In practice these four objects appear together in a single proof run. The virtual clock supplies deterministic time to the world lane; the leak detector certifies that the reactive islands a behavior created are reclaimed; the fuzz runner proves the entity boundaries the behavior crosses; and the differential gate ties the world and real lanes together and reports a single verdict.

```mermaid
sequenceDiagram
    participant P as Proof run
    participant VC as ZfaVirtualClock
    participant LD as ZfaSignalLeakDetector
    participant FR as ZfaBoundaryFuzzRunner
    participant DG as ZfaWorldDifferentialGate
    P->>VC: ZfaVirtualClock(seed)
    P->>LD: watch(island nodes)
    P->>FR: run() over corpus
    FR-->>P: ZfaFuzzReport (passed?)
    P->>DG: run(behaviors with world/real bindings)
    DG->>VC: world lane advances simulated time
    DG-->>P: ZfaDiffReport (verdict, unrehearsedStorms)
    P->>LD: verify(pressure)
    LD-->>P: ZfaLeakReport (certified?)
```

The executable example demonstrates the smallest possible composition — a seeded clock advanced by five minutes, alongside a deadline check — which is the shape every larger proof follows.

Sources: [zfa_proof.dart](../../../../lib/src/proof/zfa_proof.dart#L1-L19), [zuraffa_core_example.dart](../../../../example/bin/zuraffa_core_example.dart#L282-L295)

## Where to Go Next

With the primitives understood, the next step is the table that consumes them: [Seeded Mutant Probing with ZfaProofHarness](25-seeded-mutant-probing-with-zfaproofharness.md) shows how `ZfaProofHarness` runs each mutant's original and mutated variants and uses `zfaDeepEquals` to decide which probes actually killed. From there, [CI Merge Gates: Invariants, 100% Coverage, and Mutation Testing](26-ci-merge-gates-invariants-100-coverage-and-mutation-testing.md) wires these reports into the merge pipeline. For the reactive graph whose leaks the detector certifies, return to [Owner-Keyed Reactive Graph: ZfaSignal, ZfaComputed, and ZfaEffect](12-owner-keyed-reactive-graph-zfasignal-zfacomputed-and-zfaeffect.md); for the entity descriptors the fuzz runner walks, see [Reflection-Free Entity Descriptors and ZfaTypeRegistry](14-reflection-free-entity-descriptors-and-zfatyperegistry.md).