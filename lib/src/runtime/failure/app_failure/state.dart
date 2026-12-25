part of '../app_failure.dart';

/// The caller is not authenticated: log in again.
///
/// [provider] names who rejected the session and [renewalHint] says how to
/// renew it. Not retryable until the session is renewed.
@ZorphyValue()
@immutable
class $UnauthenticatedFailure implements $AppFailure {
  @override
  final String message;
  @override
  final String? traceId;
  @override
  final bool isRetryable;
  @override
  final String? code;

  final String? provider;
  final String? renewalHint;

  const $UnauthenticatedFailure({
    required this.message,
    this.traceId,
    this.isRetryable = false,
    this.code,
    this.provider,
    this.renewalHint,
  });
}

@ZorphyValue()
@immutable
class $BoundaryViolationFailure implements $AppFailure {
  @override
  final String message;
  final List<FieldViolation> violations;
  @override
  final String? traceId;
  @override
  final bool isRetryable;
  @override
  final String? code;

  const $BoundaryViolationFailure({
    required this.message,
    required this.violations,
    this.traceId,
    this.isRetryable = false,
    this.code,
  });
}

@ZorphyValue()
@immutable
class $CompositeAbortFailure implements $AppFailure {
  @override
  final String message;
  @override
  final String? traceId;
  @override
  final bool isRetryable;
  @override
  final String? code;

  final List<AppFailure> failures;
  final int attemptedCompensations;

  const $CompositeAbortFailure({
    required this.message,
    this.traceId,
    this.isRetryable = false,
    this.code,
    required this.failures,
    required this.attemptedCompensations,
  });
}

@ZorphyValue()
@immutable
class $ConflictFailure implements $AppFailure {
  @override
  final String message;
  @override
  final String? traceId;
  @override
  final bool isRetryable;
  @override
  final String? code;

  const $ConflictFailure({
    required this.message,
    this.traceId,
    this.isRetryable = true,
    this.code,
  });
}

@ZorphyValue()
@immutable
class $NotFoundFailure implements $AppFailure {
  @override
  final String message;
  @override
  final String? traceId;
  @override
  final bool isRetryable;
  @override
  final String? code;

  const $NotFoundFailure({
    required this.message,
    this.traceId,
    this.isRetryable = false,
    this.code,
  });
}

@ZorphyValue()
@immutable
class $PolicyDeniedFailure implements $AppFailure {
  @override
  final String message;
  @override
  final String? traceId;
  @override
  final bool isRetryable;
  @override
  final String? code;

  const $PolicyDeniedFailure({
    required this.message,
    this.traceId,
    this.isRetryable = false,
    this.code,
  });
}

@ZorphyValue()
@immutable
class $StorageFailure implements $AppFailure {
  @override
  final String message;
  @override
  final String? traceId;
  @override
  final bool isRetryable;
  @override
  final String? code;

  const $StorageFailure({
    required this.message,
    this.traceId,
    this.isRetryable = true,
    this.code,
  });
}

@ZorphyValue()
@immutable
class $UnexpectedFailure implements $AppFailure {
  @override
  final String message;
  @override
  final String? traceId;
  @override
  final bool isRetryable;
  @override
  final String? code;

  const $UnexpectedFailure({
    required this.message,
    this.traceId,
    this.isRetryable = false,
    this.code,
  });
}

@ZorphyValue()
@immutable
class $SyncCursorRejectedFailure implements $AppFailure {
  @override
  final String message;
  @override
  final String? traceId;
  @override
  final bool isRetryable;
  @override
  final String? code;

  const $SyncCursorRejectedFailure({
    required this.message,
    this.traceId,
    this.isRetryable = false,
    this.code,
  });
}
