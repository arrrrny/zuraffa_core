import 'dart:async';

import 'package:zorphy_annotation/zorphy_annotation.dart';
import 'package:zuraffa_core/runtime.dart';

part 'zfa_idempotency_store.zorphy.dart';

/// Lifecycle state of a persisted idempotency record.
enum ZfaIdempotencyStatus { inFlight, committed }

/// Crash-recovery replay policy governing an in-flight operation whose lease
/// has expired or whose worker terminated unexpectedly.
enum ZfaReplayPolicy {
  /// Side effects are idempotent or externally deduplicated; another worker
  /// may safely take over once `nowMillis >= leaseExpiresAtMillis`.
  safe,

  /// Side effects are non-idempotent; an expired or crashed `inFlight` record
  /// permanently crash-fences the `requestId` with [InterruptedFailure].
  unsafe,
}

/// Persisted idempotency state for a single `requestId`.
@ZorphyValue()
@immutable
abstract class $ZfaIdempotencyRecord {
  String get requestId;
  String get ownerId;
  int get leaseExpiresAtMillis;
  ZfaIdempotencyStatus get status;
  ZfaReplayPolicy get replayPolicy;
  Map<String, Object?>? get wireOutput;
  Map<String, Object?>? get partialOutput;
  int? get completedAtMillis;
}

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
  Future<void> commit(ZfaIdempotencyRecord record);

  /// Deletes an `inFlight` record iff owned by [ownerId]. Never removes
  /// [ZfaIdempotencyStatus.committed] records.
  Future<void> release(String requestId, {required String ownerId});

  /// Evicts [ZfaIdempotencyStatus.committed] records with
  /// `completedAtMillis < beforeMillis` and returns the evicted count.
  Future<int> compactExpired({required int beforeMillis});
}

/// Pure-Dart in-memory [ZfaIdempotencyStorage] enforcing strict `>` active
/// lease checks and permanent `unsafe` crash fencing.
final class InMemoryIdempotencyStorage implements ZfaIdempotencyStorage {
  final Map<String, ZfaIdempotencyRecord> _records =
      <String, ZfaIdempotencyRecord>{};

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

/// Lease-coordinated idempotency coordinator backed by [ZfaIdempotencyStorage].
final class ZfaIdempotencyStore {
  final ZfaIdempotencyStorage storage;
  final String ownerId;
  final Duration defaultLeaseDuration;

  const ZfaIdempotencyStore({
    required this.storage,
    required this.ownerId,
    this.defaultLeaseDuration = const Duration(seconds: 30),
  });

  /// Executes [action] at most once for [requestId]:
  /// - Replays cached outputs or cached terminal (`isRetryable == false`)
  ///   failures without re-running [action].
  /// - Releases the lease when [action] returns a retryable failure
  ///   (`isRetryable == true`), or throws under [ZfaReplayPolicy.safe].
  /// - Permanently crash-fences [ZfaReplayPolicy.unsafe] operations that throw
  ///   or exceed their lease, returning [InterruptedFailure] on replay.
  Future<Result<T, AppFailure>> executeOnce<T>({
    required String requestId,
    required ZfaContext context,
    required Map<String, Object?> Function(T value) encode,
    required T Function(Map<String, Object?> wire) decode,
    required Future<Result<T, AppFailure>> Function(ZfaContext context) action,
    ZfaReplayPolicy replayPolicy = ZfaReplayPolicy.unsafe,
    Duration? leaseDuration,
    Map<String, Object?>? initialPartialOutput,
    AppFailure Function(Map<String, Object?> wire)? decodeFailure,
  }) async {
    try {
      context.throwIfCancelled();
    } on ZfaContextAbortedException catch (aborted) {
      return Result<T, AppFailure>.err(aborted.failure);
    }

    final nowMillis = context.clock.nowMillis;
    final effectiveLease = leaseDuration ?? defaultLeaseDuration;
    final candidate = ZfaIdempotencyRecord.fromTrusted(
      requestId: requestId,
      ownerId: ownerId,
      leaseExpiresAtMillis: nowMillis + effectiveLease.inMilliseconds,
      status: ZfaIdempotencyStatus.inFlight,
      replayPolicy: replayPolicy,
      partialOutput: initialPartialOutput,
    );

    final acquired = await storage.tryAcquire(candidate, nowMillis: nowMillis);
    if (!acquired) {
      final existing = await storage.load(requestId);
      if (existing == null) {
        return Result<T, AppFailure>.err(
          ConflictFailure.fromTrusted(
            message: 'Idempotency lease contention; retry request.',
            isRetryable: true,
            code: 'idempotency_contention',
          ),
        );
      }

      if (existing.status == ZfaIdempotencyStatus.committed) {
        return _replayCommitted<T>(
          existing,
          decode: decode,
          decodeFailure: decodeFailure,
        );
      }

      if (existing.replayPolicy == ZfaReplayPolicy.unsafe) {
        return Result<T, AppFailure>.err(
          InterruptedFailure.fromTrusted(
            message:
                'Unsafe operation "$requestId" was interrupted while in flight and cannot be automatically replayed.',
            requestId: requestId,
            partialOutput: existing.partialOutput,
            isRetryable: false,
            code: 'unsafe_idempotency_interrupted',
          ),
        );
      }

      return Result<T, AppFailure>.err(
        ConflictFailure.fromTrusted(
          message:
              'Operation "$requestId" is currently in flight under owner "${existing.ownerId}".',
          isRetryable: true,
          code: 'idempotency_in_flight',
        ),
      );
    }

    try {
      final outcome = await action(context);
      final completedAtMillis = context.clock.nowMillis;

      if (outcome.isOk) {
        final value = outcome.valueOrNull as T;
        await storage.commit(
          candidate.copyWith(
            status: ZfaIdempotencyStatus.committed,
            wireOutput: <String, Object?>{'ok': true, 'value': encode(value)},
            completedAtMillis: completedAtMillis,
          ),
        );
        return Result<T, AppFailure>.ok(value);
      }

      final failure = outcome.errorOrNull!;
      if (failure.isRetryable) {
        await storage.release(requestId, ownerId: ownerId);
        return Result<T, AppFailure>.err(failure);
      }

      await storage.commit(
        candidate.copyWith(
          status: ZfaIdempotencyStatus.committed,
          wireOutput: <String, Object?>{
            'ok': false,
            'error': _encodeFailure(failure),
          },
          completedAtMillis: completedAtMillis,
        ),
      );
      return Result<T, AppFailure>.err(failure);
    } catch (error, stackTrace) {
      if (replayPolicy == ZfaReplayPolicy.safe) {
        await storage.release(requestId, ownerId: ownerId);
      }
      Error.throwWithStackTrace(error, stackTrace);
    }
  }

  /// Extends the active lease held by [ownerId] for [requestId].
  Future<bool> renewLease({
    required String requestId,
    required ZfaContext context,
    Duration? leaseDuration,
  }) {
    final effectiveLease = leaseDuration ?? defaultLeaseDuration;
    final newExpiry = context.clock.nowMillis + effectiveLease.inMilliseconds;
    return storage.renew(
      requestId: requestId,
      ownerId: ownerId,
      newLeaseExpiresAtMillis: newExpiry,
    );
  }

  /// Evicts committed records completed strictly before `nowMillis - ttl`.
  Future<int> compactOlderThan(Duration ttl, {required ZfaContext context}) {
    final cutoffMillis = context.clock.nowMillis - ttl.inMilliseconds;
    return storage.compactExpired(beforeMillis: cutoffMillis);
  }

  Result<T, AppFailure> _replayCommitted<T>(
    ZfaIdempotencyRecord record, {
    required T Function(Map<String, Object?> wire) decode,
    AppFailure Function(Map<String, Object?> wire)? decodeFailure,
  }) {
    final wire = record.wireOutput;
    if (wire == null) {
      return Result<T, AppFailure>.err(
        StorageFailure.fromTrusted(
          message:
              'Committed idempotency record "${record.requestId}" is missing wireOutput.',
          isRetryable: false,
          code: 'corrupt_idempotency_record',
        ),
      );
    }

    final ok = wire['ok'];
    if (ok == true) {
      final rawValue = wire['value'];
      if (rawValue is! Map<String, Object?>) {
        return Result<T, AppFailure>.err(
          StorageFailure.fromTrusted(
            message:
                'Committed idempotency record "${record.requestId}" has invalid wire value payload.',
            isRetryable: false,
            code: 'corrupt_idempotency_value',
          ),
        );
      }
      return Result<T, AppFailure>.ok(decode(rawValue));
    }

    final rawError = wire['error'];
    if (rawError is! Map<String, Object?>) {
      return Result<T, AppFailure>.err(
        StorageFailure.fromTrusted(
          message:
              'Committed idempotency record "${record.requestId}" has invalid wire error payload.',
          isRetryable: false,
          code: 'corrupt_idempotency_error',
        ),
      );
    }

    final failure = decodeFailure != null
        ? decodeFailure(rawError)
        : _decodeFailure(rawError);
    return Result<T, AppFailure>.err(failure);
  }

  Map<String, Object?> _encodeFailure(AppFailure failure) => <String, Object?>{
    'kind': failure.kind,
    'message': failure.message,
    'code': failure.code,
    'isRetryable': failure.isRetryable,
    if (failure is InterruptedFailure) ...<String, Object?>{
      'requestId': failure.requestId,
      'partialOutput': failure.partialOutput,
    },
    if (failure is BoundaryViolationFailure) ...<String, Object?>{
      'violations': failure.violations
          .map(
            (v) => <String, Object?>{
              'path': v.path,
              'expected': v.expected,
              'actual': v.actual,
            },
          )
          .toList(),
    },
    if (failure is CompositeAbortFailure) ...<String, Object?>{
      'attemptedCompensations': failure.attemptedCompensations,
      'failures': failure.failures.map(_encodeFailure).toList(),
    },
  };

  AppFailure _decodeFailure(Map<String, Object?> wire) {
    final kind = wire['kind'] as String? ?? 'unexpected';
    final message = wire['message'] as String? ?? 'Cached failure';
    final code = wire['code'] as String?;
    final isRetryable = wire['isRetryable'] as bool? ?? false;

    return switch (kind) {
      'network' => NetworkFailure.fromTrusted(
        message: message,
        code: code,
        isRetryable: isRetryable,
      ),
      'timeout' => TimeoutFailure.fromTrusted(
        message: message,
        code: code,
        isRetryable: isRetryable,
      ),
      'boundary_violation' => BoundaryViolationFailure.fromTrusted(
        message: message,
        violations: (wire['violations'] as List<Object?>? ?? const <Object?>[])
            .whereType<Map<String, Object?>>()
            .map(
              (v) => FieldViolation(
                path: v['path'] as String? ?? '',
                expected: v['expected'] as String? ?? '',
                actual: v['actual'] as String? ?? '',
              ),
            )
            .toList(),
        code: code,
        isRetryable: isRetryable,
      ),
      'cancelled' => CancelledFailure.fromTrusted(
        message: message,
        code: code,
        isRetryable: isRetryable,
      ),
      'interrupted' => InterruptedFailure.fromTrusted(
        message: message,
        code: code,
        isRetryable: isRetryable,
        requestId: wire['requestId'] as String? ?? '',
        partialOutput: wire['partialOutput'] as Map<String, Object?>?,
      ),
      'conflict' => ConflictFailure.fromTrusted(
        message: message,
        code: code,
        isRetryable: isRetryable,
      ),
      'not_found' => NotFoundFailure.fromTrusted(
        message: message,
        code: code,
        isRetryable: isRetryable,
      ),
      'policy_denied' => PolicyDeniedFailure.fromTrusted(
        message: message,
        code: code,
        isRetryable: isRetryable,
      ),
      'storage' => StorageFailure.fromTrusted(
        message: message,
        code: code,
        isRetryable: isRetryable,
      ),
      'composite_abort' => CompositeAbortFailure.fromTrusted(
        message: message,
        code: code,
        isRetryable: isRetryable,
        attemptedCompensations: wire['attemptedCompensations'] as int? ?? 0,
        failures: (wire['failures'] as List<Object?>? ?? const <Object?>[])
            .whereType<Map<String, Object?>>()
            .map(_decodeFailure)
            .toList(),
      ),
      _ => UnexpectedFailure.fromTrusted(
        message: message,
        code: code,
        isRetryable: isRetryable,
      ),
    };
  }
}
