import 'dart:async';

import 'package:zorphy_annotation/zorphy_annotation.dart';

export 'package:zorphy_annotation/zorphy_annotation.dart' show FieldViolation;

part 'app_failure.zorphy.dart';

/// A closed, typed failure hierarchy for the Zuraffa runtime kernel.
///
/// Every boundary in the kernel converts a raw exception into an [AppFailure]
/// through [AppFailure.from]; a raw exception never crosses a wire boundary
/// (AGENTS.md rule 4 — *typed failures only*). The union is sealed, so a
/// `switch` over it is exhaustive with **zero default arms**.
///
/// Variants are built through the generated redirecting factories
/// (`AppFailure.network(...)`, `AppFailure.timeout(...)`, … — ZRP-008,
/// zorphy 3.0.0-dev.10), which target the corresponding generated leaf.
@ZorphyUnion()
@immutable
abstract class $AppFailure {
  /// A human-readable description of the failure.
  String get message;

  /// An optional correlation id for tracing the failure across services.
  String? get traceId;

  /// Whether the operation that produced this failure may be retried.
  bool get isRetryable;

  /// An optional machine-readable error code.
  String? get code;

  /// A transport / connectivity failure (offline, DNS, reset).
  factory $AppFailure.network({
    required String message,
    String? traceId,
    String? code,
  }) = $NetworkFailure;

  /// An operation exceeded its deadline.
  factory $AppFailure.timeout({
    required String message,
    String? traceId,
    String? code,
  }) = $TimeoutFailure;

  /// Decoding untrusted input produced one or more field violations.
  factory $AppFailure.boundaryViolation({
    required String message,
    required List<FieldViolation> violations,
    String? traceId,
    String? code,
  }) = $BoundaryViolationFailure;

  /// The operation was cancelled by its caller.
  factory $AppFailure.cancelled({
    required String message,
    String? traceId,
    String? code,
  }) = $CancelledFailure;

  /// The operation was interrupted (e.g. a worker was torn down).
  factory $AppFailure.interrupted({
    required String message,
    String? traceId,
    String? code,
  }) = $InterruptedFailure;

  /// A state conflict (optimistic-concurrency / duplicate resource).
  factory $AppFailure.conflict({
    required String message,
    String? traceId,
    String? code,
  }) = $ConflictFailure;

  /// A requested resource does not exist.
  factory $AppFailure.notFound({
    required String message,
    String? traceId,
    String? code,
  }) = $NotFoundFailure;

  /// A policy / permission denied the operation.
  factory $AppFailure.policyDenied({
    required String message,
    String? traceId,
    String? code,
  }) = $PolicyDeniedFailure;

  /// A storage / persistence failure.
  factory $AppFailure.storage({
    required String message,
    String? traceId,
    String? code,
  }) = $StorageFailure;

  /// An unexpected / unknown failure.
  factory $AppFailure.unexpected({
    required String message,
    String? traceId,
    String? code,
  }) = $UnexpectedFailure;

  /// Normalizes an arbitrary [error] into a deterministic [AppFailure].
  ///
  /// The mapping is total and stable:
  /// - an existing [AppFailure] is returned unchanged (idempotent);
  /// - a [TimeoutException] becomes a retryable [TimeoutFailure];
  /// - a [FormatException] / [StateError] becomes a non-retryable
  ///   [UnexpectedFailure] carrying the error text;
  /// - any other [error] becomes a non-retryable [UnexpectedFailure].
  ///
  /// [stackTrace] is accepted for call-site symmetry at boundaries; the
  /// normalized failure carries the error [message] (and never the raw
  /// exception object across a wire).
  factory $AppFailure.from(Object error, [StackTrace? stackTrace]) {
    if (error is $AppFailure) return error;
    final message = error.toString();
    if (error is TimeoutException) {
      return $TimeoutFailure(message: message, isRetryable: true);
    }
    return $UnexpectedFailure(message: message, isRetryable: false);
  }
}

@ZorphyValue()
@immutable
class $NetworkFailure implements $AppFailure {
  @override
  final String message;
  @override
  final String? traceId;
  @override
  final bool isRetryable;
  @override
  final String? code;

  const $NetworkFailure({
    required this.message,
    this.traceId,
    this.isRetryable = true,
    this.code,
  });
}

@ZorphyValue()
@immutable
class $TimeoutFailure implements $AppFailure {
  @override
  final String message;
  @override
  final String? traceId;
  @override
  final bool isRetryable;
  @override
  final String? code;

  const $TimeoutFailure({
    required this.message,
    this.traceId,
    this.isRetryable = true,
    this.code,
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
class $CancelledFailure implements $AppFailure {
  @override
  final String message;
  @override
  final String? traceId;
  @override
  final bool isRetryable;
  @override
  final String? code;

  const $CancelledFailure({
    required this.message,
    this.traceId,
    this.isRetryable = false,
    this.code,
  });
}

@ZorphyValue()
@immutable
class $InterruptedFailure implements $AppFailure {
  @override
  final String message;
  @override
  final String? traceId;
  @override
  final bool isRetryable;
  @override
  final String? code;

  const $InterruptedFailure({
    required this.message,
    this.traceId,
    this.isRetryable = true,
    this.code,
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
