import 'package:meta/meta.dart';

import '../../runtime/failure/app_failure.dart';
import '../../runtime/failure/result.dart';

/// The lifecycle state of one idempotency key's persisted entry (ZFC-023).
///
/// An entry is born [inFlight] when a caller acquires its lease and becomes
/// [committed] once the run it guards has produced a terminal envelope. A
/// [committed] entry is the exactly-once memory: a later [ZfaIdempotencyStore.tryAcquire]
/// for the same key replays the cached envelope instead of re-running the effect.
enum ZfaIdempotencyState { inFlight, committed }

/// One persisted idempotency entry: the lease and, once [committed], the
/// terminal result envelope (ZFC-023).
///
/// [replaySafe] records whether the guarded effect may be re-executed after a
/// crash: a `safe` (idempotent) effect whose lease expired is re-acquired, an
/// `unsafe` in-flight effect is **never** re-acquired (re-running it would
/// double-apply the side effect). [envelope] is the cached terminal result wire
/// map; it is non-null exactly when [state] is [ZfaIdempotencyState.committed].
///
/// Entries are immutable values with value equality, so two reads of the same
/// key compare equal regardless of when they were taken.
@immutable
final class ZfaIdempotencyEntry {
  /// Creates an entry for [key] in [state] guarding a [replaySafe] effect,
  /// held by [owner] until [leaseExpiresAt] and carrying [envelope] once
  /// committed.
  const ZfaIdempotencyEntry({
    required this.key,
    required this.state,
    required this.replaySafe,
    this.owner,
    this.leaseExpiresAt,
    this.envelope,
  });

  /// The idempotency key this entry guards.
  final String key;

  /// Whether the effect is still in flight or already committed.
  final ZfaIdempotencyState state;

  /// Whether the guarded effect may be re-executed after a crash.
  final bool replaySafe;

  /// The owner currently holding the lease, or `null` once committed.
  final String? owner;

  /// The instant the lease expires, or `null` once committed.
  final DateTime? leaseExpiresAt;

  /// The cached terminal result envelope, non-null once committed.
  final Map<String, Object?>? envelope;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ZfaIdempotencyEntry &&
          other.key == key &&
          other.state == state &&
          other.replaySafe == replaySafe &&
          other.owner == owner &&
          other.leaseExpiresAt == leaseExpiresAt &&
          other.envelope == envelope;

  @override
  int get hashCode =>
      Object.hash(key, state, replaySafe, owner, leaseExpiresAt, envelope);

  @override
  String toString() =>
      'ZfaIdempotencyEntry(key: $key, state: $state, replaySafe: $replaySafe, '
      'owner: $owner, leaseExpiresAt: $leaseExpiresAt)';
}

/// The storage seam the [ZfaIdempotencyStore] reads and writes through
/// (ZFC-023).
///
/// The store is the exactly-once discipline; the storage is the durable face
/// it persists entries behind. A production adapter writes to disk or a wire, an
/// in-memory adapter backs a test or a single process — the store is the same
/// code either way (AGENTS.md rule 1 — reflection-free, valid under AOT).
abstract interface class ZfaIdempotencyStorage {
  /// Reads the entry stored under [key], or `null` when none is present.
  ZfaIdempotencyEntry? read(String key);

  /// Inserts or replaces the entry under [key].
  void write(ZfaIdempotencyEntry entry);

  /// Removes the entry under [key], if any.
  void remove(String key);

  /// Every key currently held, in an unspecified order.
  List<String> keys();
}

/// An in-memory [ZfaIdempotencyStorage] (ZFC-023).
///
/// The default seam: a single process holds the entries in a map. A restart
/// that must remember committed envelopes across processes supplies its own
/// [ZfaIdempotencyStorage]; the store above it is unchanged.
final class InMemoryZfaIdempotencyStorage implements ZfaIdempotencyStorage {
  final Map<String, ZfaIdempotencyEntry> _entries =
      <String, ZfaIdempotencyEntry>{};

  @override
  ZfaIdempotencyEntry? read(String key) => _entries[key];

  @override
  void write(ZfaIdempotencyEntry entry) => _entries[entry.key] = entry;

  @override
  void remove(String key) => _entries.remove(key);

  @override
  List<String> keys() => List<String>.unmodifiable(_entries.keys);
}

/// The outcome of a [ZfaIdempotencyStore.tryAcquire] (ZFC-023).
///
/// [acquired] is true exactly when the caller now holds the lease and must run
/// the guarded effect. When [acquired] is false the effect must NOT run: a
/// [state] of [ZfaIdempotencyState.committed] carries the cached [envelope] to
/// replay, and a [state] of [ZfaIdempotencyState.inFlight] means another owner
/// holds a live (or unsafe) lease.
@immutable
final class ZfaIdempotencyDecision {
  /// Creates a decision that [acquired] the lease (or not) in [state] carrying
  /// [envelope] when a committed result is replayed.
  const ZfaIdempotencyDecision({
    required this.acquired,
    required this.state,
    this.envelope,
  });

  /// Whether the caller holds the lease and must run the effect.
  final bool acquired;

  /// The state of the entry this decision was made against.
  final ZfaIdempotencyState state;

  /// The cached terminal envelope when a committed result is replayed.
  final Map<String, Object?>? envelope;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ZfaIdempotencyDecision &&
          other.acquired == acquired &&
          other.state == state &&
          other.envelope == envelope;

  @override
  int get hashCode => Object.hash(acquired, state, envelope);

  @override
  String toString() =>
      'ZfaIdempotencyDecision(acquired: $acquired, state: $state)';
}

/// An exactly-once effect guard over a [ZfaIdempotencyStorage] (ZFC-023).
///
/// The store turns "run this effect at most once per key" into a lease protocol:
///
/// - [tryAcquire] grants the lease when the key is free, re-grants it when a
///   `safe` in-flight lease has strictly expired (`now > leaseExpiresAt`), and
///   refuses it when a committed envelope exists (replay it) or an `unsafe`
///   in-flight lease is held (re-running would double-apply).
/// - [renew] / [release] are **owner-fenced**: only the holder of the lease may
///   extend or drop it.
/// - [commit] caches a terminal envelope; [finish] is the one-call outcome
///   recorder that commits a success or a non-retryable failure and **releases**
///   the lease on a retryable failure so a retry re-executes.
/// - [compactExpired] drops expired in-flight leases.
///
/// The store holds no hidden state beyond its storage and clock, so two stores
/// wired to the same storage make the same decision.
final class ZfaIdempotencyStore {
  /// Creates a store over [storage] reading the wall clock from [now].
  ZfaIdempotencyStore({
    required ZfaIdempotencyStorage storage,
    DateTime Function()? now,
  }) : _storage = storage,
       _now = now ?? DateTime.now;

  final ZfaIdempotencyStorage _storage;
  final DateTime Function() _now;

  /// The storage this store persists entries through.
  ZfaIdempotencyStorage get storage => _storage;

  /// Attempts to acquire the lease for [key] on behalf of [owner].
  ///
  /// Returns an [ZfaIdempotencyDecision] with [ZfaIdempotencyDecision.acquired]
  /// true (a fresh or expired-safe lease now held by [owner]) or false (a
  /// committed envelope to replay — possibly a typed [StorageFailure] when the
  /// committed envelope is corrupt — or a live/unsafe lease held elsewhere).
  Result<ZfaIdempotencyDecision, AppFailure> tryAcquire({
    required String key,
    required String owner,
    required Duration lease,
    required bool replaySafe,
  }) {
    final existing = _storage.read(key);
    if (existing == null) {
      return _grant(key, owner, lease, replaySafe);
    }
    switch (existing.state) {
      case ZfaIdempotencyState.committed:
        final envelope = existing.envelope;
        if (envelope == null) {
          return Result<ZfaIdempotencyDecision, AppFailure>.err(
            AppFailure.storage(
              message: 'corrupt committed idempotency envelope for "$key"',
              code: 'idempotency.envelope.corrupt',
            ),
          );
        }
        return Result<ZfaIdempotencyDecision, AppFailure>.ok(
          ZfaIdempotencyDecision(
            acquired: false,
            state: ZfaIdempotencyState.committed,
            envelope: envelope,
          ),
        );
      case ZfaIdempotencyState.inFlight:
        if (!existing.replaySafe) {
          return Result<ZfaIdempotencyDecision, AppFailure>.ok(
            ZfaIdempotencyDecision(
              acquired: false,
              state: ZfaIdempotencyState.inFlight,
            ),
          );
        }
        final expires = existing.leaseExpiresAt;
        if (expires != null && _now().isAfter(expires)) {
          return _grant(key, owner, lease, replaySafe);
        }
        return Result<ZfaIdempotencyDecision, AppFailure>.ok(
          ZfaIdempotencyDecision(
            acquired: false,
            state: ZfaIdempotencyState.inFlight,
          ),
        );
    }
  }

  Result<ZfaIdempotencyDecision, AppFailure> _grant(
    String key,
    String owner,
    Duration lease,
    bool replaySafe,
  ) {
    _storage.write(
      ZfaIdempotencyEntry(
        key: key,
        state: ZfaIdempotencyState.inFlight,
        replaySafe: replaySafe,
        owner: owner,
        leaseExpiresAt: _now().add(lease),
      ),
    );
    return Result<ZfaIdempotencyDecision, AppFailure>.ok(
      ZfaIdempotencyDecision(
        acquired: true,
        state: ZfaIdempotencyState.inFlight,
      ),
    );
  }

  /// Renews the lease for [key] held by [owner], or a typed `idempotency.lease.absent`
  /// failure when [owner] does not hold a live in-flight lease.
  Result<ZfaIdempotencyEntry, AppFailure> renew({
    required String key,
    required String owner,
    required Duration lease,
  }) {
    final existing = _storage.read(key);
    if (existing == null ||
        existing.state != ZfaIdempotencyState.inFlight ||
        existing.owner != owner) {
      return Result<ZfaIdempotencyEntry, AppFailure>.err(_absent(key, owner));
    }
    final renewed = ZfaIdempotencyEntry(
      key: key,
      state: ZfaIdempotencyState.inFlight,
      replaySafe: existing.replaySafe,
      owner: owner,
      leaseExpiresAt: _now().add(lease),
    );
    _storage.write(renewed);
    return Result<ZfaIdempotencyEntry, AppFailure>.ok(renewed);
  }

  /// Releases the lease for [key] held by [owner], or a typed
  /// `idempotency.lease.absent` failure when [owner] does not hold a live
  /// in-flight lease.
  Result<ZfaIdempotencyEntry, AppFailure> release({
    required String key,
    required String owner,
  }) {
    final existing = _storage.read(key);
    if (existing == null ||
        existing.state != ZfaIdempotencyState.inFlight ||
        existing.owner != owner) {
      return Result<ZfaIdempotencyEntry, AppFailure>.err(_absent(key, owner));
    }
    _storage.remove(key);
    return Result<ZfaIdempotencyEntry, AppFailure>.ok(existing);
  }

  /// Commits [envelope] as the terminal result for [key] held by [owner],
  /// caching it so a later [tryAcquire] replays it instead of re-running.
  Result<ZfaIdempotencyEntry, AppFailure> commit({
    required String key,
    required String owner,
    required Map<String, Object?> envelope,
  }) {
    final existing = _storage.read(key);
    if (existing == null ||
        existing.state != ZfaIdempotencyState.inFlight ||
        existing.owner != owner) {
      return Result<ZfaIdempotencyEntry, AppFailure>.err(_absent(key, owner));
    }
    final committed = ZfaIdempotencyEntry(
      key: key,
      state: ZfaIdempotencyState.committed,
      replaySafe: existing.replaySafe,
      envelope: envelope,
    );
    _storage.write(committed);
    return Result<ZfaIdempotencyEntry, AppFailure>.ok(committed);
  }

  /// Records the terminal [outcome] of a run that holds [key]'s lease.
  ///
  /// A success commits its value as the cached envelope; a non-retryable
  /// failure commits the failure wire as a terminal envelope (the effect must
  /// not re-run); a **retryable** failure releases the lease so a retry
  /// re-executes (ZFC-023).
  Result<ZfaIdempotencyEntry, AppFailure> finish({
    required String key,
    required String owner,
    required Result<Map<String, Object?>, AppFailure> outcome,
  }) {
    switch (outcome) {
      case Ok(:final value):
        return commit(key: key, owner: owner, envelope: value);
      case Err(:final failure):
        if (failure.isRetryable) {
          return release(key: key, owner: owner);
        }
        return commit(
          key: key,
          owner: owner,
          envelope: <String, Object?>{'failure': failure.toWire()},
        );
    }
  }

  /// Drops every expired, replay-safe in-flight lease and returns the keys
  /// removed.
  ///
  /// A committed entry is never compacted (it is the exactly-once memory). An
  /// in-flight lease is dropped only when it is `replaySafe` and `now >
  /// leaseExpiresAt` (strict): an expired `unsafe` lease is **kept**, because
  /// its in-flight record is the only thing preventing a re-run — compacting it
  /// would let a later [tryAcquire] find no entry, re-grant, and double-apply
  /// the effect (ZFC-023).
  List<String> compactExpired() {
    final now = _now();
    final removed = <String>[];
    for (final key in _storage.keys()) {
      final entry = _storage.read(key);
      if (entry == null) continue;
      final expires = entry.leaseExpiresAt;
      if (entry.state == ZfaIdempotencyState.inFlight &&
          entry.replaySafe &&
          expires != null &&
          now.isAfter(expires)) {
        _storage.remove(key);
        removed.add(key);
      }
    }
    return removed;
  }

  AppFailure _absent(String key, String owner) => AppFailure.notFound(
    message: 'no live idempotency lease for "$key" held by "$owner"',
    code: 'idempotency.lease.absent',
  );
}
