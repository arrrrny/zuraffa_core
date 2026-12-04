A green test is only evidence if it could have been red. The Zuraffa kernel's proof layer (rule **ZFC-016**) is the small set of deterministic instruments that make that possible: a clock that never reads the wall, a leak detector that never guesses about garbage collection, a fuzz runner whose cases are derived from the entity descriptor rather than typed by hand, and a differential gate that refuses to let a simulation drift away from reality unnoticed. This page dissects each primitive's contract, the failure mode it removes, and the single rule all four share — **a vacuous pass is not a pass**. The seeded-mutant table and the release certification that consume these instruments are covered separately in [Seeded Mutant Harnesses, Proof Suites and the Wire Capability Matrix](29-seeded-mutant-harnesses-proof-suites-and-the-wire-capability-matrix).

Sources: [zfa_proof.dart](lib/src/proof/zfa_proof.dart#L1-L21)

## The Determinism Contract: Five Hazards, Five Instruments

Every primitive here is the same argument applied to a different source of nondeterminism. A proof must **replay**: identical inputs in identical order must yield an identical verdict on any machine, in any process, at any time. Anything that leaks real time, real collection timing, hand-authored input lists, or identity-based collection comparison into a verdict breaks replay, and a verdict that cannot replay is not evidence. The layer therefore maps each hazard to exactly one instrument, and the instruments are not independent utilities — the differential gate is their composition point, and its payload comparison is only correct because the shared structural-equality helper exists.

```mermaid
graph TD
    subgraph Hazard["Nondeterminism source"]
        H1["Wall clock / real timers"]
        H2["GC timing"]
        H3["Hand-written malformed inputs"]
        H4["Simulation vs. reality drift"]
        H5["== on collections is identity"]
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
    P1 --> P4
    P2 --> P4
    P3 --> P4
    P5 --> P4
```

The arrows are dependency, not decoration: the gate's **world lane** is where a virtual clock and injected failure storms live, and its parity classification calls `zfaDeepEquals` on the two lane payloads. The second rule the layer enforces is subtler and equally load-bearing — each instrument distinguishes *"I checked and found nothing wrong"* from *"I had nothing to check"*, and only the first is allowed to be reported as strength.

Sources: [zfa_proof.dart](lib/src/proof/zfa_proof.dart#L3-L12), [zfa_deep_equals.dart](lib/src/proof/zfa_deep_equals.dart#L1-L9)

## ZfaVirtualClock: Simulated Time Without the Wall Clock

`ZfaVirtualClock` is the single time source a proof binds instead of `DateTime.now`. It is a `final class` that is deliberately **not** `@immutable`: like a `Stopwatch` it is a mutable coordination primitive, and the value it coordinates is the current instant, read through `now`. That distinction matters for reviewers scanning for immutability violations — the class is intentionally exempt because mutating simulated time is its entire purpose. Two constructors cover the two ways a proof needs time pinned: `ZfaVirtualClock(seed)` derives a stable epoch from an integer, and `ZfaVirtualClock.atEpoch(epoch)` starts simulated time at an explicitly chosen instant, normalized to UTC on the way in so a local-time `DateTime` can never shift the epoch.

The seed derivation is pure integer arithmetic with no platform input whatsoever: a fixed base of `2026-01-01T00:00:00Z` (`1767225600000` ms) plus one second per seed unit, masked with `0x7fffffff` so a negative seed folds into the same 31-bit band. The mask is why `ZfaVirtualClock(-1)` and `ZfaVirtualClock(0x7fffffff)` are asserted to share an epoch — a fuzzer or a hash-derived seed can hand you any `int`, and all of them must map to a reproducible instant rather than an exception or a platform-dependent date.

| Member | Contract |
| --- | --- |
| `ZfaVirtualClock(int seed)` | Epoch = base + `(seed & 0x7fffffff)` seconds, UTC; pure and platform-stable |
| `ZfaVirtualClock.atEpoch(DateTime epoch)` | Simulated time starts exactly at `epoch.toUtc()` |
| `now` | Current simulated instant; **never** consults the wall clock or a timer |
| `elapsed` | `_now.difference(epoch)` — measured from the epoch, not from the last `advance` |
| `advance(Duration by)` | Moves forward only; a non-positive `by` is clamped to zero movement and returns the unchanged instant |

The clamp on `advance` is a small piece of defensive design with an outsized consequence: virtual time can never run backward, so a mis-signed duration — a `-` where a `+` was meant, a subtraction that underflowed — cannot rewind a proof into an already-passed state. `elapsed` being anchored to the epoch rather than to the previous call is the other half of that guarantee: two `advance` calls of 1500 ms and 500 ms report two seconds total, not one, so splitting a jump across calls cannot change what a deadline check observes. The unit suite pins each property in isolation — stable epoch per seed, the exact base-plus-seconds arithmetic, negative-seed folding, the non-positive clamp, and epoch-relative `elapsed` — which is precisely the shape a mutation sweep needs to kill an altered constant or a flipped comparison.

Sources: [zfa_virtual_clock.dart](lib/src/proof/zfa_virtual_clock.dart#L13-L57), [zfa_virtual_clock_test.dart](test/unit/proof/zfa_virtual_clock_test.dart#L6-L63)

## ZfaSignalLeakDetector: Weak References and the Vacuous-Pass Line

The reactive graph is owner-keyed: a global `Expando` holds each owner's node list weakly, and every node keeps a `WeakReference` back to its owner, so the owner is the single GC root of its island and the whole island — signals, computeds, effects and their subscription links — must become unreachable the moment the owner dies. Proving that claim requires observing reclamation, and the only honest way to observe reclamation in the Dart VM is a `WeakReference` plus a collection the *caller* provoked. `ZfaSignalLeakDetector` holds nothing but `WeakReference<Object>` to the nodes it watches; the caller drops every strong reference, runs a `ZfaCollectionPressure` pass, and `verify` reports which watched nodes are still reachable.

The separation of concerns is the design's core. The Dart VM exposes no `System.gc`, so the detector **never decides whether a collection happened** — the pressure callback is a `Future<void> Function()` supplied by the caller, and keeping provocation outside the detector means one provocation yields one verdict instead of a verdict that depends on when the runner happened to schedule a collection. A GC hiccup is therefore never reported as a leak: the standard probe pattern allocates in rounds until a sentinel weak reference clears, yielding to the event loop between rounds, and returns whether collection was actually observed so a test can mark itself inconclusive rather than red.

| Report member | Meaning |
| --- | --- |
| `watchedCount` | How many nodes were watched when the verdict was taken |
| `retained` | Indexes (in watch order) of watched nodes still reachable; unmodifiable |
| `retainedCount` | `retained.length` |
| `passed` | `retained.isEmpty` — nothing survived, **including** the case where nothing was watched |
| `certified` | `watchedCount > 0 && retained.isEmpty` — a real island was watched and fully reclaimed |

`passed` and `certified` encode the vacuous-pass rule directly in the type. An empty watchlist returns `passed == true` and `certified == false`, and the tests assert exactly that pairing, so a proof that forgot to `watch` anything cannot claim a certification. Reporting by **index in watch order** rather than by identity is the other deliberate choice: `unwatch` takes the node itself and removes by `identical`, so the detector carries no positional state to get wrong, while the report stays a stable, comparable snapshot that later collections cannot mutate.

Sources: [zfa_signal_leak_detector.dart](lib/src/proof/zfa_signal_leak_detector.dart#L5-L95), [zfa_signals.dart](lib/src/signals/zfa_signals.dart#L10-L16), [zfa_signal_leak_detector_test.dart](test/unit/proof/zfa_signal_leak_detector_test.dart#L26-L107)

## ZfaBoundaryFuzzRunner: Coverage Derived From the Descriptor

Trust boundaries are where a malformed payload must never become a raw `TypeError` or, worse, a silently accepted entity. `ZfaBoundaryFuzzRunner<T extends ZorphyEntityBase>` attacks an entity's generated wire boundary with cases **derived mechanically from `ZorphyEntityDescriptor.fields`** — never from a hand-written list — so a newly added field cannot ship without its boundary cases. For each usable corpus entry the runner emits one whole-document `empty-document` case at pointer `/`, then for every descriptor field three malformed variants, giving a case matrix whose size is a function of the type, not of anyone's memory.

| Category | Wire construction | Pointer |
| --- | --- | --- |
| `empty-document` | `const <String, Object?>{}` | `/` |
| `missing` | `Map.of(seed)..remove(fieldName)` | `/<field>` |
| `null` | `{...seed, fieldName: null}` | `/<field>` |
| `wrong-type` | `{...seed, fieldName: _wrongTypeFor(seed[fieldName])}` | `/<field>` |

The `wrong-type` sentinel is the subtle part, and it is derived from the **seed value's own runtime type** rather than being a fixed constant, because a fixed sentinel is sometimes a *valid* wire value: `{}` is perfectly acceptable for an object- or map-typed field, so a boundary that correctly accepts it would be scored as a spurious leak. The derivation therefore produces a value of a kind the field is demonstrably not holding — `String → 0`, `num → 'not-a-number'`, `bool → 'not-a-boolean'`, `List → {}`, `Map → []`, and a `null` seed value (whose runtime type carries no information) falls through to the map catch-all. The test suite pins both the exact sentinel literals and the object-typed-field case, since a sign-flipped or type-swapped mutant in this table would otherwise survive.

| Report member | Meaning |
| --- | --- |
| `rows` | Every case outcome, in stable document order |
| `rejected` | Corpus entries that could not seed cases, with a reason string |
| `corpusSize` | How many corpus entries the runner was given |
| `cleanCases` / `leakedCases` | Cases refused / wrongly accepted |
| `passed` | `rows.isNotEmpty && leakedCases == 0 && rejected.isEmpty` |

Two properties make the run trustworthy rather than merely green. First, an unusable seed is a **failed seed, not a silent skip**: a corpus entry the descriptor cannot round-trip is recorded as a `ZfaFuzzRejection` and contributes no cases, and any rejection fails `passed` — a malformed seed cannot prove a boundary. Second, an empty corpus is refused at construction with `ArgumentError.value(corpus, 'corpus', 'must not be empty')` rather than reported as a vacuous pass. Case ids are stable and collision-free by construction (`BF-<corpusIndex>-<route with / replaced by :>`), so the same descriptor and corpus produce byte-identical reports across runs, and repeated `run()` calls are equal. One precise caveat for advanced readers: refusal is scored as `!descriptor.fromWire(wire).isOk` — the runner never inspects the error variant, so "refused with a *typed* error" is a property of the descriptor under test, and a boundary that throws instead of returning an `Err` escapes `run()` as an exception rather than being counted as a clean case.

Sources: [zfa_boundary_fuzz_runner.dart](lib/src/proof/zfa_boundary_fuzz_runner.dart#L3-L213), [zfa_boundary_fuzz_runner_test.dart](test/unit/proof/zfa_boundary_fuzz_runner_test.dart#L20-L201)

## zfaDeepEquals: The Single Structural Comparison

`zfaDeepEquals` is a nine-line function that exists because `==` on a `List` or `Map` in Dart is identity. Proof payloads are routinely nested lists and maps, so two structurally equal collections returned by two lanes would compare unequal and a correct behavior would be misclassified as drift — a false red that trains reviewers to ignore the gate. The helper short-circuits on `identical`, then recurses through maps by length plus key membership plus per-key equality, through lists by length plus per-index equality, and falls back to `a == b` for scalars. Because it is shared, the parity gate and the seeded-mutant harness cannot drift apart on what "equal" means: both the differential gate's payload comparison and the harness's killed/survived decision route through this one function, so a change to equality semantics lands in one place or does not land at all.

Sources: [zfa_deep_equals.dart](lib/src/proof/zfa_deep_equals.dart#L1-L28), [zfa_world_differential_gate.dart](lib/src/proof/zfa_world_differential_gate.dart#L185-L188)

## ZfaWorldDifferentialGate: Parity, Storm-Proof, Drift

The gate is where the other primitives meet. It executes every `ZfaDifferentialBehavior` **twice** — once through its `world` binding (virtual clock, latency bands, injected failure storms) and once through its `real` binding (the direct adapter harness, no world semantics) — then classifies the pair. Each binding is run inside `ZfaDiffOutcome.of`, a `try`/`catch on Object` wrapper that turns a throw into a red lane whose payload is the thrown object; this is what makes the gate **total**, since no behavior can crash the instrument that is judging it. Payload equality is computed only when both lanes are green, and always via `zfaDeepEquals`.

```mermaid
flowchart TD
    A["run behavior.world / behavior.real"] --> B{"world passed?"}
    B -- "no" --> C{"real passed AND expectWorldRed?"}
    C -- "yes" --> D["stormProof"]
    C -- "no" --> E["drift"]
    B -- "yes" --> F{"real passed?"}
    F -- "no" --> E
    F -- "yes" --> G{"zfaDeepEquals(world, real)?"}
    G -- "yes" --> H["parity"]
    G -- "no" --> E
    D --> I{"expectWorldRed AND world passed?"}
    H --> I
    E --> I
    I -- "yes" --> J["record unrehearsed storm → verdict drift"]
    I -- "no" --> K["keep row verdict"]
```

| Class | Condition | Reading |
| --- | --- | --- |
| `parity` | Green in both lanes, payloads deeply equal | The simulation did not corrupt the functional outcome |
| `stormProof` | World red, real green, `expectWorldRed == true` | The declared failure storm fired exactly as scheduled |
| `drift` | Everything else | Undeclared world red, red in both lanes, real-only red, or green-with-different-payloads |

`expectWorldRed` is what makes failure injection honest rather than convenient. A behavior declared to land an honest red is `stormProof` only when the world red *actually fires* and the real lane is green; a declared storm that never fires is collected into `unrehearsedStorms`, `stormsRehearsed` becomes false, and the run's verdict is forced to `ZfaDiffVerdict.drift` even though no row individually drifted. Unrehearsed failure semantics are treated as a finding, not a pass — the gate assumes you meant to inject the storm and noticed you didn't.

Sources: [zfa_world_differential_gate.dart](lib/src/proof/zfa_world_differential_gate.dart#L5-L218), [zfa_world_differential_gate_test.dart](test/unit/proof/zfa_world_differential_gate_test.dart#L20-L157)

## The Vacuous-Pass Rule as a Cross-Cutting Invariant

The most important thing to internalize about this layer is that "green" and "proven" are deliberately different getters. Each instrument reports what it observed and separately reports whether it had enough material to observe anything, and only the second claim is a certification. A CI job that reads the wrong getter will pass forever while proving nothing.

| Instrument | "Nothing wrong" signal | "Nothing checked" guard | Guard site |
| --- | --- | --- | --- |
| `ZfaLeakReport` | `passed` (`retained.isEmpty`) | `certified` requires `watchedCount > 0` | Report getter |
| `ZfaFuzzReport` | `leakedCases == 0` | `passed` requires `rows.isNotEmpty && rejected.isEmpty` | Report getter |
| `ZfaBoundaryFuzzRunner` | — | Empty corpus throws `ArgumentError` | Constructor |
| `ZfaDiffReport` | `verdict == ZfaDiffVerdict.pass` | `provesBehaviors` requires `rows.isNotEmpty` | Report getter |
| `ZfaDiffReport` (storms) | `stormsRehearsed` | Declared-but-unfired storm forces `drift` | `run()` aggregation |

Sources: [zfa_signal_leak_detector.dart](lib/src/proof/zfa_signal_leak_detector.dart#L32-L40), [zfa_boundary_fuzz_runner.dart](lib/src/proof/zfa_boundary_fuzz_runner.dart#L84-L119), [zfa_world_differential_gate.dart](lib/src/proof/zfa_world_differential_gate.dart#L117-L125)

## Composing the Primitives in a Proof Run

In a real proof the four objects appear together, each covering the others' blind spot. The virtual clock supplies deterministic time to the world lane; the fuzz runner proves the entity boundaries the behavior's payloads cross; the differential gate proves the world lane did not change the functional outcome; and the leak detector certifies that the reactive islands the run created were actually reclaimed. The kernel's self-checking example is the smallest complete composition of that shape, and it is the recommended template to copy.

```mermaid
sequenceDiagram
    participant P as Proof run
    participant VC as ZfaVirtualClock
    participant FR as ZfaBoundaryFuzzRunner
    participant DG as ZfaWorldDifferentialGate
    participant LD as ZfaSignalLeakDetector
    P->>VC: ZfaVirtualClock(seed)
    P->>FR: run() over descriptor + corpus
    FR-->>P: ZfaFuzzReport (passed?)
    P->>DG: run(behaviors with world/real bindings)
    DG->>VC: world lane reads now / advances
    DG-->>P: ZfaDiffReport (verdict, unrehearsedStorms)
    P->>LD: watch(island nodes) then verify(pressure)
    LD-->>P: ZfaLeakReport (certified?)
```

Two composition idioms are worth copying verbatim. First, the virtual clock is the natural backing for a `ClockService` provider: wrapping it in a small adapter whose `sleep` merely calls `advance` gives an entire generated flow deterministic time without changing the flow's code, which is exactly how the example wires its fake service set. Second, the leak detector is exercised but never *asserted* in the example's main path, because collection timing is genuinely nondeterministic — the honest pattern is to watch, verify, and let the unit test (with its probe-based pressure callback) carry the certification claim.

Sources: [zuraffa_core_example.dart](example/bin/zuraffa_core_example.dart#L1147-L1219), [zuraffa_core_example.dart](example/bin/zuraffa_core_example.dart#L140-L165), [zfa_services.dart](lib/src/service/zfa_services.dart#L11-L23)

## Verification and Surface Guarantees

These primitives are part of the kernel's allowlisted public surface, so their availability is itself a release gate: `public_surface_test.dart` constructs a seeded clock and asserts `advance` moves it, watches and verifies through the leak detector, runs an empty differential program and asserts `verdict == pass` **with** `provesBehaviors == false`, and runs a real fuzz pass over the generated `Product` descriptor. The proof files are also enumerated in the mutation manifest, where they are recorded as reporting zero mutants — the instruments are hand-written kernel code whose correctness is argued by their own unit suites rather than by a mutation sweep over themselves.

Sources: [public_surface_test.dart](test/release/public_surface_test.dart#L249-L287), [mutation-scope.xml](mutation-scope.xml#L38-L46)

## Where to Go Next

With the primitives understood, the next step is the table that consumes them: [Seeded Mutant Harnesses, Proof Suites and the Wire Capability Matrix](29-seeded-mutant-harnesses-proof-suites-and-the-wire-capability-matrix) shows how `ZfaProofHarness` runs each mutant's `original` and `mutant` variants and uses the same `zfaDeepEquals` to decide which probes a defect survives, and how `ZfaProofSuite` turns that into a CI certification. For the reactive-island semantics the leak detector proves, read [The Owner-Keyed Reactive Graph: Signal, Computed and Effect](13-the-owner-keyed-reactive-graph-signal-computed-and-effect); for the seeded adapters and injected faults the world lane is built from, read [Store Adapters, Deterministic Seeding and Fault Injection](17-store-adapters-deterministic-seeding-and-fault-injection); and for the gates that run all of this on merge, read [CI Merge Gates: Invariants, 100% Coverage and Mutation Sweeps](32-ci-merge-gates-invariants-100-coverage-and-mutation-sweeps).