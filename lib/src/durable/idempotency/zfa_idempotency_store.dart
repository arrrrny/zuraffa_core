import 'dart:async';

import 'package:zorphy_annotation/zorphy_annotation.dart';
import 'package:zuraffa_core/runtime.dart';

import '../profile/zfa_profile_scope.dart';

part 'zfa_idempotency_store.zorphy.dart';
part 'zfa_idempotency_store_storage.dart';
part 'zfa_idempotency_store_memory.dart';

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
  ///   (`isRetryable == true`).
  /// - Normalizes a throw from [action], [encode] or the storage commit onto
  ///   the [Result] channel: under [ZfaReplayPolicy.safe] the lease is
  ///   released, while an [ZfaReplayPolicy.unsafe] record stays crash-fenced
  ///   and is replayed as [InterruptedFailure].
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
    if (effectiveLease <= Duration.zero) {
      // A zero or negative lease would mint an already-expired inFlight fence
      // that a safe-policy takeover could claim immediately, so the request is
      // refused before the lease is written or the action runs. Typed failure
      // on the Result boundary (AGENTS.md rule 4).
      return Result<T, AppFailure>.err(
        AppFailure.policyDenied(
          code: 'idempotency.invalid_lease',
          message:
              'leaseDuration must be greater than Duration.zero; got '
              '$effectiveLease.',
        ),
      );
    }
    final candidate = ZfaIdempotencyRecord.fromTrusted(
      requestId: requestId,
      ownerId: ownerId,
      leaseExpiresAtMillis: nowMillis + effectiveLease.inMilliseconds,
      status: ZfaIdempotencyStatus.inFlight,
      replayPolicy: replayPolicy,
      partialOutput: initialPartialOutput,
    );

    bool acquired;
    try {
      acquired = await storage.tryAcquire(candidate, nowMillis: nowMillis);
    } on Object catch (error, stackTrace) {
      // The storage is a boundary: a throw from it is a failure of this
      // request, not an exception across the Result channel (issue #691).
      return Result<T, AppFailure>.err(AppFailure.from(error, stackTrace));
    }
    if (!acquired) {
      ZfaIdempotencyRecord? existing;
      try {
        existing = await storage.load(requestId);
      } on Object catch (error, stackTrace) {
        return Result<T, AppFailure>.err(AppFailure.from(error, stackTrace));
      }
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

    final Result<T, AppFailure> outcome;
    try {
      outcome = await action(context);
    } on ZfaContextAbortedException catch (aborted) {
      // A cooperative abort is the context's typed failure, not an unexpected
      // one: AppFailure.from would flatten it, so unwrap it here the same way
      // the pre-acquisition checkpoint above does.
      return _abandonAcquired<T>(
        requestId: requestId,
        replayPolicy: replayPolicy,
        failure: aborted.failure,
      );
    } on Object catch (error, stackTrace) {
      // A raw throw from the action is a failure of the operation, normalized
      // onto the Result channel: never rethrown across it.
      return _abandonAcquired<T>(
        requestId: requestId,
        replayPolicy: replayPolicy,
        failure: AppFailure.from(error, stackTrace),
      );
    }

    final completedAtMillis = context.clock.nowMillis;
    // The codec and the storage are boundaries too: a throw from either is a
    // storage failure of this request, not an exception for the caller.
    var stage = 'encode';
    try {
      if (outcome.isOk) {
        final value = outcome.valueOrNull as T;
        final encoded = encode(value);
        stage = 'commit';
        await storage.commit(
          candidate.copyWith(
            status: ZfaIdempotencyStatus.committed,
            wireOutput: <String, Object?>{'ok': true, 'value': encoded},
            completedAtMillis: completedAtMillis,
          ),
        );
        return Result<T, AppFailure>.ok(value);
      }

      final failure = outcome.errorOrNull!;
      if (failure.isRetryable) {
        stage = 'release';
        await storage.release(requestId, ownerId: ownerId);
        return Result<T, AppFailure>.err(failure);
      }

      stage = 'commit';
      await storage.commit(
        candidate.copyWith(
          status: ZfaIdempotencyStatus.committed,
          wireOutput: <String, Object?>{
            'ok': false,
            'failure': failure.toWire(),
          },
          completedAtMillis: completedAtMillis,
        ),
      );
      return Result<T, AppFailure>.err(failure);
    } on Object catch (error) {
      final failure = StorageFailure.fromTrusted(
        message: 'Idempotent operation "$requestId" threw while $stage: $error',
        isRetryable: false,
        code: 'idempotency_${stage}_failed',
      );
      if (stage == 'release') {
        // The release boundary itself threw: `_abandonAcquired` would release
        // the lease a second time for a lease whose release already failed.
        // The lease expires on its own, so answer the failure directly and let
        // the record expire rather than re-issuing a release that may throw.
        return Result<T, AppFailure>.err(failure);
      }
      return _abandonAcquired<T>(
        requestId: requestId,
        replayPolicy: replayPolicy,
        failure: failure,
      );
    }
  }

  /// Releases a [ZfaReplayPolicy.safe] lease and answers [failure].
  ///
  /// An [ZfaReplayPolicy.unsafe] record is deliberately left `inFlight`: it is
  /// the permanent crash fence of a non-idempotent side effect, replayed as
  /// [InterruptedFailure] rather than silently re-run.
  Future<Result<T, AppFailure>> _abandonAcquired<T>({
    required String requestId,
    required ZfaReplayPolicy replayPolicy,
    required AppFailure failure,
  }) async {
    if (replayPolicy == ZfaReplayPolicy.safe) {
      try {
        await storage.release(requestId, ownerId: ownerId);
      } on Object {
        // Best-effort: the lease expires on its own, and a release error must
        // never replace the typed failure the caller is owed.
      }
    }
    return Result<T, AppFailure>.err(failure);
  }

  /// Extends the active lease held by [ownerId] for [requestId].
  Future<bool> renewLease({
    required String requestId,
    required ZfaContext context,
    Duration? leaseDuration,
  }) {
    final effectiveLease = leaseDuration ?? defaultLeaseDuration;
    _validateLease(effectiveLease);
    final newExpiry = context.clock.nowMillis + effectiveLease.inMilliseconds;
    return storage.renew(
      requestId: requestId,
      ownerId: ownerId,
      newLeaseExpiresAtMillis: newExpiry,
    );
  }

  /// Rejects a non-positive [effectiveLease] with an [ArgumentError] naming the
  /// offending duration: a zero or negative lease cannot mint a forward expiry
  /// or a valid fence, so it is a caller error, not a storage outcome.
  void _validateLease(Duration effectiveLease) {
    if (effectiveLease <= Duration.zero) {
      throw ArgumentError.value(
        effectiveLease,
        'leaseDuration',
        'must be greater than Duration.zero',
      );
    }
  }

  /// Evicts committed records completed strictly before `nowMillis - ttl`.
  Future<int> compactOlderThan(Duration ttl, {required ZfaContext context}) {
    final cutoffMillis = context.clock.nowMillis - ttl.inMilliseconds;
    return storage.compactExpired(beforeMillis: cutoffMillis);
  }

  /// Explicitly clears an interrupted [ZfaReplayPolicy.unsafe] `inFlight`
  /// fence after an operator has verified the external side effect out of
  /// band. Refuses committed or `safe` records.
  ///
  /// The record is released under its own `ownerId` (recovered via
  /// [ZfaIdempotencyStorage.load]), so an operator holding a different
  /// credential can resolve a crash-fenced record whose original owner is
  /// gone. Reuses the existing storage contract — [ZfaIdempotencyStorage] is
  /// not extended, so generated backends are untouched.
  Future<Result<bool, AppFailure>> clearFencedUnsafe(String requestId) async {
    final ZfaIdempotencyRecord? existing;
    try {
      existing = await storage.load(requestId);
    } on Object catch (error, stackTrace) {
      // A backend failure on the load boundary is a failure of the operation,
      // normalized onto the Result channel like every other Result-returning
      // path here — never a raw throw escaped to the caller.
      return Result<bool, AppFailure>.err(AppFailure.from(error, stackTrace));
    }
    if (existing == null) return const Result<bool, AppFailure>.ok(false);
    if (existing.status != ZfaIdempotencyStatus.inFlight ||
        existing.replayPolicy != ZfaReplayPolicy.unsafe) {
      return Result<bool, AppFailure>.err(
        AppFailure.policyDenied(
          code: 'idempotency.not_fenced_unsafe',
          message:
              'Request "$requestId" is not a crash-fenced unsafe record '
              '(status=${existing.status.name}, '
              'policy=${existing.replayPolicy.name}).',
        ),
      );
    }
    try {
      await storage.release(requestId, ownerId: existing.ownerId);
    } on Object catch (error, stackTrace) {
      // A backend failure on the release boundary is normalized onto the
      // Result channel; the fence is left intact for a retry.
      return Result<bool, AppFailure>.err(AppFailure.from(error, stackTrace));
    }
    return const Result<bool, AppFailure>.ok(true);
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
      // The caller's decoder is a boundary too: a payload it rejects is a
      // corrupt record, which fails closed as an AppFailure rather than
      // escaping as a raw exception across the wire.
      try {
        return Result<T, AppFailure>.ok(decode(rawValue));
      } on Object catch (error) {
        return Result<T, AppFailure>.err(
          StorageFailure.fromTrusted(
            message:
                'Committed idempotency record "${record.requestId}" could not be decoded: $error',
            isRetryable: false,
            code: 'corrupt_idempotency_value',
          ),
        );
      }
    }

    final rawFailure = wire['failure'];
    if (rawFailure is! Map<String, Object?>) {
      return Result<T, AppFailure>.err(
        StorageFailure.fromTrusted(
          message:
              'Committed idempotency record "${record.requestId}" has invalid wire failure payload.',
          isRetryable: false,
          code: 'corrupt_idempotency_failure',
        ),
      );
    }

    if (decodeFailure != null) {
      // The caller's failure decoder is a boundary too: a throw from it is a
      // corrupt record, failing closed on the Result channel.
      try {
        return Result<T, AppFailure>.err(decodeFailure(rawFailure));
      } on Object catch (error) {
        return Result<T, AppFailure>.err(
          StorageFailure.fromTrusted(
            message:
                'Committed idempotency record "${record.requestId}" holds a '
                'failure its decoder rejected: $error',
            isRetryable: false,
            code: 'corrupt_idempotency_failure',
          ),
        );
      }
    }

    // The one wire codec for AppFailure is the generated boundary decoder.
    // A record it cannot read is corrupt, and fails closed: replaying it as
    // some weaker failure would hand the caller a different answer than the
    // one that was sealed.
    final decoded = appFailureFromWireChecked(rawFailure);
    return switch (decoded) {
      BoundaryOk<AppFailure>(:final value) => Result<T, AppFailure>.err(value),
      BoundaryErr<AppFailure>(:final violations) => Result<T, AppFailure>.err(
        StorageFailure.fromTrusted(
          message:
              'Committed idempotency record "${record.requestId}" holds an '
              'unreadable failure: '
              '${violations.map(_describeViolation).join('; ')}',
          isRetryable: false,
          code: 'corrupt_idempotency_failure',
        ),
      ),
    };
  }

  static String _describeViolation(FieldViolation violation) =>
      '${violation.path} expected ${violation.expected} '
      'but got ${violation.actual}';
}
