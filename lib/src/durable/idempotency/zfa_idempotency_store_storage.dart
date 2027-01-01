part of 'zfa_idempotency_store.dart';

/// Persistence contract for durable idempotency records and ownership leases.
abstract interface class ZfaIdempotencyStorage {
  /// Loads the current record for [requestId], or `null` if unseen.
  Future<ZfaIdempotencyRecord?> load(String requestId);

  /// Atomically acquires an `inFlight` lease for [record] at [nowMillis].
  ///
  /// Must return `true` only when:
  /// 1. No record exists for `record.requestId`, OR
  /// 2. The existing record has `status == ZfaIdempotencyStatus.inFlight`,
  ///    `replayPolicy == ZfaReplayPolicy.safe`, and strict expiry
  ///    `existing.leaseExpiresAtMillis <= nowMillis` (equivalently, active
  ///    leases satisfy `existing.leaseExpiresAtMillis > nowMillis`).
  Future<bool> tryAcquire(
    ZfaIdempotencyRecord record, {
    required int nowMillis,
  });

  /// Extends the active lease to [newLeaseExpiresAtMillis] iff the record is
  /// still `inFlight` and owned by [ownerId].
  Future<bool> renew({
    required String requestId,
    required String ownerId,
    required int newLeaseExpiresAtMillis,
  });

  /// Seals [record] as [ZfaIdempotencyStatus.committed] with its terminal
  /// serialized outcome.
  ///
  /// **Last-writer-wins, by explicit design.** Unlike [renew]/[release], the
  /// commit is NOT owner-fenced: a worker whose [ZfaReplayPolicy.safe] lease
  /// expired mid-action can be superseded by a new owner, and the stale worker's
  /// later commit overwrites the newer owner's record. This is accepted for
  /// `safe` because its side effects are idempotent or externally deduplicated,
  /// so the replayed cached outcome is equivalent regardless of which owner
  /// sealed it; the record is a performance cache, not the source of truth for
  /// the side effect. `unsafe` operations never reach a superseded commit: an
  /// expired `unsafe` record is permanently crash-fenced, so no second owner is
  /// ever acquired to race the commit.
  Future<void> commit(ZfaIdempotencyRecord record);

  /// Deletes an `inFlight` record iff owned by [ownerId]. Never removes
  /// [ZfaIdempotencyStatus.committed] records.
  Future<void> release(String requestId, {required String ownerId});

  /// Evicts [ZfaIdempotencyStatus.committed] records with
  /// `completedAtMillis < beforeMillis` and returns the evicted count.
  Future<int> compactExpired({required int beforeMillis});
}

/// The profile namespace of any [ZfaIdempotencyStorage] (issue #345).
///
/// A storage that implements [ZfaProfileScoped] partitions its state by
/// namespace; one that does not is a single root namespace and refuses any
/// other profile instead of silently sharing its records.
extension ZfaIdempotencyStorageProfiles on ZfaIdempotencyStorage {
  /// The namespace this storage is bound to, [ZfaProfileScope.root] when it
  /// does not opt into profiles.
  ZfaProfileScope get profileScope =>
      zfaProfiled<ZfaIdempotencyStorage>(this)?.profileScope ??
      ZfaProfileScope.root;

  /// An isolated handle over [scope], or this storage when it does not opt
  /// into profiles.
  ///
  /// Throws an [UnsupportedError] for a non-opting storage asked for a
  /// non-root profile: sharing one record set between two profiles is the
  /// leak this contract exists to prevent.
  ZfaIdempotencyStorage forProfile(ZfaProfileScope scope) {
    final scoped = zfaProfiled<ZfaIdempotencyStorage>(this);
    if (scoped != null) return scoped.forProfile(scope);
    if (scope == ZfaProfileScope.root) return this;
    throw UnsupportedError(
      'ZfaIdempotencyStorage $runtimeType does not support profiles',
    );
  }
}
