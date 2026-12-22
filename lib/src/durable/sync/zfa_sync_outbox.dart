import 'dart:async';

import 'package:zorphy_annotation/zorphy_annotation.dart';
import 'package:zuraffa_core/runtime.dart';

import '../profile/zfa_profile_scope.dart';
import '../store/zfa_principal_key.dart';

part 'zfa_sync_outbox.zorphy.dart';

part 'zfa_outbox_storage.dart';
part 'zfa_sync_conflict.dart';
part 'zfa_outbox_codec.dart';
part 'zfa_sync_drain.dart';

/// A type-erased, durable sync-outbox entry as the storage seam sees it
/// (ZFC-023, #79 ruling row 3).
///
/// [ZfaOutboxStorage] operates on this non-generic record so one storage
/// backend serves every entity type; the typed [ZfaSyncOutbox] bridges typed
/// keys and `ZorphyPatch<T>` through a [ZfaOutboxCodec] without touching
/// Layer 0's `ZorphyEntityDescriptor`.
///
/// [entityKeyWire] is a map, never a bare scalar, so the wire validation is
/// strict and dynamic-free: a single-field key encodes as
/// `<String, Object?>{'id': k}` through `ZfaOutboxCodec.encodeKey`.
///
/// The retry state (#110) — [attemptCount], [nextRetryAtMillis] and
/// [lastError] — was added after the type was already published on the
/// `8.0.0-dev.N` line, and [attemptCount] is a required wire field. A row a
/// previous release persisted carries none of the three, so decoding it
/// straight through the generated `fromWire` is a `BoundaryErr` and the queued
/// local patches are lost with it; decode through [zfaDecodeOutboxEntry], which
/// reads the absent attempts as `0` (an un-attempted row is due immediately).
@ZorphyValue()
@immutable
class $ZfaOutboxEntry {
  final String entryId;
  final String entityType;
  final Map<String, Object?> entityKeyWire;
  final String requestId;
  final Map<String, Object?> patchWire;
  final int createdAtMillis;
  final int attemptCount;
  final int? nextRetryAtMillis;
  final String? lastError;

  const $ZfaOutboxEntry({
    required this.entryId,
    required this.entityType,
    required this.entityKeyWire,
    required this.requestId,
    required this.patchWire,
    required this.createdAtMillis,
    this.attemptCount = 0,
    this.nextRetryAtMillis,
    this.lastError,
  });
}

/// Decodes one persisted [ZfaOutboxEntry], defaulting the retry state (#110)
/// that a row persisted by an earlier release does not carry.
///
/// `nextRetryAtMillis` and `lastError` are already optional on the wire, but
/// `attemptCount` is required by the generated `fromWire`, so a legacy row (no
/// `attemptCount` key) decodes as `BoundaryErr` — and a backend that answers
/// its `readPending` with that error throws away every patch the row was
/// carrying. A row that records no attempts has attempted zero times: its
/// absent count is `0` and it is due immediately, which is exactly what the
/// defaulting below says.
///
/// A [ZfaOutboxStorage] backend decodes its rows through this function instead
/// of the generated `fromWire`; [InMemoryOutboxStorage] holds objects rather
/// than wire maps and is unaffected.
ZorphyBoundaryResult<ZfaOutboxEntry> zfaDecodeOutboxEntry(
  Map<String, Object?> wire,
) => wire.containsKey('attemptCount')
    ? ZfaOutboxEntry.fromWire(wire)
    : ZfaOutboxEntry.fromWire(<String, Object?>{...wire, 'attemptCount': 0});

/// An offline-first queue of unsynced entity patches backed by
/// [ZfaOutboxStorage] (ZFC-013, #79 ruling Q8).
///
/// While a replica is offline every local edit is [enqueue]d as an
/// [ZfaOutboxEntry] keyed by the entity's principal key; the queue holds one
/// cumulative entry per key (a repeated edit composes onto the queued patch).
/// On reconnect [flush] three-way merges each queued patch against the
/// server's patch for the same key ([zfaMergeThreeWay]) and the
/// [conflictStrategy]:
///
/// - a key the server did not touch flushes as the local patch alone;
/// - a key both sides touched merges when the edits are disjoint or the
///   strategy resolves the overlap;
/// - under [ZfaConflictStrategy.failOnConflict] a divergent key is reported as
///   a [ZfaSyncConflict] and left queued while the other keys still drain, so
///   one conflict neither loses the clean keys nor the conflict's identity.
///
/// [T] is the entity type the queued patches apply to; [K] is that entity's
/// principal-key type, so the queue cannot mix keys of different types. Each
/// entry persists the entity's type name (via [ZfaSyncOutbox]'s `entityTypeName`
/// resolver) so entries for different entity types stay discriminable.
final class ZfaSyncOutbox<T extends ZorphyEntityBase<K>, K> {
  /// Creates an outbox over [_storage] bridged by [_codec]. [entityTypeName]
  /// resolves `T` to the persisted `entityType` discriminator (defaults to
  /// `T.toString()`).
  ZfaSyncOutbox({
    required this._storage,
    required this._codec,
    this._conflictStrategy = ZfaConflictStrategy.failOnConflict,
    int Function()? createdAtMillis,
    String Function(Type entityType)? entityTypeName,
  }) : _nowMillis = createdAtMillis ?? _systemNowMillis,
       _entityTypeName = entityTypeName ?? _defaultEntityTypeName;

  final ZfaOutboxStorage _storage;
  final ZfaOutboxCodec<T, K> _codec;
  final ZfaConflictStrategy _conflictStrategy;
  final int Function() _nowMillis;
  final String Function(Type entityType) _entityTypeName;
  final List<void Function()> _enqueueListeners = <void Function()>[];

  static int _systemNowMillis() => DateTime.now().millisecondsSinceEpoch;

  /// Registers [listener] to be called after every [enqueue] that queued a
  /// patch, and returns the function that removes it.
  ///
  /// This is the seam `ZfaSyncDrainPolicy.onEnqueue()` needs: an entry landing
  /// in the queue is an event the outbox sees and a poller cannot, so a driver
  /// subscribes here and drains on the notification instead of waiting for a
  /// timer. The listener is called synchronously once the write landed, so a
  /// caller that awaits [enqueue] knows the queue grew before it resumes.
  void Function() onEnqueued(void Function() listener) {
    _enqueueListeners.add(listener);
    return () => _enqueueListeners.remove(listener);
  }

  void _notifyEnqueued() {
    // A copy, so a listener that unsubscribes (or subscribes) inside the
    // callback cannot mutate the list being iterated.
    for (final listener in List<void Function()>.of(_enqueueListeners)) {
      // A listener observes a write that already landed, so one that throws
      // is reported to the zone instead of escaping: rethrowing would fail an
      // enqueue that did mutate storage, and stop the remaining listeners.
      try {
        listener();
      } on Object catch (error, stackTrace) {
        Zone.current.handleUncaughtError(error, stackTrace);
      }
    }
  }

  /// Serializes the outbox's read-modify-write mutations: [enqueue], [retire]
  /// and [recordAttempt].
  ///
  /// Each one reads the queue, decides from that snapshot and writes the
  /// result back. Two of them interleaved at an `await` both decide from the
  /// same pre-write state, so the second write silently drops the first's
  /// edit: an enqueue composes onto an entry the other enqueue already
  /// replaced, and a retire deletes an entry an enqueue just updated. The tail
  /// runs them one at a time, in call order, mirroring
  /// `ZfaWalJournal._appendTail`'s serialization of its allocate-then-append
  /// pair.
  Future<void> _mutationTail = Future<void>.value();

  /// Runs [operation] after every mutation already queued on [_mutationTail].
  ///
  /// A failed operation must not poison the chain for the next one, so the
  /// tail swallows its error while the returned future still reports it to
  /// the caller.
  Future<R> _serialized<R>(Future<R> Function() operation) {
    final result = _mutationTail.then((_) => operation());
    _mutationTail = result.then<void>((_) {}, onError: (Object _) {});
    return result;
  }

  /// This outbox's persisted entity-type discriminator.
  ///
  /// One [ZfaOutboxStorage] is shared by every registered entity outbox, so
  /// every read and state transition is scoped to it.
  String get _entityType => _entityTypeName(T);

  /// The pending entries belonging to THIS entity type.
  ///
  /// The storage's reads span the whole shared queue: an unscoped read makes
  /// one entity's counts, keys, attempts and drains observe every other
  /// entity's entries. Filtering here keeps every [ZfaOutboxStorage] backend
  /// (indexed or plain) isolated without widening its interface.
  Future<List<ZfaOutboxEntry>> _readOwnPending() async => <ZfaOutboxEntry>[
    for (final entry in await _storage.readPending())
      if (entry.entityType == _entityType) entry,
  ];

  /// The due entries belonging to THIS entity type, paged after scoping.
  ///
  /// The storage caps its page before the entity type is known, so a capped
  /// read could return a page full of another type and starve this outbox:
  /// read the due set in pages, scope each page, and grow the page only while
  /// this entity's page is not yet full. Without a [limit] the whole due set is
  /// read once.
  Future<List<ZfaOutboxEntry>> _readOwnDue(int nowMillis, {int? limit}) async {
    if (limit != null) {
      if (limit < 0) {
        throw ArgumentError.value(limit, 'limit', 'must not be negative');
      }
      // A zero-sized page can hold nothing: answer without touching storage.
      if (limit == 0) return const <ZfaOutboxEntry>[];
    }
    final type = _entityType;
    if (limit == null) {
      return <ZfaOutboxEntry>[
        for (final entry in await _storage.readDue(nowMillis))
          if (entry.entityType == type) entry,
      ];
    }
    var page = limit < 8 ? 8 : limit * 2;
    while (true) {
      final due = await _storage.readDue(nowMillis, limit: page);
      final own = <ZfaOutboxEntry>[
        for (final entry in due)
          if (entry.entityType == type) entry,
      ];
      // Enough for this entity, or nothing older left to read.
      if (own.length >= limit || due.length < page) {
        return own.take(limit).toList(growable: false);
      }
      page *= 2;
    }
  }

  /// Whether the queue holds no unsynced entry.
  Future<bool> get isEmpty async => (await _readOwnPending()).isEmpty;

  /// The number of pending entries.
  Future<int> get pendingCount async => (await _readOwnPending()).length;

  /// The attempt number the next drain of the queue would be.
  ///
  /// `0` when nothing is queued — there is no attempt to number — and otherwise
  /// one past the highest [ZfaOutboxEntry.attemptCount] the queue carries, the
  /// number [recordAttempt] will stamp. A driver asks for it to size the wait
  /// before the next attempt (`ZfaSyncDrainPolicy.retryDelay`) without reading
  /// the durable entries itself.
  Future<int> get nextAttempt async {
    var highest = -1;
    for (final entry in await _readOwnPending()) {
      if (entry.attemptCount > highest) highest = entry.attemptCount;
    }
    return highest < 0 ? 0 : highest + 1;
  }

  /// The typed keys with a pending entry, as an unmodifiable snapshot.
  Future<List<K>> get pendingKeys async {
    final keys = <K>[];
    for (final entry in await _readOwnPending()) {
      final outcome = _decodeKey(entry);
      if (outcome is Ok<K, AppFailure>) keys.add(outcome.value);
    }
    return List<K>.unmodifiable(keys);
  }

  /// Queues [patch] for [key] under [requestId], composing onto the entry
  /// already queued for that key.
  ///
  /// A fresh entry starts at [ZfaOutboxEntry.attemptCount] `0`, due
  /// immediately ([ZfaOutboxEntry.nextRetryAtMillis] null) and carrying no
  /// error; an entry already queued for the key keeps the retry state a failed
  /// drain stamped on it, so a new local edit does not rewind a backoff.
  ///
  /// The queued entry is found through [ZfaOutboxStorage.findByKey] and the
  /// write is one [ZfaOutboxStorage.upsert] — never a whole-queue read and
  /// rewrite, which would make a run of `n` edits cost O(n²) (ZFC-C1, #153).
  ///
  /// Every write notifies the [onEnqueued] listeners, which is how a
  /// `ZfaSyncDrainPolicy.onEnqueue()` worker drains without a timer.
  Future<void> enqueue(
    K key,
    ZorphyPatch<T> patch, {
    required String requestId,
    ZfaContext? context,
  }) async {
    context?.throwIfCancelled();
    // A no-op patch changes nothing: no entry, no listener wake-up.
    if (patch.isEmpty) return;
    final keyWire = _codec.encodeKey(key);
    final entityType = _entityType;
    // Serialized: find-compose-upsert is one read-modify-write, so a
    // concurrent enqueue of the same key cannot compose onto the same
    // pre-write entry and lose the other's patch.
    await _serialized(() async {
      final queued = await _storage.findByKey(entityType, keyWire);
      if (queued == null) {
        await _storage.upsert(
          ZfaOutboxEntry.fromTrusted(
            entryId: _entryIdFor(requestId, keyWire),
            entityType: entityType,
            entityKeyWire: keyWire,
            requestId: requestId,
            patchWire: _codec.encodePatch(patch),
            createdAtMillis: _nowMillis(),
            attemptCount: 0,
          ),
        );
        _notifyEnqueued();
        return;
      }
      // An undecodable queued patch cannot be composed onto, so the fresh
      // patch replaces it in place: an enqueue is an upsert, so this
      // overwrites the corrupt entry instead of leaving it queued to block
      // every future drain.
      final patchOutcome = _decodePatch(queued);
      final composed = switch (patchOutcome) {
        Ok<ZorphyPatch<T>, AppFailure>(:final value) => value.composePatches(
          patch,
        ),
        Err<ZorphyPatch<T>, AppFailure>() => patch,
      };
      await _storage.upsert(
        queued.copyWith(
          entityKeyWire: keyWire,
          requestId: requestId,
          patchWire: _codec.encodePatch(composed),
        ),
      );
      _notifyEnqueued();
    });
  }

  /// Stamps a failed drain on every still-pending entry and keeps the queue.
  ///
  /// The queue is retried as one atomic batch (a failure leaves it whole), so
  /// the whole batch records the same attempt: each entry's
  /// [ZfaOutboxEntry.attemptCount] grows by one, its
  /// [ZfaOutboxEntry.lastError] becomes [failure]'s message, and its
  /// [ZfaOutboxEntry.nextRetryAtMillis] becomes [nextRetryAtMillis] — the
  /// instant the queue is due again, which a later
  /// [flush]`(…, dueAtMillis: …)` honours.
  ///
  /// Nothing is decoded, composed or dropped here: the patches stay exactly as
  /// queued and only their retry state moves, so a failed drain loses no local
  /// edit.
  ///
  /// The stamp names the ids it read, so an entry [enqueue] queues between the
  /// read and the stamp is not in that set and survives the stamp — the
  /// carry-over falls out of [ZfaOutboxStorage.stampAttempt] touching only the
  /// ids it is given, instead of a re-read racing a whole-queue rewrite.
  Future<void> recordAttempt({
    required AppFailure failure,
    required int nextRetryAtMillis,
  }) {
    // Serialized with the other mutations: the stamp must not land between an
    // enqueue's read and its write, nor an enqueue between the read and the
    // stamp.
    return _serialized(() async {
      final pending = await _readOwnPending();
      if (pending.isEmpty) return;
      await _storage.stampAttempt(
        <String>[for (final entry in pending) entry.entryId],
        attemptDelta: 1,
        nextRetryAtMillis: nextRetryAtMillis,
        lastError: failure.message,
      );
    });
  }

  /// The base the next pull advances from, or `null` for a full pull.
  ///
  /// Delegates to [ZfaOutboxStorage.loadCursor]: the cursor lives beside the
  /// queue it describes, so "what I pushed" and "the base I pushed from"
  /// survive a restart together.
  Future<String?> loadCursor() => _storage.loadCursor();

  /// Commits [cursor] as the base the next pull advances from.
  Future<void> saveCursor(String cursor) => _storage.saveCursor(cursor);

  /// Clears the committed cursor, so the next pull asks for the whole remote
  /// state.
  Future<void> clearCursor() => _storage.clearCursor();

  /// Three-way merges the queued patches against [remotePatches] and returns
  /// the merged patch per key, marking the flushed entries delivered.
  ///
  /// [remotePatches] maps a key to the patch the server applied since the
  /// shared base; a key absent from it is treated as untouched remotely. A
  /// codec boundary error is atomic: it returns an `Err` and keeps the whole
  /// queue for a later retry. A `failOnConflict` conflict is not: the clean
  /// keys are retired, the conflicting keys stay queued, and every conflict is
  /// reported on the `Ok` beside the delivered patches.
  ///
  /// [dueAtMillis] is the one exception to "every queued patch": when it is
  /// given, only the entries due at that instant are drained — through
  /// [ZfaOutboxStorage.readDue], so an entry behind a retry backoff is never
  /// decoded — so a retry backoff survives a restart and an early drain costs
  /// nothing. `null` (the default) drains everything, due or not.
  ///
  /// [limit] caps the batch at that many entries, the page a caller drains per
  /// pass instead of decoding the whole queue at once.
  ///
  /// This is [resolve] and [retire] in one call, for a caller that holds no
  /// transport: it retires the batch before anything has pushed it, so a caller
  /// whose push can fail must use the two phases instead and retire only after
  /// the push landed.
  Future<Result<ZfaSyncTick<T, K>, AppFailure>> flush(
    Map<K, ZorphyPatch<T>> remotePatches, {
    ZfaContext? context,
    int? dueAtMillis,
    int? limit,
  }) async {
    context?.throwIfCancelled();
    final resolution = await resolve(
      remotePatches,
      dueAtMillis: dueAtMillis,
      limit: limit,
    );
    switch (resolution) {
      case Ok<ZfaOutboxDrain<T, K>, AppFailure>(:final value):
        await retire(value);
        return Result<ZfaSyncTick<T, K>, AppFailure>.ok(
          ZfaSyncTick<T, K>(pushed: value.patches, conflicts: value.conflicts),
        );
      case Err<ZfaOutboxDrain<T, K>, AppFailure>(:final failure):
        return Result<ZfaSyncTick<T, K>, AppFailure>.err(failure);
    }
  }

  /// Three-way merges the due queue against [remotePatches] without retiring
  /// it, so a caller can push the result first and retire it only once the push
  /// was accepted (ZFC-C1, #153).
  ///
  /// A `failOnConflict` conflict does not abort the drain: the conflicting key
  /// is collected into [ZfaOutboxDrain.conflicts] and stays queued, while the
  /// other keys still resolve. A boundary error or an unreadable backend
  /// returns an `Err` with nothing resolved and, because nothing was retired,
  /// the queue intact: an edit is lost only if it is retired without having
  /// been pushed.
  Future<Result<ZfaOutboxDrain<T, K>, AppFailure>> resolve(
    Map<K, ZorphyPatch<T>> remotePatches, {
    ZfaContext? context,
    int? dueAtMillis,
    int? limit,
  }) async {
    context?.throwIfCancelled();
    if (limit != null) {
      if (limit < 0) {
        throw ArgumentError.value(limit, 'limit', 'must not be negative');
      }
      // A zero-sized page can hold nothing: answer without touching storage.
      if (limit == 0) {
        return Result<ZfaOutboxDrain<T, K>, AppFailure>.ok(
          ZfaOutboxDrain<T, K>(
            patches: <K, ZorphyPatch<T>>{},
            entries: <ZfaOutboxEntry>[],
          ),
        );
      }
    }
    final queue = dueAtMillis == null
        ? await _readOwnPending()
        : await _readOwnDue(dueAtMillis, limit: limit);
    final entries = limit == null
        ? queue
        : queue.take(limit).toList(growable: false);
    final merged = <K, ZorphyPatch<T>>{};
    final resolvedEntries = <ZfaOutboxEntry>[];
    final conflicts = <ZfaSyncConflict<T, K>>[];
    for (final entry in entries) {
      final retryAt = entry.nextRetryAtMillis;
      if (dueAtMillis != null && retryAt != null && retryAt > dueAtMillis) {
        continue;
      }
      final keyOutcome = _decodeKey(entry);
      if (keyOutcome is Err<K, AppFailure>) {
        return Result<ZfaOutboxDrain<T, K>, AppFailure>.err(keyOutcome.failure);
      }
      final key = (keyOutcome as Ok<K, AppFailure>).value;
      final patchOutcome = _decodePatch(entry);
      if (patchOutcome is Err<ZorphyPatch<T>, AppFailure>) {
        return Result<ZfaOutboxDrain<T, K>, AppFailure>.err(
          patchOutcome.failure,
        );
      }
      final local = (patchOutcome as Ok<ZorphyPatch<T>, AppFailure>).value;
      final theirPatch = remotePatches[key];
      var resolved = local;
      if (theirPatch != null) {
        final outcome = zfaMergeThreeWay<T>(
          local: local,
          remote: theirPatch,
          strategy: _conflictStrategy,
        );
        switch (outcome) {
          case Ok<ZorphyPatch<T>, ConflictFailure>(:final value):
            resolved = value;
          case Err<ZorphyPatch<T>, ConflictFailure>():
            // The merge's only failure is a conflict, and the signature says
            // so, so nothing else can be misreported here: keep the entry
            // queued (it is not added to `resolvedEntries`) and report the
            // conflict beside the drain instead of aborting the batch.
            conflicts.add(
              ZfaSyncConflict<T, K>(
                key: key,
                local: local,
                remote: theirPatch,
                // Recomputed from the two patches: the merge's failure carries
                // the pointers only inside its message, and parsing a message
                // back is exactly what `ZfaSyncConflict` exists to avoid.
                conflictingPaths: List<String>.unmodifiable(
                  _divergentPaths(local, theirPatch),
                ),
              ),
            );
            continue;
        }
      }
      // A repeated key (two entries for one entity) composes onto the merged.
      final existing = merged[key];
      merged[key] = existing == null
          ? resolved
          : existing.composePatches(resolved);
      resolvedEntries.add(entry);
    }
    return Result<ZfaOutboxDrain<T, K>, AppFailure>.ok(
      ZfaOutboxDrain<T, K>(
        patches: Map<K, ZorphyPatch<T>>.unmodifiable(merged),
        entries: List<ZfaOutboxEntry>.unmodifiable(resolvedEntries),
        conflicts: List<ZfaSyncConflict<T, K>>.unmodifiable(conflicts),
      ),
    );
  }

  /// Retires a resolved drain — the second phase of [resolve], to be called
  /// once its patches were accepted.
  ///
  /// An entry is marked delivered only while the queue still holds it exactly
  /// as [resolve] read it. An [enqueue] that lands while the push is in flight
  /// composes onto the queued entry and keeps its id, so retiring by id alone
  /// would delete an edit the push never carried; a changed (or already
  /// delivered) entry is left pending for the next drain instead. The pending
  /// set is read once for the whole drain, so the check costs one read, not one
  /// per entry.
  ///
  /// Answers whether every drained entry was retired. A `false` says an entry
  /// is still pending with an edit the push did not carry, so a caller holding
  /// a cursor must not advance it past a remote delta this entry has not
  /// merged yet.
  Future<bool> retire(ZfaOutboxDrain<T, K> drain) {
    // Serialized with enqueue: the read-check-delete below is one
    // read-modify-write, and an enqueue landing between its read and its
    // delete would be deleted carrying an edit the push never carried.
    return _serialized(() async {
      final pending = <String, ZfaOutboxEntry>{
        for (final entry in await _readOwnPending()) entry.entryId: entry,
      };
      var retiredAll = true;
      for (final entry in drain.entries) {
        final queued = pending[entry.entryId];
        // Already delivered: nothing is left for it to merge.
        if (queued == null) continue;
        if (queued != entry) {
          // An enqueue composed onto it while the push was in flight: keep it
          // pending for the next drain.
          retiredAll = false;
          continue;
        }
        await _storage.markDelivered(entry.entryId);
      }
      return retiredAll;
    });
  }

  Result<K, AppFailure> _decodeKey(ZfaOutboxEntry entry) {
    final result = _codec.decodeKey(entry.entityKeyWire);
    switch (result) {
      case BoundaryOk<K>(:final value):
        return Result<K, AppFailure>.ok(value);
      case BoundaryErr<K>(:final targetType, :final violations):
        return Result<K, AppFailure>.err(
          BoundaryViolationFailure.fromTrusted(
            message:
                'Outbox entry "${entry.entryId}" has an undecodable key '
                '(expected $targetType).',
            violations: violations,
            isRetryable: false,
            code: 'outbox_key_decode_failed',
          ),
        );
    }
  }

  Result<ZorphyPatch<T>, AppFailure> _decodePatch(ZfaOutboxEntry entry) {
    final result = _codec.decodePatch(entry.patchWire);
    switch (result) {
      case BoundaryOk<ZorphyPatch<T>>(:final value):
        return Result<ZorphyPatch<T>, AppFailure>.ok(value);
      case BoundaryErr<ZorphyPatch<T>>(:final targetType, :final violations):
        return Result<ZorphyPatch<T>, AppFailure>.err(
          BoundaryViolationFailure.fromTrusted(
            message:
                'Outbox entry "${entry.entryId}" has an undecodable patch '
                '(expected $targetType).',
            violations: violations,
            isRetryable: false,
            code: 'outbox_patch_decode_failed',
          ),
        );
    }
  }

  /// Resolves the persisted `entityType` discriminator for the queued entity
  /// type. [entityTypeName] maps `T` to its stable type name (Dart has no
  /// const-time `runtimeType`, so the caller supplies the resolver); it defaults
  /// to `T.toString()`. The value is persisted per entry so entries for
  /// different entity types are discriminable, not all the same constant.
  static String _defaultEntityTypeName(Type entityType) =>
      entityType.toString();

  /// The id an enqueue under [requestId] mints for [keyWire].
  ///
  /// The key half is [zfaPrincipalKeyWireDigest], the same canonicalisation the
  /// storage's key index uses, never the key values stringified:
  /// `'${keyWire[k]}'` made an `int` key and the same-looking `String` key one
  /// id, so an edit of the row `1` replaced the queued edit of the row `'1'`.
  /// The digest is injective on the wire, so distinct keys keep distinct ids
  /// and equal keys keep one.
  static String _entryIdFor(String requestId, Map<String, Object?> keyWire) =>
      '$requestId:${zfaPrincipalKeyWireDigest(keyWire)}';
}

/// One profile's queue inside an [InMemoryOutboxStorage].
final class _OutboxState {
  final Map<String, ZfaOutboxEntry> pending = <String, ZfaOutboxEntry>{};
  final Map<String, Map<String, String>> entryIdByKey =
      <String, Map<String, String>>{};
  final Set<String> delivered = <String>{};
  String? cursor;
}

/// The profile namespace of any [ZfaOutboxStorage] (issue #345).
///
/// A storage that implements [ZfaProfileScoped] partitions its state by
/// namespace; one that does not is a single root namespace and refuses any
/// other profile instead of silently sharing its records.
extension ZfaOutboxStorageProfiles on ZfaOutboxStorage {
  /// The namespace this storage is bound to, [ZfaProfileScope.root] when it
  /// does not opt into profiles.
  ZfaProfileScope get profileScope =>
      zfaProfiled<ZfaOutboxStorage>(this)?.profileScope ?? ZfaProfileScope.root;

  /// An isolated handle over [scope], or this storage when it does not opt
  /// into profiles.
  ///
  /// Throws an [UnsupportedError] for a non-opting storage asked for a
  /// non-root profile: sharing one record set between two profiles is the
  /// leak this contract exists to prevent.
  ZfaOutboxStorage forProfile(ZfaProfileScope scope) {
    final scoped = zfaProfiled<ZfaOutboxStorage>(this);
    if (scoped != null) return scoped.forProfile(scope);
    if (scope == ZfaProfileScope.root) return this;
    throw UnsupportedError(
      'ZfaOutboxStorage $runtimeType does not support profiles',
    );
  }
}
