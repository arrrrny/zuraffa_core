# Durable-substrate decision ledger (issues #76, #77)

> **Status:** decision ledger only — **no behaviour change** (issue #76, "Out of
> scope for this issue: No behaviour changes here"; issue #77 landed the
> archetype shapes this ledger's §"Archetype shape decisions (#77 review)"
> records). This document is the contract that stops the four queued
> durable-substrate specs (ZFC-019, ZFC-020, ZFC-021 in `zuraffa_core`, and the
> `Layer3PersistenceFactory` rewrite in `zuraffa_codegen`) — and the #108
> task/phase models — from being un-implementable, or re-litigated, at review
> time.
>
> Every row below is grounded against `zuraffa_core` as it stands on `master`
> at the commit this file was added (file:line references are exact as of that
> commit). Each row is **landed** (this document records the ruling) or
> **explicitly deferred with a reason**. Rows 3, 4, 6 and 8 change a public
> type and carry an **oracle ruling** (also posted as a comment on #76 before
> any implementation starts).

## How to read a row

- **Assumes** — what a queued spec writes.
- **Actually exists** — the verified current API, with `file:line`.
- **Ruling** — the decision: *land now*, *defer with reason*, or *the spec
  must change to match reality*.
- **Owner / gate** — who lands it and which CI gate proves it.

---

## Row 1 — `Result` ergonomics (extend, do not break)

- **Assumes:** `Result.success(...)` / `Result.failure(...)`, `isFailure`,
  `valueOrNull`, `failureOrNull`, named-parameter `fold(onSuccess:, onFailure:)`.
- **Actually exists:** `sealed class Result<T, F extends AppFailure>` with
  `Result.ok` / `Result.err` factories (`lib/src/failure/result.dart:17,20`) and
  a **positional** `fold<R>(R Function(T) onOk, R Function(F) onErr)`
  (`result.dart:29`). No `isOk`/`isErr`/`valueOrNull`/`failureOrNull` anywhere.
- **Ruling — DEFER the additive getters; the specs conform, not the kernel.**
  No behaviour change in this issue. When a durable-substrate spec needs the
  ergonomic getters, add `isOk`, `isErr`, `valueOrNull`, `failureOrNull` as
  **pure additive getters** (non-breaking, value-preserving) in a PR that lists
  `result.dart` in `mutation-scope.xml` and extends
  `test/release/public_surface_test.dart`. **Do NOT** change `fold` to named
  parameters — that breaks every existing call site (`result.dart`,
  `zfa_wal_journal.dart`, `zfa_sync_outbox.dart`, all `test/unit/**`). Specs
  must be written against `Result.ok` / `Result.err` + positional `fold`.
- **Owner / gate:** the spec that first needs the getters; mutation gate (100%
  mutants killed on `result.dart`) + `public_surface_test.dart`.

## Row 2 — `ZfaWalRecord` wire codec + identity

- **Assumes:** `record.toWire()`, `record.recordId`, `ZfaWalRecord.fromWire(f)`.
- **Actually exists:** `final class ZfaWalRecord{sequence, intentName,
  intentDigest, status}` (`lib/src/wal/zfa_wal_journal.dart:27`). No `recordId`,
  no `toWire`, no `fromWire`. The record is an `@immutable` value with value
  equality; `sequence` is the monotonic append position
  (`zfa_wal_journal.dart:append`).
- **Ruling — DEFER the codec; `sequence` IS the identity.** No behaviour change
  here. When an L3 adapter needs to serialize a record, add a codec in a PR that
  lists the WAL source in `mutation-scope.xml`. **Identity decision: `sequence`
  is the record identity** (it is already the monotonic, replay-ordering key the
  journal and `recover()`/`replay()` depend on). Do **not** add a separate
  `recordId` — a second identity would fork the replay order. Specs that need a
  stable id use `sequence`.
- **Owner / gate:** the L3 WAL-adapter spec; mutation gate on the WAL source.

## Row 3 — `ZfaOutboxEntry` (type-erased vs generic) — ORACLE RULING

- **Assumes:** a non-generic `ZfaOutboxEntry` and a `ZfaOutboxStorage` seam.
- **Actually exists:** `final class ZfaSyncOutbox<T extends ZorphyEntityBase<K>,
  K>` over `Map<K, ZorphyPatch<T>>` (`lib/src/sync/zfa_sync_outbox.dart:200`) —
  generic over the entity and its key, holding typed `ZorphyPatch<T>`.
- **Oracle ruling — TYPE-ERASED entry for the storage seam; the typed outbox
  stays.** A `ZfaOutboxStorage` seam that is not generic cannot hold
  `ZorphyPatch<T>` for every `T`, so the **persisted** entry is type-erased:
  `{ entityType, key, wirePatch }` (entity type name + serialized patch). The
  in-memory `ZfaSyncOutbox<T, K>` is **unchanged** and remains the typed
  front-end; the type-erased entry exists only at the storage boundary. This is
  a **new public type**, so the spec that introduces it must (a) add it to
  `lib/zuraffa_core.dart`'s allowlist + `public_surface_test.dart`, (b) list its
  source in `mutation-scope.xml`, and (c) audit every exhaustive `switch` the
  new sealed type participates in. **No implementation in this issue.**
- **Owner / gate:** the outbox-storage spec; public-surface + mutation gates.

## Row 4 — Sealed-union `AppFailure` variants — ORACLE RULING

- **Assumes:** `CompositeAbortFailure`, `TaskVersionMismatchFailure`,
  `UnreplayableInterruptedFailure`.
- **Actually exists:** `AppFailure` is a sealed zorphy union
  (`lib/src/failure/app_failure.dart:34`, `@ZorphyUnion()`) whose variants already
  include **`CancelledFailure`** (`app_failure.dart:211`) and
  **`InterruptedFailure`** (`app_failure.dart:231`).
- **Oracle ruling — TWO of the three are NOT new; only ONE is genuinely new.**
  - `CompositeAbortFailure` → **already covered by `CancelledFailure`**. The
    composite-abort case (more than one abort dimension) is already modelled:
    `ZfaContext.throwIfCancelled` reports the single most-specific abort
    (`lib/src/context/zfa_context.dart:86`, the order-is-the-contract note). Do
    **not** add `CompositeAbortFailure`.
  - `UnreplayableInterruptedFailure` → **covered by `InterruptedFailure`**
    (`app_failure.dart:231`). A replay that cannot proceed is an interrupted
    worker; carry the "unreplayable" detail in `message`/`code`. Do **not** add
    it as a new variant.
  - `TaskVersionMismatchFailure` → **genuinely new** (optimistic-concurrency
    version clash distinct from `ConflictFailure`'s duplicate-resource case). When
    a spec needs it, add it via `zfa entity`/zorphy union regeneration (never
    hand-edit `app_failure.zorphy.dart`), then **audit every exhaustive
    `switch`**: `test/unit/result_test.dart`, `test/unit/app_failure_test.dart`,
    `test/unit/wal/zfa_wal_test.dart`, `test/unit/pipeline/zfa_middlewares_test.dart`,
    `test/unit/zfa_context_test.dart`, `test/unit/cache/zfa_store_cache_middleware_test.dart`,
    `test/unit/cache/cache_policy_test.dart`, `test/unit/state/zfa_feature_state_test.dart`,
    `test/unit/state/async_slice_negative_analyzer_test.dart`,
    `test/unit/cancellation_token_test.dart`. The PR that adds it MUST list every
    switch it touched. **No new variant in this issue.**
- **Owner / gate:** the spec that needs version-mismatch; invariants +
  `public_surface_test.dart` + mutation gate.

## Row 5 — `AppFailure` decode shape

- **Assumes:** `AppFailure.fromWire` usable as a `Map -> AppFailure` tear-off
  (`failureFromWire: AppFailure.fromWire`).
- **Actually exists:** `static ZorphyBoundaryResult<AppFailure> fromWire(...)`
  (`lib/src/failure/app_failure.zorphy.dart:147`) — returns a **boundary
  result**, not an `AppFailure`.
- **Ruling — DEFER; specs use a decode helper or unwrap the boundary result.**
  No behaviour change here. A spec that needs a `Map -> AppFailure` shape either
  (a) adds a thin `decodeAppFailure(Map)` helper that unwraps the
  `ZorphyBoundaryResult` (listing its source in `mutation-scope.xml`), or (b)
  calls `AppFailure.fromWire(...).fold(...)` at the call site. **Do not** change
  the generated `fromWire` signature (it is zorphy-generated).
- **Owner / gate:** the spec that decodes a failure at a boundary; mutation gate.

## Row 6 — `ZfaPersistenceDescriptor`: enum or class — ORACLE RULING

- **Assumes:** `PersistenceTarget.fileWal`, `descriptor.targets` (per-target
  metadata).
- **Actually exists:** `enum ZfaPersistenceDescriptor { inMemory, hiveCe, sqlite,
  fileWal }` (`lib/src/runtime/layer/zfa_layer_spec.dart:56`) — an enum, no `.targets`.
  There is no `PersistenceTarget` type.
- **Oracle ruling — DEFER the enum→class conversion; `PersistenceTarget` does
  not exist and must not be invented.** An enum cannot carry per-target metadata
  (JSONL record schema, table names). When a spec needs that metadata, convert
  `ZfaPersistenceDescriptor` to an `@immutable final class` with named instances
  (`ZfaPersistenceDescriptor.fileWal`, …) carrying the metadata. That is a
  **public-type break** and is **explicitly accepted**: the converting PR MUST
  update `test/release/public_surface_test.dart` in the same change. Specs must
  use `ZfaPersistenceDescriptor` (the real name) — **never `PersistenceTarget`**.
  **No conversion in this issue.**
- **Owner / gate:** the spec that needs per-target metadata;
  `public_surface_test.dart` (the accepted break) + mutation gate.

## Row 7 — Two `ZfaLayerSpec` declarations (input-contract rule)

- **Assumes:** a Layer-1 `zuraffa_core/lib/src/runtime/layer/zfa_layer_spec.dart` **and**
  a Layer-2 `zuraffa_codegen/lib/src/self_host/zfa_layer_spec.dart` copy.
- **Actually exists:** exactly **one** declaration —
  `zuraffa_core/lib/src/runtime/layer/zfa_layer_spec.dart` (the Layer-1 canonical). A
  `zfa_layer_spec.dart` under `zuraffa_codegen/lib/src/self_host/` **does not
  exist** on codegen's default branch (`ci/unified-naming`); `grep` for
  `class ZfaLayerSpec` / `enum ZfaPersistenceDescriptor` across `zuraffa_codegen/lib`
  returns nothing.
- **Ruling — RESOLVED (single canonical declaration); no copy to delete.** The
  duplicate the issue anticipated is not present on the current default branch.
  Canonical is `zuraffa_core` (Layer 1), consumed by codegen at codegen time —
  consistent with AGENTS.md rule 1 (a Layer-1 type is not re-declared in Layer
  2). If a future codegen branch reintroduces a copy, it is deleted or replaced
  with an import of the Layer-1 type; it is **not** re-declared.
- **Owner / gate:** n/a (already single-source). Re-check on any codegen branch
  that touches `self_host/`.

## Row 8 — Persistence-axis collision (`Layer3PersistenceFactory`) — ORACLE RULING

- **Assumes:** the new spec's `JsonlWalStorage` + `SqliteWalStorage`
  implementing four *different* seams (`ZfaJournalStorage`, `ZfaOutboxStorage`,
  `ZfaTaskStorage`, `ZfaIdempotencyStorage`), and asks whether
  `file_wal_store_datasource.dart` is the same artifact as `JsonlWalStorage`.
- **Actually exists:** `Layer3PersistenceFactory` **already exists**
  (`zuraffa_codegen/lib/src/self_host/layer3_persistence_factory.dart`, ZCG-011 /
  #104) and emits **four `ZfaStoreAdapter<T>` files**: `in_memory_`,
  `hive_`, `sqlite_`, `file_wal_store_datasource.dart` — all over the
  `ZfaStore<T>` / `ZorphyEntityDescriptor<T>` persistence axis.
- **Oracle ruling — SHIP BOTH; they are different axes and different seams.**
  The existing factory emits **`ZfaStoreAdapter<T>`** implementations (the
  entity-store axis). The new spec's `JsonlWalStorage`/`SqliteWalStorage`
  implement the **durable-substrate seams** (`ZfaJournalStorage`,
  `ZfaOutboxStorage`, `ZfaTaskStorage`, `ZfaIdempotencyStorage`) — a different
  contract. `file_wal_store_datasource.dart` is **NOT** the same artifact as
  `JsonlWalStorage`: the former is a `ZfaStoreAdapter<T>` over entities; the
  latter is a journal/outbox/task/idempotency storage seam. **Replace nothing;
  ship both.** The new storages get their own factory (or a new axis on the
  existing one) and their own `mutation-scope.xml` entries. **No implementation
  in this issue.**
- **Owner / gate:** the durable-substrate storage spec; mutation gate +
  `dependency_boundary_test.dart` (no new runtime package).

## Row 9 — Who registers replay policy

- **Assumes:** the emitted `<Capability>Service` declares `static const
  ZfaReplayPolicy replayPolicy` but nothing calls `ZfaReplayRegistry.register`.
- **Actually exists:** the policy declaration exists; no registration call site.
- **Ruling — DEFER to the Layer 3 bootstrap (`Layer3DiBootstrapFactory`,
  zuraffa_codegen #106).** The natural owner of `ZfaReplayRegistry.register` is
  the Layer-3 DI bootstrap that composes the host. The wave that *introduces*
  the policy does not register it; registration lands with #106. Out of scope
  for this issue and for the policy-introducing spec.
- **Owner / gate:** #106 (Layer3DiBootstrapFactory).

## Row 10 — Gate commands (the specs invoke a tool that does not exist)

- **Assumes:** every acceptance criterion runs `dart run tool/mutation_gate.dart
  --config mutation-scope.xml --strict`.
- **Actually exists:** `tool/mutation_gate.dart` **does not exist** in this repo
  and those flags do not exist. The real gate is
  `dart run mutation_test -f all -o mutation-out mutation-scope.xml` followed by
  `scripts/mutation_gate.sh` (verified by `test/release/mutation_gate_test.dart`).
  The TDD-pairing flag exists only in `zuraffa_codegen`.
- **Ruling — the specs MUST be rewritten to the real gate.** No code change;
  this is a spec-text correction. Replace the invented invocation with the two
  real commands above in ZFC-019/020/021.
- **Owner / gate:** whoever edits the specs (see "Spec edits" below).

## Row 11 — Canonical JSON: one encoder for task id AND WAL digest (ZFC-B3, #152)

- **Assumes:** `ZfaTask.taskId` and `ZfaWalRecordKey.recordId` derive the same
  payload's identity from the same canonical rendering.
- **Actually existed:** two hand-written copies of the encoder —
  `ZfaTask._canonicalJson` (`zfa_task_runner.dart:120-138`) and
  `ZfaWalJournal._canonicalJson` (`zfa_wal_journal.dart:297-313`) — plus the
  FNV-1a digest inlined in the journal. Both renderings happened to agree, so
  nothing failed; the first fix to one of them would have forked replay
  identity (one logical payload answering one task id and one WAL digest).
- **Ruling — ONE public encoder and ONE public digest, in one file.**
  `lib/src/durable/canonical/zfa_canonical_json.dart` is the only definition:
  `zfaCanonicalJson` (maps sorted by encoded key, lists order-preserving, every
  other value through `jsonEncode`) and `zfaCanonicalDigest` (pure-Dart FNV-1a
  64-bit over that string, 16 lowercase hex, `toUnsigned(64)` so a wrapped
  product cannot emit a 17-character `-…` key). `ZfaTask.taskId` and
  `ZfaWalJournal.computeIntentDigest` both call it; neither declares an encoder.
  Both symbols are on the public surface (`lib/durable.dart`), so a host pins
  replay identity against the same functions the kernel uses.
- **Why FNV and not `crypto`:** the Layer 1 dependency floor (AGENTS.md rule 1)
  forbids a hash package, and `String.hashCode` is per-isolate randomized — a
  digest persisted by one run would not resolve in the next, which is the exact
  restart the WAL exists to survive.
- **Golden pin:** `test/unit/durable/zfa_canonical_json_test.dart` pins the
  three digests already written into WAL keys (`08f44b07b5901a25` for `{}` and
  two more) — a digest change makes every existing journal unresolvable, so it
  is a format change, not a refactor.
- **Owner / gate:** the durable kernel; `dart test
  test/unit/durable/zfa_canonical_json_test.dart`, plus the pre-existing
  `computeIntentDigest` goldens in
  `test/unit/durable/durable_kernel_surface_test.dart`.

## Row 12 — AGENTS.md rule 4 is a gate, not a review habit (ZFC-B2, #156)

- **Assumes:** "zero `catch (e)` without an `on` clause" (AGENTS.md rule 4) is
  enforced by something.
- **Actually existed:** nothing. `tool/check_invariants.dart` scanned imports,
  `*Impl` identifiers and hand-rolled wire codecs, but a bare `catch (error)`
  passed every gate. Six had accumulated in `lib/` — `zfa_task_runner.dart:223`,
  `:384`, `:469`, `:486`, `zfa_idempotency_store.dart:307`,
  `zfa_wal_journal.dart:160`.
- **Ruling — the scan joins the invariant gate, and every bare catch names its
  type.** `checkTypedCatches` fails a `catch` with no `on <Type>` in front of
  it (generated `*.zorphy.dart` parts exempt, exactly like ZFA010, because their
  bodies are emitted). The six kernel sites become `on Object catch (…)`: the
  breadth is the *statement* — each converts into a typed `UnexpectedFailure` /
  `StorageFailure` and rethrows nothing raw, which is the behaviour rule 4
  exists to protect. A later catch that hides a real bug now has to say
  `on Object` out loud.
- **Owner / gate:** `dart run tool/check_invariants.dart` (CI "Invariants"
  job); unit coverage in `test/unit/check_invariants_test.dart`.

---

## Spec edits required (exit criterion 2 & 3) — DEFERRED, with reason

The four specs (ZFC-019, ZFC-020, ZFC-021, and the `Layer3PersistenceFactory`
rewrite) are **not committed to any repository on disk** at the time this ledger
lands — a `find` across `zuraffa_core`, `zuraffa`, and `zuraffa_codegen` finds no
`ZFC-019/020/021` spec directory and no `specs/` tree in `zuraffa_core`. They
are *queued for the pool* but not yet authored. Therefore:

- **Exit criterion 2** (edit the four specs to the real `Result` API, real gate
  commands, `ZfaPersistenceDescriptor` shape, no `PersistenceTarget`, no
  invented `ZfaOutboxEntry` without a ruling) — **DEFERRED**: there is no spec
  file to edit. When each spec is authored, it MUST conform to Rows 1–10 above.
- **Exit criterion 3** (each spec's `depends_on` lists #73 where it calls
  `throwIfCancelled`) — **DEFERRED** for the same reason. Note: `throwIfCancelled`
  now **exists** on `ZfaContext` (`lib/src/context/zfa_context.dart:86`); #73 has
  landed the method (the retired `throwIfDone` spelling is a `@Deprecated` alias).
  Specs that call it still declare `depends_on: #73` until #73 is fully closed.

## Exit-criteria status

- [x] Every row landed (this ledger records the ruling) or explicitly deferred
      with a reason — Rows 1–10 each carry a ruling; deferred rows name the
      reason and the owning spec/PR.
- [~] Four specs edited to match — **DEFERRED**: specs not yet authored (see
      above). This ledger is the contract they must satisfy.
- [~] Each spec's `depends_on` lists #73 — **DEFERRED**: same reason; #73's
      `throwIfCancelled` is already on `ZfaContext`.
- [x] Rows 3, 4, 6, 8 oracle rulings recorded (this document + the #76 comment)
      before any implementation starts.

## Archetype shape decisions (#77 review)

> **Why this section exists (issue #116).** The #77 review proposed concrete
> shapes for the five durable records; #77 landed *different* ones. The
> reasoning lived only in a PR review and would be re-litigated from scratch by
> #108 (the task/phase models). This section records each rejected shape with
> the reason it was rejected, grounded against `zuraffa_core` as it stands on
> `master` (file:line exact at the commit this section was added). **#108's
> task/phase models either adopt a shape that satisfies these constraints, or
> supersede one here with the reasoning written down — never re-open a settled
> row without that reasoning.**

### D1 — `checkpoints` are NOT nested inside `$ZfaTaskRecord`

- **Rejected shape:** `checkpoints: List<$ZfaTaskCheckpoint>` nested inside
  `$ZfaTaskRecord` (`lib/src/durable/task/zfa_task_checkpoint.dart:11`).
- **Landed shape:** `$ZfaTaskRecord` carries only task-level fields
  (`taskId`, `taskName`, `taskVersion`, `status`, `initialWireInput` —
  `zfa_task_checkpoint.dart:11-25`); checkpoints are a **separate** record
  (`$ZfaTaskCheckpoint`, `zfa_task_checkpoint.dart:29`) behind a per-phase
  storage seam.
- **Reason:** the storage seam is **per-phase rows** —
  `ZfaTaskStorage.saveCheckpoint` / `loadCheckpoints(taskId)`
  (`lib/src/durable/task/zfa_task_storage.dart:9-10`). Nesting the list turns
  every phase write into a **read-modify-write of the whole aggregate** (load
  the task, append, re-`upsertTask`) instead of an independent per-phase
  `saveCheckpoint`, and it adds **nested-codec mutant surface** (a
  `List<$ZfaTaskCheckpoint>` field the wire matrix must encode/decode as a
  collection-of-entities, on top of the scalar field kinds the matrix already
  pins).

### D2 — `status` is an enum, NOT a `String`

- **Rejected shape:** `status: String`.
- **Landed shape:** `status: ZfaTaskStatus` (enum `running / aborting /
  completed / failed / aborted`, `zfa_task_checkpoint.dart:5`) on the task,
  and `ZfaCheckpointStatus` (enum `pending / committed`,
  `zfa_task_checkpoint.dart:7`) on the checkpoint.
- **Reason:** statuses are enums and the boundary/wire tests rely on
  **`enumByName` rejecting an unknown value** — e.g. `'bogus'` at `/status`
  must be a decode violation, not a silently-accepted string
  (`test/release/wire_capability_matrix_test.dart:137,263` — the
  `enumByName (violation on mismatch)` rows). A `String` field deletes that
  wire-matrix row: any string decodes, so the "violation on mismatch" guarantee
  is gone.

### D3 — `isTerminal` / `isCancelled` are DERIVED, never stored

- **Rejected shape:** stored `isTerminal` / `isCancelled` boolean fields on the
  record.
- **Landed shape:** a single private helper `_isTerminal(status)`
  (`lib/src/durable/task/zfa_task_storage.dart:21-24`) derives terminality from
  `status`; nothing is persisted.
- **Reason:** derived state can **disagree** with `status` (a stored flag drifts
  the moment `updateTaskStatus` flips the enum but the cached boolean is stale).
  `_isTerminal(status)` keeps **one source of truth** — the enum — so there is
  no second field to keep in sync and no mutant for "flag says terminal while
  status says running".
- **Extended by #151 — `ownerId` / `leaseExpiresAtMillis` ARE stored, and D3
  still holds.** The row forbids storing a *derivation* of `status`. Ownership
  is not derived from anything on the record: `ownerId` is which process holds
  the task and `leaseExpiresAtMillis` is until when, both **facts supplied by
  the host** that no other field can answer. Storing them is what makes the
  lease enforceable — the acquisition has to be atomic against the stored
  value, which a derivation cannot be. The two fields sit on the same side of
  the line as `status` itself (an authoritative input) and the opposite side
  from `isTerminal` (a projection of it), so the row is extended rather than
  reopened. Its own rule is applied to the new state too: the acquire verdict
  (`leaseExpiresAtMillis > nowMillis`, re-entrant for the holder, parked for
  `compensationFailed`) and the terminal set are **computed** from `status` and
  the lease, never cached as extra flags. `ZfaTaskStatus.compensationFailed`
  also keeps terminality derived — it is simply absent from `_isTerminal`, so
  `listIncompleteTasks` returns the task with no second field saying so.

### D4 — wire fields are `int …Millis`, NOT `DateTime`

- **Rejected shape:** `DateTime` fields on the durable records.
- **Landed shape:** the wire matrix is **field-kind × codec over JSON-native
  scalars**; temporal values cross the wire as `int …Millis` (JSON-native
  number), not a `DateTime` object.
- **Reason:** `DateTime` is not a JSON-native scalar — it would need its own
  codec row (and its own encode/decode mutant surface) in the field-kind ×
  codec matrix (`test/release/wire_capability_matrix_test.dart`). Carrying
  `int …Millis` keeps every durable-record field inside the scalar kinds the
  matrix already pins, so no new codec path is introduced.

### D5 — the WAL record carries `intentName` / `intentDigest` / `replaySafe`, NOT `streamId` / `entryType` / `checksum`

- **Rejected shape:** the WAL record's `streamId` / `entryType` / `checksum`
  (and a separate `recordedAt`).
- **Landed shape:** `$ZfaWalRecord` carries exactly `sequence`, `intentName`,
  `intentDigest`, `wirePayload`, `replaySafe`, `status`
  (`lib/src/durable/wal/zfa_wal_journal.dart:17-33`); the storage key
  `recordId` is a **derived** getter, not a stored field
  (`zfa_wal_journal.dart:39-42`).
- **Reason, field by field:**
  - replay needs **`intentName`** — it is the key the decoder registry
    rehydrates with (`ZfaIntentRegistry.rehydrate`,
    `zfa_wal_journal.dart:136-164`); `entryType` carries no decoder binding.
  - replay/dedupe needs **`intentDigest`** — the stable, order-independent
    content key (`computeIntentDigest`, `zfa_wal_journal.dart:254-267`) folded
    into `recordId`; `streamId` is a second, conflicting identity that would
    fork the replay order (the same ruling as Row 2: `sequence` is the
    identity).
  - **`replaySafe`** is the explicit safety gate the supervisor reads;
    `checksum` is deferred to **#114** (integrity is a separate concern from
    replay identity).
  - **`recordedAt` duplicates `sequence`** — `sequence` is already the
    monotonic, replay-ordering, time-bearing key (`_allocateSequence`,
    `zfa_wal_journal.dart:184`), so a second timestamp is redundant state that
    can disagree with it.

### Acceptance for #108

#108's task/phase models **either** adopt a shape that satisfies D1–D5 above,
**or** supersede a row here with the reasoning written down in the #108 PR. A
#108 shape that silently re-introduces a rejected row (nested checkpoints,
`String` status, stored terminal flags, `DateTime` wire fields, or a WAL
`streamId`/`entryType`/`checksum`) re-opens a settled decision and MUST cite
new reasoning that defeats the reason recorded here.

## Store reactivity rulings (#149 — ZFC-008 per-key / per-type signals)

The `ZfaStore` fan-out fix landed five shapes that the issue's *Proposed
design* sketched or left open. Each ruling names the rejected shape, because
every one of them is a shape a later change will be tempted to re-introduce.

### S1 — the scoped revisions are per-`typeName` and per-key, NOT per-bucket

- **Rejected shape:** the issue's `Map<(String, String), ZfaSignal<int>>
  _bucketRevisions` — one signal per `(typeName, principalKeyField)` bucket,
  bumped on every mutation of that bucket.
- **Landed shape:** two lazy layers in `lib/src/durable/store/zfa_store.dart` —
  a per-`typeName` revision (`_typeRevisions`) read by `readAllScoped` /
  `watchAll` / `watchQuery`, and a per-key revision (`_keyRevisions`, keyed
  `(typeName, principalKeyField, key)`) read by `readScoped` /
  `watchDocument`.
- **Reason:** `readAll` and every `ZfaQuery` are **`typeName`-scoped** — they
  aggregate *every* bucket that shares the `typeName` (the ZFC-008 dual-descriptor
  invariant: two descriptors may share a `typeName` and key on different
  fields). A bucket-level signal therefore has **no reader**: any change it
  could announce is already announced by the `typeName` layer, so its bump is
  unobservable and its `+`→`-` mutant unkillable — which AGENTS.md's mutation
  gate rules out ("an unkillable mutant is a source-shape finding"). The
  bucket identity survives where it *is* observable: in the key layer, so a
  second descriptor of the same `typeName` never notifies the first
  descriptor's documents.

### S2 — `read` / `readAll` keep the store-wide subscription; narrowing is opt-in

- **Rejected shape:** switching `read` / `readAll` to the narrow revisions (a
  silent behaviour change for every existing `ZfaComputed`).
- **Landed shape:** `read` / `readAll` still read the store-wide revision;
  `readScoped` / `readAllScoped` are the opt-in narrow reads, and the watch
  signals (`watchDocument` / `watchAll` / `watchQuery`) are built on them.
  `ZfaDocument.value` reads through `readScoped`, so a document is key-scoped
  by construction.
- **Reason:** a reader that does not opt in must not observe a different
  invalidation graph after a minor change — and the store-wide counter stays
  meaningful as the cache key it is documented to be (this is the ruling the
  issue's design §3 asked for: "opt-in refinement, not a silent behaviour
  change").

### S3 — a revision tick is stamped, minted at baseline `0`, never `revision`

- **Landed shape:** a mutation stamps each touched tick with the store-wide
  value it just produced (`revision + 1`); a tick is minted lazily at the
  literal `0`.
- **Rejected shape:** minting a tick with `ZfaSignal<int>(_owner,
  _revision.value)`.
- **Reason (measured, not assumed):** the mint runs inside a *tracked* read —
  the node being scoped is the observer at that moment — so reading the
  store-wide counter in the factory subscribes that node to it and reinstates
  exactly the fan-out being removed. The first run of
  `test/unit/store/zfa_store_watch_test.dart` proved it: a `readScoped`
  computed recomputed on a sibling key (2 evaluations where 1 was asserted).
  `0` is safe because every stamp is `revision + 1 ≥ 1`.

### S4 — `batch` notifies once per touched key, and has no rollback

- **Landed shape:** `ZfaStore.batch` applies the batch's writes to the buckets
  silently, then bumps the store-wide revision **once**, each touched
  `typeName` once and each touched key once; a batch that applied nothing
  notifies nothing and leaves `revision` unchanged; a callback that throws
  settles the batch, notifies whatever had landed, and rethrows.
- **Rejected shape:** rollback on a throw (buffer the writes, apply at settle).
- **Reason:** a buffered batch must read the batch's own pending writes for the
  motivating workload (a page's 500 successive `patch` calls on the same key),
  which means an overlay map on top of the buckets — real complexity for a
  failure path. Notifying what landed keeps the one invariant that matters:
  the store's data and its reactive graph never disagree. `ZfaStoreMutation`
  reports `applied` / `touchedTypes` / `touchedKeys` so a caller can assert
  the coalescing instead of trusting it.

### S5 — the `ZfaStoreIndex` registration seam is DEFERRED

- **Rejected shape:** shipping `registerIndex(descriptor, index)` with no index
  implementation.
- **Ruling:** deferred. The issue's scope note says the kernel *may* expose the
  seam; no acceptance criterion requires it, and this issue ships no index. A
  seam with no implementation is public surface with no executable body — the
  FIRST mutant of it would survive (`mutants` sweeps `lib/**/*.dart`, and
  `mutation_scope_inventory_test.dart` refuses an exempt list). The seam lands
  in the PR that lands its first generated index, together with the assertions
  that kill its mutants; `watchQuery` is where it plugs in, so the call site
  exists and does not have to move.

### S6 — `dispose()` closes the store; the island is released with its owner

- **Landed shape:** `dispose()` marks the store closed (every mutation answers a
  `StateError`) and drops the stored entities; the reactive island — the
  owner-keyed node list every signal, computed and effect lives on — is released
  when the store's owner is collected, which dropping a disposed store reaches
  (`ZfaStore` is the island's only strong holder).
- **Rejected shape:** a signals-level `zfaReleaseIsland(owner)` that clears the
  owner's node list, called from `dispose()`.
- **Reason (measured, not assumed):** the clear is unobservable by any
  deterministic test. `dispose()` refuses mutation, so no tick can change
  afterwards and no assertion can witness the island letting go; the only
  witness is garbage collection, and a GC-dependent test SKIPS on a busy runner
  — which the mutation gate reads as a surviving mutant. The first scoped sweep
  of this PR measured exactly that: `zfa_store.dart:332` (`zfaReleaseIsland(_owner)`)
  undetected, 1 of 82. Under AGENTS.md's mutant rule an unobservable statement is
  a source-shape finding, so the release stays where it *is* observable — on the
  owner's lifetime — and the word `dispose()` gives is narrowed to what it can
  prove: island lifetime is the owner's, and a disposer drops the store.

#### S6 amendment (review finding, `zfa_store.dart` `_notify` / `dispose`)

- **Landing shape:** `dispose()` **publishes the emptied store once** — the
  store-wide counter takes a single final bump and every live per-type /
  per-key scope is stamped with it, all inside one `zfaBatch` — after
  `_data.clear()`.
- **Reason:** the first shape left the contract split. `dispose()` documented
  "stored entities are dropped", but a held watch signal kept its last entity,
  so a disposed store retained an entity the disposer believed gone (review:
  `watchAll(...).value` still returned the product while `readAll` was empty).
  A signal's cached value is cleared by *notifying* it: dropping the map that
  minted the signal cannot reach the value the signal already published, which
  is why the review's suggested `_typeRevisions.clear()` alone was not taken as
  the mechanism. The maps still die with the store object, and an explicit
  clear is unobservable once no mutation can bump them again (the S6 rule
  above).
- **Cost, paid deliberately:** the two PR tests that encoded the old "held
  signals never change again" half of the contract are updated — the final
  publish is asserted, not assumed away — and `dispose()` stays idempotent via
  its `_disposed` guard, asserted by the counter not moving on the second call.

### S7 — a watch is a CANCELLABLE handle, not a bare signal

- **Rejected shape:** `watchDocument` / `watchAll` / `watchQuery` returning the
  `ZfaSignal` they publish, as the first shape did.
- **Landed shape:** they return `ZfaWatch<T>` — `value`, `isDisposed`,
  `dispose()`. `dispose()` releases the `ZfaEffect` behind the watch:
  `ZfaEffect.dispose()` drops the dependencies it read and removes the node
  from the pending queue, so nothing schedules it and no queued run survives.
- **Reason:** a watch is minted per unit of UI (one per list row), and a bare
  signal gave the caller no way to release the effect behind it. Every watch
  therefore accumulated one live effect per row, each re-running on every tick
  of its key/type, for the owner's whole lifetime. The owner's node list keeps
  the released (inert) node — that bookkeeping is unobservable, the same ruling
  as S6 — but an inert node has no dependencies and is never scheduled, so the
  reactive graph stops growing with the view.
- **Testable, therefore landed:** every line of the release is witnessed —
  `isDisposed`, no re-run after a later mutation (the dropped dependencies),
  and a run that was already queued at release time never executing (the queue
  removal).

### S8 — one mutation drains ONCE: every scoped tick lands before the drain

- **Rejected shape:** `_notify` / `_notifyBatch` writing `_revision.value`
  first, then the type/key ticks (the first shape).
- **Landed shape:** all of a mutation's writes ride one `zfaBatch`, scoped
  ticks first and the store-wide counter last.
- **Reason (two defects, one cause):** `_revision.value = next` drains the
  effect queue synchronously, so a store-wide subscriber that throws escaped
  `_notify` and skipped `_touchType` / `_touchKey` entirely — the entity was
  stored but every key/type watcher kept its previous value until an unrelated
  mutation of the same key/type. The same ordering also double-ran a node that
  reads both a store-wide and a scoped read: once on the stale signal value,
  then again on the fresh one. Both are asserted in
  `test/unit/store/zfa_store_watch_test.dart` (group "notification ordering —
  one drain per mutation").

## Related

- zuraffa_core #73 (`throwIfCancelled` + `ZfaUseCase.call`), #74 (annotation
  ownership), #75 (presentation contracts)
- zuraffa_core #149 (ZFC-008 per-key / per-type store signals + `batch` — the
  S1–S5 rulings above)
- zuraffa_core #77 (durable archetype shapes — the rulings recorded in
  "Archetype shape decisions (#77 review)" above), #108 (task/phase models that
  must conform to or supersede them), #114 (WAL integrity/checksum)
- zuraffa_codegen #126 (five-gate pipeline), #128 (self-host façade), #124 (`make`),
  #104 (ZCG-011 Layer3PersistenceFactory), #106 (Layer3DiBootstrapFactory)
- zuraffa #2358 (conformance epic)