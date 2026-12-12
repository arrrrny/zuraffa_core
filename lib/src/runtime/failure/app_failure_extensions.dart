import 'package:zorphy_annotation/zorphy_annotation.dart';

import 'app_failure.dart';
import 'json_safety.dart';

/// Classification and lifecycle helpers over the sealed [AppFailure] union.
///
/// [kind] is the exhaustive, stable string tag of a failure variant — the
/// single place a consumer (logs, metrics, the WAL recovery path, generated
/// bootstrap diagnostics) switches on *which* failure occurred without
/// duplicating the union's variant list. Adding a variant to the union fails
/// the switch here first, so the tag can never silently drift from the union.
extension AppFailureClassification on AppFailure {
  /// The stable variant tag of this failure.
  String get kind => switch (this) {
    NetworkFailure() => 'network',
    RateLimitFailure() => 'rate_limit',
    TimeoutFailure() => 'timeout',
    BoundaryViolationFailure() => 'boundary_violation',
    CancelledFailure() => 'cancelled',
    InterruptedFailure() => 'interrupted',
    ConflictFailure() => 'conflict',
    NotFoundFailure() => 'not_found',
    PolicyDeniedFailure() => 'policy_denied',
    UnauthenticatedFailure() => 'unauthenticated',
    StorageFailure() => 'storage',
    UnexpectedFailure() => 'unexpected',
    SyncCursorRejectedFailure() => 'sync_cursor_rejected',
    CompositeAbortFailure() => 'composite_abort',
  };

  /// Whether this failure must not be retried: the terminal complement of
  /// [AppFailure.isRetryable].
  bool get isTerminal => !isRetryable;
}

/// [AppFailure.fromWire] plus the [InterruptedFailure.partialOutput]
/// JSON-value guard the generated boundary decoder cannot enforce.
///
/// `AppFailure.fromWire` casts each `partialOutput` entry shallowly, so a
/// hand-built wire map still decodes a `DateTime`, `Uri`, `Set`, non-finite
/// double or custom object into an [InterruptedFailure] (or one nested in a
/// [CompositeAbortFailure]) and only fails later, when the record is
/// serialized to the WAL/outbox. The union factory [AppFailure.interrupted]
/// rejects those values; this wrapper gives every decode path the same check
/// and reports the offending JSON pointer as a [FieldViolation], so a
/// persistence decoder can fail closed on a corrupt record exactly as it does
/// for any other boundary error.
ZorphyBoundaryResult<AppFailure> appFailureFromWireChecked(
  Map<String, Object?> wire, {
  ZorphyWireMode mode = ZorphyWireMode.tolerant,
  int depth = 0,
  int maxDepth = 64,
}) {
  final decoded = AppFailure.fromWire(
    wire,
    mode: mode,
    depth: depth,
    maxDepth: maxDepth,
  );
  if (decoded is BoundaryOk<AppFailure>) {
    final violation = _partialOutputViolation(decoded.value, '');
    if (violation != null) {
      return BoundaryErr<AppFailure>(
        targetType: 'AppFailure',
        violations: <FieldViolation>[violation],
      );
    }
  }
  return decoded;
}

/// The first [InterruptedFailure.partialOutput] entry in [failure]'s tree that
/// is not a JSON value, as a [FieldViolation], or `null` when every entry is.
///
/// [path] is the pointer to [failure] itself, so a nested composite report
/// names the full location (`/failures/0/partialOutput/user/when`).
FieldViolation? _partialOutputViolation(AppFailure failure, String path) {
  switch (failure) {
    case InterruptedFailure(:final partialOutput):
      if (partialOutput == null) return null;
      final violation = zfaJsonValueViolation(
        partialOutput,
        path: '$path${InterruptedFailure.partialOutputPointer}',
      );
      if (violation == null) return null;
      return FieldViolation(
        path: violation.path,
        expected: 'JSON value',
        actual: violation.reason,
      );
    case CompositeAbortFailure(:final failures):
      for (var index = 0; index < failures.length; index++) {
        final violation = _partialOutputViolation(
          failures[index],
          '$path${CompositeAbortFailure.failuresPointer}/$index',
        );
        if (violation != null) return violation;
      }
      return null;
    default:
      return null;
  }
}
