Durability in Zuraffa is not a storage feature bolted onto the kernel — it is a **discipline about ordering**: the intent must be on the record *before* the side effect it stands for is allowed to happen. `ZfaWalJournal` is that record (a deterministic, append-only log of intents) and `ZfaSupervisor` is the discipline that writes to it (journal first, run second, commit on success). Together they close the gap between "the command ran" and "the command will run again after a restart" — which is precisely the gap a crash opens. This page documents the record model, the four journal operations, the supervisor's `run`/`recover` contract, bounded recovery, the replay-identity problem, and the determinism guarantees that make a restart replay a *replay* rather than an arbitrary re-execution. Both types are pure-unit and in-memory by design; making them durable across processes is an adapter concern, not a subclassing one.

Sources: [zfa_wal_journal.dart](lib/src/wal/zfa_wal_journal.dart#L67-L92), [zfa_supervisor.dart](lib/src/wal/zfa_supervisor.dart#L18-L34)

## The Durability Gap and the Write-Ahead Rule

Consider the naive ordering: run a command, then record that it ran. A crash between those two steps leaves a side effect with no record — on restart nothing knows the command was in flight, and the intent is silently lost. The write-ahead rule inverts the order: **append a `pending` record, then invoke the handler, then flip the record to `committed`**. A crash at any point after the append leaves a `pending` record behind, and the pending tail is exactly the set of commands that did not finish. The `committed` prefix is durable history that replay must never re-run, which is why those two lifecycle states are the module's entire vocabulary.

```mermaid
stateDiagram-v2
    [*] --> pending: journal.append(intent)
    pending --> committed: handler returns Ok, then journal.commit(sequence)
    pending --> pending: handler returns Err, record stays replayable
    committed --> [*]
```

The state machine has no third state and no removal transition: the journal is append-only, records are never deleted, and a failed command simply *stays* `pending` until a later pass succeeds. That single decision is what makes recovery well-defined — the replayable set is always computable as "everything still `pending`, in sequence order" — and it is also why the supervisor can promise **at-least-once** execution and nothing stronger. A record that was appended but whose side effect partially landed before the crash will be replayed; idempotence of the handler is the caller's obligation, not the journal's.

Sources: [zfa_wal_journal.dart](lib/src/wal/zfa_wal_journal.dart#L7-L13), [zfa_supervisor.dart](lib/src/wal/zfa_supervisor.dart#L54-L69)

## Anatomy of a Record: ZfaWalRecord

A `ZfaWalRecord` is the durable unit of the journal: one journaled intent at one position. It is `@immutable` with value equality over all four fields, so two reads of the same journal position compare equal regardless of when they were taken — a property the suite pins by constructing a copy field-by-field and asserting both `==` and `hashCode` agreement. `sequence` is the position assigned at append time (monotonic from zero), `intentName` is the intent's runtime type name, `intentDigest` is the canonical digest of the intent's *meaning*, and `status` is the lifecycle state.

| Field | Type | Meaning |
| --- | --- | --- |
| `sequence` | `int` | Monotonic position assigned by `append`, starting at `0` |
| `intentName` | `String` | `intent.runtimeType.toString()`, or the literal `'null'` for a null intent |
| `intentDigest` | `String` | Canonical digest of the intent's meaning (ZFC-007) |
| `status` | `ZfaWalStatus` | `pending` (replayable) or `committed` (durable history) |

Note that `toString` deliberately reports only `sequence`, `intentName`, and `status`: the digest is omitted from the human-readable form so log lines stay readable while the digest remains available for programmatic comparison. The test suite asserts exactly that shape (`contains('ZfaWalRecord(sequence: 0')`), which makes the omission a pinned contract rather than an accident.

Sources: [zfa_wal_journal.dart](lib/src/wal/zfa_wal_journal.dart#L15-L65), [zfa_wal_test.dart](test/unit/wal/zfa_wal_test.dart#L164-L176)

## The Journal API: append, commit, replay, recover

`ZfaWalJournal` exposes four core operations plus a small set of read-only views, and the split between them is meaningful: `replay` reads the **whole** log (committed prefix included) while `recover` reads **only** the pending tail. Both are in sequence order, on every host, process and run — that determinism is the property the class documentation leads with, because it is what separates a replay from a re-execution of an arbitrary subset.

| Member | Kind | Contract | Cost |
| --- | --- | --- | --- |
| `append(intent)` | write | Stamps the next sequence, stores a `pending` record, returns it | O(1) |
| `commit(sequence)` | write | Flips one record to `committed`; typed `wal.notFound` when absent | O(n) scan |
| `replay(visit)` | read | Visits **every** record in sequence order | O(n) |
| `recover({maxRecords})` | read | Returns up to `maxRecords` of the **pending** tail, in order | O(n) + handlers |
| `records` / `pending` | read | Unmodifiable snapshots (whole log / pending tail) | O(n) copy |
| `intentAt(sequence)` | read | The live intent originally appended at that position | O(1) |
| `isEmpty` / `length` | read | Emptiness and record count | O(1) |

`commit` is the only operation that can fail, and it fails **typed**: a scan that finds nothing returns `Err(AppFailure.notFound(code: 'wal.notFound'))` rather than throwing, in line with the kernel's typed-failures-only rule. Because `NotFoundFailure` fixes `isRetryable` to `false` and refuses override at construction, a `wal.notFound` can never be mistaken for a transient condition by a retry layer. `intentAt` is the accessor recovery uses to re-run the *very instance* that was journaled; its `null` return is deliberately ambiguous — either an out-of-range sequence or a valid record whose appended intent was itself `null` — and the documented resolution is to consult `length` / `records` first if you must distinguish them. Recovery never hits the ambiguity, since its loop only visits sequences drawn from `recover`, which are always in range and dense from zero.

Sources: [zfa_wal_journal.dart](lib/src/wal/zfa_wal_journal.dart#L94-L175), [zfa_wal_test.dart](test/unit/wal/zfa_wal_test.dart#L63-L74), [zfa_wal_test.dart](test/unit/wal/zfa_wal_test.dart#L178-L185), [app_failure.dart](lib/src/failure/app_failure.dart#L271-L287)

## Bounded Recovery: Why the Tail Arrives in Windows

Recovery is **bounded**, and the bound is the module's answer to the long-outage problem: a crash after a long downtime replays a fixed-size window per pass instead of the entire history in one unbounded sweep. The branch behaviour is worth internalising because it is directly mutation-tested, including the difference between a `>=` and a `>` comparison that produces byte-identical content.

| `maxRecords` | Result |
| --- | --- |
| `<= 0` (including the default `0`) | Unbounded — the whole pending tail |
| `>= pending.length` | The whole pending tail, returned as the unmodifiable view itself |
| Otherwise | `pending.sublist(0, maxRecords)` — a bounded, growable prefix |

The equal-bound case is subtle but observable: when the bound equals the tail length the method returns the unmodifiable pending view, so mutating the result throws `UnsupportedError`; a strict `>` would fall through to `sublist` and hand back a growable list with identical contents. The suite exploits precisely that mutability difference to kill the mutant, which is a good illustration of how this kernel makes semantically equivalent branches distinguishable.

Sources: [zfa_wal_journal.dart](lib/src/wal/zfa_wal_journal.dart#L165-L175), [zfa_wal_test.dart](test/unit/wal/zfa_wal_test.dart#L89-L149)

## The Supervisor Discipline: run and recover

`ZfaSupervisor` is the write-ahead discipline wrapped around a **`ZfaWalHandler`** — a function from `(Object? intent, ZfaContext context)` to `Future<Result<Object?, AppFailure>>`. The supervisor never imports a use case; the caller supplies the dispatch, the same decoupling the reaction bus uses. One `run` call is one journaled command, one `recover` call is one bounded replay pass, and the supervisor holds no hidden state beyond its journal and its bound — so two supervisors wired to the same journal recover the same pending tail in the same order.

```mermaid
sequenceDiagram
    participant C as Caller
    participant S as ZfaSupervisor
    participant J as ZfaWalJournal
    participant H as ZfaWalHandler

    C->>S: run(intent, context)
    S->>J: append(intent)
    J-->>S: pending record (sequence)
    S->>H: handler(intent, context)
    alt outcome is Ok
        H-->>S: Ok(value)
        S->>J: commit(sequence)
        S-->>C: Ok(value)
    else outcome is Err
        H-->>S: Err(failure)
        Note over J: record stays pending
        S-->>C: Err(failure)
    end

    C->>S: recover(context)
    S->>J: recover(maxRecords: recoveryBound)
    J-->>S: bounded pending batch
    loop each record in batch
        S->>J: intentAt(record.sequence)
        S->>H: handler(intent, context)
        alt Ok
            S->>J: commit(record.sequence)
        else Err
            Note over J: left pending for a later pass
        end
    end
    S-->>C: Ok(replayed records)
```

Two properties of `recover` deserve emphasis for advanced callers. First, it **always returns `Ok`** — a handler failure is not propagated, it just leaves the record pending, so the returned list is the authoritative account of what this pass actually re-ran. Second, a pass that replays nothing returns `Ok([])`, which is indistinguishable from a pass over an empty journal *by the return value alone*; the documented discriminator is the journal itself, since `supervisor.journal.pending` is non-empty exactly when records were left behind. No separate "stuck backlog" signal exists, and none is needed. The `commit` inside the replay loop is documented as unfailable — the record came from this journal's own pending batch and the journal has no removal API — which is why adding a record to `replayed` immediately after committing is sound rather than optimistic.

Sources: [zfa_supervisor.dart](lib/src/wal/zfa_supervisor.dart#L6-L16), [zfa_supervisor.dart](lib/src/wal/zfa_supervisor.dart#L36-L106), [zfa_wal_test.dart](test/unit/wal/zfa_wal_test.dart#L222-L282)

## The Handler Contract: Throws, Cancellation and Context

The supervisor contains **no `try`/`catch`**: it pattern-matches on `Ok()` / `Err()` and nothing else. That is a deliberate consequence of the typed-failures-only rule, and it places a precise obligation on the handler author. A handler that *returns* `Err` leaves the record pending and the failure on the result channel; a handler that *throws* — including the typed `AppFailure` that `ZfaUseCase.call` throws when the context is already cancelled, expired or out of budget — propagates out of `run` and still leaves the record pending, but the caller sees an exception rather than a `Result`. Bridging that boundary is the caller's job, and the canonical pattern already exists in the kernel: the reaction bus's private dispatch wraps its handler in an `on AppFailure` clause and maps the throw onto the result channel. A production supervisor wiring should do the same before handing a use case to `ZfaSupervisor`.

Cancellation itself is never checked by the supervisor. It threads the caller's `ZfaContext` into every handler invocation and leaves enforcement to the cooperative checkpoints inside the use case, which check cancellation, then deadline, then budget, in that order. The practical consequence is that replay inherits the live context, not the crashed process's context: a `recover` pass under a cancelled context will fail every handler it dispatches, leave the whole batch pending, and return `Ok([])` — which is exactly the "zero-replay pass with a non-empty pending tail" state the documentation tells you to monitor.

Sources: [zfa_supervisor.dart](lib/src/wal/zfa_supervisor.dart#L56-L106), [zfa_usecase.dart](lib/src/usecase/zfa_usecase.dart#L18-L35), [zfa_context.dart](lib/src/context/zfa_context.dart#L71-L87), [zfa_reaction_bus.dart](lib/src/pipeline/zfa_reaction_bus.dart#L9-L48)

## Replay Identity: The Digest You Key On Is a Decision

The journal stamps each record with an `intentDigest`, and the default is the kernel's canonical top-level `intentDigest` function — `'null'` for a null intent, otherwise `'${intent.toString()}@${intent.hashCode}'`. That default is **structural**, not canonical: it reflects the intent's `toString` and identity hash, which is exactly the key the dedupe middleware uses for in-flight coalescing. Generated `@ZorphyIntent` leaves, however, carry a *canonical* digest of their own — an instance method computed from the intent name plus its declared fields — alongside an `intentName` and a `replaySafe` flag emitted from the annotation.

| Digest source | Origin | Identity semantics |
| --- | --- | --- |
| `intentDigest(intent)` (default) | kernel, structural | `toString()@hashCode` — same key as dedupe (ZFC-007) |
| `intent.intentDigest()` | generated leaf | canonical name + declared fields, stable across processes |
| injected `digest:` callback | caller | anything the caller's durability model requires |

The constructor therefore accepts an injected `digest` function, and the intended use is visible in the example: `ZfaWalJournal(digest: (intent) => 'fixed')` proves the seam is live. For a real deployment the meaningful wiring is `digest: (i) => (i as MyIntent).intentDigest()`, so the log compares intents by *meaning* rather than by object identity — which is what makes a replay able to verify it is re-running the same command after a restart, when the original instance no longer exists. The `replaySafe` flag generated onto each intent is the codegen-level declaration that the intent may be replayed at all; a non-`replaySafe` intent should never enter a journal, because the supervisor's at-least-once guarantee would re-execute a command that is not safe to repeat.

Sources: [zfa_wal_journal.dart](lib/src/wal/zfa_wal_journal.dart#L80-L120), [zfa_middlewares.dart](lib/src/pipeline/zfa_middlewares.dart#L11-L20), [load_price_intent.g.dart](example/lib/load_price_intent.g.dart#L99-L113), [load_price_intent.dart](example/lib/load_price_intent.dart#L5-L9)

## The Purity Boundary: In-Memory Journal, Adapter-Grade Durability

The journal is in-memory and pure-unit, and the class documentation states the architectural consequence explicitly: **a durability adapter wraps it, it does not subclass it**. This follows from the kernel's non-negotiable rules — the package emits nothing at runtime and takes no storage dependency — so nothing in `lib/src/wal` opens a file, a socket or a database. What the kernel provides is the *semantics* of a write-ahead log (monotonic sequencing, append-only history, pending/committed lifecycle, deterministic ordered reads, bounded recovery windows) with enough determinism that any adapter preserving those semantics preserves the replay guarantee. The absence of a removal API is part of that contract: an adapter that compacts the committed prefix must do so outside the journal, because the supervisor's replay-loop soundness argument depends on sequences never disappearing.

| Guarantee the kernel gives | Guarantee it deliberately does not give |
| --- | --- |
| Append-only monotonic sequencing from `0` | Cross-process persistence |
| Deterministic in-order reads on every host | Exactly-once execution (it is at-least-once) |
| Bounded recovery windows per pass | Automatic retry scheduling or backoff |
| Typed `wal.notFound` on an unknown commit | Handler idempotence or dedupe of replays |
| Pure-unit, dependency-floor-clean implementation | Compaction of the committed prefix |

Sources: [zfa_wal_journal.dart](lib/src/wal/zfa_wal_journal.dart#L67-L92), [AGENTS.md](AGENTS.md#L9-L16), [zfa_supervisor.dart](lib/src/wal/zfa_supervisor.dart#L93-L100)

## Verification Surface

The module is small, fully exported and fully pinned. Both sources are on the public allowlist, both appear by name in the mutation sweep manifest, and the WAL has a dedicated unit group per type plus a runnable section in the self-checking example.

| Surface | Location | What it pins |
| --- | --- | --- |
| Public export | [zuraffa_core.dart](lib/zuraffa_core.dart#L37-L38) | `zfa_supervisor.dart` and `zfa_wal_journal.dart` are exported |
| Surface allowlist | [public_surface_test.dart](test/release/public_surface_test.dart#L327-L343) | ZFC-014 journal + supervisor construct, append, `journal` getter identity, commit |
| Unit suite | [zfa_wal_test.dart](test/unit/wal/zfa_wal_test.dart#L24-L300) | 12 journal cases and 7 supervisor cases, including bound and mutability edges |
| Mutation scope | [mutation-scope.xml](mutation-scope.xml#L61-L62) | Both files are swept; 100% of mutants must be killed |
| Runnable example | [zuraffa_core_example.dart](example/bin/zuraffa_core_example.dart#L981-L1044) | Section 12 walks append, commit, `wal.notFound`, replay, run and a failing recover |

The example's final assertion is the most instructive one: it runs `recover` over a pending record whose handler fails again and checks that the pass replays the record, commits nothing, and leaves the tail at length one. That is the whole durability model in miniature — **a failure is not an error condition, it is a record that has not finished yet.**

Sources: [zfa_wal_test.dart](test/unit/wal/zfa_wal_test.dart#L1-L21), [zuraffa_core_example.dart](example/bin/zuraffa_core_example.dart#L1034-L1043)

## Where to Go Next

The WAL is the kernel's local durability primitive; distribution builds on it. Continue with [Offline-First Sync Outbox and Three-Way Patch Merging](26-offline-first-sync-outbox-and-three-way-patch-merging) for the at-least-once outbox that ships journaled work to a server, then [Full-Duplex Patch Streaming over Link Transports](27-full-duplex-patch-streaming-over-link-transports) for the transport that carries patches both ways. For the dispatch and guard patterns a production handler should imitate, read [Event-Driven Reactions with the Bus, Depth and Cycle Guards](24-event-driven-reactions-with-the-bus-depth-and-cycle-guards); for the failure typing that `wal.notFound` relies on, read [The Sealed Result Union and the AppFailure Variant Hierarchy](8-the-sealed-result-union-and-the-appfailure-variant-hierarchy); and for the context that a replay pass runs under, read [Hierarchical ZfaContext and Cooperative Cancellation Checkpoints](9-hierarchical-zfacontext-and-cooperative-cancellation-checkpoints).