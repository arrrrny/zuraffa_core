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
   It also guards **exclude liveness**: an `<exclude><regex>` that masks no
   mutant in any scoped file fails the suite, exactly like a ghost `<file>`.
   The semantics it pins are `mutation_test` 1.8.1's own — a mutant is masked
   only when the START or the END of a rule match falls strictly inside the
   exclude's match (`start <= position < end`) — so two shapes of rot are
   caught: a proof whose text no longer exists (the seeder was renumbered, the
   proof still named the old rotation), and a regex that ends exactly where the
   mutant ends (the void-call rule's match ends at the statement's `;`, so an
   exclude that stops at that same `;` covers neither endpoint and masks
   nothing — extend it one character past the terminator).

## Upstream observations worth filing against zorphy

1. **The generated union root's `toWire` is dead code — RESOLVED.** The current
   `shared_part_builder` no longer emits a concrete `toWire` on the sealed union
   root (verified: `final value = this;` occurs 0 times in
   `cache_policy.zorphy.dart` and `app_failure.zorphy.dart`); only the abstract
   declaration remains, whose `depth = 0` -> `-0` default is a sign-identical
   mutant excluded below. The reachability-proof exclusion for the root body was
   retired when the liveness guard flagged it inert.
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

448 → 464 → 466 already match the merged gate logs. Measured independently on a
pristine tree at row 4's tip using the final manifest (all 38 sources listed, six
exclusions), the census prints
`Found 1382 mutations in 38 source files!` — 1400 raw minus the 18 swallowed by
`<exclude>`, exactly this table's prediction. So the inventory and the exclusions
are mutually consistent, not merely plausible; a future gate log that disagrees
with the table means something left the sweep.

### Census since the durable runtime landed (#79) — Dec 5 2026

The table above is the ledger of the five merged rows and stays as written. The
durable task engine (#79), the sealed persistence descriptors (#76) and the
storage conformance suites (action plan 6) widened the kernel, so the current
authoritative census is:

```bash
# ALWAYS from a /tmp snapshot copy, never the real checkout — without -d this is
# a full sweep that mutates lib/ in place.
dart run mutation_test -d -f all -o /tmp/census-out mutation-scope.xml
# -> Found 3227 mutations in 58 source files!
```

The manifest carries **seventeen** live `<regex>` exclusions: eight kernel-wide
and nine in the storage conformance suites (below). Three proofs that had gone
inert were retired on Dec 5 2026, each caught by the new exclude-liveness guard
rather than by reading: `(seed + 248) % 2` and `switch (seed % 10)` (the seeder
rotation was renumbered to eleven variants when `CompositeAbortFailure` landed),
and the unreachable union-root `toWire` anchor (the codegen no longer emits that
root body). `switch (seed % 11)` replaces the renumbered rotation proof —
Euclidean `%`, and a narrowed sweep of lines 3407-3426 shows it is the only
survivor there (3 mutants, 2 killed).

### The storage conformance suites' own mutation ledger (action plan 6) — Dec 5 2026

`lib/src/testing/storage_conformance_suites.dart` is the one lib source whose
mutants are assertions, so its sweep is a proof about the SUITES: an
`expectEqual` deleted and nothing goes red means that assertion was carrying
no clause. The suites were driven to zero survivors in four scoped sweeps
(191 mutants, 190 after the first exclude, 192 once the ladder rewrite added
statements, and 185 on the final sweep with 17 excludes — six of them masking
exactly one sign mutant each):

```bash
# a one-file manifest carrying the gate's own <exclude> block, test command
# narrowed to the file that kills every one of these mutants
dart run mutation_test -f all -o /tmp/mut-out mutation-scope-conformance.xml
# -> Found 191 mutations in 1 source files!   (sweep #1: 15 non-killed)
# -> Found 190 mutations in 1 source files!   (sweep #2: 5 non-killed)
# -> Found 192 mutations in 1 source files!   (sweep #3: 10 non-killed — all sign mutants)
# -> Found 185 mutations in 1 source files!   (sweep #4: 0 non-killed — the gate's verdict)
```

Sweep #3 is worth a sentence of its own: the deletion mutants were all dead by
then, and the ten survivors were a CLASS the rewrite itself introduced — nine
`builtin.number.negative` literals and one `+`->`-` inside a string. New
statements breed new sign mutants; every literal a rewrite adds needs either a
control that makes its sign observable or an exclude with a proof.

Four things the sweeps taught, each paid for once:

1. **The xunit `Line` of a `removeVoidCall` mutant is the line BEFORE the
   deleted statement.** The report prints the previous statement's closing `);`
   as context and then the statement it removes: the removed statement STARTS
   on `Line + 1`. Reading `Line1067` as "the statement that ends on 1067", or
   as "the statement that starts on 1067", deletes a NEIGHBOUR — and a
   neighbour's kill is indistinguishable from the target's in a simulation
   that only reads the exit code. Sweep #2 exposed exactly this: five deletions
   "proven killed" by simulation were the gate's five survivors. The corrected
   simulation deletes the statement beginning on `Line + 1` and reproduces the
   gate 5/5 before any fix was attempted.
2. **A deletion is killed only by a backend the suite accepts SOLELY when that
   assertion is gone.** Sharpening an assertion is not enough: if every
   registered broken backend is still rejected through some OTHER assertion,
   the deletion is equivalent. The compact-expiry and reopen tests were
   restructured around this rule —
   * redundant pairs became ONE statement over a combined observable
     (`[count, load(id)] == [1, null]`), so no clause has a twin;
   * each restructured step then received a clause-specific control in
     `broken_storage_conformance_test.dart`, a backend whose deviation is
     observable at exactly that step: one that reports the honest eviction
     count and quietly restores the seal it evicted at the final cutoff, two
     that lie only on a backing store's FIRST open and only for the reopen
     test's own ids (so a reopened handle serves the truth and only a
     pre-close read can tell), and one that shifts the fence's lease for the
     reopened read alone while the fence keeps refusing takeovers.
3. **A kill is a registration that FAILS under the deletion.** The broken-backend
   registrations assert rejection; under a deleted assertion the suite goes
   green, the backend is accepted, the registration fails — that is the kill.
   Simulating the deletion against the whole conformance file and reading the
   exit code is the gate's own semantics with no inversion to get wrong.
4. **A bruise must be disarmed by the next OPERATION, never by the next read.**
   The release test reads the same record back to back; a read-view bruise
   cleared as it is served just moves to the next read when the target is
   deleted. `_BruisesArmedBy` arms on an operation (a granted acquire, a granted
   or refused renewal, a commit, a release) and disarms on the next mutating
   operation, so with the target read deleted nothing later can observe it.
   A refused renewal or acquire arms only when the SEAL refused it — one refused
   for a non-owner trips the suite's earlier "left as acquired" read instead.
   A first-open-only deviation cannot use `_runReopened`, whose precondition
   demands a store opened twice: a backend that fails the suite BEFORE the
   close never reaches the second open. It needs a per-test fresh store whose
   first open lies (`runLyingOnFirstOpen`).

Nine conformance-suite excludes are contract proofs about magnitudes no
conforming backend can observe. Six concern probes against an UNSAFE incumbent
or a missing record — the fence test's `workerrecovery` probe at 8000, the
renew test's `challenger` probe at 5000 against a lease renewed to 12000, the
reopen test's `reopenfenced` probe at 500000, the reopen test's pre-close `w9`
probe (lease 9999 and instant 1) — an unsafe record is refused at EVERY
instant and a refusal never consults the candidate's lease, so neither sign
can be observed; the boundary id's fresh acquire at 9000 is the no-incumbent
mirror image (granted at every instant). Three more cover the compact test's
committed seed leases (`oldcommitted`, `boundarycommitted`, 5000) and the
`freshAfterEviction` candidate's 9999: `compactExpired` reads only
`status == committed` and `completedAtMillis`, and a granted fresh acquire's
stored lease is never read back. Every exclude is anchored on a unique id so
the sign-live literals around it stay fully mutable — the in-flight lease 500
in the very same compact test is a real, killed mutant — and
`test/release/mutation_scope_inventory_test.dart` proves all seventeen live
on every run.

The sign mutants that are NOT inert (`4999`, `4000`, `500`, the ladder's four
cutoffs, the lease 500 read back before its renewal) die to controls in
`broken_storage_conformance_test.dart` or to an assertion that observes the
literal directly. The latest addition is an off-contract control that evicts
every committed record only when a compaction is offered a NEGATIVE cutoff: on
the pristine suite no negative cutoff is ever offered, so the backend is
accepted — and the moment the first cutoff's `1000` flips to `-1000` both
seeds go and the cutoff's joint assertion goes red.

The sign mutants that are NOT inert (`4999`, `4000`, `500`) die to a new
**off-contract control** group in `broken_storage_conformance_test.dart`: a
backend that deviates only at an input the pristine suite never offers — a
negative instant, a negative completion stamp — is ACCEPTED by the suite, and
that acceptance is what turns lethal the moment a literal's sign flips. A
`_expectRejected` registration cannot hold such a backend (it is invisible on
the honest contract); the control asserts acceptance and the sweep supplies the
flip.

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

## Row 6 — the durable persistence descriptors' generated parts (#114) — Dec 6 2026

The six shards in `.github/workflows/ci.yaml` ran for the first time on
`feat/issue-114`. Every earlier branch that would have triggered a sweep was
cancelled before the sweep step finished, so the descriptors the durable
runtime (#79, #80, #76) added — their generated `.zorphy.dart` parts, the task
engine's storage, and the two hand-written seams those parts sit in — entered
`mutation-scope.xml` **unswept**. The first honest census of that manifest:

```bash
dart run mutation_test -d -f none mutation-scope.xml
# -> Found 3026 mutations in 59 source files!   (manifest at this branch's base)
# -> Found 2987 mutations in 59 source files!   (after this row)
```

`3026 - 2987 = 39` is the row's arithmetic, and every one of the 39 is a
measured equivalent mutant, not a dropped file: 36 live inside the nine
generated `Object?`-valued map fields' unreachable pointer literals (the two
`arith.div` and the two `arith.add` mutants in each `'/field' + '/' + …` line),
2 are symmetric-`equals` argument swaps, and 1 is `markDelivered`'s write-only
tombstone. The kill sets themselves add tests, never exclusions, for everything
reachable.

### What the row had to kill (428 survivors across the six shards)

| File | Survivors | Kill set |
|---|---:|---|
| `durable/task/zfa_task_checkpoint.zorphy.dart` | 165 | `test/durable/task/zfa_task_checkpoint_wire_matrix_test.dart` |
| `durable/idempotency/zfa_idempotency_store.zorphy.dart` | 98 | `test/durable/idempotency/zfa_idempotency_record_wire_matrix_test.dart` |
| `durable/sync/zfa_sync_outbox.zorphy.dart` | 78 | `test/durable/sync/zfa_outbox_entry_wire_matrix_test.dart` |
| `durable/wal/zfa_wal_journal.zorphy.dart` | 69 | `test/durable/wal/zfa_wal_record_wire_matrix_test.dart` |
| `durable/task/zfa_task_storage.dart` | 6 | `test/durable/task/zfa_durable_task_test.dart` (compaction ladder) |
| `durable/wal/zfa_wal_journal.dart` | 6 | `test/durable/wal/zfa_wal_test.dart` |
| `durable/sync/zfa_sync_outbox.dart` | 4 | `test/durable/sync/zfa_sync_outbox_test.dart` |
| `runtime/context/zfa_context.dart` | 2 | `test/unit/zfa_context_test.dart` |
| `durable/task/zfa_memo.dart` | 1 | `test/durable/task/zfa_durable_task_test.dart` |

Each wire matrix follows the shape rows 3-5 established (value-table-driven,
one behavioral pin per test): the schemaVersion ladder, the depth guard and its
`max_depth_exceeded` text, the strict-mode `unknown_field` pointer, every field
pointer, the lens paths, `resolvePath` switch keys, the field descriptors'
pointers/wire keys, the nullable-optional and map-element branches on both the
decode and the encode side, `_boundaryDescribe`'s clipping, `copyWith`'s null
sentinel, the `Object.hashAll` field order, and the mock-seeder constants.
The companions (`*Fields`, `*MockData`) are imported through the library they
are generated into — `durable.dart`'s `show` allowlist stays pinned
(AGENTS.md rule 2).

### Three things the sweep corrected rather than killed

1. **`ZfaWalRecord.recordId` embedded a closure, not the digest.** Inside
   `extension ZfaWalRecordKey`, the unqualified `intentDigest` resolved to the
   runtime barrel's top-level `String intentDigest(Object? intent)` helper, so
   every WAL storage key was `wal-<sequence>-Closure: (Object?) => String …`
   and the documented digest never reached the key. The survivor that exposed
   it was `'wal-$sequence-$intentDigest'`'s two `arith.sub` mutants (no test
   could pin a key whose text contained a closure's `toString`). Fixed by
   naming the field explicitly (`${this.intentDigest}`); the pin is
   `recordId names the sequence and the intent digest`.
2. **A hex digest shorter than 16 characters is reachable.** FNV-1a over
   `{"i":110}` lands on `0x057d1e3601d516fe`, so `padLeft(16, '0')` is
   observable — the row pins that payload (`computeIntentDigest zero-pads a
   short hex digest to 16 digits`) instead of excluding the width mutant.
3. **`InMemoryTaskStorage.compactCompletedBefore`'s guard was unkillable as
   written.** `if (_terminalOrder.length <= keepCount) return;` has a `<` mutant
   that is exactly equivalent (a zero-width eviction is a no-op), so no test
   could ever kill it. The guard is now a positive one
   (`if (_terminalOrder.length >= keepCount + 1)`) where every sign mutant has
   an input that shows it — the sweep-friendly form of the same behaviour.

### The two exclusion proofs this row adds

- **36 unreachable pointer-literal mutants across the nine `Object?`-valued map
  fields.** For such a field, `final path_<field> = '/<field>' + '/' + …` feeds
  `_boundaryAs<Object?>`, and `value is Object?` holds for every value including
  `null`, so the element path is never attached to a violation: the four
  mutants inside each literal (two `arith.div` on the `/` characters, two
  `arith.add` on the `+` operators) are unkillable. Measured, not assumed — the
  row flipped one of them by hand in `app_failure.zorphy.dart`
  (`'/partialOutput'` -> `'*partialOutput'`, `'+'` -> `'*'`) and the 303-test
  app_failure kill set stayed green, which is the definition of equivalent here.
  Every REACHABLE pointer of the same codecs is pinned by the kill sets above,
  and a map whose value type can violate (say `Map<String, String>`) is NOT
  masked: its `_boundaryAs<String>` reports a violation at that very path.
- **`InMemoryOutboxStorage.markDelivered`'s tombstone write.** `_delivered` is
  write-only in the in-memory backend: `readPending` never consults it and
  `compactDelivered` only clears it, so deleting `_delivered.add(entryId)` is
  observationally identical. The observable half of `markDelivered` (dropping
  the pending entry) stays fully mutable and is pinned by the outbox suite.

The symmetric-argument-swap proof (already live for `staleData` / `violations`)
was extended to the descriptors' map fields: `ZorphyCollections.equals` compares
two maps by length plus bidirectional membership, so both argument orders answer
identically. Only the statement-final call becomes reachable to the `arg2`
mutator, which is why exactly one of them (`ZfaTaskRecord.initialWireInput`)
surfaced as a survivor.
