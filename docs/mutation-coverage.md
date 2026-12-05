# Mutation coverage — the road to a 100% mutant-free kernel

Companion to `mutation-scope.xml` (the sweep's single source of truth) and
`scripts/mutation_gate.sh` (the gate). The rule in `AGENTS.md` is that every
`lib/**/*.dart` source is in scope; this document tracks where that rule is not
yet satisfied and the order in which the gaps close.

## Method

One file = one commit = one stacked **draft** PR. A PR that changes `lib/`, the
manifest, or the gate script triggers the full aggregate sweep in
`.github/workflows/ci.yaml` (`mutation_gate`), and that aggregate verdict on the
PR head is the only merge authority — never a local run. Local sweeps are used
only to drive the test-writing loop, with a narrowed test target (a narrowed run
that reports zero survivors implies the full run does too, because the CI sweep
is a superset of those tests).

## Where master stands

`8f7315c` — `mutation_gate: pass — 100% of 448 mutants killed in the mutation
scope` (33 source files, ~28 min of CI wall time). Nothing scoped has a
survivor; the gap is entirely files that never entered the manifest.

Enumerating every `lib/**/*.dart` file with the same rule set gives **1400
mutants across 38 files**. The 33 listed files carry 460 of them (448 survive the
manifest's six `<exclude>` regexes), so **940 mutants in 5 unlisted files are
unswept**:

| File | Mutants | In scope | Status |
|---|---:|---|---|
| `lib/src/failure/result.dart` | 16 | merged — #54 (`2e211fa`) | swept clean: 16/16 killed against `test/unit/result_test.dart` |
| `lib/src/failure/app_failure.dart` | 2 | merged — #55 (`66fc449`) | the line-134 `removeVoidCall2` survivor is killed by a new `Logger('zuraffa_core.failure').onRecord` pin in `test/unit/app_failure_test.dart` |
| `lib/src/state/async_slice.zorphy.dart` | 31 | merged — #56 (`33ce473`) | 29 swept and killed; the other 2 are the symmetric-call `arg2` mutants the manifest already proves equivalent, now actually live |
| `lib/src/cache/cache_policy.zorphy.dart` | 137 | merged — #57 (`cd483ac`) | needed a real kill set: `cache_policy_wire_matrix_test.dart` (42 tests) pins the pointer text, the depth-guard message, the strict-mode rejection per leaf, the `copyWith` sentinel and the mock-seeder constants; one unreachable mutant excluded with proof |
| `lib/src/failure/app_failure.zorphy.dart` | 753 (752 swept) | merged — #59 (`da9d466`) | kill set = `test/unit/app_failure_wire_matrix_test.dart` (227 tests, data-driven over the ten variants): per-leaf lens pointers, `copyWith` sentinel polarity, `hashCode` field order, seeder `list()` defaults and the `AppFailure.from` WARNING record. The 22 mutants the three new `<exclude>` proofs remove are one symmetric `arg2` and two sign-invariant modulo forms |
| the previously listed files | 460 raw / 448 after excludes | yes | 100% killed; the aggregate has since climbed 448 → 464 → 466 → 495 → 630 → 1293, each count matching this table |
| `testing/storage_conformance_suites.dart` + `testing.dart` | 192 raw / 172 swept | this PR (row 7) | a test LIBRARY: its mutants are assertions, so the kill set is the assertion-trace pin `test/conformance/suite_assertion_trace_test.dart`; 20 equivalent mutants excluded with written proofs (9 `arg2` swaps of `==` arguments, 3 absent-key literals, the no-op `remove`, 4 name/diagnostic literals) |

## Why the generated parts are a real gap

`mutation_test` 1.8.1 mutates exactly the files the manifest lists; a `part`
file does **not** ride along with its library. Proven on `8f7315c`: a sweep of
`lib/src/state/async_slice.dart` alone reports 39 mutations, every one of them
attributed to `classname="lib/src/state/async_slice.dart"` — the 31 mutants in
`async_slice.zorphy.dart` are absent. So the three `.zorphy.dart` parts are
wholly unswept, and the `<exclude>` proofs in the manifest that describe
mutants in `async_slice.zorphy.dart` are inert until that file is listed. Row 3
makes them live: whatever they exclude must then either be killed or stay
excluded with a proof that CI actually evaluates.

Generated wire codecs are runtime behavior (this package emits nothing at
runtime, so `lib/` *is* the shipped runtime), which is why they belong in scope
rather than in a proof layer.

## Rows

Rows stack; each rebases onto the merged master before its `prep`, and only one
gate-triggering branch runs at a time so the self-hosted-style queue stays
drained.

1. **Row 1 — `failure/result.dart`.** Manifest line only; the existing suite
   already kills all 16 mutants. Also opens this ledger.
2. **Row 2 — `failure/app_failure.dart`.** Needs one new pin: `$AppFailure.from`
   must emit its structured `Logger` record (name `zuraffa_core.failure`, level
   WARNING, carrying the raw `error` and the `stackTrace`) — see
   `test/unit/link/zfa_link_test.dart` for the `onRecord` capture idiom. Without
   it, the log line is dead code to the sweep.
3. **Row 3 — `state/async_slice.zorphy.dart`** (31). Small generated surface;
   it validates that generated parts can be killed under this rule set and turns
   the two inert `async_slice.zorphy.dart` excludes into either real kills or
   re-proven exclusions.
4. **Row 4 — `cache/cache_policy.zorphy.dart`** (137).
5. **Row 5 — `failure/app_failure.zorphy.dart`** (754). The heavy row, merged
   as #59 (`da9d466`): the aggregate sweep climbed to 1382 mutants and still
   fits the runner budget (~2 h 18 m). If a future row stops fitting, shard the
   sweep the way zorphy's specs/440 gate-sharding does rather than dropping
   files from scope.
6. **Capstone — inventory completeness guard.**
   `test/release/mutation_scope_inventory_test.dart` walks `lib/**/*.dart` and
   fails when any source is missing from `mutation-scope.xml` (and flags ghost
   entries), so the `AGENTS.md` rule becomes mechanical and this table cannot
   rot back. It also carries `the guard is not vacuous` probes for the shapes
   that matter: an unlisted source, a generated part whose library IS listed, and
   a manifest entry whose file no longer exists. It lands last, once rows 4-5
   make the inventory complete.
7. **Row 7 — `testing/storage_conformance_suites.dart` + `testing.dart`
   (192 raw / 172 swept).** The shared storage contract conformance suites
   (action plan 6, `arrrrny/zuraffa#79`): `lib/testing.dart` exports
   `ZfaConformanceHarness`, `ZfaConformancePatch` and the three suites with no
   `package:test` dependency. The suites file is a test LIBRARY, which changes
   what a mutant means: the product is the sequence of assertions, so "nothing
   failed" proves nothing — an assertion can be deleted, or its two arguments
   swapped, and a correct backend still passes. The kill set is
   `test/conformance/suite_assertion_trace_test.dart`: a harness that records
   every assertion in order and pins the exact trace for the plain and the
   reopen configuration of each suite (8 tests; 75 in the directory). A deleted
   assertion shortens the trace; a changed literal alters it.
   The suites file yields 190 raw mutants; 144 fall to the builtin comment and
   loop exclusions; the 20 below are the scope's excludes; 170 are swept. The
   barrel `lib/testing.dart` adds 2 — the two slashes inside the export path
   string `'src/testing/storage_conformance_suites.dart'` (`builtin.arith.div`:
   `/t`, `/s`), live and killed because a broken export path fails every import
   of the package — so the aggregate for this row is 172. Every one of the 20 is an equivalent mutant excluded
   with a written proof in `mutation-scope.xml`:
   - 9 `builtin.function.arg2` swaps of two `==` arguments (the same literal /
     enum constant / `null`): no harness can observe the order.
   - 3 absent-key literals (`'req-missing'`, `'req-never-there'` x2, the
     post-remove `'req-1'`): the mutated key is absent exactly as the original,
     so `read` is `null` and `remove` a no-op either way.
   - 1 `removeVoidCall2` deleting `storage.remove('req-never-there')`:
     removing an absent key IS the no-op under test.
   - 4 name / diagnostic literals (two test names, the `non-null` diagnostic,
     `'digest-$sequence'`): a test's own name has no observable behavior, and
     the digest is rebuilt by the same helper on read-back.
   Two boundary rules were MEASURED (census built on `mutation_test` 1.8.1's
   own `Configuration` + `Range.isInRange`) and are recorded next to the
   patterns, because both caused a live mutant to be hidden before they were
   understood: (1) `removeVoidCall2`'s match BEGINS at the previous statement's
   `;`, so a single-line exclude that ends AFTER its own `;` also swallows the
   removal of the NEXT statement; (2) a mutant is excluded when its whole-match
   start OR end lies inside an exclusion span, so a leading-`\s` anchor can
   never cover a call's removal. Every single-line assertion exclude therefore
   stops BEFORE its `;`, and the no-op remove's removal has its own pattern
   anchored at the preceding `;`. Assertion removals stay live and killed:
   deleting any of the three that an earlier draft of the excludes hid fails
   the trace suite (verified by deleting the line and running it).

## Upstream observations worth filing against zorphy

1. **The generated union root's `toWire` is dead code.** `shared_part_builder`
   emits `toWire` on the root AND on every leaf; because the union is sealed, the
   root's implementation can never be selected, yet it is still mutated — its
   unread `maxDepth = 64` default is an unkillable mutant, excluded in
   `mutation-scope.xml` with a reachability proof (see the `final value = this;`
   anchor). Not emitting a root `toWire` when every leaf overrides it removes the
   whole problem.
2. **`builtin.arith.div` fires inside string literals.** For generated code that
   is mostly JSON-Pointer text (`'/ttl'` -> `'*ttl'`), a single field name yields
   several mutants, so a part file's mutant count is dominated by its pointer
   count (227 of `app_failure.zorphy.dart`'s 753). Any suite scoped to generated
   parts therefore has to assert the pointer TEXT, not just behavior — worth
   saying in the codegen docs so the next package does not treat those survivors
   as noise.
3. **Union forwarding hides leaf defaults.** The root `fromWire`/`toWire` pass
   `mode`/`depth`/`maxDepth` explicitly, so a leaf's own defaults are unreachable
   through the union; mutation tests must call each leaf entry point directly.

## Expected mutant totals — check each gate log against these

Counting the whole kernel with the same rule set gives **1400 mutants across 38
files**. The manifest's exclusions swallow 18 of them (the `identical(a, b)` pattern also lands once in `app_failure.zorphy.dart`) (12 from the six ZFC-017
equivalent-mutant regexes, 1 from the unreachable union-root `toWire` anchor added
in row 4, which also covers `app_failure.zorphy.dart`'s root → 2 there). So the
aggregate `mutation_gate` counts should climb like this, and a gate that reports a
different number means a file silently left the sweep:

| After | Expected `100% of N mutants killed` |
|---|---|
| master `8f7315c` | 448 |
| row 1 (`result.dart`, 16) | 464 |
| row 2 (`app_failure.dart`, 2) | 466 |
| row 3 (`async_slice.zorphy.dart`, 31 − 2 excluded) | 495 |
| row 4 (`cache_policy.zorphy.dart`, 136 − 1 excluded) | 630 |
| row 5 (`app_failure.zorphy.dart`, 753 − 1 root-`toWire` = 752 swept) | 1382 |
| master `cc59acb` (`8.0.0-dev.6`, 46 files — measured: `Found 1681 mutations`, `Undetected Mutations: 0`) | 1681 |
| row 7 (`testing/storage_conformance_suites.dart` 190 − 20 excluded + `testing.dart` 2 = 172 swept) | 1853 |

448 → 464 → 466 already match the merged gate logs. Measured independently on a
pristine tree at row 4's tip using the final manifest (all 38 sources listed, six
exclusions), the census prints
`Found 1382 mutations in 38 source files!` — 1400 raw minus the 18 swallowed by
`<exclude>`, exactly this table's prediction. So the inventory and the exclusions
are mutually consistent, not merely plausible; a future gate log that disagrees
with the table means something left the sweep.

## Files with no mutable construct (0 mutants is honest, not a blind spot)

`lib/zuraffa_core.dart` (export-only), `lib/src/cache/cache_policy.dart` and
`lib/src/proof/zfa_proof.dart` each report 0 mutants. Verified rather than
assumed — none contains a conditional, loop, comparison or boolean operator:

```bash
for f in lib/zuraffa_core.dart lib/src/cache/cache_policy.dart lib/src/proof/zfa_proof.dart; do
  printf '%s %s\n' "$(grep -cE 'if \(|while \(| [=!><]= |\?\?|&&|\|\|' "$f")" "$f"
done   # -> 0 for each; zfa_proof.dart is a `library;` doc file
```

The gate's per-file vacuous-pass rule (`0 / 0` recorded in the HTML report, which
`scripts/mutation_gate.sh` accepts only after the report/HEAD-binding checks) is
what makes this legitimate: a file that is later given executable logic stops
being `0 / 0` and the sweep must kill it.

## Sweep wall time

Each row makes the aggregate sweep longer, and the number is worth knowing so a
slow `mutation_gate` is not mistaken for a hang: master's 448 mutants took ~28
min of CI, row 1's 464 took ~39 min. Adding rows 3-5 puts ~920 more mutants
through `dart test -j 2 test` (one process per mutant), so expect roughly
60-100 min per PR head once the kernel is fully scoped — still inside the
runner's 6 h limit, but the first fully-scoped master push will be the slowest.
If it ever stops fitting, shard the sweep (six parallel reports merged by the
gate) rather than dropping files from scope.

## Notes for whoever drives a row

- A scoped file with 0 mutants is a **vacuous pass**, not coverage; the gate
  says so explicitly. Kill the first mutant, don't list an empty file.
- Equivalent mutants are handled the way ZFC-017 already does it: prefer a
  behavior-preserving production simplification that removes the mutable
  boundary; fall back to an `<exclude>` regex only with a written proof next to
  it, because a bare exclusion is how coverage silently disappears.
- `blocked` mutants (timeouts, `notCovered`) count as NOT killed here
  (`failures + errors` must be 0), so a test that hangs the suite reddens the
  gate just like a survivor.
