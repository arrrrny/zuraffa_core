part of '../app_failure.dart';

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

  /// The finite transport-level cause, when the adapter could name one.
  final NetworkFailureReason? reason;

  /// The transport library's own error code (e.g. `curl_28`, `ECONNRESET`).
  final String? vendorCode;

  const $NetworkFailure({
    required this.message,
    this.traceId,
    this.isRetryable = true,
    this.code,
    this.statusCode,
    this.retryAfter,
    this.requestUri,
    this.reason,
    this.vendorCode,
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
  ///
  /// The one untyped map in the vocabulary, and the one place a non-JSON
  /// value could reach the WAL/outbox serializer: the union factory
  /// [AppFailure.interrupted] validates every entry with
  /// [zfaCheckJsonValue]. The generated `fromTrusted`/`fromWire` constructors
  /// are the generator's own and carry no user hook, so a caller building a
  /// leaf directly is responsible for passing JSON values only, and a
  /// persistence decode path uses `appFailureFromWireChecked` (in
  /// `app_failure_extensions.dart`) instead of `AppFailure.fromWire`.
  final Map<String, Object?>? partialOutput;
}
