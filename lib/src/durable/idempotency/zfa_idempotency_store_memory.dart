part of 'zfa_idempotency_store.dart';

/// Pure-Dart in-memory [ZfaIdempotencyStorage] enforcing strict `>` active
/// lease checks and permanent `unsafe` crash fencing.
final class InMemoryIdempotencyStorage
    implements ZfaIdempotencyStorage, ZfaProfileScoped<ZfaIdempotencyStorage> {
  InMemoryIdempotencyStorage({this._profileScope = ZfaProfileScope.root})
    : _states = <ZfaProfileScope, Map<String, ZfaIdempotencyRecord>>{},
      _handles = <ZfaProfileScope, InMemoryIdempotencyStorage>{} {
    _handles[_profileScope] = this;
  }

  InMemoryIdempotencyStorage._(
    this._states,
    this._profileScope,
    this._handles,
  ) {
    _handles[_profileScope] = this;
  }

  final Map<ZfaProfileScope, Map<String, ZfaIdempotencyRecord>> _states;

  /// Every handle of this storage family, root included: one scope is one
  /// storage instance whichever handle resolves it, so `forProfile(s)` and
  /// `forProfile(other).forProfile(s)` answer the same instance over the same
  /// data (issue #675).
  final Map<ZfaProfileScope, InMemoryIdempotencyStorage> _handles;

  final ZfaProfileScope _profileScope;

  @override
  ZfaProfileScope get profileScope => _profileScope;

  @override
  ZfaIdempotencyStorage forProfile(ZfaProfileScope scope) {
    if (scope == _profileScope) return this;
    final cached = _handles[scope];
    if (cached != null) return cached;
    return InMemoryIdempotencyStorage._(_states, scope, _handles);
  }

  Map<String, ZfaIdempotencyRecord> get _records => _states.putIfAbsent(
    _profileScope,
    () => <String, ZfaIdempotencyRecord>{},
  );

  @override
  Future<ZfaIdempotencyRecord?> load(String requestId) async =>
      _records[requestId];

  @override
  Future<bool> tryAcquire(
    ZfaIdempotencyRecord record, {
    required int nowMillis,
  }) async {
    final existing = _records[record.requestId];
    if (existing == null) {
      _records[record.requestId] = record;
      return true;
    }

    if (existing.status == ZfaIdempotencyStatus.committed) {
      return false;
    }

    if (existing.replayPolicy == ZfaReplayPolicy.unsafe) {
      return false;
    }

    // Active lease check: strictly greater than `nowMillis`.
    if (existing.leaseExpiresAtMillis > nowMillis) {
      return false;
    }

    _records[record.requestId] = record;
    return true;
  }

  @override
  Future<bool> renew({
    required String requestId,
    required String ownerId,
    required int newLeaseExpiresAtMillis,
  }) async {
    final existing = _records[requestId];
    if (existing == null ||
        existing.status != ZfaIdempotencyStatus.inFlight ||
        existing.ownerId != ownerId) {
      return false;
    }

    _records[requestId] = existing.copyWith(
      leaseExpiresAtMillis: newLeaseExpiresAtMillis,
    );
    return true;
  }

  @override
  Future<void> commit(ZfaIdempotencyRecord record) async {
    _records[record.requestId] = record.copyWith(
      status: ZfaIdempotencyStatus.committed,
    );
  }

  @override
  Future<void> release(String requestId, {required String ownerId}) async {
    final existing = _records[requestId];
    if (existing != null &&
        existing.status == ZfaIdempotencyStatus.inFlight &&
        existing.ownerId == ownerId) {
      _records.remove(requestId);
    }
  }

  @override
  Future<int> compactExpired({required int beforeMillis}) async {
    final toEvict = <String>[];
    for (final entry in _records.entries) {
      final record = entry.value;
      final completedAt = record.completedAtMillis;
      // A committed record always carries a completion time (`executeOnce`
      // sets it); a committed record with a null `completedAtMillis` is in an
      // impossible state, so treat it as evictable rather than retaining it
      // forever.
      if (record.status == ZfaIdempotencyStatus.committed &&
          (completedAt == null || completedAt < beforeMillis)) {
        toEvict.add(entry.key);
      }
    }
    for (final key in toEvict) {
      _records.remove(key);
    }
    return toEvict.length;
  }
}
