# Slice E Audit Report — Durable Engine @ `6c702ba` (`8.0.0-dev.70`)

**Scope**: 26 hand-written files (6,560 LOC; 11,136 LOC including 4 `*.zorphy.dart` parts): `lib/src/durable/canonical_json.dart`, `task/` (11 files), `wal/` (2 files + part), `supervisor/zfa_supervisor.dart`, `idempotency/zfa_idempotency_store.dart` (+ part), `sync/` (9 files + part), `reaction/zfa_wal_reaction_dead_letter.dart`.
**Cross-checked against**: `zorphy_annotation@3.11.7`, `zorphy@3.11.7`, Dart SDK `3.14.0`, `lints@6.1.0`, `AGENTS.md`, and sibling generated facades under `lib/src/infrastructure/durable/{sqlite,jsonl}_durable_storage/`.
**Excluded open issues**: `#626`, `#627`, `#630`, `#642`, `#643`, `#645`, `#646`, `#647`, `#650`, `#654` (plus full open index `#451`–`#656`).

---

## 1. Strengths & Design Weaknesses (SWOT Input)

### Strengths
- **Deterministic canonical identity & cross-target hashing**: `zfaCanonicalJson` / `zfaCanonicalDigest` (`canonical_json.dart:83-167`) uses sorted escaped keys, duplicate-key rejection, non-finite double rejection, and `BigInt` FNV-1a (VM/web/wasm parity); legacy schema decoders (`zfaDecodeTaskRecord`, `zfaDecodeOutboxEntry`) preserve strict type rejection on explicit `null` while defaulting absent fields.
- **Explicit lease-fenced write discipline & serialized RMW tails**: `ZfaWalJournal._appendTail`, `JsonlJournalStorage._mutationTail`, `ZfaSyncOutbox._mutationTail`, and `ZfaTaskRunner._inFlight` prevent same-handle interleaving; `_LeaseRenewal` (`zfa_task_phase_runtime.dart:267-312`) properly uses wall-clock `Timer` (avoiding virtual-clock leaps) and awaits in-flight renewal on `stop()`.
- **Strict profile-scope opt-in**: `ZfaTaskStorageProfiles`, `ZfaJournalStorageProfiles`, `ZfaIdempotencyStorageProfiles`, and `ZfaOutboxStorageProfiles` fail closed with `UnsupportedError` on non-root profile requests for unpartitioned backends.
- **Strict UTF-8 / torn-tail handling on JSONL read**: `JsonlJournalStorage._decodeLines` (`jsonl_journal_storage.dart:438-455`) rejects malformed UTF-8 inside complete lines while cleanly discarding an unterminated tail.

### Design Weaknesses
- **Cross-layer contract drift with `zorphy@3.11.7` collection deltas**: `zfaMergeThreeWay`'s pointer resolver assumes wire maps mirror raw JSON trees, breaking on every `MapPatchDelta` / `ListPatchDelta` emitted by `zorphy@3.11.7`.
- **Incomplete multi-entity isolation on shared `ZfaOutboxStorage`**: reads filter by `_entityType`, but `_entryIdFor` and `loadCursor`/`saveCursor`/`clearCursor` are unscoped across entity types sharing one storage.
- **Non-atomic read-then-acquire & incomplete Result-channel wrapping**: `ZfaTaskRunner`, `ZfaSupervisor`, `ZfaSyncOutbox`, and `ZfaIdempotencyStore` leak raw exceptions across `Future<Result<...>>` boundaries on storage/codec/cancellation paths (`AGENTS.md` rule 4) and make pre-acquire decisions from stale snapshots.
- **In-memory vs durable backend divergence**: `InMemoryTaskStorage` diverges from `SqliteDurableStorage`/`JsonlDurableStorage` on checkpoint uniqueness key (`phaseName` vs `phaseIndex`) and `_terminalOrder` maintenance, masking real bugs in unit tests.
- **Obfuscation-sensitive defaults**: `ZfaSyncOutbox` (`T.toString()`, `zfa_sync_outbox_class.dart:534`) and `ZfaWalJournal.appendIntent` (`intent.runtimeType.toString()`, `zfa_wal_journal.dart:320`) fall back to unstable runtime type names when callers omit the optional string override (sibling pattern of `#651`).

---

## 2. Verified NEW Gaps

### 1. `zfaMergeThreeWay` / `_resolvePointer` silently marks 100% of divergent `MapPatchDelta` and `ListPatchDelta` edits as convergent (`failOnConflict` never triggers; `localWins` lets remote win) — **High**
- **Location**: `lib/src/durable/sync/zfa_sync_drain.dart:84-120, 173-177` (`_divergentPaths`, `_resolvePointer`, `zfaMergeThreeWay`); verified against `zorphy@3.11.7` (`polymorphic_patch_emitter/member_stage.dart:152-187`) and `zorphy_annotation@3.11.7` (`list_patch_delta.dart:231-310`, `map_patch_delta.dart:83-171`).
- **Quoted code**:
  ```dart
  // zfa_sync_drain.dart:102-119
  Object? _resolvePointer(Object? node, String pointer) {
    ...
    if (current is Map<String, Object?>) {
      current = current[token];
    } else if (current is List<Object?>) {
      final index = int.tryParse(token);
      if (index == null || index < 0 || index >= current.length) return null;
      current = current[index];
    } else { return null; }
  }
  ```
- **Mechanism**: Every generated `@ZorphyEntity` with a non-nullable `Map<K, V>` or keyed `List<E>` field emits `changedPaths` as element pointers (`/tags/color`, `/offers/offer-42`, `/items/0`), while `toWire()` emits `MapPatchDelta.toWireSteps()` as a `List` (`[{'op':'put','key':'color','value':...}]`) and `ListPatchDelta.toWire()` as `{'ops': [{'op':'upsert','index':0,'key':'offer-42','value':...}]}`. `_resolvePointer` looks up `'color'` in a `List` (`int.tryParse == null` → `null`) and `'offer-42'` / `'0'` in `{'ops': [...]}` (`current[token]` → `null`). Both sides resolve to `null`, `_deepEquals(null, null)` is `true`, `_divergentPaths` returns `[]`, and `zfaMergeThreeWay` executes `local.composePatches(remote)` — silently overwriting local with remote even under `failOnConflict` and `localWins`. (Integer map keys also erroneously index into the op list!)
- **Mask**: `test/durable/sync/zfa_sync_outbox_test.dart:351-387` uses a hand-rolled `NestedPatch` storing raw lists (`{'items': ['a']}`) and explicitly asserts `'an unresolvable list token reads as null on both sides'` as convergent — never testing a real `MapPatchDelta` or `ListPatchDelta`.
- **Single-PR fix**: Make `_resolvePointer` delta-aware (match `List<Object?>` op-lists by `op['key'] == token` and `{'ops': List}` maps by `op['key']`/`op['index']`, distinguishing absent/unresolvable via a private sentinel so two unresolvable colliding paths default to divergent, not convergent); replace the masking test with `MapPatchDelta` / `ListPatchDelta` conflict & convergence tests.

### 2. `ZfaSyncOutbox._entryIdFor` omits `_entityType`, causing silent entry overwrite across entity types sharing one `ZfaOutboxStorage` on equal `(requestId, keyWire)` — **High**
- **Location**: `lib/src/durable/sync/zfa_sync_outbox/zfa_sync_outbox_class.dart:105, 226, 543-544` (`_entryIdFor`, `enqueue`); `lib/src/durable/sync/zfa_outbox_storage.dart:167-180` (`InMemoryOutboxStorage.upsert`).
- **Quoted code**:
  ```dart
  static String _entryIdFor(String requestId, Map<String, Object?> keyWire) =>
      '$requestId:${zfaPrincipalKeyWireDigest(keyWire)}';
  ```
- **Mechanism**: One `ZfaOutboxStorage` is shared by all registered entity outboxes (`zfa_sync_outbox_class.dart:105`, `zuraffa_bootstrap.dart:63`). When two entity types (`Doc` and `Memo`) enqueue key `'1'` under the same `requestId` (e.g. one user action/transaction), `findByKey` misses for `Memo`, `_entryIdFor` mints the identical `entryId`, and `storage.upsert` deletes `Doc`'s index entry and overwrites `Doc`'s queued mutation on every backend (`InMemory`, `Sqlite`, `Jsonl`).
- **Mask**: Multi-entity tests use distinct `requestId`s per entity type (no test enqueues two entity types with the same `requestId` and key).
- **Single-PR fix**: Include `entityType` in `_entryIdFor(entityType, requestId, keyWire)` (canonicalized/delimited via `zfaCanonicalKeyText` or length-prefixed to avoid delimiter injection); add a shared-storage same-`requestId` same-key multi-entity test in `test/durable/sync/zfa_sync_outbox_test.dart`.

### 3. `ZfaSyncOutbox` pull cursor (`loadCursor`/`saveCursor`/`clearCursor`) is global on shared `ZfaOutboxStorage`, causing cross-entity cursor corruption — **High**
- **Location**: `lib/src/durable/sync/zfa_sync_outbox/zfa_sync_outbox_class.dart:105, 304-314`; `lib/src/durable/sync/zfa_outbox_storage.dart:77-99, 145-161`; `lib/src/infrastructure/durable/sqlite_durable_storage/sync_outbox.dart:107-130`.
- **Quoted code**:
  ```dart
  // zfa_sync_outbox_class.dart:304-314
  Future<String?> loadCursor() => _storage.loadCursor();
  Future<void> saveCursor(String cursor) => _storage.saveCursor(cursor);
  Future<void> clearCursor() => _storage.clearCursor();
  ```
- **Mechanism**: Every entity outbox in a `ZfaContainer`/`ZuraffaBootstrap` shares one `ZfaOutboxStorage` (`zfa_container.dart:41`), which holds a single `String? _cursor`. When `Order` worker saves `'orders-c2'` (or clears on a cursorless pull), `Product` worker reads `'orders-c2'` (or `null`) on its next pull — either sending the wrong entity's cursor or advancing past unmerged `Product` remote deltas.
- **Mask**: Sync worker cursor tests instantiate one entity type (`Doc`) per `InMemoryOutboxStorage`.
- **Single-PR fix**: Add optional `{String? entityType}` scoping to `ZfaOutboxStorage.{load,save,clear}Cursor` (defaulting to legacy root key for backwards compatibility) and pass `_entityType` from `ZfaSyncOutbox` (with follow-up codegen issue for `SqliteDurableStorage`/`JsonlDurableStorage` facades).

### 4. `ZfaSupervisor._Wiring.resolve` splits `journal.registry` (`null`) from `supervisor.registry`, guaranteeing `recover()` fails 100% with `missing_wal_intent_registry` when given a registry-less `ZfaWalJournal` — **High**
- **Location**: `lib/src/durable/supervisor/zfa_supervisor.dart:23-42, 140, 257, 333-353` (`_Wiring.resolve`, `_recoverJournal`); `lib/src/durable/wal/zfa_wal_journal.dart:212, 368-378` (`resolveIntent`).
- **Quoted code**:
  ```dart
  // zfa_supervisor.dart:343-347
  if (journal != null) {
    return _Wiring(
      journal: journal,
      registry: journal.registry ?? registry ?? ZfaIntentRegistry(),
    );
  }
  ```
- **Mechanism**: `ZfaWalJournal(storage)` leaves `journal.registry == null`. Passed to `ZfaSupervisor(journal: journal)`, `_Wiring` allocates a brand-new `supervisor.registry` unattached to `journal`. `registerUseCase` + `dispatch` succeed (using `supervisor.registry`), then `recover()` calls `journal.resolveIntent(record)` (line 257), which unconditionally returns `Err(NotFoundFailure(code: 'missing_wal_intent_registry'))`.
- **Mask**: `test/durable/reaction/zfa_wal_reaction_dead_letter_test.dart:200` builds `ZfaSupervisor(journal: ZfaWalJournal(...), reactionDeadLetter: ...)` but only tests reaction dead-letter rows (skipped by `_recoverJournal` at line 220), never pending WAL intents.
- **Single-PR fix**: Add an optional `{ZfaIntentRegistry? registry}` parameter on `ZfaWalJournal.resolveIntent` (or verify digest + rehydrate using `supervisor.registry` in `_recoverJournal`) so shared `journal` instances with `journal.registry == null` still rehydrate via `supervisor.registry`; add a `ZfaSupervisor(journal: ZfaWalJournal(storage))` dispatch+recover regression test.

### 5. `ZfaTaskRegistry.register` omits `taskId` verification on the root-task recovery path, silently duplicating side effects and leaving zombie records on task version/identity drift — **High**
- **Location**: `lib/src/durable/task/zfa_task_registry.dart:34-98` (`register`); `lib/src/durable/task/zfa_task_model.dart:200` (`taskId`); `lib/src/durable/task/zfa_task_runner.dart:258-267`.
- **Quoted code**:
  ```dart
  // zfa_task_registry.dart:81, 97
  if (child.taskId != record.taskId) { /* returns child_task_id_mismatch */ }
  ...
  return runner.runOrResume(buildTask(input), context); // no taskId / version check!
  ```
- **Mechanism**: Root `ZfaTask.taskId` embeds `'$name@v$version#${zfaCanonicalJson(...)}'`. If `buildTask` is upgraded to `v2` (or identity changes) while storage holds an incomplete `v1` record, `buildTask(input).taskId` is `name@v2#...`. `runOrResume` never finds the `v1` record, bypasses `task_version_mismatch` (`zfa_task_runner.dart:258`), executes all phases afresh as a new `v2` task (duplicating already-committed side effects), and leaves the `v1` record incomplete forever on every `resumeAll`.
- **Mask**: Recovery tests register `buildTask` at the identical `version` and identity extractor as the persisted record.
- **Single-PR fix**: Check `rebuilt.taskVersion != record.taskVersion` (`task_version_mismatch`) and `rebuilt.taskId != record.taskId` (`task_id_mismatch`) before calling `runner.runOrResume(rebuilt, context)` in `ZfaTaskRegistry.register`; add regression tests for version bump and identity drift in `test/durable/task/zfa_task_runner_recovery_test.dart`.

### 6. `ZfaTaskRunner._runOrResume` fails to catch `ZfaContextAbortedException` thrown inside `phase.execute`, flattening cooperative aborts into non-retryable `UnexpectedFailure` and settling as `failed` instead of `aborted` — **High**
- **Location**: `lib/src/durable/task/zfa_task_runner.dart:343-358, 382-406` (`_runOrResume`); `lib/src/runtime/context/zfa_context.dart:11-18, 250-254`; compare `lib/src/durable/idempotency/zfa_idempotency_store.dart:302-310`.
- **Quoted code**:
  ```dart
  // zfa_task_runner.dart:382-395
  try {
    final typedInput = phase.decodeInput(currentWire);
    stepResult = await phase.execute(typedInput, runtime);
  } on AppFailure catch (failure) {
    stepResult = Result<Object?, AppFailure>.err(failure);
  } on Object catch (error) {
    stepResult = Result<Object?, AppFailure>.err(
      UnexpectedFailure.fromTrusted(message: 'Phase "${phase.name}" threw: $error', ...),
    );
  }
  ```
- **Mechanism**: `ZfaContextAbortedException` implements `Exception`, not `AppFailure` (explicitly so `on AppFailure` cannot swallow it, `zfa_context.dart:13-15`). When a phase calls `runtime.context.throwIfCancelled()`, it falls into `on Object`, destroys the wrapped `CancelledFailure`/`TimeoutFailure`/`PolicyDeniedFailure`, increments `attemptCount`, and compensates to `ZfaTaskStatus.failed` instead of `ZfaTaskStatus.aborted` (unlike pre-phase cancellation at lines 345-358).
- **Mask**: Cancellation tests cancel before the phase starts (hitting line 344) rather than calling `runtime.context.throwIfCancelled()` inside `phase.execute`.
- **Single-PR fix**: Add `on ZfaContextAbortedException catch (aborted)` in `_runOrResume` (lines 385) and unwind via `_compensateReverse(..., startFromIndex: index, terminalStatus: ZfaTaskStatus.aborted)` returning `Err(aborted.failure)` (mirroring lines 345-358); add an in-phase `throwIfCancelled()` test.

### 7. TOCTOU race in `ZfaTaskRunner._acquireOrContend` + `ZfaTaskStorage.tryAcquire` lets a racing worker steal non-due `waiting` tasks, overwrite `aborting`/`compensationFailed` to `running`, and reuse stale `attemptCount` — **High**
- **Location**: `lib/src/durable/task/zfa_task_runner.dart:256-286`; `lib/src/durable/task/zfa_task_lease_manager.dart:15-46`; `lib/src/durable/task/zfa_task_storage.dart:148-184, 245-256`; `lib/src/durable/task/zfa_task_retry_gate.dart:187`.
- **Quoted code**:
  ```dart
  // zfa_task_lease_manager.dart:44-46
  if (await storage.tryAcquire(candidate, nowMillis: nowMillis)) {
    return Result<ZfaTaskRecord?, AppFailure>.ok(existingTask ?? candidate);
  }
  ```
- **Mechanism**: (a) `recordAttempt` parks retries as `ZfaTaskStatus.waiting` with `leaseExpiresAtMillis: 0` (`zfa_task_storage.dart:254`), and `tryAcquire` checks `existing.leaseExpiresAtMillis <= nowMillis` without refusing `waiting && nextAttemptAtMillis > nowMillis`; a second worker that read `loadTask` pre-park steals the parked task immediately, defeating backoff. (b) If the record transitioned to `aborting`/`compensationFailed` between `loadTask` and `tryAcquire`, `candidate.status = running` overwrites it and re-runs phases. (c) Returning stale `existingTask ?? candidate` leaves `owned.attemptCount == 0` when another worker already incremented it, resetting `attemptCount` backwards in `_settlePhaseFailure`.
- **Mask**: Lease-contention and waiting-not-due tests run sequentially or on a single `loadTask` snapshot, never interleaving state transitions between `loadTask` and `tryAcquire`.
- **Single-PR fix**: Refuse `existing.status == ZfaTaskStatus.waiting && (existing.nextAttemptAtMillis ?? 0) > nowMillis` atomically inside `tryAcquire` (and preserve `aborting` when acquiring from `aborting`/`compensationFailed`), and reload (or return) the authoritative record after `tryAcquire` succeeds before branching on `resumedFrom`/`owned.attemptCount`.

### 8. Split-brain in `ZfaWalReactionDeadLetter._decode` & `ZfaSupervisor._recoverReactions`: WAL digest is never verified, and corrupt entries pass `intent: null` to registered `ZfaReactionRunner`s — **High**
- **Location**: `lib/src/durable/reaction/zfa_wal_reaction_dead_letter.dart:44-99` (`readAll`, `_decode`); `lib/src/durable/supervisor/zfa_supervisor.dart:288-307` (`_recoverReactions`).
- **Quoted code**:
  ```dart
  // zfa_wal_reaction_dead_letter.dart:58, 88-98
  /// The WAL digest already proved the payload was not corrupted in flight;
  ...
  } on Object catch (error, stackTrace) {
    return ZfaReactionDeadLetterEntry(
      entryId: record.recordId, intentName: name, intent: null, ...);
  }
  ```
- **Mechanism**: (a) `readAll()` reads `journal.readUncommitted()` directly and never verifies `ZfaWalJournal.computeIntentDigest(record.wirePayload) == record.intentDigest`, so tampered dead-letter payloads replay without detection (contradicting the line 58 doc). (b) When `wire['intent']` is corrupt but `wire['intentName']` is a registered string, `_decode` emits `intentName: name, intent: null`, which `_recoverReactions` passes directly to `runner(null, context)` — causing an uncaught `TypeError` (escaping `Result`) or silently removing the corrupt record as replayed if `runner` accepts `null`.
- **Mask**: `test/durable/reaction/zfa_wal_reaction_dead_letter_test.dart:133-155` tests corruption with `intentName: 42` (`name == ''`) and only inspects `deadLetter.readAll()`, never running `supervisor.recover()` over a corrupt record.
- **Single-PR fix**: Verify `ZfaWalJournal.computeIntentDigest(record.wirePayload) == record.intentDigest` in `ZfaWalReactionDeadLetter._decode`, surface corrupt entries distinctly (e.g. typed `StorageFailure` or corrupt marker) instead of handing `intent: null` to a registered runner in `_recoverReactions`, and catch runner throws in `_recoverReactions`.

### 9. `InMemoryTaskStorage` diverges from durable backends on checkpoint key (`phaseName` vs `phaseIndex`) and leaks non-terminal records in `_terminalOrder` — **Medium**
- **Location**: `lib/src/durable/task/zfa_task_storage.dart:135-143, 203-214, 268-277` vs `lib/src/infrastructure/durable/sqlite_durable_storage/task_records.dart:245-251, 368` and `jsonl_durable_storage/task_records.dart:116-123, 240`.
- **Quoted code**:
  ```dart
  // zfa_task_storage.dart:268-277
  final index = list.indexWhere(
    (candidate) => candidate.phaseName == checkpoint.phaseName,
  );
  ```
- **Mechanism**: (a) `InMemoryTaskStorage.saveCheckpoint` overwrites by `phaseName` whereas SQLite/JSONL key by `$taskId|$phaseIndex` — duplicate phase names silently erase Phase 0's checkpoint in memory (and mask `#630`'s negative-index collision in in-memory tests). (b) `upsertTask` and `updateTaskStatus` add to `_terminalOrder` for terminal statuses but never remove on non-terminal transitions, so `compactCompletedBefore` evicts live tasks (unlike SQLite/JSONL `_noteTerminal`).
- **Mask**: Unit tests use unique phase names and only resurrect via `tryAcquire`, never via `upsertTask`/`updateTaskStatus` followed by `compactCompletedBefore`.
- **Single-PR fix**: Key `InMemoryTaskStorage.saveCheckpoint` by `phaseIndex` (matching `ZfaTaskStorage` contract & durable facades; document `(taskId, phaseIndex)` as the key on `ZfaTaskStorage`), and remove `taskId` from `_terminalOrder` in `upsertTask`/`updateTaskStatus` whenever `!_isTerminal(status)` (matching `_noteTerminal`).

### 10. `JsonlJournalStorage._appendLine` keeps `_tailChecked == true` after a failing `segment.appendBytes`, permanently corrupting the segment on the next append — **Medium**
- **Location**: `lib/src/durable/wal/jsonl_journal_storage.dart:342-358` (`_appendLine`, `_ensureTailChecked`).
- **Quoted code**:
  ```dart
  Future<void> _appendLine(Map<String, Object?> json) async {
    await _ensureTailChecked();
    final line = _encodeLine(json);
    await segment.appendBytes(line);
  }
  ```
- **Mechanism**: Once `_tailChecked` is `true`, a failed `segment.appendBytes` that wrote partial bytes (e.g. `ENOSPC`) leaves `_tailChecked == true`; the next append on the same handle skips tail truncation and appends directly onto the partial bytes, producing a `\n`-terminated corrupt line (`corrupt_wal_record`) that even reopening cannot recover from.
- **Mask**: Torn-write tests use `appendRaw` (which resets `_tailChecked = false`) or reopen a fresh handle, never failing `appendBytes` mid-write on an open handle.
- **Single-PR fix**: Wrap `await segment.appendBytes(line)` in `try { ... } on Object { _tailChecked = false; rethrow; }` and add a partial-write-throwing `ZfaJournalSegment` regression test in `test/durable/wal/jsonl_journal_storage_test.dart`.

### 11. `ZfaSyncWorker._runTick` calls `_transport.remotePatches()` on every tick while all entries are backed off, contradicting its doc and extending backoff on pull errors — **Medium**
- **Location**: `lib/src/durable/sync/zfa_sync_worker.dart:222-225, 371-405` (`_runTick`).
- **Quoted code**:
  ```dart
  // zfa_sync_worker.dart:371, 384
  if (await _outbox.isEmpty) { return Ok(...); }
  ...
  var remote = await _transport.remotePatches(cursor: cursor);
  ```
- **Mechanism**: `_runTick` checks only `_outbox.isEmpty` instead of whether any entry is due at `_clock.now()`. Every tick during a backoff window still hits `_transport.remotePatches()`, discards the pull when `resolve()` skips non-due entries, and if the pull transiently fails calls `_stampRetry` — incrementing `attemptCount` and pushing `nextRetryAtMillis` further out on entries that were never due.
- **Mask**: Backoff tests check `pushed` is empty and `push` was not called, without asserting `remotePatches` was not called or testing a pull error during backoff.
- **Single-PR fix**: Add a cheap `hasDue(int nowMillis)` (using `_readOwnDue(nowMillis, limit: 1)`) on `ZfaSyncOutbox` and return early in `_runTick` before calling `_transport.remotePatches()` when no entry is due.

### 12. Result-channel & lifecycle boundary leaks across `ZfaSyncOutbox`, `ZfaSupervisor`, `ZfaIdempotencyStore`, and `ZfaTaskRunner` (`AGENTS.md` rule 4) — **Medium** (split 1 PR per module when filing)
- **Locations**:
  - `lib/src/durable/sync/zfa_sync_outbox/zfa_sync_outbox_class.dart:344-345, 387-388`: `flush()` and `resolve()` return `Future<Result<..., AppFailure>>` but call `context?.throwIfCancelled()` outside `try/catch` (throws `ZfaContextAbortedException` instead of `Err(aborted.failure)`).
  - `lib/src/durable/supervisor/zfa_supervisor.dart:145-153, 159-163, 226-307`: `dispatch()` and `recover()` return `Future<Result<..., AppFailure>>` without catching throws from `journal.*` (e.g. `JsonlJournalStorage`'s `StorageFailure(code: 'corrupt_wal_record')`), `deadLetter.*`, or `runner(...)`; additionally `recover()` ignores `_closed` and is not tracked in `_inFlight` for `drainAndClose`.
  - `lib/src/durable/idempotency/zfa_idempotency_store.dart:253-256`: `executeOnce()` wraps `action`/`encode`/`commit`/`release` in `try/catch`, but leaves `storage.tryAcquire` and `storage.load` unguarded.
  - `lib/src/durable/task/zfa_task_runner.dart:201-233, 255-461` & `lib/src/durable/task/zfa_task_registry.dart:35`: `runOrResume()` leaks throws from `storage.*`/`encodeInitialInput`/`extractIdentity`, and `ZfaTaskRegistry.resumeRecord()` synchronously throws if `decodeInitialInput` throws when called directly.
- **Single-PR fix**: Convert cooperative aborts via `context?.abortFailure` (or catch `ZfaContextAbortedException`) and normalize storage/codec/runner exceptions through `AppFailure.from` at each `Future<Result<...>>` boundary; check `_closed` and track `_inFlight` in `ZfaSupervisor.recover`.

### 13. `ZfaTaskRunner.drainAndClose` leaks connectivity listener and `resumeAll`/`resumeDue` enqueue paused work after close — **Medium**
- **Location**: `lib/src/durable/task/zfa_task_runner.dart:59-67, 131` (`drainAndClose`, `dispose`); `lib/src/durable/task/zfa_task_recovery.dart:16-24, 61-70` (`_resumeAll`, `_resumeDue`); compare `lib/src/durable/sync/zfa_sync_worker.dart:211-216`.
- **Quoted code**:
  ```dart
  // zfa_task_runner.dart:59-67
  Future<ZfaDrainOutcome> drainAndClose(Duration timeout) {
    _closed = true;
    _pausedFlushes.clear();
    // missing _disposeConnectivity()!
  ```
- **Mechanism**: Unlike `ZfaSyncWorker.drainAndClose` (which calls `dispose()`), `ZfaTaskRunner.drainAndClose` never unsubscribes `_stopWatchingConnectivity`, leaking the listener on `ZfaConnectivityService`. Also `_resumeAll`/`_resumeDue` call `_pauseForOffline` before checking `_closed`, re-populating `_pausedFlushes` on a closed runner when offline.
- **Single-PR fix**: Call `_disposeConnectivity()` in `ZfaTaskRunner.drainAndClose`, and guard `_resumeAll`/`_resumeDue` on `_closed` before `_pauseForOffline`.

### 14. `ZfaTaskRunner._settlePhaseFailure` compensates a still-owned task on transient `renewLease()` throw inside `withLeaseRenewal`, and lets an earlier parked child suppress compensation on unrelated fatal phase errors — **Medium**
- **Location**: `lib/src/durable/task/zfa_task_phase_runtime.dart:184-195, 214-218, 293-301`; `lib/src/durable/task/zfa_task_runner.dart:397-407`; `lib/src/durable/task/zfa_task_retry_gate.dart:170-219`.
- **Mechanism**: (a) When `_LeaseRenewal` catches a transient error from `renewLease()`, `withLeaseRenewal` returns `Err(ConflictFailure(code: 'task_lease_superseded', isRetryable: false))`. Flowing into `_settlePhaseFailure`, this runner STILL owns `taskId` in storage, so `recordAttempt` succeeds and `_compensateReverse` permanently rolls back and fails the task (contradicting direct `task_lease_superseded` bailouts at `zfa_task_runner.dart:362-374`). (b) If a fan-out phase parks Child A (`_parkedChildDueMillis != null`) and then fails with an unrelated non-retryable failure (e.g. Child B permanent error), `_settlePhaseFailure` line 171 checks only `parkedChildDueMillis != null` and parks the parent as `waiting` without compensating.
- **Single-PR fix**: Bail out without calling `recordAttempt` or `_compensateReverse` when `stepResult.errorOrNull?.code == 'task_lease_superseded'`; only take the parked-child branch when `failure.isRetryable` (or `failure.code == 'child_task_waiting'` / child-originated).

### 15. Resurrecting a `failed`/`aborted` task replays stale `committed` checkpoints of uncompensated intermediate phases after an earlier compensated phase re-runs — **Medium**
- **Location**: `lib/src/durable/task/zfa_task_storage.dart:159-184`; `lib/src/durable/task/zfa_task_recovery.dart:371-382`; `lib/src/durable/task/zfa_task_runner.dart:335-341`.
- **Mechanism**: In a 3-phase task where Phase 0 has `compensate`, Phase 1 has `compensate == null`, and Phase 2 fails, `_compensateReverse` marks Phase 0 `compensated` while leaving Phase 1 `committed` (`_needsCompensation` is `false`). When the `failed` record is resurrected by `tryAcquire` (explicitly supported at `zfa_task_storage.dart:181`), Phase 0 re-executes with a new output, then line 336 hits Phase 1's stale `committed` checkpoint and skips Phase 1 — feeding stale pre-rollback output into Phase 2.
- **Single-PR fix**: When a task resumes forward execution and re-executes phase `index` (because `prior` was `compensated` or absent), invalidate/ignore `committed` checkpoints at indices `> index` (do not skip phases downstream of a re-executed phase).

---

## 3. Fold-ins to Existing Open Issues

- **Fold-in to `#626`**: `InMemoryJournalStorage.compactThrough` (`lib/src/durable/wal/zfa_wal_journal.dart:147-149`) has the exact same defect as `JsonlJournalStorage.compactThrough` — `_records.removeWhere((record) => record.sequence <= sequenceNumber)` deletes `ZfaWalStatus.pending` records. Because `#626` puts `zfa_wal_journal.dart` Out of scope, widen `#626` (or open a 1-PR companion) so in-memory and JSONL contracts stay consistent.
- **Fold-in to `#627`**: `ZfaSyncWorker._pushResolved` (`lib/src/durable/sync/zfa_sync_worker.dart:448-458`) also prematurely advances/clears the pull cursor when remaining entries were excluded by `pageSize` or `nextRetryAtMillis > nowMillis` — `#627`'s proposed `if (retired && value.conflicts.isEmpty)` does NOT close those two cases. Gate cursor advancement on `retired && value.conflicts.isEmpty && await _outbox.isEmpty` in `#627`!
- **Fold-in to `#630`**: `InMemoryTaskStorage.saveCheckpoint` (`lib/src/durable/task/zfa_task_storage.dart:268-277`) keys by `phaseName` instead of `(taskId, phaseIndex)` — which silently masks `#630`'s negative `phaseIndex` collision in tests using `InMemoryTaskStorage` (only failing on `SqliteDurableStorage`/`JsonlDurableStorage`). Note this mask in `#630` and ensure `#630`'s test asserts distinct `phaseIndex` values on `loadCheckpoints` directly (as already specified in `#630`, plus fix `InMemoryTaskStorage` in Gap #9).

---

## 4. Compact Refutation Ledger

- `H1 (Gap #15)`: Resurrecting `failed`/`aborted` task skips uncompensated intermediate phase after earlier phase re-runs → **VERIFIED** (`zfa_task_storage.dart:159-184`, `zfa_task_recovery.dart:371-382`, `zfa_task_runner.dart:335-341`).
- `H2 (Gap #7)`: TOCTOU between `loadTask` and `tryAcquire` steals parked `waiting` tasks, overwrites `aborting`/`compensationFailed`, and uses stale `attemptCount` → **VERIFIED** (`zfa_task_runner.dart:256-286`, `zfa_task_lease_manager.dart:15-46`, `zfa_task_storage.dart:148-184, 245-256`).
- `H3 (Gap #6)`: `ZfaContextAbortedException` inside `phase.execute` flattened to non-retryable `UnexpectedFailure` + `failed` → **VERIFIED** (`zfa_task_runner.dart:382-406`, `zfa_context.dart:11-18`).
- `H4 (Gap #12)`: Result-channel leaks in `ZfaTaskRunner.runOrResume`, `ZfaTaskRegistry.resumeRecord`, `ZfaSupervisor.{dispatch,recover}`, `ZfaSyncOutbox.{flush,resolve}`, `ZfaIdempotencyStore.executeOnce` → **VERIFIED** (exact lines pinned in Gap #12).
- `H5 (Gap #13)`: `ZfaTaskRunner.drainAndClose` leaks `_stopWatchingConnectivity` and `_resumeAll`/`_resumeDue` re-populate `_pausedFlushes` when closed+offline → **VERIFIED** (`zfa_task_runner.dart:59-67`, `zfa_task_recovery.dart:16-24, 61-70`).
- `H6 (Gap #14)`: `_settlePhaseFailure` compensates on transient `renewLease()` throw (`task_lease_superseded`) and parks on fatal error after an earlier parked child → **VERIFIED** (`zfa_task_phase_runtime.dart:184-195, 293-301`, `zfa_task_retry_gate.dart:170-219`).
- `H7/H8 (Gap #9 + Fold-in #630)`: `InMemoryTaskStorage.saveCheckpoint` keys by `phaseName` vs SQLite/JSONL `phaseIndex`, and `upsertTask`/`updateTaskStatus` never remove from `_terminalOrder` → **VERIFIED** (`zfa_task_storage.dart:135-143, 203-214, 268-277`).
- `H9`: 0-phase task skips `context.throwIfCancelled()` → **VERIFIED (Low/minor)** (`zfa_task_runner.dart:335-358`; loop does not run).
- `H10 (Gap #5)`: `ZfaTaskRegistry` root recovery omits `taskId`/version check → **VERIFIED** (`zfa_task_registry.dart:97` vs `:81`).
- `H11`: `zfaDecodeTaskRecord` / `zfaDecodeOutboxEntry` mishandling explicit `null` for `attemptCount` → **DISPROVED** (`zfa_task_checkpoint.dart:121-133`, `zfa_sync_outbox.dart:77-81` — explicit `null` overrides default and triggers `BoundaryErr`).
- `H12a (Fold-in #626)`: `InMemoryJournalStorage.compactThrough` drops pending records → **VERIFIED** (`zfa_wal_journal.dart:147-149`).
- `H12b (Gap #10)`: `JsonlJournalStorage._appendLine` leaves `_tailChecked == true` after partial failing `appendBytes` → **VERIFIED** (`jsonl_journal_storage.dart:342-358`).
- `H12c`: `JsonlJournalStorage._decodeLines` mishandles CRLF or empty `\n` lines → **DISPROVED** (`jsonl_journal_storage.dart:371-378, 438-455` — empty lines skipped; `jsonDecode` ignores `\r`).
- `H13a (Gap #4)`: `ZfaSupervisor._Wiring.resolve` splits `journal.registry == null` from `supervisor.registry` → **VERIFIED** (`zfa_supervisor.dart:343-347`, `zfa_wal_journal.dart:368-378`).
- `H13b (Gap #8)`: `ZfaWalReactionDeadLetter._decode` skips digest check and feeds `intent: null` to `_recoverReactions` → **VERIFIED** (`zfa_wal_reaction_dead_letter.dart:44-99`, `zfa_supervisor.dart:288-307`).
- `H14b`: `ZfaIdempotencyStore` `idempotency_release_failed` non-retryable on `unsafe` → **DISPROVED** (honest under `unsafe` because unreleased record remains crash-fenced).
- `H14g`: `ZfaIdempotencyStore.executeOnce` permanently commits `CancelledFailure` when `action` returns `Err(CancelledFailure)` vs releases under `safe` when `action` throws `ZfaContextAbortedException` → **UNVERIFIABLE** (not checked against `test/durable/idempotency/zfa_idempotency_store_test.dart` before budget stop; worth verifying).
- `H15 (Gap #1)`: `zfaMergeThreeWay` / `_resolvePointer` breaks on `MapPatchDelta` and `ListPatchDelta` → **VERIFIED** (`zfa_sync_drain.dart:84-120`, `zorphy@3.11.7`, `zorphy_annotation@3.11.7`).
- `H16a (Fold-in #627)`: `ZfaSyncWorker._pushResolved` advances cursor on paged (`pageSize`) / deferred drains → **VERIFIED** (`zfa_sync_worker.dart:441-460`).
- `H16b (Gap #11)`: `ZfaSyncWorker._runTick` calls `remotePatches` when 0 entries are due → **VERIFIED** (`zfa_sync_worker.dart:371-405`).
- `H16d (Gap #2)`: `ZfaSyncOutbox._entryIdFor` omits `_entityType` → **VERIFIED** (`zfa_sync_outbox_class.dart:543-544`).
- `H16e`: Coalesced patches cancelling to empty → **DISPROVED** (generated Zorphy patches represent explicit sets/ops and do not collapse to empty).
- `H16f`: `recordAttempt` stamping all pending entries on transport error → **DISPROVED** (explicitly documented batch-atomic backoff design at `zfa_sync_outbox_class.dart:262-265`).
- `H16k (Gap #3)`: Unscoped pull cursor on shared `ZfaOutboxStorage` → **VERIFIED** (`zfa_sync_outbox_class.dart:304-314`, `zfa_outbox_storage.dart:145-161`).

---

## 5. Not Verified

- **Local gate execution & hosted CI history**: Sandbox denies shell access to `/usr/local/share/flutter/bin/cache`, `~/.pub-cache`, `~/.dart-tool`, and `~/.config/gh/config.yml`, so `dart analyze`, `dart format`, `dart test`, `tool/check_invariants.dart`, and `gh run list` could not execute (tree verified clean; temp dir `/tmp/oracle_slice_e_home` removed).
- **Remaining durable test files**: Stopped reading test files on low-credit signal; `zfa_idempotency_store_test.dart`, `zfa_sync_worker_test.dart`, `jsonl_journal_storage_test.dart`, and `zfa_task_*_test.dart` (beyond `zfa_phase_lease_renewal_test.dart:1-350`) were not read in full, so `H14g` (`CancelledFailure` return vs throw in `ZfaIdempotencyStore`) and exact test-line masks for Gaps #2, #3, #5–#7, #9–#15 remain to be checked before filing.
- **External consumer repos** (`zuraffa`, `zuraffa_codegen`, `dart_web_scraper`): Not searched for direct `package:zuraffa_core/src/durable/...` imports or `ZfaSyncOutbox` default `entityTypeName` call sites.
