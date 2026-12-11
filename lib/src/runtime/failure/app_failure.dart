import 'dart:async';

import 'package:logging/logging.dart';
import 'package:zorphy_annotation/zorphy_annotation.dart';

export 'package:zorphy_annotation/zorphy_annotation.dart' show FieldViolation;

part 'app_failure.zorphy.dart';

/// Structured log for failure normalization at wire boundaries.
///
/// [AppFailure.from] emits the original error and its [StackTrace] here, so the
/// throw-site trace is preserved for root-cause analysis even though the
/// normalized (wire-safe) failure carries only the error message.
final Logger _failureLog = Logger('zuraffa_core.failure');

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
///
/// `isRetryable` is a fixed per-variant constant chosen by each factory (e.g.
/// every [StorageFailure] is retryable, every [NotFoundFailure] is not); it is
/// deliberately **not** a factory parameter, so a variant's retryability cannot
/// be overridden at construction.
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
  ///
  /// [statusCode], [retryAfter] and [requestUri] carry what the response told
  /// the caller: the HTTP status, the `Retry-After` wait, and the URI the
  /// request went to. They are `null` when the failure never reached a
  /// response (a socket error, a DNS failure).
  factory $AppFailure.network({
    required String message,
    String? traceId,
    String? code,
    int? statusCode,
    Duration? retryAfter,
    Uri? requestUri,
  }) = $NetworkFailure;

  /// The server said to wait: a rate limit was hit.
  ///
  /// [retryAfter] is the wait the server asked for (`Retry-After`), when it
  /// said one, and [scope] names what was limited (a host, a token, a key) so
  /// a caller can pause only that one. Retryable by default.
  factory $AppFailure.rateLimit({
    required String message,
    String? traceId,
    String? code,
    Duration? retryAfter,
    String? scope,
  }) = $RateLimitFailure;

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
    String? requestId,
    Map<String, Object?>? partialOutput,
  }) = $InterruptedFailure;

  /// A cleanup/compensation sweep that produced multiple failures.
  factory $AppFailure.compositeAbort({
    required String message,
    String? traceId,
    String? code,
    required List<AppFailure> failures,
    required int attemptedCompensations,
  }) = $CompositeAbortFailure;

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

  /// The caller is not authenticated: log in again.
  ///
  /// [provider] names who rejected the session and [renewalHint] says how to
  /// renew it. Not retryable until the session is renewed.
  factory $AppFailure.unauthenticated({
    required String message,
    String? traceId,
    String? code,
    String? provider,
    String? renewalHint,
  }) = $UnauthenticatedFailure;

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

  /// The server no longer holds the sync cursor base the client pulled from.
  ///
  /// A stale cursor is a local decision, not a longer wait: the sync worker
  /// clears its cursor and does one full pull, so this variant is never
  /// retryable.
  factory $AppFailure.syncCursorRejected({
    required String message,
    String? traceId,
    String? code,
  }) = $SyncCursorRejectedFailure;

  /// Normalizes an arbitrary [error] into a deterministic [AppFailure].
  ///
  /// The mapping is total and stable:
  /// - an existing [AppFailure] is returned unchanged (idempotent);
  /// - a [TimeoutException] becomes a retryable [TimeoutFailure];
  /// - a transport error (`dart:io`'s `SocketException`, `package:http`'s
  ///   `ClientException`) becomes a retryable [NetworkFailure];
  /// - a [FormatException] / [StateError] becomes a non-retryable
  ///   [UnexpectedFailure] carrying the error text;
  /// - any other [error] becomes a non-retryable [UnexpectedFailure].
  ///
  /// [stackTrace] is accepted for call-site symmetry at boundaries. The
  /// normalized failure carries only the error [message] (never the raw
  /// exception object across a wire); the original [error] and [stackTrace]
  /// are surfaced through a structured [Logger] record so the throw-site link
  /// is preserved for root-cause analysis.
  factory $AppFailure.from(Object error, [StackTrace? stackTrace]) {
    if (error is $AppFailure) return error;
    final message = error.toString();
    _failureLog.warning(
      'Normalizing a raw error into an AppFailure',
      error,
      stackTrace,
    );
    if (error is TimeoutException) {
      return $TimeoutFailure(message: message, isRetryable: true);
    }
    if (_isTransportError(error)) {
      return $NetworkFailure(message: message, isRetryable: true);
    }
    return $UnexpectedFailure(message: message, isRetryable: false);
  }

  /// Whether [error] is a transport error from a library the kernel cannot
  /// import.
  ///
  /// `SocketException` lives in `dart:io` (allowed only in the link tier by
  /// the boundary gate) and `ClientException` in `package:http` (not a kernel
  /// dependency), so neither can be named with an `is` check here. The runtime
  /// type name is the one identity both expose without an import.
  ///
  /// The match is on the EXACT runtime type name, so only those two concrete
  /// types are recognized. Other `dart:io` transport failures (`TlsException`,
  /// `HandshakeException`, `HttpException`) and subclasses (package:http's
  /// `RedirectException` extends `ClientException` but reports its own name)
  /// fall through to a non-retryable [UnexpectedFailure].
  static bool _isTransportError(Object error) {
    final type = error.runtimeType.toString();
    return type == 'SocketException' || type == 'ClientException';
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

  /// The HTTP status of the response that failed, when one arrived.
  final int? statusCode;

  /// The wait the server asked for (`Retry-After`), when it said one.
  final Duration? retryAfter;

  /// The URI the request went to, when the caller knew it.
  final Uri? requestUri;

  const $NetworkFailure({
    required this.message,
    this.traceId,
    this.isRetryable = true,
    this.code,
    this.statusCode,
    this.retryAfter,
    this.requestUri,
  });
}

/// The server said to wait: a rate limit was hit.
///
/// [scope] names what was limited (a host, a token, a key), so a caller can
/// pause only that one; [retryAfter] is the wait the server asked for.
@ZorphyValue()
@immutable
class $RateLimitFailure implements $AppFailure {
  @override
  final String message;
  @override
  final String? traceId;
  @override
  final bool isRetryable;
  @override
  final String? code;

  final Duration? retryAfter;
  final String? scope;

  const $RateLimitFailure({
    required this.message,
    this.traceId,
    this.isRetryable = true,
    this.code,
    this.retryAfter,
    this.scope,
  });
}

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
    this.requestId,
    this.partialOutput,
  });

  /// Stable replay identity for an interrupted durable task, if one exists.
  final String? requestId;

  /// Partial wire output retained before the interruption became unsafe.
  final Map<String, Object?>? partialOutput;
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
