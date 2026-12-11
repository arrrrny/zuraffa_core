import 'app_failure.dart';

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
