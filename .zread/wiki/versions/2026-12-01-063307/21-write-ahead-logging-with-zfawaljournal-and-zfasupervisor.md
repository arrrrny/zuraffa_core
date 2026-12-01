Durability in Zuraffa is not a storage feature bolted onto the side of the kernel — it is a **discipline about ordering**: the intent must be on the record *before* the side effect it stands for is allowed to happen. `ZfaWalJournal` is that record (a deterministic, append-only log of intents) and `ZfaSupervisor` is the discipline that writes to it (journal first, run second, commit on success). Together they close the gap between "the command ran" and "the command will run again after a restart," which is precisely the gap a crash opens. This page documents the record model, the four journal operations, the supervisor's run/recover contract, bounded recovery, and the determinism guarantees that make a restart replay a *replay* rather than an arbitrary re-execution. Both types are pure-unit and in-memory by design; how you make them durable across processes is an adapter concern, not a subclassing one.

Sources: [zfa_wal_journal.dart](../../../../lib/src/wal/zfa_wal_journal.dart#L67-L92), [zfa_supervisor.dart](../../../../lib/src/wal/zfa_supervisor.dart#L18-L34)

## The Durability Gap and the Write-Ahead Rule

Consider the naive ordering: run a command, then record that it ran. A crash between those two steps leaves a side effect with no record — on restart, nothing knows the command was in flight, and the intent is silently lost. The write-ahead rule inverts the order: **append a `pending` record, then invoke the handler, then flip the record to `committed`**. A crash at any point after the append leaves a `pending` record behind, and the `pending` tail is exactly the set of commands that did not finish. The `committed` prefix is durable history that replay must never re-run, which is why the two lifecycle states are the whole vocabulary of the module.

```mermaid
stateDiagram-v2
    [*] --> pending: journal.append(intent)
    pending --> committed: handler returns Ok → journal.commit(sequence)
    pending --> pending: handler returns Err (record stays replayable)
    committed --> [*]
```

The state machine has no third state and no removal transition: the journal is append-only, records are never deleted, and a failed command simply *stays* `pending` until a later pass succeeds. That single design decision is what makes recovery well-defined — the replayable set is always computable as "everything still `pending`, in sequence order."

Sources: [zfa_wal_journal.dart](../../../../lib/src/wal/zfa_wal_journal.dart#L7-L13), [zfa_supervisor.dart](../../../../lib/src/wal/zfa_supervisor.dart#L54-L69)

## Anatomy of a Record: ZfaWalRecord

A `ZfaWalRecord` is the durable unit of the journal: one journaled intent at one position. It is `@immutable` with value equality, so two reads of the same journal position compare equal regardless of when they were taken — a property the test suite pins directly by constructing a copy field-by-field and asserting both `==` and `hashCode` agreement. `sequence` is the position the journal assigned at append time (monotonic from zero), `intentName` is the intent's runtime type name (or the literal string `'null'`), `intentDigest` is the canonical digest of the intent's *meaning*, and `status` is the lifecycle state.

| Field | Type | Meaning |
| --- | --- | --- |
| `sequence` | `int` | Monotonic position assigned by `append`, starting at `0` |
| `intentName` | `String` | `intent.runtimeType.toString()`, or `'null'` for a null intent |
| `intentDigest` | `String` | Canonical digest of the intent's meaning (ZFC-007) |
| `status` | `ZfaWalStatus` | `pending` (replayable) or `committed` (durable history) |

Note that `toString` deliberately reports only `sequence`, `intentName`, and `status` — the digest is omitted from the human-readable form, so log lines stay readable while the digest remains available for programmatic comparison.

Sources: [zfa_wal_journal.dart](../../../../lib/src/wal/zfa_wal_journal.dart#L26-L65), [zfa_wal_test.dart](../../../../test/unit/wal/zfa_wal_test.dart#L164-L176)

## The Journal API: append, commit, replay, recover

`ZfaWalJournal` exposes exactly four mutating/reading operations plus a small set of read-only views, and the split between them is meaningful: `replay` reads the **whole** log (committed prefix included) while `recover` reads **only** the pending tail. Both are in sequence order, on every host and every run.

| Member | Kind | Contract |
| --- | --- | --- |
| `append(intent)` | write | Stamps the next sequence, records a `pending` entry, returns it |
| `commit(sequence)` | write | Flips one record to `committed`; typed `wal.notFound` if absent |
| `replay(visit)` | read | Visits **every** record in sequence order |
| `recover({maxRecords})` | read | Returns up to `maxRecords` of the **pending** tail, in order |
| `records` / `pending` | read | Unmodifiable snapshots (whole log / pending tail) |
| `intentAt(sequence)` | read | The live intent originally appended at that position |
| `isEmpty` / `length` | read | Emptiness and record count |

`commit` is the only operation that can fail, and it fails **typed**: a scan for the sequence that finds nothing returns `Err(AppFailure.notFound(code: 'wal.notFound'))` rather than throwing, in line with the kernel's typed-failures-only rule. `intentAt` is the accessor recovery uses to re-run the *very instance* that was journaled; its `null` return is deliberately ambiguous — it means either an out-of-range sequence or a valid record whose appended intent was itself `null` — and the documented resolution is to check `length` / `records` first if you must tell the two apart. Recovery never hits the ambiguity because its loop only visits sequences drawn from `recover`, which are always in range.

Sources: [zfa_wal_journal.dart](../../../../lib/src/wal/zfa_wal_journal.dart#L94-L175), [zfa_wal_test.dart](../../../../test/unit/wal/zfa_wal_test.dart#L63-L74), [zfa_wal_test.dart](../../../../test/unit/wal/zfa_wal_test.dart#L178-L185)

## Bounded Recovery: Why the Tail Arrives in Windows

Recovery is **bounded**, and the bound is the module's answer to the long-outage problem. `recover({maxRecords})` returns at most `maxRecords` records of the pending tail, so a crash after a long downtime replays a fixed-size window per pass instead of the entire history in one unbounded sweep. The branch behavior is worth internalizing because it is directly mutation-tested:

| `maxRecords` | Result |
| --- | --- |
| `<= 0` (including the default `0`) | Unbounded — the whole pending tail |
| `>= pending.length` | The whole pending tail, returned as the unmodifiable view itself |
| Otherwise | `pending.sublist(0, maxRecords)` — a bounded, growable prefix |

The equal-bound case is subtle but observable: when the bound equals the tail length the method returns the unmodifiable pending view, so an attempt to mutate the result throws `UnsupportedError`; a strict `>` comparison would fall through to `sublist` and return a growable list with identical content. The test suite exploits exactly that mutability difference to kill the mutant.

Sources: [zfa_wal_journal.dart](../../../../lib/src/wal/zfa_wal_journal.dart#L165-L175), [zfa_wal_test.dart](../../../../test/unit/wal/zfa_wal_test.dart#L89-L149)

## The Supervisor Discipline: run and recover

`ZfaSupervisor` is the write-ahead discipline wrapped around a **`ZfaWalHandler`** — a function that dispatches an intent to whatever use case handles it, under a `ZfaContext`. The supervisor never imports a use case; the caller supplies the dispatch, the same decoupling the reaction bus uses. One `run` call is one journaled command, and one `recover` call is one bounded replay pass. The diagram below traces both paths through the journal; read it with the three participants in mind: the caller, the supervisor, and the journal it owns.

```mermaid
sequenceDiagram
    participant C as Caller
    participant S as ZfaSupervisor
    participant J as ZfaWalJournal
    participant H as ZfaWalHandler

    C->>S: run(intent, context)
    S->>J: append(intent) → pending record
    S->>H: handler(intent, context)
    alt Ok
        H-->>S: Ok(value)
        S->>J: commit(sequence)
    else Err
        H-->>S: Err(failure)
    end
    S-->>C: outcome (unchanged)

    Note over C,J: after a crash
    C->>S: recover(context)
    S->>J: recover(maxRecords: recoveryBound)
    loop each pending record in batch
        S->>J: intentAt(sequence)
        S->>H: handler(intent, context)
        alt Ok
            S->>J: commit(sequence)
        end
    end
    S-->>C: Ok(replayed records)
```

Two properties of `run` deserve emphasis. First, the outcome is returned **unchanged**: the supervisor does not wrap, translate, or swallow the handler's `Result`, so an `Err` reaches the caller exactly as the handler produced it while the record stays `pending`. Second, `commit` is called only on the `Ok` branch — there is no path on which a failed command is marked committed.

Sources: [zfa_supervisor.dart](../../../../lib/src/wal/zfa_supervisor.dart#L6-L16), [zfa_supervisor.dart](../../../../lib/src/wal/zfa_supervisor.dart#L54-L69)

## Recovery Semantics and the Zero-Replay Signal

`recover` replays at most `recoveryBound` (default `64`) pending records through the handler, committing each that now succeeds and leaving the rest pending for the next pass. A backlog larger than the bound therefore drains over several passes with steady, fixed-size progress. The pass returns the records it replayed, in sequence order — and it returns them inside an `Ok`, always: even a pass in which *every* handler invocation fails is a successful pass that replayed nothing. That is a considered choice, and it has a monitoring consequence the source spells out: a zero-replay pass is indistinguishable from a pass over an empty journal by return value alone, so a caller watching for a stuck backlog checks `supervisor.journal.pending` — non-empty after a zero-replay pass means records were left behind, and no separate signal is required.

The supervisor also relies on an invariant rather than defensive error handling: the `commit` inside `recover` cannot fail, because the record came from this journal's own pending batch and the journal is append-only with no removal API, so the sequence is always present. Adding the record to `replayed` the moment the handler succeeds is therefore sound.

| Scenario | Pass result | `journal.pending` afterwards |
| --- | --- | --- |
| Empty journal | `Ok([])` | Empty |
| All replays succeed | `Ok(replayed records)` | Reduced by the batch size |
| All replays fail | `Ok([])` | Unchanged (backlog stuck) |
| Backlog larger than bound | `Ok(batch)` | Still non-empty; drain over more passes |

Sources: [zfa_supervisor.dart](../../../../lib/src/wal/zfa_supervisor.dart#L71-L106), [zfa_wal_test.dart](../../../../test/unit/wal/zfa_wal_test.dart#L248-L282)

## Determinism, Digest Keying, and Shared Journals

Determinism is the property that upgrades recovery from "run some commands again" to a trustworthy replay, and it rests on three concrete facts. The journal assigns sequences monotonically from zero, `replay` and `recover` both walk records in sequence order, and the supervisor holds **no hidden state beyond its journal and its bound** — so two supervisors wired to the same journal recover the same pending tail in the same order. The digest is the second half of that story: it defaults to the kernel's canonical `intentDigest` (ZFC-007), the very function the dedupe middleware keys collapsed intents on, which means a replay can verify it is re-running the same *meaning* and not merely the same runtime type. A caller that keys its log on its own function injects `digest` at construction; the test suite pins both the default and the injected path.

| Concern | Mechanism |
| --- | --- |
| Ordering | Monotonic `sequence` from `0`; all reads in sequence order |
| Identity of meaning | `intentDigest` (ZFC-007), overridable via `ZfaWalJournal(digest:)` |
| Null intents | Journaled as `intentName: 'null'`, digest `'null'` |
| Shared recovery | Multiple supervisors over one journal recover identically |
| Replay verification | `replay` visits committed prefix + pending tail, in order |

Sources: [zfa_wal_journal.dart](../../../../lib/src/wal/zfa_wal_journal.dart#L84-L120), [zfa_middlewares.dart](../../../../lib/src/pipeline/zfa_middlewares.dart#L8-L20), [zfa_supervisor.dart](../../../../lib/src/wal/zfa_supervisor.dart#L32-L34), [zfa_wal_test.dart](../../../../test/unit/wal/zfa_wal_test.dart#L151-L162)

## Wiring It Up

Construction is deliberately minimal — a journal, a handler, and optionally a bound — and the handler receives the ambient `ZfaContext` so cancellation and budget propagate into the use case exactly as they would on a direct call. The following sketch uses only the exported surface.

```dart
final journal = ZfaWalJournal();

final supervisor = ZfaSupervisor(
  journal: journal,
  handler: (intent, context) async {
    // Dispatch to the use case that handles this intent.
    return Result<Object?, AppFailure>.ok(intent);
  },
  // recoveryBound defaults to 64.
);

// Normal path: journaled before the side effect, committed after it.
final outcome = await supervisor.run(intent, ZfaContext.root());

// After a restart: drain the pending tail, at most 64 records per pass.
final replayed = await supervisor.recover(ZfaContext.root());
```

Both types are re-exported from the package root, so a single `package:zuraffa_core/zuraffa_core.dart` import is sufficient; the release surface test asserts the whole tuple (`ZfaWalJournal`, `ZfaSupervisor`, `ZfaWalRecord`, `ZfaWalStatus`, `supervisor.journal` identity, and `commit` returning an `Ok`) is reachable from that entry point.

Sources: [zuraffa_core.dart](../../../../lib/zuraffa_core.dart#L34-L35), [zfa_supervisor.dart](../../../../lib/src/wal/zfa_supervisor.dart#L36-L52), [public_surface_test.dart](../../../../test/release/public_surface_test.dart#L227-L243)

## Boundaries and Non-Goals

The journal is **in-memory and pure-unit**: the kernel emits nothing at runtime (AGENTS.md rule 5), so nothing here writes to a file, a socket, or a database. Durability across a real process restart is provided by a **durability adapter that wraps the journal — it does not subclass it** — which is why `ZfaWalJournal` is a `final class` and why the module has no I/O imports at all. Its only outbound dependencies are the failure/result types, `ZfaContext`, and the canonical `intentDigest` from the middleware layer. Equally important is what the supervisor is *not*: it is not a retry policy (a `pending` record is not retried in place, it waits for a `recover` pass), not a deduplicator (that is the middleware's job, sharing only the digest), and not a transport (patch streaming lives in the link layer). The failure vocabulary is closed and typed — `wal.notFound` for an unknown sequence, and the handler's own `AppFailure` propagated verbatim in every other case.

Sources: [zfa_wal_journal.dart](../../../../lib/src/wal/zfa_wal_journal.dart#L1-L5), [zfa_wal_journal.dart](../../../../lib/src/wal/zfa_wal_journal.dart#L80-L83), [zfa_supervisor.dart](../../../../lib/src/wal/zfa_supervisor.dart#L62-L68)

## Verification and Quality Gates

The module is verified at unit level by a dedicated suite — fourteen journal tests and seven supervisor tests — that covers monotonic sequencing, snapshot immutability, typed `commit` failure, deterministic `replay`, all four `recover` bound branches, custom and null digests, value equality, `intentAt` bounds, and the full run/recover matrix including the zero-replay backlog case. Both sources are listed in the mutation scope, so every mutant in them must be killed at 100% before merge, which is why the tests reach for observable distinctions (such as the unmodifiable-versus-growable list identity) rather than content equality alone.

Sources: [zfa_wal_test.dart](../../../../test/unit/wal/zfa_wal_test.dart#L24-L300), [mutation-scope.xml](../../../../mutation-scope.xml#L51-L52)

## Where to Go Next

Durability is only half of the offline story; the other half is getting patches to a peer and reconciling them on return. Continue with [Offline-First Sync: ZfaSyncOutbox and Three-Way Patch Merging](22-offline-first-sync-zfasyncoutbox-and-three-way-patch-merging.md) for the outbox and merge model, then [Full-Duplex Patch Streaming with ZfaLink Transports](23-full-duplex-patch-streaming-with-zfalink-transports.md) for the wire. For the digest and short-circuit semantics the journal shares with the middleware layer, see [Built-in Middlewares: Policy, Retry, Telemetry, and Dedupe](18-built-in-middlewares-policy-retry-telemetry-and-dedupe.md); for the `Result` / `AppFailure` contract used by `commit` and `run`, see [Sealed Result and AppFailure Type Hierarchy](06-sealed-result-and-appfailure-type-hierarchy.md); for the context threaded into every handler call, see [Hierarchical ZfaContext and Cooperative Checkpoints](07-hierarchical-zfacontext-and-cooperative-checkpoints.md). The mutation and coverage gates that police this module are described in [CI Merge Gates: Invariants, 100% Coverage, and Mutation Testing](26-ci-merge-gates-invariants-100-coverage-and-mutation-testing.md), and the pure-unit / typed-failure rules that shape its design in [Non-Negotiable Kernel Rules and Dependency Boundaries](05-non-negotiable-kernel-rules-and-dependency-boundaries.md).